--!strict
-- BaseService : bases individuelles du champ de bataille (Workspace.Map.Bases.Base<N>, construites par
-- tools/studio/build_base.luau). Nouvelle map seulement.
-- - Une base par joueur, CHOISIE par le joueur : invite « Prendre cette base » sous l'arche d'entrée d'une base libre
--   (le serveur vérifie qu'elle est libre, qu'il n'en a pas déjà une et qu'il est devant). Elle reste à lui jusqu'à son
--   départ ou jusqu'à « Libérer ma base » (RequestBaseRelease, sans argument, fenêtre du mécanicien).
--   Le propriétaire n'est JAMAIS lu dans un message du client : chaque demande est rapportée à baseOf[player].
-- - Niveau 1 à 8 (sauvegardé : baseLevel) : N socles utilisables, décors Tiers/Tier2…TierN visibles.
--   Le niveau 2 est offert par la Campagne (BaseConfig.FREE_WAVE), les suivants se paient en pièces.
-- - Mécanicien privé : invite sur la pièce taguée BaseMechanic ; le serveur vérifie que celui qui la déclenche est
--   le propriétaire, puis envoie l'état (open = true) ; RequestBaseUpgrade (sans argument) achète le niveau suivant
--   (propriétaire, proximité du mécanicien, solde vérifiés ici ; pièces débitées par CurrencyService).
-- - Monstres posés sauvegardés (basePlacements), rétablis par BattleService quand le joueur rejoint un mode.
-- - Niveau des espèces (monsterLevels, 1 à 10) : grantXp, appelé par RewardService à chaque capture. L'EXP va à
--   l'espèce capturée et aux monstres posés ; les niveaux montent seuls (MonsterLevelLogic), sans aucun remote.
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
local BattleNet = require(script.Parent.Parent.Battle.BattleNet)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local MapMode = require(script.Parent.Parent.World.MapMode)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local MonsterLevelConfig = require(ReplicatedStorage.Shared.Config.MonsterLevelConfig)
local MonsterLevelLogic = require(ReplicatedStorage.Shared.Modules.MonsterLevelLogic)
local MutationLogic = require(ReplicatedStorage.Shared.Modules.MutationLogic)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)
local Types = require(ReplicatedStorage.Shared.Types)
local ZonePower = require(ReplicatedStorage.Shared.Modules.ZonePower)

local MECHANIC_ACTION = "Mechanic" -- attribut BaseAction de l'invite du mécanicien
local CLAIM_ACTION = "Claim" -- attribut BaseAction de l'invite « Prendre cette base »
local CLAIM_DISTANCE = 12 -- studs : portée de l'invite d'entrée
local CLAIM_CHECK_DISTANCE = 20 -- studs : distance revérifiée par le serveur
local FREE_TEXT = "Free"

type Base = {
	lane: number,
	model: Model,
	mechanic: BasePart?,
	claimAnchor: BasePart?,
	tiers: { [number]: Model }, -- niveau -> modèle de décor (rangé dans le stockage tant qu'il est caché)
	tiersParent: Instance?,
	locks: { [number]: Instance }, -- socle -> cadenas
	rings: { [number]: Instance }, -- socle -> anneau lumineux
	slotParents: { [number]: Instance },
	owner: Player?,
}

local BaseService = {}

-- Base libérée (départ, « Libérer ma base ») : BattleService libère alors la voie du joueur
BaseService.Released = Signal.new() :: Signal.Signal<Player>
-- Espèce montée de niveau (joueur, espèce, nouveau niveau) : BattleService met à jour les monstres déjà posés
BaseService.MonsterUpgraded = Signal.new() :: Signal.Signal<Player, string, number>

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
	local claimPrompt = base.claimAnchor and base.claimAnchor:FindFirstChild("ClaimPrompt")
	if claimPrompt and claimPrompt:IsA("ProximityPrompt") then
		claimPrompt.Enabled = owner == nil -- confort ; claim() revérifie de toute façon
	end
end

-- Espèces posées sur la base (socles débloqués, espèces capturées et connues)
local function placedSpecies(data: Types.PlayerData): { [string]: boolean }
	local owned: { [string]: boolean } = {}
	for monsterId in data.bestiary do
		owned[monsterId] = MonsterConfig.get(monsterId) ~= nil
	end
	local placed: { [string]: boolean } = {}
	for _, monsterId in BaseLogic.sanitizePlacements(data.basePlacements, data.baseLevel, owned) do
		placed[monsterId] = true
	end
	return placed
end

-- Espèces capturées (encore présentes dans MonsterConfig) avec leur niveau
local function monsterLevels(player: Player): { Remotes.MonsterLevelState }
	local data = DataService.get(player)
	local list: { Remotes.MonsterLevelState } = {}
	if data == nil then
		return list
	end
	local placed = placedSpecies(data)
	for monsterId in data.bestiary do
		local def = MonsterConfig.get(monsterId)
		if def then
			table.insert(list, {
				id = monsterId,
				level = MonsterLevelLogic.clampLevel(data.monsterLevels[monsterId]),
				xp = MonsterLevelLogic.clampProgress(data.speciesXp[monsterId]),
				mutation = MutationLogic.active(data.mutations, data.activeMutations, monsterId),
				rank = ZonePower.rank(def.zone, data.claimedCollections),
				placed = placed[monsterId] == true,
			})
		end
	end
	return list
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
		monsters = monsterLevels(player),
	}
	baseUpdated:FireClient(player, state)
end

local function notice(player: Player, text: string, denied: boolean?)
	Remotes.getEvent("ProgressEvent"):FireClient(player, "Notice", text, if denied then "Denied" else nil)
end

local function playerNear(player: Player, part: BasePart?, distance: number): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return part ~= nil
		and root ~= nil
		and root:IsA("BasePart")
		and (root.Position - part.Position).Magnitude <= distance
end

-- Niveau offert par la Campagne (2e socle). Renvoie vrai si la base vient de monter ; aussi pour un ancien joueur.
local function grantFreeLevel(player: Player): boolean
	local data = DataService.get(player)
	if data == nil then
		return false
	end
	local level = BaseLogic.withFreeLevel(data.baseLevel, data.bestWave)
	if level <= BaseLogic.clampLevel(data.baseLevel) then
		return false
	end
	data.baseLevel = level
	DataService.markDirty(player)
	local base = baseOf[player]
	if base then
		applyVisuals(base)
	end
	return true
end

-- Le joueur prend la base `lane` (invite d'entrée). Toutes les conditions sont vérifiées ici.
local function claim(player: Player, lane: number)
	local base = bases[lane]
	if base == nil or DataService.get(player) == nil or player.Parent ~= Players then
		return
	end
	local current = baseOf[player]
	if current then
		if current ~= base then
			notice(player, `You already own base {current.lane}. Release it first by talking to its mechanic.`, true)
		end
		return
	end
	if base.owner ~= nil then
		notice(player, `This base belongs to {base.owner.DisplayName}.`, true)
		return
	end
	if not playerNear(player, base.claimAnchor, CLAIM_CHECK_DISTANCE) then
		return -- invite déclenchée à distance
	end
	base.owner = player
	baseOf[player] = base
	grantFreeLevel(player)
	applyVisuals(base)
	sendState(player)
	notice(player, `:home: Base {base.lane} is yours! Its mechanic sells upgrades.`)
	print(`[BaseService] base {base.lane} prise par {player.Name} (niveau {levelOf(player)})`)
end

local function release(player: Player)
	local base = baseOf[player]
	if base == nil then
		return
	end
	baseOf[player] = nil
	base.owner = nil
	applyVisuals(base)
	BaseService.Released:Fire(player)
	print(`[BaseService] base {base.lane} libérée ({player.Name})`)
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
		notice(player, "Talk to your base's mechanic to upgrade it.", true)
		return
	end
	local level = BaseLogic.clampLevel(data.baseLevel)
	local check = BaseLogic.canUpgrade(level, CurrencyService.getCoins(player))
	local cost = BaseLogic.nextCost(level)
	if check ~= "ok" or cost == nil then
		sendState(player)
		return
	end
	if not CurrencyService.spend(player, cost, `Base_Level{level + 1}`, "BaseUpgrade") then
		sendState(player)
		return
	end
	data.baseLevel = level + 1
	DataService.markDirty(player)
	applyVisuals(base)
	sendState(player, { upgraded = true })
end

local function onRelease(player: Player)
	if not limiter:allow(player) or baseOf[player] == nil then
		return
	end
	local lane = (baseOf[player] :: Base).lane
	release(player)
	sendState(player)
	notice(player, `Base {lane} released. Your level and placed monsters stay saved.`)
end

local function onPrompt(prompt: ProximityPrompt, player: Player)
	local action = prompt:GetAttribute("BaseAction")
	if action == CLAIM_ACTION then
		local lane = prompt:GetAttribute("Lane")
		if typeof(lane) == "number" and limiter:allow(player) then
			claim(player, lane)
		end
		return
	elseif action ~= MECHANIC_ACTION then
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
			if ownerName then `This mechanic works for {ownerName}.` else "This mechanic doesn't work for you.",
			true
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
		claimAnchor = nil,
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
		prompt.ActionText = "Upgrade base"
		prompt.ObjectText = "Mechanic"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = BaseConfig.MECHANIC_DISTANCE
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("BaseAction", MECHANIC_ACTION)
		prompt:SetAttribute("Lane", lane)
		prompt.Parent = mechanic
	elseif mechanic == nil then
		warn(`[BaseService] base {lane} sans mécanicien (tag BaseMechanic)`)
	end
	-- Invite « Prendre cette base » sous l'arche d'entrée (repère invisible créé ici, au niveau de la promenade)
	-- L'enseigne de l'arche (Entrance) : celle de l'atelier s'appelle aussi « Sign »
	local entrance = model:FindFirstChild("Entrance", true)
	local sign = entrance and entrance:FindFirstChild("Sign")
	if sign and sign:IsA("BasePart") then
		local anchor = Instance.new("Part")
		anchor.Name = "ClaimAnchor"
		anchor.Anchored = true
		anchor.Transparency = 1
		anchor.CanCollide = false
		anchor.CanQuery = false
		anchor.CanTouch = false
		anchor.CastShadow = false
		anchor.Size = Vector3.new(1, 1, 1)
		anchor.CFrame = CFrame.new(sign.Position - Vector3.new(0, 9.25, 0))
		anchor.Parent = model
		base.claimAnchor = anchor
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "ClaimPrompt"
		prompt.ActionText = "Claim this base"
		prompt.ObjectText = `Base {lane}`
		prompt.HoldDuration = 0.5
		prompt.MaxActivationDistance = CLAIM_DISTANCE
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("BaseAction", CLAIM_ACTION)
		prompt:SetAttribute("Lane", lane)
		prompt.Parent = anchor
	else
		warn(`[BaseService] base {lane} sans enseigne (Sign) : impossible de la prendre`)
	end
	return base
end

-- Numéro de voie de la base du joueur (nil = pas de base)
function BaseService.laneOf(player: Player): number?
	local base = baseOf[player]
	return if base then base.lane else nil
end

-- Repère du tutoriel : son mécanicien, ou l'entrée de la base libre la plus proche s'il n'a pas de base
function BaseService.getGuidePoint(player: Player): Vector3?
	local own = baseOf[player]
	if own then
		return if own.mechanic then own.mechanic.Position else nil
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return nil
	end
	local best: Vector3? = nil
	local bestDistance = math.huge
	for _, base in bases do
		local anchor = base.claimAnchor
		if base.owner == nil and anchor then
			local distance = (anchor.Position - root.Position).Magnitude
			if distance < bestDistance then
				best, bestDistance = anchor.Position, distance
			end
		end
	end
	return best
end

-- Renvoie l'état de sa base au joueur (après un changement fait ailleurs, ex. EXP du menu Test)
function BaseService.refresh(player: Player)
	if DataService.get(player) then
		grantFreeLevel(player)
		sendState(player)
	end
end

-- Niveau d'une espèce pour ce joueur (1 si jamais améliorée)
function BaseService.monsterLevel(player: Player, monsterId: string): number
	local data = DataService.get(player)
	return if data then MonsterLevelLogic.clampLevel(data.monsterLevels[monsterId]) else 1
end

export type XpGrant = {
	level: number, -- espèce capturée, avant ce gain
	xpBefore: number,
	teamXp: number,
	levelUps: { { name: string, level: number } }, -- monstres posés qui montent de niveau
}

-- EXP d'une capture : en entier à l'espèce capturée, puis partagée entre les monstres posés sur la base (ceux qui ne
-- sont pas au niveau maximal). Les niveaux montent tout seuls. Appelé uniquement par le serveur.
function BaseService.grantXp(player: Player, capturedId: string?, xp: number): XpGrant
	local result: XpGrant = { level = 1, xpBefore = 0, teamXp = 0, levelUps = {} }
	local data = DataService.get(player)
	if data == nil then
		return result
	end
	local function grant(monsterId: string, amount: number): (number, number)
		local def = MonsterConfig.get(monsterId)
		local before = MonsterLevelLogic.clampLevel(data.monsterLevels[monsterId])
		if def == nil then
			return before, before
		end
		local progress = MonsterLevelLogic.clampProgress(data.speciesXp[monsterId])
		local level, rest = MonsterLevelLogic.addXp(def.rarity, before, progress, amount)
		data.monsterLevels[monsterId] = level
		data.speciesXp[monsterId] = rest
		if level > before then
			BaseService.MonsterUpgraded:Fire(player, monsterId, level)
		end
		return before, level
	end

	if capturedId and MonsterConfig.get(capturedId) then
		result.level = MonsterLevelLogic.clampLevel(data.monsterLevels[capturedId])
		result.xpBefore = MonsterLevelLogic.clampProgress(data.speciesXp[capturedId])
	end
	local team = {}
	for monsterId in placedSpecies(data) do
		if MonsterLevelLogic.clampLevel(data.monsterLevels[monsterId]) < MonsterLevelConfig.LEVEL_MAX then
			table.insert(team, monsterId)
		end
	end
	if capturedId then
		grant(capturedId, xp)
	end
	if #team > 0 then
		result.teamXp = MonsterLevelLogic.teamShare(xp, #team)
		-- Ancienne réserve commune (avant les niveaux automatiques) : versée une fois, rien n'est perdu
		local share = result.teamXp + MonsterLevelLogic.teamShare(data.monsterXp, #team)
		data.monsterXp = 0
		for _, monsterId in team do
			local before, after = grant(monsterId, share)
			local def = MonsterConfig.get(monsterId)
			if after > before and def then
				table.insert(result.levelUps, { name = def.displayName, level = after })
			end
		end
	end
	DataService.markDirty(player)
	return result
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
	Remotes.getEvent("RequestBaseRelease").OnServerEvent:Connect(onRelease)
	-- CampaignMode met à jour bestWave avant de déclencher ce signal
	BattleNet.WaveCleared:Connect(function(player)
		if grantFreeLevel(player) then
			sendState(player)
			notice(player, `:unlock: Slot {BaseConfig.FREE_LEVEL} unlocked for free! Place a second monster on it.`)
		end
	end)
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

	ProximityPromptService.PromptTriggered:Connect(onPrompt)
	DataService.onLoaded(function(player)
		sendState(player) -- pas encore de base : le joueur en choisit une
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
