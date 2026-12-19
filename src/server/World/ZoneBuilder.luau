--!strict
-- ZoneBuilder : construit le sol et le décor d'une zone (arbres, champignons lumineux, rochers) en Parts.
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

local function buildRock(parent: Instance, base: Vector3, rng: Random)
	local size = Vector3.new(rng:NextNumber(2, 4.5), rng:NextNumber(1.2, 2.5), rng:NextNumber(2, 4.5))
	local rock = newPart(
		parent,
		"Rock",
		Enum.PartType.Block,
		size,
		CFrame.new(base + Vector3.new(0, size.Y / 2 - 0.3, 0))
			* CFrame.Angles(0, rng:NextNumber(0, math.pi), rng:NextNumber(-0.2, 0.2))
	)
	rock.Color = Color3.fromRGB(120, 122, 128)
	rock.Material = Enum.Material.Slate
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
	ground.Material = Enum.Material.Grass

	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = folder

	local rng = Random.new(zone.decor.seed)
	local taken: { Vector3 } = {}
	for _ = 1, zone.decor.trees do
		local spot = randomSpot(zone, rng, taken, 9, 3)
		if spot then
			buildTree(decor, spot, rng)
		end
	end
	for index = 1, zone.decor.mushrooms do
		local spot = randomSpot(zone, rng, taken, 3, 2)
		if spot then
			buildMushroom(decor, spot, rng, index % 3 == 0) -- une lumière sur trois (mobile)
		end
	end
	for _ = 1, zone.decor.rocks do
		local spot = randomSpot(zone, rng, taken, 5, 2)
		if spot then
			buildRock(decor, spot, rng)
		end
	end

	folder.Parent = zonesFolder
	return folder
end

return table.freeze(ZoneBuilder)
