--!strict
-- EnemyVisualsController : slimes du champ de bataille (Models tagués BattleEnemy), animés localement.
-- - Mouvement : bonds, glissade ou pas lourds, en écrivant le Transform du joint « BodyJoint » (le serveur ne déplace
--   que le Root).
-- - Capacités, d'après les attributs écrits par le serveur (Constants.ENEMY_ATTRIBUTES) : ruée (penché en avant,
--   éclats), rempart (bande au sol = zone réellement protégée), onde de vie, cour royale et absorption, division et
--   mort (éclats de gelée), venin (bulles vertes sur la base).
-- Purement visuel : aucun remote. Rien au-delà de la distance d'animation ; moins d'éclats en effets réduits.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BattleConfig = require(ReplicatedStorage.Shared.Config.BattleConfig)
local BattleFx = require(script.Parent.Parent.Effects.BattleFx)
local BossConfig = require(ReplicatedStorage.Shared.Config.BossConfig)
local Constants = require(ReplicatedStorage.Shared.Constants)
local EnemyModelConfig = require(ReplicatedStorage.Shared.Config.EnemyModelConfig)
local QualityManager = require(script.Parent.Parent.Effects.QualityManager)

local ATTRIBUTES = Constants.ENEMY_ATTRIBUTES
local HEAL_COLOR = Color3.fromRGB(240, 112, 232)
local POISON_COLOR = Color3.fromRGB(154, 224, 60)
local GUARD_COLOR = Color3.fromRGB(70, 140, 255)
local GOLD = Color3.fromRGB(255, 204, 80)
local ROAD_WIDTH = 10
local POISON_INTERVAL = 0.3

type Tracked = {
	model: Model,
	root: BasePart?,
	joint: Motor6D?,
	size: number,
	style: string,
	color: Color3,
	ability: BattleConfig.EnemyAbility?,
	phase: number, -- décalage de l'animation (les slimes ne bondissent pas tous ensemble)
	lean: number, -- inclinaison actuelle (lissée)
	lastPosition: Vector3?,
	guardZone: BasePart?,
	connections: { RBXScriptConnection },
}

local EnemyVisualsController = {}

local tracked: { [Model]: Tracked } = {}
local random = Random.new()
local poisonTimer = 0

local function groundOf(entry: Tracked, position: Vector3): Vector3
	return position - Vector3.new(0, entry.size / 2, 0)
end

local function onPulse(entry: Tracked)
	local root, ability = entry.root, entry.ability
	if root == nil or ability == nil then
		return
	end
	if ability.kind == "Heal" then
		BattleFx.wave(groundOf(entry, root.Position), HEAL_COLOR, ability.radius or 8)
		BattleFx.burst(root.Position, HEAL_COLOR, 8, entry.size * 0.12, 10)
	elseif ability.kind == "Court" then
		BattleFx.wave(groundOf(entry, root.Position), entry.color, entry.size * 1.6)
		BattleFx.burst(root.Position + Vector3.new(0, entry.size * 0.45, 0), GOLD, 14, 0.5, 16)
	else
		BattleFx.burst(root.Position, entry.color, 10, entry.size * 0.12, 14)
	end
end

local function track(instance: Instance)
	if not instance:IsA("Model") or tracked[instance] then
		return
	end
	local id = instance:GetAttribute(ATTRIBUTES.KIND)
	local size = instance:GetAttribute(ATTRIBUTES.SIZE)
	if typeof(id) ~= "string" or typeof(size) ~= "number" then
		return
	end
	local family = BossConfig.get(id)
	local kind = BattleConfig.ENEMY_KINDS[id]
	local modelId = if family then family.model elseif kind then kind.model else nil
	local def = if modelId then EnemyModelConfig.get(modelId) else nil
	if def == nil then
		return
	end
	local entry: Tracked = {
		model = instance,
		root = nil,
		joint = nil,
		size = size,
		style = def.style,
		color = Color3.fromHex(def.splash),
		ability = if family then family.ability elseif kind then kind.ability else nil,
		phase = random:NextNumber(),
		lean = 0,
		lastPosition = nil,
		guardZone = nil,
		connections = {},
	}
	tracked[instance] = entry
	table.insert(
		entry.connections,
		instance:GetAttributeChangedSignal(ATTRIBUTES.PULSE):Connect(function()
			onPulse(entry)
		end)
	)
end

local function untrack(instance: Instance)
	local entry = tracked[instance :: Model]
	if entry == nil then
		return
	end
	tracked[instance :: Model] = nil
	for _, connection in entry.connections do
		connection:Disconnect()
	end
	if entry.guardZone then
		entry.guardZone:Destroy()
	end
	-- Éclaté (ou absorbé, ou passé) : gerbe de gelée à sa dernière position
	local position = entry.lastPosition
	if position then
		BattleFx.burst(position, entry.color, if entry.size > 5 then 24 else 7, entry.size * 0.14, 16)
	end
end

local function updateGuardZone(entry: Tracked, root: BasePart, radius: number)
	local zone = entry.guardZone
	if zone == nil then
		local part = Instance.new("Part")
		part.Name = "GuardZone"
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part.Material = Enum.Material.Neon
		part.Color = GUARD_COLOR
		part.Transparency = 0.82
		part.Size = Vector3.new(ROAD_WIDTH, 0.1, radius * 2)
		part.Parent = Workspace
		entry.guardZone = part
		zone = part
	end
	(zone :: BasePart).CFrame = root.CFrame * CFrame.new(0, -entry.size / 2 + 0.12, 0)
end

local function animate(entry: Tracked, now: number, dt: number)
	local root = entry.root
	local joint = entry.joint
	if root == nil or joint == nil then
		-- Le contenu du modèle peut arriver après lui (streaming)
		local foundRoot = entry.model:FindFirstChild("Root")
		local foundJoint = foundRoot and foundRoot:FindFirstChild("BodyJoint")
		if
			foundRoot
			and foundRoot:IsA("BasePart")
			and foundJoint
			and foundJoint:IsA("Motor6D")
			and foundJoint.Part1
		then
			entry.root = foundRoot
			entry.joint = foundJoint
		end
		return
	end
	entry.lastPosition = root.Position
	local ability = entry.ability
	local active = entry.model:GetAttribute(ATTRIBUTES.ABILITY_ACTIVE) == true
	local rushing = active and ability ~= nil and ability.kind == "Rush"
	entry.lean += ((if rushing then 1 else 0) - entry.lean) * math.min(1, dt * 10)

	local lift, pitch, roll = 0, 0, 0
	if entry.style == "Hop" then
		-- Un bond : montée et chute, puis un court contact avec le sol
		local t = (now * (if entry.size > 5 then 1.1 else 1.8) + entry.phase) % 1
		local air = math.max(0, math.sin(t * math.pi * 1.25))
		lift = air * entry.size * 0.22
		pitch = math.cos(t * math.pi * 1.25) * 0.14 * math.sign(air)
	elseif entry.style == "Glide" then
		lift = math.abs(math.sin(now * 9 + entry.phase * 6)) * entry.size * 0.04
		roll = math.sin(now * 9 + entry.phase * 6) * 0.07
	else
		local s = math.sin(now * 3.2 + entry.phase * 6)
		lift = math.abs(s) * entry.size * 0.035
		roll = s * 0.05
	end
	-- Avant = -Z : un angle X négatif penche en avant
	joint.Transform = CFrame.new(0, lift, 0) * CFrame.Angles(pitch - entry.lean * 0.2, 0, roll)

	if rushing and random:NextNumber() < dt * 14 then
		BattleFx.burst(root.Position + root.CFrame.LookVector * -entry.size * 0.8, entry.color, 1, entry.size * 0.12, 5)
	end
	if ability and ability.kind == "Guard" and ability.radius then
		updateGuardZone(entry, root, ability.radius)
	end
end

local function onRenderStep(dt: number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local origin, limit = camera.CFrame.Position, QualityManager.getAnimationDistance()
	local now = os.clock()
	for _, entry in tracked do
		local root = entry.root
		if root == nil or (root.Position - origin).Magnitude <= limit then
			animate(entry, now, dt)
		else
			entry.lastPosition = nil -- trop loin : pas de gerbe à sa disparition
			if entry.guardZone then
				entry.guardZone:Destroy()
				entry.guardZone = nil
			end
		end
	end

	poisonTimer -= dt
	if poisonTimer <= 0 then
		poisonTimer = POISON_INTERVAL
		for _, base in CollectionService:GetTagged(Constants.TAGS.LANE_BASE) do
			if base:IsA("BasePart") and base:GetAttribute(ATTRIBUTES.POISONED) == true then
				BattleFx.bubble(base, POISON_COLOR)
			end
		end
	end
end

function EnemyVisualsController.init() end

function EnemyVisualsController.start()
	CollectionService:GetInstanceAddedSignal(Constants.TAGS.BATTLE_ENEMY):Connect(track)
	CollectionService:GetInstanceRemovedSignal(Constants.TAGS.BATTLE_ENEMY):Connect(untrack)
	for _, instance in CollectionService:GetTagged(Constants.TAGS.BATTLE_ENEMY) do
		track(instance)
	end
	RunService.RenderStepped:Connect(onRenderStep)
end

return EnemyVisualsController
