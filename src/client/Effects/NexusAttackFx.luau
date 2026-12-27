--!strict
-- NexusAttackFx : les cinq attaques longues d'Astral-Nexus (AttackConfig.COMBOS), d'après les planches du porteur. Local et
-- décoratif : cible, instant des dégâts et choix de l'attaque viennent du serveur (BattleShot).
-- - Canon : anneaux alignés devant le cœur, éclat puis grande orbe fissurée. - Hélice : rayon tenu, double hélice de cristal,
--   anneaux qui filent. - Jugement : colonne du ciel, dôme qui gonfle, explosion. - Anneaux : trois lancers en feu.
--   - Météore : pluie de cubes d'obsidienne, puis le grand cube.
-- Chaque coup dessine sa part et la prolonge un peu : le coup suivant reprend au même point (angles tirés de l'horloge), et
-- une attaque interrompue s'éteint seule. Pièces 3D réutilisées, une seule boucle, nombre plafonné selon la qualité.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CameraShake = require(script.Parent.CameraShake)
local NexusFxData = require(ReplicatedStorage.Shared.Config.NexusFxData)
local QualityConfig = require(ReplicatedStorage.Shared.Config.QualityConfig)
local QualityManager = require(script.Parent.QualityManager)
local SoundPlayer = require(script.Parent.SoundPlayer)

export type Cast = {
	owner: Model,
	core: BasePart, -- cœur de cristal du torse
	handL: BasePart,
	handR: BasePart,
	combo: string,
	beat: number,
	beats: number,
	area: number, -- rayon des dégâts de zone (studs)
	length: number, -- durée d'un coup (s)
	hit: number, -- secondes avant les dégâts
	target: BasePart?,
	to: Vector3, -- centre de la cible, suivie tant qu'elle existe
	ground: Vector3,
	start: number,
}

type Step = (BasePart, number, number) -> () -- pièce, avancée 0..1, secondes
type Piece = { part: BasePart, kind: string, start: number, life: number, step: Step }
type Look = { color: Color3?, clear: number?, dark: boolean? }

local TAU = 2 * math.pi
local HIDDEN = CFrame.new(0, -5000, 0)
local FLAT = CFrame.Angles(math.pi / 2, 0, 0) -- anneau couché au sol
local ALONG = CFrame.Angles(0, math.pi / 2, 0) -- cylindre (axe X) dans l'axe de visée
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)
local MAX_PIECES: { [QualityConfig.Level]: number } = { full = 420, low = 170, minimal = 80 }
local COUNT_FACTOR: { [QualityConfig.Level]: number } = { full = 1, low = 0.5, minimal = 0.3 }
local WARM_TIME = 20 -- s
local OVERLAP = 0.14 -- s : un coup déborde sur le suivant, jamais de trou

local WHITE = Color3.fromRGB(255, 238, 205)
local HOT = Color3.fromRGB(255, 176, 70)
local GOLD = Color3.fromRGB(226, 116, 14)
local FIRE = Color3.fromRGB(224, 58, 14)
local RED = Color3.fromRGB(186, 14, 30)
local PINK = Color3.fromRGB(184, 18, 74)
local OBSIDIAN = Color3.fromRGB(44, 32, 50)
local SMOKE = Color3.fromRGB(104, 78, 88)

local NexusAttackFx = {}

local folder: Folder? = nil
local free: { [string]: { BasePart } } = {}
local pieces: { Piece } = {}
local casts: { Cast } = {}
-- Gardés d'un coup à l'autre, par monstre
local beamAim: { [Model]: Vector3 } = setmetatable({}, { __mode = "k" }) :: any
local domeAt: { [Model]: Vector3 } = setmetatable({}, { __mode = "k" }) :: any

-- ---------------------------------------------------------------- Pièces

local function getFolder(): Folder
	local existing = folder
	if existing and existing.Parent then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = "NexusAttackFx"
	created.Parent = Workspace
	folder = created
	return created
end

local function newPart(kind: string): BasePart
	local templates = ReplicatedStorage:FindFirstChild(NexusFxData.FOLDER)
	local template = if templates then templates:FindFirstChild(kind) else nil
	local part: BasePart
	if template and template:IsA("MeshPart") then
		part = template:Clone()
	else
		local block = Instance.new("Part")
		block.Shape = if kind == "Rod"
			then Enum.PartType.Cylinder
			elseif kind == "Ball" then Enum.PartType.Ball
			else Enum.PartType.Block
		if kind == "Light" then
			local light = Instance.new("PointLight")
			light.Parent = block
		end
		part = block
	end
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false -- ne gêne ni la visée du grappin ni la fiche au survol
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = getFolder()
	return part
end

local function amount(count: number): number
	return math.max(1, math.round(count * COUNT_FACTOR[QualityManager.getLevel()]))
end

local function isFull(): boolean
	return QualityManager.getLevel() == "full"
end

local function random(min: number, max: number): number
	return min + math.random() * (max - min)
end

local function release(piece: Piece)
	piece.part.CFrame = HIDDEN
	piece.part.Transparency = 1
	if piece.kind == "Light" then
		(piece.part:FindFirstChildOfClass("PointLight") :: PointLight).Enabled = false
	end
	table.insert(free[piece.kind], piece.part)
end

local function draw(kind: string, look: Look, life: number, delay: number, step: Step)
	if #pieces >= MAX_PIECES[QualityManager.getLevel()] or life <= 0 then
		return
	end
	local pool = free[kind]
	if pool == nil then
		pool = {}
		free[kind] = pool
	end
	local part = table.remove(pool) or newPart(kind)
	local data = NexusFxData.PIECES[kind]
	-- Les pièces texturées (cristal, or, obsidienne) gardent leur matière ; le reste est une lueur, ou de la matière sombre
	if data == nil or data.glow then
		part.Material = if look.dark then Enum.Material.Slate else Enum.Material.Neon
		part.Color = look.color or WHITE
	end
	part.Transparency = 1
	part.CFrame = HIDDEN
	table.insert(pieces, { part = part, kind = kind, start = os.clock() + delay, life = life, step = step })
end

-- Place une pièce : taille d'origine × échelle
local function put(part: BasePart, kind: string, frame: CFrame, scale: number | Vector3, clear: number?)
	local data = NexusFxData.PIECES[kind]
	local size = if data then data.size else Vector3.one
	local wanted = if typeof(scale) == "number" then size * scale else size * (scale :: Vector3)
	part.Size = Vector3.new(math.max(0.02, wanted.X), math.max(0.02, wanted.Y), math.max(0.02, wanted.Z))
	part.CFrame = frame
	part.Transparency = clear or 0
end

local function follow(cast: Cast)
	local target = cast.target
	if target and target.Parent then
		local position = target.Position
		cast.to = position
		cast.ground = Vector3.new(position.X, cast.ground.Y, position.Z)
	end
end

local lastRender = os.clock()

local function onRender()
	local now = os.clock()
	local dt = now - lastRender
	lastRender = now
	for index = #casts, 1, -1 do
		local cast = casts[index]
		if now - cast.start > cast.length + OVERLAP then
			table.remove(casts, index)
		else
			follow(cast)
			-- Le rayon balaie d'une cible à l'autre au lieu de sauter
			local aim = beamAim[cast.owner]
			if aim then
				beamAim[cast.owner] = aim:Lerp(cast.to, math.min(1, dt * 14))
			end
		end
	end
	local index = 1
	while index <= #pieces do
		local piece = pieces[index]
		local t = now - piece.start
		if t >= piece.life then
			release(piece)
			pieces[index] = pieces[#pieces]
			pieces[#pieces] = nil
		else
			if t >= 0 then
				piece.step(piece.part, t / piece.life, t)
			end
			index += 1
		end
	end
end

-- ---------------------------------------------------------------- Courbes

local function clamp01(value: number): number
	return math.clamp(value, 0, 1)
end

local function outCubic(a: number): number
	return 1 - (1 - a) ^ 3
end

-- Dépasse un peu puis revient
local function outBack(a: number): number
	local back = a - 1
	return 1 + 2.7 * back ^ 3 + 1.7 * back ^ 2
end

-- Pleine taille, puis rétrécit jusqu'à disparaître
local function vanish(a: number, from: number): number
	return if a < from then 1 else math.max(0, 1 - ((a - from) / (1 - from)) ^ 2)
end

-- Refroidit : ambre vif, puis couleur, puis sombre
local function cooled(color: Color3, a: number): Color3
	if a < 0.12 then
		return HOT
	elseif a < 0.6 then
		return color
	end
	return color:Lerp(OBSIDIAN, (a - 0.6) * 1.2)
end

local function anywhere(): Vector3
	local y, angle = random(-1, 1), random(0, TAU)
	local flat = math.sqrt(1 - y * y)
	return Vector3.new(math.cos(angle) * flat, y, math.sin(angle) * flat)
end

local function flatAt(angle: number): Vector3
	return Vector3.new(math.cos(angle), 0, math.sin(angle))
end

local function lookAlong(position: Vector3, direction: Vector3): CFrame
	local up = if math.abs(direction.Unit.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	return CFrame.lookAlong(position, direction.Unit, up)
end

local function toCamera(position: Vector3): CFrame
	local camera = Workspace.CurrentCamera
	local offset = if camera then camera.CFrame.Position - position else Vector3.zAxis
	return if offset.Magnitude > 0.1 then lookAlong(position, offset) else CFrame.new(position)
end

-- Repère au cœur, tourné vers `point`, et distance
local function aimFrom(cast: Cast, point: Vector3): (CFrame, number)
	local from = cast.core.Position
	local path = point - from
	if path.Magnitude < 1 then
		path = cast.core.CFrame.LookVector
	end
	return lookAlong(from, path), path.Magnitude
end

-- ---------------------------------------------------------------- Briques communes

local function light(at: () -> Vector3, color: Color3, range: number, brightness: number, life: number, delay: number)
	if not isFull() then
		return
	end
	draw("Light", {}, life, delay, function(part, a)
		local point = part:FindFirstChildOfClass("PointLight") :: PointLight
		point.Enabled = true
		point.Color = color
		point.Range = range
		point.Brightness = brightness * (1 - a) ^ 1.5
		part.Size = Vector3.one * 0.05
		part.CFrame = CFrame.new(at())
		part.Transparency = 1
	end)
end

-- Étoile face à la caméra, qui éclate puis se referme
local function star(at: () -> Vector3, size: number, color: Color3, life: number, delay: number)
	local spin = random(-0.4, 0.4)
	draw("Star", { color = color }, life, delay, function(part, a)
		local s = size * (if a < 0.3 then outBack(a / 0.3) else vanish(a, 0.3))
		put(part, "Star", toCamera(at()) * CFrame.Angles(0, 0, spin + a * 0.7), Vector3.new(s, s, 0.5 * s))
		part.Color = WHITE:Lerp(color, clamp01(a * 1.6))
	end)
end

-- Cristaux projetés, pointe en avant, qui retombent
local function shards(center: Vector3, floor: number, count: number, reach: number, size: number, delay: number)
	for _ = 1, amount(count) do
		local direction = anywhere()
		direction = Vector3.new(direction.X, math.abs(direction.Y) * 0.8 + 0.1, direction.Z).Unit
		local velocity = direction * reach * random(1.6, 3)
		local s, life = size * random(0.5, 1.2), random(0.4, 0.7)
		draw("Shard", {}, life, delay, function(part, a, t)
			local position = center + velocity * t * (1 - 0.35 * a) - Vector3.new(0, 26 * t * t, 0)
			local heading = velocity - Vector3.new(0, 52 * t, 0)
			if position.Y < floor + 0.2 then
				position = Vector3.new(position.X, floor + 0.2, position.Z)
			end
			put(part, "Shard", lookAlong(position, heading) * CFrame.Angles(0, 0, t * 9), s * vanish(a, 0.6))
		end)
	end
end

-- Cubes d'obsidienne : retombent, rebondissent une fois
local function rubble(center: Vector3, floor: number, count: number, out: number, size: number, delay: number)
	for i = 1, amount(count) do
		local flat = flatAt(i / count * TAU + random(-0.3, 0.3)) * out * random(0.6, 1.4)
		local rise, s, life = random(16, 30), size * random(0.5, 1.2), random(0.55, 0.85)
		local drop = math.max(0.1, center.Y - floor)
		local landing = (rise + math.sqrt(rise * rise + 140 * drop)) / 70
		local spin = anywhere() * 11
		local ember = i % 3 == 0
		draw("Block", { color = if ember then FIRE else OBSIDIAN, dark = not ember }, life, delay, function(part, a, t)
			local y
			if t < landing then
				y = drop + rise * t - 35 * t * t
			else
				local after = t - landing
				y = math.max(0, rise * 0.4 * after - 35 * after * after)
			end
			local turn = math.min(t, landing + 0.1)
			local edge = s * vanish(a, 0.65)
			put(
				part,
				"Block",
				CFrame.new(
					Vector3.new(center.X, floor + y + edge / 2, center.Z)
						+ flat * math.min(t, landing + (t - landing) * 0.4)
				) * CFrame.Angles(spin.X * turn, spin.Y * turn, spin.Z * turn),
				edge
			)
		end)
	end
end

-- Étincelles : traits qui filent et raccourcissent
local function streaks(center: Vector3, count: number, reach: number, delay: number)
	for i = 1, amount(count) do
		local direction = anywhere()
		local far = reach * random(0.7, 1.3)
		local color = if i % 3 == 0 then PINK elseif i % 3 == 1 then GOLD else FIRE
		draw("Block", { color = color }, random(0.22, 0.4), delay, function(part, a)
			local thick = 0.2 * (1 - a) + 0.03
			put(
				part,
				"Block",
				lookAlong(center + direction * far * outCubic(a), direction),
				Vector3.new(thick, thick, far * 0.4 * (1 - a) + 0.05)
			)
			part.Color = cooled(color, a)
		end)
	end
end

-- Éclair brisé entre deux points, redessiné 18 fois par seconde
local function lightning(
	from: () -> Vector3,
	to: () -> Vector3,
	wide: number,
	color: Color3,
	life: number,
	delay: number
)
	local count = math.max(3, amount(8))
	local seed = random(0, 500)
	local function joint(i: number): Vector3
		local a, b = from(), to()
		local tick = math.floor(os.clock() * 18)
		local spread = if i == 0 or i == count then 0 else math.min(2.4, (b - a).Magnitude * 0.16)
		return a:Lerp(b, i / count)
			+ Vector3.new(
					math.noise(i * 3.7, tick * 1.3, seed),
					math.noise(i * 3.7, tick * 1.3, seed + 40),
					math.noise(i * 3.7, tick * 1.3, seed + 80)
				)
				* spread
				* 2
	end
	for i = 1, count do
		draw("Block", { color = color }, life, delay, function(part, a)
			local p, q = joint(i - 1), joint(i)
			local path = q - p
			if path.Magnitude < 0.01 then
				return
			end
			local w = wide * vanish(a, 0.4)
			put(part, "Block", lookAlong(p + path / 2, path), Vector3.new(w, w, path.Magnitude + w * 0.5))
		end)
	end
end

-- Onde : cercle lumineux qui s'ouvre et s'affine
local function shockwave(frame: CFrame, from: number, to: number, color: Color3, life: number, delay: number)
	draw("Halo", { color = color }, life, delay, function(part, a)
		local r = from + (to - from) * outCubic(a)
		put(part, "Halo", frame, Vector3.new(r, r, 8 * (1 - a) + 0.5), 0.15 + 0.85 * a * a)
		part.Color = WHITE:Lerp(color, clamp01(a * 3))
	end)
end

-- Cercle à rayons posé au sol
local function sunRing(at: () -> Vector3, radius: (number) -> number, color: Color3, life: number, delay: number)
	draw("SunRing", { color = color }, life, delay, function(part, a)
		local r = radius(a)
		put(
			part,
			"SunRing",
			CFrame.new(at() + Vector3.new(0, 0.18, 0)) * FLAT * CFrame.Angles(0, 0, os.clock() * 1.8),
			Vector3.new(r, r, 1.5)
		)
	end)
end

-- Couronne de cristaux qui jaillit du sol, puis y rentre
local function cluster(at: Vector3, radius: number, tall: number, life: number, delay: number)
	local turn = CFrame.Angles(0, random(0, TAU), 0)
	draw("Cluster", {}, life, delay, function(part, a, t)
		local grow = outBack(clamp01(t / 0.16)) * vanish(a, 0.72)
		local height = tall * grow
		put(
			part,
			"Cluster",
			CFrame.new(at + Vector3.new(0, 0.55 * height, 0)) * turn,
			Vector3.new(radius * (0.7 + 0.3 * grow), height, radius * (0.7 + 0.3 * grow))
		)
	end)
end

-- Fumée sombre en couronne, avec ses braises : volutes de blocs mats qui roulent, gonflent, puis se défont
local function smokeRing(at: Vector3, radius: number, size: number, delay: number)
	local count = amount(11)
	local each = if isFull() then 3 else 1
	for i = 1, count do
		local direction = flatAt(i / count * TAU + random(-0.12, 0.12))
		local fat, rise = size * random(0.7, 1.1), random(1.8, 4)
		for k = 1, each do
			local offset = anywhere() * fat * 0.42 * (k - 1)
			local tint = SMOKE:Lerp(OBSIDIAN, random(0, 0.75))
			local roll = random(-3, 3)
			local edge = fat * (1 - 0.18 * (k - 1))
			draw("Block", { color = tint, dark = true }, random(0.5, 0.85), delay + 0.02 * k, function(part, a)
				local go = outCubic(a)
				put(
					part,
					"Block",
					CFrame.new(
						at + direction * radius * (0.45 + 0.6 * go) + offset + Vector3.new(0, 0.7 + rise * go, 0)
					) * CFrame.Angles(i + roll * go, k + roll * go, i * 0.7),
					edge * outBack(clamp01(a * 4)) * vanish(a, 0.3) * 0.8
				)
				part.Color = if a < 0.1 then GOLD elseif a < 0.2 then FIRE else tint
			end)
		end
		if isFull() then
			local around = direction * radius * random(0.6, 1.15)
			local ember = if i % 3 == 0 then GOLD else FIRE
			draw("Block", { color = ember }, random(0.6, 1), delay + 0.08, function(part, a)
				put(
					part,
					"Block",
					CFrame.new(at + around + Vector3.new(0, 1 + 6 * a, 0)) * CFrame.Angles(a * 5, i, 0),
					0.34 * vanish(a, 0.4)
				)
			end)
		end
	end
end

-- Explosion de cristaux : éclair, fleur de cristal qui dépasse puis se rétracte, onde, éclats
local function blast(center: Vector3, floor: number, radius: number, facing: Vector3)
	local fixed = function()
		return center
	end
	draw("Ball", { color = WHITE }, 0.16, 0, function(part, a)
		put(part, "Ball", CFrame.new(center), radius * (0.7 + 0.9 * a) * vanish(a, 0.5), 0.1)
	end)
	star(fixed, radius * 1.9, GOLD, 0.34, 0)
	for i = 1, 2 do
		local turn = CFrame.Angles(random(0, TAU), random(0, TAU), random(0, TAU))
		draw("Burst", {}, 0.5 + 0.1 * i, (i - 1) * 0.04, function(part, a)
			local s = radius * (if i == 1 then 1.05 else 0.78) * outBack(clamp01(a / 0.25)) * vanish(a, 0.5)
			put(part, "Burst", CFrame.new(center) * turn * CFrame.Angles(0, a * 0.5, 0), s)
		end)
	end
	-- cœur incandescent, visible entre les cristaux
	draw("Cracks", { color = FIRE }, 0.42, 0, function(part, a)
		put(
			part,
			"Cracks",
			CFrame.new(center) * CFrame.Angles(a * 2, a * 3, 0),
			radius * (0.35 + 0.5 * outCubic(a)) * vanish(a, 0.5)
		)
		part.Color = cooled(FIRE, a)
	end)
	shockwave(lookAlong(center, facing), radius * 0.4, radius * 1.7, GOLD, 0.38, 0.02)
	shards(center, floor, radius * 2.6, radius * 2.4, 0.3 + radius * 0.16, 0)
	streaks(center, 6 + radius * 2, radius * 2, 0)
	light(fixed, FIRE, 12 + radius * 4, 5, 0.45, 0)
	SoundPlayer.play("NexusCrystal", center)
end

-- Énergie aspirée vers le cœur avant de tirer
local function charge(cast: Cast, life: number, power: number)
	local at = function()
		return cast.core.Position + cast.core.CFrame.LookVector * 1.4
	end
	for i = 1, amount(9) do
		local direction, far = anywhere(), random(3.5, 6) * power
		local crystal = i % 2 == 0
		draw(
			if crystal then "Shard" else "Block",
			{ color = if i % 3 == 0 then PINK else GOLD },
			life * random(0.7, 1),
			0,
			function(part, a)
				local go = a * a
				local position = at() + CFrame.Angles(0, a * 2.4, 0) * (direction * far * (1 - go))
				local s = math.sin(math.pi * math.min(1, a * 1.1)) * power
				if crystal then
					put(part, "Shard", lookAlong(position, at() - position + Vector3.new(0, 0.01, 0)), 0.42 * s)
				else
					put(part, "Block", CFrame.new(position) * CFrame.Angles(a * 8, i, 0), 0.3 * s)
				end
			end
		)
	end
	for i = 1, 2 do
		draw("Halo", { color = if i == 1 then PINK else GOLD }, life * 0.6, life * 0.2 * i, function(part, a)
			local r = (4.2 * (1 - a) ^ 1.4 + 0.3) * power
			put(part, "Halo", toCamera(at()), Vector3.new(r, r, 3), 0.75 - 0.6 * a)
		end)
	end
	star(at, 2.4 * power, PINK, life * 1.15, life * 0.2)
	light(at, PINK, 14, 2.5, life * 1.2, 0)
	SoundPlayer.play("NexusCharge", cast.core)
end

-- `action` au moment des dégâts, sur la dernière position de la cible
local function onHit(cast: Cast, action: () -> ())
	task.delay(math.max(0, cast.hit), action)
end

-- Anneau au sol qui s'arrête sur le bord exact de la zone touchée
local function areaRing(cast: Cast)
	if cast.area <= 0 then
		return
	end
	onHit(cast, function()
		local frame = CFrame.new(cast.ground + Vector3.new(0, 0.3, 0)) * FLAT
		draw("Halo", { color = GOLD }, 0.5, 0, function(part, a)
			local r = cast.area * outCubic(math.min(1, a * 1.8))
			put(part, "Halo", frame, Vector3.new(r, r, 4), clamp01((a - 0.55) / 0.45))
		end)
	end)
end

-- ---------------------------------------------------------------- 1. Canon

local function cannonRings(cast: Cast)
	local final = cast.beat == cast.beats
	local life = cast.length * (if final then 0.95 else 1) + OVERLAP
	local fire = cast.hit * 0.6
	local rings = {
		{ kind = "Segments", place = 0.2, max = 3.4, radius = 1.9, spin = 3.4 },
		{ kind = "Ring", place = 0.34, max = 6, radius = 3, spin = -2 },
		{ kind = "Cog", place = 0.46, max = 8.4, radius = 2.2, spin = 2.8 },
	}
	for i, ring in rings do
		draw(ring.kind, {}, life, 0, function(part, a, t)
			local frame, distance = aimFrom(cast, cast.to)
			local open = if cast.beat == 1 then outBack(clamp01((t - 0.05 * i) / 0.18)) else 1
			local kick = 0
			if final then
				open *= 1 - 0.22 * clamp01(t / fire) + 0.5 * outCubic(clamp01((t - fire) / 0.12))
				open *= vanish(a, 0.7)
				kick = 1.6 * math.max(0, 1 - math.abs(t - fire - 0.04) / 0.1)
			else
				open *= 1 - 0.12 * math.max(0, 1 - math.abs(t - cast.hit * 0.45) / 0.08)
				open *= vanish(a, 0.9)
			end
			local z = math.min(ring.max, distance * ring.place) - kick
			put(
				part,
				ring.kind,
				frame * CFrame.new(0, 0, -z) * CFrame.Angles(0, 0, os.clock() * ring.spin),
				Vector3.new(ring.radius, ring.radius, ring.radius * 1.2) * math.max(0, open)
			)
		end)
	end
end

local function cannonSmall(cast: Cast)
	local fire = cast.hit * 0.45
	charge(cast, fire, 1)
	task.delay(fire, function()
		SoundPlayer.play("NexusCannon", cast.core)
	end)
	local flight = cast.hit - fire
	for i = 1, 5 do -- cristal et sa traîne
		local lag = (i - 1) * 0.09
		draw(
			if i == 1 then "Shard" else "Block",
			{ color = if i % 2 == 0 then GOLD else PINK },
			flight * (1 + lag),
			fire,
			function(part, a)
				local frame, distance = aimFrom(cast, cast.to)
				local go = clamp01(a * (1 + lag) - lag)
				local place = frame * CFrame.new(0, 0, -distance * go)
				if i == 1 then
					put(part, "Shard", place * CFrame.Angles(0, 0, a * 14), Vector3.new(2.2, 2.2, 1.9))
				else
					put(
						part,
						"Block",
						place * CFrame.Angles(0, 0, a * 9 + i),
						Vector3.new(0.7, 0.7, 2.6) * (1 - 0.17 * i)
					)
				end
			end
		)
	end
	onHit(cast, function()
		blast(cast.to, cast.ground.Y, 2.4, cast.core.Position - cast.to)
	end)
end

local function cannonOrb(cast: Cast)
	local fire = cast.hit * 0.6
	local flight = cast.hit - fire
	charge(cast, fire, 1.25)
	local function place(t: number): CFrame
		local frame, distance = aimFrom(cast, cast.to)
		local rest = math.min(9.5, distance * 0.52)
		local go = clamp01((t - fire) / flight)
		return frame * CFrame.new(0, 0, -(rest + (distance - rest) * go * go))
	end
	local function radius(t: number): number
		return 2.3 * outBack(clamp01(t / fire)) + 0.12 * math.sin(t * 60) * clamp01(t / fire)
	end
	draw("Orb", {}, cast.hit, 0, function(part, _a, t)
		put(part, "Orb", place(t) * CFrame.Angles(t * 5, t * 7, 0), radius(t))
	end)
	draw("Cracks", { color = GOLD }, cast.hit, 0, function(part, _a, t)
		put(part, "Cracks", place(t) * CFrame.Angles(t * 5, t * 7, 0), radius(t) * 1.03)
		part.Color = GOLD:Lerp(WHITE, 0.5 + 0.5 * math.sin(t * 45))
	end)
	for i = 1, 2 do -- croissants de feu autour de l'orbe
		draw("Flame", { color = if i == 1 then FIRE else PINK }, cast.hit, 0, function(part, _a, t)
			local r = radius(t) * 1.4
			put(
				part,
				"Flame",
				place(t) * CFrame.Angles(0.9 * (i * 2 - 3), 0.5, t * (if i == 1 then 13 else -11)),
				Vector3.new(r, r, r * 0.9)
			)
		end)
	end
	for i = 1, amount(3) do -- arcs électriques, du cœur à l'orbe puis aux anneaux
		lightning(function()
			return cast.core.Position
		end, function()
			local at = place(os.clock() - cast.start)
			return at.Position + at.RightVector * (i - 2) * 1.6
		end, 0.22, if i == 2 then WHITE else PINK, fire, 0)
	end
	for i = 1, amount(6) do -- sillage : cercles laissés sur le trajet
		local at = fire + flight * (i / 7)
		task.delay(at, function()
			shockwave(place(at), 1.2, 2.8, if i % 2 == 0 then FIRE else GOLD, 0.32, 0)
		end)
	end
	task.delay(fire, function()
		SoundPlayer.play("NexusCannon", cast.core)
		star(function()
			return cast.core.Position
		end, 4, GOLD, 0.25, 0)
	end)
	onHit(cast, function()
		local ground = cast.ground
		blast(cast.to, ground.Y, 5, cast.core.Position - cast.to)
		sunRing(function()
			return ground
		end, function(a)
			return (2.5 + 4 * outCubic(a)) * vanish(a, 0.6)
		end, GOLD, 0.6, 0)
		rubble(cast.to, ground.Y, 9, 11, 0.8, 0)
		smokeRing(ground, 5, 1.9, 0.08)
		CameraShake.impulse(cast.to, 0.35, 45, 0.35)
		SoundPlayer.play("NexusBlast", cast.to)
	end)
end

-- ---------------------------------------------------------------- 2. Hélice

local function helix(cast: Cast)
	local first, final = cast.beat == 1, cast.beat == cast.beats
	local opens = if first then cast.hit * 0.55 else 0
	if first or beamAim[cast.owner] == nil then
		beamAim[cast.owner] = cast.to
	end
	if first then
		charge(cast, opens, 1.1)
	end
	local life = (if final then cast.length * 0.8 else cast.length + OVERLAP) - opens
	task.delay(opens, function()
		SoundPlayer.play("NexusBeam", cast.core)
	end)
	-- Ouverture (0..1) et longueur atteinte
	local function flow(a: number, t: number): (number, number)
		local width = vanish(a, 0.82)
		local reach = 1
		if first then
			reach = clamp01(t / math.max(0.05, cast.hit - opens))
			width *= outBack(clamp01(t / 0.12))
		end
		return width, reach
	end
	local function path(): (CFrame, number)
		local frame, distance = aimFrom(cast, beamAim[cast.owner] or cast.to)
		return frame * CFrame.new(0, 0, -1.6), math.max(1, distance - 1.6)
	end

	local layers = { { 0.95, WHITE, 0 }, { 1.7, FIRE, 0.45 }, { 2.5, PINK, 0.72 } }
	for i, layer in layers do
		if i < 3 or isFull() then
			draw("Rod", { color = layer[2] :: Color3 }, life, opens, function(part, a, t)
				local frame, distance = path()
				local width, reach = flow(a, t)
				local wide = (layer[1] :: number) * width * (1 + 0.1 * math.sin(os.clock() * 38 + i))
				put(
					part,
					"Rod",
					frame * CFrame.new(0, 0, -distance * reach / 2) * ALONG,
					Vector3.new(distance * reach, wide, wide),
					layer[3] :: number
				)
			end)
		end
	end
	-- Double hélice de cristal qui avance en tournant
	local tiles = if isFull() then 11 else 6
	for i = 1, tiles do
		draw("Helix", {}, life, opens, function(part, a, t)
			local frame, distance = path()
			local width, reach = flow(a, t)
			local long = distance / (tiles - 1)
			local z = (i - 1) * long + (os.clock() * 16) % long - long / 2
			if z > distance * reach or z < 0 then
				part.Transparency = 1
				return
			end
			put(
				part,
				"Helix",
				frame * CFrame.new(0, 0, -z) * CFrame.Angles(0, 0, os.clock() * 5),
				Vector3.new(1.65 * width, 1.65 * width, long / 2)
			)
		end)
	end
	-- Anneaux d'or enfilés sur le rayon, qui filent vers la cible
	local kinds = { "Cog", "Ring", "Segments", "Cog", "Ring" }
	for i, kind in kinds do
		if i <= amount(#kinds) then
			draw(kind, {}, life, opens, function(part, a, t)
				local frame, distance = path()
				local width, reach = flow(a, t)
				local go = (os.clock() * 0.75 + i / #kinds) % 1
				local r = (2.8 + 0.5 * math.sin(i * 2.4)) * width * math.min(1, math.sin(math.pi * go) * 2.4)
				if go > reach then
					r = 0
				end
				put(
					part,
					kind,
					frame
						* CFrame.new(0, 0, -distance * go)
						* CFrame.Angles(
							0.25 * math.sin(i * 1.7),
							0.3 * math.cos(i * 2.1),
							os.clock() * (if i % 2 == 0 then 4 else -3)
						),
					r
				)
			end)
		end
	end
	-- Bouche du rayon : sphère fissurée dans un gyroscope d'or
	draw("Ball", { color = WHITE }, life, opens, function(part, a, t)
		local width = flow(a, t)
		put(part, "Ball", path(), 2.3 * width * (1 + 0.08 * math.sin(t * 50)))
	end)
	draw("Cracks", { color = PINK }, life, opens, function(part, a, t)
		put(part, "Cracks", path() * CFrame.Angles(t * 4, t * 6, 0), 1.7 * (flow(a, t)))
	end)
	for i = 1, 2 do
		draw("Cog", {}, life, opens, function(part, a, t)
			local turn = os.clock() * (if i == 1 then 3 else -2.4)
			put(part, "Cog", path() * CFrame.Angles(turn, i * 1.2, turn * 0.7), (1.9 + 0.6 * i) * (flow(a, t)))
		end)
	end
	-- Point de contact : cristaux qui bouillonnent, gerbes continues
	local contact = math.max(0, if first then cast.hit - opens else 0)
	draw("Burst", {}, life - contact, opens + contact, function(part, a, t)
		local at = beamAim[cast.owner] or cast.to
		local s = 1.9 * (flow(a, 1)) * (0.85 + 0.25 * math.noise(t * 14, 0.5))
		put(part, "Burst", CFrame.new(at) * CFrame.Angles(t * 7, t * 5, 0), s)
	end)
	for i = 1, amount(9) do
		local delay = opens + contact + (life - contact) * (i - 1) / 9
		task.delay(delay, function()
			streaks(beamAim[cast.owner] or cast.to, 3, 6, 0)
		end)
	end
	light(function()
		return beamAim[cast.owner] or cast.to
	end, FIRE, 20, 3.5, life, opens)
	for i = 1, amount(2) do
		lightning(function()
			return cast.core.Position
		end, function()
			return beamAim[cast.owner] or cast.to
		end, 0.2, if i == 1 then GOLD else PINK, life, opens + contact)
	end
	onHit(cast, function()
		local at, ground = cast.to, cast.ground
		blast(at, ground.Y, if final then 5 else 1.8 + 0.5 * cast.beat, cast.core.Position - at)
		if final then
			cluster(ground, 3.6, 4.2, 0.7, 0.03)
			rubble(at, ground.Y, 8, 10, 0.7, 0)
			CameraShake.impulse(at, 0.35, 45, 0.35)
			SoundPlayer.play("NexusBlast", at)
		end
	end)
end

-- ---------------------------------------------------------------- 3. Jugement

local DOME = 4.7 -- rayon du dôme (studs)

local function judgmentColumn(cast: Cast)
	local hit = cast.hit
	charge(cast, hit * 0.8, 1)
	local under = function()
		return cast.ground
	end
	sunRing(under, function(a)
		return 4.6 + 5 * (1 - outCubic(clamp01(a / 0.4))) - 0.4 * a
	end, FIRE, cast.length + OVERLAP, 0)
	draw("Rod", { color = PINK }, hit, 0, function(part, a) -- fil de visée
		put(
			part,
			"Rod",
			CFrame.new(cast.ground + Vector3.new(0, 32, 0)) * UPRIGHT,
			Vector3.new(64, 0.12 + 0.2 * a, 0.12 + 0.2 * a),
			0.3
		)
	end)
	local fall = 0.07
	local layers = { { 1.3, WHITE, 0 }, { 2.5, RED, 0.3 }, { 3.7, PINK, 0.7 } }
	for i, layer in layers do
		if i < 3 or isFull() then
			draw(
				"Rod",
				{ color = layer[2] :: Color3 },
				cast.length - hit + 0.24 + fall,
				hit - fall,
				function(part, a, t)
					local drop = clamp01(t / fall)
					local wide = (layer[1] :: number)
						* vanish(a, 0.45)
						* (1 + 0.12 * math.sin(t * 48 + i))
						* (1 + 0.7 * math.max(0, 1 - math.abs(t - fall) / 0.07))
					local high = 64 * drop
					put(
						part,
						"Rod",
						CFrame.new(cast.ground + Vector3.new(0, 64 - high / 2, 0)) * UPRIGHT,
						Vector3.new(high, wide, wide),
						layer[3] :: number
					)
				end
			)
		end
	end
	onHit(cast, function()
		local at, ground = cast.to, cast.ground
		cluster(ground, 3.1, 3.6, cast.length - hit + cast.length * 0.5, 0)
		star(function()
			return at
		end, 5, GOLD, 0.35, 0)
		shockwave(CFrame.new(ground + Vector3.new(0, 0.3, 0)) * FLAT, 1.5, 7.5, GOLD, 0.42, 0)
		rubble(ground + Vector3.new(0, 0.6, 0), ground.Y, 11, 9, 0.75, 0)
		shards(ground + Vector3.new(0, 1, 0), ground.Y, 8, 7, 0.65, 0)
		streaks(at, 10, 7, 0)
		light(under, RED, 28, 6, 0.5, 0)
		CameraShake.impulse(at, 0.3, 45, 0.3)
		SoundPlayer.play("NexusStrike", at)
	end)
end

-- Dôme de cristal : swell(t) = rayon
local function dome(at: () -> Vector3, swell: (number) -> number, heat: (number) -> number, life: number)
	draw("Dome", {}, life, 0, function(part, _a, t)
		local r = swell(t)
		put(part, "Dome", CFrame.new(at() + Vector3.new(0, r * 0.5, 0)) * CFrame.Angles(0, os.clock() * 0.5, 0), r)
	end)
	draw("DomeCracks", { color = GOLD }, life, 0, function(part, _a, t)
		local r = swell(t)
		put(
			part,
			"DomeCracks",
			CFrame.new(at() + Vector3.new(0, r * 0.52, 0)) * CFrame.Angles(0, os.clock() * 0.5, 0),
			r * 1.02
		)
		part.Color = FIRE:Lerp(WHITE, heat(t) ^ 2)
	end)
	for i = 1, 2 do
		draw(if i == 1 then "Cog" else "Ring", {}, life, 0, function(part, _a, t)
			local r = swell(t) * (if i == 1 then 1.34 else 1.18)
			local tilt = CFrame.Angles(if i == 1 then 0.3 else -0.45, 0, if i == 1 then 0.12 else 0.3)
			put(
				part,
				if i == 1 then "Cog" else "Ring",
				CFrame.new(at() + Vector3.new(0, swell(t) * (if i == 1 then 0.3 else 0.5), 0))
					* CFrame.Angles(0, os.clock() * 0.9, 0)
					* tilt
					* FLAT
					* CFrame.Angles(0, 0, os.clock() * (if i == 1 then 2.4 else -3.4)),
				r
			)
		end)
	end
end

local function judgmentDome(cast: Cast)
	local function at(): Vector3
		-- il suit la cible pendant qu'il se forme, puis reste là où elle est prise
		if os.clock() - cast.start < cast.hit or domeAt[cast.owner] == nil then
			domeAt[cast.owner] = cast.ground
		end
		return domeAt[cast.owner]
	end
	local life = cast.length + OVERLAP
	dome(at, function(t)
		return DOME * outBack(clamp01(t / cast.hit)) * vanish(clamp01(t / life), 0.93)
	end, function(t)
		return 0.35 + 0.35 * math.sin(t * 16)
	end, life)
	sunRing(at, function()
		return 6.6
	end, FIRE, life, 0)
	SoundPlayer.play("NexusDome", cast.ground)
	onHit(cast, function()
		local center = at() + Vector3.new(0, 2, 0)
		shockwave(CFrame.new(at() + Vector3.new(0, 0.3, 0)) * FLAT, 3, 7.5, PINK, 0.4, 0)
		shards(center, cast.ground.Y, 6, 7, 0.6, 0)
		streaks(center, 9, 8, 0)
		light(function()
			return center
		end, RED, 24, 4, 0.4, 0)
		SoundPlayer.play("NexusCrystal", center)
	end)
	for i = 1, amount(3) do
		local a, b = flatAt(i * 2.1) * DOME, flatAt(i * 2.1 + 1.9) * DOME
		lightning(function()
			return at() + a + Vector3.new(0, 0.6, 0)
		end, function()
			return at() + b * 0.5 + Vector3.new(0, DOME * 0.95, 0)
		end, 0.2, WHITE, cast.length - cast.hit * 0.6, cast.hit * 0.6)
	end
end

local function judgmentBurst(cast: Cast)
	local ground = domeAt[cast.owner]
	-- La cible a changé : le dôme n'est plus sous elle, il éclate quand même et ses cristaux filent vers elle
	if ground == nil or (ground - cast.ground).Magnitude > 30 then
		ground = cast.ground
	end
	domeAt[cast.owner] = nil
	local center = ground + Vector3.new(0, 2.4, 0)
	local hit = cast.hit
	local fixed = function()
		return ground
	end
	dome(fixed, function(t)
		local a = clamp01(t / hit)
		return DOME * (1 - 0.14 * math.sin(math.pi * math.min(1, a * 1.6)) + 0.38 * a ^ 5) + 0.07 * math.sin(t * 70) * a
	end, function(t)
		return clamp01(t / hit)
	end, hit)
	sunRing(fixed, function(a)
		return 6.6 + 2 * a * a
	end, GOLD, hit, 0)
	for i = 1, amount(8) do -- rayons de lumière qui percent la coque
		local direction = anywhere()
		direction = Vector3.new(direction.X, math.abs(direction.Y), direction.Z).Unit
		draw("Block", { color = if i % 2 == 0 then PINK else WHITE }, hit * 0.75, hit * 0.25, function(part, a)
			local long = 9 * a
			put(
				part,
				"Block",
				lookAlong(center + direction * (DOME * 0.8 + long / 2), direction),
				Vector3.new(0.12 + 0.25 * a, 0.12 + 0.25 * a, long),
				0.2
			)
		end)
	end
	SoundPlayer.play("NexusCharge", ground)
	onHit(cast, function()
		blast(center, ground.Y, 6.2, Vector3.yAxis)
		cluster(ground, 5.6, 4.4, 0.75, 0)
		smokeRing(ground, 8, 2.6, 0.1)
		rubble(center, ground.Y, 16, 13, 1, 0)
		shockwave(CFrame.new(ground + Vector3.new(0, 0.4, 0)) * FLAT, 3, 12, FIRE, 0.5, 0.03)
		for i = 1, 2 do -- les anneaux d'or s'ouvrent et s'envolent en tournant
			draw(if i == 1 then "Ring" else "Cog", {}, 0.65, 0, function(part, a)
				local r = DOME * (1.1 + 0.9 * outCubic(a)) * vanish(a, 0.45)
				put(
					part,
					if i == 1 then "Ring" else "Cog",
					CFrame.new(center + Vector3.new(0, (1.5 + 3.5 * i) * outCubic(a), 0))
						* CFrame.Angles(0.5 * (i * 2 - 3) + a * 2, a * 2, 0)
						* FLAT
						* CFrame.Angles(0, 0, a * 6),
					Vector3.new(r, r, r * 0.8)
				)
			end)
		end
		if (cast.ground - ground).Magnitude > 4 then
			blast(cast.to, cast.ground.Y, 2.6, center - cast.to)
		end
		CameraShake.impulse(center, 0.45, 50, 0.45)
		SoundPlayer.play("NexusBlast", center)
	end)
end

-- ---------------------------------------------------------------- 4. Anneaux

local function ringThrow(cast: Cast)
	local final = cast.beat == cast.beats
	local radius = if final then 4 else 2.5
	local fire = cast.hit * 0.5
	local flight = cast.hit - fire
	local bow = if final then 0 elseif cast.beat == 1 then 5 else -5 -- courbe à droite, puis à gauche
	local hand = if cast.beat == 1 then cast.handR else cast.handL
	local function start(): Vector3
		if final then
			return cast.core.Position + Vector3.new(0, 6.5, 0)
		end
		return hand.Position + cast.core.CFrame.LookVector * 1.2 + Vector3.new(0, 1, 0)
	end
	local function place(t: number): CFrame
		local from = start()
		local go = clamp01((t - fire) / flight)
		local path = cast.to - from
		local side = path * Vector3.new(1, 0, 1)
		side = if side.Magnitude > 0.1 then side.Unit:Cross(Vector3.yAxis) else Vector3.xAxis
		return lookAlong(from + path * go + side * bow * 4 * go * (1 - go), path) * CFrame.Angles(math.rad(62), 0, 0)
	end
	local function grown(t: number): number
		return radius * outBack(clamp01(t / fire))
	end
	local layers = if final
		then { { "Ring", 1, 15 }, { "Segments", 0.74, -19 }, { "Cog", 0.5, 24 } }
		else { { "Ring", 1, 17 }, { "Segments", 0.68, -21 } }
	for i, layer in layers do
		local kind = layer[1] :: string
		draw(kind, {}, cast.hit, 0, function(part, _a, t)
			local tilt = if final then CFrame.Angles(t * 3 * i, 0, 0) else CFrame.identity -- gyroscope
			put(
				part,
				kind,
				place(t) * tilt * CFrame.Angles(0, 0, t * (layer[3] :: number)),
				grown(t) * (layer[2] :: number)
			)
		end)
	end
	for i = 1, 2 do -- flammes qui tournent autour
		draw("Flame", { color = if i == 1 then FIRE else GOLD }, cast.hit, 0, function(part, a, t)
			local r = grown(t) * 1.45
			put(part, "Flame", place(t) * CFrame.Angles(0, 0, t * 24 + i * math.pi), Vector3.new(r, r, r * 0.45))
			part.Color = (if i == 1 then FIRE else GOLD):Lerp(WHITE, 0.35 * a)
		end)
	end
	draw("Ball", { color = WHITE }, cast.hit, 0, function(part, _a, t)
		put(part, "Ball", place(t), grown(t) * 0.42)
	end)
	for i = 1, amount(14) do -- pixels de feu semés sur la trajectoire
		local at = fire + flight * i / 15
		local offset = anywhere() * radius * 0.8
		local color = if i % 3 == 0 then GOLD elseif i % 3 == 1 then FIRE else RED
		draw("Block", { color = color }, random(0.3, 0.55), at, function(part, a)
			put(
				part,
				"Block",
				CFrame.new(place(at).Position + offset * (1 + a)) * CFrame.Angles(a * 6, i, 0),
				0.62 * vanish(a, 0.1)
			)
			part.Color = cooled(color, a)
		end)
	end
	light(function()
		return place(os.clock() - cast.start).Position
	end, FIRE, 16, 3, cast.hit * 1.3, 0)
	task.delay(fire, function()
		SoundPlayer.play("NexusRing", start())
	end)
	onHit(cast, function()
		local at, ground = cast.to, cast.ground
		local facing = cast.core.Position - at
		blast(at, ground.Y, if final then 4.8 else 2.5, facing)
		for i = 1, 2 do -- l'anneau éclate : deux moitiés de feu qui s'écartent
			draw("Flame", { color = if i == 1 then RED else GOLD }, 0.4, 0, function(part, a)
				local r = radius * (1.2 + 1.3 * outCubic(a))
				put(
					part,
					"Flame",
					lookAlong(at, facing) * CFrame.Angles(0, 0, a * 5 + i * math.pi),
					Vector3.new(r, r, 4 * vanish(a, 0.3)) * vanish(a, 0.7)
				)
			end)
		end
		draw("Segments", {}, 0.45, 0, function(part, a)
			local r = radius * (1 + 1.2 * outCubic(a))
			put(
				part,
				"Segments",
				lookAlong(at, facing) * CFrame.Angles(0.4, 0, a * 7),
				Vector3.new(r, r, 3) * vanish(a, 0.45)
			)
		end)
		if final then
			rubble(at, ground.Y, 8, 10, 0.7, 0)
			shockwave(CFrame.new(ground + Vector3.new(0, 0.3, 0)) * FLAT, 2, 9, GOLD, 0.45, 0)
			CameraShake.impulse(at, 0.3, 45, 0.3)
			SoundPlayer.play("NexusBlast", at)
		end
	end)
end

-- ---------------------------------------------------------------- 5. Météore

-- Cube d'obsidienne au cœur en fusion
local function moltenCube(life: number, delay: number, pose: (number) -> (CFrame, number))
	draw("Cube", {}, life, delay, function(part, _a, t)
		local frame, s = pose(t)
		put(part, "Cube", frame, s)
	end)
	draw("Block", { color = FIRE }, life, delay, function(part, _a, t)
		local frame, s = pose(t)
		put(part, "Block", frame, 1.84 * s)
		part.Color = FIRE:Lerp(GOLD, 0.5 + 0.5 * math.sin(t * 22))
	end)
end

local function meteorSwarm(cast: Cast)
	charge(cast, cast.hit * 0.5, 1)
	local count = math.max(3, amount(8))
	local rise = cast.hit * 0.35
	for i = 1, count do
		local lands = cast.hit + (i - (count + 1) / 2) * 0.045
		local leaves = lands - math.max(0.12, cast.hit * 0.36)
		local spread = anywhere() * 1.6
		local size = random(0.5, 0.75)
		local function orbit(t: number): Vector3
			local angle = i / count * TAU + os.clock() * 5
			return cast.core.Position + flatAt(angle) * 4.6 + Vector3.new(0, 7 * outCubic(clamp01(t / rise)) - 1, 0)
		end
		local function position(t: number): Vector3
			local go = clamp01((t - leaves) / (lands - leaves))
			return orbit(t):Lerp(cast.to + spread, go * go)
		end
		moltenCube(lands, 0, function(t)
			return CFrame.new(position(t)) * CFrame.Angles(t * 9, t * 7 + i, 0), size * outBack(clamp01(t / rise))
		end)
		for k = 1, amount(3) do
			local at = leaves + (lands - leaves) * k / 4
			draw("Block", { color = GOLD }, 0.35, at, function(part, a)
				put(part, "Block", CFrame.new(position(at)) * CFrame.Angles(a * 5, k, 0), 0.8 * vanish(a, 0))
				part.Color = cooled(FIRE, a)
			end)
		end
		task.delay(lands, function()
			local at = cast.to + spread
			rubble(at, cast.ground.Y, 4, 8, 0.6, 0)
			streaks(at, 4, 4.5, 0)
		end)
	end
	task.delay(cast.hit * 0.6, function()
		SoundPlayer.play("NexusRing", cast.core)
	end)
	onHit(cast, function()
		blast(cast.to, cast.ground.Y, 2.8, cast.core.Position - cast.to)
		SoundPlayer.play("Explosion", cast.to)
	end)
end

local function meteorFall(cast: Cast)
	local hit = cast.hit
	local gather = hit * 0.58
	local HEIGHT, SIZE = 13.5, 3.1
	local under = function()
		return cast.ground
	end
	local function height(t: number): number
		return HEIGHT * (1 - clamp01((t - gather) / (hit - gather)) ^ 1.7) + SIZE * 0.8
	end
	local function pose(t: number): (CFrame, number)
		return CFrame.new(cast.ground + Vector3.new(0, height(t), 0)) * CFrame.Angles(t * 3.2, t * 4, t * 1.5),
			SIZE * outBack(clamp01(t / gather))
	end
	moltenCube(hit, 0, pose)
	sunRing(under, function(a)
		return 7.5 - 2.5 * a
	end, FIRE, hit, 0)
	for i = 1, amount(8) do -- morceaux qui s'assemblent
		local direction = anywhere() * random(7, 11)
		draw("Block", { color = OBSIDIAN, dark = true }, gather, 0, function(part, a)
			local frame = pose(a * gather)
			put(
				part,
				"Block",
				CFrame.new(frame.Position + direction * (1 - a * a)) * CFrame.Angles(a * 7, i, 0),
				1.3 * (1 - 0.5 * a)
			)
		end)
	end
	for i = 1, 2 do -- anneau d'or qui l'encercle, flammes de rentrée
		draw("Flame", { color = if i == 1 then FIRE else GOLD }, hit, 0, function(part, _a, t)
			local r = pose(t)
			local wide = 4.4 * clamp01(t / gather)
			put(
				part,
				"Flame",
				CFrame.new(r.Position)
					* CFrame.Angles(0.35 * (i * 2 - 3), 0, 0)
					* FLAT
					* CFrame.Angles(0, 0, t * 15 + i * math.pi),
				Vector3.new(wide, wide, wide * 1.6)
			)
		end)
	end
	draw("Cog", {}, hit, 0, function(part, _a, t)
		local frame, s = pose(t)
		put(
			part,
			"Cog",
			CFrame.new(frame.Position) * CFrame.Angles(0.5, t * 2, 0) * FLAT * CFrame.Angles(0, 0, t * 6),
			s * 1.85
		)
	end)
	for i = 1, amount(9) do -- traînée de feu verticale
		local offset = flatAt(i * 2.4) * random(0.4, 2.2)
		local long = random(6, 13)
		draw(
			"Block",
			{ color = if i % 3 == 0 then PINK elseif i % 3 == 1 then FIRE else GOLD },
			hit - gather,
			gather,
			function(part, a)
				local top = height(gather + a * (hit - gather))
				local l = long * a
				put(
					part,
					"Block",
					CFrame.new(cast.ground + offset + Vector3.new(0, top + l / 2 + 0.5, 0)) * CFrame.Angles(0, i, 0),
					Vector3.new(0.55, l, 0.55) * (1 - 0.3 * a),
					0.1
				)
			end
		)
	end
	light(function()
		return (pose(os.clock() - cast.start)).Position
	end, FIRE, 26, 4, hit * 1.4, 0)
	task.delay(gather * 0.7, function()
		SoundPlayer.play("NexusMeteor", cast.ground)
	end)
	onHit(cast, function()
		local ground = cast.ground
		local center = ground + Vector3.new(0, 2, 0)
		blast(center, ground.Y, 5.6, Vector3.yAxis)
		cluster(ground, 4.6, 4.6, 0.8, 0.02)
		smokeRing(ground, 7, 2.5, 0.08)
		rubble(center, ground.Y, 18, 14, 1.35, 0)
		shockwave(CFrame.new(ground + Vector3.new(0, 0.4, 0)) * FLAT, 3, 12, GOLD, 0.5, 0)
		sunRing(function()
			return ground
		end, function(a)
			return (5 + 3 * outCubic(a)) * vanish(a, 0.6)
		end, GOLD, 0.7, 0)
		CameraShake.impulse(center, 0.5, 50, 0.45)
		SoundPlayer.play("NexusBlast", center)
	end)
end

-- ---------------------------------------------------------------- Entrée

local BEATS: { [string]: { (Cast) -> () } } = {
	Cannon = { cannonSmall, cannonOrb },
	Helix = { helix, helix, helix },
	Judgment = { judgmentColumn, judgmentDome, judgmentBurst },
	Rings = { ringThrow, ringThrow, ringThrow },
	Meteor = { meteorSwarm, meteorFall },
}

function NexusAttackFx.play(cast: Cast)
	local beats = BEATS[cast.combo]
	local beat = if beats then beats[cast.beat] else nil
	if beat == nil then
		return
	end
	table.insert(casts, cast)
	areaRing(cast)
	if cast.combo == "Cannon" then
		cannonRings(cast)
	end
	beat(cast)
end

-- Anneau de lumière fin : contrairement à shockwave, il ne passe jamais devant la caméra
local function thinRing(frame: CFrame, from: number, to: number, color: Color3)
	draw("Halo", { color = color }, 0.6, 0, function(part, a)
		local r = from + (to - from) * outCubic(a)
		put(part, "Halo", frame, Vector3.new(r, r, 0.8), 0.2 + 0.8 * a * a)
	end)
end

-- Au repos (IdleMotion). Unfurl : ses ailes claquent, des étincelles partent du cœur. Gather : le cœur chargé se libère.
function NexusAttackFx.flourish(gesture: string, core: BasePart, floor: number)
	if QualityManager.getLevel() == "minimal" then
		return
	end
	local function at(): Vector3
		return core.Position
	end
	local center = at()
	if gesture == "Gather" then
		star(at, 5, PINK, 0.55, 0)
		light(at, PINK, 11, 1.2, 0.8, 0) -- courte : au-delà, tout le décor vire au rose
		thinRing(core.CFrame, 0.8, 4.4, PINK)
		shards(center, floor, 9, 5, 0.7, 0)
		streaks(center, 10, 6, 0)
	else
		star(at, 3.4, HOT, 0.45, 0)
		light(at, FIRE, 11, 1, 0.7, 0)
		thinRing(CFrame.new(center.X, floor + 0.3, center.Z) * FLAT, 1.5, 6, GOLD)
		streaks(center, 12, 8, 0)
	end
end

-- Braise qui se détache d'une aile et monte en s'éteignant
function NexusAttackFx.ember(wing: BasePart)
	if not isFull() then
		return
	end
	local size = wing.Size
	local from = wing.CFrame
		* Vector3.new(random(-0.4, 0.4) * size.X, random(-0.3, 0.2) * size.Y, random(-0.2, 0.3) * size.Z)
	local drift, edge = flatAt(random(0, TAU)) * random(0.3, 1), random(0.16, 0.34)
	local color = if math.random() < 0.3 then GOLD elseif math.random() < 0.5 then PINK else FIRE
	draw("Block", { color = color }, random(1.3, 2.2), 0, function(part, a, t)
		local position = from + drift * t + Vector3.new(0.3 * math.sin(t * 3 + from.X), 1.7 * t, 0)
		put(
			part,
			"Block",
			CFrame.new(position) * CFrame.Angles(t * 2, t * 3, 0),
			edge * math.min(1, a * 8) * vanish(a, 0.35)
		)
		part.Color = color:Lerp(OBSIDIAN, a * 0.7)
	end)
end

-- À la pose du monstre : un petit cristal caché dans son corps. Roblox ne charge la texture d'une pièce que lorsqu'elle est
-- affichée ; sans lui, les anneaux du premier tir sont gris.
function NexusAttackFx.warm(root: BasePart)
	local part = newPart("Shard")
	part.Size = Vector3.one * 0.5
	part.CFrame = root.CFrame
	task.delay(WARM_TIME, function()
		part:Destroy()
	end)
end

RunService.RenderStepped:Connect(onRender)

-- Formes et texture téléchargées d'avance (l'affichage de la texture : voir warm)
task.spawn(function()
	local templates = ReplicatedStorage:WaitForChild(NexusFxData.FOLDER, 60)
	if templates then
		local texture = Instance.new("Decal")
		texture.Texture = NexusFxData.TEXTURE
		ContentProvider:PreloadAsync({ templates, texture })
		texture:Destroy()
	end
end)

return NexusAttackFx
