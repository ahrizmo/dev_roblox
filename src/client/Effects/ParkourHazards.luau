--!strict
-- ParkourHazards : geysers et lave des parcours, simulés par chaque client pour son propre personnage (ParkourController).
-- - ParkourGeyser : Model dont le PrimaryPart est la dalle ; attributs Power (studs/s), Period, Active, Offset (s).
--   Pendant l'éruption, la dalle lance le joueur vers le haut. Pièces « Jet » : montrées pendant l'éruption seulement.
-- - ParkourLava : Model dont le PrimaryPart est la lave (sans collision). Period absent = mare, toujours brûlante ;
--   sinon rideau intermittent. Y toucher rejette le joueur en arrière (axe du Model) : aucun dégât, rien au serveur.
-- Vitesse horizontale du rejet bien en deçà du seuil de SecurityService.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CameraShake = require(script.Parent.CameraShake)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Culling = require(script.Parent.Culling)
local ParkourTiming = require(ReplicatedStorage.Shared.Modules.ParkourTiming)
local QualityManager = require(script.Parent.QualityManager)
local SoundPlayer = require(script.Parent.SoundPlayer)

local ParkourHazards = {}

local GEYSER_WARNING = 0.9 -- s de bouillonnement avant l'éruption
local LAVA_WARNING = 0.6
local FEET_TOLERANCE = 1.5
local LAUNCH_COOLDOWN = 0.5
local BURN_BACK = 18 -- studs/s
local BURN_UP = 42
local BURN_TIME = 0.35 -- s pendant lesquelles le recul l'emporte sur les commandes
local BURN_COOLDOWN = 0.7
local WARNING_VISIBILITY = 0.75 -- transparence locale d'un rideau qui va tomber
local BUBBLES = 8
local BURST = 26
local RUMBLE_DISTANCE = 70 -- studs : au-delà, un geyser est muet

type Hazard = {
	model: Model,
	geyser: boolean,
	period: number,
	active: number,
	offset: number,
	power: number,
	phase: ParkourTiming.Phase?,
}

local hazards: { [Instance]: Hazard } = {}
local lastLaunch = -math.huge
-- Au-delà de 260 studs, un geyser n'est mis à jour que de temps en temps
local nearbyHazards = Culling.nearby(hazards, function(hazard: Hazard): Vector3
	return hazard.model:GetPivot().Position
end, 260)
local lastBurn = -math.huge
local burnDirection = Vector3.zero

local function number(model: Instance, name: string, default: number): number
	local value = model:GetAttribute(name)
	return if typeof(value) == "number" then value else default
end

local function watch(tag: string, geyser: boolean)
	local function add(instance: Instance)
		if instance:IsA("Model") and hazards[instance] == nil then
			hazards[instance] = {
				model = instance,
				geyser = geyser,
				period = number(instance, "Period", 0),
				active = number(instance, "Active", 0),
				offset = number(instance, "Offset", 0),
				power = number(instance, "Power", 100),
				phase = nil,
			}
		end
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(instance)
		hazards[instance] = nil
	end)
	for _, instance in CollectionService:GetTagged(tag) do
		add(instance)
	end
end

local function setPhase(hazard: Hazard, phase: ParkourTiming.Phase)
	hazard.phase = phase
	local slab, camera = hazard.model.PrimaryPart, Workspace.CurrentCamera
	if hazard.geyser and phase ~= "Idle" and slab and camera then
		if (slab.Position - camera.CFrame.Position).Magnitude < RUMBLE_DISTANCE then
			SoundPlayer.play(if phase == "Active" then "GeyserErupt" else "GeyserRumble", slab)
		end
	end
	local hidden = if phase == "Active"
		then 0
		elseif phase == "Warning" and not hazard.geyser then WARNING_VISIBILITY
		else 1
	for _, part in hazard.model:GetDescendants() do
		if part:IsA("BasePart") and part.Name == "Jet" then
			part.LocalTransparencyModifier = hidden
		elseif part:IsA("ParticleEmitter") and phase ~= "Idle" then
			part:Emit(QualityManager.burstCount(if phase == "Active" then BURST else BUBBLES))
		end
	end
end

local function launch(hazard: Hazard, root: BasePart, humanoid: Humanoid)
	humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	local velocity = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(velocity.X, hazard.power, velocity.Z)
end

local function burn(hazard: Hazard, now: number, root: BasePart, humanoid: Humanoid)
	lastBurn = now
	local look = hazard.model:GetPivot().LookVector
	burnDirection = -Vector3.new(look.X, 0, look.Z).Unit
	humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	root.AssemblyLinearVelocity = burnDirection * BURN_BACK + Vector3.new(0, BURN_UP, 0)
	CameraShake.impulse(root.Position, 0.5, 20)
	SoundPlayer.play("LavaBurn", root)
end

local function isTouching(part: BasePart, feet: Vector3, margin: number): boolean
	local offset = part.CFrame:PointToObjectSpace(feet)
	local half = part.Size / 2
	return math.abs(offset.X) <= half.X + margin
		and math.abs(offset.Z) <= half.Z + margin
		and offset.Y >= -half.Y - 0.5
		and offset.Y <= half.Y + 0.3
end

-- Apparence, à chaque image : appelée même sans personnage.
function ParkourHazards.animate()
	local now = Workspace:GetServerTimeNow()
	for _, hazard in nearbyHazards() do
		local warning = if hazard.geyser then GEYSER_WARNING else LAVA_WARNING
		local phase = ParkourTiming.phase(now, hazard.period, hazard.active, warning, hazard.offset)
		if phase ~= hazard.phase and hazard.model.PrimaryPart then
			setPhase(hazard, phase)
		end
	end
end

-- Contact avec le personnage du joueur. `feet` : point au sol sous le personnage.
function ParkourHazards.touch(root: BasePart, humanoid: Humanoid, feet: Vector3)
	local now = os.clock()
	if now - lastBurn < BURN_TIME then
		local velocity = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = burnDirection * BURN_BACK + Vector3.new(0, velocity.Y, 0)
		return
	end
	for _, hazard in nearbyHazards() do
		local part = hazard.model.PrimaryPart
		if part == nil or hazard.phase ~= "Active" then
			continue
		end
		if hazard.geyser then
			local offset = part.CFrame:PointToObjectSpace(feet)
			if
				now - lastLaunch >= LAUNCH_COOLDOWN
				and math.abs(offset.X) <= part.Size.X / 2 + 0.5
				and math.abs(offset.Z) <= part.Size.Z / 2 + 0.5
				and math.abs(offset.Y - part.Size.Y / 2) <= FEET_TOLERANCE
			then
				lastLaunch = now
				launch(hazard, root, humanoid)
				return
			end
		elseif now - lastBurn >= BURN_COOLDOWN and isTouching(part, feet, 0.4) then
			burn(hazard, now, root, humanoid)
			return
		end
	end
end

function ParkourHazards.start()
	watch(Constants.TAGS.PARKOUR_GEYSER, true)
	watch(Constants.TAGS.PARKOUR_LAVA, false)
end

return ParkourHazards
