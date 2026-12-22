--!strict
-- ParkourController : pièces spéciales des parcours, côté client (chaque joueur simule son propre personnage).
-- - ParkourBounce : champignon qui fait rebondir (Model dont le PrimaryPart est le chapeau ; attribut Power = vitesse
--   verticale en studs/s). Le chapeau s'écrase brièvement, en local.
-- Rien n'est envoyé au serveur : il valide lui-même les checkpoints à partir de la position (ParkourService), et un
-- rebond est purement vertical, donc SecurityService (vitesse horizontale) ne le gêne pas.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Constants = require(ReplicatedStorage.Shared.Constants)
local QualityManager = require(script.Parent.Parent.Effects.QualityManager)

local ParkourController = {}

local DEFAULT_POWER = 90
local FEET_TOLERANCE = 1.2 -- studs entre les pieds et le dessus du chapeau
local EDGE_TOLERANCE = 0.8 -- le pied dépasse du bord avant que le centre du corps n'en sorte
local COOLDOWN = 0.3 -- s : un seul rebond par contact
local SQUASH_DEPTH = 0.7
local SQUASH_TIME = 0.35
local SPORES = 14

type Pad = { model: Model, base: CFrame?, squashedAt: number }

local player = Players.LocalPlayer
local pads: { [Instance]: Pad } = {}
local lastBounce = -math.huge

local function addPad(instance: Instance)
	if instance:IsA("Model") and pads[instance] == nil then
		pads[instance] = { model = instance, base = nil, squashedAt = -math.huge }
	end
end

local function removePad(instance: Instance)
	pads[instance] = nil
end

local function bounce(pad: Pad, cap: BasePart, root: BasePart, humanoid: Humanoid)
	local power = pad.model:GetAttribute("Power")
	local speed = if typeof(power) == "number" then power else DEFAULT_POWER
	-- Freefall d'abord : au sol, l'Humanoid freinerait la vitesse verticale
	humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	local velocity = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(velocity.X, speed, velocity.Z)

	if pad.base == nil then
		pad.base = pad.model:GetPivot()
	end
	pad.squashedAt = os.clock()
	local spores = cap:FindFirstChildOfClass("ParticleEmitter")
	if spores then
		spores:Emit(QualityManager.burstCount(SPORES))
	end
end

local function animate(now: number)
	for _, pad in pads do
		local base = pad.base
		if base == nil then
			continue
		end
		local progress = (now - pad.squashedAt) / SQUASH_TIME
		if progress >= 1 then
			pad.model:PivotTo(base)
			pad.base = nil
		else
			pad.model:PivotTo(base - Vector3.new(0, math.sin(progress * math.pi) * SQUASH_DEPTH, 0))
		end
	end
end

local function step()
	local now = os.clock()
	animate(now)
	if now - lastBounce < COOLDOWN or player:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) == true then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root == nil or not root:IsA("BasePart") or humanoid == nil or humanoid.Health <= 0 then
		return
	end
	if root.AssemblyLinearVelocity.Y > 5 then
		return -- en train de monter (saut ou rebond)
	end
	-- R6 : HipHeight vaut 0, les jambes (2 studs) portent le corps
	local legs = if humanoid.RigType == Enum.HumanoidRigType.R6 then 2 else humanoid.HipHeight
	local feet = root.Position - Vector3.new(0, root.Size.Y / 2 + legs, 0)
	for _, pad in pads do
		local cap = pad.model.PrimaryPart -- nil tant que le chapeau n'est pas arrivé (StreamingEnabled)
		if cap == nil then
			continue
		end
		local offset = cap.CFrame:PointToObjectSpace(feet)
		local half = cap.Size / 2
		if
			math.abs(offset.X) <= half.X + EDGE_TOLERANCE
			and math.abs(offset.Z) <= half.Z + EDGE_TOLERANCE
			and math.abs(offset.Y - half.Y) <= FEET_TOLERANCE
		then
			lastBounce = now
			bounce(pad, cap, root, humanoid)
			return
		end
	end
end

function ParkourController.init() end

function ParkourController.start()
	local tag = Constants.TAGS.PARKOUR_BOUNCE
	CollectionService:GetInstanceAddedSignal(tag):Connect(addPad)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(removePad)
	for _, instance in CollectionService:GetTagged(tag) do
		addPad(instance)
	end
	RunService.Heartbeat:Connect(step)
end

return ParkourController
