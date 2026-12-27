--!strict
-- RopeFx : effets des styles de corde (Boutique), en blocs lumineux : braises, vagues, voiles, cristaux, chaîne, galaxie.
-- Affichage seul, aucun effet sur le grappin. Mouvements : Modules/RopeMotion ; couleurs et réglages : PremiumConfig.
-- Sert au tir (GrappleVisual), à la scène de capture, à la cabine d'essayage du hub et aux vignettes de la Boutique.
-- Des pièces, pas des particules : l'effet reste visible en effets réduits, avec moins de blocs.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PremiumConfig = require(ReplicatedStorage.Shared.Config.PremiumConfig)
local QualityManager = require(script.Parent.QualityManager)
local RopeMotion = require(ReplicatedStorage.Shared.Modules.RopeMotion)

export type RopeFx = {
	-- points : tracé de la corde, du grappin vers le bout ; head : centre du halo (nil = pas de halo)
	update: (self: RopeFx, points: { Vector3 }, head: Vector3?) -> (),
	hide: (self: RopeFx) -> (),
	destroy: (self: RopeFx) -> (),
}

type Pool = { parts: { BasePart }, meshes: { SpecialMesh }, frames: { CFrame }, shades: { number } }

local RopeFx = {}

local SHADES = 12 -- couleurs calculées d'avance par palette
local BLOCK_SHARE: { [string]: number } = { full = 1, low = 0.45, minimal = 0.25 } -- part des blocs selon la qualité
local NEON_POWER, NEON_DIM = 1.2, 0.66 -- teintes du monde : contraste, puis luminosité
local HIDDEN = CFrame.new(0, -5000, 0)
local BURST_TIME = 0.6
local MAX_BURSTS = 4

local palettes: { [string]: { Color3 } } = {}
local bursts = 0

-- glow : dans le monde, le Neon éclaircit et délave ; on part donc de teintes plus sombres et plus franches.
local function paletteOf(style: PremiumConfig.Style, glow: boolean): { Color3 }
	local key = if glow then style.id else style.id .. "Flat"
	local known = palettes[key]
	if known then
		return known
	end
	local source = style.fx.palette
	local colors: { Color3 } = {}
	for i = 0, SHADES do
		local at = i / SHADES * (#source - 1)
		local low = math.min(math.floor(at), #source - 2)
		local a, b = source[low + 1], source[low + 2]
		local color = Color3.fromRGB(a[1], a[2], a[3]):Lerp(Color3.fromRGB(b[1], b[2], b[3]), at - low)
		if glow then
			color = Color3.new(color.R ^ NEON_POWER, color.G ^ NEON_POWER, color.B ^ NEON_POWER)
			color = Color3.new(color.R * NEON_DIM, color.G * NEON_DIM, color.B * NEON_DIM)
		end
		colors[i + 1] = color
	end
	palettes[key] = colors
	return colors
end

local function newPool(parent: Instance, count: number): Pool
	local pool: Pool = { parts = {}, meshes = {}, frames = {}, shades = {} }
	for i = 1, count do
		local part = Instance.new("Part")
		part.Name = "RopeBlock"
		part.Size = Vector3.one
		part.Material = Enum.Material.Neon
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.CFrame = HIDDEN
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Brick
		mesh.Parent = part
		part.Parent = parent
		pool.parts[i], pool.meshes[i], pool.frames[i], pool.shades[i] = part, mesh, HIDDEN, 0
	end
	return pool
end

local function setBlock(pool: Pool, index: number, frame: CFrame, size: Vector3, colors: { Color3 }, shade: number)
	pool.frames[index] = frame
	pool.meshes[index].Scale = size
	local step = math.clamp(math.floor(shade * SHADES + 0.5), 0, SHADES) + 1
	if pool.shades[index] ~= step then
		pool.shades[index] = step
		pool.parts[index].Color = colors[step]
	end
end

local function styleOf(styleId: string?): PremiumConfig.Style?
	return if styleId then PremiumConfig.STYLES[styleId] else nil
end

local function quantity(count: number): number
	return math.ceil(count * BLOCK_SHARE[QualityManager.getLevel()])
end

-- parent : dossier du monde ou WorldModel d'une vignette. nil si le joueur n'a pas de style de corde.
function RopeFx.new(parent: Instance, styleId: string?): RopeFx?
	local style = styleOf(styleId)
	if style == nil then
		return nil
	end
	local fx = style.fx
	local world = (parent:FindFirstAncestorWhichIsA("WorldRoot") or parent) :: WorldRoot
	local colors = paletteOf(style, world == Workspace)
	local count, haloCount = quantity(fx.blocks), quantity(fx.halo)
	local folder = Instance.new("Folder")
	folder.Name = "RopeFx"
	folder.Parent = parent
	local pool = newPool(folder, count + haloCount)
	local startedAt = os.clock()
	local shown = false

	local function move()
		world:BulkMoveTo(pool.parts, pool.frames, Enum.BulkMoveMode.FireCFrameChanged)
	end

	local self = {} :: RopeFx

	function self.hide(_self: RopeFx)
		if shown then
			shown = false
			for i = 1, #pool.frames do
				pool.frames[i] = HIDDEN
			end
			move()
		end
	end

	function self.update(_self: RopeFx, points: { Vector3 }, head: Vector3?)
		local last = #points
		local from, to = points[1], points[last]
		local span = to - from
		local length = span.Magnitude
		local camera = Workspace.CurrentCamera
		if
			length < 0.5
			or (
				world == Workspace
				and camera ~= nil
				and (camera.CFrame.Position - from).Magnitude > QualityManager.getAnimationDistance() + length
			)
		then
			self:hide()
			return
		end
		shown = true
		local time = os.clock() - startedAt
		local base = CFrame.lookAlong(Vector3.zero, span / length)
		for i = 1, count do
			local along, right, up, width, height, depth, spin, shade =
				RopeMotion.place(fx.motion, i, count, time, length)
			if width < 0.02 then
				pool.frames[i] = HIDDEN
				continue
			end
			local at = along * (last - 1)
			local segment = math.min(math.floor(at), last - 2)
			local center = points[segment + 1]:Lerp(points[segment + 2], at - segment)
			local frame = (base + center) * CFrame.new(right, up, 0) * CFrame.Angles(0, 0, spin)
			setBlock(pool, i, frame, Vector3.new(width, height, depth), colors, shade)
		end
		for i = 1, haloCount do
			local index = count + i
			if head == nil then
				pool.frames[index] = HIDDEN
				continue
			end
			local angle = i / haloCount * 2 * math.pi + time * fx.haloSpeed
			local radius = fx.haloRadius * (1 + 0.12 * math.sin(time * 6 + i))
			local size = 0.2 + 0.07 * math.sin(time * 9 + i * 2)
			local frame = (base + head)
				* CFrame.new(math.cos(angle) * radius, math.sin(angle) * radius, 0.25 * math.sin(angle * 2 + time * 3))
				* CFrame.Angles(0, 0, angle)
			setBlock(pool, index, frame, Vector3.new(size, size * 1.8, size), colors, i / haloCount)
		end
		move()
	end

	function self.destroy(_self: RopeFx)
		folder:Destroy()
	end

	return self
end

-- Éclat aux couleurs du style : un anneau de blocs qui s'ouvre et des débris. Se nettoie tout seul.
function RopeFx.burst(styleId: string?, position: Vector3, power: number)
	local style = styleOf(styleId)
	local camera = Workspace.CurrentCamera
	if
		style == nil
		or camera == nil
		or bursts >= MAX_BURSTS
		or (camera.CFrame.Position - position).Magnitude > QualityManager.getAnimationDistance()
	then
		return
	end
	bursts += 1
	local fx = style.fx
	local colors = paletteOf(style, true)
	local count = quantity(fx.burst * power)
	local ring = math.floor(count / 2)
	local folder = Instance.new("Folder")
	folder.Name = "RopeBurst"
	folder.Parent = Workspace
	local pool = newPool(folder, count)
	local facing = CFrame.lookAt(position, camera.CFrame.Position)
	local startedAt = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local t = (os.clock() - startedAt) / BURST_TIME
		if t >= 1 then
			connection:Disconnect()
			folder:Destroy()
			bursts -= 1
			return
		end
		local reach = 1 - (1 - t) ^ 3 -- part vite, puis freine
		for i = 1, count do
			local frame: CFrame, size: Vector3
			if i <= ring then
				local angle = i / ring * 2 * math.pi + t
				local radius = (0.5 + 2.6 * reach) * power
				frame = facing
					* CFrame.new(math.cos(angle) * radius, math.sin(angle) * radius, 0)
					* CFrame.Angles(0, 0, angle)
				size = Vector3.new(0.5 * (1 - t), 0.26, 0.2) * power * (1 - t * t)
			else
				local yaw = RopeMotion.hash(i, 1) * 2 * math.pi
				local rise = RopeMotion.hash(i, 2) * 1.6 - 0.6
				local far = (1.4 + 2.4 * RopeMotion.hash(i, 3)) * reach * power
				local offset = Vector3.new(math.cos(yaw), rise, math.sin(yaw)).Unit * far
				local fall = Vector3.yAxis * fx.lift * t * t
				frame = CFrame.new(position + offset + fall) * CFrame.Angles(t * 6 + i, i, t * 4)
				size = Vector3.one * 0.38 * (1 - t) * power
			end
			setBlock(pool, i, frame, size, colors, if i <= ring then t * 0.6 else t)
		end
		Workspace:BulkMoveTo(pool.parts, pool.frames, Enum.BulkMoveMode.FireCFrameChanged)
	end)
end

return table.freeze(RopeFx)
