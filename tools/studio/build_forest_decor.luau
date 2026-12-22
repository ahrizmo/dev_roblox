--!strict
-- Forêt enchantée : collines autour des 4 îles et décor des îles (demande du porteur du projet le 22/12/2026).
-- - buildHills() : relief en Smooth Terrain dans le style du hub (skill terrain-hills), posé À L'EXTÉRIEUR du contour de
--   chaque île : la surface où vivent les monstres ne change pas. Rien devant les ponts, le parcours et l'entrée.
--   Végétation clonée de Hub.HillVegetation, recolorée par île, dans Worlds.EnchantedForest.HillVegetation.
-- - buildDecor() : chemins de dalles et décor à thème dans Island.Isle_<Id>.Decor (Clairière : mare, champignons, lucioles ;
--   Ruines : place runique, colonnes, arches ; Bois sombre : arbres serrés, souche creuse, lanternes ; Arbre-mère : bosquets).
-- Outil de construction, PAS mappé par Rojo : rien ne tourne en jeu. Lancement dans Studio (Edit) via le MCP :
--   require(<ce module>).buildHills({ replace = true }) ; require(<ce module>).buildDecor({ replace = true })
-- Toujours identique : bruit et tirages à graine fixe.

local Workspace = game:GetService("Workspace")

local Forest = {}

local RES = 4
local WIDTH = 54 -- largeur des collines autour du contour d'une île
local CHASM = 12 -- vide gardé entre les collines de deux îles voisines
local DISPLAY_OFFSET = 2 -- le terrain s'affiche ~2 studs au-dessus de l'occupation écrite (relevé du hub)
local ANGLES = 120 -- mesure du contour tous les 3°
local CHUNK = 128
local ISLE_IDS = { "Clearing", "Ruins", "DarkWood", "MotherTree" }

type Isle = { id: string, model: Instance, center: Vector3, outline: { number }, reach: number }
type Segment = { a: Vector3, b: Vector3, clear: number, taper: number }

local LEAVES: { [string]: { Color3 } } = {
	Clearing = { Color3.fromHex("6fae4b"), Color3.fromHex("8cc65a"), Color3.fromHex("5b9a4a") },
	Ruins = { Color3.fromHex("5f8f4a"), Color3.fromHex("7d9c4e"), Color3.fromHex("4f7f56") },
	DarkWood = { Color3.fromHex("2f5a44"), Color3.fromHex("3a4f6b"), Color3.fromHex("4b3f73") },
	MotherTree = { Color3.fromHex("4fa3a5"), Color3.fromHex("7f74b8"), Color3.fromHex("5cb3a0") },
}

local function world(): Instance
	return (Workspace :: any).Map.Worlds.EnchantedForest
end

local function smoothstep(t: number): number
	local c = math.clamp(t, 0, 1)
	return c * c * (3 - 2 * c)
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Distance horizontale d'un point à un segment
local function segmentDistance(p: Vector3, a: Vector3, b: Vector3): number
	local ab, ap = flat(b - a), flat(p - a)
	local t = math.clamp(ap:Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
	return (ap - ab * t).Magnitude
end

local function readIsles(): { Isle }
	local result: { Isle } = {}
	for _, id in ISLE_IDS do
		local model = (world() :: any).Island[`Isle_{id}`]
		local center = model:GetAttribute("CenterWorld") :: Vector3
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { model.Top }
		local outline = {}
		local reach = 0
		for step = 0, ANGLES - 1 do
			local angle = step / ANGLES * 2 * math.pi
			local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local radius = 0
			for distance = 240, 20, -1 do
				if Workspace:Raycast(center + direction * distance + Vector3.yAxis * 5, Vector3.yAxis * -8, params) then
					radius = distance
					break
				end
			end
			table.insert(outline, radius)
			reach = math.max(reach, radius)
		end
		table.insert(result, { id = id, model = model, center = center, outline = outline, reach = reach })
	end
	return result
end

-- Distance au contour de l'île (négative à l'intérieur)
local function outside(isle: Isle, x: number, z: number): number
	local dx, dz = x - isle.center.X, z - isle.center.Z
	local turn = (math.atan2(dz, dx) / (2 * math.pi) % 1) * ANGLES
	local index = math.floor(turn)
	local a = isle.outline[index % ANGLES + 1]
	local b = isle.outline[(index + 1) % ANGLES + 1]
	return math.sqrt(dx * dx + dz * dz) - (a + (b - a) * (turn - index))
end

-- Bouts d'un pont (planches les plus éloignées de son milieu, de part et d'autre)
local function bridgeEnds(bridge: Instance): (Vector3, Vector3)
	local planks: { Vector3 } = {}
	for _, child in bridge:GetDescendants() do
		if child:IsA("BasePart") and child.Name == "Plank" then
			table.insert(planks, child.Position)
		end
	end
	local function farthest(from: Vector3): Vector3
		local best = from
		for _, p in planks do
			if flat(p - from).Magnitude > flat(best - from).Magnitude then
				best = p
			end
		end
		return best
	end
	local a = farthest(planks[1])
	return a, farthest(a)
end

-- Couloirs sans relief : ponts, parcours d'arrivée, dalle d'entrée et portail de retour
local function corridors(): { Segment }
	local result: { Segment } = {}
	for _, bridge in (world() :: any).Island.Bridges:GetChildren() do
		local a, b = bridgeEnds(bridge)
		table.insert(result, { a = a, b = b, clear = 15, taper = 26 })
	end
	local parkour = (world() :: any).Parkour
	local pad, portal = (world() :: any).EntryPad.Position, (world() :: any).ReturnPortalSpot.Position
	table.insert(result, {
		a = parkour:GetAttribute("IslandEnd"),
		b = parkour:GetAttribute("HubEnd"),
		clear = 24,
		taper = 30,
	})
	table.insert(result, { a = pad, b = portal, clear = 24, taper = 30 })
	return result
end

type Column = { height: number, bottom: number, ground: number, isle: Isle, d: number }

local function columnAt(x: number, z: number, isles: { Isle }, blocked: { Segment }): Column?
	local isle, d, second = isles[1], math.huge, math.huge
	for _, candidate in isles do
		local distance = outside(candidate, x, z)
		if distance < d then
			isle, d, second = candidate, distance, d
		elseif distance < second then
			second = distance
		end
	end
	if d < -8 or d > WIDTH or second - d < CHASM then
		return nil
	end
	local keep = smoothstep((second - d - CHASM) / 34)
	local here = Vector3.new(x, 0, z)
	for _, segment in blocked do
		local distance = segmentDistance(here, segment.a, segment.b)
		if distance < segment.clear then
			return nil
		end
		keep = math.min(keep, smoothstep((distance - segment.clear) / segment.taper))
	end
	local height = -1.8 -- sous l'herbe de l'île : comble les creux du contour sans dépasser
	if d > 1 then
		local noise = math.noise(x / 38, z / 38, 1.7) * 9 + math.noise(x / 95, z / 95, 4.2) * 8
		local s = smoothstep((d - 3) / 42)
		height = math.max(-0.4, (3 * s + 22 * s * s + noise * s) * keep)
	end
	return {
		height = height,
		bottom = -40 + 28 * math.clamp(d / WIDTH, 0, 1),
		ground = isle.center.Y,
		isle = isle,
		d = d,
	}
end

local function bounds(isles: { Isle }): (Vector3, Vector3)
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, isle in isles do
		local reach = Vector3.new(isle.reach + WIDTH, 0, isle.reach + WIDTH)
		low = low:Min(isle.center - reach)
		high = high:Max(isle.center + reach)
	end
	return Vector3.new(math.floor(low.X / CHUNK) * CHUNK, -48, math.floor(low.Z / CHUNK) * CHUNK),
		Vector3.new(math.ceil(high.X / CHUNK) * CHUNK, 80, math.ceil(high.Z / CHUNK) * CHUNK)
end

local function writeTerrain(isles: { Isle }, blocked: { Segment }): number
	local low, high = bounds(isles)
	local filled = 0
	local nx, ny = CHUNK / RES, (high.Y - low.Y) / RES
	for cx = low.X, high.X - 1, CHUNK do
		for cz = low.Z, high.Z - 1, CHUNK do
			-- Colonnes du morceau et de ses voisines (pour la pente)
			local columns: { [number]: { [number]: Column? } } = {}
			local any = false
			for ix = 0, nx + 1 do
				columns[ix] = {}
				for iz = 0, nx + 1 do
					local column = columnAt(cx + (ix - 0.5) * RES, cz + (iz - 0.5) * RES, isles, blocked)
					columns[ix][iz] = column
					any = any or column ~= nil
				end
			end
			if any then
				local region = Region3.new(Vector3.new(cx, low.Y, cz), Vector3.new(cx + CHUNK, high.Y, cz + CHUNK))
					:ExpandToGrid(RES)
				local materials, occupancy = {} :: { any }, {} :: { any }
				for ix = 1, nx do
					materials[ix], occupancy[ix] = {}, {}
					for iy = 1, ny do
						materials[ix][iy] = table.create(nx, Enum.Material.Air)
						occupancy[ix][iy] = table.create(nx, 0)
					end
					for iz = 1, nx do
						local column = columns[ix][iz]
						if column == nil then
							continue
						end
						local slope = 0
						for _, neighbour in
							{ columns[ix + 1][iz], columns[ix - 1][iz], columns[ix][iz + 1], columns[ix][iz - 1] }
						do
							slope = math.max(slope, math.abs(neighbour.height - column.height) / RES)
						end
						local top = column.ground + column.height - DISPLAY_OFFSET
						local bottom = column.ground + column.bottom
						local green = slope <= 1.1 and column.height <= 32
						for iy = 1, ny do
							local y0 = low.Y + (iy - 1) * RES
							local value = math.clamp((top - y0) / RES, 0, 1)
								* math.clamp((y0 + RES - bottom) / RES, 0, 1)
							if value > 0 then
								occupancy[ix][iy][iz] = value
								materials[ix][iy][iz] = if green and y0 + RES >= top - 1
									then Enum.Material.Grass
									elseif green and y0 + RES >= top - 6 then Enum.Material.Ground
									else Enum.Material.Rock
								filled += 1
							end
						end
					end
				end
				Workspace.Terrain:WriteVoxels(region, RES, materials, occupancy)
				task.wait()
			end
		end
	end
	return filled
end

-- Gabarits de la végétation du hub, rangés par sorte (Tree, Pine, Bush, Flowers, Boulder)
local function samples(): { [string]: { Instance } }
	local out: { [string]: { Instance } } = {}
	for _, child in (Workspace :: any).Map.Hub.HillVegetation:GetChildren() do
		local kind = string.gsub(child.Name, "%d+$", "")
		out[kind] = out[kind] or {}
		table.insert(out[kind], child)
	end
	return out
end

-- Pose un clone (Model ou pièce) : pied au point donné, enfoncé de `sink`. Le feuillage ne gêne ni le tir ni les monstres.
local function plant(
	template: Instance,
	parent: Instance,
	at: Vector3,
	yaw: number,
	sink: number,
	scale: number,
	leaves: Color3?
)
	local copy = template:Clone()
	local parts: { Instance } = copy:GetDescendants()
	table.insert(parts, copy)
	for _, part in parts do
		if part:IsA("BasePart") then
			if part.Name ~= "Trunk" and part.Name ~= "Boulder" then
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
			end
			if leaves and (part.Name == "Leaves" or part.Name == "Leaf" or part.Name == "Needles") then
				local h, s, v = leaves:ToHSV()
				part.Color =
					Color3.fromHSV(h, s, math.clamp(v * (0.9 + 0.2 * math.noise(at.X, part.Position.Y, 0.5)), 0, 1))
			end
		end
	end
	if copy:IsA("Model") then
		copy:ScaleTo(copy:GetScale() * scale)
		local box, size = copy:GetBoundingBox()
		local offset = copy:GetPivot().Position - (box.Position - Vector3.yAxis * (size.Y / 2))
		copy:PivotTo(CFrame.new(at + offset - Vector3.yAxis * sink) * CFrame.Angles(0, yaw, 0))
	elseif copy:IsA("BasePart") then
		copy.Size *= scale
		copy.CFrame = CFrame.new(at + Vector3.yAxis * (copy.Size.Y / 2 - sink)) * CFrame.Angles(0, yaw, 0)
	end
	copy.Parent = parent
end

local function countParts(root: Instance): number
	local total = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			total += 1
		end
	end
	return total
end

local function plantHills(parent: Instance, isles: { Isle }, blocked: { Segment }): { [string]: number }
	local kinds = samples()
	local rng = Random.new(5151)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local low, high = bounds(isles)
	local limits = { Tree = 80, Pine = 34, Bush = 200, Flowers = 130, Boulder = 50 }
	local counts: { [string]: number } = { Tree = 0, Pine = 0, Bush = 0, Flowers = 0, Boulder = 0 }
	local trees: { Vector3 } = {}
	for attempt = 1, 9000 do
		if attempt % 1000 == 0 then
			task.wait()
		end
		local x, z = rng:NextNumber(low.X, high.X), rng:NextNumber(low.Z, high.Z)
		local column = columnAt(x, z, isles, blocked)
		if column == nil or column.d < 6 or column.d > WIDTH - 4 then
			continue
		end
		local hit = Workspace:Raycast(Vector3.new(x, 100, z), Vector3.yAxis * -200, params)
		if hit == nil or hit.Normal.Y <= 0.55 then
			continue
		end
		local roll = rng:NextNumber()
		local kind = if hit.Material == Enum.Material.Rock
			then "Boulder"
			elseif roll < 0.2 then (if column.isle.id == "DarkWood" and roll < 0.13 then "Pine" else "Tree")
			elseif roll < 0.62 then "Bush"
			else "Flowers"
		local list = kinds[kind]
		if list == nil or counts[kind] >= limits[kind] then
			continue
		end
		local big = kind == "Tree" or kind == "Pine"
		if big then
			local free = true
			for _, tree in trees do
				free = free and flat(tree - hit.Position).Magnitude >= 15
			end
			if not free then
				continue
			end
			table.insert(trees, hit.Position)
		end
		local palette = LEAVES[column.isle.id]
		plant(
			list[rng:NextInteger(1, #list)],
			parent,
			hit.Position,
			rng:NextNumber(0, 2 * math.pi),
			if big then 0.8 else 0.2,
			if big then rng:NextNumber(1, 1.5) else 1,
			palette[rng:NextInteger(1, #palette)]
		)
		counts[kind] += 1
	end
	return counts
end

function Forest.buildHills(options: { replace: boolean? }?): { [string]: any }
	local parent = world()
	local existing = parent:FindFirstChild("HillVegetation")
	if existing then
		assert(options and options.replace, "HillVegetation existe déjà : passer replace = true pour refaire")
		existing:Destroy()
	end
	local isles, blocked = readIsles(), corridors()
	local voxels = writeTerrain(isles, blocked)
	task.wait(1) -- le terrain écrit n'est touché par les rayons qu'après une mise à jour
	local folder = Instance.new("Model")
	folder.Name = "HillVegetation"
	local counts = plantHills(folder, isles, blocked)
	folder.Parent = parent
	return { voxels = voxels, vegetation = counts, parts = countParts(folder) }
end

-------------------------------------------------------------------------------------------------------------------
-- Décor des îles

type Spot = { p: Vector3, r: number }
type Site = {
	isle: Isle,
	folder: Model,
	rng: Random,
	paths: { Segment },
	taken: { Spot },
	kinds: { [string]: { Instance } },
	ground: RaycastParams,
	others: OverlapParams,
}

local STONE = { Color3.fromHex("8d8b80"), Color3.fromHex("7d7c73"), Color3.fromHex("9a978a") }
local MOSS = Color3.fromHex("5c8a3a")
local BARK = Color3.fromHex("4a3524")

local function block(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	solid: boolean?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = solid ~= false
	part.CanQuery = solid ~= false
	part.CanTouch = false
	part.Parent = parent
	return part
end

local function light(part: BasePart, color: Color3, range: number)
	local source = Instance.new("PointLight")
	source.Color = color
	source.Range = range
	source.Brightness = 1.2
	source.Parent = part
end

local function group(site: Site, name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = site.folder
	return model
end

local function pick<T>(site: Site, list: { T }): T
	return list[site.rng:NextInteger(1, #list)]
end

-- Point au sol de l'île, libre sur `r` studs (chemins, autres décors, contour), ou nil
local function freeAt(site: Site, x: number, z: number, r: number): Vector3?
	if outside(site.isle, x, z) > -(r + 3) then
		return nil
	end
	local p = Vector3.new(x, site.isle.center.Y, z)
	for _, path in site.paths do
		if segmentDistance(p, path.a, path.b) < path.clear + r then
			return nil
		end
	end
	for _, spot in site.taken do
		if flat(spot.p - p).Magnitude < spot.r + r then
			return nil
		end
	end
	local hit = Workspace:Raycast(p + Vector3.yAxis * 4, Vector3.yAxis * -6, site.ground)
	if hit == nil or math.abs(hit.Position.Y - p.Y) > 0.6 then
		return nil
	end
	local box = Vector3.new(r * 2, 10, r * 2)
	if #Workspace:GetPartBoundsInBox(CFrame.new(p + Vector3.yAxis * 5.6), box, site.others) > 0 then
		return nil -- butte de l'Arbre-mère, racines, portail…
	end
	return p
end

-- Sème `count` objets de rayon `r` ; `inner` = part du rayon laissée vide au centre (les bosquets restent au bord)
local function scatter(site: Site, count: number, r: number, inner: number, build: (Vector3) -> ())
	local placed = 0
	for _ = 1, count * 30 do
		if placed >= count then
			break
		end
		local angle = site.rng:NextNumber(0, 2 * math.pi)
		local ratio = math.sqrt(site.rng:NextNumber(inner * inner, 1))
		local edge = site.isle.outline[math.floor(angle / (2 * math.pi) * ANGLES) % ANGLES + 1]
		local p = freeAt(
			site,
			site.isle.center.X + math.cos(angle) * edge * ratio,
			site.isle.center.Z + math.sin(angle) * edge * ratio,
			r
		)
		if p then
			table.insert(site.taken, { p = p, r = r })
			build(p)
			placed += 1
		end
	end
end

local function scatterPlants(
	site: Site,
	kind: string,
	count: number,
	r: number,
	inner: number,
	low: number,
	high: number
)
	local folder = group(site, kind)
	local palette = LEAVES[site.isle.id]
	scatter(site, count, r, inner, function(p)
		plant(
			pick(site, site.kinds[kind]),
			folder,
			p,
			site.rng:NextNumber(0, 2 * math.pi),
			0.2,
			site.rng:NextNumber(low, high),
			pick(site, palette)
		)
	end)
end

-- Chemin de dalles à fleur d'herbe (elles ne dépassent que de 0,15 à 0,2 : ni marche, ni obstacle)
local function buildPaths(site: Site)
	local folder = group(site, "Path")
	local slabs: { Vector3 } = {}
	for _, path in site.paths do
		local along = flat(path.b - path.a)
		local yaw = math.atan2(-along.Z, along.X)
		local index = 0
		for distance = 3, along.Magnitude - 2, 5 do
			local p = path.a + along.Unit * distance
			p = Vector3.new(p.X, site.isle.center.Y, p.Z)
			local free = outside(site.isle, p.X, p.Z) < -3
				and #Workspace:GetPartBoundsInBox(
						CFrame.new(p + Vector3.yAxis * 2),
						Vector3.new(5, 2, 5),
						site.others
					)
					== 0
			for _, other in slabs do
				free = free and flat(other - p).Magnitude > 4.9
			end
			for _, spot in site.taken do
				free = free and flat(spot.p - p).Magnitude > spot.r + 3
			end
			if free then
				table.insert(slabs, p)
				index += 1
				block(
					folder,
					"Slab",
					Vector3.new(4.2, 0.6, site.rng:NextNumber(5, 7)),
					CFrame.new(p + Vector3.yAxis * (-0.15 + 0.05 * (index % 2)))
						* CFrame.Angles(0, yaw + math.rad(site.rng:NextNumber(-7, 7)), 0),
					pick(site, STONE),
					Enum.Material.Slate
				)
			end
		end
	end
end

local function mushroom(site: Site, parent: Instance, p: Vector3, height: number, color: Color3, lit: boolean)
	local model = Instance.new("Model")
	model.Name = "Mushroom"
	model.Parent = parent
	local w = height * 0.22
	block(
		model,
		"Stem",
		Vector3.new(w, height, w),
		CFrame.new(p + Vector3.yAxis * (height / 2 - 0.2)),
		Color3.fromHex("e6dcc4")
	)
	local yaw = CFrame.Angles(0, site.rng:NextNumber(0, math.pi), 0)
	local top = p + Vector3.yAxis * (height - 0.2)
	block(
		model,
		"Cap",
		Vector3.new(height * 0.95, height * 0.22, height * 0.95),
		CFrame.new(top) * yaw,
		color,
		nil,
		false
	)
	block(
		model,
		"CapTop",
		Vector3.new(height * 0.6, height * 0.2, height * 0.6),
		CFrame.new(top + Vector3.yAxis * height * 0.2) * yaw,
		color:Lerp(Color3.new(1, 1, 1), 0.15),
		nil,
		false
	)
	local glow = block(
		model,
		"Glow",
		Vector3.new(height * 0.7, height * 0.06, height * 0.7),
		CFrame.new(top - Vector3.yAxis * height * 0.13) * yaw,
		color:Lerp(Color3.new(1, 1, 1), 0.45),
		Enum.Material.Neon,
		false
	)
	if lit then
		light(glow, color, 22)
	end
end

local function scatterMushrooms(
	site: Site,
	count: number,
	low: number,
	high: number,
	colors: { Color3 },
	litEvery: number
)
	local folder = group(site, "Mushrooms")
	local index = 0
	scatter(site, count, high * 0.6, 0.15, function(p)
		index += 1
		mushroom(site, folder, p, site.rng:NextNumber(low, high), pick(site, colors), index % litEvery == 0)
	end)
end

-- Nuée de lucioles ou brume basse : volume invisible avec un ParticleEmitter (coupé en effets réduits par le client)
local function haze(site: Site, name: string, count: number, setup: (ParticleEmitter) -> (), size: Vector3)
	local folder = group(site, name)
	for index = 1, count do
		local angle = (index + 0.5) / count * 2 * math.pi
		local p = site.isle.center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * site.isle.reach * 0.5
		local volume = block(folder, name, size, CFrame.new(p + Vector3.yAxis * (size.Y / 2 + 0.5)), MOSS, nil, false)
		volume.Transparency = 1
		volume.CastShadow = false
		local emitter = Instance.new("ParticleEmitter")
		emitter.Shape = Enum.ParticleEmitterShape.Box
		emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		setup(emitter)
		emitter.Parent = volume
	end
end

local function lantern(site: Site, parent: Instance, p: Vector3, color: Color3, lit: boolean)
	local model = Instance.new("Model")
	model.Name = "PathLantern"
	model.Parent = parent
	block(model, "Post", Vector3.new(0.7, 8, 0.7), CFrame.new(p + Vector3.yAxis * 3.9), BARK, Enum.Material.Wood)
	block(
		model,
		"Arm",
		Vector3.new(2.6, 0.45, 0.45),
		CFrame.new(p + Vector3.new(0.9, 7.6, 0)),
		BARK,
		Enum.Material.Wood,
		false
	)
	local lamp = block(
		model,
		"Lamp",
		Vector3.new(1.1, 1.4, 1.1),
		CFrame.new(p + Vector3.new(1.7, 6.6, 0)),
		color,
		Enum.Material.Neon,
		false
	)
	block(
		model,
		"LampCap",
		Vector3.new(1.5, 0.3, 1.5),
		CFrame.new(p + Vector3.new(1.7, 7.4, 0)),
		Color3.fromHex("3a3540"),
		nil,
		false
	)
	if lit then
		light(lamp, color, 30)
	end
	table.insert(site.taken, { p = p, r = 2 })
end

local function lanternsAlongPaths(site: Site, spacing: number, color: Color3)
	local folder = group(site, "Lanterns")
	local index = 0
	for _, path in site.paths do
		local along = flat(path.b - path.a)
		local side = Vector3.new(-along.Unit.Z, 0, along.Unit.X)
		for distance = spacing, along.Magnitude - 8, spacing do
			index += 1
			local p = path.a + along.Unit * distance + side * (if index % 2 == 0 then 7.5 else -7.5)
			local spot = freeAt({
				isle = site.isle,
				folder = site.folder,
				rng = site.rng,
				paths = {},
				taken = site.taken,
				kinds = site.kinds,
				ground = site.ground,
				others = site.others,
			}, p.X, p.Z, 1)
			if spot then
				lantern(site, folder, spot, color, index % 2 == 0)
			end
		end
	end
end

local function polar(isle: Isle, degrees: number, distance: number): Vector3
	local angle = math.rad(degrees)
	return isle.center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * distance
end

local function decorateClearing(site: Site)
	-- Mare aux lucioles, dans le secteur sans chemin
	local pond = group(site, "FireflyPond")
	local c = polar(site.isle, 122, 62)
	table.insert(site.taken, { p = c, r = 20 })
	for index, size in { Vector3.new(28, 0.5, 16), Vector3.new(16, 0.5, 28), Vector3.new(23, 0.5, 23) } do
		block(
			pond,
			"Bank",
			size + Vector3.new(3, 0, 3),
			CFrame.new(c + Vector3.yAxis * (-0.2 + index * 0.05)),
			Color3.fromHex("8a6a45"),
			Enum.Material.Ground
		)
		local water = block(
			pond,
			"Water",
			size,
			CFrame.new(c + Vector3.yAxis * (0.05 + index * 0.05)),
			Color3.fromHex("4fc3d9"),
			nil,
			false
		)
		water.Reflectance = 0.15
	end
	for index = 1, 14 do
		local angle = index / 14 * 2 * math.pi
		local s = site.rng:NextNumber(1.6, 3)
		block(
			pond,
			"PondStone",
			Vector3.new(s * 1.3, s, s),
			CFrame.new(c + Vector3.new(math.cos(angle) * 17, s * 0.3, math.sin(angle) * 17))
				* CFrame.Angles(0, angle, 0),
			pick(site, STONE)
		)
	end
	for _ = 1, 7 do
		local p = c + Vector3.new(site.rng:NextNumber(-9, 9), 0.52, site.rng:NextNumber(-9, 9))
		block(
			pond,
			"LilyPad",
			Vector3.new(2.2, 0.12, 2.2),
			CFrame.new(p) * CFrame.Angles(0, site.rng:NextNumber(0, 3), 0),
			MOSS,
			nil,
			false
		)
		block(
			pond,
			"LilyFlower",
			Vector3.new(0.7, 0.5, 0.7),
			CFrame.new(p + Vector3.yAxis * 0.3),
			Color3.fromHex("ffd1ec"),
			Enum.Material.Neon,
			false
		)
	end
	scatterPlants(site, "Tree", 26, 5, 0.6, 1, 1.35)
	scatterMushrooms(site, 12, 4, 8, { Color3.fromHex("8f63d1"), Color3.fromHex("d9634f") }, 3)
	scatterPlants(site, "Boulder", 8, 4, 0.3, 0.8, 1.3)
	scatterPlants(site, "Bush", 34, 3.5, 0.4, 0.8, 1.1)
	scatterPlants(site, "Flowers", 110, 2, 0, 0.9, 1.3)
	haze(site, "Fireflies", 7, function(emitter)
		emitter.Rate = 5
		emitter.Lifetime = NumberRange.new(4, 7)
		emitter.Speed = NumberRange.new(0.4, 1.4)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.LightEmission = 1
		emitter.Color = ColorSequence.new(Color3.fromHex("e8ff7a"))
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.3, 0.35),
			NumberSequenceKeypoint.new(1, 0),
		})
	end, Vector3.new(60, 9, 60))
end

local function column(site: Site, parent: Instance, p: Vector3, height: number)
	local model = Instance.new("Model")
	model.Name = "RuinColumn"
	model.Parent = parent
	block(model, "Base", Vector3.new(4.4, 1.2, 4.4), CFrame.new(p + Vector3.yAxis * 0.5), STONE[2])
	local y = 1.1
	while y < height do
		local h = math.min(3.4, height - y)
		block(
			model,
			"Drum",
			Vector3.new(3, h, 3),
			CFrame.new(p + Vector3.new(site.rng:NextNumber(-0.15, 0.15), y + h / 2, site.rng:NextNumber(-0.15, 0.15)))
				* CFrame.Angles(0, math.rad(site.rng:NextNumber(-6, 6)), 0),
			pick(site, STONE)
		)
		y += h
	end
	block(
		model,
		"Moss",
		Vector3.new(3.5, 0.7, 3.5),
		CFrame.new(p + Vector3.yAxis * (y + 0.1)),
		MOSS,
		Enum.Material.Grass
	)
end

-- Arche au-dessus d'un chemin : passage de 13 de large et 13 de haut
local function arch(site: Site, parent: Instance, p: Vector3, along: Vector3)
	local model = Instance.new("Model")
	model.Name = "RuinArch"
	model.Parent = parent
	local frame = CFrame.lookAt(p, p + along)
	for _, side in { -1, 1 } do
		block(model, "ArchBase", Vector3.new(4.4, 1.6, 4.4), frame * CFrame.new(side * 8.6, 0.7, 0), STONE[2])
		for index = 0, 2 do
			block(
				model,
				"ArchPillar",
				Vector3.new(3.2, 4, 3.2),
				frame * CFrame.new(side * 8.6, 3.5 + index * 4, 0),
				STONE[index % 3 + 1]
			)
		end
		table.insert(site.taken, { p = (frame * CFrame.new(side * 8.6, 0, 0)).Position, r = 3 })
	end
	block(model, "Lintel", Vector3.new(21.5, 2.6, 3.8), frame * CFrame.new(0, 14.8, 0), STONE[3])
	block(model, "LintelMoss", Vector3.new(13, 0.6, 4.2), frame * CFrame.new(-2.5, 16.3, 0), MOSS, Enum.Material.Grass)
	block(
		model,
		"Keystone",
		Vector3.new(2.4, 2, 4.2),
		frame * CFrame.new(0, 14.9, 0),
		Color3.fromHex("7fe8c8"),
		Enum.Material.Neon,
		false
	)
end

local function decorateRuins(site: Site)
	-- Place runique au croisement des chemins, entourée de colonnes brisées (rien sur les chemins)
	local plaza = group(site, "RunePlaza")
	local c = site.isle.center
	for index, size in { Vector3.new(34, 0.6, 18), Vector3.new(18, 0.6, 34), Vector3.new(27, 0.6, 27) } do
		block(
			plaza,
			"PlazaStone",
			size,
			CFrame.new(c + Vector3.yAxis * (-0.1 + index * 0.06)),
			STONE[index],
			Enum.Material.Slate
		)
	end
	for index = 1, 12 do
		local angle = index / 12 * 2 * math.pi
		block(
			plaza,
			"Rune",
			Vector3.new(2.4, 0.12, 0.7),
			CFrame.new(c + Vector3.new(math.cos(angle) * 9, 0.42, math.sin(angle) * 9)) * CFrame.Angles(0, -angle, 0),
			Color3.fromHex("7fe8c8"),
			Enum.Material.Neon,
			false
		)
	end
	table.insert(site.taken, { p = c, r = 17 })
	local columns = group(site, "Columns")
	for index = 1, 14 do
		local p = polar(site.isle, index / 14 * 360, 25)
		local spot = freeAt(site, p.X, p.Z, 2.4)
		if spot then
			table.insert(site.taken, { p = spot, r = 2.6 })
			column(site, columns, spot, site.rng:NextNumber(5, 17))
		end
	end
	local arches = group(site, "Arches")
	for _, path in site.paths do
		local along = flat(path.b - path.a)
		arch(site, arches, Vector3.new(0, c.Y, 0) + flat(path.a + along * 0.58), along.Unit)
	end
	-- Pans de murs, colonnes couchées, blocs tombés
	local walls = group(site, "Walls")
	scatter(site, 9, 7, 0.35, function(p)
		local yaw = CFrame.new(p) * CFrame.Angles(0, site.rng:NextNumber(0, math.pi), 0)
		for index = -2, 2 do
			local h = site.rng:NextNumber(2, 9)
			block(
				walls,
				"RuinWall",
				Vector3.new(2.6, h, 2),
				yaw * CFrame.new(index * 2.6, h / 2 - 0.2, 0),
				pick(site, STONE)
			)
			if h > 5 then
				block(
					walls,
					"WallMoss",
					Vector3.new(2.7, 0.4, 2.2),
					yaw * CFrame.new(index * 2.6, h - 0.1, 0),
					MOSS,
					Enum.Material.Grass,
					false
				)
			end
		end
	end)
	scatter(site, 6, 6, 0.3, function(p)
		local yaw = CFrame.new(p) * CFrame.Angles(0, site.rng:NextNumber(0, math.pi), 0)
		for index = -1, 1 do
			block(
				walls,
				"FallenDrum",
				Vector3.new(3.3, 3, 3),
				yaw * CFrame.new(index * 3.7, 1.2, 0) * CFrame.Angles(math.rad(site.rng:NextNumber(-12, 12)), 0, 0),
				pick(site, STONE)
			)
		end
	end)
	scatterPlants(site, "Tree", 14, 5, 0.65, 1, 1.3)
	scatterMushrooms(site, 6, 3, 5, { Color3.fromHex("4fb8a8") }, 3)
	scatterPlants(site, "Boulder", 12, 4, 0.3, 0.7, 1.2)
	scatterPlants(site, "Bush", 28, 3.5, 0.35, 0.8, 1.1)
	scatterPlants(site, "Flowers", 45, 2, 0.1, 0.9, 1.2)
end

local function decorateDarkWood(site: Site)
	-- Souche géante creuse, dans le secteur sans chemin
	local stump = group(site, "HollowStump")
	local away = Vector3.zero
	for _, path in site.paths do
		away -= flat(path.a + path.b - site.isle.center * 2).Unit
	end
	local c = site.isle.center + away.Unit * 50
	table.insert(site.taken, { p = c, r = 15 })
	for index = 0, 11 do
		if index == 0 then
			continue -- ouverture vers le centre de l'île
		end
		local angle = math.atan2(-away.Z, -away.X) + index / 12 * 2 * math.pi
		local h = 9 + 5 * math.abs(math.noise(index * 0.7, 3.3)) + index % 3
		local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local wall = CFrame.lookAt(c + direction * 9.5, c)
		block(
			stump,
			"Trunk",
			Vector3.new(5.4, h, 2.4),
			wall * CFrame.new(0, h / 2 - 0.3, 0),
			BARK:Lerp(Color3.fromHex("6b4a2e"), index % 3 * 0.3),
			Enum.Material.Wood
		)
		if index % 3 == 1 then
			block(stump, "Root", Vector3.new(2.2, 2.4, 7), wall * CFrame.new(0, 0.7, 4), BARK, Enum.Material.Wood)
		end
		if index % 2 == 0 then
			block(
				stump,
				"Moss",
				Vector3.new(5.6, 0.6, 2.8),
				wall * CFrame.new(0, h - 0.1, 0),
				MOSS,
				Enum.Material.Grass,
				false
			)
		end
	end
	local heart = block(
		stump,
		"StumpGlow",
		Vector3.new(7, 0.3, 7),
		CFrame.new(c + Vector3.yAxis * 0.1),
		Color3.fromHex("8a6bff"),
		Enum.Material.Neon,
		false
	)
	light(heart, heart.Color, 32)
	lanternsAlongPaths(site, 24, Color3.fromHex("9ad0ff"))
	scatterPlants(site, "Tree", 34, 5.5, 0.35, 1.4, 2)
	scatterPlants(site, "Pine", 18, 5, 0.45, 1.4, 2)
	scatterMushrooms(site, 18, 3, 9, { Color3.fromHex("6a4fd1"), Color3.fromHex("3f8fd9") }, 3)
	scatterPlants(site, "Boulder", 10, 4, 0.2, 0.8, 1.4)
	scatterPlants(site, "Bush", 30, 3.5, 0.2, 0.8, 1.2)
	haze(site, "GroundMist", 6, function(emitter)
		emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
		emitter.Rate = 2
		emitter.Lifetime = NumberRange.new(8, 12)
		emitter.Speed = NumberRange.new(0.3, 0.8)
		emitter.Color = ColorSequence.new(Color3.fromHex("8f86c9"))
		emitter.Size = NumberSequence.new(12, 18)
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.88),
			NumberSequenceKeypoint.new(1, 1),
		})
	end, Vector3.new(60, 2, 60))
end

local function decorateMotherTree(site: Site)
	lanternsAlongPaths(site, 30, Color3.fromHex("ffd98a"))
	scatterPlants(site, "Tree", 24, 5, 0.6, 1.1, 1.6)
	scatterMushrooms(site, 12, 4, 8, { Color3.fromHex("4fd0c8"), Color3.fromHex("a06be0") }, 3)
	scatterPlants(site, "Boulder", 8, 4, 0.4, 0.8, 1.3)
	scatterPlants(site, "Bush", 36, 3.5, 0.4, 0.8, 1.1)
	scatterPlants(site, "Flowers", 70, 2, 0.2, 0.9, 1.3)
end

local DECORATE: { [string]: (Site) -> () } = {
	Clearing = decorateClearing,
	Ruins = decorateRuins,
	DarkWood = decorateDarkWood,
	MotherTree = decorateMotherTree,
}

-- Chemins d'une île : du bout de chaque pont (et de la dalle d'entrée) au centre ; Arbre-mère : au pied de l'escalier
local function pathsOf(isle: Isle): { Segment }
	local root = world() :: any
	local goal = isle.center
	if isle.id == "MotherTree" then
		local box, size = root.Island.MotherTree.Stairs:GetBoundingBox()
		local toward = flat(isle.center - box.Position)
		goal = if toward.Magnitude > 1 then box.Position else isle.center
		goal = Vector3.new(goal.X - size.X / 2 - 4, isle.center.Y, goal.Z)
	end
	local result: { Segment } = {}
	local function add(from: Vector3)
		table.insert(result, { a = Vector3.new(from.X, isle.center.Y, from.Z), b = goal, clear = 5, taper = 0 })
	end
	for _, bridge in root.Island.Bridges:GetChildren() do
		if string.find(bridge.Name, isle.id, 1, true) then
			local a, b = bridgeEnds(bridge)
			add(if flat(a - isle.center).Magnitude < flat(b - isle.center).Magnitude then a else b)
		end
	end
	if isle.id == "Clearing" then
		add(root.EntryPad.Position)
	end
	return result
end

function Forest.buildDecor(options: { replace: boolean?, only: string? }?): { [string]: number }
	local result: { [string]: number } = {}
	local kinds = samples()
	for index, isle in readIsles() do
		if options and options.only and options.only ~= isle.id then
			continue
		end
		local existing = isle.model:FindFirstChild("Decor")
		if existing then
			assert(
				options and options.replace,
				`Isle_{isle.id}.Decor existe déjà : passer replace = true pour refaire`
			)
			existing:Destroy()
		end
		local folder = Instance.new("Model")
		folder.Name = "Decor"
		local ground = RaycastParams.new()
		ground.FilterType = Enum.RaycastFilterType.Include
		ground.FilterDescendantsInstances = { (isle.model :: any).Top }
		local root = world() :: any
		local others = OverlapParams.new()
		others.FilterType = Enum.RaycastFilterType.Include
		others.FilterDescendantsInstances =
			{ root.Island.MotherTree, root.Island.Bridges, root.EntryPad, root.ReturnPortalSpot, root.Parkour }
		local site: Site = {
			isle = isle,
			folder = folder,
			rng = Random.new(700 + index),
			paths = pathsOf(isle),
			taken = {},
			kinds = kinds,
			ground = ground,
			others = others,
		}
		if isle.id == "Clearing" then
			table.insert(site.taken, { p = root.EntryPad.Position, r = 23 })
			table.insert(site.taken, { p = root.ReturnPortalSpot.Position, r = 14 })
		end
		DECORATE[isle.id](site)
		buildPaths(site)
		folder.Parent = isle.model
		result[isle.id] = countParts(folder)
		task.wait()
	end
	return result
end

return Forest
