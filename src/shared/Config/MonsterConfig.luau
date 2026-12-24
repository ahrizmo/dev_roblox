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

local Lycanforge = require(script.Parent.VoxelModels.Lycanforge)
local RarityConfig = require(script.Parent.RarityConfig)

export type Behavior = "Wander" | "Flee" | "Blink"
export type AnimStyle = "Hop" | "Bob" | "Float"
-- Rôle d'une part pour l'animation : body (suit le mouvement global), head (balancement), wingL / wingR
-- (battement), legA / legB (marche, en opposition), orbit (tourne autour du centre), glow (lumière qui pulse).
export type PartRole = "body" | "head" | "wingL" | "wingR" | "legA" | "legB" | "orbit" | "glow"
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

-- ===== Modèles voxel (style retenu le 19/12/2026) =====
-- Les positions des blocs voxel sont mesurées depuis le SOL (y = 0) ; grounded() les ramène au repère du Root.

-- Bloc voxel. rotation : autour du centre du bloc.
local function vox(
	name: string,
	size: Vector3,
	position: Vector3,
	color: Color3,
	material: Enum.Material?,
	role: PartRole?,
	pivot: Vector3?,
	rotation: CFrame?,
	light: Color3?
): PartDef
	local def = part(name, "Block", size, CFrame.new(position) * (rotation or CFrame.identity), color, material, role)
	def.pivot = pivot
	def.light = light
	return def
end

-- Paire symétrique : `position` et `pivot` sont donnés pour le côté droit (+X) ; le monstre regarde vers -Z,
-- donc sa gauche est en -X.
local function voxPair(
	name: string,
	size: Vector3,
	position: Vector3,
	color: Color3,
	material: Enum.Material?,
	roleL: PartRole?,
	roleR: PartRole?,
	pivot: Vector3?
): { PartDef }
	local function mirror(v: Vector3): Vector3
		return Vector3.new(-v.X, v.Y, v.Z)
	end
	return {
		vox(name .. "L", size, mirror(position), color, material, roleL, if pivot then mirror(pivot) else nil),
		vox(name .. "R", size, position, color, material, roleR, pivot),
	}
end

-- Yeux voxel (blanc + pupille) sur une face avant située en z.
local function voxEyes(y: number, z: number, spacing: number, size: number): { PartDef }
	local white = Color3.fromRGB(245, 245, 245)
	local black = Color3.fromRGB(20, 20, 25)
	local list = voxPair("Eye", Vector3.new(size, size, 0.12), Vector3.new(spacing, y, z), white, nil, "body", "body")
	for _, pupil in
		voxPair(
			"Pupil",
			Vector3.new(size * 0.5, size * 0.5, 0.1),
			Vector3.new(spacing, y - size * 0.1, z - 0.08),
			black,
			nil,
			"body",
			"body"
		)
	do
		table.insert(list, pupil)
	end
	return list
end

-- Passe des coordonnées « depuis le sol » au repère du Root (centre à rootHeight au-dessus du sol).
local function grounded(rootHeight: number, parts: { PartDef }): { PartDef }
	local shift = Vector3.new(0, rootHeight, 0)
	for _, def in parts do
		def.offset = CFrame.new(-shift) * def.offset
		local pivot = def.pivot
		if pivot then
			def.pivot = pivot - shift
		end
	end
	return parts
end

-- Matériaux des modèles voxel exportés de Blender (tools/blender/export_voxel_model.py).
local VOXEL_GLOW = { core = true, core_rim = true, eye = true }
local VOXEL_METAL = { gold = true, gold_dk = true, gold_lt = true, metal = true, pipe = true }

-- Convertit les blocs d'un modèle voxel exporté en parts animables :
-- Head -> head (pivot au cou), Legs -> legA / legB, Arms -> legB / legA (balancement opposé aux jambes),
-- noyau (core) -> glow avec une lumière. Le reste suit le corps.
local function voxelModel(blocks: { Lycanforge.Block }, rootHeight: number, coreLight: Color3): { PartDef }
	type Extent = { minY: number, maxY: number, sumX: number, sumZ: number, count: number }
	local extents: { [string]: Extent } = {}
	local function keyOf(block: Lycanforge.Block): string?
		local side = string.sub(block.name, -2)
		if block.group == "Head" then
			return "Head"
		elseif (block.group == "Legs" or block.group == "Arms") and (side == "_L" or side == "_R") then
			return block.group .. side
		end
		return nil
	end
	for _, block in blocks do
		local key = keyOf(block)
		if key then
			local e = extents[key] or { minY = math.huge, maxY = -math.huge, sumX = 0, sumZ = 0, count = 0 }
			local p = block.position
			e.minY = math.min(e.minY, p.Y)
			e.maxY = math.max(e.maxY, p.Y)
			e.sumX += p.X
			e.sumZ += p.Z
			e.count += 1
			extents[key] = e
		end
	end
	local function pivotOf(key: string): Vector3
		local e = extents[key]
		if key == "Head" then
			return Vector3.new(0, e.minY, e.sumZ / e.count) -- cou : bas de la tête
		end
		return Vector3.new(e.sumX / e.count, e.maxY, e.sumZ / e.count) -- hanche / épaule : haut du membre
	end
	local ROLES: { [string]: PartRole } = {
		Head = "head",
		Legs_L = "legA",
		Legs_R = "legB",
		Arms_L = "legB",
		Arms_R = "legA",
	}

	local parts: { PartDef } = {}
	for _, block in blocks do
		local key = keyOf(block)
		local material = if VOXEL_GLOW[block.material]
			then Enum.Material.Neon
			elseif VOXEL_METAL[block.material] then Enum.Material.Metal
			else Enum.Material.SmoothPlastic
		local role: PartRole = if key then ROLES[key] elseif block.material == "core" then "glow" else "body"
		local def = part(
			block.name,
			"Block",
			Vector3.new(block.x.Magnitude, block.y.Magnitude, block.z.Magnitude),
			CFrame.fromMatrix(block.position, block.x.Unit, block.y.Unit, block.z.Unit),
			Color3.fromHex(block.color),
			material,
			role,
			nil,
			if block.material == "core" then coreLight else nil
		)
		def.pivot = if key then pivotOf(key) else nil
		table.insert(parts, def)
	end
	return grounded(rootHeight, parts)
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

-- Palette de la Fonderie abandonnée (monstres voxel)
local STEEL = Color3.fromHex("7a8290")
local STEEL_DK = Color3.fromHex("4a505c")
local IRON = Color3.fromHex("2e3138")
local RUST = Color3.fromHex("9a5232")
local RUST_DK = Color3.fromHex("6b3a26")
local BRASS = Color3.fromHex("c39a45")
local COPPER = Color3.fromHex("b86b3c")
local BRICK = Color3.fromHex("a24a34")
local SOOT = Color3.fromHex("33302e")
local EMBER = Color3.fromHex("ff8a2a")
local VOLT = Color3.fromHex("6ee7ff")
local SMOKE = Color3.fromHex("e6e6e6")
local INK = Color3.fromHex("161618")
local METAL = Enum.Material.Metal
local NEON = Enum.Material.Neon

-- Quatre pattes voxel : avant gauche et arrière droite ensemble (legA), les deux autres en opposition (legB).
local function voxLegs(size: Vector3, x: number, frontZ: number, backZ: number, color: Color3): { PartDef }
	local hip = size.Y
	return concat(
		voxPair(
			"LegFront",
			size,
			Vector3.new(x, size.Y / 2, frontZ),
			color,
			METAL,
			"legA",
			"legB",
			Vector3.new(x, hip, frontZ)
		),
		voxPair(
			"LegBack",
			size,
			Vector3.new(x, size.Y / 2, backZ),
			color,
			METAL,
			"legB",
			"legA",
			Vector3.new(x, hip, backZ)
		)
	)
end

-- Rouage plat (horizontal) qui tourne en orbite autour du monstre : deux blocs croisés à 45°.
local function voxGear(name: string, position: Vector3, size: number): { PartDef }
	local spin = CFrame.Angles(0, math.rad(45), 0)
	return {
		vox(name, Vector3.new(size, 0.18, size), position, BRASS, METAL, "orbit"),
		vox(name .. "Teeth", Vector3.new(size, 0.16, size), position, COPPER, METAL, "orbit", nil, spin),
	}
end

local function engrenoxSpikes(): { PartDef }
	local list = {}
	for _, x in { -0.7, 0, 0.7 } do
		for _, z in { -0.4, 0.5, 1.3 } do
			table.insert(
				list,
				vox(
					`Spike{#list + 1}`,
					Vector3.new(0.4, 0.75, 0.4),
					Vector3.new(x, 2.15, z),
					BRASS,
					METAL,
					"body",
					nil,
					CFrame.Angles(math.rad(-25), 0, math.rad(x * -20))
				)
			)
		end
	end
	return list
end

local function ghost(def: PartDef, transparency: number): PartDef
	def.transparency = transparency
	return def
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

	-- ===== Fonderie abandonnée (voxel) =====
	{
		-- Petit boulon sur pattes, curieux et sautillant.
		id = "Boulonnet",
		displayName = "Boulonnet",
		rarity = "Common",
		zone = "RustFoundry",
		spawnWeight = 50,
		behavior = "Wander",
		walkSpeed = 6,
		fleeSpeed = 12,
		detectRadius = 0,
		blinkDistance = NumberRange.new(0),
		blinkCooldown = 0,
		hitbox = Vector3.new(3.4, 3.4, 3.4),
		rootHeight = 1.5,
		anim = { style = "Hop", speed = 3.4, amplitude = 0.5 },
		parts = grounded(
			1.5,
			concat(
				{
					vox("Head", Vector3.new(2.4, 1, 2.4), Vector3.new(0, 2.2, 0), STEEL, METAL),
					vox(
						"HeadCorner",
						Vector3.new(2.4, 0.98, 2.4),
						Vector3.new(0, 2.2, 0),
						STEEL,
						METAL,
						nil,
						nil,
						CFrame.Angles(0, math.rad(45), 0)
					),
					vox("Slot", Vector3.new(1.6, 0.14, 0.3), Vector3.new(0, 2.74, 0), IRON),
					vox("Washer", Vector3.new(2, 0.25, 2), Vector3.new(0, 1.58, 0), STEEL_DK, METAL),
					vox("Shank", Vector3.new(1.1, 1.2, 1.1), Vector3.new(0, 0.95, 0), STEEL_DK, METAL),
					vox("Thread1", Vector3.new(1.3, 0.14, 1.3), Vector3.new(0, 0.75, 0), IRON, METAL),
					vox("Thread2", Vector3.new(1.3, 0.14, 1.3), Vector3.new(0, 1.15, 0), IRON, METAL),
				},
				voxEyes(2.2, -1.24, 0.5, 0.45),
				voxPair(
					"Foot",
					Vector3.new(0.6, 0.35, 0.9),
					Vector3.new(0.45, 0.18, -0.15),
					IRON,
					METAL,
					"legA",
					"legB",
					Vector3.new(0.45, 0.4, -0.1)
				)
			)
		),
	},
	{
		-- Rat mécanique rouillé, queue en chaîne ; trottine sans peur.
		id = "Rouillard",
		displayName = "Rouillard",
		rarity = "Uncommon",
		zone = "RustFoundry",
		spawnWeight = 25,
		behavior = "Wander",
		walkSpeed = 7,
		fleeSpeed = 13,
		detectRadius = 0,
		blinkDistance = NumberRange.new(0),
		blinkCooldown = 0,
		hitbox = Vector3.new(3.2, 3, 4.6),
		rootHeight = 1.4,
		anim = { style = "Bob", speed = 6, amplitude = 0.12 },
		parts = grounded(
			1.4,
			concat(
				{
					vox("Body", Vector3.new(1.8, 1.2, 2.6), Vector3.new(0, 1.1, 0.2), RUST, METAL),
					vox("BackPlate", Vector3.new(1.4, 0.2, 1.8), Vector3.new(0, 1.8, 0.3), STEEL_DK, METAL),
					vox(
						"Head",
						Vector3.new(1.3, 1, 1.1),
						Vector3.new(0, 1.35, -1.55),
						RUST,
						METAL,
						"head",
						Vector3.new(0, 1.1, -1)
					),
					vox(
						"Snout",
						Vector3.new(0.7, 0.55, 0.6),
						Vector3.new(0, 1.15, -2.35),
						RUST_DK,
						METAL,
						"head",
						Vector3.new(0, 1.1, -1)
					),
					vox(
						"Nose",
						Vector3.new(0.3, 0.25, 0.15),
						Vector3.new(0, 1.25, -2.7),
						INK,
						nil,
						"head",
						Vector3.new(0, 1.1, -1)
					),
					vox("Tail1", Vector3.new(0.3, 0.3, 0.5), Vector3.new(0, 1, 1.75), STEEL, METAL),
					vox("Tail2", Vector3.new(0.3, 0.3, 0.5), Vector3.new(0, 1.15, 2.2), IRON, METAL),
					vox("Tail3", Vector3.new(0.3, 0.3, 0.5), Vector3.new(0, 1.35, 2.6), STEEL, METAL),
					vox("Tail4", Vector3.new(0.3, 0.3, 0.5), Vector3.new(0, 1.6, 2.95), IRON, METAL),
				},
				voxPair("Rivet", Vector3.new(0.25, 0.15, 0.25), Vector3.new(0.5, 1.95, -0.2), BRASS, METAL),
				voxPair("RivetBack", Vector3.new(0.25, 0.15, 0.25), Vector3.new(0.5, 1.95, 0.8), BRASS, METAL),
				voxPair(
					"Ear",
					Vector3.new(0.55, 0.55, 0.15),
					Vector3.new(0.45, 2.05, -1.4),
					STEEL,
					METAL,
					"head",
					"head",
					Vector3.new(0, 1.1, -1)
				),
				voxPair(
					"Eye",
					Vector3.new(0.22, 0.22, 0.1),
					Vector3.new(0.35, 1.5, -2.12),
					Color3.fromHex("ff3b2a"),
					NEON,
					"head",
					"head",
					Vector3.new(0, 1.1, -1)
				),
				voxLegs(Vector3.new(0.35, 0.6, 0.4), 0.6, -0.7, 1.1, IRON)
			)
		),
	},
	{
		-- Petite chaudière vivante qui crache de la vapeur ; s'enfuit en trottinant.
		id = "Vapoteur",
		displayName = "Vapoteur",
		rarity = "Rare",
		zone = "RustFoundry",
		spawnWeight = 13,
		behavior = "Flee",
		walkSpeed = 7,
		fleeSpeed = 16,
		detectRadius = 24,
		blinkDistance = NumberRange.new(0),
		blinkCooldown = 0,
		hitbox = Vector3.new(3.4, 3.8, 3.4),
		rootHeight = 1.7,
		anim = { style = "Hop", speed = 3.6, amplitude = 0.45 },
		parts = grounded(
			1.7,
			concat({
				vox("Boiler", Vector3.new(2.2, 2, 2.2), Vector3.new(0, 1.5, 0), COPPER, METAL),
				vox("BandTop", Vector3.new(2.35, 0.25, 2.35), Vector3.new(0, 2.2, 0), BRASS, METAL),
				vox("BandLow", Vector3.new(2.35, 0.25, 2.35), Vector3.new(0, 0.8, 0), BRASS, METAL),
				vox("Lid", Vector3.new(1.8, 0.3, 1.8), Vector3.new(0, 2.65, 0), STEEL_DK, METAL),
				vox("Chimney", Vector3.new(0.6, 1, 0.6), Vector3.new(0.4, 3.3, 0.3), IRON, METAL),
				vox("ChimneyCap", Vector3.new(0.85, 0.2, 0.85), Vector3.new(0.4, 3.85, 0.3), STEEL_DK, METAL),
				ghost(vox("Puff1", Vector3.one * 0.6, Vector3.new(1.4, 3.7, 0), SMOKE, nil, "orbit"), 0.35),
				ghost(vox("Puff2", Vector3.one * 0.45, Vector3.new(-1.1, 3.9, 0.9), SMOKE, nil, "orbit"), 0.35),
				vox("Door", Vector3.new(1.1, 0.9, 0.12), Vector3.new(0, 1.25, -1.14), IRON, METAL),
				vox(
					"Window",
					Vector3.new(0.7, 0.4, 0.1),
					Vector3.new(0, 1.25, -1.2),
					EMBER,
					NEON,
					"glow",
					nil,
					nil,
					EMBER
				),
				vox("Gauge", Vector3.new(0.12, 0.5, 0.5), Vector3.new(1.16, 1.6, 0), SMOKE),
				vox(
					"Needle",
					Vector3.new(0.1, 0.3, 0.06),
					Vector3.new(1.23, 1.65, 0),
					INK,
					nil,
					nil,
					nil,
					CFrame.Angles(math.rad(30), 0, 0)
				),
			}, voxEyes(1.92, -1.16, 0.45, 0.34), voxLegs(Vector3.new(0.4, 0.5, 0.4), 0.7, -0.7, 0.7, IRON))
		),
	},
	{
		-- Hérisson de ferraille, dos hérissé de pointes de laiton ; des rouages tournent autour de lui.
		id = "Engrenox",
		displayName = "Engrenox",
		rarity = "Epic",
		zone = "RustFoundry",
		spawnWeight = 7,
		behavior = "Flee",
		walkSpeed = 7,
		fleeSpeed = 18,
		detectRadius = 26,
		blinkDistance = NumberRange.new(0),
		blinkCooldown = 0,
		hitbox = Vector3.new(3.8, 3.4, 4.4),
		rootHeight = 1.5,
		anim = { style = "Bob", speed = 7, amplitude = 0.12 },
		parts = grounded(
			1.5,
			concat(
				{
					vox("Body", Vector3.new(2.2, 1.5, 2.8), Vector3.new(0, 1.2, 0.2), STEEL_DK, METAL),
					vox(
						"Face",
						Vector3.new(1.4, 1.1, 0.8),
						Vector3.new(0, 1.15, -1.5),
						STEEL,
						METAL,
						"head",
						Vector3.new(0, 1.1, -1)
					),
					vox(
						"Snout",
						Vector3.new(0.6, 0.45, 0.5),
						Vector3.new(0, 1, -2.05),
						STEEL,
						METAL,
						"head",
						Vector3.new(0, 1.1, -1)
					),
					vox(
						"Nose",
						Vector3.new(0.25, 0.22, 0.12),
						Vector3.new(0, 1.08, -2.33),
						INK,
						nil,
						"head",
						Vector3.new(0, 1.1, -1)
					),
				},
				voxPair(
					"Eye",
					Vector3.new(0.25, 0.25, 0.1),
					Vector3.new(0.35, 1.35, -1.92),
					VOLT,
					NEON,
					"head",
					"head",
					Vector3.new(0, 1.1, -1)
				),
				engrenoxSpikes(),
				voxGear("Gear1", Vector3.new(2.2, 1.6, 0), 0.9),
				voxGear("Gear2", Vector3.new(-1.1, 1.6, 1.9), 0.9),
				voxGear("Gear3", Vector3.new(-1.1, 1.6, -1.9), 0.9),
				voxLegs(Vector3.new(0.4, 0.5, 0.45), 0.75, -0.8, 1.2, IRON)
			)
		),
	},
	{
		-- Golem de briques, une cheminée fumante sur le dos ; se téléporte dans une gerbe d'étincelles.
		id = "Cheminor",
		displayName = "Cheminor",
		rarity = "Legendary",
		zone = "RustFoundry",
		spawnWeight = 4,
		behavior = "Blink",
		walkSpeed = 6,
		fleeSpeed = 14,
		detectRadius = 30,
		blinkDistance = NumberRange.new(18, 30),
		blinkCooldown = 3.5,
		hitbox = Vector3.new(4.4, 5.4, 3.8),
		rootHeight = 2.6,
		anim = { style = "Bob", speed = 5, amplitude = 0.15 },
		parts = grounded(
			2.6,
			concat(
				{
					vox("Body", Vector3.new(2.4, 2, 1.6), Vector3.new(0, 2.1, 0), BRICK, Enum.Material.Brick),
					vox("Belt", Vector3.new(2.5, 0.3, 1.7), Vector3.new(0, 1.25, 0), IRON, METAL),
					vox("Furnace", Vector3.new(0.7, 0.5, 0.1), Vector3.new(0, 2.3, -0.82), EMBER, NEON, "glow"),
					vox(
						"Head",
						Vector3.new(1.5, 1.2, 1.3),
						Vector3.new(0, 3.7, -0.05),
						BRICK,
						Enum.Material.Brick,
						"head",
						Vector3.new(0, 3.1, 0)
					),
					vox(
						"Brow",
						Vector3.new(1.5, 0.2, 0.15),
						Vector3.new(0, 4, -0.75),
						SOOT,
						nil,
						"head",
						Vector3.new(0, 3.1, 0)
					),
					vox(
						"Grate",
						Vector3.new(0.8, 0.3, 0.1),
						Vector3.new(0, 3.35, -0.72),
						IRON,
						METAL,
						"head",
						Vector3.new(0, 3.1, 0)
					),
					vox("Chimney", Vector3.new(0.8, 2.2, 0.8), Vector3.new(0.55, 3.9, 0.75), IRON, METAL),
					vox("ChimneyRim", Vector3.new(1, 0.25, 1), Vector3.new(0.55, 5, 0.75), STEEL_DK, METAL),
					vox(
						"Ember",
						Vector3.new(0.55, 0.2, 0.55),
						Vector3.new(0.55, 5.1, 0.75),
						EMBER,
						NEON,
						"glow",
						nil,
						nil,
						EMBER
					),
				},
				voxPair(
					"Eye",
					Vector3.new(0.3, 0.22, 0.1),
					Vector3.new(0.35, 3.75, -0.72),
					EMBER,
					NEON,
					"head",
					"head",
					Vector3.new(0, 3.1, 0)
				),
				voxPair(
					"Leg",
					Vector3.new(0.9, 1.1, 0.9),
					Vector3.new(0.6, 0.55, 0),
					SOOT,
					nil,
					"legA",
					"legB",
					Vector3.new(0.6, 1.1, 0)
				),
				voxPair(
					"Arm",
					Vector3.new(0.8, 1.9, 0.8),
					Vector3.new(1.65, 2.1, 0),
					BRICK,
					Enum.Material.Brick,
					"legB",
					"legA",
					Vector3.new(1.65, 2.9, 0)
				),
				voxPair(
					"Fist",
					Vector3.new(0.95, 0.7, 0.95),
					Vector3.new(1.65, 0.95, -0.05),
					SOOT,
					nil,
					"legB",
					"legA",
					Vector3.new(1.65, 2.9, 0)
				)
			)
		),
	},
	{
		-- Esprit électrique : un noyau de foudre dans une bulle, des rouages et des arcs en orbite.
		id = "Fulgurouage",
		displayName = "Fulgurouage",
		rarity = "Mythic",
		zone = "RustFoundry",
		spawnWeight = 1,
		behavior = "Blink",
		walkSpeed = 6,
		fleeSpeed = 14,
		detectRadius = 30,
		blinkDistance = NumberRange.new(18, 30),
		blinkCooldown = 3,
		hitbox = Vector3.new(3.8, 4.2, 3.8),
		rootHeight = 4,
		anim = { style = "Float", speed = 1.6, amplitude = 0.8 },
		parts = grounded(
			4,
			concat(
				{
					vox(
						"Core",
						Vector3.one * 1.3,
						Vector3.new(0, 4, 0),
						VOLT,
						NEON,
						"glow",
						nil,
						CFrame.Angles(math.rad(45), math.rad(45), 0),
						VOLT
					),
					ghost(vox("Shell", Vector3.one * 2.2, Vector3.new(0, 4, 0), VOLT, Enum.Material.Glass), 0.65),
					vox(
						"Spark1",
						Vector3.one * 0.5,
						Vector3.new(0, 2.9, 0.4),
						VOLT,
						NEON,
						nil,
						nil,
						CFrame.Angles(math.rad(45), 0, math.rad(45))
					),
					vox(
						"Spark2",
						Vector3.one * 0.3,
						Vector3.new(0, 2.4, 0.7),
						VOLT,
						NEON,
						nil,
						nil,
						CFrame.Angles(0, math.rad(45), math.rad(45))
					),
					vox(
						"Arc1",
						Vector3.new(0.12, 0.12, 1.2),
						Vector3.new(1.5, 4.6, 1),
						VOLT,
						NEON,
						"orbit",
						nil,
						CFrame.Angles(math.rad(30), 0, math.rad(40))
					),
					vox(
						"Arc2",
						Vector3.new(0.12, 0.12, 1.2),
						Vector3.new(-1.4, 3.6, 1.1),
						VOLT,
						NEON,
						"orbit",
						nil,
						CFrame.Angles(math.rad(-35), 0, math.rad(20))
					),
					vox(
						"Arc3",
						Vector3.new(0.12, 0.12, 1.2),
						Vector3.new(0.3, 4.2, -1.7),
						VOLT,
						NEON,
						"orbit",
						nil,
						CFrame.Angles(0, math.rad(60), math.rad(-30))
					),
				},
				voxPair("Eye", Vector3.new(0.3, 0.35, 0.1), Vector3.new(0.35, 4.15, -1.16), Color3.new(1, 1, 1), NEON),
				voxGear("Gear1", Vector3.new(2, 4.4, 0), 0.9),
				voxGear("Gear2", Vector3.new(-2, 3.7, 0), 0.8),
				voxGear("Gear3", Vector3.new(0, 4.9, 2), 0.7),
				voxGear("Gear4", Vector3.new(0, 3.3, -2), 0.8)
			)
		),
	},
	{
		-- SECRET. Golem-loup en armure dorée, noyau incandescent sur le torse ; modèle voxel de wolf-golem/.
		-- Chance d'apparition 0,5 % dans la Fonderie ; compte pour la récompense de collection de la zone.
		id = "Lycanforge",
		displayName = "Lycanforge",
		rarity = "Secret",
		zone = "RustFoundry",
		spawnWeight = 0.5,
		behavior = "Blink",
		walkSpeed = 7,
		fleeSpeed = 15,
		detectRadius = 34,
		blinkDistance = NumberRange.new(22, 36),
		blinkCooldown = 3,
		hitbox = Vector3.new(6, 6.6, 6.6),
		rootHeight = 3.3,
		anim = { style = "Bob", speed = 3.2, amplitude = 0.12 },
		parts = voxelModel(Lycanforge, 3.3, Color3.fromHex("ff8a2a")),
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
