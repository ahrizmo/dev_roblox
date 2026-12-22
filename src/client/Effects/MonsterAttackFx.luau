--!strict
-- MonsterAttackFx : effets d'« attaque » propres à certains monstres (repris des planches Blender, collection _FX,
-- qui n'est jamais exportée). Purement visuel et local ; déclenché par ce que le serveur écrit ou annonce :
-- - réaction (fuite du mini-jeu, téléportation) : suite d'événements datés (éclat, onde de choc, gerbe de cubes,
--   racines, secousse de caméra, son), calés sur l'animation de réaction de MonsterVisualsController ;
-- - accroché (attribut IsHooked) : bourrasque de cubes en spirale autour du monstre ;
-- - champ de bataille (remote BattleShot) : projectile + impact au lieu du simple trait.
-- Les cubes Neon (style voxel) restent visibles en effets réduits mais en plus petit nombre ; les particules
-- passent par QualityManager.burstCount (Emit ignore Enabled). Ajouter un monstre = une entrée dans PROFILES.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CameraShake = require(script.Parent.CameraShake)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local QualityManager = require(script.Parent.QualityManager)
local SoundConfig = require(ReplicatedStorage.Shared.Config.SoundConfig)
local SoundPlayer = require(script.Parent.SoundPlayer)

-- Point d'où part un événement : une part animée (tête, bout de la queue, patte avant gauche), le centre du Root,
-- ou l'avant du monstre (bord avant de la hitbox).
type Anchor = "head" | "tail" | "legFL" | "root" | "front"

type BurstDef = { color: Color3, count: number, speed: number, size: number }
type ShockDef = { color: Color3, radius: number, cubes: number, size: number }
-- Gerbe de cubes projetés. forward : -1..1, part de la vitesse dirigée vers l'avant (négatif = vers l'arrière) ;
-- gravity négative : les cubes s'envolent (corbeaux).
type SprayDef = {
	colors: { Color3 },
	count: number,
	size: number,
	up: NumberRange,
	out: NumberRange,
	forward: number?,
	gravity: number,
	duration: number,
}
type RootsDef = { color: Color3, count: number, radius: number, height: number }

type Event = {
	at: number, -- s après le début de la réaction
	anchor: Anchor,
	ground: boolean?, -- projeté sur le sol sous le point d'ancrage
	burst: BurstDef?, -- éclat de particules
	flash: { color: Color3, range: number }?, -- lumière brève
	shock: ShockDef?, -- anneau de cubes couchés qui s'élargit au sol
	spray: SprayDef?,
	roots: RootsDef?, -- racines lumineuses qui sortent du sol en cercle puis rentrent
	shake: { force: number, radius: number }?, -- secousse de caméra (si le joueur est proche)
	sound: SoundConfig.SoundName?,
}

type Profile = {
	react: { Event },
	-- radius et height : fractions de la hitbox (plus grande dimension au sol, hauteur)
	gust: { colors: { Color3 }, cubes: number, size: number, radius: number, height: number },
	shot: { colors: { Color3 }, size: number, impact: Color3, arc: number },
}

-- Couleurs reprises des planches (tools/blender/build_<monstre>.py). Délais calés sur la réaction de
-- MonsterVisualsController (1,2 s) : queue / sabot abattus entre 0,55 et 0,85 s, charge du Gallop au milieu.
local WYRM_SAP = Color3.fromHex("9aff6a")
local WYRM_LEAF = Color3.fromHex("6ab84a")
local WYRM_RUNE = Color3.fromHex("60ffc0")
local BOAR_THORN = Color3.fromHex("7ae05a")
local BOAR_THORN_LT = Color3.fromHex("62c64c")
local BOAR_DIRT = Color3.fromHex("6a4a30")
local BOAR_EYE = Color3.fromHex("ff5a1e")
local STAG_PETAL = Color3.fromHex("f8b4d2")
local STAG_ROOT = Color3.fromHex("c8ff6a")
local STAG_RUNE = Color3.fromHex("ffd24a")
local SYLVA_PETAL = Color3.fromHex("f4b0ec")
local SYLVA_LILAC = Color3.fromHex("b46cf0")
local SYLVA_LAMP = Color3.fromHex("7fe6d0")
local GRIM_CROW = Color3.fromHex("1e1a22")
local GRIM_RUNE = Color3.fromHex("b040ff")
local GRIM_STRAW = Color3.fromHex("c8a860")
local GRIM_GLOW = Color3.fromHex("ff8a3a")
local SPHINX_GEM = Color3.fromHex("5cf5e0")
local SPHINX_SUN = Color3.fromHex("ffd86a")
local MIRAGE_RUNE = Color3.fromHex("4fe8c0")
local MIRAGE_FLAME = Color3.fromHex("ffbe3c")
local TOMB_RUNE = Color3.fromHex("35e6bc")
local TOMB_STONE = Color3.fromHex("8a6a4a")
local SCORPION_LAVA = Color3.fromHex("ffa21e")
local SCORPION_SAND = Color3.fromHex("e2c48a")
local SCORPION_ROCK = Color3.fromHex("8a3c24")
local JACKAL_SUN = Color3.fromHex("ffb63e")
local JACKAL_SHADE = Color3.fromHex("2a2530")
local PYRAMID_SAND = Color3.fromHex("e0b676")
local PYRAMID_RUNE = Color3.fromHex("35e6bc")
local PYRAMID_GOLD = Color3.fromHex("ffc23a")

local PROFILES: { [string]: Profile } = {
	-- Rugit vers le ciel, puis abat la queue : onde de choc de sève et lianes.
	PrimordialWyrm = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = WYRM_RUNE, count = 40, speed = 18, size = 1.2 },
				flash = { color = WYRM_RUNE, range = 12 },
				sound = "MonsterRoar",
			},
			{
				at = 0.85,
				anchor = "tail",
				ground = true,
				shock = { color = WYRM_SAP, radius = 24, cubes = 30, size = 1.7 },
				spray = {
					colors = { WYRM_LEAF, WYRM_LEAF, WYRM_SAP },
					count = 14,
					size = 1.1,
					up = NumberRange.new(16, 28),
					out = NumberRange.new(4, 12),
					gravity = 40,
					duration = 0.9,
				},
				burst = { color = WYRM_SAP, count = 30, speed = 14, size = 1 },
				shake = { force = 1, radius = 60 },
				sound = "MonsterSlam",
			},
		},
		gust = { colors = { WYRM_LEAF, WYRM_SAP }, cubes = 28, size = 1.3, radius = 0.75, height = 1 },
		shot = { colors = { WYRM_SAP, WYRM_LEAF }, size = 1.8, impact = WYRM_SAP, arc = 2 },
	},
	-- Charge tête baissée (Gallop) : terre soulevée, coup de boutoir et gerbe d'épines vers l'avant.
	BrierBoar = {
		react = {
			{
				at = 0.1,
				anchor = "root",
				ground = true,
				spray = {
					colors = { BOAR_DIRT },
					count = 8,
					size = 0.45,
					up = NumberRange.new(5, 9),
					out = NumberRange.new(2, 5),
					forward = -0.6, -- vers l'arrière : les sabots poussent
					gravity = 35,
					duration = 0.6,
				},
				sound = "MonsterRoar",
			},
			{
				at = 0.6,
				anchor = "front",
				burst = { color = BOAR_EYE, count = 14, speed = 8, size = 0.5 },
				spray = {
					colors = { BOAR_THORN, BOAR_THORN_LT },
					count = 16,
					size = 0.4,
					up = NumberRange.new(3, 9),
					out = NumberRange.new(10, 18),
					forward = 0.85,
					gravity = 25,
					duration = 0.7,
				},
			},
			{
				at = 0.6,
				anchor = "front",
				ground = true,
				shock = { color = BOAR_DIRT, radius = 6, cubes = 14, size = 0.6 },
				shake = { force = 0.45, radius = 22 },
				sound = "MonsterSlam",
			},
		},
		gust = { colors = { BOAR_DIRT, BOAR_THORN_LT }, cubes = 14, size = 0.5, radius = 0.7, height = 0.5 },
		shot = { colors = { BOAR_THORN, BOAR_THORN_LT }, size = 0.7, impact = BOAR_THORN, arc = 0.5 },
	},
	-- Lève et abat le sabot avant : racines lumineuses qui jaillissent du sol, pétales, runes dorées.
	ElderwoodStag = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = STAG_RUNE, count = 18, speed = 7, size = 0.6 },
				flash = { color = STAG_RUNE, range = 10 },
				sound = "MonsterRoar",
			},
			{
				at = 0.55,
				anchor = "legFL",
				ground = true,
				roots = { color = STAG_ROOT, count = 9, radius = 3.2, height = 4.5 },
				shock = { color = STAG_ROOT, radius = 8, cubes = 16, size = 0.6 },
				spray = {
					colors = { STAG_PETAL, STAG_PETAL, STAG_ROOT },
					count = 16,
					size = 0.4,
					up = NumberRange.new(8, 14),
					out = NumberRange.new(2, 7),
					gravity = 12, -- les pétales retombent lentement
					duration = 1.1,
				},
				shake = { force = 0.55, radius = 28 },
				sound = "MonsterSlam",
			},
		},
		gust = { colors = { STAG_PETAL, STAG_ROOT }, cubes = 18, size = 0.5, radius = 0.8, height = 1 },
		shot = { colors = { STAG_ROOT, STAG_PETAL }, size = 0.9, impact = STAG_PETAL, arc = 1.2 },
	},
	-- Relève les bois : les lanternes s'illuminent, les fleurs lâchent une pluie de pétales.
	SylvaStag = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = SYLVA_LAMP, count = 16, speed = 7, size = 0.5 },
				flash = { color = SYLVA_LAMP, range = 9 },
				sound = "MonsterCast",
			},
			{
				at = 0.5,
				anchor = "head",
				spray = {
					colors = { SYLVA_PETAL, SYLVA_PETAL, SYLVA_LILAC },
					count = 16,
					size = 0.35,
					up = NumberRange.new(6, 11),
					out = NumberRange.new(3, 8),
					gravity = 12, -- les pétales retombent lentement
					duration = 1.1,
				},
			},
		},
		gust = { colors = { SYLVA_PETAL, SYLVA_LAMP }, cubes = 14, size = 0.4, radius = 0.8, height = 1 },
		shot = { colors = { SYLVA_PETAL, SYLVA_LAMP }, size = 0.7, impact = SYLVA_PETAL, arc = 1 },
	},
	-- Se fige, gueule éblouissante, puis corbeaux de paille et runes sombres qui s'envolent.
	Grimopaille = {
		react = {
			{
				at = 0.2,
				anchor = "head",
				burst = { color = GRIM_GLOW, count = 24, speed = 10, size = 0.8 },
				flash = { color = GRIM_GLOW, range = 14 },
				sound = "MonsterCast",
			},
			{
				at = 0.4,
				anchor = "head",
				spray = {
					colors = { GRIM_CROW, GRIM_CROW, GRIM_STRAW },
					count = 12,
					size = 0.55,
					up = NumberRange.new(4, 9),
					out = NumberRange.new(8, 14),
					gravity = -6, -- les corbeaux prennent de la hauteur
					duration = 1.2,
				},
				burst = { color = GRIM_RUNE, count = 26, speed = 9, size = 0.6 },
			},
		},
		gust = { colors = { GRIM_STRAW, GRIM_RUNE }, cubes = 16, size = 0.45, radius = 0.9, height = 1 },
		shot = { colors = { GRIM_RUNE, GRIM_CROW }, size = 0.9, impact = GRIM_RUNE, arc = 1.5 },
	},
	-- Désert mystérieux
	-- Rugit, son soleil éclate et lâche des plumes turquoise.
	DuneSphinx = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = SPHINX_SUN, count = 18, speed = 7, size = 0.5 },
				flash = { color = SPHINX_SUN, range = 10 },
				sound = "MonsterCast",
			},
			{
				at = 0.5,
				anchor = "root",
				spray = {
					colors = { SPHINX_GEM, SPHINX_GEM, SPHINX_SUN },
					count = 14,
					size = 0.35,
					up = NumberRange.new(6, 11),
					out = NumberRange.new(3, 8),
					gravity = 12,
					duration = 1.1,
				},
			},
		},
		gust = { colors = { SPHINX_GEM, SPHINX_SUN }, cubes = 14, size = 0.4, radius = 0.8, height = 1 },
		shot = { colors = { SPHINX_GEM, SPHINX_SUN }, size = 0.7, impact = SPHINX_GEM, arc = 1 },
	},
	-- Déploie sa coiffe runique, puis fouette l'air d'étincelles de cristal.
	MirageCobra = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = MIRAGE_RUNE, count = 18, speed = 7, size = 0.5 },
				flash = { color = MIRAGE_RUNE, range = 10 },
				sound = "MonsterCast",
			},
			{
				at = 0.7,
				anchor = "tail",
				spray = {
					colors = { MIRAGE_FLAME, MIRAGE_FLAME, MIRAGE_RUNE },
					count = 14,
					size = 0.35,
					up = NumberRange.new(5, 10),
					out = NumberRange.new(4, 9),
					gravity = 16,
					duration = 0.9,
				},
			},
		},
		gust = { colors = { MIRAGE_FLAME, MIRAGE_RUNE }, cubes = 14, size = 0.4, radius = 0.8, height = 1 },
		shot = { colors = { MIRAGE_FLAME, MIRAGE_RUNE }, size = 0.7, impact = MIRAGE_FLAME, arc = 1 },
	},
	-- Les hiéroglyphes s'allument, puis des piliers de lumière sortent du sable.
	SarcophagusCobra = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = TOMB_RUNE, count = 20, speed = 8, size = 0.6 },
				flash = { color = TOMB_RUNE, range = 11 },
				sound = "MonsterRoar",
			},
			{
				at = 0.6,
				anchor = "root",
				ground = true,
				shock = { color = TOMB_STONE, radius = 7, cubes = 14, size = 0.6 },
				roots = { color = TOMB_RUNE, count = 7, radius = 4, height = 4 },
				shake = { force = 0.45, radius = 24 },
				sound = "MonsterSlam",
			},
		},
		gust = { colors = { TOMB_STONE, TOMB_RUNE }, cubes = 16, size = 0.5, radius = 0.8, height = 1 },
		shot = { colors = { TOMB_RUNE, TOMB_STONE }, size = 0.8, impact = TOMB_RUNE, arc = 0.8 },
	},
	-- Abat le dard : la roche se fend, sable et braises jaillissent vers l'avant.
	SandstormScorpion = {
		react = {
			{
				at = 0.1,
				anchor = "root",
				burst = { color = SCORPION_SAND, count = 22, speed = 9, size = 0.7 },
				sound = "MonsterRoar",
			},
			{
				at = 0.7,
				anchor = "front",
				ground = true,
				burst = { color = SCORPION_LAVA, count = 24, speed = 10, size = 0.7 },
				flash = { color = SCORPION_LAVA, range = 12 },
				shock = { color = SCORPION_SAND, radius = 11, cubes = 18, size = 0.8 },
				spray = {
					colors = { SCORPION_LAVA, SCORPION_ROCK, SCORPION_SAND },
					count = 18,
					size = 0.5,
					up = NumberRange.new(7, 14),
					out = NumberRange.new(6, 13),
					forward = 0.5,
					gravity = 28,
					duration = 0.9,
				},
				shake = { force = 0.6, radius = 30 },
				sound = "MonsterSlam",
			},
		},
		gust = { colors = { SCORPION_SAND, SCORPION_LAVA }, cubes = 22, size = 0.6, radius = 0.8, height = 0.9 },
		shot = { colors = { SCORPION_LAVA, SCORPION_SAND }, size = 1, impact = SCORPION_LAVA, arc = 1 },
	},
	-- L'éclipse s'embrase, puis des ombres s'envolent en cercle.
	EclipseJackal = {
		react = {
			{
				at = 0.2,
				anchor = "head",
				burst = { color = JACKAL_SUN, count = 28, speed = 11, size = 0.8 },
				flash = { color = JACKAL_SUN, range = 15 },
				sound = "MonsterCast",
			},
			{
				at = 0.5,
				anchor = "root",
				ground = true,
				shock = { color = JACKAL_SUN, radius = 12, cubes = 20, size = 0.6 },
				spray = {
					colors = { JACKAL_SHADE, JACKAL_SHADE, JACKAL_SUN },
					count = 16,
					size = 0.5,
					up = NumberRange.new(5, 10),
					out = NumberRange.new(6, 12),
					gravity = -5,
					duration = 1.2,
				},
				shake = { force = 0.5, radius = 28 },
			},
		},
		gust = { colors = { JACKAL_SHADE, JACKAL_SUN }, cubes = 18, size = 0.5, radius = 0.8, height = 1 },
		shot = { colors = { JACKAL_SUN, JACKAL_SHADE }, size = 1, impact = JACKAL_SUN, arc = 1.4 },
	},
	-- Rugit, son pyramidion aveugle, puis il s'abat : onde de sable et blocs projetés.
	PyramidWyrm = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = PYRAMID_GOLD, count = 36, speed = 16, size = 1.1 },
				flash = { color = PYRAMID_GOLD, range = 14 },
				sound = "MonsterRoar",
			},
			{
				at = 0.85,
				anchor = "front",
				ground = true,
				burst = { color = PYRAMID_RUNE, count = 26, speed = 13, size = 0.9 },
				shock = { color = PYRAMID_SAND, radius = 20, cubes = 28, size = 1.4 },
				spray = {
					colors = { PYRAMID_SAND, PYRAMID_SAND, PYRAMID_RUNE },
					count = 16,
					size = 1,
					up = NumberRange.new(14, 24),
					out = NumberRange.new(5, 12),
					gravity = 38,
					duration = 0.9,
				},
				shake = { force = 0.9, radius = 50 },
				sound = "MonsterSlam",
			},
		},
		gust = { colors = { PYRAMID_SAND, PYRAMID_RUNE }, cubes = 26, size = 1.1, radius = 0.75, height = 1 },
		shot = { colors = { PYRAMID_GOLD, PYRAMID_RUNE }, size = 1.5, impact = PYRAMID_GOLD, arc = 1.8 },
	},
}

local SHOCK_DURATION = 0.6
local ROOTS_DURATION = 1.1
local GUST_TURN_SPEED = 2.2 -- rad / s
local GUST_RISE_SPEED = 0.45 -- tours de hauteur / s
local PROJECTILE_SPEED = 90 -- studs / s (champ de bataille)
local LOW_CUBE_FACTOR = 0.4 -- part des cubes gardée en effets réduits

local MonsterAttackFx = {}

export type Instance_ = {
	react: (self: Instance_) -> (),
	update: (self: Instance_, now: number, hooked: number) -> (),
	destroy: (self: Instance_) -> (),
}

local fxFolder: Folder? = nil

local function getFolder(): Folder
	local folder = fxFolder
	if folder == nil or folder.Parent == nil then
		local newFolder = Instance.new("Folder")
		newFolder.Name = "MonsterFx"
		newFolder.Parent = Workspace
		fxFolder = newFolder
		return newFolder
	end
	return folder
end

local function cubeCount(count: number): number
	return if QualityManager.isLow() then math.max(1, math.ceil(count * LOW_CUBE_FACTOR)) else count
end

local function randomIn(range: NumberRange): number
	return range.Min + math.random() * (range.Max - range.Min)
end

local function pick(colors: { Color3 }, index: number): Color3
	return colors[(index - 1) % #colors + 1]
end

local function newCube(size: number, color: Color3): Part
	local cube = Instance.new("Part")
	cube.Anchored = true
	cube.CanCollide = false
	cube.CanQuery = false -- ne gêne ni la visée du grappin ni la ligne de vue
	cube.CanTouch = false
	cube.CastShadow = false
	cube.Material = Enum.Material.Neon
	cube.Color = color
	cube.Size = Vector3.one * size
	return cube
end

-- Fait vivre une liste de cubes pendant `duration` secondes : step(cube, index, alpha 0..1) place chaque cube.
local function animateCubes(cubes: { Part }, duration: number, step: (Part, number, number) -> ())
	local start = os.clock()
	local connection: RBXScriptConnection? = nil
	connection = RunService.RenderStepped:Connect(function()
		local alpha = math.min(1, (os.clock() - start) / duration)
		for index, cube in cubes do
			step(cube, index, alpha)
		end
		if alpha >= 1 then
			if connection then
				connection:Disconnect()
			end
			for _, cube in cubes do
				cube:Destroy()
			end
		end
	end)
end

local function burstAt(position: Vector3, color: Color3, count: number, speed: number, size: number)
	local anchor = Instance.new("Attachment")
	anchor.WorldPosition = position
	anchor.Parent = Workspace.Terrain
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false -- n'émet que par Emit()
	emitter.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new(size, 0)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.7, 0.4),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(0.4, 0.8)
	emitter.Speed = NumberRange.new(speed * 0.5, speed)
	emitter.Drag = 4
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Parent = anchor
	emitter:Emit(QualityManager.burstCount(count))
	Debris:AddItem(anchor, 1.5)
end

-- Lumière brève (coupée par QualityManager en effets réduits, comme les autres lumières).
local function flash(position: Vector3, color: Color3, range: number)
	local anchor = Instance.new("Attachment")
	anchor.WorldPosition = position
	anchor.Parent = Workspace.Terrain
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = 3
	light.Shadows = false
	light.Parent = anchor
	local start = os.clock()
	local connection: RBXScriptConnection? = nil
	connection = RunService.RenderStepped:Connect(function()
		local alpha = (os.clock() - start) / 0.35
		light.Brightness = 3 * math.max(0, 1 - alpha)
		if alpha >= 1 and connection then
			connection:Disconnect()
			anchor:Destroy()
		end
	end)
end

-- Onde de choc : anneau de cubes couchés qui s'élargit au sol en s'effaçant.
local function shockwave(center: Vector3, def: ShockDef)
	local count = cubeCount(def.cubes)
	local cubes: { Part } = {}
	local folder = getFolder()
	for i = 1, count do
		local cube = newCube(def.size, def.color)
		cube.Size = Vector3.new(def.size * 2.2, def.size * 0.5, def.size * 0.5)
		cube.Parent = folder
		cubes[i] = cube
	end
	local startRadius = math.min(1.5, def.radius * 0.1)
	animateCubes(cubes, SHOCK_DURATION, function(cube, index, alpha)
		local angle = index / count * math.pi * 2
		local eased = 1 - (1 - alpha) ^ 3
		local radius = startRadius + (def.radius - startRadius) * eased
		local offset = Vector3.new(math.cos(angle) * radius, def.size * 0.25, math.sin(angle) * radius)
		-- tangent au cercle (allongé dans le sens de l'onde)
		cube.CFrame = CFrame.lookAt(center + offset, center + offset + Vector3.new(-offset.Z, 0, offset.X))
			* CFrame.Angles(0, math.pi / 2, 0)
		cube.Transparency = alpha ^ 2
	end)
end

-- Gerbe : cubes projetés depuis `center`, qui retombent (ou s'envolent) en tournant et s'effacent.
local function spray(center: Vector3, look: Vector3, def: SprayDef)
	local count = cubeCount(def.count)
	local cubes: { Part } = {}
	local velocities: { Vector3 } = {}
	local spins: { Vector3 } = {}
	local folder = getFolder()
	local forward = def.forward or 0
	local flat = Vector3.new(look.X, 0, look.Z)
	local flatLook = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
	for i = 1, count do
		local cube = newCube(def.size * (0.7 + math.random() * 0.6), pick(def.colors, i))
		cube.Parent = folder
		cubes[i] = cube
		local angle = math.random() * math.pi * 2
		local around = Vector3.new(math.cos(angle), 0, math.sin(angle))
		-- mélange d'une direction au hasard et de l'avant (ou de l'arrière si forward < 0)
		local mixed = around * (1 - math.abs(forward)) + flatLook * forward
		local direction = if mixed.Magnitude > 0.01 then mixed.Unit else around
		velocities[i] = direction * randomIn(def.out) + Vector3.new(0, randomIn(def.up), 0)
		spins[i] = Vector3.new(math.random() * 8 - 4, math.random() * 8 - 4, math.random() * 8 - 4)
	end
	animateCubes(cubes, def.duration, function(cube, index, alpha)
		local t = alpha * def.duration
		local v = velocities[index]
		local position = center + Vector3.new(v.X * t, v.Y * t - 0.5 * def.gravity * t * t, v.Z * t)
		local spin = spins[index] * t
		cube.CFrame = CFrame.new(position) * CFrame.Angles(spin.X, spin.Y, spin.Z)
		cube.Transparency = math.max(0, (alpha - 0.5) * 2)
	end)
end

-- Racines : barres Neon inclinées vers l'extérieur qui sortent du sol en cercle, restent un instant puis rentrent.
local function rootsAt(center: Vector3, def: RootsDef)
	local count = cubeCount(def.count)
	local bars: { Part } = {}
	local folder = getFolder()
	for i = 1, count do
		local bar = newCube(1, def.color)
		bar.Size = Vector3.new(0.45, def.height * (0.7 + 0.3 * (i % 2)), 0.45)
		bar.Parent = folder
		bars[i] = bar
	end
	animateCubes(bars, ROOTS_DURATION, function(bar, index, alpha)
		local angle = index / count * math.pi * 2
		local radius = def.radius * (0.5 + 0.5 * ((index % 3) / 2))
		-- sort vite (0 -> 20 %), reste, rentre (75 % -> 100 %)
		local grow = if alpha < 0.2 then alpha / 0.2 elseif alpha > 0.75 then (1 - alpha) / 0.25 else 1
		local height = bar.Size.Y
		local base = center + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
		local tilt = CFrame.Angles(math.sin(angle) * 0.45, 0, -math.cos(angle) * 0.45)
		bar.CFrame = CFrame.new(base) * tilt * CFrame.new(0, height * (grow - 0.5), 0)
		bar.Transparency = if alpha > 0.85 then (alpha - 0.85) / 0.15 else 0
	end)
end

-- Sol sous un point (le décor de la map, sans le monstre ni les effets) ; repli : bas du Root.
-- Le rayon part de la hauteur du corps (fromY) : au coup de queue, le bout de la queue s'enfonce dans le sol.
local function groundBelow(position: Vector3, fromY: number, model: Model, fallbackY: number): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model, getFolder() }
	local origin = Vector3.new(position.X, math.max(fromY, position.Y + 2), position.Z)
	local result = Workspace:Raycast(origin, Vector3.new(0, -80, 0), params)
	if result then
		return result.Position
	end
	return Vector3.new(position.X, fallbackY, position.Z)
end

-- Part animée qui porte le rôle demandé (la plus avancée dans la queue pour "tail").
local function findRolePart(root: BasePart, role: string): BasePart?
	local best: BasePart? = nil
	local bestChain = -1
	for _, child in root:GetChildren() do
		if child:IsA("Motor6D") and child:GetAttribute("Role") == role and child.Part1 then
			local chain = child:GetAttribute("Chain")
			local rank = if typeof(chain) == "number" then chain else 0
			if rank > bestChain then
				best = child.Part1
				bestChain = rank
			end
		end
	end
	return best
end

-- Outils partagés avec EscapeFx (fuites des monstres)
MonsterAttackFx.getFolder = getFolder
MonsterAttackFx.newCube = newCube
MonsterAttackFx.burstAt = burstAt
MonsterAttackFx.shockwave = shockwave
MonsterAttackFx.spray = spray

function MonsterAttackFx.has(monsterId: string): boolean
	return PROFILES[monsterId] ~= nil
end

-- Effets attachés à un monstre suivi par MonsterVisualsController (nil si le monstre n'a pas de profil).
function MonsterAttackFx.new(model: Model, root: BasePart, def: MonsterConfig.MonsterDef): Instance_?
	local profile = PROFILES[def.id]
	if profile == nil then
		return nil
	end
	local animatedParts: { [string]: BasePart? } = {
		head = findRolePart(root, "head"),
		tail = findRolePart(root, "tail"),
		legFL = findRolePart(root, "legFL"),
	}
	local gustDef = profile.gust
	local radius = math.max(def.hitbox.X, def.hitbox.Z) * gustDef.radius
	local height = def.hitbox.Y * gustDef.height
	local destroyed = false
	local reactToken = 0

	-- Position (et part qui porte le son) d'un point d'ancrage.
	local function anchorPoint(anchor: Anchor): (Vector3, BasePart)
		if anchor == "root" then
			return root.Position, root
		elseif anchor == "front" then
			return root.Position + root.CFrame.LookVector * (def.hitbox.Z * 0.5), root
		end
		local part = animatedParts[anchor]
		if part then
			return part.Position, part
		end
		return root.Position, root
	end

	local function play(event: Event)
		local point, soundPart = anchorPoint(event.anchor)
		if event.ground then
			point = groundBelow(point, root.Position.Y, model, root.Position.Y - def.rootHeight)
		end
		local burst = event.burst
		if burst then
			burstAt(point + Vector3.new(0, 0.3, 0), burst.color, burst.count, burst.speed, burst.size)
		end
		local light = event.flash
		if light then
			flash(point, light.color, light.range)
		end
		local shock = event.shock
		if shock then
			shockwave(point, shock)
		end
		local sprayDef = event.spray
		if sprayDef then
			spray(point, root.CFrame.LookVector, sprayDef)
		end
		local roots = event.roots
		if roots then
			rootsAt(point, roots)
		end
		local shake = event.shake
		if shake then
			CameraShake.impulse(point, shake.force, shake.radius)
		end
		local sound = event.sound
		if sound then
			SoundPlayer.play(sound, soundPart)
		end
	end

	-- Bourrasque (accroché) : cubes créés au premier besoin, détruits quand l'accroche retombe.
	local gust: { Part }? = nil
	local gustPhase: { number } = {}

	local function clearGust()
		if gust then
			for _, cube in gust do
				cube:Destroy()
			end
			gust = nil
		end
	end

	local fx = {} :: Instance_

	function fx.react(_self: Instance_)
		local camera = Workspace.CurrentCamera
		if
			destroyed
			or camera == nil
			or (camera.CFrame.Position - root.Position).Magnitude > QualityManager.getAnimationDistance()
		then
			return
		end
		reactToken += 1
		local token = reactToken
		for _, event in profile.react do
			task.delay(event.at, function()
				if destroyed or token ~= reactToken or not model:IsDescendantOf(Workspace) then
					return
				end
				play(event)
			end)
		end
	end

	function fx.update(_self: Instance_, now: number, hooked: number)
		if destroyed then
			return
		end
		if hooked < 0.05 then
			clearGust()
			return
		end
		local cubes: { Part }
		local existing = gust
		if existing then
			cubes = existing
		else
			local newCubes: { Part } = {}
			local count = cubeCount(gustDef.cubes)
			local folder = getFolder()
			for i = 1, count do
				local cube = newCube(gustDef.size * (0.5 + math.random() * 0.5), pick(gustDef.colors, i))
				cube.Parent = folder
				newCubes[i] = cube
				gustPhase[i] = math.random()
			end
			gust = newCubes
			cubes = newCubes
			-- départ de la bourrasque : éclat de la première couleur
			burstAt(root.Position, gustDef.colors[1], 24, 12, gustDef.size)
		end
		local center = root.Position
		local count = #cubes
		for index, cube in cubes do
			local phase = gustPhase[index] or 0
			-- spirale qui monte et recommence en bas ; le rayon suit l'intensité de l'accroche
			local rise = (now * GUST_RISE_SPEED + phase) % 1
			local angle = index / count * math.pi * 2 + now * GUST_TURN_SPEED + rise * 2
			local r = radius * hooked * (0.75 + 0.35 * math.sin(now * 3 + index))
			local y = (rise - 0.5) * height
			local position = center + Vector3.new(math.cos(angle) * r, y, math.sin(angle) * r)
			cube.CFrame = CFrame.new(position) * CFrame.Angles(now * 3 + index, now * 2, 0)
			-- fondu en haut et en bas de la spirale (pas d'apparition sèche)
			local edge = math.min(rise, 1 - rise) * 5
			cube.Transparency = 1 - math.min(1, edge) * hooked
		end
	end

	function fx.destroy(_self: Instance_)
		destroyed = true
		clearGust()
	end

	return fx
end

-- Coup d'un monstre posé sur le champ de bataille. Renvoie false si ce monstre n'a pas d'effet propre
-- (l'appelant dessine alors le trait par défaut).
function MonsterAttackFx.battleShot(monsterId: string, from: Vector3, to: Vector3): boolean
	local profile = PROFILES[monsterId]
	if profile == nil then
		return false
	end
	local shot = profile.shot
	local projectile = newCube(shot.size, shot.colors[1])
	projectile.CFrame = CFrame.new(from)
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, shot.size * 0.4, 0)
	a0.Parent = projectile
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -shot.size * 0.4, 0)
	a1.Parent = projectile
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(shot.colors[1], pick(shot.colors, 2))
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.Lifetime = 0.25
	trail.LightEmission = 1
	trail.FaceCamera = true
	trail.Parent = projectile
	projectile.Parent = getFolder()

	local duration = math.clamp((to - from).Magnitude / PROJECTILE_SPEED, 0.08, 0.6)
	animateCubes({ projectile }, duration, function(cube, _index, alpha)
		local position = from:Lerp(to, alpha) + Vector3.new(0, math.sin(alpha * math.pi) * shot.arc, 0) -- léger arc
		cube.CFrame = CFrame.new(position) * CFrame.Angles(alpha * 8, alpha * 6, 0)
		if alpha >= 1 then
			burstAt(to, shot.impact, 18, 10, shot.size * 0.45)
		end
	end)
	return true
end

return MonsterAttackFx
