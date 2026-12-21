--!strict
-- Monstres (ReplicatedStorage.Shared.Config.MonsterConfig) : identité, rareté, apparition, comportement, modèle.
-- Tous les monstres sont ORIGINAUX (noms et apparences inventés pour Hook Hunters).
--
-- Modèle : un « Root » invisible (hitbox, PrimaryPart, déplacé par le serveur) + des parts visuelles reliées
-- au Root par des Motor6D. Le client anime ces Motor6D en local (animations procédurales, sans upload).
-- Repère d'un modèle : l'avant regarde vers -Z, le centre du Root est à `rootHeight` au-dessus du sol.
--
-- Comportements :
-- - Wander : se promène au hasard.
-- - Flee   : se promène, et fuit le joueur qui s'approche à moins de detectRadius.
-- - Blink  : se promène, et se téléporte un peu plus loin quand un joueur approche (recharge blinkCooldown).
-- Après une fuite pendant le mini-jeu, le monstre panique quelques secondes (fuite rapide).

local BrierBoar = require(script.Parent.VoxelModels.BrierBoar)
local ElderwoodStag = require(script.Parent.VoxelModels.ElderwoodStag)
local Falotin = require(script.Parent.VoxelModels.Falotin)
local Grimopaille = require(script.Parent.VoxelModels.Grimopaille)
local PrimordialWyrm = require(script.Parent.VoxelModels.PrimordialWyrm)
local RarityConfig = require(script.Parent.RarityConfig)
local RuneOwl = require(script.Parent.VoxelModels.RuneOwl)

export type Behavior = "Wander" | "Flee" | "Blink"
-- Hop : petits bonds ; Bob : dandinement ; Float : flotte ; Gallop : foulées en arc ; Fly : se pose au repos,
-- s'envole en se déplaçant ; Twitch : flotte en se tordant par saccades (pantin).
export type AnimStyle = "Hop" | "Bob" | "Float" | "Gallop" | "Fly" | "Twitch"
-- Rôle d'une part pour l'animation : body (suit le mouvement global), head (balancement), wingL / wingR
-- (battement), legA / legB (marche, en opposition), orbit (tourne autour du centre), glow (lumière qui pulse).
-- swing : se balance d'avant en arrière autour de son pivot (lanterne suspendue) ; blink : rentre un instant
-- dans le corps (clignement des yeux voxel : un Motor6D ne peut pas écraser une part).
-- Rôles des monstres voxel (MonsterVisualsController réagit aussi à l'accroche et à la fuite) :
-- headTurn (tête de hibou qui pivote par saccades), wingFoldL / wingFoldR (ailes posées au repos, battent en vol),
-- legFL / legFR / legBL / legBR (quatre pattes), armL / armR (bras), tail (queue articulée, voir PartDef.chain),
-- circle (tourne autour de l'axe vertical de son pivot), pageL / pageR (grimoire en orbite qui s'ouvre et se ferme).
export type PartRole =
	"body"
	| "head"
	| "wingL"
	| "wingR"
	| "legA"
	| "legB"
	| "orbit"
	| "glow"
	| "swing"
	| "blink"
	| "headTurn"
	| "wingFoldL"
	| "wingFoldR"
	| "legFL"
	| "legFR"
	| "legBL"
	| "legBR"
	| "armL"
	| "armR"
	| "tail"
	| "circle"
	| "pageL"
	| "pageR"
export type PartShape = "Block" | "Ball" | "Cylinder" | "Wedge"

export type PartDef = {
	name: string,
	shape: PartShape,
	size: Vector3,
	offset: CFrame, -- position relative au Root
	color: Color3,
	material: Enum.Material,
	transparency: number,
	role: PartRole,
	light: Color3?, -- ajoute une PointLight de cette couleur
	-- Point (repère du Root) autour duquel tourne la part pour son rôle (head, legA…). Par défaut : son centre.
	-- Indispensable en voxel : tous les blocs d'une patte tournent ensemble autour de la hanche.
	pivot: Vector3?,
	-- Rôle tail : rang dans la queue (0 = attaché au corps). Un segment suit les rotations de tous ceux d'avant.
	chain: number?,
}

export type MonsterDef = {
	id: string,
	displayName: string,
	rarity: RarityConfig.RarityId,
	zone: string,
	spawnWeight: number, -- poids relatif dans sa zone (probabilité = poids / somme des poids de la zone)
	behavior: Behavior,
	walkSpeed: number,
	fleeSpeed: number,
	detectRadius: number,
	blinkDistance: NumberRange, -- distance de téléportation (Blink)
	blinkCooldown: number,
	hitbox: Vector3, -- taille du Root (plus grand que le corps : plus facile à viser, surtout au doigt)
	rootHeight: number,
	anim: { style: AnimStyle, speed: number, amplitude: number },
	parts: { PartDef },
	-- Articulations du modèle voxel (groupes Blender -> rôles) : sert aussi à la version en maillages texturés
	-- (World/MonsterMeshBuilder), quand elle existe.
	rig: VoxelRig?,
}

local VERTICAL = CFrame.Angles(0, 0, math.rad(90)) -- un Cylinder a son axe sur X : ceci le met debout

local function part(
	name: string,
	shape: PartShape,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material?,
	role: PartRole?,
	transparency: number?,
	light: Color3?
): PartDef
	return {
		name = name,
		shape = shape,
		size = size,
		offset = offset,
		color = color,
		material = material or Enum.Material.SmoothPlastic,
		transparency = transparency or 0,
		role = role or "body",
		light = light,
	}
end

-- Paire d'yeux (blanc + pupille) sur la face avant.
local function eyes(y: number, z: number, spacing: number, size: number): { PartDef }
	local white = Color3.fromRGB(250, 250, 250)
	local black = Color3.fromRGB(20, 20, 25)
	return {
		part("EyeL", "Ball", Vector3.one * size, CFrame.new(-spacing, y, z), white),
		part("EyeR", "Ball", Vector3.one * size, CFrame.new(spacing, y, z), white),
		part("PupilL", "Ball", Vector3.one * size * 0.5, CFrame.new(-spacing, y, z - size * 0.35), black),
		part("PupilR", "Ball", Vector3.one * size * 0.5, CFrame.new(spacing, y, z - size * 0.35), black),
	}
end

-- Groupe Blender -> rôle d'animation, pour les modèles voxel exportés (tools/blender/export_voxel_model.py).
-- `chain` donne la place d'un groupe dans une queue articulée (0 = attaché au corps) ; `lights` : noms des blocs
-- qui portent une lumière (peu nombreux : une PointLight par bloc).
export type VoxelRig = {
	roles: { [string]: PartRole },
	chain: { [string]: number }?,
	lights: { [string]: Color3 }?,
	-- Groupe qui tourne autour de l'articulation d'un autre (ex. les yeux, groupe enfant de la tête).
	pivotFrom: { [string]: string }?,
}

local SURFACES: { [string]: Enum.Material } = {
	Neon = Enum.Material.Neon,
	Metal = Enum.Material.Metal,
	Plastic = Enum.Material.SmoothPlastic,
}

-- Convertit les blocs d'un modèle voxel exporté en parts animables (repère « depuis le sol » -> repère du Root).
-- Chaque bloc tourne autour de l'origine de son groupe Blender (pivot exporté) ; groupe absent de `rig.roles` = body.
local function voxelModel(blocks: { Falotin.Block }, rootHeight: number, rig: VoxelRig): { PartDef }
	local shift = Vector3.new(0, rootHeight, 0)
	local chain = rig.chain or {}
	local lights = rig.lights or {}
	local pivotFrom = rig.pivotFrom or {}
	local groupPivots: { [string]: Vector3 } = {}
	for _, block in blocks do
		groupPivots[block.group] = block.pivot
	end
	local parts: { PartDef } = {}
	for _, block in blocks do
		local def = part(
			block.name,
			"Block",
			Vector3.new(block.x.Magnitude, block.y.Magnitude, block.z.Magnitude),
			CFrame.new(-shift) * CFrame.fromMatrix(block.position, block.x.Unit, block.y.Unit, block.z.Unit),
			Color3.fromHex(block.color),
			SURFACES[block.surface] or Enum.Material.SmoothPlastic,
			rig.roles[block.group] or "body",
			nil,
			lights[block.name]
		)
		local from = pivotFrom[block.group]
		def.pivot = (if from then groupPivots[from] or block.pivot else block.pivot) - shift
		def.chain = chain[block.group]
		table.insert(parts, def)
	end
	return parts
end

local function concat(...: { PartDef }): { PartDef }
	local result = {}
	for _, list in { ... } do
		for _, entry in list do
			table.insert(result, entry)
		end
	end
	return result
end

-- Articulations du Primordial-Wyrm : partagées par ses blocs (repli) et ses maillages texturés.
local WYRM_RIG: VoxelRig = {
	roles = {
		Head = "head",
		WingL = "wingFoldL",
		WingR = "wingFoldR",
		Tail0 = "tail",
		Tail1 = "tail",
		Tail2 = "tail",
		Tail3 = "tail",
		Tail4 = "tail",
		Tail5 = "tail",
	},
	chain = { Tail0 = 0, Tail1 = 1, Tail2 = 2, Tail3 = 3, Tail4 = 4, Tail5 = 5 },
	lights = { Eye_L = Color3.fromHex("40f0c0"), TailMushCap = Color3.fromHex("40e0b0") },
}

local MONSTERS: { MonsterDef } = {
	{
		-- Petit champignon violet aux taches lumineuses, une lanterne pendue dans le dos ; modèle voxel
		-- de tools/blender/build_falotin.py (assets/monsters/falotin/).
		id = "Falotin",
		displayName = "Falotin",
		rarity = "Common",
		zone = "EnchantedForest",
		spawnWeight = 40,
		behavior = "Wander",
		walkSpeed = 5,
		fleeSpeed = 11,
		detectRadius = 0,
		blinkDistance = NumberRange.new(0),
		blinkCooldown = 0,
		hitbox = Vector3.new(4.4, 4.2, 4.4),
		rootHeight = 2.1,
		anim = { style = "Hop", speed = 3, amplitude = 0.4 },
		parts = voxelModel(Falotin, 2.1, {
			roles = { Head = "head", Extras = "swing", Eyes = "blink" },
			lights = { LampCore = Color3.fromHex("ffb444") },
		}),
	},
	{
		-- Gland dodu qui se dandine, chapeau en écorce.
		id = "Glandouille",
		displayName = "Glandouille",
		rarity = "Uncommon",
		zone = "EnchantedForest",
		spawnWeight = 25,
		behavior = "Wander",
		walkSpeed = 8,
		fleeSpeed = 14,
		detectRadius = 0,
		blinkDistance = NumberRange.new(0),
		blinkCooldown = 0,
		hitbox = Vector3.new(4, 4.6, 4),
		rootHeight = 2.1,
		anim = { style = "Bob", speed = 7, amplitude = 0.25 },
		parts = concat({
			part(
				"Body",
				"Ball",
				Vector3.one * 3,
				CFrame.new(0, -0.5, 0),
				Color3.fromRGB(196, 140, 70),
				Enum.Material.Wood
			),
			part(
				"Cap",
				"Cylinder",
				Vector3.new(1, 3.4, 3.4),
				CFrame.new(0, 0.9, 0) * VERTICAL,
				Color3.fromRGB(110, 72, 40),
				Enum.Material.Fabric
			),
			part(
				"Stem",
				"Cylinder",
				Vector3.new(0.7, 0.35, 0.35),
				CFrame.new(0, 1.7, 0) * VERTICAL,
				Color3.fromRGB(90, 60, 35),
				Enum.Material.Wood,
				"head"
			),
		}, eyes(-0.2, -1.3, 0.55, 0.6)),
	},
	-- Désert mystérieux
	{
		-- Hibou d'écorce moussue, ailes de feuilles, runes cyan ; modèle voxel de tools/blender/build_rune_owl.py.
		id = "RuneOwl",
		displayName = "Rune-Owl",
		rarity = "Rare",
		zone = "EnchantedForest",
		spawnWeight = 13,
		behavior = "Flee",
		walkSpeed = 7,
		fleeSpeed = 15,
		detectRadius = 22,
		blinkDistance = NumberRange.new(0),
		blinkCooldown = 0,
		hitbox = Vector3.new(4.6, 5, 4.6),
		rootHeight = 2.3,
		anim = { style = "Fly", speed = 3, amplitude = 1.2 },
		parts = voxelModel(RuneOwl, 2.3, {
			roles = { Head = "headTurn", Eyes = "headTurn", WingL = "wingFoldL", WingR = "wingFoldR", Tail = "tail" },
			chain = { Tail = 0 },
			pivotFrom = { Eyes = "Head" },
			lights = { ForeheadRune = Color3.fromHex("49f0c8") },
		}),
	},
	{
		-- Sanglier violet-noir enserré de ronces, épines et baies ; modèle voxel de tools/blender/build_brier_boar.py.
		id = "BrierBoar",
		displayName = "Brier-Boar",
		rarity = "Epic",
		zone = "EnchantedForest",
		spawnWeight = 7,
		behavior = "Flee",
		walkSpeed = 7,
		fleeSpeed = 18,
		detectRadius = 24,
		blinkDistance = NumberRange.new(0),
		blinkCooldown = 0,
		hitbox = Vector3.new(5, 6, 8.5),
		rootHeight = 2.8,
		anim = { style = "Gallop", speed = 9, amplitude = 0.3 },
		parts = voxelModel(BrierBoar, 2.8, {
			roles = {
				Head = "head",
				LegFL = "legFL",
				LegFR = "legFR",
				LegBL = "legBL",
				LegBR = "legBR",
				Tail = "tail",
			},
			chain = { Tail = 0 },
			lights = { Eye_L = Color3.fromHex("ff5a1e") },
		}),
	},
	{
		-- Cerf de bois vivant, ramure fleurie, runes dorées, lucioles ; modèle voxel de
		-- tools/blender/build_elderwood_stag.py.
		id = "ElderwoodStag",
		displayName = "Elderwood-Stag",
		rarity = "Legendary",
		zone = "EnchantedForest",
		spawnWeight = 4,
		behavior = "Blink",
		walkSpeed = 9,
		fleeSpeed = 16,
		detectRadius = 26,
		blinkDistance = NumberRange.new(16, 26),
		blinkCooldown = 4,
		hitbox = Vector3.new(4.5, 10, 7.5),
		rootHeight = 5,
		anim = { style = "Gallop", speed = 7, amplitude = 0.9 },
		parts = voxelModel(ElderwoodStag, 5, {
			roles = {
				Head = "head",
				Fireflies = "circle",
				LegFL = "legFL",
				LegFR = "legFR",
				LegBL = "legBL",
				LegBR = "legBR",
				Tail = "tail",
			},
			chain = { Tail = 0 },
			lights = { Firefly0 = Color3.fromHex("ffe680"), ChestRune2 = Color3.fromHex("ffd24a") },
		}),
	},
	{
		-- Chat-épouvantail encapuchonné qui lévite, grimoire et chat fantôme en orbite, queue-lanterne ;
		-- modèle voxel de tools/blender/build_grimopaille.py.
		id = "Grimopaille",
		displayName = "Grimopaille",
		rarity = "Mythic",
		zone = "EnchantedForest",
		spawnWeight = 1,
		behavior = "Blink",
		walkSpeed = 6,
		fleeSpeed = 14,
		detectRadius = 30,
		blinkDistance = NumberRange.new(18, 30),
		blinkCooldown = 3,
		hitbox = Vector3.new(5.5, 7, 4.5),
		rootHeight = 4.2,
		anim = { style = "Twitch", speed = 1.6, amplitude = 0.6 },
		parts = voxelModel(Grimopaille, 4.2, {
			roles = {
				Head = "head",
				ArmL = "armL",
				ArmR = "armR",
				Tail = "tail",
				TailLamp = "tail",
				BookL = "pageL",
				BookR = "pageR",
				Ghost = "circle",
			},
			chain = { Tail = 0, TailLamp = 1 },
			lights = { TLCore = Color3.fromHex("ff8a3a"), Grin3 = Color3.fromHex("ff5a30") },
		}),
	},
	{
		-- Secret : grand dragon de la forêt primordiale (~20 studs de haut, 27 d'envergure, 25 de long), ailes de canopée,
		-- ramure de racines, longue queue articulée ;
		-- modèle voxel de tools/blender/build_primordial_wyrm.py.
		id = "PrimordialWyrm",
		displayName = "Primordial-Wyrm",
		rarity = "Secret",
		zone = "EnchantedForest",
		spawnWeight = 0.1,
		behavior = "Blink",
		walkSpeed = 6,
		fleeSpeed = 14,
		detectRadius = 36,
		blinkDistance = NumberRange.new(24, 36),
		blinkCooldown = 4,
		hitbox = Vector3.new(14, 20, 22),
		rootHeight = 10,
		anim = { style = "Fly", speed = 1.6, amplitude = 3 },
		parts = voxelModel(PrimordialWyrm, 10, WYRM_RIG),
		rig = WYRM_RIG,
	},
	{
		-- Petite boule de sable curieuse, une fleur de cactus sur la tête.
		id = "Sablotin",
		displayName = "Sablotin",
		rarity = "Common",
		zone = "DesertMystery",
		spawnWeight = 50,
		behavior = "Wander",
		walkSpeed = 7,
		fleeSpeed = 13,
		detectRadius = 0,
		blinkDistance = NumberRange.new(0),
		blinkCooldown = 0,
		hitbox = Vector3.new(4, 3.6, 4),
		rootHeight = 1.6,
		anim = { style = "Hop", speed = 3.6, amplitude = 0.5 },
		parts = concat({
			part(
				"Body",
				"Ball",
				Vector3.one * 3,
				CFrame.new(0, 0, 0),
				Color3.fromRGB(232, 200, 140),
				Enum.Material.Sand
			),
			part(
				"Flower",
				"Ball",
				Vector3.one * 0.9,
				CFrame.new(0.3, 1.6, 0.2),
				Color3.fromRGB(255, 120, 170),
				Enum.Material.SmoothPlastic,
				"head"
			),
		}, eyes(0.3, -1.3, 0.55, 0.65)),
	},
	{
		-- Cactus râleur qui agite les bras en marchant.
		id = "Cactouille",
		displayName = "Cactouille",
		rarity = "Uncommon",
		zone = "DesertMystery",
		spawnWeight = 30,
		behavior = "Wander",
		walkSpeed = 6,
		fleeSpeed = 12,
		detectRadius = 0,
		blinkDistance = NumberRange.new(0),
		blinkCooldown = 0,
		hitbox = Vector3.new(4.4, 5.4, 3.4),
		rootHeight = 2.6,
		anim = { style = "Bob", speed = 6, amplitude = 0.2 },
		parts = concat({
			part(
				"Body",
				"Cylinder",
				Vector3.new(4.6, 2.2, 2.2),
				CFrame.new(0, -0.2, 0) * VERTICAL,
				Color3.fromRGB(90, 165, 85),
				Enum.Material.Grass
			),
			part(
				"Top",
				"Ball",
				Vector3.one * 2.2,
				CFrame.new(0, 2.1, 0),
				Color3.fromRGB(90, 165, 85),
				Enum.Material.Grass
			),
			part(
				"ArmL",
				"Cylinder",
				Vector3.new(1.6, 0.8, 0.8),
				CFrame.new(-1.5, 0.6, 0) * VERTICAL,
				Color3.fromRGB(80, 150, 75),
				Enum.Material.Grass,
				"wingL"
			),
			part(
				"ArmR",
				"Cylinder",
				Vector3.new(1.6, 0.8, 0.8),
				CFrame.new(1.5, 0.2, 0) * VERTICAL,
				Color3.fromRGB(80, 150, 75),
				Enum.Material.Grass,
				"wingR"
			),
			part(
				"Blossom",
				"Ball",
				Vector3.one * 0.8,
				CFrame.new(0, 3.2, 0),
				Color3.fromRGB(255, 200, 60),
				nil,
				"head"
			),
		}, eyes(1.2, -1.05, 0.45, 0.55)),
	},
	{
		-- Scarabée au dos de nacre qui détale dès qu'on approche.
		id = "Scarabelle",
		displayName = "Scarabelle",
		rarity = "Rare",
		zone = "DesertMystery",
		spawnWeight = 14,
		behavior = "Flee",
		walkSpeed = 8,
		fleeSpeed = 17,
		detectRadius = 22,
		blinkDistance = NumberRange.new(0),
		blinkCooldown = 0,
		hitbox = Vector3.new(3.8, 2.6, 4.6),
		rootHeight = 1.2,
		anim = { style = "Bob", speed = 12, amplitude = 0.08 },
		parts = concat({
			part(
				"Shell",
				"Ball",
				Vector3.one * 3.2,
				CFrame.new(0, 0.2, 0.3),
				Color3.fromRGB(70, 190, 200),
				Enum.Material.Glass
			),
			part("Head", "Ball", Vector3.one * 1.4, CFrame.new(0, 0, -1.6), Color3.fromRGB(40, 45, 70)),
			part(
				"Horn",
				"Block",
				Vector3.new(0.25, 1.1, 0.25),
				CFrame.new(0, 0.7, -2) * CFrame.Angles(math.rad(-25), 0, 0),
				Color3.fromRGB(40, 45, 70),
				nil,
				"head"
			),
			part(
				"Leg1",
				"Cylinder",
				Vector3.new(0.9, 0.3, 0.3),
				CFrame.new(-1.3, -0.7, -0.6) * VERTICAL,
				Color3.fromRGB(40, 45, 70),
				nil,
				"legA"
			),
			part(
				"Leg2",
				"Cylinder",
				Vector3.new(0.9, 0.3, 0.3),
				CFrame.new(1.3, -0.7, -0.6) * VERTICAL,
				Color3.fromRGB(40, 45, 70),
				nil,
				"legB"
			),
			part(
				"Leg3",
				"Cylinder",
				Vector3.new(0.9, 0.3, 0.3),
				CFrame.new(-1.3, -0.7, 0.9) * VERTICAL,
				Color3.fromRGB(40, 45, 70),
				nil,
				"legB"
			),
			part(
				"Leg4",
				"Cylinder",
				Vector3.new(0.9, 0.3, 0.3),
				CFrame.new(1.3, -0.7, 0.9) * VERTICAL,
				Color3.fromRGB(40, 45, 70),
				nil,
				"legA"
			),
		}, eyes(0.2, -2.15, 0.35, 0.4)),
	},
	{
		-- Mirage vivant : une flamme de sable translucide entourée de grains en orbite. Fuit très vite.
		id = "Mirajou",
		displayName = "Mirajou",
		rarity = "Epic",
		zone = "DesertMystery",
		spawnWeight = 6,
		behavior = "Flee",
		walkSpeed = 7,
		fleeSpeed = 19,
		detectRadius = 26,
		blinkDistance = NumberRange.new(0),
		blinkCooldown = 0,
		hitbox = Vector3.new(3.6, 4.4, 3.6),
		rootHeight = 3.6,
		anim = { style = "Float", speed = 1.8, amplitude = 0.7 },
		parts = concat({
			part(
				"Core",
				"Ball",
				Vector3.one * 2.4,
				CFrame.new(0, 0, 0),
				Color3.fromRGB(255, 170, 80),
				Enum.Material.Neon,
				"glow",
				0.3,
				Color3.fromRGB(255, 180, 90)
			),
			part(
				"Veil",
				"Ball",
				Vector3.one * 3.2,
				CFrame.new(0, 0.2, 0),
				Color3.fromRGB(255, 230, 180),
				Enum.Material.Glass,
				"body",
				0.7
			),
			part(
				"Grain1",
				"Ball",
				Vector3.one * 0.5,
				CFrame.new(2, 0.4, 0),
				Color3.fromRGB(240, 210, 150),
				Enum.Material.Sand,
				"orbit"
			),
			part(
				"Grain2",
				"Ball",
				Vector3.one * 0.4,
				CFrame.new(-1, -0.3, 1.7),
				Color3.fromRGB(240, 210, 150),
				Enum.Material.Sand,
				"orbit"
			),
			part(
				"Grain3",
				"Ball",
				Vector3.one * 0.45,
				CFrame.new(-1, 0.6, -1.7),
				Color3.fromRGB(240, 210, 150),
				Enum.Material.Sand,
				"orbit"
			),
		}, eyes(0.3, -1.15, 0.4, 0.5)),
	},
}

local byId: { [string]: MonsterDef } = {}
for _, def in MONSTERS do
	assert(byId[def.id] == nil, `Monstre en double : {def.id}`)
	byId[def.id] = def
	table.freeze(def)
end

local MonsterConfig = {
	MONSTERS = table.freeze(MONSTERS),
	PANIC_DURATION = 3, -- fuite rapide après s'être échappé du mini-jeu (s)
	IDLE_TIME = NumberRange.new(1, 3.5), -- pause entre deux promenades (s)
	WANDER_DISTANCE = NumberRange.new(8, 22),
	TURN_SPEED = 6, -- vitesse de rotation vers la direction de marche
	ANIMATION_DISTANCE = 160, -- au-delà, le client n'anime plus le monstre (économie mobile)
	NAME_DISTANCE = 70, -- distance d'affichage du nom
}

function MonsterConfig.get(id: string): MonsterDef?
	return byId[id]
end

-- Monstres d'une zone, dans l'ordre de MONSTERS (même ordre pour le tirage et l'affichage des probabilités).
function MonsterConfig.getZoneMonsters(zoneId: string): { MonsterDef }
	local result = {}
	for _, def in MONSTERS do
		if def.zone == zoneId then
			table.insert(result, def)
		end
	end
	return result
end

return table.freeze(MonsterConfig)
