--!strict
-- SandWind : sable porté par le vent autour de la caméra, dans ce client seulement (monde dont SkyConfig a `wind`).
-- Filets de sable et voiles de poussière en continu, puis une rafale de temps en temps. Coupé en effets réduits et
-- sous un toit (temple, tombeau, maison). Purement visuel : ne pousse personne et ne gêne pas la visée.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local QualityManager = require(script.Parent.QualityManager)

local SandWind = {}

local DIRECTION = Vector3.new(1, 0, -0.35).Unit
local UPWIND = 34 -- studs entre la caméra et la source, côté d'où vient le vent
local ROOF_HEIGHT = 60 -- studs au-dessus de la caméra où l'on cherche un toit
local ROOF_CHECK = 0.4 -- s
local GUST_EVERY = NumberRange.new(9, 16) -- s entre deux rafales
local GUST_TIME = 3.5 -- s
local CALM = { grains = 70, veil = 5 }
local GUST = { grains = 420, veil = 34 }

type Wind = { part: Part, grains: ParticleEmitter, veil: ParticleEmitter }
local wind: Wind? = nil
local connection: RBXScriptConnection? = nil

local function newEmitter(parent: Instance, speed: NumberRange, lifetime: NumberRange, color: string): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.EmissionDirection = Enum.NormalId.Front
	emitter.Speed = speed
	emitter.Lifetime = lifetime
	emitter.Color = ColorSequence.new(Color3.fromHex(color))
	emitter.LightInfluence = 0.6
	emitter.Parent = parent
	return emitter
end

local function build(): Wind
	local part = Instance.new("Part")
	part.Name = "SandWind"
	part.Size = Vector3.new(80, 22, 1)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false

	-- Grains étirés dans le sens du vent
	local grains = newEmitter(part, NumberRange.new(42, 60), NumberRange.new(1, 1.6), "ffe0a0")
	grains.Orientation = Enum.ParticleOrientation.VelocityParallel
	grains.Size = NumberSequence.new(0.7)
	grains.Squash = NumberSequence.new(-2.4) -- négatif = allongé dans le sens de la vitesse
	grains.SpreadAngle = Vector2.new(5, 3)
	grains.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.35),
		NumberSequenceKeypoint.new(0.8, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})

	-- Voiles de poussière très transparents : on voit toujours les monstres au travers
	local veil = newEmitter(part, NumberRange.new(22, 32), NumberRange.new(2.4, 3.4), "f2c27a")
	veil.Texture = "rbxasset://textures/particles/smoke_main.dds"
	veil.Size = NumberSequence.new(9, 18)
	veil.Rotation = NumberRange.new(0, 360)
	veil.RotSpeed = NumberRange.new(-20, 20)
	veil.SpreadAngle = Vector2.new(6, 4)
	veil.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.35, 0.72),
		NumberSequenceKeypoint.new(1, 1),
	})
	return { part = part, grains = grains, veil = veil }
end

local function stop()
	if connection then
		connection:Disconnect()
		connection = nil
	end
	if wind then
		wind.part:Destroy()
		wind = nil
	end
end

local function start()
	local current = build()
	wind = current
	current.part.Parent = Workspace
	local rng = Random.new()
	local nextGust = os.clock() + 3 -- une première rafale peu après l'arrivée
	local gustEnd = 0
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
			local params = RaycastParams.new()
			params.RespectCanCollide = true -- les palmes ne comptent pas comme un toit
			sheltered = Workspace:Raycast(eye, Vector3.new(0, ROOF_HEIGHT, 0), params) ~= nil
		end
		if now >= nextGust then
			gustEnd = now + GUST_TIME
			nextGust = gustEnd + rng:NextNumber(GUST_EVERY.Min, GUST_EVERY.Max)
		end
		local strength = if now < gustEnd then GUST else CALM
		local blowing = not sheltered and not QualityManager.isLow()
		current.grains.Rate = strength.grains
		current.veil.Rate = strength.veil
		current.grains.Enabled = blowing
		current.veil.Enabled = blowing
		local source = eye - DIRECTION * UPWIND + Vector3.new(0, 2, 0)
		current.part.CFrame = CFrame.lookAt(source, source + DIRECTION)
	end)
end

function SandWind.setActive(active: boolean)
	if active == (wind ~= nil) then
		return
	end
	if active then
		start()
	else
		stop()
	end
end

return SandWind
