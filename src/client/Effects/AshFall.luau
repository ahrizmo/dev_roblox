--!strict
-- AshFall : pluie de cendres et braises autour de la caméra, dans ce client seulement (monde dont SkyConfig a `ashFall`).
-- Coupée en effets réduits et sous un toit. Purement visuel : flocons petits et espacés, on voit toujours les monstres.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local QualityManager = require(script.Parent.QualityManager)

local AshFall = {}

local AREA = 90 -- studs, côté du carré de chute centré sur la caméra
local HEIGHT = 26 -- studs au-dessus de la caméra d'où tombent les flocons
local AHEAD = 18 -- le carré est avancé dans la direction du regard : moins de flocons perdus derrière
local ROOF_HEIGHT = 60
local ROOF_CHECK = 0.4 -- s
local ASH_RATE = 110
local EMBER_RATE = 14

type Fall = { ash: Part, embers: Part, emitters: { ParticleEmitter } }
local fall: Fall? = nil
local connection: RBXScriptConnection? = nil

local function newSource(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.new(AREA, 1, AREA)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	return part
end

local function build(): Fall
	local ash = newSource("AshFall")
	local flakes = Instance.new("ParticleEmitter")
	flakes.Enabled = false
	flakes.Rate = ASH_RATE
	flakes.EmissionDirection = Enum.NormalId.Bottom
	flakes.Speed = NumberRange.new(5, 9)
	flakes.Lifetime = NumberRange.new(5, 7)
	flakes.SpreadAngle = Vector2.new(14, 14)
	flakes.Acceleration = Vector3.new(0.5, 0, 0.3)
	flakes.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.26, 0.1),
		NumberSequenceKeypoint.new(1, 0.2, 0.08),
	})
	flakes.Color = ColorSequence.new(Color3.fromHex("b8aca6"), Color3.fromHex("7d7370"))
	flakes.LightInfluence = 0.5
	flakes.Rotation = NumberRange.new(0, 360)
	flakes.RotSpeed = NumberRange.new(-60, 60)
	flakes.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.2),
		NumberSequenceKeypoint.new(0.8, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	flakes.Parent = ash

	-- Braises : elles montent, rares, et s'éteignent en route
	local embers = newSource("AshEmbers")
	local sparks = Instance.new("ParticleEmitter")
	sparks.Enabled = false
	sparks.Rate = EMBER_RATE
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.Speed = NumberRange.new(4, 8)
	sparks.Lifetime = NumberRange.new(3, 5)
	sparks.SpreadAngle = Vector2.new(30, 30)
	sparks.Size = NumberSequence.new(0.22, 0)
	sparks.Color = ColorSequence.new(Color3.fromHex("ff9a3c"), Color3.fromHex("d8360c"))
	sparks.LightInfluence = 0
	sparks.LightEmission = 0.7
	sparks.Parent = embers
	return { ash = ash, embers = embers, emitters = { flakes, sparks } }
end

local function stop()
	if connection then
		connection:Disconnect()
		connection = nil
	end
	if fall then
		fall.ash:Destroy()
		fall.embers:Destroy()
		fall = nil
	end
end

local function start()
	local current = build()
	fall = current
	current.ash.Parent = Workspace
	current.embers.Parent = Workspace
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	local nextRoofCheck = 0
	local sheltered = false
	connection = RunService.Heartbeat:Connect(function()
		local camera = Workspace.CurrentCamera
		if camera == nil then
			return
		end
		local now = os.clock()
		local eye = camera.CFrame.Position
		if now >= nextRoofCheck then
			nextRoofCheck = now + ROOF_CHECK
			sheltered = Workspace:Raycast(eye, Vector3.new(0, ROOF_HEIGHT, 0), params) ~= nil
		end
		local falling = not sheltered and not QualityManager.isLow()
		for _, emitter in current.emitters do
			emitter.Enabled = falling
		end
		local look = camera.CFrame.LookVector
		local center = eye + Vector3.new(look.X, 0, look.Z) * AHEAD
		current.ash.CFrame = CFrame.new(center + Vector3.new(0, HEIGHT, 0))
		current.embers.CFrame = CFrame.new(center - Vector3.new(0, 12, 0))
	end)
end

function AshFall.setActive(active: boolean)
	if active == (fall ~= nil) then
		return
	end
	if active then
		start()
	else
		stop()
	end
end

return AshFall
