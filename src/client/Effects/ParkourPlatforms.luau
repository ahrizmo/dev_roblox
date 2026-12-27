--!strict
-- ParkourPlatforms : pièces mobiles des parcours hauts, simulées par chaque client pour son propre personnage
-- (ParkourController). Tout suit l'horloge du serveur (Modules/ParkourTiming) : même chose pour tous, aucun message.
-- - ParkourCloud (Îles célestes) : Model dont le PrimaryPart porte le joueur ; attributs Sway (studs), Period, Offset.
--   Il va et vient sur son axe X. Une pièce ancrée déplacée n'emmène personne : le joueur est déplacé avec elle.
-- - ParkourWind (Îles célestes) : volume invisible ; attributs Speed (studs/s vers son axe X), Period, Active, Offset.
-- - ParkourPhase (Dimension mystérieuse) : Model dont le PrimaryPart est la dalle ; attributs Period, Active, Offset.
--   Phase « Active » = dalle absente ; elle clignote avant de disparaître.
-- - ParkourIce (Montagnes glacées) : plaque de glace. Le frottement seul ne suffit pas (un Humanoid s'arrête en 2 studs) :
--   la vitesse horizontale suit les commandes avec retard. Jamais plus vite que la marche ou le sprint du joueur.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Constants = require(ReplicatedStorage.Shared.Constants)
local Culling = require(script.Parent.Culling)
local ParkourTiming = require(ReplicatedStorage.Shared.Modules.ParkourTiming)
local SoundPlayer = require(script.Parent.SoundPlayer)

local ParkourPlatforms = {}

local FEET_TOLERANCE = 1.2
local EDGE_TOLERANCE = 0.8
local PHASE_WARNING = 0.9 -- s de clignotement avant la disparition
local BLINK = 9 -- clignotements par seconde (x 2 pi)
local ABSENT = 0.88 -- transparence d'une dalle absente : sa place reste devinable
local ICE_GRIP = 3 -- par seconde : ~5 studs de glisse en marchant, ~9 en courant
local WIND_DISTANCE = 70 -- studs : au-delà, une rafale est muette
local NEARBY = 260 -- studs : au-delà, une pièce n'est mise à jour que de temps en temps (Culling)
local MAX_CARRY = 3 -- studs : au-delà (retour d'un onglet en pause), le joueur n'est pas emporté

type Cloud =
	{ model: Model, base: CFrame?, sway: number, period: number, offset: number, shift: number, moved: Vector3 }
type Wind = { part: BasePart, speed: number, period: number, active: number, offset: number, blowing: boolean? }
type Panel = { model: Model, period: number, active: number, offset: number, phase: ParkourTiming.Phase? }

local clouds: { [Instance]: Cloud } = {}
local winds: { [Instance]: Wind } = {}
local panels: { [Instance]: Panel } = {}
local ice: { [Instance]: BasePart } = {}
local glide: Vector3? = nil -- élan horizontal sur la glace (nil = pas sur la glace)

local nearbyClouds = Culling.nearby(clouds, function(cloud: Cloud): Vector3
	return (cloud.base or cloud.model:GetPivot()).Position
end, NEARBY)
local nearbyWinds = Culling.nearby(winds, function(wind: Wind): Vector3
	return wind.part.Position
end, NEARBY)
local nearbyPanels = Culling.nearby(panels, function(panel: Panel): Vector3
	return panel.model:GetPivot().Position
end, NEARBY)
local nearbyIce = Culling.nearby(ice, function(part: BasePart): Vector3
	return part.Position
end, NEARBY)

local function number(instance: Instance, name: string, default: number): number
	local value = instance:GetAttribute(name)
	return if typeof(value) == "number" then value else default
end

local function watch(tag: string, add: (Instance) -> (), list: { [Instance]: any })
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(instance)
		list[instance] = nil
	end)
	for _, instance in CollectionService:GetTagged(tag) do
		add(instance)
	end
end

local function setAbsence(panel: Panel, absence: number)
	for _, part in panel.model:GetDescendants() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = absence
		end
	end
end

-- Déplace nuages et dalles, à chaque image.
function ParkourPlatforms.animate()
	local now = Workspace:GetServerTimeNow()
	for _, cloud in nearbyClouds() do
		if cloud.model.PrimaryPart == nil then
			continue -- pas encore arrivé (StreamingEnabled)
		end
		local base = cloud.base or cloud.model:GetPivot()
		cloud.base = base
		local shift = cloud.sway * ParkourTiming.sway(now, cloud.period, cloud.offset)
		cloud.moved = base.RightVector * (shift - cloud.shift)
		cloud.shift = shift
		cloud.model:PivotTo(base + base.RightVector * shift)
	end
	for _, wind in nearbyWinds() do
		local blowing = ParkourTiming.phase(now, wind.period, wind.active, 0, wind.offset) == "Active"
		if blowing ~= wind.blowing then
			wind.blowing = blowing
			local gusts = wind.part:FindFirstChildOfClass("ParticleEmitter")
			if gusts then
				gusts.Enabled = blowing
			end
			local camera = Workspace.CurrentCamera
			if blowing and camera and (camera.CFrame.Position - wind.part.Position).Magnitude < WIND_DISTANCE then
				SoundPlayer.play("WindGust", wind.part)
			end
		end
	end
	for _, panel in nearbyPanels() do
		local slab = panel.model.PrimaryPart
		if slab == nil then
			continue
		end
		local phase = ParkourTiming.phase(now, panel.period, panel.active, PHASE_WARNING, panel.offset)
		if phase == "Warning" then
			setAbsence(panel, 0.35 + 0.35 * math.sin(now * BLINK * math.pi))
		elseif phase ~= panel.phase then
			setAbsence(panel, if phase == "Active" then ABSENT else 0)
		end
		if phase ~= panel.phase then
			slab.CanCollide = phase ~= "Active"
			panel.phase = phase
		end
	end
end

local function isOver(part: BasePart, feet: Vector3): boolean
	local offset = part.CFrame:PointToObjectSpace(feet)
	local half = part.Size / 2
	return math.abs(offset.X) <= half.X + EDGE_TOLERANCE
		and math.abs(offset.Z) <= half.Z + EDGE_TOLERANCE
		and math.abs(offset.Y - half.Y) <= FEET_TOLERANCE
end

local function slide(root: BasePart, humanoid: Humanoid, feet: Vector3, deltaTime: number)
	local onIce = false
	if humanoid.FloorMaterial ~= Enum.Material.Air then
		for _, part in nearbyIce() do
			if isOver(part, feet) then
				onIce = true
				break
			end
		end
	end
	if not onIce then
		glide = nil
		return
	end
	local velocity = root.AssemblyLinearVelocity
	local wanted = humanoid.MoveDirection * humanoid.WalkSpeed
	local current = glide or Vector3.new(velocity.X, 0, velocity.Z)
	local new = current:Lerp(wanted, 1 - math.exp(-ICE_GRIP * deltaTime))
	glide = new
	root.AssemblyLinearVelocity = Vector3.new(new.X, velocity.Y, new.Z)
end

-- Emporte le joueur : glace et nuage sous ses pieds, vent autour de lui. Appelé après animate.
function ParkourPlatforms.carry(root: BasePart, humanoid: Humanoid, feet: Vector3, deltaTime: number)
	slide(root, humanoid, feet, deltaTime)
	if root.AssemblyLinearVelocity.Y <= 5 then
		for _, cloud in nearbyClouds() do
			local part = cloud.model.PrimaryPart
			if part and isOver(part, feet) then
				if cloud.moved.Magnitude < MAX_CARRY then
					root.CFrame += cloud.moved
				end
				break
			end
		end
	end
	for _, wind in nearbyWinds() do
		if wind.blowing then
			local offset = wind.part.CFrame:PointToObjectSpace(root.Position)
			local half = wind.part.Size / 2
			if math.abs(offset.X) <= half.X and math.abs(offset.Y) <= half.Y and math.abs(offset.Z) <= half.Z then
				root.CFrame += wind.part.CFrame.RightVector * wind.speed * math.min(deltaTime, 0.1)
				break
			end
		end
	end
end

function ParkourPlatforms.start()
	watch(Constants.TAGS.PARKOUR_ICE, function(instance)
		if instance:IsA("BasePart") then
			ice[instance] = instance
		end
	end, ice)
	watch(Constants.TAGS.PARKOUR_CLOUD, function(instance)
		if instance:IsA("Model") and clouds[instance] == nil then
			clouds[instance] = {
				model = instance,
				base = nil,
				sway = number(instance, "Sway", 5),
				period = number(instance, "Period", 5),
				offset = number(instance, "Offset", 0),
				shift = 0,
				moved = Vector3.zero,
			}
		end
	end, clouds)
	watch(Constants.TAGS.PARKOUR_WIND, function(instance)
		if instance:IsA("BasePart") and winds[instance] == nil then
			winds[instance] = {
				part = instance,
				speed = number(instance, "Speed", 6),
				period = number(instance, "Period", 4),
				active = number(instance, "Active", 1.6),
				offset = number(instance, "Offset", 0),
				blowing = nil,
			}
		end
	end, winds)
	watch(Constants.TAGS.PARKOUR_PHASE, function(instance)
		if instance:IsA("Model") and panels[instance] == nil then
			panels[instance] = {
				model = instance,
				period = number(instance, "Period", 5),
				active = number(instance, "Active", 1.8),
				offset = number(instance, "Offset", 0),
				phase = nil,
			}
		end
	end, panels)
end

return ParkourPlatforms
