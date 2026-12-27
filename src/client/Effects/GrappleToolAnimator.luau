--!strict
-- GrappleToolAnimator : anime localement le grappin en main de chaque joueur (modèles 3D de GrappleModelBuilder).
-- - griffes : légère respiration au repos, s'ouvrent au tir, se referment à l'accroche / au raté ;
-- - pièces lumineuses (attribut GrappleGlow) : pulsation douce, plus vive griffes ouvertes.
-- Skin de grappin porté : animé par SkinAnimator.
-- Purement visuel : chaque client écrit Motor6D.Transform et LocalTransparencyModifier chez lui.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local SkinAnimator = require(script.Parent.SkinAnimator)

local GrappleToolAnimator = {}

local OPEN_ANGLE = math.rad(32) -- ouverture maximale de chaque griffe
local IDLE_ANGLE = math.rad(3) -- amplitude de la respiration au repos
local IDLE_SPEED = 2.2
local OPEN_SPEED = 14 -- vitesse d'ouverture (lissage exponentiel)
local CLOSE_SPEED = 9
local GLOW_SPEED = 3
local GLOW_MIN_TRANSPARENCY = 0.3 -- transparence au creux de la pulsation
local MAX_DISTANCE = 120 -- au-delà, plus d'animation (mobile)

type Rig = {
	claws: { { motor: Motor6D, side: number } },
	glows: { BasePart },
}

local rigs: { [Tool]: Rig } = setmetatable({}, { __mode = "k" }) :: any
local openTarget: { [Player]: boolean } = {}
local openValue: { [Player]: number } = {}

local function getRig(tool: Tool): Rig?
	local cached = rigs[tool]
	if cached then
		return cached
	end
	if tool:GetAttribute("GrappleModel") == nil then
		return nil
	end
	local handle = tool:FindFirstChild("Handle")
	if handle == nil then
		return nil
	end
	local rig: Rig = { claws = {}, glows = {} }
	for _, child in handle:GetChildren() do
		local side = child:GetAttribute("ClawSide")
		if child:IsA("Motor6D") and typeof(side) == "number" then
			table.insert(rig.claws, { motor = child, side = side })
		end
	end
	for _, child in tool:GetChildren() do
		if child:IsA("BasePart") and child:GetAttribute("GrappleGlow") then
			table.insert(rig.glows, child)
		end
	end
	rigs[tool] = rig
	return rig
end

-- Monstre accroché (ou relâché) : les skins de grappin tirent dessus.
function GrappleToolAnimator.setHooked(shooter: Player, hooked: boolean)
	SkinAnimator.setState(shooter, openTarget[shooter] == true, hooked)
end

-- Ouvre (tir en vol) ou referme (accroche, raté, fin) les griffes du grappin de `shooter`.
function GrappleToolAnimator.setOpen(shooter: Player, open: boolean)
	openTarget[shooter] = open
	SkinAnimator.setState(shooter, open, false)
end

local function update(dt: number)
	local camera = Workspace.CurrentCamera
	local now = os.clock()
	for _, other in Players:GetPlayers() do
		local character = other.Character
		local tool = character and character:FindFirstChild(GrappleConfig.TOOL_NAME)
		if tool == nil or not tool:IsA("Tool") then
			continue
		end
		local handle = tool:FindFirstChild("Handle")
		if
			camera
			and handle
			and handle:IsA("BasePart")
			and (handle.Position - camera.CFrame.Position).Magnitude > MAX_DISTANCE
		then
			continue
		end
		if character and SkinAnimator.update(other, character, tool, dt) then
			continue
		end
		local rig = getRig(tool)
		if rig == nil then
			continue
		end

		local target = if openTarget[other] then 1 else 0
		local current = openValue[other] or 0
		local speed = if target > current then OPEN_SPEED else CLOSE_SPEED
		current += (target - current) * (1 - math.exp(-speed * dt))
		openValue[other] = current

		local phase = now * IDLE_SPEED + other.UserId % 7
		local idle = (math.sin(phase) * 0.5 + 0.5) * IDLE_ANGLE * (1 - current)
		local angle = idle + current * OPEN_ANGLE
		for _, claw in rig.claws do
			claw.motor.Transform = CFrame.Angles(0, 0, angle * claw.side)
		end

		local pulse = math.sin(now * GLOW_SPEED + other.UserId % 5) * 0.5 + 0.5
		local transparency = GLOW_MIN_TRANSPARENCY * (1 - pulse) * (1 - current)
		for _, part in rig.glows do
			part.LocalTransparencyModifier = transparency
		end
	end
end

function GrappleToolAnimator.start()
	RunService.PreSimulation:Connect(update)
	Players.PlayerRemoving:Connect(function(leaving: Player)
		openTarget[leaving] = nil
		openValue[leaving] = nil
	end)
end

return GrappleToolAnimator
