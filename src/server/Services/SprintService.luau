--!strict
-- SprintService : autorité sur l'endurance et la vitesse des joueurs.
-- Le client envoie seulement son intention ("je veux courir" / "je ne veux plus courir").
-- Le serveur décide s'il court vraiment, consomme / régénère l'endurance, fixe la WalkSpeed
-- et réplique l'état via des attributs sur l'objet Player.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Constants = require(ReplicatedStorage.Shared.Constants)
local MountConfig = require(ReplicatedStorage.Shared.Config.MountConfig)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SprintConfig = require(ReplicatedStorage.Shared.Config.SprintConfig)

local ATTR = Constants.ATTRIBUTES
local HORIZONTAL = Vector3.new(1, 0, 1)

type SprintState = {
	stamina: number,
	wantsSprint: boolean,
	isSprinting: boolean,
	isExhausted: boolean,
	lastSprintTime: number,
	replicationTimer: number,
	lastReplicatedStamina: number,
}

local SprintService = {}

local states: { [Player]: SprintState } = {}
local intentLimiter = RateLimiter.new(SprintConfig.INTENT_RATE_PER_SECOND, SprintConfig.INTENT_BURST)

local function newState(): SprintState
	return {
		stamina = SprintConfig.MAX_STAMINA,
		wantsSprint = false,
		isSprinting = false,
		isExhausted = false,
		lastSprintTime = 0,
		replicationTimer = 0,
		lastReplicatedStamina = -1,
	}
end

local function replicate(player: Player, state: SprintState, force: boolean)
	local rounded = math.floor(state.stamina * 10 + 0.5) / 10
	if force or rounded ~= state.lastReplicatedStamina then
		state.lastReplicatedStamina = rounded
		player:SetAttribute(ATTR.STAMINA, rounded)
	end
	-- SetAttribute ne réplique rien si la valeur ne change pas : pas besoin de comparer.
	player:SetAttribute(ATTR.IS_SPRINTING, state.isSprinting)
	player:SetAttribute(ATTR.IS_EXHAUSTED, state.isExhausted)
end

local function getHumanoidAndRoot(player: Player): (Humanoid?, BasePart?)
	local character = player.Character
	if character == nil then
		return nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return nil, nil
	end
	return humanoid, root
end

local function onCharacterAdded(player: Player, character: Model)
	local state = states[player]
	if state == nil then
		return
	end
	-- Nouveau personnage : endurance pleine, aucune intention conservée.
	local fresh = newState()
	fresh.lastReplicatedStamina = state.lastReplicatedStamina
	states[player] = fresh

	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.WalkSpeed = SprintConfig.WALK_SPEED
	end
	replicate(player, fresh, true)
end

local function onPlayerAdded(player: Player)
	states[player] = newState()
	replicate(player, states[player], true)

	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		task.spawn(onCharacterAdded, player, player.Character)
	end
end

local function onPlayerRemoving(player: Player)
	states[player] = nil
	intentLimiter:remove(player)
end

local function onRequestSprint(player: Player, wantsSprint: unknown)
	-- Ne jamais faire confiance au client : type strict + limite de débit.
	if typeof(wantsSprint) ~= "boolean" then
		return
	end
	if not intentLimiter:allow(player) then
		return
	end
	local state = states[player]
	if state then
		state.wantsSprint = wantsSprint
	end
end

local function updatePlayer(player: Player, state: SprintState, dt: number, now: number)
	local humanoid, root = getHumanoidAndRoot(player)
	if humanoid == nil or root == nil then
		return
	end

	local horizontalSpeed = (root.AssemblyLinearVelocity * HORIZONTAL).Magnitude
	local isMoving = horizontalSpeed > SprintConfig.MOVING_SPEED_THRESHOLD

	-- En selle (attribut écrit par MountService) : vitesse de la monture, sans sprint ni endurance
	local ridingId = player:GetAttribute(ATTR.RIDING_MOUNT)
	local mount = if typeof(ridingId) == "string" then MountConfig.MOUNTS[ridingId] else nil

	-- Décider si le joueur peut courir ce tick
	local canSprint = mount == nil
		and state.wantsSprint
		and isMoving
		and not state.isExhausted
		and humanoid.Sit == false
	if canSprint and not state.isSprinting and state.stamina < SprintConfig.MIN_STAMINA_TO_START then
		canSprint = false
	end
	state.isSprinting = canSprint

	-- Consommation / régénération
	if state.isSprinting then
		state.stamina -= SprintConfig.DRAIN_PER_SECOND * dt
		state.lastSprintTime = now
		if state.stamina <= 0 then
			state.stamina = 0
			state.isSprinting = false
			state.isExhausted = true
		end
	elseif now - state.lastSprintTime >= SprintConfig.REGEN_DELAY then
		state.stamina = math.min(SprintConfig.MAX_STAMINA, state.stamina + SprintConfig.REGEN_PER_SECOND * dt)
	end

	if state.isExhausted and state.stamina >= SprintConfig.EXHAUSTED_RECOVERY then
		state.isExhausted = false
	end

	-- Pendant un mini-jeu de capture, le joueur est immobilisé.
	local isCapturing = player:GetAttribute(ATTR.IS_CAPTURING) == true
	if isCapturing then
		state.isSprinting = false
	end
	local targetSpeed = if isCapturing
		then 0
		elseif mount then mount.speed
		elseif state.isSprinting then SprintConfig.SPRINT_SPEED
		else SprintConfig.WALK_SPEED
	if humanoid.WalkSpeed ~= targetSpeed then
		humanoid.WalkSpeed = targetSpeed
	end

	-- Réplication de l'endurance limitée en fréquence ; les booléens partent immédiatement.
	state.replicationTimer += dt
	if state.replicationTimer >= SprintConfig.STAMINA_REPLICATION_INTERVAL then
		state.replicationTimer = 0
		replicate(player, state, false)
	else
		player:SetAttribute(ATTR.IS_SPRINTING, state.isSprinting)
		player:SetAttribute(ATTR.IS_EXHAUSTED, state.isExhausted)
	end
end

function SprintService.init() end

function SprintService.start()
	Remotes.getEvent("RequestSprint").OnServerEvent:Connect(onRequestSprint)

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	RunService.Heartbeat:Connect(function(dt: number)
		local now = os.clock()
		for player, state in states do
			updatePlayer(player, state, dt, now)
		end
	end)
end

return SprintService
