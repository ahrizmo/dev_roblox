--!strict
-- GrappleService : donne l'outil Grappin aux joueurs et valide chaque tir.
-- Le client affiche le tir tout de suite (prédiction) et envoie (point visé, cible supposée).
-- Le serveur vérifie : outil équipé, recharge, débit, cible taguée et existante, portée, ligne de vue.
-- Il annonce ensuite à tous les clients le tir, puis l'accroche ou le raté.
-- Une fois la cible accrochée, il lance le mini-jeu (CaptureService) ; une cible ne peut être
-- accrochée que par un seul joueur à la fois.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CaptureConfig = require(ReplicatedStorage.Shared.Config.CaptureConfig)
local CaptureService = require(script.Parent.CaptureService)
local Constants = require(ReplicatedStorage.Shared.Constants)
local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local GrappleModelBuilder = require(script.Parent.Parent.World.GrappleModelBuilder)
local MapMode = require(script.Parent.Parent.World.MapMode)
local ModelPublisher = require(script.Parent.Parent.World.ModelPublisher)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SkinConfig = require(ReplicatedStorage.Shared.Config.SkinConfig)
local SkinModelBuilder = require(script.Parent.Parent.World.SkinModelBuilder)
local TelemetryService = require(script.Parent.TelemetryService)
local ZoneService = require(script.Parent.ZoneService)

type GrappleEventKind = Remotes.GrappleEventKind

type HookState = {
	target: Model,
	-- Incrémenté à chaque nouveau tir / relâchement : invalide les tâches différées obsolètes.
	token: number,
}

type PlayerState = {
	lastFireTime: number,
	busy: boolean, -- un tir est en vol ou un monstre est accroché
	hook: HookState?,
	token: number,
	toolToken: number, -- incrémenté à chaque construction d'outil (évite les doublons si le grappin change vite)
}

local GrappleService = {}

local states: { [Player]: PlayerState } = {}
local fireLimiter = RateLimiter.new(GrappleConfig.FIRE_RATE_PER_SECOND, GrappleConfig.FIRE_BURST)
local grappleEvent: RemoteEvent

-- Stats du grappin équipé : lues dans les attributs écrits par InventoryService (côté serveur, donc fiables).
local function getPlayerStats(player: Player): GrappleConfig.GrappleStats
	local id = player:GetAttribute(Constants.ATTRIBUTES.EQUIPPED_GRAPPLE)
	local level = player:GetAttribute(Constants.ATTRIBUTES.GRAPPLE_LEVEL)
	return GrappleConfig.getStats(
		if typeof(id) == "string" then id else GrappleConfig.DEFAULT_GRAPPLE,
		if typeof(level) == "number" then level else 1
	)
end

local function broadcast(kind: GrappleEventKind, shooter: Player, ...: any)
	grappleEvent:FireAllClients(kind, shooter, ...)
end

local function isFiniteVector(v: Vector3): boolean
	return v.X == v.X
		and v.Y == v.Y
		and v.Z == v.Z
		and math.abs(v.X) < 1e6
		and math.abs(v.Y) < 1e6
		and math.abs(v.Z) < 1e6
end

local function getRoot(player: Player): BasePart?
	local character = player.Character
	if character == nil then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return nil
	end
	return root
end

local function isGrappleEquipped(player: Player): boolean
	local character = player.Character
	local tool = character and character:FindFirstChild(GrappleConfig.TOOL_NAME)
	return tool ~= nil and tool:IsA("Tool")
end

local function isValidTarget(target: Model): boolean
	return target:IsDescendantOf(Workspace)
		and CollectionService:HasTag(target, Constants.TAGS.GRABBABLE)
		and target.PrimaryPart ~= nil
end

-- Vrai si rien ne bloque la ligne entre origin et la cible (le tireur et la cible sont ignorés).
local function hasLineOfSight(origin: Vector3, target: Model, shooter: Model): boolean
	local targetPart = target.PrimaryPart
	if targetPart == nil then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { shooter, target }
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(ignore, other.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	local result = Workspace:Raycast(origin, targetPart.Position - origin, params)
	return result == nil
end

-- Outil par défaut (grappin sans modèle 3D, ou modèle indisponible) : poignée + boule lumineuse.
local function buildDefaultParts(tool: Tool)
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.4, 0.4, 1.8)
	handle.Color = Color3.fromRGB(70, 75, 95)
	handle.Material = Enum.Material.Metal
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	local tip = Instance.new("Part")
	tip.Name = "Tip"
	tip.Shape = Enum.PartType.Ball
	tip.Size = Vector3.new(0.55, 0.55, 0.55)
	tip.Color = Color3.fromRGB(120, 200, 255)
	tip.Material = Enum.Material.Neon
	tip.CanCollide = false
	tip.Massless = true
	tip.CFrame = handle.CFrame * CFrame.new(0, 0, -0.95)
	tip.Parent = tool

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = tip
	weld.Parent = handle

	-- Point de départ de la corde, utilisé par les effets client
	local attachment = Instance.new("Attachment")
	attachment.Name = "RopeAttachment"
	attachment.Position = Vector3.new(0, 0, -1.1)
	attachment.Parent = handle
end

-- Outil Grappin à l'apparence du skin porté, sinon du grappin équipé (modèle 3D si disponible). Peut attendre
-- (chargement des meshes).
local function createTool(grappleId: string, skinId: string): Tool
	local tool = Instance.new("Tool")
	tool.Name = GrappleConfig.TOOL_NAME
	tool.ToolTip = "Click or tap a target to throw your grapple"
	tool.CanBeDropped = false
	tool.ManualActivationOnly = true -- le tir est géré par GrappleController, pas par Tool.Activated
	tool.Grip = CFrame.new(0, 0, -0.4)
	local skin = SkinConfig.SKINS[skinId]
	if skin and SkinModelBuilder.build(tool, skinId) then
		tool.Grip = CFrame.Angles(-math.rad(skin.gripPitch), 0, 0) -- la main est à l'origine des skins
	elseif not GrappleModelBuilder.build(tool, grappleId) then
		buildDefaultParts(tool)
	end
	return tool
end

local function getEquippedSkin(player: Player): string
	local id = player:GetAttribute(Constants.ATTRIBUTES.EQUIPPED_SKIN)
	return if typeof(id) == "string" then id else ""
end

local function getEquippedId(player: Player): string
	local id = player:GetAttribute(Constants.ATTRIBUTES.EQUIPPED_GRAPPLE)
	return if typeof(id) == "string" then id else GrappleConfig.DEFAULT_GRAPPLE
end

-- Vrai si la cible appartient à une zone que le joueur n'a pas encore débloquée.
local function isInLockedZone(target: Model, player: Player): boolean
	local zoneId = target:GetAttribute(Constants.TARGET_ATTRIBUTES.ZONE_ID)
	return typeof(zoneId) == "string" and not ZoneService.isUnlocked(player, zoneId)
end

-- Vrai si un autre joueur a déjà accroché cette cible.
local function isTargetTaken(target: Model, except: Player): boolean
	for other, otherState in states do
		local hook = otherState.hook
		if other ~= except and hook and hook.target == target then
			return true
		end
	end
	return false
end

local function clearHook(state: PlayerState)
	local hook = state.hook
	if hook then
		hook.target:SetAttribute(Constants.TARGET_ATTRIBUTES.IS_HOOKED, nil)
	end
	state.hook = nil
end

local function release(player: Player, state: PlayerState)
	state.token += 1
	clearHook(state)
	state.busy = false
	if CaptureService.isCapturing(player) then
		CaptureService.cancel(player)
	end
	broadcast("Released", player)
end

-- Fin du mini-jeu : capture -> le monstre est attiré vers le joueur ; fuite -> la corde se détache.
local function onCaptureFinished(player: Player, token: number, result: CaptureService.CaptureResult)
	local state = states[player]
	if state == nil or state.token ~= token or result == "Cancelled" then
		return
	end
	if result == "Escaped" then
		release(player, state)
		return
	end

	local hook = state.hook
	local target = hook and hook.target
	state.token += 1
	clearHook(state)
	broadcast("Reeled", player, target)
	local reelToken = state.token
	task.delay(CaptureConfig.REEL_IN_DURATION, function()
		local latest = states[player]
		if latest and latest.token == reelToken then
			latest.busy = false
		end
	end)
end

-- Donne (ou remplace) l'outil Grappin. Le Backpack est recréé à chaque apparition : appelé à chaque fois,
-- et quand le grappin équipé change (nouvelle apparence ; l'outil reste en main s'il l'était).
local function giveTool(player: Player)
	local state = states[player]
	local backpack = player:WaitForChild("Backpack", 10)
	if state == nil or backpack == nil then
		return
	end
	state.toolToken += 1
	local token = state.toolToken
	local tool = createTool(getEquippedId(player), getEquippedSkin(player))
	if states[player] ~= state or state.toolToken ~= token or backpack.Parent ~= player then
		tool:Destroy() -- un appel plus récent a pris le relais, ou le joueur est parti
		return
	end

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local wasEquipped = false
	for _, container in { backpack :: Instance, character :: Instance? } do
		local old = container and container:FindFirstChild(GrappleConfig.TOOL_NAME)
		if old then
			wasEquipped = wasEquipped or old.Parent == character
			old:Destroy()
		end
	end

	tool.Parent = backpack
	-- Ranger l'outil coupe le grappin en cours
	tool.Unequipped:Connect(function()
		local current = states[player]
		if current and current.busy then
			release(player, current)
		end
	end)
	if wasEquipped and humanoid and not player:GetAttribute(Constants.ATTRIBUTES.IN_LOBBY) then
		humanoid:EquipTool(tool)
	end
end

local function onCharacterAdded(player: Player, character: Model)
	local state = states[player]
	if state == nil then
		return
	end
	state.token += 1
	clearHook(state)
	state.busy = false
	if CaptureService.isCapturing(player) then
		CaptureService.cancel(player)
	end

	character:WaitForChild("Humanoid", 10)
	giveTool(player)
end

local function onPlayerAdded(player: Player)
	states[player] = {
		lastFireTime = -math.huge,
		busy = false,
		hook = nil,
		token = 0,
		toolToken = 0,
	}
	for _, name in { Constants.ATTRIBUTES.EQUIPPED_GRAPPLE, Constants.ATTRIBUTES.EQUIPPED_SKIN } do
		player:GetAttributeChangedSignal(name):Connect(function()
			if player.Character then
				giveTool(player)
			end
		end)
	end
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		task.spawn(onCharacterAdded, player, player.Character)
	end
end

local function onPlayerRemoving(player: Player)
	local state = states[player]
	if state then
		clearHook(state)
	end
	states[player] = nil
	fireLimiter:remove(player)
end

local function onRequestFire(player: Player, aimPoint: unknown, target: unknown)
	-- 1. Types (ne jamais faire confiance au client)
	if typeof(aimPoint) ~= "Vector3" or not isFiniteVector(aimPoint) then
		return
	end
	if target ~= nil and (typeof(target) ~= "Instance" or not target:IsA("Model")) then
		return
	end
	if not fireLimiter:allow(player) then
		return
	end

	local state = states[player]
	local root = getRoot(player)
	local character = player.Character
	local function reject()
		grappleEvent:FireClient(player, "Rejected", player)
	end
	if state == nil or root == nil or character == nil then
		return reject()
	end

	-- 2. État : outil en main, pas de tir en cours, recharge écoulée
	local stats = getPlayerStats(player)
	local now = os.clock()
	if not isGrappleEquipped(player) or state.busy or now - state.lastFireTime < stats.cooldown then
		return reject()
	end
	if MapMode.isInSafeZone(root.Position) then
		return reject() -- camp des chasseurs / hub : zone sûre, aucun tir
	end

	local origin = root.Position
	local maxDistance = stats.range + GrappleConfig.RANGE_TOLERANCE

	-- 3. Cible : taguée, existante, à portée, visible
	local hookTarget: Model? = nil
	local targetPoint: Vector3
	if target ~= nil then
		local model = target :: Model
		local part = model.PrimaryPart
		if
			part ~= nil
			and isValidTarget(model)
			and (part.Position - origin).Magnitude <= maxDistance
			and not isTargetTaken(model, player)
			and not isInLockedZone(model, player)
			and hasLineOfSight(origin, model, character)
			and ZoneService.canHook(player, model) -- en dernier : prévient le joueur si l'île est verrouillée
		then
			hookTarget = model
			targetPoint = part.Position
		end
	end
	if hookTarget == nil then
		-- Raté : le grappin part vers le point visé, limité à la portée.
		local direction = aimPoint - origin
		if direction.Magnitude < 0.01 then
			return reject()
		end
		targetPoint = origin + direction.Unit * math.min(direction.Magnitude, stats.range)
	end

	state.lastFireTime = now
	state.busy = true
	state.token += 1
	local token = state.token
	local travelTime = (targetPoint - origin).Magnitude / stats.projectileSpeed
	broadcast("Fired", player, targetPoint, hookTarget, travelTime)
	TelemetryService.minute(player, "FirstThrow")

	task.delay(travelTime, function()
		local current = states[player]
		if current == nil or current.token ~= token then
			return
		end
		-- Revalider à l'arrivée : la cible a pu disparaître ou s'éloigner pendant le vol.
		local currentRoot = getRoot(player)
		local part = hookTarget and hookTarget.PrimaryPart
		if
			hookTarget == nil
			or part == nil
			or currentRoot == nil
			or not isValidTarget(hookTarget)
			or isTargetTaken(hookTarget, player) -- un autre joueur l'a accrochée pendant le vol
			or (part.Position - currentRoot.Position).Magnitude > maxDistance * stats.ropeStrength
		then
			current.busy = false
			broadcast("Missed", player)
			return
		end

		current.hook = { target = hookTarget, token = token }
		hookTarget:SetAttribute(Constants.TARGET_ATTRIBUTES.IS_HOOKED, true) -- la cible s'immobilise
		broadcast("Hooked", player, hookTarget)
		TelemetryService.minute(player, "FirstHook")

		CaptureService.begin(player, hookTarget, stats, function(result)
			onCaptureFinished(player, token, result)
		end)
	end)
end

-- Casse la corde si la cible disparaît ou s'éloigne trop, ou si le joueur meurt.
local function checkHooks()
	for player, state in states do
		local hook = state.hook
		if hook then
			local stats = getPlayerStats(player)
			local root = getRoot(player)
			local part = hook.target.PrimaryPart
			local breakDistance = (stats.range + GrappleConfig.RANGE_TOLERANCE) * stats.ropeStrength
			if
				root == nil
				or part == nil
				or not isValidTarget(hook.target)
				or (part.Position - root.Position).Magnitude > breakDistance
			then
				release(player, state)
			end
		end
	end
end

function GrappleService.init()
	grappleEvent = Remotes.getEvent("GrappleEvent")
end

function GrappleService.start()
	Remotes.getEvent("RequestGrappleFire").OnServerEvent:Connect(onRequestFire)
	GrappleModelBuilder.validate()
	ModelPublisher.run(function()
		SkinModelBuilder.preload()
		GrappleModelBuilder.preload()
		SkinModelBuilder.publishPreviews(GrappleModelBuilder.publishPreviews())
	end)

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	RunService.Heartbeat:Connect(checkHooks)
end

return GrappleService
