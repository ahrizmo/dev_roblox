--!strict
-- Générateur du hub « Port-Écaille » : une ville bâtie sur le dos d'une tortue géante qui nage dans une mer de nuages.
-- Outil de construction, PAS mappé par Rojo. Lancement (Studio, Edit) : ajouter temporairement ce fichier et
-- build_hub_town.luau dans default.project.json sous ServerStorage (HubTool, HubTown), puis
--   local Hub = require(game.ServerStorage.HubTool:Clone())
--   Hub.saveKit()     -- met de côté les grappins exposés (meshes) et les émetteurs dans ServerStorage.HubKit (une fois)
--   Hub.clearOld()    -- retire l'ancien hub, ses portails, ses boutiques et son terrain
--   Hub.buildTurtle() ; Hub.buildScutes() ; Hub.buildDecks() ; Hub.buildHook() ; Hub.buildClouds()
-- puis les fonctions de build_hub_town.luau (boutiques, portails, vie), et Hub.audit().
-- Copie de l'ancien hub (quartiers) : assets/map-backups/Hub_v1_quarters.rbxm.
--
-- Plan : carapace de centre (0, 60), pavée d'écailles hexagonales (entraxe 48) sur trois niveaux.
--   anneaux 0-1 : place du Premier Grappin (21.8) ; anneau 2 : spawn au sud et 8 boutiques (17) ;
--   anneau 3 : quais, portails, maisons, étangs (12.2). Nageoires -> ponts des mondes, queue -> bases, tête au sud.
-- Les raccords avec les ponts des mondes sont fixes (CONNECT) : ne pas les déplacer sans refaire les ponts.

local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local M = Enum.Material

local Hub = {}

Hub.CENTER = Vector3.new(0, 0, 60)
Hub.SPACING = 48 -- entraxe des écailles
Hub.LEVEL = table.freeze({ low = 12.2, mid = 17, high = 21.8 })
local SHELL_X, SHELL_Z = 215, 190 -- demi-axes de la carapace

Hub.CONNECT = table.freeze({
	EnchantedForest = Vector3.new(275, 12.2, 237.5),
	FrozenMountains = Vector3.new(-275, 12.2, 237.5),
	AncientDesert = Vector3.new(124.6, 12.2, 323.8),
	CursedVolcano = Vector3.new(-124.6, 12.2, 323.8),
	ForgottenDimension = Vector3.new(570, 12.29, -30), -- début du pont du monde
	SkyIslands = Vector3.new(-350, 8.69, 0), -- idem
	Bases = Vector3.new(0, 8.6, -225),
})

local function hex(s: string): Color3
	return Color3.fromHex(s)
end
Hub.hex = hex

-- Pas de matériau Metal (il reflète le ciel, l'or vire au vert) ; pas de Neon clair (blanc avec le Bloom)
local C = {
	skin = hex("3f9c8c"),
	skinLight = hex("67bf9f"),
	skinDark = hex("2c7377"),
	belly = hex("d6c48e"),
	beak = hex("b8924c"),
	mouth = hex("1c3038"),
	shell = hex("7a4a32"),
	shellDark = hex("5a3628"),
	shellLight = hex("a4683c"),
	seam = hex("d07a18"),
	cream = hex("d9c39a"),
	moss = hex("5c9a48"),
	mossLight = hex("74b455"),
	stone = hex("c4a97c"),
	stoneInner = hex("b3966a"),
	stoneDark = hex("86694c"),
	wood = hex("8c5e3a"),
	woodDark = hex("5f3f2a"),
	woodLight = hex("b07d4e"),
	rope = hex("d8b981"),
	gold = hex("f5ad24"),
	goldDark = hex("cf8416"),
	bronze = hex("8a4f26"),
	rune = hex("1280b8"),
	heart = hex("0f9c86"),
	lamp = hex("ffb347"),
	cloud = hex("f3f7fc"),
	cloudShade = hex("d6e2f0"),
	water = hex("3fb6d6"),
}
Hub.C = C

-- Aides -------------------------------------------------------------------------------------------------------

function Hub.part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or M.SmoothPlastic
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
local part = Hub.part

-- Décor sans collision ni requête
function Hub.ghost(p: BasePart): BasePart
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	return p
end
local ghost = Hub.ghost

function Hub.cylinder(
	parent: Instance,
	name: string,
	diameter: number,
	length: number,
	cf: CFrame, -- axe du cylindre = axe Y de ce repère
	color: Color3,
	material: Enum.Material?
): Part
	local p = part(
		parent,
		name,
		Vector3.new(length, diameter, diameter),
		cf * CFrame.Angles(0, 0, math.rad(90)),
		color,
		material
	)
	p.Shape = Enum.PartType.Cylinder
	return p
end
local cylinder = Hub.cylinder

-- Poutre entre deux points (w = largeur, h = hauteur)
function Hub.beam(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	w: number,
	h: number,
	color: Color3,
	material: Enum.Material?
): Part
	return part(parent, name, Vector3.new(w, h, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, material)
end
local beam = Hub.beam

function Hub.model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end
local model = Hub.model

function Hub.tag(instance: Instance, name: string, attributes: { [string]: any }?)
	CollectionService:AddTag(instance, name)
	for key, value in attributes or {} do
		instance:SetAttribute(key, value)
	end
end
local tag = Hub.tag

function Hub.light(p: Instance, color: Color3, range: number, brightness: number): PointLight
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = p
	return l
end

-- Dossier d'une partie du hub, vidé avant reconstruction
function Hub.section(name: string, parentName: string?): Model
	local map: any = Workspace:FindFirstChild("Map")
	local parent = map:FindFirstChild(parentName or "Hub")
	local old = parent:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local m = Instance.new("Model")
	m.Name = name
	return m
end

function Hub.close(m: Model, parentName: string?): string
	local map: any = Workspace:FindFirstChild("Map")
	m.Parent = map:FindFirstChild(parentName or "Hub")
	local parts, lights = 0, 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
			-- Petits décors : leur ombre ne se voit pas, mais elle coûte cher sur mobile
			if math.max(d.Size.X, d.Size.Y, d.Size.Z) < 2.5 then
				d.CastShadow = false
			end
		end
		lights += if d:IsA("Light") then 1 else 0
	end
	task.wait()
	return `{m.Name} : {parts} pièces, {lights} lumières`
end

-- Écailles ----------------------------------------------------------------------------------------------------

-- Centre d'une écaille, en coordonnées axiales (q : vers l'est, r : vers le sud), au niveau y
function Hub.hexAt(q: number, r: number, y: number): Vector3
	local d = Hub.SPACING
	return Vector3.new(Hub.CENTER.X + q * d * math.sqrt(3) / 2, y, Hub.CENTER.Z + (r + q / 2) * d)
end

function Hub.ring(q: number, r: number): number
	return math.max(math.abs(q), math.abs(r), math.abs(q + r))
end

export type Scute = { q: number, r: number, ring: number, y: number, kind: string, center: Vector3 }

-- Toutes les écailles : anneaux 0 à 3, plus une avancée à l'est et à l'ouest (portails)
function Hub.scutes(): { Scute }
	local list: { Scute } = {}
	local function add(q: number, r: number)
		local ring = Hub.ring(q, r)
		local y = if ring <= 1 then Hub.LEVEL.high elseif ring == 2 then Hub.LEVEL.mid else Hub.LEVEL.low
		local center = Hub.hexAt(q, r, y)
		local offset = center - Hub.CENTER
		local kind = "grass"
		if ring <= 1 then
			kind = "plaza"
		elseif ring == 2 then
			kind = if math.abs(offset.X) < 1 or math.abs(offset.Z) < 1 then "avenue" else "shop"
		elseif ring == 4 or (math.abs(offset.X) > 110 and math.abs(offset.Z) < 30) then
			kind = "quay"
		elseif math.abs(offset.X) > 30 and math.abs(offset.X) < 50 and offset.Z < 0 then
			kind = "pond"
		end
		table.insert(list, { q = q, r = r, ring = ring, y = y, kind = kind, center = center })
	end
	for q = -3, 3 do
		for r = -3, 3 do
			if Hub.ring(q, r) <= 3 then
				add(q, r)
			end
		end
	end
	add(4, -2)
	add(-4, 2)
	return list
end

-- Prisme hexagonal : trois pavés tournés de 60° (même couleur, donc aucun scintillement visible)
function Hub.hexPrism(
	parent: Instance,
	name: string,
	center: Vector3, -- centre de la face du dessus
	apothem: number,
	height: number,
	color: Color3,
	material: Enum.Material?
)
	local side = 2 * apothem / math.sqrt(3)
	for i = 0, 2 do
		part(
			parent,
			name,
			Vector3.new(side, height, 2 * apothem),
			CFrame.new(center - Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, math.rad(60 * i), 0),
			color,
			material
		)
	end
end
local hexPrism = Hub.hexPrism

-- Même prisme, orienté ; at = centre de la face du dessus
function Hub.hexBlock(
	parent: Instance,
	name: string,
	at: CFrame,
	apothem: number,
	height: number,
	color: Color3,
	material: Enum.Material?
)
	for i = 0, 2 do
		part(
			parent,
			name,
			Vector3.new(2 * apothem / math.sqrt(3), height, 2 * apothem),
			at * CFrame.Angles(0, math.rad(60 * i), 0) * CFrame.new(0, -height / 2, 0),
			color,
			material
		)
	end
end
local hexBlock = Hub.hexBlock

-- Escalier entre deux niveaux : from = bord haut (au milieu), dir = vers le bas, marches de 0,6 x 1,5
function Hub.stairs(
	parent: Instance,
	from: Vector3,
	dir: Vector3,
	width: number,
	drop: number,
	color: Color3,
	cheeks: boolean?
)
	local m = model(parent, "Stairs")
	local steps = math.round(drop / 0.6)
	local frame = CFrame.lookAt(from, from + dir)
	for i = 1, steps - 1 do
		local h = drop - i * 0.6
		-- La première marche recule d'un demi-stud : elle bouche le joint entre les écailles
		local depth = if i == 1 then 2.3 else 1.5
		local z = (i - 1) * 1.5 + 1.5 - depth / 2
		part(
			m,
			"Step",
			Vector3.new(width, h, depth),
			frame * CFrame.new(0, -i * 0.6 - h / 2, -z),
			if i % 2 == 0 then color else color:Lerp(Color3.new(0, 0, 0), 0.07)
		)
	end
	if cheeks ~= false then
		local run = (steps - 1) * 1.5
		for _, side in { -1, 1 } do
			local x = side * (width / 2 + 0.7)
			local wedge = Instance.new("WedgePart")
			wedge.Name = "Cheek"
			wedge.Size = Vector3.new(1.4, drop, run)
			wedge.CFrame = frame * CFrame.new(x, -drop / 2 + 0.3, -run / 2 - 0.2)
			wedge.Color = C.shellLight
			wedge.Material = M.SmoothPlastic
			wedge.Anchored = true
			wedge.Parent = m
			beam(
				m,
				"Handrail",
				(frame * CFrame.new(x, 0.55, 0.1)).Position,
				(frame * CFrame.new(x, -drop + 0.55, -run - 0.2)).Position,
				1.9,
				0.6,
				C.cream
			)
			-- Grands escaliers : pas de borne en bas, elle cacherait les panneaux du spawn
			for k = 0, if width >= 20 then 0 else 1 do
				local foot = frame * CFrame.new(x, if k == 0 then 0 else -drop, if k == 0 then 0.5 else -run - 0.8)
				part(m, "Newel", Vector3.new(2.2, 2.4, 2.2), foot * CFrame.new(0, 1.2, 0), C.shell)
				part(m, "NewelCap", Vector3.new(2.7, 0.5, 2.7), foot * CFrame.new(0, 2.65, 0), C.cream)
			end
		end
	end
end

-- Volumes voxel -----------------------------------------------------------------------------------------------

-- Remplit une grille d'après fn(x, y, z) -> clé de couleur ou nil, puis fusionne les cases en grands pavés.
-- Les cases entièrement entourées ne sont pas construites (intérieur creux).
local function voxels(
	parent: Instance,
	name: string,
	min: Vector3,
	cell: number,
	count: Vector3,
	fn: (number, number, number) -> string?
)
	local nx, ny, nz = count.X, count.Y, count.Z
	local grid: { string | boolean } = table.create(nx * ny * nz, false)
	local function at(x: number, y: number, z: number): number
		return x + nx * (y + ny * z) + 1
	end
	for z = 0, nz - 1 do
		for y = 0, ny - 1 do
			for x = 0, nx - 1 do
				local key = fn(min.X + (x + 0.5) * cell, min.Y + (y + 0.5) * cell, min.Z + (z + 0.5) * cell)
				grid[at(x, y, z)] = key or false
			end
		end
	end
	local function solid(x: number, y: number, z: number): boolean
		if x < 0 or y < 0 or z < 0 or x >= nx or y >= ny or z >= nz then
			return false
		end
		return grid[at(x, y, z)] ~= false
	end
	local inner: { [number]: boolean } = {}
	for z = 0, nz - 1 do
		for y = 0, ny - 1 do
			for x = 0, nx - 1 do
				if
					solid(x, y, z)
					and solid(x - 1, y, z)
					and solid(x + 1, y, z)
					and solid(x, y - 1, z)
					and solid(x, y + 1, z)
					and solid(x, y, z - 1)
					and solid(x, y, z + 1)
				then
					inner[at(x, y, z)] = true
				end
			end
		end
	end
	local done: { [number]: boolean } = {}
	local function free(x: number, y: number, z: number, key: string): boolean
		if x >= nx or y >= ny or z >= nz then
			return false
		end
		local i = at(x, y, z)
		return not done[i] and (grid[i] == key or inner[i] == true)
	end
	for y = 0, ny - 1 do
		task.wait()
		for z = 0, nz - 1 do
			for x = 0, nx - 1 do
				local i = at(x, y, z)
				local key = grid[i]
				if typeof(key) ~= "string" or done[i] or inner[i] then
					continue
				end
				local x1, z1, y1 = x, z, y
				while free(x1 + 1, y, z, key) do
					x1 += 1
				end
				local function row(zz: number, yy: number): boolean
					for xx = x, x1 do
						if not free(xx, yy, zz, key) then
							return false
						end
					end
					return true
				end
				while row(z1 + 1, y) do
					z1 += 1
				end
				local function layer(yy: number): boolean
					for zz = z, z1 do
						if not row(zz, yy) then
							return false
						end
					end
					return true
				end
				while layer(y1 + 1) do
					y1 += 1
				end
				for yy = y, y1 do
					for zz = z, z1 do
						for xx = x, x1 do
							done[at(xx, yy, zz)] = true
						end
					end
				end
				local size = Vector3.new(x1 - x + 1, y1 - y + 1, z1 - z + 1) * cell
				part(parent, name, size, CFrame.new(min + Vector3.new(x, y, z) * cell + size / 2), (C :: any)[key])
			end
		end
	end
end

local function noise(x: number, y: number, z: number, scale: number): number
	return math.noise(x / scale + 7.3, y / scale + 1.7, z / scale + 4.1)
end

-- Préparation -------------------------------------------------------------------------------------------------

local function stripTags(root: Instance)
	for _, d in { root, table.unpack(root:GetDescendants()) } do
		for _, name in CollectionService:GetTags(d) do
			CollectionService:RemoveTag(d, name)
		end
	end
end

function Hub.saveKit(): string
	if ServerStorage:FindFirstChild("HubKit") then
		return "HubKit existe déjà"
	end
	local kit = Instance.new("Folder")
	kit.Name = "HubKit"
	local function keep(source: Instance, name: string)
		local clone = source:Clone()
		clone.Name = name
		stripTags(clone)
		clone.Parent = kit
	end
	for _, display in CollectionService:GetTagged("GrappleDisplay") do
		local id = display:GetAttribute("DisplayGrapple")
		keep(display, if display.Name == "GiantGrapple" then "Giant" else `Grapple_{id}`)
	end
	for _, panel in CollectionService:GetTagged("LeaderboardPanel") do
		local gui = panel:FindFirstChildWhichIsA("SurfaceGui")
		if gui then
			keep(gui, `Board_{panel:GetAttribute("Stat")}`)
		end
	end
	for _, name in { "UpgradeSparkPoint", "ConfettiZone", "PressCore", "SummonParticles" } do
		local shops: any = (Workspace :: any).Map.Shops
		local source = shops:FindFirstChild(name, true)
		local emitter = source and source:FindFirstChildWhichIsA("ParticleEmitter")
		if emitter then
			keep(emitter, `Emit_{name}`)
		end
	end
	kit.Parent = ServerStorage
	local names = {}
	for _, child in kit:GetChildren() do
		table.insert(names, child.Name)
	end
	return table.concat(names, ", ")
end

function Hub.clearOld(): string
	assert(ServerStorage:FindFirstChild("HubKit"), "Lancer saveKit() d'abord")
	local map: any = (Workspace :: any).Map
	for _, child in map.Hub:GetChildren() do
		child:Destroy()
		task.wait()
	end
	for _, name in { "Portals", "Shops", "Surroundings" } do
		map[name]:ClearAllChildren()
		task.wait()
	end
	-- Terrain de l'ancien hub ; celui des bases commence à z = -212 et celui de la Forêt à x = 380
	for z = -204, 404, 32 do
		Workspace.Terrain:FillBlock(CFrame.new(0, 40, z + 16), Vector3.new(720, 240, 32), M.Air)
		task.wait()
	end
	return "Ancien hub retiré"
end

-- La tortue ---------------------------------------------------------------------------------------------------

type Limb = { points: { Vector3 }, widths: { number }, top: number }

local LIMBS: { [string]: Limb } = {
	FlipperSE = {
		points = {
			Vector3.new(100, 0, 122),
			Vector3.new(200, 0, 190),
			Vector3.new(268, 0, 240),
			Vector3.new(318, 0, 318),
		},
		widths = { 36, 40, 34, 8 },
		top = 11.4,
	},
	FlipperNE = {
		points = {
			-- Patte arrière : elle s'arque, puis sa pointe est rejetée vers la queue, comme en pleine nage
			Vector3.new(100, 0, -6),
			Vector3.new(196, 0, 10),
			Vector3.new(280, 0, 20),
			Vector3.new(350, 0, -4),
			Vector3.new(408, 0, -66),
		},
		widths = { 32, 36, 35, 27, 7 },
		top = 7.8,
	},
}

local function limbAt(limb: Limb, x: number, z: number): (number, number)
	local best, width = math.huge, 1
	for i = 1, #limb.points - 1 do
		local a, b = limb.points[i], limb.points[i + 1]
		local ab = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		local ap = Vector3.new(x - a.X, 0, z - a.Z)
		local t = math.clamp(ap:Dot(ab) / ab:Dot(ab), 0, 1)
		local w = limb.widths[i] + (limb.widths[i + 1] - limb.widths[i]) * t
		local ratio = (ap - ab * t).Magnitude / w
		if ratio < best then
			best, width = ratio, w
		end
	end
	return best, width
end

local function buildLimb(parent: Instance, name: string, limb: Limb, mirror: number)
	local m = model(parent, name)
	local cell = 8
	local min = Vector3.new(math.huge, 0, math.huge)
	local max = -min
	for i, p in limb.points do
		local w = limb.widths[i] + cell
		min = Vector3.new(math.min(min.X, p.X - w), 0, math.min(min.Z, p.Z - w))
		max = Vector3.new(math.max(max.X, p.X + w), 0, math.max(max.Z, p.Z + w))
	end
	local count = Vector3.new(math.ceil((max.X - min.X) / cell), 3, math.ceil((max.Z - min.Z) / cell))
	local x0 = if mirror > 0 then min.X else -(min.X + count.X * cell)
	voxels(
		m,
		"Flipper",
		-- Décalage de 0,09 : jamais de face confondue avec la grille du corps
		Vector3.new(x0 + 0.09, limb.top - 3 * cell + 0.09, min.Z + 0.09),
		cell,
		count,
		function(x: number, y: number, z: number): string?
			local ratio = limbAt(limb, x * mirror, z)
			if ratio >= 1 or limb.top - y > 5 + 20 * (1 - ratio * ratio) then
				return nil
			end
			if ratio > 0.8 then
				return "skinLight"
			end
			return if noise(x, 0, z, 34) > 0.22 then "skinLight" elseif y < limb.top - cell then "skinDark" else "skin"
		end
	)
end

-- Balane collée à une surface ; at = pied, axe Y vers l'extérieur
local function barnacle(parent: Instance, at: CFrame, size: number)
	for i, o in { Vector3.new(0, 1, 0), Vector3.new(0.8, 0.7, 0.3), Vector3.new(-0.3, 0.6, 0.85) } do
		local d = size * o.Y
		local foot = at * CFrame.new(o.X * size, 0, o.Z * size)
		ghost(cylinder(parent, "Barnacle", d, d * 0.7, foot * CFrame.new(0, d * 0.3, 0), hex("b3a98f")))
		if i < 3 then
			ghost(cylinder(parent, "BarnacleHole", d * 0.45, 0.3, foot * CFrame.new(0, d * 0.62, 0), hex("4a4238")))
		end
	end
end

-- Écailles sur le dessus des pattes : grandes de part et d'autre de l'axe, petites vers les bords, et balanes
local function dressLimb(parent: Instance, name: string, limb: Limb, mirror: number, rng: Random)
	local m = model(parent, `{name}Scales`)
	local y = limb.top + 0.09
	local walked = 0
	for i = 1, #limb.points - 1 do
		local a, b = limb.points[i], limb.points[i + 1]
		local along = (b - a).Unit
		local across = Vector3.new(-along.Z, 0, along.X)
		local length = (b - a).Magnitude
		for d = 6, length - 4, 14.5 do
			walked += 1
			local w = limb.widths[i] + (limb.widths[i + 1] - limb.widths[i]) * d / length
			for _, side in { -1, 1 } do
				for rank, reach in { 0.4, 0.73 } do
					local p = a + along * (d + (rank - 1) * 7) + across * (side * reach * w)
					local size = w * (if rank == 1 then 0.17 else 0.12) * rng:NextNumber(0.85, 1.1)
					local world = Vector3.new(p.X * mirror, y, p.Z)
					if
						limbAt(limb, p.X, p.Z) > 0.84
						or Hub.shellRatio(p.X, p.Z) < 1.1
						or Hub.pathDistance(world) < size + 10
						or size < 1.4
					then
						continue
					end
					local at = CFrame.lookAt(world, world + Vector3.new(along.X * mirror, 0, along.Z))
					if rank == 1 then
						hexBlock(
							m,
							"Scale",
							at * CFrame.new(0, 0.5, 0),
							size,
							1,
							if walked % 2 == 0 then C.skinDark else hex("4fae98")
						)
						hexBlock(m, "ScaleCore", at * CFrame.new(0, 0.75, 0), size * 0.55, 1, C.skinLight)
					else
						cylinder(m, "Spot", size * 2, 1, at * CFrame.new(0, -0.1, 0), C.skinDark)
					end
					if walked % 4 == 1 and rank == 2 then
						barnacle(m, at * CFrame.new(size + 2, 0, 2), rng:NextNumber(1.8, 2.8))
					end
				end
			end
		end
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CastShadow = false
		end
	end
end

local function superellipse(x: number, y: number, z: number, power: number): number
	return math.abs(x) ^ power + math.abs(y) ^ power + math.abs(z) ^ power
end

local function coral(parent: Instance, foot: Vector3, size: number, color: Color3)
	local at = CFrame.new(foot) * CFrame.Angles(0, foot.X, 0) * CFrame.new(0, -0.2, 0)
	for _, b in { { 0, 2.6, 0, 0 }, { 1.1, 3.4, 0.2, -0.35 }, { -1, 2.8, -0.3, 0.4 }, { 0.2, 2.2, 1, 0.15 } } do
		local h = b[2] * size
		local stem = at * CFrame.new(b[1] * size, 0, b[3] * size) * CFrame.Angles(b[4] * 0.6, 0, b[4])
		ghost(part(parent, "Coral", Vector3.new(0.8 * size, h, 0.8 * size), stem * CFrame.new(0, h / 2, 0), color))
		ghost(
			part(
				parent,
				"CoralTip",
				Vector3.one * 1.15 * size,
				stem * CFrame.new(0, h, 0),
				color:Lerp(Color3.new(1, 1, 1), 0.25)
			)
		)
	end
end

local HEAD_MIN, HEAD_CELL, HEAD_COUNT = Vector3.new(-49.93, -27.09, 215.07), 5, Vector3.new(20, 13, 42)
local EYE = Vector3.new(45, 18, 352)

local function buildHead(parent: Instance)
	local m = model(parent, "Head")
	local function headKey(x: number, y: number, z: number): string?
		local skull = superellipse(x / 46, (y - 14) / 31, (z - 338) / 52, 4) < 1
		local snout = superellipse(x / 31, (y - 8) / 21, (z - 385) / 36, 3.2) < 1
		local neckTop = 8 + math.clamp((z - 228) / 70, 0, 1) * 28
		local neck = z < 320 and superellipse(x / 31, (y - (neckTop - 24)) / 24, 0, 3) < 1
		if not (skull or snout or neck) then
			return nil
		end
		if z > 356 and y > -3 and y < 2 then
			return "mouth"
		elseif z > 398 then
			return "beak"
		elseif y > 33 and noise(x, 0, z, 22) > -0.5 then
			return "moss"
		elseif y < -8 then
			return "belly"
		end
		return if noise(x, y, z, 21) > 0.2 then "skinLight" else "skin"
	end
	voxels(m, "Head", HEAD_MIN, HEAD_CELL, HEAD_COUNT, headKey)
	-- Surface de la tête : première case pleine en venant de l'extérieur (nil s'il n'y en a pas)
	local function center(value: number, min: number): number
		return min + (math.floor((value - min) / HEAD_CELL) + 0.5) * HEAD_CELL
	end
	local function sideX(side: number, y: number, z: number): number?
		for k = 0, HEAD_COUNT.X - 1 do
			local cell = if side > 0 then HEAD_COUNT.X - 1 - k else k
			local x = HEAD_MIN.X + (cell + 0.5) * HEAD_CELL
			if headKey(x, center(y, HEAD_MIN.Y), center(z, HEAD_MIN.Z)) then
				return x + side * HEAD_CELL / 2
			end
		end
		return nil
	end
	local function bottomY(x: number, z: number): number?
		for k = 0, HEAD_COUNT.Y - 1 do
			local y = HEAD_MIN.Y + (k + 0.5) * HEAD_CELL
			if headKey(center(x, HEAD_MIN.X), y, center(z, HEAD_MIN.Z)) then
				return y - HEAD_CELL / 2
			end
		end
		return nil
	end
	local rng = Random.new(12)
	local detail = model(m, "Detail")
	-- Écailles des joues et du cou, crème autour de l'œil ; jamais à cheval sur deux gradins
	for _, side in { -1, 1 } do
		for row = 0, 3 do
			for k = 0, 14 do
				local y, z = 25 - row * 9.4, 236 + k * 10.8 + (row % 2) * 5.4
				local fromEye = Vector2.new(y - EYE.Y, z - EYE.Z).Magnitude
				if fromEye < 20.5 or (z > 350 and y < 8) or z > 394 then
					continue
				end
				local x = sideX(side, y, z)
				local flat = x ~= nil
				for _, o in { Vector2.new(3.6, 0), Vector2.new(-3.6, 0), Vector2.new(0, 3.6), Vector2.new(0, -3.6) } do
					flat = flat and sideX(side, y + o.X, z + o.Y) == x
				end
				if x and flat then
					local tone = if fromEye < 33
						then hex("b9ad74")
						elseif noise(z, y, side * 9, 13) > 0.05 then C.skinLight
						else C.skinDark
					hexBlock(
						detail,
						"Scale",
						CFrame.new(x + side * 0.55, y, z) * CFrame.Angles(0, 0, side * math.rad(-90)),
						4.4 - (k % 3) * 0.35,
						1.2,
						tone
					)
				end
			end
		end
		-- Taches de rousseur entre l'œil et le bec
		for iy = 7, 10 do
			for iz = 30, 35 do
				local y, z = HEAD_MIN.Y + (iy + 0.5) * HEAD_CELL, HEAD_MIN.Z + (iz + 0.5) * HEAD_CELL
				local x = sideX(side, y, z)
				if x and (iy + iz) % 2 == 0 and Vector2.new(y - EYE.Y, z - EYE.Z).Magnitude > 20 then
					hexBlock(
						detail,
						"Freckle",
						CFrame.new(x + side * 0.3, y, z) * CFrame.Angles(0, 0, side * math.rad(-90)),
						1.9,
						0.8,
						if iy % 2 == 0 then hex("b9ad74") else C.skinDark
					)
				end
			end
		end
		-- Plis du cou
		for _, z in { 233, 247.2, 262 } do
			local x = sideX(side, 2, z)
			if x then
				part(detail, "NeckFold", Vector3.new(1.4, 15, 1.8), CFrame.new(x + side * 0.4, -3, z), C.skinDark)
			end
		end
		-- Sourire : la commissure remonte en gradins
		for i = 0, 2 do
			local y, z = 5.4 + i * 3.4, 354.5 - i * 3.6
			local x = sideX(side, 5, 354)
			if x then
				part(detail, "Smile", Vector3.new(1, 3.6, 4.2), CFrame.new(x + side * 0.35, y, z), C.mouth)
			end
		end
		for _, spot in { { 9, 300, 2.6 }, { -4, 318, 3.4 }, { 22, 283, 2.2 }, { -6, 276, 2 } } do
			local z = spot[2] + side * 5
			local x = sideX(side, spot[1], z)
			if x then
				barnacle(detail, CFrame.new(x, spot[1], z) * CFrame.Angles(0, 0, side * math.rad(-90)), spot[3])
			end
		end
		-- Mousse qui déborde du crâne, courte au-dessus de l'œil
		for z = 296, 388, 4 do
			local x = sideX(side, 35, z)
			if x and math.abs(z - EYE.Z) > 17 then
				local h = rng:NextNumber(3, 9.5)
				local vine = ghost(
					part(
						detail,
						"MossFringe",
						Vector3.new(0.8, h, rng:NextNumber(2.2, 3.8)),
						CFrame.new(x + side * 0.35, 38.05 - h / 2, z),
						if z % 8 == 0 then C.moss else C.mossLight
					)
				)
				vine.CastShadow = false
			end
		end
	end
	-- Bec : arête, crochet au milieu, lèvre sombre
	local beakDark = hex("85632f")
	for z = HEAD_MIN.Z + 32.5 * HEAD_CELL, 420, HEAD_CELL do
		-- L'arête suit les gradins du museau
		for k = HEAD_COUNT.Y - 1, 0, -1 do
			local y = HEAD_MIN.Y + (k + 0.5) * HEAD_CELL
			if headKey(center(0, HEAD_MIN.X), y, z) then
				if y < 33 then
					part(detail, "BeakRidge", Vector3.new(8, 3, 5.4), CFrame.new(0, y + 2.4, z), beakDark)
				end
				break
			end
		end
	end
	part(detail, "BeakHook", Vector3.new(20, 9, 5), CFrame.new(0, 4.6, 420.6), beakDark)
	part(detail, "BeakHook", Vector3.new(13, 6, 4.6), CFrame.new(0, -1.6, 420.4), beakDark)
	part(detail, "BeakTip", Vector3.new(7, 4, 4), CFrame.new(0, -5.6, 420.3), beakDark:Lerp(Color3.new(), 0.2))
	-- Barbe d'algues sous le menton, bercée par le vent
	local beard = model(m, "Beard")
	for i = -4, 4 do
		for row = 0, 1 do
			local x, z = i * 4.6 + row * 2, 402 - row * 9
			local y = bottomY(x, z)
			if y then
				local h = 15 - math.abs(i) * 2.2 + rng:NextNumber(-1.5, 2) - row * 3
				ghost(
					part(
						beard,
						"Algae",
						Vector3.new(2.6, h, 1.4),
						CFrame.new(x, y - h / 2 + 0.6, z),
						if (i + row) % 2 == 0 then hex("3f7f4a") else hex("5f9f58")
					)
				)
			end
		end
	end
	beard.WorldPivot = CFrame.new(0, -12, 398)
	tag(beard, "DecorSway", { SwayAngle = 3, SwaySpeed = 0.16 })
	coral(detail, Vector3.new(35, 37.9, 372), 1.7, hex("d8658a"))
	coral(detail, Vector3.new(-36, 37.9, 366), 2, hex("e08a4a"))
	coral(detail, Vector3.new(37, 37.9, 312), 1.5, hex("b878d0"))
	coral(detail, Vector3.new(-38, 37.9, 340), 1.2, hex("d8658a"))
	-- Yeux : le regard et les paupières sont animés par HubDecorController (tag TitanEye)
	for _, side in { -1, 1 } do
		local eye = model(m, if side > 0 then "EyeEast" else "EyeWest")
		-- Repère : LookVector = vers l'extérieur de la tête
		local frame = CFrame.lookAt(Vector3.new(side * 45, 18, 352), Vector3.new(side * 60, 18, 352))
		local function disc(name: string, d: number, depth: number, color: Color3, material: Enum.Material?): Part
			return cylinder(
				eye,
				name,
				d,
				depth,
				frame * CFrame.new(0, 0, -depth / 2) * CFrame.Angles(math.rad(90), 0, 0),
				color,
				material
			)
		end
		disc("Socket", 27, 1, C.skinDark)
		disc("White", 23, 1.6, hex("f3e3b5"))
		disc("IrisRing", 20, 1.8, hex("8a4a12"))
		ghost(disc("Iris", 18, 2, hex("e08a10"), M.Neon))
		-- Écailles de paupière autour de l'œil, sauf sous l'arcade
		for i = 0, 11 do
			local a = math.rad(30 * i)
			if math.cos(a) < 0.6 then
				part(
					eye,
					"LidScale",
					Vector3.new(6.6, 3.4, 2.6),
					frame * CFrame.Angles(0, 0, a) * CFrame.new(0, 15, -0.5),
					if i % 2 == 0 then C.skinDark else hex("4fae98")
				)
			end
		end
		ghost(part(eye, "Pupil", Vector3.new(8, 13, 2.4), frame * CFrame.new(0, 0, -1.2), hex("16181f")))
		ghost(part(eye, "Glint", Vector3.new(3, 3, 0.6), frame * CFrame.new(-3.5, 4, -2.6), hex("ffffff")))
		-- Paupière : presque ouverte au repos, elle descend quand la tortue cligne
		ghost(part(eye, "Lid", Vector3.new(25, 6, 3), frame * CFrame.new(0, 10, -1.6), C.skinLight))
		part(
			eye,
			"Brow",
			Vector3.new(30, 4, 5),
			frame * CFrame.new(0, 15, -1.5) * CFrame.Angles(0, 0, side * -0.13),
			C.skinDark
		)
		eye.WorldPivot = frame
		tag(eye, "TitanEye", { PupilRange = 4, LidHeight = 25 })
	end
	-- Naseaux : souffle lent
	for _, side in { -1, 1 } do
		local nostril = part(m, "Nostril", Vector3.new(5, 3.4, 1), CFrame.new(side * 7.5, 16, 419.95), C.mouth)
		local breath = Instance.new("ParticleEmitter")
		breath.Name = "Breath"
		breath.Texture = "rbxasset://textures/particles/smoke_main.dds"
		breath.Color = ColorSequence.new(hex("e8f4ff"))
		breath.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.75),
			NumberSequenceKeypoint.new(1, 1),
		})
		breath.Size = NumberSequence.new(3, 14)
		breath.Lifetime = NumberRange.new(4, 6)
		breath.Speed = NumberRange.new(7, 10)
		breath.Rate = 3
		breath.EmissionDirection = Enum.NormalId.Back
		breath.Parent = nostril
	end
	-- Belvédère du crâne : bancs, longue-vue, fanion
	local top = 38
	local look = model(m, "SkullLookout")
	for _, side in { -1, 1 } do
		local seat = Instance.new("Seat")
		seat.Name = "Bench"
		seat.Size = Vector3.new(5, 0.4, 1.8)
		seat.CFrame = CFrame.new(side * 14, top + 1.6, 342) * CFrame.Angles(0, side * math.rad(-90), 0)
		seat.Color = C.woodLight
		seat.Anchored = true
		seat.TopSurface = Enum.SurfaceType.Smooth
		seat.Parent = look
		part(look, "BenchLeg", Vector3.new(1.4, 1.4, 4), CFrame.new(side * 14, top + 0.7, 342), C.woodDark)
	end
	-- Pont d'observation : rose des vents et garde-corps vers l'horizon
	local deck = CFrame.new(0, top, 363)
	hexBlock(look, "LookoutRim", deck * CFrame.new(0, 0.3, 0), 12, 1, C.woodDark)
	hexBlock(look, "LookoutDeck", deck * CFrame.new(0, 0.4, 0), 11.2, 1, C.woodLight)
	for i = 0, 7 do
		local long = i % 2 == 0
		part(
			look,
			"Compass",
			Vector3.new(1.1, 0.2, if long then 7 else 4),
			deck * CFrame.Angles(0, math.rad(45 * i), 0) * CFrame.new(0, 0.42, if long then -4.6 else -3),
			if long then C.goldDark else C.bronze
		).CastShadow =
			false
	end
	for i = 2, 4 do
		local at = deck * CFrame.Angles(0, math.rad(60 * i), 0)
		part(look, "Rail", Vector3.new(13, 0.6, 0.7), at * CFrame.new(0, 3.2, -11.2), C.wood)
		part(look, "Rail", Vector3.new(13, 0.4, 0.5), at * CFrame.new(0, 1.8, -11.2), C.wood)
		part(
			look,
			"RailPost",
			Vector3.new(1.2, 4, 1.2),
			at * CFrame.Angles(0, math.rad(30), 0) * CFrame.new(0, 2, -12.9),
			C.woodDark
		)
	end
	part(
		look,
		"RailPost",
		Vector3.new(1.2, 4, 1.2),
		deck * CFrame.Angles(0, math.rad(90), 0) * CFrame.new(0, 2, -12.9),
		C.woodDark
	)
	for i = 0, 5 do
		cylinder(look, "SteppingStone", 3.4, 0.3, CFrame.new((i % 2) * 1.8 - 0.9, top + 0.02, 298 + i * 8.6), C.stone)
	end
	part(look, "ScopeStand", Vector3.new(1, 3.6, 1), CFrame.new(0, top + 1.8, 364), C.woodDark)
	cylinder(look, "Scope", 1.4, 5, CFrame.new(0, top + 4.2, 365) * CFrame.Angles(math.rad(80), 0, 0), C.gold)
	part(look, "FlagPole", Vector3.new(0.8, 18, 0.8), CFrame.new(0, top + 9, 352), C.woodDark)
	local flag = model(look, "Flag")
	local cloth = ghost(part(flag, "Cloth", Vector3.new(0.3, 5, 9), CFrame.new(0, top + 15, 357), hex("d8483a")))
	flag.WorldPivot = CFrame.new(0, top + 15, 352.4)
	tag(flag, "DecorSway", { SwayAngle = 7, SwaySpeed = 0.35 })
	cloth.CastShadow = false
end

-- Distance horizontale d'un point à un segment
local function segmentDistance(p: Vector3, a: Vector3, b: Vector3): number
	local flat = Vector3.new(1, 0, 1)
	local ab, ap = (b - a) * flat, (p - a) * flat
	local t = math.clamp(ap:Dot(ab) / ab:Dot(ab), 0, 1)
	return (ap - ab * t).Magnitude
end

-- 0 au centre de la carapace, 1 à son bord
function Hub.shellRatio(x: number, z: number): number
	return math.sqrt((x / SHELL_X) ^ 2 + ((z - Hub.CENTER.Z) / SHELL_Z) ^ 2)
end

-- Pontons : de l'écaille de départ au raccord. via = points de contrôle d'une courbe : les pontons des pattes
-- arrière suivent la patte et arrivent dans l'axe du pont de leur monde (aucune cassure)
type Deck = { name: string, from: Vector3, to: string, start: number, via: { Vector3 }? }
Hub.DECKS = {
	{ name = "Pier_Forest", from = Vector3.new(124.7, 12.2, 132), to = "EnchantedForest", start = 24 },
	{ name = "Pier_Frozen", from = Vector3.new(-124.7, 12.2, 132), to = "FrozenMountains", start = 24 },
	{ name = "Pier_Desert", from = Vector3.new(41.6, 12.2, 180), to = "AncientDesert", start = 24.5 },
	{ name = "Pier_Volcano", from = Vector3.new(-41.6, 12.2, 180), to = "CursedVolcano", start = 24.5 },
	{
		name = "Pier_Dimension",
		from = Vector3.new(124.7, 12.2, -12),
		to = "ForgottenDimension",
		start = 27.6,
		via = { Vector3.new(262, 0, 20), Vector3.new(440, 0, 45) },
	},
	{
		name = "Pier_Sky",
		from = Vector3.new(-124.7, 12.2, -12),
		to = "SkyIslands",
		start = 27.6,
		via = { Vector3.new(-215, 0, 12), Vector3.new(-292, 0, 40.6) },
	},
	{ name = "TailWalk", from = Vector3.new(0, 12.2, -84), to = "Bases", start = 24 },
} :: { Deck }

local DECK_LOW = 8.6 -- hauteur des pontons sur les pattes arrière et la queue
local DECK_MOSS = 10.6 -- au-dessus de la mousse de la carapace (10,4), avant de descendre sur la patte
local FLIPPER_END = 0.5 -- part de la courbe à plat (sur la patte) avant de monter vers un raccord plus haut

-- Tracé d'un ponton : début (bord de l'écaille), direction de départ, points du tablier (2 si droit)
local function deckPath(deck: Deck): (Vector3, Vector3, { Vector3 })
	local target: Vector3 = (Hub.CONNECT :: any)[deck.to]
	local flat = Vector3.new(1, 0, 1)
	local first = if deck.via then deck.via[1] else target
	local dir = ((first - deck.from) * flat).Unit
	local edge = deck.from + dir * deck.start
	local low = if deck.via then DECK_LOW else target.Y
	local lowered = deck.from.Y - low > 1
	local top = if lowered then DECK_MOSS else low
	local drop = deck.from.Y - top
	local a = edge
	if drop > 1 then
		a += dir * (math.round(drop / 0.6) - 1) * 1.5
	end
	a = Vector3.new(a.X, top, a.Z)
	if not lowered then
		return edge, dir, { a, target }
	end
	local b = if deck.via then deck.via[1] else a:Lerp(target, 1 / 3)
	local c = if deck.via then deck.via[2] else a:Lerp(target, 2 / 3)
	local points = {}
	local count = math.ceil((target - a).Magnitude / 7)
	for i = 0, count do
		local t = i / count
		local u = 1 - t
		local p = a * u ^ 3 + b * (3 * u * u * t) + c * (3 * u * t * t) + target * t ^ 3
		local climb = math.clamp((t - FLIPPER_END) / (1 - FLIPPER_END), 0, 1)
		climb = climb * climb * (3 - 2 * climb)
		-- 10,6 sur la carapace, puis pente douce une fois son bord passé
		local onShell = math.clamp((1.13 - Hub.shellRatio(p.X, p.Z)) / 0.13, 0, 1)
		table.insert(points, Vector3.new(p.X, low + (target.Y - low) * climb + (top - low) * onShell, p.Z))
	end
	return edge, dir, points
end

-- Distance au passage le plus proche (pontons, cou) : rien ne doit y être posé
function Hub.pathDistance(p: Vector3): number
	local best = segmentDistance(p, Vector3.new(0, 0, 200), Vector3.new(0, 0, 300))
	for _, deck in Hub.DECKS do
		local _, _, points = deckPath(deck)
		best = math.min(best, segmentDistance(p, deck.from, points[1]))
		for i = 1, #points - 1 do
			best = math.min(best, segmentDistance(p, points[i], points[i + 1]))
		end
	end
	return best
end

function Hub.buildTurtle(): { string }
	local turtle = Hub.section("Turtle")
	local body = model(turtle, "Body")
	voxels(
		body,
		"Body",
		Vector3.new(-224.11, -61.67, -136.11),
		8,
		Vector3.new(56, 9, 49),
		function(x: number, y: number, z: number): string?
			local r = Hub.shellRatio(x, z)
			if r >= 0.98 then
				return nil
			end
			local bottom = -8 - 44 * math.sqrt(1 - r * r)
			if y < bottom then
				return nil
			end
			if y > 2.4 then
				-- La mousse s'arrête avant les écailles du bord, sinon ses coins les percent
				if r >= 0.935 then
					return nil
				end
				return if noise(x, 0, z, 30) > 0.15 then "mossLight" else "moss"
			end
			return if y < bottom + 12 then "belly" else "shellDark"
		end
	)
	-- Bord de la carapace : une couronne continue de grandes écailles, puis un second rang plus sombre dessous
	local rim = model(turtle, "Rim")
	local plates = 44
	local function edge(t: number, ratio: number, y: number): Vector3
		return Vector3.new(SHELL_X * ratio * math.cos(t), y, Hub.CENTER.Z + SHELL_Z * ratio * math.sin(t))
	end
	for i = 0, plates - 1 do
		local t0, t1 = i / plates * 2 * math.pi, (i + 1) / plates * 2 * math.pi
		local t = (t0 + t1) / 2
		local middle = edge(t, 1, 0)
		-- Une patte sort à cet endroit : rien à border
		local limbRatio = math.huge
		for _, limb in LIMBS do
			limbRatio = math.min(limbRatio, (limbAt(limb, math.abs(middle.X), middle.Z)))
		end
		if limbRatio < 0.86 then
			continue
		end
		local under = Hub.pathDistance(middle) < 26
		local sink = if under then 3.6 else 0
		local lift = if i % 2 == 0 then 0.35 else 0 -- une écaille sur deux passe par-dessus ses voisines
		local a, b = edge(t, 0.94, 9.3 - sink + lift), edge(t, 1.075, 1.6 - sink + lift)
		local width = (edge(t0, 1.075, 0) - edge(t1, 1.075, 0)).Magnitude
		local frame = CFrame.lookAt((a + b) / 2, b)
		local length = (b - a).Magnitude
		local color = if i % 2 == 0 then C.shellLight else C.shell
		part(rim, "Plate", Vector3.new(width + 0.4, 4, length), frame, color)
		part(
			rim,
			"PlateRidge",
			Vector3.new(width * 0.66, 1, length * 0.62),
			frame * CFrame.new(0, 2.2, 0.6),
			color:Lerp(C.gold, 0.22)
		)
		part(
			rim,
			"PlateCore",
			Vector3.new(width * 0.34, 0.8, length * 0.3),
			frame * CFrame.new(0, 2.9, 0.6),
			color:Lerp(C.gold, 0.42)
		)
		local c, d = edge(t, 1.05, 0.5 - sink), edge(t, 1.09, -15 - sink)
		local lower = CFrame.lookAt((c + d) / 2, d)
		part(rim, "LowerPlate", Vector3.new(width * 0.94, 4, (d - c).Magnitude), lower, C.shellDark)
		if not under then
			beam(rim, "RimTrim", edge(t0, 0.937, 11.1), edge(t1, 0.937, 11.1), 1.8, 1.1, C.goldDark)
		end
	end
	local out = {}
	for name, limb in LIMBS do
		buildLimb(turtle, name, limb, 1)
		buildLimb(turtle, (string.gsub(name, "E$", "W")), limb, -1)
		dressLimb(turtle, name, limb, 1, Random.new(3))
		dressLimb(turtle, (string.gsub(name, "E$", "W")), limb, -1, Random.new(5))
	end
	buildHead(turtle)
	-- Queue, sous le chemin des bases
	local tail = model(turtle, "Tail")
	for i = 0, 6 do
		local w = 44 - i * 5
		local h = 18 - i * 1.6
		part(
			tail,
			"TailSegment",
			Vector3.new(w, h, 14),
			CFrame.new(0, 7.8 - h / 2, -124 - i * 14),
			if i % 2 == 0 then C.skin else C.skinLight
		)
		-- Écailles de flanc et épines, hors du chemin des bases
		for _, side in { -1, 1 } do
			local at = CFrame.new(side * w / 2, 6.6, -124 - i * 14) * CFrame.Angles(0, 0, side * math.rad(-28))
			part(tail, "TailScute", Vector3.new(8, 3, 11.6), at, if i % 2 == 0 then C.shell else C.shellLight)
			part(tail, "TailScuteCore", Vector3.new(4.4, 0.8, 6.4), at * CFrame.new(0, 1.7, 0), C.goldDark)
			part(
				tail,
				"TailSpine",
				Vector3.new(5, 1.8, 3),
				at * CFrame.new(side * 5.4, 0.2, 0) * CFrame.Angles(0, 0, side * math.rad(18)),
				C.cream
			)
		end
	end
	table.insert(out, Hub.close(turtle))
	return out
end

-- Pavage ------------------------------------------------------------------------------------------------------

type Cap = { top: string, inner: string, tiles: { string }? }
local CAPS: { [string]: Cap } = {
	plaza = { top = "7d6246", inner = "7d6246", tiles = { "1b7069", "9d7c52", "8a6b45", "94734b" } },
	avenue = { top = "7d6246", inner = "8a6c4c", tiles = { "b5792c", "a98659", "967550", "9f7d54" } },
	shop = { top = "5f9c42", inner = "a98a60" },
	quay = { top = "6b4c34", inner = "7a583c", tiles = { "8a4f26", "a67c52", "93693f", "9c7248" } },
	grass = { top = "5f9c42", inner = "6dab4c" },
	pond = { top = "86694c", inner = "2f9fc4" },
}

-- Petites écailles sur une grande : 19 tuiles, plus claires ou plus sombres selon leur rang
local function shellTiles(parent: Instance, s: Scute, tones: { string })
	local pitch = 9.4
	for q = -2, 2 do
		for r = -2, 2 do
			local ring = Hub.ring(q, r)
			if ring > 2 then
				continue
			end
			local offset = Vector3.new(q * pitch * math.sqrt(3) / 2, 0, (r + q / 2) * pitch)
			local turned = CFrame.Angles(0, math.rad(30), 0)
			local tone = if ring == 0 then tones[1] elseif ring == 1 then tones[2] else tones[3 + (q - r) % 2]
			-- 0,05 d'écart entre deux rangs : jamais de faces confondues
			local top = s.center + Vector3.yAxis * (0.12 + ring * 0.05)
			hexBlock(parent, "Tile", turned + top + turned * offset, pitch / 2 - 0.18, 0.4, hex(tone))
		end
	end
end

-- Lierre et bacs fleuris le long des bords surélevés, de part et d'autre des escaliers
local function dressEdge(parent: Instance, a: Scute, dir: Vector3, drop: number, planters: boolean, rng: Random)
	local frame = CFrame.lookAt(a.center, a.center + dir)
	for _, side in { -1, 1 } do
		for k = 0, 3 do
			local h = rng:NextNumber(0.9, drop - 0.9)
			ghost(
				part(
					parent,
					"Ivy",
					Vector3.new(0.8, h, 0.5),
					frame * CFrame.new(side * (10.2 + k * 0.85), -0.95 - h / 2, -23.2 - (k % 2) * 0.12),
					if k % 2 == 0 then hex("3f8a4a") else hex("5aa850")
				)
			).CastShadow =
				false
		end
		if planters then
			local at = frame * CFrame.new(side * 10.7, 0, -21.4)
			part(parent, "Planter", Vector3.new(3.2, 1.3, 1.7), at * CFrame.new(0, 0.65, 0), C.shell)
			part(parent, "PlanterRim", Vector3.new(3.5, 0.3, 2), at * CFrame.new(0, 1.4, 0), C.bronze)
			ghost(part(parent, "PlanterLeaves", Vector3.new(2.9, 1, 1.5), at * CFrame.new(0, 1.95, 0), hex("4f9a48")))
			local bloom = ({ hex("e58fb6"), hex("e8b23c"), hex("d8583f") })[rng:NextInteger(1, 3)]
			for k = -1, 1 do
				ghost(
					part(
						parent,
						"Flower",
						Vector3.new(0.6, 0.6, 0.6),
						at * CFrame.new(k * 0.95, 2.6 + (k % 2) * 0.25, k * 0.25),
						bloom
					)
				)
			end
		end
	end
end

function Hub.buildScutes(): string
	local root = Hub.section("Scutes")
	for _, s in Hub.scutes() do
		local m = model(root, `Scute_{s.kind}_{s.q}_{s.r}`)
		local cap = CAPS[s.kind]
		local up = Vector3.yAxis
		hexPrism(m, "Body", s.center - up * 0.95, 23, s.y + 1, if s.ring % 2 == 0 then C.shell else C.shellLight)
		-- Joints : verts autour du cœur de la tortue, or patiné ensuite
		hexPrism(
			m,
			"Seam",
			s.center - up * 0.45,
			24,
			0.4,
			if s.kind == "plaza" then hex("0b7566") else hex("b07f2c"),
			if s.kind == "plaza" then M.Neon else nil
		)
		hexPrism(m, "Cap", s.center, 23.5, 0.9, hex(cap.top))
		local spawnPlace = s.q == 0 and s.r == 2 -- pavé par Town.buildSpawn
		if cap.tiles and not spawnPlace then
			shellTiles(m, s, cap.tiles)
		else
			hexPrism(m, "Inner", s.center + up * 0.12, if s.kind == "shop" then 20 else 17, 0.2, hex(cap.inner))
		end
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d.Name ~= "Body" and d.Name ~= "Cap" then
				d.CastShadow = false
			end
		end
	end
	-- Escaliers : centre -> anneau 2, puis anneau 2 (avenues) -> anneau 3
	local stairs = model(root, "AllStairs")
	local edges = model(root, "Edges")
	local rng = Random.new(41)
	local list = Hub.scutes()
	for _, a in list do
		-- Avenues est, ouest et sud : gradins hexagonaux, praticables dans toutes les directions
		local terraced = a.kind == "avenue" and a.r ~= -2
		if terraced then
			local drop = Hub.LEVEL.mid - Hub.LEVEL.low
			for i = 1, math.round(drop / 0.6) - 1 do
				hexPrism(
					stairs,
					"Terrace",
					a.center - Vector3.new(0, i * 0.6, 0),
					24 + i * 1.5,
					drop - i * 0.6,
					if i % 2 == 0 then C.stone else C.stoneInner
				)
			end
		end
		for _, b in list do
			local gap = (b.center - a.center) * Vector3.new(1, 0, 1)
			if gap.Magnitude > Hub.SPACING + 1 or a.y <= b.y then
				continue
			end
			local dir = gap.Unit
			local wide = a.ring == 1 and b.kind == "avenue" and math.abs(dir.X) < 0.1
			if not terraced and not wide then
				dressEdge(edges, a, dir, a.y - b.y, a.ring == 1, rng)
			end
			if a.ring == 2 and (a.kind ~= "avenue" or terraced or b.kind == "pond") then
				continue
			end
			local main = a.ring == 1 and b.kind == "avenue" and math.abs(dir.X) < 0.1
			local width = if main then 20 elseif a.ring == 2 then 16 elseif b.kind == "avenue" then 14 else 11
			Hub.stairs(stairs, a.center + dir * 24, dir, width, a.y - b.y, C.stone)
		end
	end
	return Hub.close(root)
end

-- Pontons -----------------------------------------------------------------------------------------------------

function Hub.lantern(parent: Instance, foot: Vector3, lit: boolean)
	local m = model(parent, "Lantern")
	part(m, "Pole", Vector3.new(0.8, 8, 0.8), CFrame.new(foot + Vector3.new(0, 4, 0)), C.woodDark)
	part(m, "PoleCap", Vector3.new(2.2, 0.5, 2.2), CFrame.new(foot + Vector3.new(0, 10.2, 0)), C.goldDark)
	local lamp = part(m, "Lamp", Vector3.new(1.5, 2, 1.5), CFrame.new(foot + Vector3.new(0, 9, 0)), C.lamp, M.Neon)
	if lit then
		Hub.light(lamp, hex("ffc56b"), 26, 1.1)
	end
end

-- Identité de chaque ponton : nom au départ, couleur des toiles, recul du portique (arbres de la ville)
local PIERS: { [string]: { title: string?, color: string, gate: number?, boat: number? } } = {
	Pier_Forest = { title = "ENCHANTED FOREST", color = "3f8f48", boat = 0.52 },
	Pier_Desert = { title = "MYSTERIOUS DESERT", color = "c9792c", boat = 0.56 },
	Pier_Frozen = { title = "FROZEN MOUNTAINS", color = "3f9fd8", gate = 11, boat = 0.52 },
	Pier_Volcano = { title = "CURSED VOLCANO", color = "b8402a", boat = 0.56 },
	Pier_Sky = { title = "SKY ISLANDS", color = "d99a2b", boat = 0.82 },
	Pier_Dimension = { title = "MYSTERY DIMENSION", color = "7a45c0", gate = 14.2, boat = 0.8 },
	TailWalk = { color = "b83a30" },
}

-- Lanterne de ponton : potence en crochet, lampe pendue côté vide, toile aux couleurs du monde
local function pierLantern(parent: Instance, at: CFrame, side: number, cloth: Color3, lit: boolean)
	local m = model(parent, "PierLantern")
	part(m, "Pole", Vector3.new(1, 9.6, 1), at * CFrame.new(0, 4.8, 0), C.woodDark)
	part(m, "PoleFoot", Vector3.new(1.7, 1.2, 1.7), at * CFrame.new(0, 0.6, 0), C.shell)
	part(m, "PoleCap", Vector3.new(1.6, 0.5, 1.6), at * CFrame.new(0, 9.8, 0), C.goldDark)
	ghost(part(m, "Arm", Vector3.new(3.4, 0.6, 0.6), at * CFrame.new(side * 1.6, 9, 0), C.woodDark))
	ghost(
		part(
			m,
			"Brace",
			Vector3.new(2.4, 0.45, 0.45),
			at * CFrame.new(side * 1.1, 8.1, 0) * CFrame.Angles(0, 0, side * math.rad(42)),
			C.woodDark
		)
	)
	ghost(part(m, "LampCap", Vector3.new(1.9, 0.45, 1.9), at * CFrame.new(side * 2.7, 8.5, 0), C.goldDark))
	local lamp =
		part(m, "Lamp", Vector3.new(1.3, 1.7, 1.3), at * CFrame.new(side * 2.7, 7.45, 0), hex("c97a22"), M.Neon)
	ghost(lamp)
	ghost(part(m, "LampBase", Vector3.new(1.6, 0.35, 1.6), at * CFrame.new(side * 2.7, 6.45, 0), C.goldDark))
	ghost(part(m, "Cloth", Vector3.new(0.2, 3.6, 1.9), at * CFrame.new(-side * 0.62, 6.6, 0), cloth))
	if lit then
		Hub.light(lamp, hex("ffc56b"), 26, 1.1)
	end
end

-- Portique au départ d'un ponton ; at regarde vers le monde, le texte vers la ville
local function pierGate(parent: Instance, at: CFrame, title: string, color: Color3)
	local m = model(parent, "PierGate")
	for _, side in { -1, 1 } do
		local foot = at * CFrame.new(side * 9, -1, 0)
		part(m, "GateFoot", Vector3.new(3.2, 3.4, 3.2), foot * CFrame.new(0, 1.7, 0), C.shell)
		part(m, "GateFootCap", Vector3.new(3.7, 0.5, 3.7), foot * CFrame.new(0, 3.6, 0), C.goldDark)
		part(m, "GatePost", Vector3.new(1.8, 11, 1.8), foot * CFrame.new(0, 9, 0), C.woodDark)
		part(m, "GateBand", Vector3.new(2.1, 0.7, 2.1), foot * CFrame.new(0, 7.4, 0), C.rope)
		ghost(part(m, "GateCloth", Vector3.new(2.2, 5, 0.25), foot * CFrame.new(side * 2.1, 9.8, 0), color))
		ghost(part(m, "GateClothTip", Vector3.new(1.1, 1, 0.25), foot * CFrame.new(side * 2.1, 6.8, 0), color))
		-- Le linteau remonte aux deux bouts, comme une paire de crocs
		part(
			m,
			"GateHorn",
			Vector3.new(4.6, 1.5, 1.7),
			at * CFrame.new(side * 11.2, 14.2, 0) * CFrame.Angles(0, 0, side * math.rad(24)),
			C.bronze
		)
	end
	part(m, "GateBeam", Vector3.new(19.6, 1.6, 2), at * CFrame.new(0, 13.4, 0), C.bronze)
	part(m, "GateBeamTop", Vector3.new(15, 0.6, 2.6), at * CFrame.new(0, 14.5, 0), C.goldDark)
	local board = at * CFrame.new(0, 10.9, 0)
	Hub.sign(
		m,
		"GateSign",
		Vector3.new(14, 2.8, 0.5),
		board * CFrame.new(0, 0, 0.27) * CFrame.Angles(0, math.pi, 0),
		title,
		color:Lerp(Color3.new(), 0.35),
		hex("fff4d8")
	)
	part(m, "GateSignBack", Vector3.new(14.6, 3.3, 0.4), board * CFrame.new(0, 0, -0.2), C.woodDark)
end

-- Barque des nuages, amarrée à côté d'un ponton
local function skiff(parent: Instance, at: CFrame, sail: Color3)
	local m = model(parent, "Skiff")
	local function p(name: string, x: number, y: number, z: number, sx: number, sy: number, sz: number, color: Color3)
		return ghost(part(m, name, Vector3.new(sx, sy, sz), at * CFrame.new(x, y, z), color))
	end
	p("Keel", 0, -1.4, 0, 3.4, 1.2, 13, C.woodDark)
	p("Floor", 0, -0.6, 0, 5.4, 0.8, 13.6, C.wood)
	for _, side in { -1, 1 } do
		p("Hull", side * 2.9, 0.5, 0, 0.8, 2.4, 13.2, C.woodLight)
		p("HullRim", side * 2.95, 1.9, 0, 1.2, 0.5, 13.6, C.shell)
	end
	p("Stern", 0, 0.8, 6.8, 6, 3, 0.9, C.woodLight)
	p("Bow", 0, 0.8, -7.4, 4.4, 2.8, 1.8, C.woodLight)
	p("Bow", 0, 1.5, -8.9, 2.4, 2.6, 1.8, C.shell)
	p("Prow", 0, 3.4, -9.7, 1.2, 3, 1.2, C.goldDark)
	p("Mast", 0, 6.6, -0.6, 0.8, 14, 0.8, C.woodDark)
	p("Yard", 0, 12.4, -0.6, 9, 0.6, 0.6, C.woodDark)
	p("Sail", 0, 8.6, -0.9, 8, 7.2, 0.3, sail)
	p("SailBand", 0, 8.6, -1.1, 8.1, 1.6, 0.3, C.cream)
	p("Bench", 0, 0.6, 3, 5, 0.5, 1.6, C.woodDark)
	p("Crate", 0.8, 0.7, -4.2, 2, 2, 2, C.wood)
	m.WorldPivot = at
	tag(m, "DecorSpin", { SpinSpeed = 0, BobHeight = 0.5, BobSpeed = 0.11, SpinDistance = 260 })
end

function Hub.buildDecks(): string
	local root = Hub.section("Piers")
	for _, deck in Hub.DECKS do
		local m = model(root, deck.name)
		local edge, dir, points = deckPath(deck)
		if deck.from.Y - points[1].Y > 1 then
			Hub.stairs(m, edge, dir, 14, deck.from.Y - points[1].Y, C.woodLight, false)
		end
		-- Repère à une distance donnée du début, regard vers la suite
		local lengths, length = { 0 }, 0
		for i = 1, #points - 1 do
			length += (points[i + 1] - points[i]).Magnitude
			table.insert(lengths, length)
		end
		local function at(distance: number): CFrame
			local i = 1
			while i < #points - 1 and lengths[i + 1] < distance do
				i += 1
			end
			local frame = CFrame.lookAt(points[i], points[i + 1])
			return frame * CFrame.new(0, 0, -(distance - lengths[i]))
		end
		for i = 1, #points - 1 do
			local a, b = points[i], points[i + 1]
			local size = (b - a).Magnitude
			local frame = CFrame.lookAt(a, b)
			-- Recouvrement des tronçons d'une courbe : même couleur, donc aucun scintillement
			local extra = if #points > 2 then 1.2 else 0
			part(m, "Deck", Vector3.new(14, 0.8, size + extra), frame * CFrame.new(0, -0.4, -size / 2), C.woodLight)
			for _, side in { -1, 1 } do
				part(
					m,
					"SideBeam",
					Vector3.new(1, 1.6, size + extra),
					frame * CFrame.new(side * 7.5, -0.5, -size / 2),
					C.woodDark
				)
			end
		end
		local look = PIERS[deck.name]
		local cloth = hex(look.color)
		local rng = Random.new(#deck.name * 7)
		-- Lattes de trois bois, posées une à une ; hauteurs alternées, jamais de faces confondues
		local tones = { C.wood, hex("9a6a43"), hex("7f5535") }
		for i = 1, math.floor((length - 1) / 3.4) do
			local plank = part(
				m,
				"Plank",
				Vector3.new(rng:NextNumber(13.2, 13.9), 0.14, 3),
				at(i * 3.4 - 1.2) * CFrame.new(0, 0.02 + (i % 2) * 0.05, 0),
				tones[rng:NextInteger(1, 3)]
			)
			plank.CastShadow = false
		end
		-- Traverses et contrefiches, là où le ponton passe au-dessus du vide
		for d = 14, length - 8, 24 do
			local frame = at(d)
			local p = frame.Position
			local held = Hub.shellRatio(p.X, p.Z) < 1.1
			for _, limb in LIMBS do
				held = held or limbAt(limb, math.abs(p.X), p.Z) < 1.03
			end
			if not held and deck.name ~= "TailWalk" then
				part(m, "CrossBeam", Vector3.new(17.4, 1.2, 1.6), frame * CFrame.new(0, -1.7, 0), C.woodDark)
				for _, side in { -1, 1 } do
					beam(
						m,
						"Strut",
						(frame * CFrame.new(side * 7, -2, 0)).Position,
						(frame * CFrame.new(side * 0.4, -7, 0)).Position,
						1,
						1,
						C.wood
					)
				end
				part(m, "StrutKnot", Vector3.new(2.4, 2, 2.4), frame * CFrame.new(0, -7.2, 0), C.shell)
			end
		end
		if look.title then
			pierGate(m, at(look.gate or 5), look.title, cloth)
		end
		if look.boat then
			-- Côté large, loin de la tête ; au-dessus d'une patte, la barque flotte plus haut
			local berth = at(length * look.boat)
			local side = if math.abs((berth * Vector3.new(10, 0, 0)).X) > math.abs(berth.X) then 1 else -1
			local spot = berth * Vector3.new(side * 15, 0, 0)
			local drop = -3.4
			for _, limb in LIMBS do
				for _, o in
					{
						Vector3.zero,
						Vector3.new(5, 0, 5),
						Vector3.new(-5, 0, 5),
						Vector3.new(5, 0, -5),
						Vector3.new(-5, 0, -5),
					}
				do
					if limbAt(limb, math.abs(spot.X + o.X), spot.Z + o.Z) < 1.1 then
						drop = math.max(drop, limb.top - berth.Y + 3.4)
					end
				end
			end
			local boat = berth * CFrame.new(side * 15, drop, 0)
			skiff(m, boat, cloth)
			for _, z in { -5, 5 } do
				ghost(
					beam(
						m,
						"Mooring",
						(berth * CFrame.new(side * 7.8, 0.4, z * 1.3)).Position,
						(boat * CFrame.new(-side * 2.9, 1.6, z)).Position,
						0.35,
						0.35,
						C.rope
					)
				)
			end
		end
		-- Garde-corps : poteaux coiffés, deux cordes, une lanterne sur trois ; une sur six éclaire
		local spans = math.max(2, math.round(length / 16))
		local function footAt(side: number, i: number): CFrame
			return at(1 + i * (length - 2) / spans) * CFrame.new(side * 7.5, 0.2, 0)
		end
		for _, side in { -1, 1 } do
			for i = 0, spans do
				local foot = footAt(side, i)
				if i % 3 == 1 and i < spans then
					pierLantern(m, foot, side, cloth, side == 1 and i % 6 == 1)
				else
					part(m, "Post", Vector3.new(1.1, 3.5, 1.1), foot * CFrame.new(0, 1.75, 0), C.woodDark)
					part(m, "PostCap", Vector3.new(1.6, 0.45, 1.6), foot * CFrame.new(0, 3.7, 0), C.shellLight)
				end
				if i < spans then
					local a, b = foot.Position, footAt(side, i + 1).Position
					local mid = (a + b) / 2 + Vector3.new(0, 2.1, 0)
					beam(m, "Rope", a + Vector3.new(0, 2.9, 0), mid, 0.4, 0.4, C.rope)
					beam(m, "Rope", mid, b + Vector3.new(0, 2.9, 0), 0.4, 0.4, C.rope)
					ghost(beam(m, "LowRope", a + Vector3.new(0, 1.3, 0), b + Vector3.new(0, 1.3, 0), 0.3, 0.3, C.rope))
				end
			end
		end
	end
	-- Escalier de la nuque, jusqu'au belvédère du crâne
	local neck = model(root, "NeckStairs")
	for i = 1, 43 do
		part(
			neck,
			"Step",
			Vector3.new(14, 4, 1.5),
			CFrame.new(0, 12.2 + i * 0.6 - 2, 227.3 + (i - 0.5) * 1.5),
			if i % 2 == 0 then C.stone else C.stoneInner
		)
	end
	for _, side in { -1, 1 } do
		beam(
			neck,
			"Stringer",
			Vector3.new(side * 7.7, 11.6, 228),
			Vector3.new(side * 7.7, 37.2, 292),
			1.5,
			2.6,
			C.shellLight
		)
		for _, foot in { Vector3.new(side * 8.9, 12.2, 225.5), Vector3.new(side * 10.5, 37.9, 294) } do
			pierLantern(neck, CFrame.new(foot), side, hex("2f8f8a"), side == 1)
		end
		for i = 0, 6 do
			local foot = Vector3.new(side * 7.8, 12.2 + i * 4, 228.5 + i * 10)
			part(neck, "Post", Vector3.new(1.2, 6, 1.2), CFrame.new(foot + Vector3.new(0, 0.6, 0)), C.woodDark)
			if i < 6 then
				beam(neck, "Rope", foot + Vector3.new(0, 3, 0), foot + Vector3.new(0, 7, 10), 0.5, 0.5, C.rope)
			end
		end
	end
	return Hub.close(root)
end

-- Le Premier Grappin ------------------------------------------------------------------------------------------

function Hub.sign(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame, -- le texte est sur la face avant (LookVector)
	text: string,
	back: Color3,
	front: Color3
): Part
	local board = part(parent, name, size, cf, back)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.2
	gui.MaxDistance = 260
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.94, 0.86)
	label.Position = UDim2.fromScale(0.03, 0.07)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = front
	label.Text = text
	if text:find(":%l+:") then
		label:AddTag("IconText") -- « :swords: » devient une icône en jeu (UI/IconText)
	end
	label.Parent = gui
	gui.Parent = board
	return board
end

function Hub.buildHook(): string
	local root = Hub.section("FirstHook")
	local base = Hub.CENTER + Vector3.new(0, Hub.LEVEL.high, 0)
	local function at(radius: number, height: number, angle: number): Vector3
		return base + Vector3.new(math.sin(angle) * radius, height, -math.cos(angle) * radius)
	end
	-- Quatre griffes en diagonale : l'axe spawn -> place -> bases reste ouvert
	local curve = {
		Vector3.new(4, 55, 0),
		Vector3.new(13, 59, 0),
		Vector3.new(23, 54, 0),
		Vector3.new(30, 43, 0),
		Vector3.new(32, 30, 0),
		Vector3.new(30, 17, 0),
		Vector3.new(25, 6, 0),
		Vector3.new(19, -3, 0),
	}
	-- Courbe adoucie : chaque segment est coupé en deux (Catmull-Rom)
	local smooth = {}
	for k = 1, #curve - 1 do
		local p0, p1, p2, p3 = curve[math.max(k - 1, 1)], curve[k], curve[k + 1], curve[math.min(k + 2, #curve)]
		table.insert(smooth, p1)
		table.insert(smooth, (p1 * 9 + p2 * 9 - p0 - p3) / 16)
	end
	table.insert(smooth, curve[#curve])
	curve = smooth
	local clawGold, clawDark = hex("b06e24"), hex("86501a")
	for i = 0, 3 do
		local angle = math.rad(45 + 90 * i)
		local claw = model(root, "Claw")
		for k = 1, #curve - 1 do
			local a, b = curve[k], curve[k + 1]
			local w = 8.6 - k * 0.42
			local from, to = at(a.X, a.Y, angle), at(b.X, b.Y, angle)
			local reach = (to - from).Unit * (w * 0.12) -- léger recouvrement aux coudes
			beam(claw, "ClawSegment", from - reach, to + reach, w, w, if k >= #curve - 3 then clawDark else clawGold)
			-- Nervure sombre sur le dos de la griffe
			local outward = at(1, 0, angle) - base
			local lift = Vector3.new(outward.X, if k < 5 then 1 else 0.2, outward.Z).Unit * (w / 2 + 0.3)
			beam(claw, "ClawSpine", from + lift, to + lift, w * 0.4, 1.4, C.bronze)
		end
		-- Fissure lumineuse là où la griffe a percé la carapace
		local crack = at(20, 0.3, angle)
		cylinder(claw, "Crack", 11, 0.5, CFrame.new(crack), C.shellDark)
		cylinder(claw, "CrackGlow", 8, 0.5, CFrame.new(crack + Vector3.new(0, 0.12, 0)), hex("0b7566"), M.Neon)
		-- Éclats de carapace soulevés par le choc
		for k = 0, 4 do
			local turn = angle + k * math.rad(72) + 0.5
			local foot = crack + Vector3.new(math.sin(turn) * 5.6, 0.3, math.cos(turn) * 5.6)
			local size = 1.8 + (k * 2 % 3) * 0.6
			part(
				claw,
				"ShellShard",
				Vector3.new(size, size * 1.1, 1),
				CFrame.lookAt(foot, crack) * CFrame.Angles(math.rad(-28), 0, 0),
				if k % 2 == 0 then C.shell else C.shellLight
			)
		end
	end
	-- Moyeu, hampe, runes
	local shaft = model(root, "Shaft")
	local function ringAt(name: string, d: number, h: number, y: number, color: Color3, material: Enum.Material?)
		cylinder(shaft, name, d, h, CFrame.new(base + Vector3.new(0, y, 0)), color, material)
	end
	ringAt("Hub", 17, 11, 56, C.gold)
	ringAt("HubBand", 18.4, 2.4, 56, C.bronze)
	ringAt("HubTip", 9, 4, 49, C.goldDark)
	ringAt("Pole", 8, 34, 78, C.gold)
	for i = 0, 3 do
		ringAt("PoleBand", 9.4, 2, 66 + i * 8, C.bronze)
		ringAt("Rune", 8.5, 1.6, 70 + i * 8, C.rune, M.Neon)
	end
	ringAt("PoleTop", 11, 4, 96, C.goldDark)
	-- Anneau, puis la chaîne brisée qui flotte encore vers le ciel
	local function loop(parent: Instance, center: CFrame, rx: number, ry: number, w: number, color: Color3)
		local n = 12
		for i = 0, n - 1 do
			local a0, a1 = i / n * 2 * math.pi, (i + 1) / n * 2 * math.pi
			local p0 = (center * CFrame.new(math.cos(a0) * rx, math.sin(a0) * ry, 0)).Position
			local p1 = (center * CFrame.new(math.cos(a1) * rx, math.sin(a1) * ry, 0)).Position
			local reach = (p1 - p0).Unit * (w * 0.18)
			ghost(beam(parent, "Link", p0 - reach, p1 + reach, w, w, color))
		end
	end
	loop(root, CFrame.new(base + Vector3.new(0, 107, 0)), 10, 10, 3.4, C.gold)
	for i = 0, 3 do
		local link = model(root, "ChainLink")
		local center = CFrame.new(base + Vector3.new(i * i * 1.6, 124 + i * 17, 0))
			* CFrame.Angles(0, math.rad(90 * ((i + 1) % 2)), math.rad(i * 9))
		loop(link, center, 6.5, 10.5, 3, if i % 2 == 0 then C.gold else C.goldDark)
		link.WorldPivot = CFrame.new(center.Position)
		tag(link, "DecorSpin", { SpinSpeed = 0, BobHeight = 0.6 + i * 0.5, BobSpeed = 0.09, SpinDistance = 420 })
	end
	-- Le cœur de la tortue, à l'abri sous le grappin
	local dais = model(root, "Dais")
	for i = 0, 2 do
		cylinder(
			dais,
			"DaisStep",
			22 - i * 4,
			0.55 * (i + 1),
			CFrame.new(base + Vector3.new(0, 0.55 * (i + 1) / 2 + 0.02, 0)),
			if i == 1 then C.goldDark else C.stoneDark
		)
	end
	cylinder(dais, "HeartWell", 8, 2.1, CFrame.new(base + Vector3.new(0, 1.05, 0)), C.shellDark)
	cylinder(dais, "HeartGlow", 6.6, 2.2, CFrame.new(base + Vector3.new(0, 1.1, 0)), C.heart, M.Neon)
	local heart = model(root, "TurtleHeart")
	local center = base + Vector3.new(0, 15, 0)
	for i, size in { 8, 8, 5.5 } do
		local rotation = if i == 1
			then CFrame.Angles(math.rad(45), 0, math.rad(35))
			elseif i == 2 then CFrame.Angles(math.rad(45), math.rad(60), math.rad(35))
			else CFrame.new(0, 7, 0) * CFrame.Angles(math.rad(45), math.rad(20), math.rad(35))
		local shard = ghost(
			part(
				heart,
				"Shard",
				Vector3.new(size, size, size),
				CFrame.new(center) * rotation,
				if i == 2 then hex("17b592") else C.heart,
				M.Neon
			)
		)
		if i == 1 then
			Hub.light(shard, hex("8ff0dc"), 46, 1.6)
			tag(shard, "DecorPulseLight", { MinBrightness = 0.8, MaxBrightness = 3, Period = 3.2 })
		end
	end
	heart.WorldPivot = CFrame.new(center)
	tag(heart, "DecorSpin", { SpinSpeed = 16, BobHeight = 1, BobSpeed = 0.16, SpinDistance = 300 })
	local ray = ghost(cylinder(root, "HeartRay", 5, 32, CFrame.new(base + Vector3.new(0, 30, 0)), C.heart, M.Neon))
	ray.Transparency = 0.86
	ray.CastShadow = false
	-- La légende
	local plaque = CFrame.lookAt(base + Vector3.new(0, 3.2, 14), base + Vector3.new(0, 3.2, 30))
	part(root, "PlaqueStand", Vector3.new(9, 2.4, 1.6), plaque * CFrame.new(0, -2, 0.4), C.stoneDark)
	Hub.sign(
		root,
		"Plaque",
		Vector3.new(11, 4.6, 0.5),
		plaque * CFrame.new(0, 1, 0) * CFrame.Angles(math.rad(12), 0, 0),
		"THE FIRST GRAPPLE\nA hunter threw it blindly into the clouds.\nThey thought they had hooked an island.\nIt winked.",
		hex("3a2a20"),
		hex("ffd98a")
	)
	-- Haubans et fanions : du haut de la hampe aux quatre hameaux, entre les boutiques
	local colors = { hex("d8483a"), hex("e2a838"), hex("2f8fd0"), hex("4fae5a"), hex("8f5fd0") }
	for i = 0, 3 do
		local angle = math.rad(({ 45, 135, 225, 315 })[i + 1])
		local top, foot = at(4, 88, angle), at(112, Hub.LEVEL.low - Hub.LEVEL.high + 1, angle)
		local line = model(root, "Stay")
		local previous = top
		for k = 1, 14 do
			local t = k / 14
			local p = top:Lerp(foot, t) - Vector3.new(0, math.sin(t * math.pi) * 9, 0)
			ghost(beam(line, "StayRope", previous, p, 0.6, 0.6, C.rope))
			if k > 2 and k < 13 then
				local mid = (previous + p) / 2
				ghost(
					part(
						line,
						"Pennant",
						Vector3.new(2.6, 3.4, 0.25),
						CFrame.lookAt(
							mid - Vector3.new(0, 2, 0),
							mid - Vector3.new(0, 2, 0) + (at(1, 0, angle + math.pi / 2) - base)
						),
						colors[(k + i) % #colors + 1]
					)
				)
			end
			previous = p
		end
		part(line, "StayAnchor", Vector3.new(3, 3, 3), CFrame.new(foot), C.goldDark)
	end
	return Hub.close(root)
end

-- Mer de nuages ------------------------------------------------------------------------------------------------

function Hub.buildClouds(): string
	local root = Hub.section("CloudSea")
	local rng = Random.new(2026)
	local made = 0
	for _ = 1, 400 do
		if made >= 84 then
			break
		end
		local angle, radius = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(120, 620)
		local x, z = math.cos(angle) * radius, 80 + math.sin(angle) * radius
		-- Ni sous les bases, ni dans la brume de la Forêt et des autres mondes
		if z < -150 or z > 520 or math.abs(x) > 520 then
			continue
		end
		made += 1
		local m = model(root, "Cloud")
		local y = rng:NextNumber(-84, -72)
		local size = rng:NextNumber(60, 120)
		local yaw = math.rad(90 * rng:NextInteger(0, 1))
		for k = 0, 2 do
			local puff = ghost(
				part(
					m,
					"Puff",
					Vector3.new(size * (1 - k * 0.27), 12, size * (0.72 - k * 0.17)),
					CFrame.new(x, y + k * 9, z)
						* CFrame.Angles(0, yaw, 0)
						* CFrame.new(rng:NextNumber(-9, 9) * k, 0, rng:NextNumber(-6, 6) * k),
					if k == 0 then C.cloudShade else C.cloud
				)
			)
			puff.CastShadow = false
		end
	end
	-- Voile laiteux sous les nuages : cache le vide gris
	for i = 1, 6 do
		local veil = ghost(cylinder(root, "Veil", 1180 - i * 40, 1, CFrame.new(0, -80 - i * 9, 110), C.cloud))
		veil.Transparency = 0.9 - i * 0.07
		veil.CastShadow = false
	end
	-- Verrouillés : un voile de 1 000 studs s'attrape trop facilement à la souris dans Studio
	for _, p in root:GetDescendants() do
		if p:IsA("BasePart") then
			p.Locked = true
		end
	end
	return Hub.close(root)
end

-- Relevé des faces confondues : pavés parallèles, couleurs différentes, à moins de 0,045 l'un de l'autre
function Hub.audit(rootName: string?): string
	local map: any = (Workspace :: any).Map
	local roots = if rootName then { map[rootName] } else { map.Hub, map.Shops, map.Portals }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = roots
	local cases, out, seen = 0, {}, 0
	local axes = { "X", "Y", "Z" }
	for _, root in roots do
		for _, a: any in root:GetDescendants() do
			if not a:IsA("Part") or a.Shape ~= Enum.PartType.Block or a.Transparency > 0.8 then
				continue
			end
			seen += 1
			if seen % 200 == 0 then
				task.wait()
			end
			for _, b: any in Workspace:GetPartBoundsInBox(a.CFrame, a.Size + Vector3.one * 0.1, params) do
				if b == a or not b:IsA("Part") or b.Shape ~= Enum.PartType.Block then
					continue
				end
				if a.Color == b.Color and a.Material == b.Material then
					continue
				end
				if
					b.CFrame.LookVector:Dot(a.CFrame.LookVector) < 0.9999
					or b.CFrame.UpVector:Dot(a.CFrame.UpVector) < 0.9999
				then
					continue
				end
				local o: any = a.CFrame:PointToObjectSpace(b.Position)
				for _, axis in axes do
					local overlap = true
					for _, other in axes do
						if other ~= axis and math.abs(o[other]) >= (a.Size[other] + b.Size[other]) / 2 - 0.05 then
							overlap = false
						end
					end
					if overlap then
						-- Dessous des pavés ignorés : posés sur leur support, ils ne se voient pas
						for _, sign in if axis == "Y" and a.CFrame.UpVector.Y > 0.99 then { 1 } else { -1, 1 } do
							if math.abs(o[axis] + sign * (b.Size[axis] - a.Size[axis]) / 2) < 0.045 then
								cases += 1
								if #out < 30 and a:GetDebugId() < b:GetDebugId() then
									local p = a.Position
									table.insert(
										out,
										string.format(
											"%s%+d %s/%s - %s/%s (%.0f, %.1f, %.0f)",
											axis,
											sign,
											a.Parent.Name,
											a.Name,
											b.Parent.Name,
											b.Name,
											p.X,
											p.Y,
											p.Z
										)
									)
								end
							end
						end
					end
				end
			end
		end
	end
	table.insert(out, `{cases / 2} cas sur {seen} pavés`)
	return table.concat(out, "\n")
end

return Hub
