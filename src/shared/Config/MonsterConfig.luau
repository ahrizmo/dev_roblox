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

local Falotin = require(script.Parent.VoxelModels.Falotin)
local RarityConfig = require(script.Parent.RarityConfig)

export type Behavior = "Wander" | "Flee" | "Blink"
export type AnimStyle = "Hop" | "Bob" | "Float"
-- Rôle d'une part pour l'animation : body (suit le mouvement global), head (balancement), wingL / wingR
-- (battement), legA / legB (marche, en opposition), orbit (tourne autour du centre), glow (lumière qui pulse).
-- swing : se balance d'avant en arrière autour de son pivot (lanterne suspendue) ; blink : rentre un instant
-- dans le corps (clignement des yeux voxel : un Motor6D ne peut pas écraser une part).
export type PartRole = "body" | "head" | "wingL" | "wingR" | "legA" | "legB" | "orbit" | "glow" | "swing" | "blink"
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

-- Matériaux des modèles voxel exportés de Blender (tools/blender/export_voxel_model.py).
local VOXEL_GLOW = { spot = true, eye = true, lamp = true }
local VOXEL_METAL = { iron = true, iron_dk = true }

-- Convertit les blocs d'un modèle voxel exporté en parts animables (repère « depuis le sol » -> repère du Root) :
-- Head -> head (pivot en bas du groupe), Extras -> swing (pivot en haut : crochet), Eyes -> blink,
-- bloc `glowMaterial` -> glow avec une lumière. Le reste suit le corps.
local function voxelModel(
	blocks: { Falotin.Block },
	rootHeight: number,
	glowMaterial: string,
	glowLight: Color3
): { PartDef }
	type Extent = { minY: number, maxY: number, sumX: number, sumZ: number, count: number }
	local extents: { [string]: Extent } = {}
	for _, block in blocks do
		if block.group == "Head" or block.group == "Extras" then
			local e = extents[block.group] or { minY = math.huge, maxY = -math.huge, sumX = 0, sumZ = 0, count = 0 }
			local p = block.position
			e.minY = math.min(e.minY, p.Y)
			e.maxY = math.max(e.maxY, p.Y)
			e.sumX += p.X
			e.sumZ += p.Z
			e.count += 1
			extents[block.group] = e
		end
	end
	local shift = Vector3.new(0, rootHeight, 0)
	local parts: { PartDef } = {}
	for _, block in blocks do
		local e = extents[block.group]
		local role: PartRole = if block.group == "Head"
			then "head"
			elseif block.group == "Extras" then "swing"
			elseif block.group == "Eyes" then "blink"
			elseif block.material == glowMaterial then "glow"
			else "body"
		local material = if VOXEL_GLOW[block.material]
			then Enum.Material.Neon
			elseif VOXEL_METAL[block.material] then Enum.Material.Metal
			else Enum.Material.SmoothPlastic
		local def = part(
			block.name,
			"Block",
			Vector3.new(block.x.Magnitude, block.y.Magnitude, block.z.Magnitude),
			CFrame.new(-shift) * CFrame.fromMatrix(block.position, block.x.Unit, block.y.Unit, block.z.Unit),
			Color3.fromHex(block.color),
			material,
			role,
			nil,
			if block.material == glowMaterial then glowLight else nil
		)
		if e then
			local y = if block.group == "Head" then e.minY else e.maxY
			def.pivot = Vector3.new(e.sumX / e.count, y, e.sumZ / e.count) - shift
		end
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

local MONSTERS: { MonsterDef } = {
	{
		-- Petite boule de mousse curieuse, une feuille sur la tête.
		id = "Mousselin",
		displayName = "Mousselin",
		rarity = "Common",
		zone = "EnchantedForest",
		spawnWeight = 50,
		behavior = "Wander",
		walkSpeed = 6,
		fleeSpeed = 12,
		detectRadius = 0,
		blinkDistance = NumberRange.new(0),
		blinkCooldown = 0,
		hitbox = Vector3.new(4.2, 3.8, 4.2),
		rootHeight = 1.7,
		anim = { style = "Hop", speed = 3.2, amplitude = 0.6 },
		parts = concat({
			part(
				"Body",
				"Ball",
				Vector3.one * 3.2,
				CFrame.new(0, 0, 0),
				Color3.fromRGB(96, 168, 74),
				Enum.Material.Grass
			),
			part(
				"Leaf",
				"Block",
				Vector3.new(0.15, 1.1, 0.7),
				CFrame.new(0.2, 1.9, 0.1) * CFrame.Angles(0, 0, math.rad(-20)),
				Color3.fromRGB(150, 220, 90),
				nil,
				"head"
			),
		}, eyes(0.4, -1.35, 0.6, 0.7)),
	},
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
		parts = voxelModel(Falotin, 2.1, "lamp", Color3.fromHex("ffb444")),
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
	{
		-- Luciole flottante qui brille ; elle fuit quand on approche.
		id = "Lucioline",
		displayName = "Lucioline",
		rarity = "Rare",
		zone = "EnchantedForest",
		spawnWeight = 13,
		behavior = "Flee",
		walkSpeed = 7,
		fleeSpeed = 15,
		detectRadius = 22,
		blinkDistance = NumberRange.new(0),
		blinkCooldown = 0,
		hitbox = Vector3.new(3.6, 3.2, 3.6),
		rootHeight = 3.6,
		anim = { style = "Float", speed = 2, amplitude = 0.7 },
		parts = concat({
			part(
				"Body",
				"Ball",
				Vector3.one * 1.8,
				CFrame.new(0, -0.1, 0.3),
				Color3.fromRGB(220, 255, 120),
				Enum.Material.Neon,
				"glow",
				nil,
				Color3.fromRGB(210, 255, 120)
			),
			part("Head", "Ball", Vector3.one * 1.2, CFrame.new(0, 0.3, -0.9), Color3.fromRGB(45, 50, 70)),
			part(
				"WingL",
				"Block",
				Vector3.new(1.8, 0.08, 0.9),
				CFrame.new(-1.1, 0.7, 0.1),
				Color3.fromRGB(210, 240, 255),
				Enum.Material.Glass,
				"wingL",
				0.35
			),
			part(
				"WingR",
				"Block",
				Vector3.new(1.8, 0.08, 0.9),
				CFrame.new(1.1, 0.7, 0.1),
				Color3.fromRGB(210, 240, 255),
				Enum.Material.Glass,
				"wingR",
				0.35
			),
		}, eyes(0.4, -1.4, 0.3, 0.35)),
	},
	{
		-- Champignon farceur au chapeau tacheté, qui détale en sautillant.
		id = "Champignard",
		displayName = "Champignard",
		rarity = "Epic",
		zone = "EnchantedForest",
		spawnWeight = 7,
		behavior = "Flee",
		walkSpeed = 7,
		fleeSpeed = 18,
		detectRadius = 24,
		blinkDistance = NumberRange.new(0),
		blinkCooldown = 0,
		hitbox = Vector3.new(4.4, 5, 4.4),
		rootHeight = 2.5,
		anim = { style = "Hop", speed = 2.6, amplitude = 0.9 },
		parts = concat({
			part(
				"Stem",
				"Cylinder",
				Vector3.new(2.6, 1.8, 1.8),
				CFrame.new(0, -1.1, 0) * VERTICAL,
				Color3.fromRGB(245, 232, 205)
			),
			part("Cap", "Ball", Vector3.one * 3.8, CFrame.new(0, 0.9, 0), Color3.fromRGB(200, 60, 160)),
			part("Spot1", "Ball", Vector3.one * 0.8, CFrame.new(0.9, 2.3, -0.8), Color3.fromRGB(255, 250, 240)),
			part("Spot2", "Ball", Vector3.one * 0.7, CFrame.new(-1.1, 2.1, 0.4), Color3.fromRGB(255, 250, 240)),
			part("Spot3", "Ball", Vector3.one * 0.6, CFrame.new(0.2, 2.7, 0.9), Color3.fromRGB(255, 250, 240)),
		}, eyes(-0.9, -0.95, 0.4, 0.5)),
	},
	{
		-- Esprit-cerf aux bois lumineux ; il se téléporte quand on s'approche.
		id = "Cerfeuillu",
		displayName = "Cerfeuillu",
		rarity = "Legendary",
		zone = "EnchantedForest",
		spawnWeight = 4,
		behavior = "Blink",
		walkSpeed = 9,
		fleeSpeed = 16,
		detectRadius = 26,
		blinkDistance = NumberRange.new(16, 26),
		blinkCooldown = 4,
		hitbox = Vector3.new(3.4, 5.4, 5.6),
		rootHeight = 2.7,
		anim = { style = "Bob", speed = 5, amplitude = 0.15 },
		parts = concat({
			part(
				"Body",
				"Block",
				Vector3.new(2, 1.8, 3.6),
				CFrame.new(0, 0.2, 0.2),
				Color3.fromRGB(236, 230, 210),
				Enum.Material.Marble
			),
			part(
				"Head",
				"Block",
				Vector3.new(1.4, 1.4, 1.6),
				CFrame.new(0, 1.5, -1.9),
				Color3.fromRGB(236, 230, 210),
				Enum.Material.Marble,
				"head"
			),
			part(
				"Snout",
				"Block",
				Vector3.new(0.9, 0.7, 0.6),
				CFrame.new(0, 1.2, -2.9),
				Color3.fromRGB(205, 195, 170),
				nil,
				"head"
			),
			part(
				"AntlerL",
				"Block",
				Vector3.new(0.25, 1.6, 0.25),
				CFrame.new(-0.6, 2.8, -1.8) * CFrame.Angles(0, 0, math.rad(25)),
				Color3.fromRGB(120, 255, 240),
				Enum.Material.Neon,
				"head"
			),
			part(
				"AntlerR",
				"Block",
				Vector3.new(0.25, 1.6, 0.25),
				CFrame.new(0.6, 2.8, -1.8) * CFrame.Angles(0, 0, math.rad(-25)),
				Color3.fromRGB(120, 255, 240),
				Enum.Material.Neon,
				"head"
			),
			part(
				"Leg1",
				"Cylinder",
				Vector3.new(1.8, 0.5, 0.5),
				CFrame.new(-0.7, -1.6, -1.1) * VERTICAL,
				Color3.fromRGB(200, 190, 165),
				nil,
				"legA"
			),
			part(
				"Leg2",
				"Cylinder",
				Vector3.new(1.8, 0.5, 0.5),
				CFrame.new(0.7, -1.6, -1.1) * VERTICAL,
				Color3.fromRGB(200, 190, 165),
				nil,
				"legB"
			),
			part(
				"Leg3",
				"Cylinder",
				Vector3.new(1.8, 0.5, 0.5),
				CFrame.new(-0.7, -1.6, 1.5) * VERTICAL,
				Color3.fromRGB(200, 190, 165),
				nil,
				"legB"
			),
			part(
				"Leg4",
				"Cylinder",
				Vector3.new(1.8, 0.5, 0.5),
				CFrame.new(0.7, -1.6, 1.5) * VERTICAL,
				Color3.fromRGB(200, 190, 165),
				nil,
				"legA"
			),
			part(
				"Tail",
				"Ball",
				Vector3.one * 0.7,
				CFrame.new(0, 0.8, 2.1),
				Color3.fromRGB(120, 255, 240),
				Enum.Material.Neon,
				"glow",
				nil,
				Color3.fromRGB(120, 255, 240)
			),
		}, eyes(1.7, -2.7, 0.45, 0.4)),
	},
	{
		-- Feu follet de cristal, des éclats en orbite ; flotte et se téléporte.
		id = "Sylvaure",
		displayName = "Sylvaure",
		rarity = "Mythic",
		zone = "EnchantedForest",
		spawnWeight = 1,
		behavior = "Blink",
		walkSpeed = 6,
		fleeSpeed = 14,
		detectRadius = 30,
		blinkDistance = NumberRange.new(18, 30),
		blinkCooldown = 3,
		hitbox = Vector3.new(3.8, 4.4, 3.8),
		rootHeight = 4.2,
		anim = { style = "Float", speed = 1.4, amplitude = 0.9 },
		parts = concat({
			part(
				"Core",
				"Ball",
				Vector3.one * 1.8,
				CFrame.new(0, 0, 0),
				Color3.fromRGB(255, 110, 220),
				Enum.Material.Neon,
				"glow",
				nil,
				Color3.fromRGB(255, 120, 230)
			),
			part(
				"Shell",
				"Ball",
				Vector3.one * 2.8,
				CFrame.new(0, 0, 0),
				Color3.fromRGB(200, 240, 255),
				Enum.Material.Glass,
				"body",
				0.6
			),
			part(
				"Shard1",
				"Block",
				Vector3.new(0.4, 1.3, 0.4),
				CFrame.new(2.2, 0.3, 0),
				Color3.fromRGB(140, 230, 255),
				Enum.Material.Neon,
				"orbit"
			),
			part(
				"Shard2",
				"Block",
				Vector3.new(0.4, 1.3, 0.4),
				CFrame.new(-1.1, -0.2, 1.9),
				Color3.fromRGB(140, 230, 255),
				Enum.Material.Neon,
				"orbit"
			),
			part(
				"Shard3",
				"Block",
				Vector3.new(0.4, 1.3, 0.4),
				CFrame.new(-1.1, 0.5, -1.9),
				Color3.fromRGB(140, 230, 255),
				Enum.Material.Neon,
				"orbit"
			),
		}, eyes(0.2, -1.2, 0.35, 0.45)),
	},
	-- Désert mystérieux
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
