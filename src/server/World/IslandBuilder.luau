--!strict
-- IslandBuilder : l'île flottante de la Forêt enchantée, en blocs voxel (style retenu le 19/12/2026).
-- Colonnes de terre et de pierre en cône renversé sous un plateau d'herbe, arbre géant aux feuillages turquoise et
-- violets, ruines de pierre, champignons lumineux, lanternes, pont vers le camp, îlots et brume verte dans le vide.
-- Tout est tiré avec la graine de la zone : l'île est identique à chaque lancement.
--
-- Le dessus de l'île est à zone.center.Y (hauteur de marche des monstres). Le vide sous l'île vient du sol de base
-- découpé dans default.project.json (ZoneConfig.VOID doit correspondre aux dalles qui y sont définies).
-- Obstacles des monstres (MonsterService) : parts nommées « Trunk » (troncs, racines) et « Rock » (piliers, stèles).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)

local IslandBuilder = {}

local CELL = 8 -- côté d'une colonne de l'île (studs)

local GRASS = { Color3.fromRGB(95, 143, 58), Color3.fromRGB(106, 154, 64), Color3.fromRGB(85, 127, 53) }
local DIRT = Color3.fromRGB(104, 72, 50)
local STONE = { Color3.fromRGB(92, 94, 104), Color3.fromRGB(78, 80, 90), Color3.fromRGB(104, 104, 112) }
local MOSS = Color3.fromRGB(70, 110, 48)
local BARK = { Color3.fromRGB(90, 47, 42), Color3.fromRGB(74, 38, 34) }
local LEAVES = {
	Color3.fromRGB(47, 143, 143),
	Color3.fromRGB(38, 110, 120),
	Color3.fromRGB(91, 63, 138),
	Color3.fromRGB(43, 90, 74),
}
local LEAF_GLOW = Color3.fromRGB(255, 160, 70)
local LANTERN = Color3.fromRGB(255, 179, 71)
local RUIN = { Color3.fromRGB(150, 146, 132), Color3.fromRGB(128, 124, 112) }
local PORTAL_GLOW = Color3.fromRGB(110, 240, 220)
local MUSHROOM_COLORS = { Color3.fromRGB(110, 230, 255), Color3.fromRGB(200, 120, 255), Color3.fromRGB(255, 120, 200) }
local MIST = Color3.fromRGB(70, 230, 168)

type Circle = { center: Vector3, radius: number }

local function block(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	collide: boolean?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = if collide == nil then true else collide
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function pick<T>(list: { T }, rng: Random): T
	return list[rng:NextInteger(1, #list)]
end

local function light(parent: BasePart, color: Color3, range: number)
	local pointLight = Instance.new("PointLight")
	pointLight.Color = color
	pointLight.Range = range
	pointLight.Brightness = 1.2
	pointLight.Parent = parent
end

-- ===== Le socle : plateau d'herbe + colonnes en cône renversé =====

-- Distance « super-ellipse » normalisée (0 au centre, 1 au bord) : un rectangle aux coins arrondis.
local function shapeDistance(dx: number, dz: number, halfX: number, halfZ: number): number
	return ((math.abs(dx) / halfX) ^ 6 + (math.abs(dz) / halfZ) ^ 6) ^ (1 / 6)
end

local function buildRock(parent: Instance, zone: ZoneConfig.ZoneDef, rng: Random)
	local halfX, halfZ = zone.size.X / 2, zone.size.Y / 2
	local countX = math.ceil(zone.size.X / CELL) + 2 -- une rangée de plus de chaque côté : bords irréguliers
	local countZ = math.ceil(zone.size.Y / CELL) + 2
	local top = zone.center.Y
	for ix = 0, countX - 1 do
		for iz = 0, countZ - 1 do
			local dx = (ix - (countX - 1) / 2) * CELL
			local dz = (iz - (countZ - 1) / 2) * CELL
			-- Toute colonne qui touche le rectangle de la zone est gardée (les monstres doivent y marcher) ;
			-- la rangée extérieure ne l'est que par endroits, pour un contour naturel.
			local inside = math.abs(dx) - CELL / 2 < halfX and math.abs(dz) - CELL / 2 < halfZ
			local d = shapeDistance(dx, dz, halfX + CELL, halfZ + CELL)
			if inside or d + rng:NextNumber(-0.08, 0.08) < 0.97 then
				local position = Vector3.new(zone.center.X + dx, top, zone.center.Z + dz)
				local grass = block(
					parent,
					"Grass",
					Vector3.new(CELL, 1.2, CELL),
					CFrame.new(position - Vector3.new(0, 0.6, 0)),
					pick(GRASS, rng),
					Enum.Material.Grass
				)
				grass.CanQuery = true
				block(
					parent,
					"Dirt",
					Vector3.new(CELL, 2.5, CELL),
					CFrame.new(position - Vector3.new(0, 2.45, 0)),
					DIRT,
					Enum.Material.Ground
				)
				-- Plus profond au centre : le dessous de l'île forme un cône renversé
				local depth = 6 + 34 * math.max(0, 1 - math.min(d, 1)) ^ 1.5 + rng:NextNumber(0, 4)
				block(
					parent,
					"Stone",
					Vector3.new(CELL, depth, CELL),
					CFrame.new(position - Vector3.new(0, 3.7 + depth / 2, 0)),
					pick(STONE, rng),
					Enum.Material.Slate
				)
				if rng:NextNumber() < 0.3 then -- pointe rocheuse sous la colonne
					local tip = rng:NextNumber(3, 8)
					block(
						parent,
						"StoneTip",
						Vector3.new(CELL * 0.5, tip, CELL * 0.5),
						CFrame.new(position - Vector3.new(0, 3.7 + depth + tip / 2, 0)),
						pick(STONE, rng),
						Enum.Material.Slate
					)
				end
				if d > 0.85 and rng:NextNumber() < 0.25 then -- racine ou liane qui pend du bord
					local length = rng:NextNumber(4, 10)
					block(
						parent,
						"Vine",
						Vector3.new(0.5, length, 0.5),
						CFrame.new(
							position + Vector3.new(rng:NextNumber(-3, 3), -3.7 - length / 2, rng:NextNumber(-3, 3))
						),
						MOSS,
						Enum.Material.Grass,
						false
					)
				end
			end
		end
	end
end

-- ===== L'arbre géant =====

local function leafCluster(parent: Instance, center: Vector3, rng: Random, count: number, spread: number)
	for _ = 1, count do
		local size = rng:NextNumber(5, 8)
		local offset = Vector3.new(
			rng:NextNumber(-spread, spread),
			rng:NextNumber(-spread * 0.4, spread * 0.5),
			rng:NextNumber(-spread, spread)
		)
		block(
			parent,
			"Leaves",
			Vector3.one * size,
			CFrame.new(center + offset),
			pick(LEAVES, rng),
			Enum.Material.Grass,
			false
		)
	end
	-- Dessous lumineux du feuillage, comme sur l'image de référence
	for _ = 1, 2 do
		local glow = block(
			parent,
			"LeafGlow",
			Vector3.new(rng:NextNumber(4, 6), 0.4, rng:NextNumber(4, 6)),
			CFrame.new(center + Vector3.new(rng:NextNumber(-3, 3), -spread * 0.45 - 2.6, rng:NextNumber(-3, 3))),
			LEAF_GLOW,
			Enum.Material.Neon,
			false
		)
		glow.CastShadow = false
	end
end

local function hangingLantern(parent: Instance, anchor: Vector3, withLight: boolean)
	block(
		parent,
		"Chain",
		Vector3.new(0.2, 4, 0.2),
		CFrame.new(anchor - Vector3.new(0, 2, 0)),
		Color3.fromRGB(40, 40, 44),
		Enum.Material.Metal,
		false
	)
	local lantern = block(
		parent,
		"Lantern",
		Vector3.new(1.2, 1.6, 1.2),
		CFrame.new(anchor - Vector3.new(0, 4.8, 0)),
		LANTERN,
		Enum.Material.Neon,
		false
	)
	if withLight then
		light(lantern, LANTERN, 14)
	end
end

local function buildGiantTree(parent: Instance, base: Vector3, rng: Random): Circle
	local tree = Instance.new("Model")
	tree.Name = "GiantTree"
	-- Tronc : segments empilés qui rétrécissent et dérivent un peu (tronc tordu)
	local height, width, drift = 0, 10, Vector3.zero
	for index = 1, 7 do
		local segment = 6
		block(
			tree,
			"Trunk",
			Vector3.new(width, segment, width),
			CFrame.new(base + drift + Vector3.new(0, height + segment / 2, 0)),
			BARK[index % 2 + 1],
			Enum.Material.Wood
		)
		if index % 2 == 0 then -- mousse sur le tronc
			block(
				tree,
				"Moss",
				Vector3.new(width * 0.6, 1.5, 0.6),
				CFrame.new(base + drift + Vector3.new(rng:NextNumber(-1, 1), height + 2, width / 2 + 0.2)),
				MOSS,
				Enum.Material.Grass,
				false
			)
		end
		height += segment
		width = math.max(5, width - 0.8)
		drift += Vector3.new(rng:NextNumber(-0.8, 0.8), 0, rng:NextNumber(-0.8, 0.8))
	end
	local crown = base + drift + Vector3.new(0, height, 0)
	leafCluster(tree, crown + Vector3.new(0, 4, 0), rng, 12, 8)

	-- Racines qui s'étalent au sol
	for index = 1, 7 do
		local angle = (index / 7) * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local direction = Vector3.new(math.sin(angle), 0, math.cos(angle))
		for step = 0, 2 do
			local radius = 6 + step * 4
			local y = 1.6 - step * 0.5
			block(
				tree,
				if step < 2 then "Trunk" else "RootTip",
				Vector3.new(3.4 - step * 0.7, 2.6 - step * 0.5, 5),
				CFrame.lookAt(
					base + direction * radius + Vector3.new(0, y, 0),
					base + direction * (radius + 1) + Vector3.new(0, y - 0.4, 0)
				),
				BARK[step % 2 + 1],
				Enum.Material.Wood
			)
		end
	end

	-- Porte au pied du tronc, côté camp (+Z), encadrée de pierre
	block(
		tree,
		"Door",
		Vector3.new(3.6, 4.6, 0.6),
		CFrame.new(base + Vector3.new(0, 2.3, 5.05)),
		Color3.fromRGB(26, 20, 16)
	)
	for side = -1, 1, 2 do
		block(
			tree,
			"DoorFrame",
			Vector3.new(0.9, 5, 0.9),
			CFrame.new(base + Vector3.new(side * 2.3, 2.5, 5.2)),
			RUIN[1],
			Enum.Material.Slate
		)
	end
	block(
		tree,
		"DoorFrame",
		Vector3.new(5.5, 0.9, 0.9),
		CFrame.new(base + Vector3.new(0, 5.3, 5.2)),
		RUIN[2],
		Enum.Material.Slate
	)

	-- Branches : trois blocs qui montent en s'écartant, terminés par un feuillage ; lanternes suspendues
	for index = 1, 5 do
		local angle = (index / 5) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local direction = Vector3.new(math.sin(angle), 0, math.cos(angle))
		local start = base + drift * 0.7 + Vector3.new(0, 20 + index * 2.5, 0)
		local tip = start
		for step = 0, 2 do
			local center = start + direction * (4 + step * 5) + Vector3.new(0, step * 2, 0)
			block(
				tree,
				"Branch",
				Vector3.new(2.6, 2.6, 6),
				CFrame.lookAt(center, center + direction + Vector3.new(0, 0.35, 0)),
				BARK[(index + step) % 2 + 1],
				Enum.Material.Wood,
				false
			)
			tip = center
			if step == 1 and index <= 3 then
				hangingLantern(tree, center - Vector3.new(0, 1.3, 0), index ~= 2) -- deux lumières sur trois (mobile)
			end
		end
		leafCluster(tree, tip + direction * 3 + Vector3.new(0, 3, 0), rng, 8, 6)
	end
	tree.Parent = parent
	return { center = base, radius = 20 }
end

-- ===== Décor posé sur l'île =====

local function buildSmallTree(parent: Instance, base: Vector3, rng: Random)
	local tree = Instance.new("Model")
	tree.Name = "Tree"
	local height = rng:NextNumber(6, 10)
	block(
		tree,
		"Trunk",
		Vector3.new(2, height, 2),
		CFrame.new(base + Vector3.new(0, height / 2, 0)),
		pick(BARK, rng),
		Enum.Material.Wood
	)
	leafCluster(tree, base + Vector3.new(0, height + 2, 0), rng, rng:NextInteger(3, 5), 3)
	tree.Parent = parent
end

local function buildMushroom(parent: Instance, base: Vector3, rng: Random, withLight: boolean)
	local scale = rng:NextNumber(0.7, 1.4)
	block(
		parent,
		"MushroomStem",
		Vector3.new(0.6, 1.2, 0.6) * scale,
		CFrame.new(base + Vector3.new(0, 0.6 * scale, 0)),
		Color3.fromRGB(240, 235, 220),
		nil,
		false
	)
	local color = pick(MUSHROOM_COLORS, rng)
	local cap = block(
		parent,
		"MushroomCap",
		Vector3.new(1.6, 0.6, 1.6) * scale,
		CFrame.new(base + Vector3.new(0, 1.4 * scale, 0)),
		color,
		Enum.Material.Neon,
		false
	)
	if withLight then
		light(cap, color, 8)
	end
end

-- Arche de ruines (deux piliers + linteau) ; glowing = halo turquoise à l'intérieur.
local function buildArch(parent: Instance, base: Vector3, rng: Random, glowing: boolean)
	local arch = Instance.new("Model")
	arch.Name = "Ruin"
	local turn = CFrame.new(base) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
	for side = -1, 1, 2 do
		block(
			arch,
			"Rock",
			Vector3.new(1.6, 5.5, 1.6),
			turn * CFrame.new(side * 2.2, 2.75, 0),
			pick(RUIN, rng),
			Enum.Material.Slate
		)
	end
	block(
		arch,
		"Lintel",
		Vector3.new(6.2, 1.3, 1.8),
		turn * CFrame.new(0, 6.1, 0),
		pick(RUIN, rng),
		Enum.Material.Slate
	)
	block(arch, "Moss", Vector3.new(4, 0.4, 1.9), turn * CFrame.new(0.4, 6.9, 0), MOSS, Enum.Material.Grass, false)
	if glowing then
		local halo = block(
			arch,
			"PortalGlow",
			Vector3.new(2.8, 5.2, 0.3),
			turn * CFrame.new(0, 2.7, 0),
			PORTAL_GLOW,
			Enum.Material.Neon,
			false
		)
		halo.Transparency = 0.35
		light(halo, PORTAL_GLOW, 12)
	end
	arch.Parent = parent
end

local function buildPillar(parent: Instance, base: Vector3, rng: Random)
	local height = rng:NextNumber(2, 4.5)
	block(
		parent,
		"Rock",
		Vector3.new(1.8, height, 1.8),
		CFrame.new(base + Vector3.new(0, height / 2, 0))
			* CFrame.Angles(0, rng:NextNumber(0, math.pi), rng:NextNumber(-0.15, 0.15)),
		pick(RUIN, rng),
		Enum.Material.Slate
	)
	if rng:NextNumber() < 0.5 then -- bloc tombé à côté
		block(
			parent,
			"Rubble",
			Vector3.new(1.6, 1, 1.4),
			CFrame.new(base + Vector3.new(rng:NextNumber(1.5, 2.5), 0.5, rng:NextNumber(-1, 1)))
				* CFrame.Angles(0, rng:NextNumber(0, math.pi), 0),
			pick(RUIN, rng),
			Enum.Material.Slate,
			false
		)
	end
end

local function buildShrine(parent: Instance, base: Vector3, withLight: boolean)
	block(
		parent,
		"ShrinePost",
		Vector3.new(0.8, 3.2, 0.8),
		CFrame.new(base + Vector3.new(0, 1.6, 0)),
		Color3.fromRGB(120, 70, 50),
		Enum.Material.Wood,
		false
	)
	local lamp = block(
		parent,
		"ShrineLamp",
		Vector3.new(1.2, 1, 1.2),
		CFrame.new(base + Vector3.new(0, 3.6, 0)),
		LANTERN,
		Enum.Material.Neon,
		false
	)
	block(
		parent,
		"ShrineRoof",
		Vector3.new(1.9, 0.4, 1.9),
		CFrame.new(base + Vector3.new(0, 4.3, 0)),
		Color3.fromRGB(150, 60, 45),
		Enum.Material.Wood,
		false
	)
	if withLight then
		light(lamp, LANTERN, 10)
	end
end

-- Chemin de dalles du pont jusqu'à la porte de l'arbre (non bloquant).
local function buildPath(parent: Instance, from: Vector3, to: Vector3, rng: Random)
	local length = (to - from).Magnitude
	local steps = math.floor(length / 3.5)
	for index = 0, steps do
		local t = index / steps
		local point = from:Lerp(to, t) + Vector3.new(math.sin(t * math.pi * 2.5) * 5, 0, 0)
		block(
			parent,
			"PathStone",
			Vector3.new(rng:NextNumber(2.4, 3.2), 0.2, rng:NextNumber(2.4, 3.2)),
			CFrame.new(point + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), 0),
			pick(RUIN, rng),
			Enum.Material.Slate,
			false
		)
	end
end

-- Pont de pierre entre le bord du vide (côté camp) et l'île.
local function buildBridge(parent: Instance, zone: ZoneConfig.ZoneDef, rng: Random)
	local bridge = Instance.new("Model")
	bridge.Name = "Bridge"
	local fromZ = ZoneConfig.VOID.southZ + 2
	local toZ = zone.center.Z + zone.size.Y / 2 - 4 -- un peu sur l'île
	local y = zone.center.Y
	local index = 0
	for z = fromZ, toZ, -4 do
		index += 1
		block(
			bridge,
			"BridgeDeck",
			Vector3.new(8, 1.2, 4),
			CFrame.new(zone.center.X, y - 0.45, z - 2),
			pick(RUIN, rng),
			Enum.Material.Slate
		)
		if index % 2 == 1 then
			for side = -1, 1, 2 do
				block(
					bridge,
					"BridgeRail",
					Vector3.new(1, 1.4, 4),
					CFrame.new(zone.center.X + side * 4.5, y + 0.6, z - 2),
					RUIN[2],
					Enum.Material.Slate
				)
			end
		end
	end
	-- Pile de pierre sous le milieu du pont
	local middle = (fromZ + toZ) / 2
	block(
		bridge,
		"BridgePier",
		Vector3.new(5, 14, 5),
		CFrame.new(zone.center.X, y - 8, middle),
		STONE[2],
		Enum.Material.Slate
	)
	bridge.Parent = parent
end

-- Petits îlots dans le vide, au nord de l'île (décor).
local function buildIslet(parent: Instance, center: Vector3, rng: Random)
	local islet = Instance.new("Model")
	islet.Name = "Islet"
	for ix = -1, 1 do
		for iz = -1, 1 do
			if ix == 0 or iz == 0 or rng:NextNumber() < 0.6 then
				local position = center + Vector3.new(ix * 6, 0, iz * 6)
				block(
					islet,
					"Grass",
					Vector3.new(6, 1.2, 6),
					CFrame.new(position - Vector3.new(0, 0.6, 0)),
					pick(GRASS, rng),
					Enum.Material.Grass
				)
				local depth = if ix == 0 and iz == 0 then rng:NextNumber(10, 14) else rng:NextNumber(3, 7)
				block(
					islet,
					"Stone",
					Vector3.new(6, depth, 6),
					CFrame.new(position - Vector3.new(0, 1.2 + depth / 2, 0)),
					pick(STONE, rng),
					Enum.Material.Slate
				)
			end
		end
	end
	buildSmallTree(islet, center, rng)
	islet.Parent = parent
end

local function buildMist(parent: Instance, zone: ZoneConfig.ZoneDef)
	local void = ZoneConfig.VOID
	local depthZ = void.southZ - void.northZ
	for index, layer in { { y = -50, transparency = 0.82 }, { y = -28, transparency = 0.92 } } do
		local mist = block(
			parent,
			"Mist",
			Vector3.new(void.halfWidth * 2 - index * 6, 1, depthZ - index * 6),
			CFrame.new(zone.center.X, layer.y, (void.southZ + void.northZ) / 2),
			MIST,
			Enum.Material.Neon,
			false
		)
		mist.Transparency = layer.transparency
		mist.CanQuery = false
		mist.CanTouch = false
		mist.CastShadow = false
	end
end

-- Point libre sur l'île (dans la zone), loin des points pris et des cercles réservés.
local function freeSpot(
	zone: ZoneConfig.ZoneDef,
	rng: Random,
	taken: { Vector3 },
	reserved: { Circle },
	spacing: number,
	margin: number
): Vector3?
	for _ = 1, 25 do
		local spot = Vector3.new(
			zone.center.X + rng:NextNumber(-zone.size.X / 2 + margin, zone.size.X / 2 - margin),
			zone.center.Y,
			zone.center.Z + rng:NextNumber(-zone.size.Y / 2 + margin, zone.size.Y / 2 - margin)
		)
		local free = true
		for _, other in taken do
			if (other - spot).Magnitude < spacing then
				free = false
				break
			end
		end
		for _, circle in reserved do
			if free and (circle.center - spot).Magnitude < circle.radius + spacing / 2 then
				free = false
			end
		end
		if free then
			table.insert(taken, spot)
			return spot
		end
	end
	return nil
end

function IslandBuilder.build(zone: ZoneConfig.ZoneDef, folder: Folder)
	local rng = Random.new(zone.decor.seed)
	local ground = Instance.new("Folder")
	ground.Name = "Island"
	buildRock(ground, zone, rng)
	ground.Parent = folder

	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	local reserved: { Circle } = {}
	local treeBase = zone.center + Vector3.new(0, 0, -zone.size.Y * 0.18)
	table.insert(reserved, buildGiantTree(decor, treeBase, rng))
	-- Le chemin du pont à la porte de l'arbre reste dégagé
	local entrance = Vector3.new(zone.center.X, zone.center.Y, zone.center.Z + zone.size.Y / 2 - 2)
	buildPath(decor, entrance, treeBase + Vector3.new(0, 0, 8), rng)
	for t = 0, 1, 0.2 do
		table.insert(reserved, { center = entrance:Lerp(treeBase, t), radius = 7 })
	end
	buildBridge(decor, zone, rng)

	local taken: { Vector3 } = {}
	for index = 1, 5 do
		local spot = freeSpot(zone, rng, taken, reserved, 14, 8)
		if spot then
			buildArch(decor, spot, rng, index == 1) -- une seule arche lumineuse
		end
	end
	for _ = 1, zone.decor.rocks do
		local spot = freeSpot(zone, rng, taken, reserved, 6, 4)
		if spot then
			buildPillar(decor, spot, rng)
		end
	end
	for _ = 1, zone.decor.trees do
		local spot = freeSpot(zone, rng, taken, reserved, 9, 4)
		if spot then
			buildSmallTree(decor, spot, rng)
		end
	end
	for index = 1, 6 do
		local spot = freeSpot(zone, rng, taken, reserved, 8, 4)
		if spot then
			buildShrine(decor, spot, index % 2 == 1) -- une lumière sur deux (mobile)
		end
	end
	for index = 1, zone.decor.mushrooms do
		local spot = freeSpot(zone, rng, taken, {}, 3, 2)
		if spot then
			buildMushroom(decor, spot, rng, index % 3 == 0) -- une lumière sur trois (mobile)
		end
	end

	-- Îlots et brume dans le vide
	local north = zone.center.Z - zone.size.Y / 2
	for _, offset in { Vector3.new(-48, 6, -26), Vector3.new(44, 11, -34), Vector3.new(-6, 16, -52) } do
		buildIslet(decor, Vector3.new(zone.center.X, zone.center.Y, north) + offset, rng)
	end
	buildMist(decor, zone)
	decor.Parent = folder
end

return table.freeze(IslandBuilder)
