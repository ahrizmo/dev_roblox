--!strict
-- Collines autour des bases individuelles, dans le style du hub (demande du porteur du projet le 22/12/2026 :
-- « les mêmes collines que le hub ») : relief en Smooth Terrain (herbe animée, roche sur les pentes raides et les hauteurs)
-- de chaque côté des parcelles 1 à 8 et derrière les falaises des grottes, puis végétation clonée depuis
-- Workspace.Map.Hub.HillVegetation (arbres, sapins, buissons, fleurs, rochers) dans Workspace.Map.Bases.HillVegetation.
-- Outil de construction, PAS mappé par Rojo : rien ne tourne en jeu. Lancement dans Studio (Edit) via le MCP :
--   require(<ce module>).build()                    -- refuse si la végétation existe déjà
--   require(<ce module>).build({ replace = true })   -- efface le terrain de la zone et la végétation, puis refait tout
-- Toujours identique : bruit et tirages à graine fixe.

local Workspace = game:GetService("Workspace")

local Hills = {}

local GY = 0.25 -- dessus du champ des bases
local EDGE_X = 240 -- bord extérieur des parcelles 1 et 8
local OUTER_X = 320 -- fin des collines latérales (vide au-delà)
local BACK_Z = -540 -- arrière des falaises des grottes
local OUTER_Z = -580 -- fin des collines du fond
local SOUTH_Z = -214 -- bout côté hub des collines latérales
local RES = 4
local SEED = 4242
local DISPLAY_OFFSET = 2 -- le terrain s'affiche ~2 studs au-dessus de l'occupation écrite (relevé du hub)

local REGION_MIN = Vector3.new(-OUTER_X, -48, OUTER_Z)
local REGION_MAX = Vector3.new(OUTER_X, 64, SOUTH_Z + 2)

local function smoothstep(t: number): number
	local c = math.clamp(t, 0, 1)
	return c * c * (3 - 2 * c)
end

-- Hauteur visible au-dessus de GY et fond de la masse (nil = pas de terrain)
local function column(x: number, z: number): (number?, number?)
	if math.abs(x) > OUTER_X or z < OUTER_Z or z > SOUTH_Z then
		return nil, nil
	end
	local noise = math.noise(x / 38, z / 38, 1.7) * 9 + math.noise(x / 95, z / 95, 4.2) * 8
	local height: number? = nil
	local bottom: number? = nil
	local d = math.abs(x) - EDGE_X
	if d >= 0 then
		-- Collines latérales : plat contre le muret des parcelles, puis grandes collines jusqu'aux montagnes du bord
		local s = smoothstep((d - 4) / 70)
		local h = 3 * s + 22 * s * s + noise * s
		local taper = math.clamp((SOUTH_Z - z) / 30, 0.3, 1) -- moins haut côté hub
		height = math.max(0, h * taper)
		bottom = -40 + 28 * math.clamp(d / (OUTER_X - EDGE_X), 0, 1)
	end
	local e = BACK_Z - z
	if e >= 0 then
		-- Collines du fond : démarrent à hauteur du dessus des falaises (GY + 24), montent vers le bord
		local s = smoothstep(e / 36)
		local h = 18 + 16 * s + noise * 0.7
		if height == nil or h > height then
			height = h
		end
		local b = -40 + 28 * math.clamp(e / (BACK_Z - OUTER_Z), 0, 1)
		bottom = if bottom then math.max(bottom, b) else b
	end
	return height, bottom
end

local function clearVegetation(options: { replace: boolean? }?): Instance
	local map = Workspace:FindFirstChild("Map")
	assert(map, "Workspace.Map introuvable")
	local bases = map:FindFirstChild("Bases")
	assert(bases, "Workspace.Map.Bases introuvable")
	local old = bases:FindFirstChild("Hills") -- anciennes collines en blocs (remplacées)
	if old then
		old:Destroy()
	end
	local existing = bases:FindFirstChild("HillVegetation")
	if existing then
		assert(options and options.replace, "HillVegetation existe déjà : passer replace = true pour refaire")
		existing:Destroy()
	end
	return bases
end

local function writeTerrain(): number
	local terrain = Workspace.Terrain
	local region = Region3.new(REGION_MIN, REGION_MAX):ExpandToGrid(RES)
	local materials, occupancy = terrain:ReadVoxels(region, RES)
	local size = occupancy.Size
	local origin = region.CFrame.Position - region.Size / 2
	local filled = 0
	for ix = 1, size.X do
		local x = origin.X + (ix - 0.5) * RES
		for iz = 1, size.Z do
			local z = origin.Z + (iz - 0.5) * RES
			local h, bottom = column(x, z)
			-- pente : écart de hauteur avec les voisins
			local slope = 0
			if h then
				for _, offset in
					{ Vector2.new(RES, 0), Vector2.new(-RES, 0), Vector2.new(0, RES), Vector2.new(0, -RES) }
				do
					local hn = column(x + offset.X, z + offset.Y)
					if hn then
						slope = math.max(slope, math.abs(hn - h) / RES)
					end
				end
			end
			for iy = 1, size.Y do
				local y0 = origin.Y + (iy - 1) * RES
				local value = 0
				local material = Enum.Material.Air
				if h and bottom then
					local top = GY + h - DISPLAY_OFFSET
					value = math.clamp((top - y0) / RES, 0, 1) * math.clamp((y0 + RES - bottom) / RES, 0, 1)
					if value > 0 then
						local surface = y0 + RES >= top - 1
						if surface and slope <= 1.1 and h <= 32 then
							material = Enum.Material.Grass
						elseif y0 + RES >= top - 6 and slope <= 1.1 and h <= 32 then
							material = Enum.Material.Ground
						else
							material = Enum.Material.Rock
						end
						filled += 1
					end
				end
				occupancy[ix][iy][iz] = value
				materials[ix][iy][iz] = material
			end
		end
	end
	terrain:WriteVoxels(region, RES, materials, occupancy)
	return filled
end

-- Gabarits pris dans la végétation du hub, rangés par sorte (Tree, Pine, Bush, Flowers, Boulder)
local function samples(): { [string]: { Instance } }
	local source = Workspace.Map.Hub:FindFirstChild("HillVegetation")
	assert(
		source,
		"Hub.HillVegetation introuvable : retirée avec l'ancien hub, la reprendre dans assets/map-backups/Hub_v1_quarters.rbxm"
	)
	local out: { [string]: { Instance } } = {}
	for _, child in source:GetChildren() do
		local kind = string.gsub(child.Name, "%d+$", "")
		out[kind] = out[kind] or {}
		table.insert(out[kind], child)
	end
	return out
end

local function place(template: Instance, parent: Instance, hit: Vector3, yaw: number, sink: number)
	local copy = template:Clone()
	if copy:IsA("Model") then
		local cf, size = copy:GetBoundingBox()
		local pivot = copy:GetPivot()
		local bottom = cf.Position - Vector3.new(0, size.Y / 2, 0)
		local offset = pivot.Position - bottom
		copy:PivotTo(CFrame.new(hit + offset - Vector3.new(0, sink, 0)) * CFrame.Angles(0, yaw, 0))
	elseif copy:IsA("BasePart") then
		copy.CFrame = CFrame.new(hit + Vector3.new(0, copy.Size.Y / 2 - sink, 0)) * CFrame.Angles(0, yaw, 0)
	end
	copy.Parent = parent
end

local function plantVegetation(parent: Instance): { [string]: number }
	local kinds = samples()
	local rng = Random.new(SEED)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local counts: { [string]: number } = { Tree = 0, Pine = 0, Bush = 0, Flowers = 0, Boulder = 0 }
	local trees: { Vector3 } = {}
	local function farFromTrees(p: Vector3, distance: number): boolean
		for _, t in trees do
			if (Vector3.new(t.X - p.X, 0, t.Z - p.Z)).Magnitude < distance then
				return false
			end
		end
		return true
	end
	for _ = 1, 1400 do
		local x = rng:NextNumber(-OUTER_X + 2, OUTER_X - 2)
		local z = rng:NextNumber(OUTER_Z + 2, SOUTH_Z - 2)
		local d = math.abs(x) - EDGE_X
		local e = BACK_Z - z
		-- rien contre les parcelles (muret, falaise) ni hors des collines
		if (d >= 8 or e >= 6) and column(x, z) ~= nil then
			local result = Workspace:Raycast(Vector3.new(x, 120, z), Vector3.new(0, -220, 0), params)
			if result and result.Normal.Y > 0.55 then
				local p = result.Position
				local kind: string
				if result.Material == Enum.Material.Rock then
					kind = if rng:NextNumber() < 0.15 and p.Y > 26 then "Pine" else "Boulder"
				else
					local roll = rng:NextNumber()
					kind = if roll < 0.16 then "Tree" elseif roll < 0.6 then "Bush" else "Flowers"
				end
				local limits = { Tree = 34, Pine = 6, Bush = 95, Flowers = 75, Boulder = 24 }
				local list = kinds[kind]
				if list and counts[kind] < limits[kind] then
					local big = kind == "Tree" or kind == "Pine"
					if not big or farFromTrees(p, 16) then
						place(
							list[rng:NextInteger(1, #list)],
							parent,
							p,
							rng:NextNumber(0, math.pi * 2),
							if big then 0.6 else 0.2
						)
						counts[kind] += 1
						if big then
							table.insert(trees, p)
						end
					end
				end
			end
		end
	end
	return counts
end

function Hills.build(
	options: { replace: boolean? }?
): { voxels: number, vegetation: { [string]: number }, parts: number }
	local bases = clearVegetation(options)
	local voxels = writeTerrain()
	task.wait(1) -- le terrain écrit n'est touché par les rayons qu'après une mise à jour
	local folder = Instance.new("Model")
	folder.Name = "HillVegetation"
	local counts = plantVegetation(folder)
	folder.Parent = bases
	local parts = 0
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		end
	end
	return { voxels = voxels, vegetation = counts, parts = parts }
end

return Hills
