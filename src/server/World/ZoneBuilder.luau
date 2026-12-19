--!strict
-- ZoneBuilder : construit le sol et le décor d'une zone en Parts : forêt (arbres, champignons lumineux, rochers),
-- désert (dunes, cactus, cristaux) ou industriel (machines, cheminées, lampadaires, caisses, rails ; style voxel).
-- Le décor est tiré avec une graine fixe : il est identique à chaque lancement.
-- Provisoire : une vraie map construite dans Studio pourra le remplacer (étape 6 / 10).

local Workspace = game:GetService("Workspace")

local ZoneConfig = require(game:GetService("ReplicatedStorage").Shared.Config.ZoneConfig)

local ZoneBuilder = {}

local TRUNK_COLOR = Color3.fromRGB(105, 74, 50)
local CANOPY_COLORS = {
	Color3.fromRGB(58, 125, 68),
	Color3.fromRGB(46, 110, 80),
	Color3.fromRGB(70, 150, 110),
	Color3.fromRGB(60, 140, 150), -- touche « enchantée »
}
local MUSHROOM_COLORS = { Color3.fromRGB(110, 230, 255), Color3.fromRGB(230, 120, 255), Color3.fromRGB(255, 200, 90) }
local VERTICAL = CFrame.Angles(0, 0, math.rad(90))

local function newPart(parent: Instance, name: string, shape: Enum.PartType, size: Vector3, cframe: CFrame): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.CFrame = cframe
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function buildTree(parent: Instance, base: Vector3, rng: Random)
	local tree = Instance.new("Model")
	tree.Name = "Tree"
	local height = rng:NextNumber(7, 11)
	local width = rng:NextNumber(1.6, 2.3)
	local trunk = newPart(
		tree,
		"Trunk",
		Enum.PartType.Cylinder,
		Vector3.new(height, width, width),
		CFrame.new(base + Vector3.new(0, height / 2, 0)) * VERTICAL
	)
	trunk.Color = TRUNK_COLOR
	trunk.Material = Enum.Material.Wood
	for index = 1, rng:NextInteger(2, 3) do
		local size = rng:NextNumber(5.5, 8.5)
		local offset = Vector3.new(
			rng:NextNumber(-1.5, 1.5),
			height + rng:NextNumber(-0.5, 2) + index * 0.8,
			rng:NextNumber(-1.5, 1.5)
		)
		local canopy = newPart(tree, "Canopy", Enum.PartType.Ball, Vector3.one * size, CFrame.new(base + offset))
		canopy.Color = CANOPY_COLORS[rng:NextInteger(1, #CANOPY_COLORS)]
		canopy.Material = Enum.Material.Grass
		canopy.CanCollide = false
	end
	tree.Parent = parent
end

local function buildMushroom(parent: Instance, base: Vector3, rng: Random, withLight: boolean)
	local scale = rng:NextNumber(0.7, 1.4)
	local stem = newPart(
		parent,
		"MushroomStem",
		Enum.PartType.Cylinder,
		Vector3.new(1.2, 0.5, 0.5) * scale,
		CFrame.new(base + Vector3.new(0, 0.6 * scale, 0)) * VERTICAL
	)
	stem.Color = Color3.fromRGB(240, 235, 220)
	stem.CanCollide = false
	local cap = newPart(
		parent,
		"MushroomCap",
		Enum.PartType.Ball,
		Vector3.one * 1.4 * scale,
		CFrame.new(base + Vector3.new(0, 1.3 * scale, 0))
	)
	local color = MUSHROOM_COLORS[rng:NextInteger(1, #MUSHROOM_COLORS)]
	cap.Color = color
	cap.Material = Enum.Material.Neon
	cap.CanCollide = false
	if withLight then
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 8
		light.Brightness = 1
		light.Parent = cap
	end
end

local function buildCactus(parent: Instance, base: Vector3, rng: Random)
	local cactus = Instance.new("Model")
	cactus.Name = "Cactus"
	local height = rng:NextNumber(5, 9)
	local color = Color3.fromRGB(70, 150, 80)
	local trunk = newPart(
		cactus,
		"Trunk",
		Enum.PartType.Cylinder,
		Vector3.new(height, 1.6, 1.6),
		CFrame.new(base + Vector3.new(0, height / 2, 0)) * VERTICAL
	)
	trunk.Color = color
	trunk.Material = Enum.Material.Grass
	local top =
		newPart(cactus, "Top", Enum.PartType.Ball, Vector3.one * 1.6, CFrame.new(base + Vector3.new(0, height, 0)))
	top.Color = color
	top.Material = Enum.Material.Grass
	for side = -1, 1, 2 do
		if rng:NextNumber() < 0.75 then
			local armHeight = height * rng:NextNumber(0.4, 0.65)
			local arm = newPart(
				cactus,
				"Arm",
				Enum.PartType.Cylinder,
				Vector3.new(2.2, 1.1, 1.1),
				CFrame.new(base + Vector3.new(side * 1.5, armHeight + 0.9, 0)) * VERTICAL
			)
			arm.Color = color
			arm.Material = Enum.Material.Grass
			local elbow = newPart(
				cactus,
				"Elbow",
				Enum.PartType.Cylinder,
				Vector3.new(1.3, 1.1, 1.1),
				CFrame.new(base + Vector3.new(side * 0.95, armHeight, 0))
			)
			elbow.Color = color
			elbow.Material = Enum.Material.Grass
		end
	end
	cactus.Parent = parent
end

local function buildCrystal(parent: Instance, base: Vector3, rng: Random, withLight: boolean)
	local height = rng:NextNumber(1.5, 3.5)
	local crystal = newPart(
		parent,
		"Crystal",
		Enum.PartType.Block,
		Vector3.new(height * 0.35, height, height * 0.35),
		CFrame.new(base + Vector3.new(0, height / 2 - 0.2, 0))
			* CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, math.pi), rng:NextNumber(-0.3, 0.3))
	)
	local color = if rng:NextNumber() < 0.5 then Color3.fromRGB(255, 160, 230) else Color3.fromRGB(150, 230, 255)
	crystal.Color = color
	crystal.Material = Enum.Material.Neon
	crystal.CanCollide = false
	if withLight then
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 8
		light.Parent = crystal
	end
end

local function buildDune(parent: Instance, base: Vector3, rng: Random, color: Color3)
	local width = rng:NextNumber(14, 26)
	local dune = newPart(
		parent,
		"Dune",
		Enum.PartType.Ball,
		Vector3.one * width,
		CFrame.new(base - Vector3.new(0, width * 0.42, 0))
	)
	dune.Color = color:Lerp(Color3.new(1, 1, 1), 0.06)
	dune.Material = Enum.Material.Sand
	dune.CanCollide = true
end

local function buildRock(parent: Instance, base: Vector3, rng: Random, desert: boolean?)
	local size = Vector3.new(rng:NextNumber(2, 4.5), rng:NextNumber(1.2, 2.5), rng:NextNumber(2, 4.5))
	local rock = newPart(
		parent,
		"Rock",
		Enum.PartType.Block,
		size,
		CFrame.new(base + Vector3.new(0, size.Y / 2 - 0.3, 0))
			* CFrame.Angles(0, rng:NextNumber(0, math.pi), rng:NextNumber(-0.2, 0.2))
	)
	rock.Color = if desert then Color3.fromRGB(196, 140, 96) else Color3.fromRGB(120, 122, 128)
	rock.Material = if desert then Enum.Material.Sandstone else Enum.Material.Slate
end

-- ===== Décor industriel (Fonderie abandonnée), en blocs voxel =====
-- Les parts nommées Machine, Chimney et Crate sont des obstacles que les monstres contournent (MonsterService).
local INDUSTRIAL = {
	iron = Color3.fromRGB(58, 61, 68),
	steel = Color3.fromRGB(110, 116, 126),
	rust = Color3.fromRGB(138, 74, 42),
	brick = Color3.fromRGB(140, 66, 48),
	hazard = Color3.fromRGB(230, 180, 40),
	glow = Color3.fromRGB(255, 140, 50),
	wood = Color3.fromRGB(128, 92, 60),
}

local function buildMachine(parent: Instance, base: Vector3, rng: Random)
	local machine = Instance.new("Model")
	machine.Name = "MachineGroup"
	local size = Vector3.new(rng:NextNumber(5, 8), rng:NextNumber(3.5, 5.5), rng:NextNumber(4, 7))
	local turn = CFrame.Angles(0, math.rad(90 * rng:NextInteger(0, 3)), 0)
	local origin = CFrame.new(base) * turn
	local body = newPart(machine, "Machine", Enum.PartType.Block, size, origin * CFrame.new(0, size.Y / 2, 0))
	body.Color = if rng:NextNumber() < 0.5 then INDUSTRIAL.iron else INDUSTRIAL.rust
	body.Material = Enum.Material.Metal
	local band = newPart(
		machine,
		"Hazard",
		Enum.PartType.Block,
		Vector3.new(size.X + 0.1, 0.5, size.Z + 0.1),
		origin * CFrame.new(0, 0.6, 0)
	)
	band.Color = INDUSTRIAL.hazard
	band.Material = Enum.Material.SmoothPlastic
	band.CanCollide = false
	local vent = newPart(
		machine,
		"Vent",
		Enum.PartType.Block,
		Vector3.new(size.X * 0.4, 0.6, 0.15),
		origin * CFrame.new(0, size.Y * 0.6, -size.Z / 2 - 0.05)
	)
	vent.Color = INDUSTRIAL.glow
	vent.Material = Enum.Material.Neon
	vent.CanCollide = false
	-- Tuyaux coudés sur le dessus
	for index = 1, rng:NextInteger(1, 2) do
		local x = (index - 1.5) * size.X * 0.4
		local riser = newPart(
			machine,
			"Pipe",
			Enum.PartType.Block,
			Vector3.new(0.7, 1.6, 0.7),
			origin * CFrame.new(x, size.Y + 0.8, size.Z * 0.2)
		)
		riser.Color = INDUSTRIAL.steel
		riser.Material = Enum.Material.Metal
		riser.CanCollide = false
		local elbow = newPart(
			machine,
			"Pipe",
			Enum.PartType.Block,
			Vector3.new(0.7, 0.7, size.Z * 0.5),
			origin * CFrame.new(x, size.Y + 1.6, 0)
		)
		elbow.Color = INDUSTRIAL.steel
		elbow.Material = Enum.Material.Metal
		elbow.CanCollide = false
	end
	machine.Parent = parent
end

local function buildChimney(parent: Instance, base: Vector3, rng: Random, withSmoke: boolean)
	local chimney = Instance.new("Model")
	chimney.Name = "ChimneyGroup"
	local height = rng:NextNumber(14, 20)
	local plinth = newPart(
		chimney,
		"Machine",
		Enum.PartType.Block,
		Vector3.new(4.5, 2, 4.5),
		CFrame.new(base + Vector3.new(0, 1, 0))
	)
	plinth.Color = INDUSTRIAL.iron
	plinth.Material = Enum.Material.Metal
	local stack = newPart(
		chimney,
		"Chimney",
		Enum.PartType.Block,
		Vector3.new(3, height, 3),
		CFrame.new(base + Vector3.new(0, height / 2 + 1, 0))
	)
	stack.Color = INDUSTRIAL.brick
	stack.Material = Enum.Material.Brick
	local rim = newPart(
		chimney,
		"Rim",
		Enum.PartType.Block,
		Vector3.new(3.6, 0.8, 3.6),
		CFrame.new(base + Vector3.new(0, height + 1, 0))
	)
	rim.Color = INDUSTRIAL.iron
	rim.Material = Enum.Material.Metal
	if withSmoke then
		local smoke = Instance.new("ParticleEmitter") -- coupé en effets réduits (QualityManager)
		smoke.Color = ColorSequence.new(Color3.fromRGB(90, 90, 95), Color3.fromRGB(170, 170, 175))
		smoke.Size = NumberSequence.new(1.5, 5)
		smoke.Transparency = NumberSequence.new(0.35, 1)
		smoke.Lifetime = NumberRange.new(4, 6)
		smoke.Rate = 3
		smoke.Speed = NumberRange.new(3, 5)
		smoke.SpreadAngle = Vector2.new(12, 12)
		smoke.Parent = rim
	end
	chimney.Parent = parent
end

local function buildLamp(parent: Instance, base: Vector3, withLight: boolean)
	local post = newPart(
		parent,
		"LampPost",
		Enum.PartType.Block,
		Vector3.new(0.5, 6, 0.5),
		CFrame.new(base + Vector3.new(0, 3, 0))
	)
	post.Color = INDUSTRIAL.iron
	post.Material = Enum.Material.Metal
	post.CanCollide = false
	local head = newPart(
		parent,
		"LampHead",
		Enum.PartType.Block,
		Vector3.new(1.2, 0.5, 1.2),
		CFrame.new(base + Vector3.new(0, 6.2, 0))
	)
	head.Color = INDUSTRIAL.glow
	head.Material = Enum.Material.Neon
	head.CanCollide = false
	if withLight then
		local light = Instance.new("PointLight")
		light.Color = INDUSTRIAL.glow
		light.Range = 14
		light.Brightness = 1.2
		light.Parent = head
	end
end

local function buildGrate(parent: Instance, base: Vector3)
	local glow = newPart(
		parent,
		"GrateGlow",
		Enum.PartType.Block,
		Vector3.new(2.6, 0.1, 2.6),
		CFrame.new(base + Vector3.new(0, 0.02, 0))
	)
	glow.Color = INDUSTRIAL.glow
	glow.Material = Enum.Material.Neon
	glow.CanCollide = false
	for index = -1, 1 do
		local bar = newPart(
			parent,
			"GrateBar",
			Enum.PartType.Block,
			Vector3.new(2.8, 0.15, 0.3),
			CFrame.new(base + Vector3.new(0, 0.12, index * 0.8))
		)
		bar.Color = INDUSTRIAL.iron
		bar.Material = Enum.Material.Metal
		bar.CanCollide = false
	end
end

local function buildCrate(parent: Instance, base: Vector3, rng: Random)
	local size = rng:NextNumber(2, 3.4)
	local metal = rng:NextNumber() < 0.4
	local crate = newPart(
		parent,
		"Crate",
		Enum.PartType.Block,
		Vector3.one * size,
		CFrame.new(base + Vector3.new(0, size / 2, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
	)
	crate.Color = if metal then INDUSTRIAL.steel else INDUSTRIAL.wood
	crate.Material = if metal then Enum.Material.DiamondPlate else Enum.Material.WoodPlanks
	if rng:NextNumber() < 0.4 then
		local top = size * 0.6
		local stacked = newPart(
			parent,
			"CrateTop",
			Enum.PartType.Block,
			Vector3.one * top,
			CFrame.new(base + Vector3.new(0, size + top / 2, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
		)
		stacked.Color = INDUSTRIAL.wood
		stacked.Material = Enum.Material.WoodPlanks
	end
end

-- Voie ferrée décorative qui traverse la zone d'est en ouest (au sol, non bloquante).
local function buildRails(parent: Instance, zone: ZoneConfig.ZoneDef)
	local length = zone.size.X - 4
	local z = zone.center.Z + zone.size.Y * 0.18
	for side = -1, 1, 2 do
		local rail = newPart(
			parent,
			"Rail",
			Enum.PartType.Block,
			Vector3.new(length, 0.25, 0.3),
			CFrame.new(zone.center.X, zone.center.Y + 0.27, z + side * 1.2)
		)
		rail.Color = INDUSTRIAL.steel
		rail.Material = Enum.Material.Metal
		rail.CanCollide = false
	end
	for x = -length / 2 + 1, length / 2 - 1, 4 do
		local sleeper = newPart(
			parent,
			"Sleeper",
			Enum.PartType.Block,
			Vector3.new(0.8, 0.15, 3.4),
			CFrame.new(zone.center.X + x, zone.center.Y + 0.08, z)
		)
		sleeper.Color = INDUSTRIAL.wood
		sleeper.Material = Enum.Material.Wood
		sleeper.CanCollide = false
	end
end

-- Point au sol aléatoire dans la zone, à distance minSpacing des points déjà pris.
local function randomSpot(
	zone: ZoneConfig.ZoneDef,
	rng: Random,
	taken: { Vector3 },
	minSpacing: number,
	margin: number
): Vector3?
	for _ = 1, 20 do
		local x = zone.center.X + rng:NextNumber(-zone.size.X / 2 + margin, zone.size.X / 2 - margin)
		local z = zone.center.Z + rng:NextNumber(-zone.size.Y / 2 + margin, zone.size.Y / 2 - margin)
		local spot = Vector3.new(x, zone.center.Y, z)
		local free = true
		for _, other in taken do
			if (other - spot).Magnitude < minSpacing then
				free = false
				break
			end
		end
		if free then
			table.insert(taken, spot)
			return spot
		end
	end
	return nil
end

function ZoneBuilder.build(zone: ZoneConfig.ZoneDef): Folder
	local zonesFolder = Workspace:FindFirstChild("Zones")
	if zonesFolder == nil then
		local newFolder = Instance.new("Folder")
		newFolder.Name = "Zones"
		newFolder.Parent = Workspace
		zonesFolder = newFolder
	end
	local folder = Instance.new("Folder")
	folder.Name = zone.id

	local ground = newPart(
		folder,
		"Ground",
		Enum.PartType.Block,
		Vector3.new(zone.size.X, 0.4, zone.size.Y),
		CFrame.new(zone.center - Vector3.new(0, 0.2, 0))
	)
	ground.Color = zone.decor.groundColor
	ground.Material = if zone.decor.style == "Industrial" then Enum.Material.Concrete else Enum.Material.Grass

	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = folder

	local rng = Random.new(zone.decor.seed)
	local taken: { Vector3 } = {}
	local desert = zone.decor.style == "Desert"
	if zone.decor.style == "Industrial" then
		buildRails(decor, zone)
		for index = 1, zone.decor.trees do
			local spot = randomSpot(zone, rng, taken, 14, 6)
			if spot then
				if index % 3 == 0 then
					buildChimney(decor, spot, rng, index % 6 == 0) -- de la fumée sur une cheminée sur deux (mobile)
				else
					buildMachine(decor, spot, rng)
				end
			end
		end
		for index = 1, zone.decor.mushrooms do
			local spot = randomSpot(zone, rng, taken, 6, 3)
			if spot then
				if index % 2 == 0 then
					buildLamp(decor, spot, index % 4 == 0) -- une lumière sur deux lampadaires (mobile)
				else
					buildGrate(decor, spot)
				end
			end
		end
		for _ = 1, zone.decor.rocks do
			local spot = randomSpot(zone, rng, taken, 5, 2)
			if spot then
				buildCrate(decor, spot, rng)
			end
		end
		folder.Parent = zonesFolder
		return folder
	end
	if desert then
		for _ = 1, 6 do
			local spot = randomSpot(zone, rng, taken, 20, 12)
			if spot then
				buildDune(decor, spot, rng, zone.decor.groundColor)
			end
		end
	end
	for _ = 1, zone.decor.trees do
		local spot = randomSpot(zone, rng, taken, 9, 3)
		if spot then
			if desert then
				buildCactus(decor, spot, rng)
			else
				buildTree(decor, spot, rng)
			end
		end
	end
	for index = 1, zone.decor.mushrooms do
		local spot = randomSpot(zone, rng, taken, 3, 2)
		if spot then
			if desert then
				buildCrystal(decor, spot, rng, index % 3 == 0)
			else
				buildMushroom(decor, spot, rng, index % 3 == 0) -- une lumière sur trois (mobile)
			end
		end
	end
	for _ = 1, zone.decor.rocks do
		local spot = randomSpot(zone, rng, taken, 5, 2)
		if spot then
			buildRock(decor, spot, rng, desert)
		end
	end

	folder.Parent = zonesFolder
	return folder
end

return table.freeze(ZoneBuilder)
