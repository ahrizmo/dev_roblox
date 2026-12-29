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
-- circle (tourne autour de l'axe vertical de son pivot), pageL / pageR (grimoire en orbite qui s'ouvre et se ferme),
-- halo (tourne face au joueur, comme une roue), scytheL / scytheR (faux de mante), hoverL / hoverR (poing, main ou orbe
-- détaché qui flotte à côté du corps et frappe devant), wheel (roue d'horloge : tourne autour de VoxelRig.axes).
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
	| "halo"
	| "wheel"
	| "scytheL"
	| "scytheR"
	| "hoverL"
	| "hoverR"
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
	anim: { style: AnimStyle, speed: number, amplitude: number, gait: string?, idle: string? }, -- gait : démarche propre (MonsterGait) ; idle : attente propre (IdleMotion)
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
	-- Rôle wheel : axe de rotation de la roue (repère du Root) ; sa longueur donne la vitesse, son sens celui de la roue.
	axes: { [string]: Vector3 }?,
	-- Groupe porté par un autre : il suit la rotation de son rôle en plus d'avoir la sienne (la barbe suit la tête).
	-- Un groupe wheel peut aussi avoir un rang dans `chain` : il suit alors ce segment de queue.
	follow: { [string]: string }?,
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

local VOID_LARVA_RIG: VoxelRig = {
	roles = {
		Head = "head",
		Flame = "head",
		Motes = "circle",
		Tail0 = "tail",
		Tail1 = "tail",
		Tail2 = "tail",
		Tail3 = "tail",
	},
	chain = { Tail0 = 0, Tail1 = 1, Tail2 = 2, Tail3 = 3 },
	pivotFrom = { Flame = "Head" },
}
local SHARD_CHAMELEON_RIG: VoxelRig = {
	roles = {
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		Head = "head",
		Tail0 = "tail",
		Tail1 = "tail",
	},
	chain = { Tail0 = 0, Tail1 = 1 },
}
local VOID_SENTINEL_RIG: VoxelRig = {
	roles = { Head = "head", FistL = "hoverL", FistR = "hoverR", Rocks = "circle" },
}
local RIFT_MANTIS_RIG: VoxelRig = {
	roles = {
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		Head = "head",
		Abdomen = "tail",
		Ring = "halo",
		ArmL = "scytheL",
		ArmR = "scytheR",
	},
	chain = { Abdomen = 0 },
}
local CIPHER_LEVIATHAN_RIG: VoxelRig = {
	roles = {
		Head = "head",
		WingL = "wingFoldL",
		WingR = "wingFoldR",
		Chain = "swing",
		Tail0 = "tail",
		Tail1 = "tail",
		Tail2 = "tail",
		Tail3 = "tail",
		Tail4 = "tail",
	},
	chain = { Tail0 = 0, Tail1 = 1, Tail2 = 2, Tail3 = 3, Tail4 = 4 },
}
local VOID_SOVEREIGN_RIG: VoxelRig = {
	roles = {
		Head = "head",
		Halo = "halo",
		Swirl = "circle",
		Motes = "circle",
		ArmL = "armL",
		ArmR = "armR",
		HandL = "hoverL",
		HandR = "hoverR",
		OrbAL = "hoverL",
		OrbAR = "hoverR",
		OrbBL = "hoverL",
		OrbBR = "hoverR",
	},
}

-- Roues d'horloge : axes affichés par tools/blender/build_paradox_wyrm.py. Tout ce que porte la tête la suit.
local PARADOX_WYRM_RIG: VoxelRig = {
	roles = {
		Neck = "head",
		Head = "head",
		Beard = "swing",
		Halo = "wheel",
		HaloIn = "wheel",
		Core = "wheel",
		GearL = "wheel",
		GearR = "wheel",
		DialL = "wheel",
		DialR = "wheel",
		Astro = "wheel",
		WingL = "wingFoldL",
		WingR = "wingFoldR",
		ScytheL = "scytheL",
		ScytheR = "scytheR",
		Tail0 = "tail",
		Tail1 = "tail",
		Tail2 = "tail",
		Debris = "circle",
	},
	chain = { Tail0 = 0, Tail1 = 1, Tail2 = 2, Astro = 2 },
	pivotFrom = { Head = "Neck" },
	axes = {
		Core = Vector3.new(0, 0, -1),
		Halo = Vector3.new(0, 0.535, -0.272),
		HaloIn = Vector3.new(0, -0.891, 0.454),
		GearL = Vector3.new(-0.646, 0.161, -0.444),
		GearR = Vector3.new(-0.646, -0.161, 0.444),
		DialL = Vector3.new(1.049, -0.262, 0.721),
		DialR = Vector3.new(1.049, 0.262, -0.721),
		Astro = Vector3.new(-0.287, 1.338, -0.829),
	},
	follow = { Beard = "Neck", Halo = "Neck", HaloIn = "Neck" },
}

-- Articulations des monstres du Volcan et des Îles célestes
local CINDER_PUFF_RIG: VoxelRig = {
	roles = {
		Head = "head", -- la flamme,
		ArmL = "armL",
		ArmR = "armR",
		LegL = "legA",
		LegR = "legB",
		Tail = "tail",
		Motes = "circle",
	},
	chain = { Tail = 0 },
}
-- Les poings suivent les bras.
local CRATER_GOLEM_RIG: VoxelRig = {
	roles = {
		Head = "head",
		ArmL = "armL",
		ArmR = "armR",
		FistL = "armL",
		FistR = "armR",
		LegL = "legA",
		LegR = "legB",
	},
	pivotFrom = { FistL = "ArmL", FistR = "ArmR" },
}
local EMBER_SALAMANDER_RIG: VoxelRig = {
	roles = {
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		Head = "head",
		Tail0 = "tail",
		Tail1 = "tail",
		Tail2 = "tail",
	},
	chain = { Tail0 = 0, Tail1 = 1, Tail2 = 2 },
}
local MAGMA_TOAD_RIG: VoxelRig = {
	roles = { LegFL = "legFL", LegFR = "legFR", LegBL = "legBL", LegBR = "legBR", Head = "head", Pouch = "head" },
	pivotFrom = { Pouch = "Head" },
}
local OBSIDIAN_IMP_RIG: VoxelRig = {
	roles = {
		Head = "head",
		ArmL = "armL",
		ArmR = "armR",
		LegL = "legA",
		LegR = "legB",
		WingL = "wingFoldL",
		WingR = "wingFoldR",
		Tail = "tail",
		Tip = "tail",
	},
	chain = { Tail = 0, Tip = 1 },
}
local BASALT_CRAB_RIG: VoxelRig = {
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
	},
}
local BRIMSTONE_HOUND_RIG: VoxelRig = {
	roles = {
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		Head = "head",
		Tail0 = "tail",
		Tail1 = "tail",
	},
	chain = { Tail0 = 0, Tail1 = 1 },
}
local MAGMA_HOUND_RIG: VoxelRig = {
	roles = {
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		Head = "head",
		Tail0 = "tail",
		Tail1 = "tail",
	},
	chain = { Tail0 = 0, Tail1 = 1 },
}
local METEOR_HYDRA_RIG: VoxelRig = {
	roles = {
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		Head = "head",
		HeadL = "head",
		HeadR = "head",
		Meteors = "circle",
		Tail0 = "tail",
		Tail1 = "tail",
		Tail2 = "tail",
	},
	chain = { Tail0 = 0, Tail1 = 1, Tail2 = 2 },
}
local FROSTFIRE_LICH_RIG: VoxelRig = {
	roles = {
		Head = "head",
		Cape = "swing",
		Loin = "swing",
		ArmL = "armL",
		ArmR = "armR",
		LegL = "legA",
		LegR = "legB",
		Staff = "armL",
		Disc = "circle",
	},
	pivotFrom = { Staff = "ArmL" },
}
local CLOUD_LAMB_RIG: VoxelRig = {
	roles = {
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		Head = "head",
		EarL = "head",
		EarR = "head",
		Tail = "tail",
		Sparks = "circle",
	},
	chain = { Tail = 0 },
	pivotFrom = { EarL = "Head", EarR = "Head" },
}
local TEMPEST_PEGASUS_RIG: VoxelRig = {
	roles = {
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		Head = "head",
		WingL = "wingFoldL",
		WingR = "wingFoldR",
		Tail0 = "tail",
		Tail1 = "tail",
	},
	chain = { Tail0 = 0, Tail1 = 1 },
}
local MARBLE_LION_RIG: VoxelRig = {
	roles = {
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		Head = "head",
		Tail0 = "tail",
		Tail1 = "tail",
	},
	chain = { Tail0 = 0, Tail1 = 1 },
}
local SUNBEAM_DOVE_RIG: VoxelRig = {
	roles = {
		Head = "head",
		WingL = "wingFoldL",
		WingR = "wingFoldR",
		Legs = "swing",
		Tail = "tail",
		Motes = "circle",
	},
	chain = { Tail = 0 },
}
local CONSTELLATION_SERAPH_RIG: VoxelRig = {
	roles = {
		Head = "head",
		Halo = "halo",
		Legs = "swing",
		Tail = "tail",
		WingL = "wingFoldL",
		WingR = "wingFoldR",
		LowL = "wingFoldL",
		LowR = "wingFoldR",
		Orbit = "circle",
	},
	chain = { Tail = 0 },
}
-- Halo tenu au-dessus de la tête ; l'anneau d'or fait partie du torse, les mains restent dessus
local ASTRAL_NEXUS_RIG: VoxelRig = {
	roles = {
		Head = "head",
		Halo = "head",
		Tail = "tail",
		ArmL = "armL",
		ArmR = "armR",
		WingL = "wingFoldL",
		WingR = "wingFoldR",
		LowL = "wingFoldL",
		LowR = "wingFoldR",
		Orbit = "circle",
	},
	chain = { Tail = 0 },
	pivotFrom = { Halo = "Head" },
}
-- Ailes = éventails de lames-canons ; cubes de combat et arcs de lumière en orbite ; jambes d'une pièce, plantées au sol
local AEGIS_CORE_RIG: VoxelRig = {
	roles = {
		Head = "head",
		Halo = "head",
		ArmL = "armL",
		ArmR = "armR",
		LegL = "legA",
		LegR = "legB",
		WingL = "wingFoldL",
		WingR = "wingFoldR",
		LowL = "wingFoldL",
		LowR = "wingFoldR",
		Orbit = "circle",
	},
	pivotFrom = { Halo = "Head" },
}
-- Bras = les deux grands tentacules verts de devant ; petits champignons-lanternes en orbite
local KINTSU_REVENANT_RIG: VoxelRig = {
	roles = {
		Head = "head",
		ArmL = "armL",
		ArmR = "armR",
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		HangF = "swing",
		WingL = "wingFoldL", -- queues du haut, en éventail
		WingR = "wingFoldR",
		LowL = "wingFoldL", -- queues du bas
		LowR = "wingFoldR",
		Tail = "tail", -- queue du milieu
		Orbit = "circle",
	},
	chain = { Tail = 0 },
}
local MIRAGE_SERAPH_RIG: VoxelRig = {
	roles = {
		Head = "head",
		Halo = "head",
		ArmL = "armL",
		ArmR = "armR",
		LegFL = "legFL",
		LegFR = "legFR",
		HangF = "swing", -- pagne et plumes
		WingL = "wingFoldL",
		WingR = "wingFoldR",
		LowL = "wingFoldL", -- plumes basses, grand anneau et ruban
		LowR = "wingFoldR",
		Tail = "tail", -- rubans du dos
		Orbit = "circle",
	},
	chain = { Tail = 0 },
	pivotFrom = { Halo = "Head" },
}
-- Serpent enroulé : le cou porte la tête, la couronne et les écharpes de vent ; les anneaux du corps font la queue.
local GLACIER_WYRM_RIG: VoxelRig = {
	roles = {
		Neck = "head",
		Head = "head",
		Halo = "head",
		WingL = "wingFoldL", -- écharpes de vent du haut
		WingR = "wingFoldR",
		LowL = "wingFoldL",
		LowR = "wingFoldR",
		Coil0 = "tail",
		Coil1 = "tail",
		Coil2 = "tail",
		Coil3 = "tail",
		Orbit = "circle",
	},
	chain = { Coil0 = 0, Coil1 = 1, Coil2 = 2, Coil3 = 3 },
	follow = { Head = "Neck", Halo = "Neck", WingL = "Neck", WingR = "Neck", LowL = "Neck", LowR = "Neck" },
}
-- Cerf : la tête porte toute la ramure et les quatre lanternes ; rubans de lumière et pétales en orbite
local SYLVAN_SOVEREIGN_RIG: VoxelRig = {
	roles = {
		Head = "head",
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		LampAL = "swing",
		LampAR = "swing",
		LampBL = "swing",
		LampBR = "swing",
		Tail0 = "tail",
		Tail1 = "tail",
		Tail2 = "tail",
		Orbit = "circle",
	},
	chain = { Tail0 = 0, Tail1 = 1, Tail2 = 2 },
	follow = { LampAL = "Head", LampAR = "Head", LampBL = "Head", LampBR = "Head" },
}
local SPORE_SOVEREIGN_RIG: VoxelRig = {
	roles = {
		Head = "head",
		ArmL = "armL",
		ArmR = "armR",
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		HangB = "swing",
		Orbit = "circle",
		Tail0 = "tail",
		Tail1 = "tail",
		Tail2 = "tail",
		Tail3 = "tail",
	},
	chain = { Tail0 = 0, Tail1 = 1, Tail2 = 2, Tail3 = 3 },
}
-- Aiguilles, hublots et rouages de la mâchoire tournent (axes affichés par build_chrono_kraken.py, inversés pour les aiguilles :
-- vues de face, elles tournent dans le bon sens) ; les pendules suivent leur tentacule.
local CHRONO_KRAKEN_RIG: VoxelRig = {
	roles = {
		Head = "head",
		Halo = "head",
		Hour = "wheel",
		Minute = "wheel",
		PortL = "wheel",
		PortR = "wheel",
		JawL = "wheel",
		JawR = "wheel",
		ArmL = "armL",
		ArmR = "armR",
		PendL = "swing",
		PendR = "swing",
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		HangF = "swing",
		HangB = "swing",
		Orbit = "circle",
	},
	axes = {
		Hour = Vector3.new(0, 0, 0.35),
		Minute = Vector3.new(0, 0, 1.6),
		PortL = Vector3.new(-0.8, 0, 0),
		PortR = Vector3.new(-0.8, 0, 0),
		JawL = Vector3.new(0.434, 0, 0.789),
		JawR = Vector3.new(0.434, 0, -0.789),
	},
	pivotFrom = { Halo = "Head" },
	follow = { Hour = "Head", Minute = "Head", PortL = "Head", PortR = "Head", PendL = "ArmL", PendR = "ArmR" },
}
local GALAXY_DRAGON_RIG: VoxelRig = {
	roles = {
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		Head = "head",
		Neck = "head",
		Galaxy = "circle",
		Comets = "circle",
		Tail0 = "tail",
		Tail1 = "tail",
		Tail2 = "tail",
	},
	chain = { Tail0 = 0, Tail1 = 1, Tail2 = 2 },
	pivotFrom = { Head = "Neck" },
}

-- Articulations des monstres des Montagnes glacées
local SNOW_SEAL_RIG: VoxelRig = {
	roles = { Head = "head", ArmL = "wingFoldL", ArmR = "wingFoldR", Tail = "tail" },
	chain = { Tail = 0 },
}
local FROST_PANGOLIN_RIG: VoxelRig = {
	roles = {
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		Head = "head",
		Tail0 = "tail",
		Tail1 = "tail",
		Tail2 = "tail",
	},
	chain = { Tail0 = 0, Tail1 = 1, Tail2 = 2 },
}
local GLACIER_RAM_RIG: VoxelRig = {
	roles = { LegFL = "legFL", LegFR = "legFR", LegBL = "legBL", LegBR = "legBR", Head = "head", Tail = "tail" },
	chain = { Tail = 0 },
}
local FROST_YETI_RIG: VoxelRig = {
	roles = {
		Head = "head",
		ArmL = "armL",
		ArmR = "armR",
		LegL = "legA",
		LegR = "legB",
		Tail = "tail",
		Motes = "circle",
	},
	chain = { Tail = 0 },
}
local STALAGMITE_BEAR_RIG: VoxelRig = {
	roles = { LegFL = "legFL", LegFR = "legFR", LegBL = "legBL", LegBR = "legBR", Head = "head", Tail = "tail" },
	chain = { Tail = 0 },
}
local NIMBUS_CHIRP_RIG: VoxelRig = {
	roles = { Head = "head", WingL = "wingFoldL", WingR = "wingFoldR", Legs = "swing", Tail = "tail", Swirl = "circle" },
	chain = { Tail = 0 },
}
local GALE_GRYPH_RIG: VoxelRig = {
	roles = {
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		Head = "head",
		WingL = "wingFoldL",
		WingR = "wingFoldR",
		Tail = "tail",
		Wind = "circle",
	},
	chain = { Tail = 0 },
}
local AETHER_OWL_RIG: VoxelRig = {
	roles = {
		Head = "headTurn",
		WingL = "wingFoldL",
		WingR = "wingFoldR",
		Legs = "swing",
		Tail = "tail",
		Lantern = "swing",
		Motes = "circle",
	},
	chain = { Tail = 0 },
}
local SKY_WYRM_RIG: VoxelRig = {
	roles = {
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		Head = "head",
		Tail0 = "tail",
		Tail1 = "tail",
		Motes = "circle",
	},
	chain = { Tail0 = 0, Tail1 = 1 },
}
local ECHO_JELLY_RIG: VoxelRig = {
	roles = { Head = "head", TentFL = "swing", TentFR = "swing", TentBL = "swing", TentBR = "swing" },
}
local WARP_AXOLOTL_RIG: VoxelRig = {
	roles = {
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		Head = "head",
		EarL = "head",
		EarR = "head",
		Tail0 = "tail",
		Tail1 = "tail",
		Motes = "circle",
	},
	chain = { Tail0 = 0, Tail1 = 1 },
	pivotFrom = { EarL = "Head", EarR = "Head" },
}
local HOURGLASS_STAG_RIG: VoxelRig = {
	roles = {
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		Head = "head",
		Tail = "tail",
		Halo = "circle",
	},
	chain = { Tail = 0 },
	follow = { Halo = "Head" },
}
local SNOWBALL_PENGUIN_RIG: VoxelRig = {
	roles = { Head = "head", WingL = "wingFoldL", WingR = "wingFoldR", LegL = "legA", LegR = "legB", Tail = "tail" },
	chain = { Tail = 0 },
}
local FROST_FOX_RIG: VoxelRig = {
	roles = {
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		Head = "head",
		Tail0 = "tail",
		Tail1 = "tail",
	},
	chain = { Tail0 = 0, Tail1 = 1 },
}
local GLACIER_MAMMOTH_RIG: VoxelRig = {
	roles = {
		LegFL = "legFL",
		LegFR = "legFR",
		LegBL = "legBL",
		LegBR = "legBR",
		Head = "head",
		Trunk = "head",
		Tail = "tail",
	},
	chain = { Tail = 0 },
	pivotFrom = { Trunk = "Head" },
}
local FROST_CORSAIR_RIG: VoxelRig =
	{ roles = { Head = "head", Cape = "swing", ArmL = "armL", ArmR = "armR", LegL = "legA", LegR = "legB" } }
local AURORA_PHOENIX_RIG: VoxelRig = {
	roles = {
		Head = "head",
		WingL = "wingFoldL",
		WingR = "wingFoldR",
		Legs = "swing",
		Motes = "circle",
		Tail0 = "tail",
		Tail1 = "tail",
	},
	chain = { Tail0 = 0, Tail1 = 1 },
}

local MONSTERS: { MonsterDef } = {
	{
		-- Petit champignon violet aux taches lumineuses, une lanterne pendue dans le dos ; modèle voxel
		-- de tools/blender/build_falotin.py (assets/monsters/falotin/).
		id = "Falotin",
		displayName = "Lantern-Cap",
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
		displayName = "Grimoire-Scarecat",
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
	{
		-- Méduse de nuit, une étoile menthe sur chaque face ; modèle de
		-- tools/blender/build_echo_jelly.py.
		id = "EchoJelly",
		displayName = "Echo-Jelly",
		rarity = "Common",
		zone = "MysteryDimension",
		spawnWeight = 50,
		behavior = "Wander",
		walkSpeed = 6,
		fleeSpeed = 12,
		detectRadius = 0,
		hitbox = Vector3.new(4, 4.6, 4),
		rootHeight = 2.3,
		anim = { style = "Float", speed = 2, amplitude = 0.4, gait = "Crawl" },
		parts = concat({
			part("Body", "Block", Vector3.new(2.00, 0.20, 2.00), CFrame.new(0, -0.49, 0.00), Color3.fromHex("241b42")),
			part("Head", "Block", Vector3.new(2.60, 1.90, 2.60), CFrame.new(0, 0.97, 0.00), Color3.fromHex("c9bbec")),
		}, eyes(0.97, -1.30, 0.58, 0.46)),
		rig = ECHO_JELLY_RIG,
	},
	{
		-- Axolotl du vide aux branchies roses, queue ourlée de lumière ; modèle de
		-- tools/blender/build_warp_axolotl.py.
		id = "WarpAxolotl",
		displayName = "Warp-Axolotl",
		rarity = "Uncommon",
		zone = "MysteryDimension",
		spawnWeight = 28,
		behavior = "Wander",
		walkSpeed = 7,
		fleeSpeed = 13,
		detectRadius = 0,
		hitbox = Vector3.new(4.8, 4.2, 7.6),
		rootHeight = 2.1,
		anim = { style = "Float", speed = 2.2, amplitude = 0.35, gait = "Slither" },
		parts = concat({
			part("Body", "Block", Vector3.new(1.74, 1.74, 2.09), CFrame.new(0, -0.41, -0.24), Color3.fromHex("2b2653")),
			part("Head", "Block", Vector3.new(2.09, 1.56, 0.99), CFrame.new(0, -0.29, -2.13), Color3.fromHex("332d62")),
		}, eyes(-0.29, -2.63, 0.46, 0.37)),
		rig = WARP_AXOLOTL_RIG,
	},
	{
		-- Cerf d'os creux, du sable d'or coule dans son poitrail et sa queue ; modèle de
		-- tools/blender/build_hourglass_stag.py.
		id = "HourglassStag",
		displayName = "Hourglass-Stag",
		rarity = "Rare",
		zone = "MysteryDimension",
		spawnWeight = 13,
		behavior = "Flee",
		walkSpeed = 8,
		fleeSpeed = 18,
		detectRadius = 24,
		hitbox = Vector3.new(4.6, 9.1, 9.4),
		rootHeight = 4.55,
		anim = { style = "Gallop", speed = 7, amplitude = 0.3 },
		parts = concat({
			part("Body", "Block", Vector3.new(1.75, 1.75, 3.85), CFrame.new(0, -0.74, 0.24), Color3.fromHex("cfc3bb")),
			part("Head", "Block", Vector3.new(4.10, 3.77, 2.98), CFrame.new(0, 1.96, -1.82), Color3.fromHex("e8dfd6")),
		}, eyes(1.96, -3.31, 0.91, 0.73)),
		rig = HOURGLASS_STAG_RIG,
	},
	{
		-- Boule du vide aux yeux brûlants, une flamme rose sur la tête ; modèle de
		-- tools/blender/build_void_larva.py.
		id = "VoidLarva",
		displayName = "Void-Larva",
		rarity = "Common",
		zone = "MysteryDimension",
		spawnWeight = 50,
		behavior = "Wander",
		walkSpeed = 6,
		fleeSpeed = 12,
		detectRadius = 0,
		hitbox = Vector3.new(4, 4.8, 5),
		rootHeight = 2.4,
		anim = { style = "Float", speed = 2.4, amplitude = 0.25, gait = "Crawl" },
		parts = concat({
			part("Body", "Block", Vector3.new(2.2, 2.16, 3.0), CFrame.new(0, -1.3, 0.4), Color3.fromHex("3a2c5c")),
			part("Head", "Block", Vector3.new(1.68, 1.68, 1.5), CFrame.new(0, 0.48, -1.4), Color3.fromHex("4a3a70")),
		}, eyes(0.72, -2.2, 0.44, 0.4)),
		rig = VOID_LARVA_RIG,
	},
	{
		-- Caméléon d'éclats de cristal, casque dentelé et queue en spirale ; modèle de
		-- tools/blender/build_shard_chameleon.py.
		id = "ShardChameleon",
		displayName = "Shard-Chameleon",
		rarity = "Uncommon",
		zone = "MysteryDimension",
		spawnWeight = 28,
		behavior = "Wander",
		walkSpeed = 6,
		fleeSpeed = 13,
		detectRadius = 0,
		hitbox = Vector3.new(5, 5, 7.5),
		rootHeight = 2.5,
		anim = { style = "Gallop", speed = 7, amplitude = 0.12, gait = "Stalk" },
		parts = concat({
			part("Body", "Block", Vector3.new(2.75, 2.25, 4.5), CFrame.new(0, -1.35, 0.6), Color3.fromHex("3a3080")),
			part("Head", "Block", Vector3.new(2.1, 1.75, 2.25), CFrame.new(0, 0.5, -2.1), Color3.fromHex("5548a0")),
		}, eyes(0.75, -3.3, 0.55, 0.5)),
		rig = SHARD_CHAMELEON_RIG,
	},
	{
		-- Golem du vide percé d'un anneau de lumière, deux poings détachés ; modèle de
		-- tools/blender/build_void_sentinel.py.
		id = "VoidSentinel",
		displayName = "Void-Sentinel",
		rarity = "Rare",
		zone = "MysteryDimension",
		spawnWeight = 13,
		behavior = "Flee",
		walkSpeed = 6,
		fleeSpeed = 15,
		detectRadius = 24,
		hitbox = Vector3.new(8, 7, 5),
		rootHeight = 3.5,
		anim = { style = "Float", speed = 1.6, amplitude = 0.3, gait = "March" },
		parts = concat({
			part("Body", "Block", Vector3.new(4.4, 3.15, 3.0), CFrame.new(0, -1.89, 0.4), Color3.fromHex("2a2438")),
			part("Head", "Block", Vector3.new(3.36, 2.45, 1.5), CFrame.new(0, 0.7, -1.4), Color3.fromHex("3a3350")),
		}, eyes(1.05, -2.2, 0.88, 0.8)),
		rig = VOID_SENTINEL_RIG,
	},
	{
		-- Mante noire aux longues faux, un anneau de faille au-dessus du dos ; modèle de
		-- tools/blender/build_rift_mantis.py.
		id = "RiftMantis",
		displayName = "Rift-Mantis",
		rarity = "Epic",
		zone = "MysteryDimension",
		spawnWeight = 6,
		behavior = "Flee",
		walkSpeed = 7,
		fleeSpeed = 17,
		detectRadius = 26,
		hitbox = Vector3.new(8, 8.4, 9),
		rootHeight = 4.2,
		anim = { style = "Gallop", speed = 8, amplitude = 0.15, gait = "Skitter" },
		parts = concat({
			part("Body", "Block", Vector3.new(4.4, 3.78, 5.4), CFrame.new(0, -2.27, 0.72), Color3.fromHex("1c1626")),
			part("Head", "Block", Vector3.new(3.36, 2.94, 2.7), CFrame.new(0, 0.84, -2.52), Color3.fromHex("4a2c8a")),
		}, eyes(1.26, -3.96, 0.88, 0.8)),
		rig = RIFT_MANTIS_RIG,
	},
	{
		-- Serpent ailé au visage-monolithe fendu, chaînes de glyphes ; modèle de
		-- tools/blender/build_cipher_leviathan.py.
		id = "CipherLeviathan",
		displayName = "Cipher-Leviathan",
		rarity = "Legendary",
		zone = "MysteryDimension",
		spawnWeight = 2.5,
		behavior = "Blink",
		walkSpeed = 6,
		fleeSpeed = 15,
		detectRadius = 28,
		hitbox = Vector3.new(9.5, 9.8, 13),
		rootHeight = 4.9,
		anim = { style = "Float", speed = 1.5, amplitude = 0.4, gait = "Slither" },
		parts = concat({
			part("Body", "Block", Vector3.new(5.23, 4.41, 7.8), CFrame.new(0, -2.65, 1.04), Color3.fromHex("2f2858")),
			part("Head", "Block", Vector3.new(3.99, 3.43, 3.9), CFrame.new(0, 0.98, -3.64), Color3.fromHex("57697e")),
		}, eyes(1.47, -5.72, 1.04, 0.95)),
		rig = CIPHER_LEVIATHAN_RIG,
	},
	{
		-- Roi du vide couronné, quatre mains, quatre orbes et un halo de supernova ; modèle de
		-- tools/blender/build_void_sovereign.py.
		id = "VoidSovereign",
		displayName = "Void-Sovereign",
		rarity = "Mythic",
		zone = "MysteryDimension",
		spawnWeight = 0.5,
		behavior = "Blink",
		walkSpeed = 6,
		fleeSpeed = 16,
		detectRadius = 30,
		hitbox = Vector3.new(9.5, 11.4, 6.5),
		rootHeight = 5.7,
		anim = { style = "Float", speed = 1.3, amplitude = 0.35, gait = "Glide" },
		parts = concat({
			part("Body", "Block", Vector3.new(5.23, 5.13, 3.9), CFrame.new(0, -3.08, 0.52), Color3.fromHex("151220")),
			part("Head", "Block", Vector3.new(3.99, 3.99, 1.95), CFrame.new(0, 1.14, -1.82), Color3.fromHex("302c40")),
		}, eyes(1.71, -2.86, 1.04, 0.95)),
		rig = VOID_SOVEREIGN_RIG,
	},
	{
		-- Secret : dragon-horloge du vide (~36 studs de haut, 35 d'envergure), sablier dans le torse, faux détachées,
		-- astrolabe au bout de la queue ; modèle de tools/blender/build_paradox_wyrm.py.
		id = "ParadoxWyrm",
		displayName = "Paradox-Wyrm",
		rarity = "Secret",
		zone = "MysteryDimension",
		spawnWeight = 0.05,
		behavior = "Blink",
		walkSpeed = 5,
		fleeSpeed = 13,
		detectRadius = 36,
		hitbox = Vector3.new(23.75, 35, 25),
		rootHeight = 17.5,
		anim = { style = "Float", speed = 1.1, amplitude = 0.75, gait = "Slither" },
		parts = concat({
			part("Body", "Block", Vector3.new(11.25, 15, 8.75), CFrame.new(0, 1.9, 1.25), Color3.fromHex("151220")),
			part(
				"Head",
				"Block",
				Vector3.new(7.5, 6.25, 8.75),
				CFrame.new(0, 10, -7.5),
				Color3.fromHex("302c40"),
				nil,
				"head"
			),
			part("Tail", "Block", Vector3.new(5, 6.25, 11.25), CFrame.new(1.25, -10, 3.75), Color3.fromHex("c9a04a")),
		}, eyes(11.25, -12.1, 3.75, 1.5)),
		rig = PARADOX_WYRM_RIG,
	},
	-- Montagnes glacées (d'après les images du porteur du projet)
	{
		-- Phoque des neiges tout rond, un flocon de glace sur le front ; modèle de
		-- tools/blender/build_snow_seal.py.
		id = "SnowSeal",
		displayName = "Snow-Seal",
		rarity = "Common",
		zone = "FrozenMountains",
		spawnWeight = 50,
		behavior = "Wander",
		walkSpeed = 6,
		fleeSpeed = 13,
		detectRadius = 0,
		hitbox = Vector3.new(4.6, 4.2, 6),
		rootHeight = 2.1,
		anim = { style = "Hop", speed = 5, amplitude = 0.35 },
		parts = concat({
			part("Body", "Block", Vector3.new(2.60, 1.84, 2.20), CFrame.new(0, -0.81, 1.02), Color3.fromHex("f1f3fa")),
			part("Head", "Block", Vector3.new(2.63, 2.94, 2.36), CFrame.new(0, -0.04, -1.47), Color3.fromHex("fcfdff")),
		}, eyes(-0.04, -2.65, 0.58, 0.47)),
		rig = SNOW_SEAL_RIG,
	},
	{
		-- Pangolin aux écailles de givre, il se roule en boule ; modèle de
		-- tools/blender/build_frost_pangolin.py.
		id = "FrostPangolin",
		displayName = "Frost-Pangolin",
		rarity = "Uncommon",
		zone = "FrozenMountains",
		spawnWeight = 28,
		behavior = "Wander",
		walkSpeed = 6,
		fleeSpeed = 13,
		detectRadius = 0,
		hitbox = Vector3.new(4, 4.1, 7.2),
		rootHeight = 2.05,
		anim = { style = "Gallop", speed = 7, amplitude = 0.18 },
		parts = concat({
			part("Body", "Block", Vector3.new(2.72, 2.34, 3.68), CFrame.new(0, 0.38, 0.45), Color3.fromHex("a8dcf0")),
			part("Head", "Block", Vector3.new(2.16, 1.86, 1.86), CFrame.new(0, -0.22, -2.39), Color3.fromHex("dff2fa")),
		}, eyes(-0.22, -3.32, 0.48, 0.38)),
		rig = FROST_PANGOLIN_RIG,
	},
	{
		-- Bélier à la toison de neige, cornes de glace enroulées ; modèle de
		-- tools/blender/build_glacier_ram.py.
		id = "GlacierRam",
		displayName = "Glacier-Ram",
		rarity = "Uncommon",
		zone = "FrozenMountains",
		spawnWeight = 28,
		behavior = "Wander",
		walkSpeed = 7,
		fleeSpeed = 14,
		detectRadius = 0,
		hitbox = Vector3.new(5, 5.7, 6.6),
		rootHeight = 2.85,
		anim = { style = "Gallop", speed = 7, amplitude = 0.25 },
		parts = concat({
			part("Body", "Block", Vector3.new(2.95, 2.98, 3.73), CFrame.new(0, 0.19, 0.06), Color3.fromHex("eef0f5")),
			part("Head", "Block", Vector3.new(3.78, 2.30, 2.58), CFrame.new(0, 1.29, -1.30), Color3.fromHex("3f4656")),
		}, eyes(1.29, -2.58, 0.84, 0.67)),
		rig = GLACIER_RAM_RIG,
	},
	{
		-- Yéti ébouriffé, cornes et poings de glace ; modèle de
		-- tools/blender/build_frost_yeti.py.
		id = "FrostYeti",
		displayName = "Frost-Yeti",
		rarity = "Rare",
		zone = "FrozenMountains",
		spawnWeight = 13,
		behavior = "Flee",
		walkSpeed = 7,
		fleeSpeed = 16,
		detectRadius = 24,
		hitbox = Vector3.new(7.4, 8, 5.4),
		rootHeight = 4,
		anim = { style = "Bob", speed = 2.4, amplitude = 0.14 },
		parts = concat({
			part("Body", "Block", Vector3.new(3.19, 3.07, 3.33), CFrame.new(0, -1.05, 0.10), Color3.fromHex("e8ecf6")),
			part("Head", "Block", Vector3.new(4.04, 4.27, 3.22), CFrame.new(0, 1.04, -0.09), Color3.fromHex("f4f6fc")),
		}, eyes(1.04, -1.70, 0.90, 0.72)),
		rig = FROST_YETI_RIG,
	},
	{
		-- Ours polaire au dos hérissé de stalagmites ; modèle de
		-- tools/blender/build_stalagmite_bear.py.
		id = "StalagmiteBear",
		displayName = "Stalagmite-Bear",
		rarity = "Epic",
		zone = "FrozenMountains",
		spawnWeight = 6,
		behavior = "Flee",
		walkSpeed = 6,
		fleeSpeed = 17,
		detectRadius = 26,
		hitbox = Vector3.new(6.4, 8.6, 12),
		rootHeight = 4.3,
		anim = { style = "Gallop", speed = 6, amplitude = 0.28 },
		parts = concat({
			part("Body", "Block", Vector3.new(3.65, 4.88, 6.72), CFrame.new(0, 0.92, 0.98), Color3.fromHex("e4e9f0")),
			part("Head", "Block", Vector3.new(2.61, 2.67, 2.51), CFrame.new(0, 0.47, -4.24), Color3.fromHex("f4f6fa")),
		}, eyes(0.47, -5.50, 0.58, 0.46)),
		rig = STALAGMITE_BEAR_RIG,
	},
	{
		-- Manchot boule de neige, un disque de glace bleue sur le ventre ; modèle de
		-- tools/blender/build_snowball_penguin.py.
		id = "SnowballPenguin",
		displayName = "Snowball-Penguin",
		rarity = "Common",
		zone = "FrozenMountains",
		spawnWeight = 50,
		behavior = "Wander",
		walkSpeed = 6,
		fleeSpeed = 13,
		detectRadius = 0,
		hitbox = Vector3.new(4.2, 4.6, 4.4),
		rootHeight = 2.3,
		anim = { style = "Hop", speed = 5, amplitude = 0.4 },
		parts = concat({
			part("Body", "Block", Vector3.new(2.76, 1.70, 2.97), CFrame.new(0, -1.24, -0.13), Color3.fromHex("f1f3fa")),
			part("Head", "Block", Vector3.new(2.76, 2.04, 3.17), CFrame.new(0, 0.96, -0.26), Color3.fromHex("fcfdff")),
		}, eyes(1.22, -1.89, 0.76, 0.62)),
		rig = SNOWBALL_PENGUIN_RIG,
	},
	{
		-- Renard de givre au dos de cristaux, la queue finit en grand éclat de glace ; modèle de
		-- tools/blender/build_frost_fox.py.
		id = "FrostFox",
		displayName = "Frost-Fox",
		rarity = "Rare",
		zone = "FrozenMountains",
		spawnWeight = 13,
		behavior = "Flee",
		walkSpeed = 8,
		fleeSpeed = 19,
		detectRadius = 24,
		hitbox = Vector3.new(4, 6.2, 9.2),
		rootHeight = 3.1,
		anim = { style = "Gallop", speed = 9, amplitude = 0.3 },
		parts = concat({
			part("Body", "Block", Vector3.new(2.26, 2.77, 3.83), CFrame.new(0, -0.37, -0.16), Color3.fromHex("dfe3ee")),
			part("Head", "Block", Vector3.new(3.10, 2.42, 2.11), CFrame.new(0, 1.56, -2.31), Color3.fromHex("eaedf6")),
		}, eyes(1.86, -3.42, 0.85, 0.70)),
		rig = FROST_FOX_RIG,
	},
	{
		-- Mammouth-glacier, un massif enneigé sur le dos, défenses fendues de lumière ; modèle de
		-- tools/blender/build_glacier_mammoth.py.
		id = "GlacierMammoth",
		displayName = "Glacier-Mammoth",
		rarity = "Legendary",
		zone = "FrozenMountains",
		spawnWeight = 2.5,
		behavior = "Flee",
		walkSpeed = 5,
		fleeSpeed = 15,
		detectRadius = 28,
		hitbox = Vector3.new(8.4, 10.8, 14.8),
		rootHeight = 5.4,
		anim = { style = "Gallop", speed = 5, amplitude = 0.3 },
		parts = concat({
			part("Body", "Block", Vector3.new(5.11, 7.39, 7.49), CFrame.new(0, 0.80, 0.89), Color3.fromHex("e8eef5")),
			part("Head", "Block", Vector3.new(6.60, 5.88, 4.90), CFrame.new(0, 0.11, -5.53), Color3.fromHex("c6d6e4")),
		}, eyes(0.85, -8.03, 1.82, 1.49)),
		rig = GLACIER_MAMMOTH_RIG,
	},
	{
		-- Capitaine squelette gelé, tricorne et pistolet de givre ; modèle de
		-- tools/blender/build_frost_corsair.py.
		id = "FrostCorsair",
		displayName = "Frost-Corsair",
		rarity = "Mythic",
		zone = "FrozenMountains",
		spawnWeight = 1,
		behavior = "Blink",
		walkSpeed = 6,
		fleeSpeed = 15,
		detectRadius = 28,
		hitbox = Vector3.new(6.6, 8.9, 6.4),
		rootHeight = 4.45,
		anim = { style = "Bob", speed = 2.4, amplitude = 0.12 },
		parts = concat({
			part("Body", "Block", Vector3.new(3.08, 3.60, 2.26), CFrame.new(0, -1.77, -0.02), Color3.fromHex("343251")),
			part("Head", "Block", Vector3.new(4.14, 4.24, 3.83), CFrame.new(0, 1.79, 0.36), Color3.fromHex("c9d6da")),
		}, eyes(2.32, -1.60, 1.14, 0.93)),
		rig = FROST_CORSAIR_RIG,
	},
	{
		-- Secret : phénix d'aurore boréale (~25 studs de haut, 28 d'envergure), traîne de rubans lumineux ; modèle de
		-- tools/blender/build_aurora_phoenix.py.
		id = "AuroraPhoenix",
		displayName = "Aurora-Phoenix",
		rarity = "Secret",
		zone = "FrozenMountains",
		spawnWeight = 0.05,
		behavior = "Blink",
		walkSpeed = 5,
		fleeSpeed = 13,
		detectRadius = 36,
		hitbox = Vector3.new(18, 25, 24),
		rootHeight = 12.5,
		anim = { style = "Fly", speed = 1.6, amplitude = 0.9 },
		parts = concat({
			part(
				"Body",
				"Block",
				Vector3.new(6.33, 10.99, 10.11),
				CFrame.new(0, -1.82, 0.55),
				Color3.fromHex("c3dbe8")
			),
			part("Head", "Block", Vector3.new(6.41, 8.19, 8.58), CFrame.new(0, 7.16, -1.32), Color3.fromHex("e6f3fa")),
		}, eyes(8.19, -5.65, 1.76, 1.44)),
		rig = AURORA_PHOENIX_RIG,
	},
	-- Volcan maudit (d'après les images du porteur du projet)
	{
		-- Salamandre de braise aux crêtes de lave, une flamme au bout de la queue ; modèle de
		-- tools/blender/build_ember_salamander.py.
		id = "EmberSalamander",
		displayName = "Ember-Salamander",
		rarity = "Common",
		zone = "Volcano",
		spawnWeight = 50,
		behavior = "Wander",
		walkSpeed = 7,
		fleeSpeed = 14,
		detectRadius = 0,
		hitbox = Vector3.new(3.6, 4.6, 6.6),
		rootHeight = 2.3,
		anim = { style = "Gallop", speed = 9, amplitude = 0.15 },
		parts = concat({
			part("Body", "Block", Vector3.new(1.23, 2.08, 3.07), CFrame.new(0, -0.33, 0.29), Color3.fromHex("c8482a")),
			part("Head", "Block", Vector3.new(1.78, 1.92, 1.64), CFrame.new(0, 0.53, -1.69), Color3.fromHex("e8783a")),
		}, eyes(0.77, -2.56, 0.49, 0.40)),
		rig = EMBER_SALAMANDER_RIG,
	},
	{
		-- Boule de cendre boudeuse, une flamme sur la tête et des braises autour d'elle ; modèle de
		-- tools/blender/build_cinder_puff.py.
		id = "CinderPuff",
		displayName = "Cinder-Puff",
		rarity = "Common",
		zone = "Volcano",
		spawnWeight = 50,
		behavior = "Wander",
		walkSpeed = 6,
		fleeSpeed = 13,
		detectRadius = 0,
		hitbox = Vector3.new(4.6, 4.8, 4.8),
		rootHeight = 2.4,
		anim = { style = "Hop", speed = 4.5, amplitude = 0.6 },
		parts = concat({
			part("Body", "Ball", Vector3.new(3.5, 3.5, 3.5), CFrame.new(0, -0.5, 0), Color3.fromHex("3a2d35")),
			part("Flame", "Block", Vector3.new(0.9, 0.9, 0.9), CFrame.new(0, 1.55, 0), Color3.fromHex("ff8a26")),
		}, eyes(-0.7, -1.8, 0.8, 0.6)),
		rig = CINDER_PUFF_RIG,
	},
	{
		-- Crapaud de roche volcanique, goitre gonflé de magma ; modèle de
		-- tools/blender/build_magma_toad.py.
		id = "MagmaToad",
		displayName = "Magma-Toad",
		rarity = "Uncommon",
		zone = "Volcano",
		spawnWeight = 14,
		behavior = "Wander",
		walkSpeed = 5,
		fleeSpeed = 12,
		detectRadius = 0,
		hitbox = Vector3.new(5.2, 5, 6),
		rootHeight = 2.5,
		anim = { style = "Hop", speed = 4, amplitude = 0.9 },
		parts = concat({
			part("Body", "Block", Vector3.new(3.15, 3.25, 3.74), CFrame.new(0, 0.27, 0.49), Color3.fromHex("4a3634")),
			part("Head", "Block", Vector3.new(2.56, 1.48, 1.62), CFrame.new(0, 0.89, -1.50), Color3.fromHex("6a4a40")),
		}, eyes(1.07, -2.36, 0.70, 0.58)),
		rig = MAGMA_TOAD_RIG,
	},
	{
		-- Diablotin d'obsidienne à petites ailes, une braise au bout de la queue ; modèle de
		-- tools/blender/build_obsidian_imp.py.
		id = "ObsidianImp",
		displayName = "Obsidian-Imp",
		rarity = "Uncommon",
		zone = "Volcano",
		spawnWeight = 14,
		behavior = "Wander",
		walkSpeed = 8,
		fleeSpeed = 15,
		detectRadius = 0,
		hitbox = Vector3.new(4.6, 5.4, 5),
		rootHeight = 2.7,
		anim = { style = "Hop", speed = 5, amplitude = 0.5 },
		parts = concat({
			part("Body", "Block", Vector3.new(1.33, 1.27, 1.75), CFrame.new(0, -1.07, 0.07), Color3.fromHex("2a2430")),
			part("Head", "Block", Vector3.new(2.96, 2.51, 1.93), CFrame.new(0, 0.95, -0.48), Color3.fromHex("3a3242")),
		}, eyes(1.26, -1.50, 0.81, 0.67)),
		rig = OBSIDIAN_IMP_RIG,
	},
	{
		-- Crabe aux colonnes de basalte fendues de lave, deux grosses pinces ; modèle de
		-- tools/blender/build_basalt_crab.py.
		id = "BasaltCrab",
		displayName = "Basalt-Crab",
		rarity = "Rare",
		zone = "Volcano",
		spawnWeight = 6.5,
		behavior = "Flee",
		walkSpeed = 5,
		fleeSpeed = 14,
		detectRadius = 24,
		hitbox = Vector3.new(7, 5.6, 8),
		rootHeight = 2.8,
		anim = { style = "Gallop", speed = 8, amplitude = 0.12 },
		parts = concat({
			part("Body", "Block", Vector3.new(4.32, 3.19, 4.53), CFrame.new(0, 0.61, 0.13), Color3.fromHex("4c4650")),
			part("Head", "Block", Vector3.new(2.16, 1.53, 1.41), CFrame.new(0, -0.10, -2.16), Color3.fromHex("6a5a5c")),
		}, eyes(0.09, -2.92, 0.59, 0.49)),
		rig = BASALT_CRAB_RIG,
	},
	{
		-- Chien de soufre à la crinière ardente ; modèle de
		-- tools/blender/build_brimstone_hound.py.
		id = "BrimstoneHound",
		displayName = "Brimstone-Hound",
		rarity = "Rare",
		zone = "Volcano",
		spawnWeight = 6.5,
		behavior = "Flee",
		walkSpeed = 8,
		fleeSpeed = 18,
		detectRadius = 24,
		hitbox = Vector3.new(4.8, 7, 9.6),
		rootHeight = 3.5,
		anim = { style = "Gallop", speed = 9, amplitude = 0.3 },
		parts = concat({
			part("Body", "Block", Vector3.new(3.68, 4.13, 4.70), CFrame.new(0, 0.78, 0.11), Color3.fromHex("3a2e30")),
			part("Head", "Block", Vector3.new(1.94, 2.75, 2.09), CFrame.new(0, 1.42, -3.13), Color3.fromHex("5a4038")),
		}, eyes(1.76, -4.23, 0.53, 0.44)),
		rig = BRIMSTONE_HOUND_RIG,
	},
	{
		-- Molosse de magma, dos hérissé de roches en fusion ; modèle de
		-- tools/blender/build_magma_hound.py.
		id = "MagmaHound",
		displayName = "Magma-Hound",
		rarity = "Epic",
		zone = "Volcano",
		spawnWeight = 6,
		behavior = "Flee",
		walkSpeed = 8,
		fleeSpeed = 18,
		detectRadius = 26,
		hitbox = Vector3.new(6, 8.6, 12),
		rootHeight = 4.3,
		anim = { style = "Gallop", speed = 8, amplitude = 0.35 },
		parts = concat({
			part("Body", "Block", Vector3.new(4.57, 5.25, 6.37), CFrame.new(0, 0.97, -0.18), Color3.fromHex("33282c")),
			part("Head", "Block", Vector3.new(2.32, 3.56, 2.98), CFrame.new(0, 0.28, -4.04), Color3.fromHex("4a3632")),
		}, eyes(0.73, -5.58, 0.64, 0.52)),
		rig = MAGMA_HOUND_RIG,
	},
	{
		-- Colosse de basalte : un cratère de lave dans le torse, un petit volcan sur chaque épaule ; modèle de
		-- tools/blender/build_crater_golem.py.
		id = "CraterGolem",
		displayName = "Crater-Golem",
		rarity = "Legendary",
		zone = "Volcano",
		spawnWeight = 2.5,
		behavior = "Flee",
		walkSpeed = 5,
		fleeSpeed = 15,
		detectRadius = 28,
		hitbox = Vector3.new(10, 11, 6.5),
		rootHeight = 5.5,
		anim = { style = "Gallop", speed = 5, amplitude = 0.25 },
		parts = concat({
			part("Body", "Block", Vector3.new(7, 5, 4), CFrame.new(0, 0.4, 0.2), Color3.fromHex("2f2a30")),
			part("Head", "Block", Vector3.new(2.6, 2.4, 2.4), CFrame.new(0, 3.6, -1.3), Color3.fromHex("4a444b")),
		}, eyes(3.8, -2.6, 0.7, 0.5)),
		rig = CRATER_GOLEM_RIG,
	},
	{
		-- Hydre à trois têtes née d'une météorite, des rochers en feu tournent autour d'elle ; modèle de
		-- tools/blender/build_meteor_hydra.py.
		id = "MeteorHydra",
		displayName = "Meteor-Hydra",
		rarity = "Mythic",
		zone = "Volcano",
		spawnWeight = 1,
		behavior = "Blink",
		walkSpeed = 6,
		fleeSpeed = 14,
		detectRadius = 30,
		hitbox = Vector3.new(11, 11.6, 11),
		rootHeight = 5.8,
		anim = { style = "Gallop", speed = 5, amplitude = 0.3 },
		parts = concat({
			part("Body", "Block", Vector3.new(7.84, 7.48, 5.88), CFrame.new(0, -0.68, 0.78), Color3.fromHex("3a3038")),
			part("Head", "Block", Vector3.new(3.30, 3.52, 3.83), CFrame.new(0, 3.57, -2.84), Color3.fromHex("54434a")),
		}, eyes(4.01, -4.80, 0.91, 0.74)),
		rig = METEOR_HYDRA_RIG,
	},
	{
		-- Secret : liche géante (~33 studs) moitié givre, moitié flamme, son bâton et son cercle de runes ; modèle de
		-- tools/blender/build_frostfire_lich.py.
		id = "FrostfireLich",
		displayName = "Frostfire-Lich",
		rarity = "Secret",
		zone = "Volcano",
		spawnWeight = 0.05,
		behavior = "Blink",
		walkSpeed = 5,
		fleeSpeed = 13,
		detectRadius = 36,
		hitbox = Vector3.new(20, 33.125, 17.5),
		rootHeight = 16.5625,
		anim = { style = "Bob", speed = 1.6, amplitude = 0.05 },
		parts = concat({
			part("Body", "Block", Vector3.new(14.46, 14.3, 12.8), CFrame.new(0, 0.19, 0.41), Color3.fromHex("3a4a7a")),
			part("Head", "Block", Vector3.new(10, 13.62, 11.01), CFrame.new(0, 8.09, -1.68), Color3.fromHex("c8d4e8")),
		}, eyes(9.8, -7.24, 2.75, 2.25)),
		rig = FROSTFIRE_LICH_RIG,
	},
	-- Îles célestes (d'après les images du porteur du projet)
	{
		-- Poussin-nuage porté par un petit tourbillon ; modèle de
		-- tools/blender/build_nimbus_chirp.py.
		id = "NimbusChirp",
		displayName = "Nimbus-Chirp",
		rarity = "Common",
		zone = "SkyIslands",
		spawnWeight = 50,
		behavior = "Wander",
		walkSpeed = 6,
		fleeSpeed = 13,
		detectRadius = 0,
		hitbox = Vector3.new(4.4, 4.4, 5),
		rootHeight = 2.2,
		anim = { style = "Fly", speed = 3.2, amplitude = 0.7 },
		parts = concat({
			part("Body", "Block", Vector3.new(2.32, 1.21, 2.45), CFrame.new(0, -0.69, -0.01), Color3.fromHex("cfe4f6")),
			part("Head", "Block", Vector3.new(2.10, 2.19, 2.46), CFrame.new(0, 0.72, -0.12), Color3.fromHex("f2f2fc")),
		}, eyes(0.72, -1.35, 0.47, 0.37)),
		rig = NIMBUS_CHIRP_RIG,
	},
	{
		-- Jeune griffon doré aux plumes bleues, le vent tourne à ses pattes ; modèle de
		-- tools/blender/build_gale_gryph.py.
		id = "GaleGryph",
		displayName = "Gale-Gryph",
		rarity = "Uncommon",
		zone = "SkyIslands",
		spawnWeight = 28,
		behavior = "Wander",
		walkSpeed = 7,
		fleeSpeed = 14,
		detectRadius = 0,
		hitbox = Vector3.new(5, 5.6, 7.4),
		rootHeight = 2.8,
		anim = { style = "Gallop", speed = 7, amplitude = 0.3 },
		parts = concat({
			part("Body", "Block", Vector3.new(1.44, 1.50, 2.82), CFrame.new(0, -0.91, -0.34), Color3.fromHex("e9c572")),
			part("Head", "Block", Vector3.new(1.77, 2.30, 2.65), CFrame.new(0, 1.09, -1.72), Color3.fromHex("f1eeec")),
		}, eyes(1.09, -3.05, 0.39, 0.31)),
		rig = GALE_GRYPH_RIG,
	},
	{
		-- Hibou de nuit étoilé qui porte une lanterne d'éther ; modèle de
		-- tools/blender/build_aether_owl.py.
		id = "AetherOwl",
		displayName = "Aether-Owl",
		rarity = "Uncommon",
		zone = "SkyIslands",
		spawnWeight = 28,
		behavior = "Wander",
		walkSpeed = 7,
		fleeSpeed = 14,
		detectRadius = 0,
		hitbox = Vector3.new(4.4, 5.6, 5.4),
		rootHeight = 2.8,
		anim = { style = "Fly", speed = 2.8, amplitude = 0.7 },
		parts = concat({
			part("Body", "Block", Vector3.new(1.82, 1.73, 2.46), CFrame.new(0, -0.79, 0.45), Color3.fromHex("3a4394")),
			part("Head", "Block", Vector3.new(2.04, 1.82, 2.12), CFrame.new(0, 1.33, -0.37), Color3.fromHex("cfc9ea")),
		}, eyes(1.33, -1.43, 0.45, 0.36)),
		rig = AETHER_OWL_RIG,
	},
	{
		-- Dragon-serpent turquoise à motifs dorés, ses pattes marchent sur des nuages ; modèle de
		-- tools/blender/build_sky_wyrm.py.
		id = "SkyWyrm",
		displayName = "Sky-Wyrm",
		rarity = "Rare",
		zone = "SkyIslands",
		spawnWeight = 13,
		behavior = "Flee",
		walkSpeed = 8,
		fleeSpeed = 18,
		detectRadius = 24,
		hitbox = Vector3.new(5, 7.6, 11),
		rootHeight = 3.8,
		anim = { style = "Gallop", speed = 6, amplitude = 0.35 },
		parts = concat({
			part("Body", "Block", Vector3.new(1.67, 2.40, 4.28), CFrame.new(0, -0.97, 0.50), Color3.fromHex("5fcbd0")),
			part("Head", "Block", Vector3.new(3.42, 4.54, 3.87), CFrame.new(0, 0.67, -2.54), Color3.fromHex("8adfe0")),
		}, eyes(0.67, -4.48, 0.76, 0.61)),
		rig = SKY_WYRM_RIG,
	},
	{
		-- Agneau de nuage, de petites étincelles tournent autour de lui ; modèle de
		-- tools/blender/build_cloud_lamb.py.
		id = "CloudLamb",
		displayName = "Cloud-Lamb",
		rarity = "Common",
		zone = "SkyIslands",
		spawnWeight = 50,
		behavior = "Wander",
		walkSpeed = 6,
		fleeSpeed = 13,
		detectRadius = 0,
		hitbox = Vector3.new(4, 4.4, 5.4),
		rootHeight = 2.2,
		anim = { style = "Hop", speed = 5, amplitude = 0.5 },
		parts = concat({
			part("Body", "Block", Vector3.new(2.65, 2.55, 2.93), CFrame.new(0, -0.25, 0.77), Color3.fromHex("f4f0f4")),
			part("Head", "Block", Vector3.new(2.08, 1.96, 1.51), CFrame.new(0, 0.56, -0.71), Color3.fromHex("e8d8e0")),
		}, eyes(0.81, -1.52, 0.57, 0.47)),
		rig = CLOUD_LAMB_RIG,
	},
	{
		-- Colombe blanche aux longues plumes de soleil, une auréole au-dessus de la tête ; modèle de
		-- tools/blender/build_sunbeam_dove.py.
		id = "SunbeamDove",
		displayName = "Sunbeam-Dove",
		rarity = "Uncommon",
		zone = "SkyIslands",
		spawnWeight = 28,
		behavior = "Wander",
		walkSpeed = 7,
		fleeSpeed = 14,
		detectRadius = 0,
		hitbox = Vector3.new(5, 5, 5),
		rootHeight = 2.5,
		anim = { style = "Fly", speed = 3.4, amplitude = 0.9 },
		parts = concat({
			part("Body", "Block", Vector3.new(1.7, 2.2, 2.6), CFrame.new(0, -0.7, 0), Color3.fromHex("f7f3ef")),
			part("Head", "Block", Vector3.new(1.3, 1.3, 1.3), CFrame.new(0, 0.8, -1), Color3.fromHex("fffdfa")),
			part("WingL", "Block", Vector3.new(2, 0.3, 1.6), CFrame.new(-1.7, 0.4, 0.4), Color3.fromHex("f8c866")),
			part("WingR", "Block", Vector3.new(2, 0.3, 1.6), CFrame.new(1.7, 0.4, 0.4), Color3.fromHex("f8c866")),
		}, eyes(0.9, -1.7, 0.4, 0.35)),
		rig = SUNBEAM_DOVE_RIG,
	},
	{
		-- Pégase d'orage, ailes de plumes zébrées d'éclairs d'or ; modèle de
		-- tools/blender/build_tempest_pegasus.py.
		id = "TempestPegasus",
		displayName = "Tempest-Pegasus",
		rarity = "Epic",
		zone = "SkyIslands",
		spawnWeight = 6,
		behavior = "Flee",
		walkSpeed = 8,
		fleeSpeed = 18,
		detectRadius = 26,
		hitbox = Vector3.new(6, 9, 11),
		rootHeight = 4.5,
		anim = { style = "Gallop", speed = 8, amplitude = 0.45 },
		parts = concat({
			part("Body", "Block", Vector3.new(1.67, 3.35, 4.60), CFrame.new(0, 0.21, -0.09), Color3.fromHex("5a6a8c")),
			part("Head", "Block", Vector3.new(1.12, 2.05, 2.76), CFrame.new(0, 2.01, -2.77), Color3.fromHex("7c8cb0")),
		}, eyes(2.27, -4.20, 0.31, 0.25)),
		rig = TEMPEST_PEGASUS_RIG,
	},
	{
		-- Lion de marbre blanc veiné d'or, crinière sculptée ; modèle de
		-- tools/blender/build_marble_lion.py.
		id = "MarbleLion",
		displayName = "Marble-Lion",
		rarity = "Legendary",
		zone = "SkyIslands",
		spawnWeight = 2.5,
		behavior = "Flee",
		walkSpeed = 7,
		fleeSpeed = 16,
		detectRadius = 28,
		hitbox = Vector3.new(6, 8.4, 11.6),
		rootHeight = 4.2,
		anim = { style = "Gallop", speed = 7, amplitude = 0.35 },
		parts = concat({
			part("Body", "Block", Vector3.new(4.31, 2.57, 5.68), CFrame.new(0, -0.24, 0.24), Color3.fromHex("efe8dc")),
			part("Head", "Block", Vector3.new(4.68, 4.51, 4.81), CFrame.new(0, 1.22, -1.27), Color3.fromHex("d8b050")),
		}, eyes(1.78, -3.73, 1.29, 1.05)),
		rig = MARBLE_LION_RIG,
	},
	{
		-- Séraphin à quatre ailes de ciel étoilé, halo et constellation en orbite ; modèle de
		-- tools/blender/build_constellation_seraph.py.
		id = "ConstellationSeraph",
		displayName = "Constellation-Seraph",
		rarity = "Mythic",
		zone = "SkyIslands",
		spawnWeight = 1,
		behavior = "Blink",
		walkSpeed = 6,
		fleeSpeed = 14,
		detectRadius = 30,
		hitbox = Vector3.new(8, 11.4, 5),
		rootHeight = 5.7,
		anim = { style = "Fly", speed = 2.2, amplitude = 1.2 },
		parts = concat({
			part("Body", "Block", Vector3.new(2.62, 3.00, 1.50), CFrame.new(0, -0.55, 0.00), Color3.fromHex("28305c")),
			part("Head", "Block", Vector3.new(1.50, 1.87, 1.50), CFrame.new(0, 2.26, 0.00), Color3.fromHex("f0e0b0")),
		}, eyes(2.49, -0.80, 0.41, 0.34)),
		rig = CONSTELLATION_SERAPH_RIG,
	},
	{
		-- Secret : dragon-galaxie (~23 studs de haut, 31 de long), une galaxie sous la gorge, des comètes en orbite ; modèle de
		-- tools/blender/build_galaxy_dragon.py.
		id = "GalaxyDragon",
		displayName = "Galaxy-Dragon",
		rarity = "Secret",
		zone = "SkyIslands",
		spawnWeight = 0.05,
		behavior = "Blink",
		walkSpeed = 5,
		fleeSpeed = 13,
		detectRadius = 36,
		hitbox = Vector3.new(17, 23.5, 31),
		rootHeight = 11.75,
		anim = { style = "Gallop", speed = 4, amplitude = 0.4 },
		parts = concat({
			part("Body", "Block", Vector3.new(5.28, 9.96, 16.16), CFrame.new(0, -5.52, 1.44), Color3.fromHex("241c50")),
			part("Head", "Block", Vector3.new(13.33, 8.11, 8.60), CFrame.new(0, 6.59, -6.58), Color3.fromHex("5a3a90")),
		}, eyes(7.61, -10.93, 3.67, 3.00)),
		rig = GALAXY_DRAGON_RIG,
	},
}

-- Monstres exclusifs (ExclusiveMonsterConfig : payant, calendrier de connexion) : hors de MONSTERS et sans zone, donc ni apparition, ni Bestiaire, ni collection.
local EXCLUSIVE: { MonsterDef } = {
	{
		-- Transcendant : titan d'obsidienne et d'or aux ailes de cristal (10 studs) ; modèle de
		-- tools/blender/build_astral_nexus.py.
		id = "AstralNexus",
		displayName = "Astral-Nexus",
		rarity = "Transcendent",
		zone = "",
		spawnWeight = 0,
		behavior = "Wander",
		walkSpeed = 6,
		fleeSpeed = 14,
		detectRadius = 30,
		hitbox = Vector3.new(13, 10, 9),
		rootHeight = 5,
		anim = { style = "Fly", speed = 2, amplitude = 0.8, idle = "Nexus" },
		parts = concat({
			part("Body", "Block", Vector3.new(4.00, 5.00, 2.50), CFrame.new(0, -1.00, 0.00), Color3.fromHex("2a2236")),
			part("Head", "Block", Vector3.new(2.20, 2.20, 2.20), CFrame.new(0, 2.20, 0.00), Color3.fromHex("d8a848")),
		}, eyes(2.40, -1.15, 0.50, 0.40)),
		rig = ASTRAL_NEXUS_RIG,
	},
	{
		-- Payant : souverain-champignon au chapeau de cristaux, lamelles lumineuses et longue queue enroulée (10,4 studs) ;
		-- modèle de tools/blender/build_spore_sovereign.py.
		id = "SporeSovereign",
		displayName = "Spore-Sovereign",
		rarity = "Transcendent",
		zone = "",
		spawnWeight = 0,
		behavior = "Wander",
		walkSpeed = 6,
		fleeSpeed = 14,
		detectRadius = 30,
		hitbox = Vector3.new(11, 10.4, 10),
		rootHeight = 5.2,
		anim = { style = "Fly", speed = 1.8, amplitude = 0.7, idle = "Spore" },
		parts = concat({
			part("Body", "Block", Vector3.new(3.00, 4.60, 2.60), CFrame.new(0, -2.60, 0.00), Color3.fromHex("161046")),
			part("Cap", "Block", Vector3.new(9.00, 2.60, 9.00), CFrame.new(0, 2.00, 0.00), Color3.fromHex("4126a4")),
			part("Crown", "Block", Vector3.new(5.00, 1.80, 5.00), CFrame.new(0, 4.10, 0.00), Color3.fromHex("23176c")),
		}, eyes(-0.40, -1.35, 0.60, 0.45)),
		rig = SPORE_SOVEREIGN_RIG,
	},
	{
		-- Payant : renard de porcelaine fêlée réparée à l'or, cornes cerclées, neuf queues noires et rouges, lanternes et
		-- talismans en orbite (10,6 studs) ; modèle de tools/blender/build_kintsu_revenant.py.
		id = "KintsuRevenant",
		displayName = "Kintsu-Revenant",
		rarity = "Transcendent",
		zone = "",
		spawnWeight = 0,
		behavior = "Wander",
		walkSpeed = 6,
		fleeSpeed = 14,
		detectRadius = 30,
		hitbox = Vector3.new(11, 10.6, 10),
		rootHeight = 5.3,
		anim = { style = "Gallop", speed = 2, amplitude = 0.4, idle = "Kintsu" },
		parts = concat({
			part("Body", "Block", Vector3.new(4.60, 4.40, 3.60), CFrame.new(0, -1.60, 0.00), Color3.fromHex("d8c9bb")),
			part("Skull", "Block", Vector3.new(3.20, 2.60, 3.00), CFrame.new(0, 2.00, -0.60), Color3.fromHex("f4ebe0")),
			part("Tails", "Block", Vector3.new(11.00, 6.00, 1.60), CFrame.new(0, 0.00, 3.60), Color3.fromHex("7a0d18")),
		}, eyes(1.90, -2.15, 0.60, 0.50)),
		rig = KINTSU_REVENANT_RIG,
	},
	{
		-- Payant : serpent-dragon d'obsidienne aux arêtes de glace, dressé sur ses anneaux, couronne de pointes, écharpes de vent
		-- (10,8 studs) ; modèle de tools/blender/build_glacier_wyrm.py.
		id = "GlacierWyrm",
		displayName = "Glacier-Wyrm",
		rarity = "Transcendent",
		zone = "",
		spawnWeight = 0,
		behavior = "Wander",
		walkSpeed = 6,
		fleeSpeed = 14,
		detectRadius = 30,
		hitbox = Vector3.new(11, 10.8, 10),
		rootHeight = 5.4,
		anim = { style = "Fly", speed = 1.6, amplitude = 0.25, idle = "Glacier" },
		parts = concat({
			part("Coil", "Block", Vector3.new(10.00, 2.20, 8.00), CFrame.new(0, -4.20, 0.60), Color3.fromHex("1c2042")),
			part("Neck", "Block", Vector3.new(3.00, 6.20, 2.80), CFrame.new(0, 0.00, 0.00), Color3.fromHex("1456c4")),
			part("Skull", "Block", Vector3.new(3.20, 2.20, 3.60), CFrame.new(0, 3.60, -1.40), Color3.fromHex("62ccf6")),
		}, eyes(3.80, -3.25, 0.70, 0.45)),
		rig = GLACIER_WYRM_RIG,
	},
	{
		-- Monstre payant (PaidMonsterConfig) : jamais sauvage. Machine de siège blindée, ailes de canons, cubes à noyau en orbite
		-- (10,5 studs) ; modèle de tools/blender/build_aegis_core.py.
		id = "AegisCore",
		displayName = "Aegis-Core",
		rarity = "Transcendent",
		zone = "",
		spawnWeight = 0,
		behavior = "Wander",
		walkSpeed = 6,
		fleeSpeed = 14,
		detectRadius = 30,
		hitbox = Vector3.new(11, 10.4, 9),
		rootHeight = 5.2,
		anim = { style = "Gallop", speed = 2, amplitude = 0.4, idle = "Aegis" },
		parts = concat({
			part("Body", "Block", Vector3.new(4.20, 4.80, 3.40), CFrame.new(0, 0.20, 0.00), Color3.fromHex("9ca2b0")),
			part("Skull", "Block", Vector3.new(2.40, 2.20, 2.40), CFrame.new(0, 3.40, -0.20), Color3.fromHex("d8dbe4")),
			part("Legs", "Block", Vector3.new(4.00, 3.00, 2.00), CFrame.new(0, -3.70, 0.00), Color3.fromHex("3a3f4e")),
			part(
				"Blades",
				"Block",
				Vector3.new(10.00, 4.00, 1.20),
				CFrame.new(0, 1.00, 2.80),
				Color3.fromHex("1a1d26")
			),
		}, eyes(3.50, -1.45, 0.50, 0.40)),
		rig = AEGIS_CORE_RIG,
	},
	{
		-- Payant : séraphin d'os et de cristal, couronne et auréoles d'or, ailes de plumes turquoise, rubans de sable
		-- (10,5 studs, 17 d'envergure) ; modèle de tools/blender/build_mirage_seraph.py.
		id = "MirageSeraph",
		displayName = "Mirage-Seraph",
		rarity = "Transcendent",
		zone = "",
		spawnWeight = 0,
		behavior = "Wander",
		walkSpeed = 6,
		fleeSpeed = 14,
		detectRadius = 30,
		hitbox = Vector3.new(13, 10.5, 9),
		rootHeight = 5.25,
		anim = { style = "Fly", speed = 2, amplitude = 0.6, idle = "Mirage" },
		parts = concat({
			part("Body", "Block", Vector3.new(3.00, 5.20, 2.20), CFrame.new(0, -1.00, 0.00), Color3.fromHex("d6b99c")),
			part("Skull", "Block", Vector3.new(2.20, 2.20, 2.20), CFrame.new(0, 2.40, -0.40), Color3.fromHex("f8e6d0")),
			part(
				"WingL",
				"Block",
				Vector3.new(5.40, 4.20, 0.50),
				CFrame.new(-4.40, 0.80, 1.40),
				Color3.fromHex("2fa3a6")
			),
			part(
				"WingR",
				"Block",
				Vector3.new(5.40, 4.20, 0.50),
				CFrame.new(4.40, 0.80, 1.40),
				Color3.fromHex("2fa3a6")
			),
			part("Halo", "Block", Vector3.new(4.00, 0.40, 4.00), CFrame.new(0, 4.60, 0.00), Color3.fromHex("dd9a2c")),
		}, eyes(2.50, -1.55, 0.50, 0.42)),
		rig = MIRAGE_SERAPH_RIG,
	},
	{
		-- Payant : grand cerf de bois sacré, ramure en fleurs aux quatre lanternes, manteau de feuilles, queue de lumière menthe
		-- (10,5 studs, 13 de large, 16 de long) ; modèle de tools/blender/build_sylvan_sovereign.py.
		id = "SylvanSovereign",
		displayName = "Sylvan-Sovereign",
		rarity = "Transcendent",
		zone = "",
		spawnWeight = 0,
		behavior = "Wander",
		walkSpeed = 6,
		fleeSpeed = 14,
		detectRadius = 30,
		hitbox = Vector3.new(11, 10.5, 12),
		rootHeight = 5.25,
		anim = { style = "Gallop", speed = 2, amplitude = 0.4, idle = "Sylvan" },
		parts = concat({
			part("Body", "Block", Vector3.new(4.00, 3.60, 7.00), CFrame.new(0, -1.40, 0.00), Color3.fromHex("4f8a38")),
			part("Skull", "Block", Vector3.new(1.80, 2.00, 2.40), CFrame.new(0, 1.40, -3.80), Color3.fromHex("e6dac4")),
			part("Legs", "Block", Vector3.new(3.20, 3.40, 5.60), CFrame.new(0, -3.55, 0.00), Color3.fromHex("a98560")),
			part(
				"Antlers",
				"Block",
				Vector3.new(11.00, 2.40, 2.00),
				CFrame.new(0, 3.60, -2.80),
				Color3.fromHex("f28d98")
			),
			part("Tail", "Block", Vector3.new(2.20, 2.60, 5.00), CFrame.new(0, -2.60, 6.00), Color3.fromHex("74ab48")),
		}, eyes(1.60, -5.05, 0.55, 0.40)),
		rig = SYLVAN_SOVEREIGN_RIG,
	},
	{
		-- Dernier jour du calendrier de connexion (DailyRewardConfig). Garder l'identifiant : il est dans les sauvegardes.
		-- Jamais sauvage : ni zone, ni apparition, ni Bestiaire. Modèle : tools/blender/build_chrono_kraken.py
		id = "DailyChampion",
		displayName = "Chrono-Kraken",
		rarity = "Transcendent",
		zone = "",
		spawnWeight = 0,
		behavior = "Wander",
		walkSpeed = 6,
		fleeSpeed = 14,
		detectRadius = 30,
		hitbox = Vector3.new(10, 9.2, 7),
		rootHeight = 4.6,
		anim = { style = "Gallop", speed = 2, amplitude = 0.4, idle = "Kraken" },
		parts = concat({
			part("Body", "Ball", Vector3.new(5.00, 5.00, 5.00), CFrame.new(0, 1.60, 0.00), Color3.fromHex("12504b")),
			part("Dial", "Block", Vector3.new(3.00, 3.00, 0.40), CFrame.new(0, 1.80, -2.40), Color3.fromHex("cf8d2a")),
			part(
				"LegL",
				"Block",
				Vector3.new(1.40, 3.60, 1.40),
				CFrame.new(-2.00, -2.80, 0.00),
				Color3.fromHex("0b302f")
			),
			part(
				"LegR",
				"Block",
				Vector3.new(1.40, 3.60, 1.40),
				CFrame.new(2.00, -2.80, 0.00),
				Color3.fromHex("0b302f")
			),
		}, eyes(0.10, -2.45, 0.80, 0.60)),
		rig = CHRONO_KRAKEN_RIG,
	},
}

local byId: { [string]: MonsterDef } = {}
for _, list in { MONSTERS, EXCLUSIVE } do
	for _, def in list do
		assert(byId[def.id] == nil, `Monstre en double : {def.id}`)
		byId[def.id] = def
		table.freeze(def)
	end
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
