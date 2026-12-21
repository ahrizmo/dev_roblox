--!strict
-- BaseService : bases individuelles du champ de bataille (Workspace.Map.Bases.Base<N>, construites par
-- tools/studio/build_base.luau). Nouvelle map seulement.
-- - Une base par joueur, attribuée par le serveur dès le chargement de son profil, libérée à son départ.
--   Le propriétaire n'est JAMAIS lu dans un message du client : chaque demande est rapportée à baseOf[player].
-- - Niveau 1 à 8 (sauvegardé : baseLevel) : N socles utilisables, décors Tiers/Tier2…TierN visibles.
-- - Mécanicien privé : invite sur la pièce taguée BaseMechanic ; le serveur vérifie que celui qui la déclenche est
--   le propriétaire, puis envoie l'état (open = true) ; RequestBaseUpgrade (sans argument) achète le niveau suivant
--   (propriétaire, proximité du mécanicien, solde vérifiés ici ; pièces débitées par CurrencyService).
-- - Monstres posés sauvegardés (basePlacements), rétablis par BattleService quand le joueur rejoint un mode.
-- Attributs répliqués sur le Model de la base : OwnerUserId (0 = libre), BaseLevel. Le client s'en sert seulement
-- pour masquer les invites qui ne sont pas à lui (confort) : toutes les règles sont appliquées ici.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local BaseConfig = require(ReplicatedStorage.Shared.Config.BaseConfig)
local BaseLogic = require(ReplicatedStorage.Shared.Modules.BaseLogic)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local MapMode = require(script.Parent.Parent.World.MapMode)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local MECHANIC_ACTION = "Mechanic" -- attribut BaseAction de l'invite du mécanicien
local FREE_TEXT = "Libre"

type Base = {
	lane: number,
	model: Model,
	mechanic: BasePart?,
	tiers: { [number]: Model }, -- niveau -> modèle de décor (rangé dans le stockage tant qu'il est caché)
	tiersParent: Instance?,
	locks: { [number]: Instance }, -- socle -> cadenas
	rings: { [number]: Instance }, -- socle -> anneau lumineux
	slotParents: { [number]: Instance },
	owner: Player?,
}

local BaseService = {}

local bases: { [number]: Base } = {}
local baseOf: { [Player]: Base } = {}
local storage: Folder
local baseUpdated: RemoteEvent
local limiter = RateLimiter.new(3, 4)

local function levelOf(player: Player): number
	local data = DataService.get(player)
	return if data then BaseLogic.clampLevel(data.baseLevel) else BaseConfig.START_LEVEL
end

-- Montre / cache un objet en le rangeant dans le stockage serveur (rien n'est répliqué tant qu'il est caché)
local function show(instance: Instance?, visible: boolean, parent: Instance?)
	if instance == nil or parent == nil then
		return
	end
	local target = if visible then parent else storage
	if instance.Parent ~= target then
		instance.Parent = target
	end
end

local function setSign(base: Base, text: string)
	for _, gui in base.model:GetDescendants() do
		if gui:IsA("SurfaceGui") and (gui.Name == "SignNorth" or gui.Name == "SignSouth") then
			local owner = gui:FindFirstChild("Owner", true)
			if owner and owner:IsA("TextLabel") then
				owner.Text = text
			end
		end
	end
end

-- Décors, cadenas et anneaux selon le niveau (base libre : niveau de départ, tous les socles verrouillés)
local function applyVisuals(base: Base)
	local owner = base.owner
	local level = if owner then levelOf(owner) else BaseConfig.START_LEVEL
	local unlocked = if owner then BaseLogic.slotsFor(level) else 0
	for tier, tierModel in base.tiers do
		show(tierModel, tier <= level and owner ~= nil, base.tiersParent)
	end
	for slot, lock in base.locks do
		show(lock, slot > unlocked, base.slotParents[slot])
	end
	for slot, ring in base.rings do
		show(ring, slot <= unlocked, base.slotParents[slot])
	end
	base.model:SetAttribute("OwnerUserId", if owner then owner.UserId else 0)
	base.model:SetAttribute("BaseLevel", level)
	setSign(base, if owner then owner.DisplayName else FREE_TEXT)
end

local function sendState(player: Player, flags: { open: boolean?, upgraded: boolean? }?)
	local base = baseOf[player]
	local level = levelOf(player)
	local state: Remotes.BaseState = {
		lane = if base then base.lane else 0,
		level = level,
		maxLevel = BaseConfig.MAX_LEVEL,
		nextCost = BaseLogic.nextCost(level),
		open = if flags then flags.open else nil,
		upgraded = if flags then flags.upgraded else nil,
	}
	baseUpdated:FireClient(player, state)
end

local function notice(player: Player, text: string)
	Remotes.getEvent("ProgressEvent"):FireClient(player, "Notice", text)
end

local function assign(player: Player)
	if baseOf[player] or player.Parent ~= Players then
		return
	end
	local chosen: Base? = nil
	for lane, base in bases do
		if base.owner == nil and (chosen == nil or lane < chosen.lane) then
			chosen = base
		end
	end
	if chosen == nil then
		if next(bases) ~= nil then
			warn(`[BaseService] aucune base libre pour {player.Name}`)
		end
		sendState(player)
		return
	end
	chosen.owner = player
	baseOf[player] = chosen
	applyVisuals(chosen)
	sendState(player)
	print(`[BaseService] base {chosen.lane} attribuée à {player.Name} (niveau {levelOf(player)})`)
end

local function release(player: Player)
	local base = baseOf[player]
	if base == nil then
		return
	end
	baseOf[player] = nil
	base.owner = nil
	applyVisuals(base)
end

local function playerNear(player: Player, part: BasePart?, distance: number): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return part ~= nil
		and root ~= nil
		and root:IsA("BasePart")
		and (root.Position - part.Position).Magnitude <= distance
end

local function onUpgrade(player: Player)
	if not limiter:allow(player) then
		return
	end
	local base = baseOf[player] -- la base est celle que le serveur a attribuée, jamais une base choisie par le client
	local data = DataService.get(player)
	if base == nil or data == nil then
		return
	end
	if not playerNear(player, base.mechanic, BaseConfig.MECHANIC_CHECK_DISTANCE) then
		notice(player, "Parle au mécanicien de ta base pour l'améliorer.")
		return
	end
	local level = BaseLogic.clampLevel(data.baseLevel)
	local check = BaseLogic.canUpgrade(level, CurrencyService.getCoins(player))
	local cost = BaseLogic.nextCost(level)
	if check ~= "ok" or cost == nil then
		sendState(player)
		return
	end
	if not CurrencyService.spend(player, cost, "BaseUpgrade") then
		sendState(player)
		return
	end
	data.baseLevel = level + 1
	DataService.markDirty(player)
	applyVisuals(base)
	sendState(player, { upgraded = true })
end

local function onMechanicPrompt(prompt: ProximityPrompt, player: Player)
	if prompt:GetAttribute("BaseAction") ~= MECHANIC_ACTION then
		return
	end
	local base = baseOf[player]
	if base == nil or base.mechanic ~= prompt.Parent then
		-- Invite d'une autre base (normalement masquée chez le client) : refusée
		local lane = prompt:GetAttribute("Lane")
		local other = if typeof(lane) == "number" then bases[lane] else nil
		local ownerName = if other and other.owner then other.owner.DisplayName else nil
		notice(
			player,
			if ownerName
				then `Ce mécanicien travaille pour {ownerName}.`
				else "Ce mécanicien ne travaille pas pour toi."
		)
		return
	end
	sendState(player, { open = true })
end

local function collect(model: Model): Base?
	local lane = model:GetAttribute("Lane")
	if typeof(lane) ~= "number" or bases[lane] then
		return nil
	end
	local base: Base = {
		lane = lane,
		model = model,
		mechanic = nil,
		tiers = {},
		tiersParent = model:FindFirstChild("Tiers"),
		locks = {},
		rings = {},
		slotParents = {},
		owner = nil,
	}
	for _, part in CollectionService:GetTagged("BaseMechanic") do
		if part:IsA("BasePart") and part:IsDescendantOf(model) then
			base.mechanic = part
		end
	end
	local tiersParent = base.tiersParent
	if tiersParent then
		for _, tierModel in tiersParent:GetChildren() do
			local tier = tierModel:GetAttribute("Tier")
			if tierModel:IsA("Model") and typeof(tier) == "number" then
				base.tiers[tier] = tierModel
			end
		end
	end
	local slots = model:FindFirstChild("Slots")
	if slots then
		for _, slotModel in slots:GetChildren() do
			local slot = slotModel:GetAttribute("Slot")
			if typeof(slot) == "number" then
				base.slotParents[slot] = slotModel
				base.locks[slot] = slotModel:FindFirstChild("Lock") :: Instance
				base.rings[slot] = slotModel:FindFirstChild("Ring") :: Instance
			end
		end
	end
	local mechanic = base.mechanic
	if mechanic and mechanic:FindFirstChild("MechanicPrompt") == nil then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "MechanicPrompt"
		prompt.ActionText = "Améliorer la base"
		prompt.ObjectText = "Mécanicien"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = BaseConfig.MECHANIC_DISTANCE
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("BaseAction", MECHANIC_ACTION)
		prompt:SetAttribute("Lane", lane)
		prompt.Parent = mechanic
	elseif mechanic == nil then
		warn(`[BaseService] base {lane} sans mécanicien (tag BaseMechanic)`)
	end
	return base
end

-- Numéro de voie de la base du joueur (nil = pas de base)
function BaseService.laneOf(player: Player): number?
	local base = baseOf[player]
	return if base then base.lane else nil
end

-- Nombre de socles utilisables par le joueur (0 sans base)
function BaseService.slotsFor(player: Player): number
	return if baseOf[player] then BaseLogic.slotsFor(levelOf(player)) else 0
end

-- Monstres posés sauvegardés et encore valides (socles débloqués, espèces possédées)
function BaseService.savedPlacements(player: Player, owned: { [string]: boolean }): { [number]: string }
	local data = DataService.get(player)
	if data == nil then
		return {}
	end
	return BaseLogic.sanitizePlacements(data.basePlacements, data.baseLevel, owned)
end

-- Mémorise la pose d'un socle ("" = socle vidé). Appelé par BattleService après une pose validée.
function BaseService.savePlacement(player: Player, slot: number, monsterId: string)
	local data = DataService.get(player)
	if data == nil or not BaseLogic.isSlotUnlocked(data.baseLevel, slot) then
		return
	end
	local key = tostring(slot)
	local value: string? = if monsterId == "" then nil else monsterId
	if data.basePlacements[key] ~= value then
		data.basePlacements[key] = value
		DataService.markDirty(player)
	end
end

function BaseService.init()
	baseUpdated = Remotes.getEvent("BaseUpdated")
end

function BaseService.start()
	-- Remote connecté même sans base : les demandes sont simplement ignorées
	Remotes.getEvent("RequestBaseUpgrade").OnServerEvent:Connect(onUpgrade)
	if not MapMode.isNewMap() then
		return
	end
	storage = Instance.new("Folder")
	storage.Name = "HiddenBaseDecor"
	storage.Parent = ServerStorage

	local map = Workspace:FindFirstChild("Map")
	local folder = map and map:FindFirstChild("Bases")
	if folder then
		for _, model in folder:GetChildren() do
			if model:IsA("Model") then
				local base = collect(model)
				if base then
					bases[base.lane] = base
					applyVisuals(base)
				end
			end
		end
	end

	ProximityPromptService.PromptTriggered:Connect(onMechanicPrompt)
	DataService.onLoaded(function(player)
		assign(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		release(player)
		limiter:remove(player)
	end)

	local count = 0
	for _ in bases do
		count += 1
	end
	print(`[BaseService] {count} base(s) individuelle(s)`)
end

return BaseService
