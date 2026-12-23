--!strict
-- BattleFx : effets locaux du champ de bataille (aucun remote envoyé, purement visuel).
-- - Destruction d'une base (BattleEvent "BaseDestroyed", vu par tous les joueurs proches) : éclair, cubes de débris
--   projetés, base masquée localement (LocalTransparencyModifier) jusqu'à "BaseRebuilt".
-- - Reconstruction : la base réapparaît avec quelques cubes qui montent.
-- - Effets des ennemis (EnemyVisualsController) : gerbe de cubes, onde au sol, boule de feu, bulles de poison.
-- Effets réduits (QualityManager) : moins de cubes. Rien au-delà de MAX_DISTANCE de la caméra.

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local QualityManager = require(script.Parent.QualityManager)

local MAX_DISTANCE = 350
local DEBRIS_COUNT = 26
local DEBRIS_LIFETIME = 2.5

local BattleFx = {}

local function nearCamera(position: Vector3): boolean
	local camera = Workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude <= MAX_DISTANCE
end

local function cube(position: Vector3, size: number, color: Color3, neon: boolean): Part
	local part = Instance.new("Part")
	part.Size = Vector3.one * size
	part.CFrame = CFrame.new(position)
	part.Color = color
	part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	return part
end

function BattleFx.baseDestroyed(base: BasePart)
	base.LocalTransparencyModifier = 1
	local center = base.Position
	if not nearCamera(center) then
		return
	end
	-- Éclair
	local flash = cube(center, 2, Color3.fromRGB(255, 170, 60), true)
	flash.Shape = Enum.PartType.Ball
	flash.Anchored = true
	flash.Transparency = 0.2
	flash.Parent = Workspace
	TweenService:Create(flash, TweenInfo.new(0.5), { Size = Vector3.one * 22, Transparency = 1 }):Play()
	Debris:AddItem(flash, 0.6)
	-- Débris aux couleurs de la base
	local random = Random.new()
	for _ = 1, QualityManager.burstCount(DEBRIS_COUNT) do
		local offset = Vector3.new(
			random:NextNumber(-0.5, 0.5) * base.Size.X,
			random:NextNumber(0, 0.5) * base.Size.Y,
			random:NextNumber(-0.5, 0.5) * base.Size.Z
		)
		local piece = cube(center + offset, random:NextNumber(0.6, 1.8), base.Color, random:NextNumber() < 0.2)
		piece.Anchored = false
		piece.AssemblyLinearVelocity =
			Vector3.new(random:NextNumber(-25, 25), random:NextNumber(25, 55), random:NextNumber(-25, 25))
		piece.AssemblyAngularVelocity = random:NextUnitVector() * 10
		piece.Parent = Workspace
		Debris:AddItem(piece, DEBRIS_LIFETIME)
	end
end

function BattleFx.baseRebuilt(base: BasePart)
	base.LocalTransparencyModifier = 0
	local center = base.Position
	if not nearCamera(center) then
		return
	end
	local random = Random.new()
	for _ = 1, QualityManager.burstCount(10) do
		local start = center
			+ Vector3.new(random:NextNumber(-0.5, 0.5) * base.Size.X, -1, random:NextNumber(-0.5, 0.5) * base.Size.Z)
		local piece = cube(start, 0.8, Color3.fromRGB(140, 255, 160), true)
		piece.Anchored = true
		piece.Parent = Workspace
		TweenService:Create(
			piece,
			TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = start + Vector3.new(0, 8, 0), Transparency = 1 }
		):Play()
		Debris:AddItem(piece, 0.9)
	end
end

-- Gerbe de `count` cubes lumineux (slime éclaté, capacité)
function BattleFx.burst(position: Vector3, color: Color3, count: number, size: number, speed: number)
	if not nearCamera(position) then
		return
	end
	local random = Random.new()
	for _ = 1, QualityManager.burstCount(count) do
		local piece = cube(position, size * random:NextNumber(0.6, 1.3), color, random:NextNumber() < 0.5)
		piece.Anchored = false
		piece.AssemblyLinearVelocity = Vector3.new(
			random:NextNumber(-1, 1) * speed,
			random:NextNumber(0.6, 1.6) * speed,
			random:NextNumber(-1, 1) * speed
		)
		piece.AssemblyAngularVelocity = random:NextUnitVector() * 8
		piece.Parent = Workspace
		TweenService:Create(piece, TweenInfo.new(0.7), { Size = Vector3.one * 0.05 }):Play()
		Debris:AddItem(piece, 0.7)
	end
end

-- Onde qui s'étend au sol jusqu'à `radius` studs
function BattleFx.wave(ground: Vector3, color: Color3, radius: number)
	if not nearCamera(ground) then
		return
	end
	local disc = Instance.new("Part")
	disc.Shape = Enum.PartType.Cylinder
	disc.Size = Vector3.new(0.12, 1, 1)
	disc.CFrame = CFrame.new(ground + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	disc.Color = color
	disc.Material = Enum.Material.Neon
	disc.Transparency = 0.4
	disc.Anchored = true
	disc.CanCollide = false
	disc.CanTouch = false
	disc.CanQuery = false
	disc.CastShadow = false
	disc.Parent = Workspace
	TweenService:Create(
		disc,
		TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.12, radius * 2, radius * 2), Transparency = 1 }
	):Play()
	Debris:AddItem(disc, 0.7)
end

-- Boule de feu brève (bombardier), de `radius` studs au plus
function BattleFx.blast(position: Vector3, radius: number)
	if not nearCamera(position) then
		return
	end
	local ball = cube(position, 1.5, Color3.fromRGB(255, 140, 40), true)
	ball.Shape = Enum.PartType.Ball
	ball.Anchored = true
	ball.Transparency = 0.25
	ball.Parent = Workspace
	TweenService:Create(
		ball,
		TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.one * radius * 1.3, Transparency = 1 }
	):Play()
	Debris:AddItem(ball, 0.4)
end

-- Bulles de poison qui montent d'une base
function BattleFx.bubble(base: BasePart, color: Color3)
	if not nearCamera(base.Position) then
		return
	end
	local random = Random.new()
	for _ = 1, QualityManager.burstCount(3) do
		local start = (base.CFrame * CFrame.new(
			random:NextNumber(-0.5, 0.5) * base.Size.X,
			base.Size.Y / 2,
			random:NextNumber(-0.5, 0.5) * base.Size.Z
		)).Position
		local piece = cube(start, random:NextNumber(0.4, 0.9), color, true)
		piece.Anchored = true
		piece.Transparency = 0.2
		piece.Parent = Workspace
		TweenService:Create(
			piece,
			TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = start + Vector3.new(0, 5, 0), Transparency = 1 }
		):Play()
		Debris:AddItem(piece, 1.1)
	end
end

return BattleFx
