--!strict
-- CameraShake : secousse brève de la caméra locale (coup de queue, sabot qui frappe le sol...).
-- Purement visuel. Désactivable dans les Options (réglage cameraShake, confort / accessibilité).
-- La secousse est appliquée APRÈS les scripts de caméra de Roblox (BindToRenderStep, priorité Camera + 1),
-- puis retirée à la frame suivante : elle ne fait jamais dériver la caméra.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local MAX_OFFSET = 0.6 -- studs, pour une force de 1 à bout portant
local MAX_ROLL = math.rad(1.2) -- roulis maximal (rad), pour une force de 1
local FREQUENCY = 22 -- Hz approximatifs du tremblement
local BIND_NAME = "HookHuntersCameraShake"

local CameraShake = {}

local enabled = true
local strength = 0 -- force courante (0..1), décroît jusqu'à 0
local decayPerSecond = 3
local bound = false
local seed = math.random() * 100

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	if strength <= 0.001 or camera == nil then
		strength = 0
		RunService:UnbindFromRenderStep(BIND_NAME)
		bound = false
		return
	end
	local t = os.clock() * FREQUENCY
	local amount = strength * strength -- décroissance douce en fin de secousse
	local offset = Vector3.new(math.noise(t, seed), math.noise(t, seed + 7), 0) * MAX_OFFSET * 2 * amount
	local roll = math.noise(t, seed + 13) * MAX_ROLL * 2 * amount
	camera.CFrame = camera.CFrame * CFrame.new(offset) * CFrame.Angles(0, 0, roll)
	strength = math.max(0, strength - decayPerSecond * dt)
end

function CameraShake.setEnabled(value: boolean)
	enabled = value
	if not value then
		strength = 0
	end
end

function CameraShake.isEnabled(): boolean
	return enabled
end

-- Secousse venant d'un point du monde : force (0..1) atténuée avec la distance au personnage local,
-- nulle au-delà de `radius` studs. duration : durée approximative (s).
function CameraShake.impulse(position: Vector3, force: number, radius: number, duration: number?)
	if not enabled or force <= 0 then
		return
	end
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local camera = Workspace.CurrentCamera
	local listener = if root and root:IsA("BasePart")
		then root.Position
		elseif camera then camera.Focus.Position
		else nil
	if listener == nil then
		return
	end
	local distance = (listener - position).Magnitude
	if distance >= radius then
		return
	end
	local scaled = math.clamp(force, 0, 1) * (1 - distance / radius)
	if scaled <= strength then
		return -- une secousse plus forte est déjà en cours
	end
	strength = scaled
	decayPerSecond = strength / math.max(0.1, duration or 0.35)
	if not bound then
		bound = true
		RunService:BindToRenderStep(BIND_NAME, Enum.RenderPriority.Camera.Value + 1, step)
	end
end

return CameraShake
