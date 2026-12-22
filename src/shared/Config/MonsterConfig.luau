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
-- - Blink  : se promène, et se téléporte un peu plus loin quand un joueur approche (distance, recharge : EscapeConfig).
-- Après une fuite pendant le mini-jeu, le monstre panique quelques secondes (fuite rapide).
-- Chaque monstre fuit à sa façon (charge, vol, tunnel, leurre…) : EscapeConfig.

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
	hitbox: Vector3, -- taille du Root (plus grand que le corps : plus facile à viser, surtout au doigt)
	rootHeight: number,
	anim: { style: AnimStyle, speed: number, amplitude: number },
	parts: { PartDef },
	-- Articulations du modèle voxel (groupes Blender -> rôles) : sert aussi à la version en maillages texturés
	-- (World/MonsterMeshBuilder), quand elle existe.
	rig: VoxelRig?,
}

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

-- Articulations des autres monstres voxel (mêmes groupes Blender pour les blocs et les maillages).
local FALOTIN_RIG: VoxelRig = {
	roles = { Head = "head", Extras = "swing", Eyes = "blink" },
	lights = { LampCore = Color3.fromHex("ffb444") },
}

local RUNE_OWL_RIG: VoxelRig = {
	roles = { Head = "headTurn", Eyes = "headTurn", WingL = "wingFoldL", WingR = "wingFoldR", Tail = "tail" },
	chain = { Tail = 0 },
	pivotFrom = { Eyes = "Head" },
	lights = { ForeheadRune = Color3.fromHex("49f0c8") },
}

local BRIER_BOAR_RIG: VoxelRig = {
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
}

local ELDERWOOD_STAG_RIG: VoxelRig = {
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
}

local GRIMOPAILLE_RIG: VoxelRig = {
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
}

-- Monstres sans version en blocs : maillages texturés en jeu, quelques Parts simples en repli.
local BRAMBLE_BUNNY_RIG: VoxelRig = {
	roles = { Head = "head", LegFL = "legFL", LegFR = "legFR", LegBL = "legBL", LegBR = "legBR", Tail = "tail" },
	chain = { Tail = 0 },
}

local SPORE_FOX_RIG: VoxelRig = {
	roles = { Head = "head", LegFL = "legFL", LegFR = "legFR", LegBL = "legBL", LegBR = "legBR", Tail = "tail" },
	chain = { Tail = 0 },
}

-- L'arbre se balance avec le rôle `head` (léger roulis) ; les lucioles-lanternes tournent autour de lui.
local SAPLING_TURTLE_RIG: VoxelRig = {
	roles = {
		Head = "head",
		Tree = "head",
		Fireflies = "circle",
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		Tail = "tail",
	},
	chain = { Tail = 0 },
}

local SYLVA_STAG_RIG: VoxelRig = {
	roles = {
		Head = "head",
		Motes = "circle",
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		Tail = "tail",
	},
	chain = { Tail = 0 },
}

-- Articulations des monstres du Désert (tools/blender/build_<monstre>.py). Pattes du milieu des insectes : legA / legB.
local SCARAB_RIG: VoxelRig = {
	roles = {
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		LegML = "legB",
		LegMR = "legA",
		Head = "head",
	},
}
local SAND_PUFF_RIG: VoxelRig = {
	roles = {
		Head = "head",
		EarL = "head",
		EarR = "head",
		ArmL = "armL",
		ArmR = "armR",
		LegL = "legA",
		LegR = "legB",
		Tail = "tail",
		Puff = "tail",
	},
	chain = { Tail = 0, Puff = 1 },
	pivotFrom = { EarL = "Head", EarR = "Head" },
}
local CACTUS_PUG_RIG: VoxelRig = {
	roles = { LegFL = "legFL", LegFR = "legFR", LegBL = "legBL", LegBR = "legBR", Head = "head", Tail = "tail" },
	chain = { Tail = 0 },
}
local SUN_SCARAB_RIG: VoxelRig = {
	roles = {
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		LegML = "legB",
		LegMR = "legA",
		Head = "head",
		Orb = "circle",
	},
}
local DUNE_SPHINX_RIG: VoxelRig = {
	roles = {
		Head = "head",
		Halo = "circle",
		LegFL = "legFL",
		LegFR = "legFR",
		WingL = "wingFoldL",
		WingR = "wingFoldR",
		Tail = "tail",
		TailTip = "tail",
	},
	chain = { Tail = 0, TailTip = 1 },
}
local MIRAGE_COBRA_RIG: VoxelRig = {
	roles = { Neck = "head", Head = "head", Gem = "circle", Tail = "tail" },
	chain = { Tail = 0 },
	pivotFrom = { Head = "Neck" },
}
local SARCOPHAGUS_COBRA_RIG: VoxelRig = { roles = { Neck = "head", Head = "head" }, pivotFrom = { Head = "Neck" } }
local SANDSTORM_SCORPION_RIG: VoxelRig = {
	roles = {
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		LegML = "legB",
		LegMR = "legA",
		Head = "head",
		ClawL = "armL",
		ClawR = "armR",
		Storm = "circle",
		Dust = "circle",
		Tail0 = "tail",
		Tail1 = "tail",
		Tail2 = "tail",
		Tail3 = "tail",
		Tail4 = "tail",
		Tail5 = "tail",
	},
	chain = { Tail0 = 0, Tail1 = 1, Tail2 = 2, Tail3 = 3, Tail4 = 4, Tail5 = 5 },
}
local ECLIPSE_JACKAL_RIG: VoxelRig = {
	roles = {
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		Head = "head",
		Eclipse = "head",
		Tail0 = "tail",
		Tail1 = "tail",
		Smoke = "tail",
	},
	chain = { Tail0 = 0, Tail1 = 1, Smoke = 2 },
	pivotFrom = { Eclipse = "Head" },
}
local PYRAMID_WYRM_RIG: VoxelRig = {
	roles = {
		Head = "head",
		Cap = "circle",
		Storm = "circle",
		Shard = "circle",
		Seg0 = "tail",
		Seg1 = "tail",
		Seg2 = "tail",
		Tip = "tail",
	},
	chain = { Seg0 = 0, Seg1 = 1, Seg2 = 2, Tip = 3 },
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
		hitbox = Vector3.new(4.4, 4.2, 4.4),
		rootHeight = 2.1,
		anim = { style = "Hop", speed = 3, amplitude = 0.4 },
		parts = voxelModel(Falotin, 2.1, FALOTIN_RIG),
		rig = FALOTIN_RIG,
	},
	{
		-- Lapin de feuillage aux oreilles en feuilles, fleurs roses ; modèle de tools/blender/build_bramble_bunny.py.
		id = "BrambleBunny",
		displayName = "Bramble-Bunny",
		rarity = "Common",
		zone = "EnchantedForest",
		spawnWeight = 40,
		behavior = "Wander",
		walkSpeed = 7,
		fleeSpeed = 14,
		detectRadius = 0,
		hitbox = Vector3.new(4, 4.2, 4.6),
		rootHeight = 2.1,
		anim = { style = "Hop", speed = 5, amplitude = 0.7 },
		parts = concat({
			part("Body", "Block", Vector3.new(2.2, 1.9, 2.6), CFrame.new(0, -1, 0.6), Color3.fromHex("6f8432")),
			part("Head", "Block", Vector3.new(1.9, 1.4, 1.4), CFrame.new(0, -0.4, -1.1), Color3.fromHex("b3c26c")),
			part("EarL", "Block", Vector3.new(0.6, 1.5, 0.3), CFrame.new(-0.5, 1.2, -0.9), Color3.fromHex("8aa142")),
			part("EarR", "Block", Vector3.new(0.6, 1.5, 0.3), CFrame.new(0.5, 1.2, -0.9), Color3.fromHex("8aa142")),
			part("Tail", "Ball", Vector3.new(0.9, 0.9, 0.9), CFrame.new(0, -1.1, 2), Color3.fromHex("dbe5ae")),
		}, eyes(-0.3, -1.8, 0.5, 0.4)),
		rig = BRAMBLE_BUNNY_RIG,
	},
	{
		-- Renard roux en cubes, collier de mousse, queue-champignon géante ; modèle de tools/blender/build_spore_fox.py.
		id = "SporeFox",
		displayName = "Spore-Fox",
		rarity = "Uncommon",
		zone = "EnchantedForest",
		spawnWeight = 25,
		behavior = "Wander",
		walkSpeed = 8,
		fleeSpeed = 15,
		detectRadius = 0,
		hitbox = Vector3.new(4, 5.2, 6),
		rootHeight = 2.6,
		anim = { style = "Gallop", speed = 8, amplitude = 0.25 },
		parts = concat({
			part("Body", "Block", Vector3.new(1.4, 1.2, 2.8), CFrame.new(0, -0.8, 0.2), Color3.fromHex("c4602a")),
			part("Head", "Block", Vector3.new(1.8, 1.3, 1.3), CFrame.new(0, 0.3, -1.4), Color3.fromHex("dc7c3a")),
			part("Snout", "Block", Vector3.new(0.7, 0.5, 0.8), CFrame.new(0, 0, -2.4), Color3.fromHex("d9c9b2")),
			part("Legs", "Block", Vector3.new(1.3, 1.4, 2.2), CFrame.new(0, -1.9, 0.2), Color3.fromHex("5c2c24")),
			part("Stem", "Block", Vector3.new(1, 1.5, 1), CFrame.new(0, 0, 2), Color3.fromHex("b3a594")),
			part("Cap", "Block", Vector3.new(2.6, 0.7, 2.6), CFrame.new(0, 1, 2), Color3.fromHex("8a5fd0")),
			part("CapTop", "Block", Vector3.new(1.6, 1.1, 1.6), CFrame.new(0, 1.9, 2), Color3.fromHex("4a3796")),
		}, eyes(0.4, -2.1, 0.5, 0.4)),
		rig = SPORE_FOX_RIG,
	},
	{
		-- Tortue de racines et de mousse, un arbre fleuri sur la carapace ; modèle de tools/blender/build_sapling_turtle.py.
		id = "SaplingTurtle",
		displayName = "Sapling-Turtle",
		rarity = "Uncommon",
		zone = "EnchantedForest",
		spawnWeight = 25,
		behavior = "Wander",
		walkSpeed = 4,
		fleeSpeed = 9,
		detectRadius = 0,
		hitbox = Vector3.new(5, 6.4, 6),
		rootHeight = 3.2,
		anim = { style = "Gallop", speed = 5, amplitude = 0.12 },
		parts = concat({
			part("Shell", "Block", Vector3.new(3.6, 1.8, 4.2), CFrame.new(0, -0.9, 0.2), Color3.fromHex("74902f")),
			part("Belly", "Block", Vector3.new(3, 0.7, 3.6), CFrame.new(0, -2, 0.2), Color3.fromHex("553528")),
			part("Head", "Block", Vector3.new(1.8, 1.3, 1.6), CFrame.new(0, -1.6, -2.5), Color3.fromHex("98a573")),
			part("LegsF", "Block", Vector3.new(4, 1.3, 1.1), CFrame.new(0, -2.5, -1.2), Color3.fromHex("7a5140")),
			part("LegsB", "Block", Vector3.new(4, 1.3, 1.1), CFrame.new(0, -2.5, 1.6), Color3.fromHex("7a5140")),
			part("Trunk", "Block", Vector3.new(0.6, 1.4, 0.6), CFrame.new(0, 0.7, 0), Color3.fromHex("7a5140")),
			part("Canopy", "Block", Vector3.new(3, 1.6, 3), CFrame.new(0, 2.1, 0), Color3.fromHex("6f9a35")),
		}, eyes(-1.5, -3.3, 0.5, 0.4)),
		rig = SAPLING_TURTLE_RIG,
	},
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
		hitbox = Vector3.new(4.6, 5, 4.6),
		rootHeight = 2.3,
		anim = { style = "Fly", speed = 3, amplitude = 1.2 },
		parts = voxelModel(RuneOwl, 2.3, RUNE_OWL_RIG),
		rig = RUNE_OWL_RIG,
	},
	{
		-- Jeune cerf aux bois fleuris, collier de clochettes, queue de fougères ; modèle de
		-- tools/blender/build_sylva_stag.py.
		id = "SylvaStag",
		displayName = "Sylva-Stag",
		rarity = "Rare",
		zone = "EnchantedForest",
		spawnWeight = 13,
		behavior = "Flee",
		walkSpeed = 8,
		fleeSpeed = 15,
		detectRadius = 22,
		hitbox = Vector3.new(4.6, 7.2, 5.8),
		rootHeight = 3.6,
		anim = { style = "Gallop", speed = 8, amplitude = 0.4 },
		parts = concat({
			part("Body", "Block", Vector3.new(1.7, 1.5, 3), CFrame.new(0, -1.4, 0.2), Color3.fromHex("80503e")),
			part("Moss", "Block", Vector3.new(1.8, 0.3, 2.6), CFrame.new(0, -0.6, 0.3), Color3.fromHex("76852c")),
			part("LegsF", "Block", Vector3.new(1.6, 1.5, 0.6), CFrame.new(0, -2.8, -0.8), Color3.fromHex("663e31")),
			part("LegsB", "Block", Vector3.new(1.6, 1.5, 0.6), CFrame.new(0, -2.8, 1.2), Color3.fromHex("663e31")),
			part("Collar", "Block", Vector3.new(2.2, 0.8, 1.8), CFrame.new(0, -0.8, -1.3), Color3.fromHex("3f8f7c")),
			part("Head", "Block", Vector3.new(1.5, 1.3, 1.5), CFrame.new(0, 0.4, -1.8), Color3.fromHex("a0694a")),
			part("AntlerL", "Block", Vector3.new(0.4, 2.3, 0.4), CFrame.new(-1.2, 2.2, -1.2), Color3.fromHex("6e4435")),
			part("AntlerR", "Block", Vector3.new(0.4, 2.3, 0.4), CFrame.new(1.2, 2.2, -1.2), Color3.fromHex("6e4435")),
		}, eyes(0.5, -2.6, 0.45, 0.4)),
		rig = SYLVA_STAG_RIG,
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
		hitbox = Vector3.new(5, 6, 8.5),
		rootHeight = 2.8,
		anim = { style = "Gallop", speed = 9, amplitude = 0.3 },
		parts = voxelModel(BrierBoar, 2.8, BRIER_BOAR_RIG),
		rig = BRIER_BOAR_RIG,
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
		hitbox = Vector3.new(4.5, 10, 7.5),
		rootHeight = 5,
		anim = { style = "Gallop", speed = 7, amplitude = 0.9 },
		parts = voxelModel(ElderwoodStag, 5, ELDERWOOD_STAG_RIG),
		rig = ELDERWOOD_STAG_RIG,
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
		hitbox = Vector3.new(5.5, 7, 4.5),
		rootHeight = 4.2,
		anim = { style = "Twitch", speed = 1.6, amplitude = 0.6 },
		parts = voxelModel(Grimopaille, 4.2, GRIMOPAILLE_RIG),
		rig = GRIMOPAILLE_RIG,
	},
	{
		-- Secret : grand dragon de la forêt primordiale (~30 studs de haut, 50 d'envergure, 37 de long), ailes de canopée,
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
		hitbox = Vector3.new(18, 27, 29),
		rootHeight = 13.5,
		anim = { style = "Fly", speed = 1.6, amplitude = 3 },
		parts = voxelModel(PrimordialWyrm, 13.5, WYRM_RIG),
		rig = WYRM_RIG,
	},
	-- Désert mystérieux (d'après les planches du porteur du projet) : maillages texturés, quelques Parts en repli.
	{
		-- Scarabée-dune : carapace en vagues de sable durci, yeux d'émeraude ; modèle de
		-- tools/blender/build_dune_scarab.py.
		id = "DuneScarab",
		displayName = "Dune-Scarab",
		rarity = "Common",
		zone = "DesertMystery",
		spawnWeight = 25,
		behavior = "Wander",
		walkSpeed = 5,
		fleeSpeed = 11,
		detectRadius = 0,
		hitbox = Vector3.new(4.5, 4, 7),
		rootHeight = 2,
		anim = { style = "Gallop", speed = 7, amplitude = 0.12 },
		parts = concat({
			part("Body", "Block", Vector3.new(2.48, 1.8, 4.2), CFrame.new(0, -1.08, 0.56), Color3.fromHex("d9a65c")),
			part("Head", "Block", Vector3.new(1.89, 1.4, 2.1), CFrame.new(0, 0.4, -1.96), Color3.fromHex("ebc07a")),
		}, eyes(0.6, -3.08, 0.49, 0.45)),
		rig = SCARAB_RIG,
	},
	{
		-- Petit fennec du désert à la queue en nuage de sable ; modèle de
		-- tools/blender/build_sand_puff.py.
		id = "SandPuff",
		displayName = "Sand-Puff",
		rarity = "Common",
		zone = "DesertMystery",
		spawnWeight = 25,
		behavior = "Wander",
		walkSpeed = 8,
		fleeSpeed = 15,
		detectRadius = 0,
		hitbox = Vector3.new(4, 4.5, 5.5),
		rootHeight = 2.25,
		anim = { style = "Hop", speed = 5, amplitude = 0.6 },
		parts = concat({
			part("Body", "Block", Vector3.new(2.2, 2.02, 4.2), CFrame.new(0, -1.22, 0.56), Color3.fromHex("d9a65c")),
			part("Head", "Block", Vector3.new(1.68, 1.57, 2.1), CFrame.new(0, 0.45, -1.96), Color3.fromHex("ebc07a")),
		}, eyes(0.67, -3.08, 0.44, 0.4)),
		rig = SAND_PUFF_RIG,
	},
	{
		-- Carlin-cactus grognon, une fleur sur la tête ; modèle de
		-- tools/blender/build_cactus_pug.py.
		id = "CactusPug",
		displayName = "Cactus-Pug",
		rarity = "Uncommon",
		zone = "DesertMystery",
		spawnWeight = 14,
		behavior = "Wander",
		walkSpeed = 6,
		fleeSpeed = 13,
		detectRadius = 0,
		hitbox = Vector3.new(3.5, 4.5, 6),
		rootHeight = 2.25,
		anim = { style = "Gallop", speed = 8, amplitude = 0.25 },
		parts = concat({
			part("Body", "Block", Vector3.new(1.93, 2.02, 3.6), CFrame.new(0, -1.22, 0.48), Color3.fromHex("4f8f4a")),
			part("Head", "Block", Vector3.new(1.47, 1.57, 1.8), CFrame.new(0, 0.45, -1.68), Color3.fromHex("5fa052")),
		}, eyes(0.67, -2.64, 0.39, 0.35)),
		rig = CACTUS_PUG_RIG,
	},
	{
		-- Scarabée solaire : élytres turquoise et or, orbe de soleil entre les cornes ; modèle de
		-- tools/blender/build_sun_scarab.py.
		id = "SunScarab",
		displayName = "Sun-Scarab",
		rarity = "Uncommon",
		zone = "DesertMystery",
		spawnWeight = 14,
		behavior = "Wander",
		walkSpeed = 6,
		fleeSpeed = 13,
		detectRadius = 0,
		hitbox = Vector3.new(5.5, 5, 6.5),
		rootHeight = 2.5,
		anim = { style = "Gallop", speed = 7, amplitude = 0.15 },
		parts = concat({
			part("Body", "Block", Vector3.new(3.03, 2.25, 3.9), CFrame.new(0, -1.35, 0.52), Color3.fromHex("2f8f8a")),
			part("Head", "Block", Vector3.new(2.31, 1.75, 1.95), CFrame.new(0, 0.5, -1.82), Color3.fromHex("d9a437")),
		}, eyes(0.75, -2.86, 0.6, 0.55)),
		rig = SUN_SCARAB_RIG,
	},
	{
		-- Chat-sphinx ailé, collier de pharaon et petit soleil au-dessus de la tête ; modèle de
		-- tools/blender/build_dune_sphinx.py.
		id = "DuneSphinx",
		displayName = "Dune-Sphinx",
		rarity = "Rare",
		zone = "DesertMystery",
		spawnWeight = 6.5,
		behavior = "Flee",
		walkSpeed = 7,
		fleeSpeed = 16,
		detectRadius = 24,
		hitbox = Vector3.new(6, 6.5, 7),
		rootHeight = 3.25,
		anim = { style = "Fly", speed = 3, amplitude = 1.4 },
		parts = concat({
			part("Body", "Block", Vector3.new(3.3, 2.93, 5.4), CFrame.new(0, -1.76, 0.72), Color3.fromHex("d9a868")),
			part("Head", "Block", Vector3.new(2.52, 2.27, 2.7), CFrame.new(0, 0.65, -2.52), Color3.fromHex("e8bd80")),
		}, eyes(0.97, -3.96, 0.66, 0.6)),
		rig = DUNE_SPHINX_RIG,
	},
	{
		-- Cobra ocre à la coiffe runique, une flamme de cristal au bout de la queue ; modèle de
		-- tools/blender/build_mirage_cobra.py.
		id = "MirageCobra",
		displayName = "Mirage-Cobra",
		rarity = "Rare",
		zone = "DesertMystery",
		spawnWeight = 6.5,
		behavior = "Flee",
		walkSpeed = 6,
		fleeSpeed = 15,
		detectRadius = 24,
		hitbox = Vector3.new(6, 7, 5.5),
		rootHeight = 3.5,
		anim = { style = "Bob", speed = 2.5, amplitude = 0.08 },
		parts = concat({
			part("Body", "Block", Vector3.new(3.3, 3.15, 3.3), CFrame.new(0, -1.89, 0.44), Color3.fromHex("d99a42")),
			part("Head", "Block", Vector3.new(2.52, 2.45, 1.65), CFrame.new(0, 0.7, -1.54), Color3.fromHex("e3bd86")),
		}, eyes(1.05, -2.42, 0.66, 0.6)),
		rig = MIRAGE_COBRA_RIG,
	},
	{
		-- Cobra-sarcophage en blocs de pierre gravés, coiffe bleue et or ; modèle de
		-- tools/blender/build_sarcophagus_cobra.py.
		id = "SarcophagusCobra",
		displayName = "Sarcophagus-Cobra",
		rarity = "Epic",
		zone = "DesertMystery",
		spawnWeight = 6,
		behavior = "Flee",
		walkSpeed = 5,
		fleeSpeed = 16,
		detectRadius = 26,
		hitbox = Vector3.new(6.5, 8.5, 8.5),
		rootHeight = 4.25,
		anim = { style = "Bob", speed = 2, amplitude = 0.08 },
		parts = concat({
			part("Body", "Block", Vector3.new(3.58, 3.83, 5.1), CFrame.new(0, -2.29, 0.68), Color3.fromHex("6b5646")),
			part("Head", "Block", Vector3.new(2.73, 2.97, 2.55), CFrame.new(0, 0.85, -2.38), Color3.fromHex("d9c39a")),
		}, eyes(1.27, -3.74, 0.71, 0.65)),
		rig = SARCOPHAGUS_COBRA_RIG,
	},
	{
		-- Scorpion de roche rouge à veines de lave, pris dans sa propre tempête de sable ; modèle de
		-- tools/blender/build_sandstorm_scorpion.py.
		id = "SandstormScorpion",
		displayName = "Sandstorm-Scorpion",
		rarity = "Legendary",
		zone = "DesertMystery",
		spawnWeight = 2.5,
		behavior = "Flee",
		walkSpeed = 6,
		fleeSpeed = 14,
		detectRadius = 28,
		hitbox = Vector3.new(10, 8.5, 8.5),
		rootHeight = 4.25,
		anim = { style = "Gallop", speed = 7, amplitude = 0.2 },
		parts = concat({
			part("Body", "Block", Vector3.new(5.5, 3.83, 5.1), CFrame.new(0, -2.29, 0.68), Color3.fromHex("b0532f")),
			part("Head", "Block", Vector3.new(4.2, 2.97, 2.55), CFrame.new(0, 0.85, -2.38), Color3.fromHex("2f2733")),
		}, eyes(1.27, -3.74, 1.1, 1)),
		rig = SANDSTORM_SCORPION_RIG,
	},
	{
		-- Chacal d'ombre marqué de runes dorées, une éclipse derrière la tête ; modèle de
		-- tools/blender/build_eclipse_jackal.py.
		id = "EclipseJackal",
		displayName = "Eclipse-Jackal",
		rarity = "Mythic",
		zone = "DesertMystery",
		spawnWeight = 0.45,
		behavior = "Blink",
		walkSpeed = 8,
		fleeSpeed = 17,
		detectRadius = 30,
		hitbox = Vector3.new(4.5, 9, 10),
		rootHeight = 4.5,
		anim = { style = "Gallop", speed = 8, amplitude = 0.35 },
		parts = concat({
			part("Body", "Block", Vector3.new(2.48, 4.05, 7.5), CFrame.new(0, -2.43, 1), Color3.fromHex("2a2530")),
			part("Head", "Block", Vector3.new(1.89, 3.15, 3.75), CFrame.new(0, 0.9, -3.5), Color3.fromHex("3a3442")),
		}, eyes(1.35, -5.5, 0.49, 0.45)),
		rig = ECLIPSE_JACKAL_RIG,
	},
	{
		-- Ver des sables bâti en blocs de temple, pyramidion d'or flottant ; modèle de
		-- tools/blender/build_pyramid_wyrm.py.
		id = "PyramidWyrm",
		displayName = "Pyramid-Wyrm",
		rarity = "Secret",
		zone = "DesertMystery",
		spawnWeight = 0.05,
		behavior = "Blink",
		walkSpeed = 5,
		fleeSpeed = 13,
		detectRadius = 36,
		hitbox = Vector3.new(13, 20.5, 27),
		rootHeight = 10.25,
		anim = { style = "Gallop", speed = 2.4, amplitude = 0.3 },
		parts = concat({
			part("Body", "Block", Vector3.new(7.15, 9.22, 21.9), CFrame.new(0, -5.54, 2.92), Color3.fromHex("c8a06c")),
			part(
				"Head",
				"Block",
				Vector3.new(5.46, 7.17, 10.95),
				CFrame.new(0, 2.05, -10.22),
				Color3.fromHex("d9a437")
			),
		}, eyes(3.07, -16.06, 1.43, 1.3)),
		rig = PYRAMID_WYRM_RIG,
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
