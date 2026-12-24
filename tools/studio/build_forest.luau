--!strict
-- Générateur du sol de la Forêt enchantée (Workspace.Map.Worlds.EnchantedForest). Outil de construction, PAS mappé par Rojo.
-- Lancement (Studio, Edit) : ajouter temporairement ce fichier et build_forest_decor.luau dans default.project.json sous
-- ServerStorage, puis `local Forest = require(game.ServerStorage.ForestTool:Clone())` :
--   Forest.buildGround()  -- remplace Island : grande île à 3 niveaux, Bois sombre, Sanctuaire, escaliers, ponts-racines
--   Forest.clearTerrain() -- efface l'ancien terrain et l'ancienne herbe de la zone
--   Forest.separate()     -- après le décor, à relancer jusqu'à 0 : resserre les dernières faces confondues
--   Forest.audit()        -- relevé des faces confondues
-- Ensuite : build_forest_decor.luau (décor), puis build_forest_grass.luau (herbe animée).
-- Copie de l'ancienne Forêt (4 îles en boucle) : assets/map-backups/EnchantedForest_v2_loop_islands.rbxm.
--
-- Repère : z = distance depuis le bout du parcours, x = vers la droite en arrivant, y = hauteur absolue.
-- Le sol est une grille de cases de 15 studs, fusionnées en grandes dalles ; seules les falaises gardent leurs blocs.

local Workspace = game:GetService("Workspace")

local CELL = 15
local I_MIN, I_MAX, K_MIN, K_MAX = -30, 34, -4, 52
local MARGIN = 22 -- sol ajouté autour du disque où vivent les monstres (falaises et rebords compris)

type Isle = { id: string, label: string, tier: string, x: number, z: number, r: number, y: number, group: string }
-- Les identifiants sont ceux de ZoneConfig (et des sauvegardes) : ne pas les renommer
local ISLES: { Isle } = {
	{
		id = "Clearing",
		label = "Clairière des lucioles",
		tier = "Beginner",
		x = 0,
		z = 145,
		r = 117,
		y = 12.2,
		group = "Main",
	},
	{
		id = "Ruins",
		label = "Ruines moussues",
		tier = "Intermediate",
		x = -195,
		z = 300,
		r = 95,
		y = 24.2,
		group = "Main",
	},
	{
		id = "DarkWood",
		label = "Bois sombre",
		tier = "Advanced",
		x = 300,
		z = 300,
		r = 100,
		y = 4.2,
		group = "DarkWood",
	},
	{
		id = "MotherTree",
		label = "Île de l'Arbre-mère",
		tier = "Landmark",
		x = 15,
		z = 508,
		r = 140,
		y = 36.2,
		group = "Main",
	},
}
-- Terrasse intermédiaire entre la clairière et l'Arbre-mère, à la hauteur des ruines
local FILLERS = { { x = -60, z = 322, r = 50 }, { x = 30, z = 322, r = 62 } }
-- Îlot satellite, sans monstres
local ISLETS = { { id = "Shrine", x = -290, z = 492, r = 34, y = 30.2 } }
-- Volées de 20 marches de 0,6 × 1,5 : pied en z = foot, haut en z = foot + 30
local STAIRS = {
	{ name = "Stairs_Clearing_Terrace", x = 15, foot = 270, y = 12.2, width = 28 },
	{ name = "Stairs_Terrace_MotherTree", x = 15, foot = 330, y = 24.2, width = 28 },
	{ name = "Stairs_Clearing_Ruins", x = -105, foot = 225, y = 12.2, width = 20 },
}
local BRIDGES = {
	{ "Clearing", "DarkWood" },
	{ "DarkWood", "MotherTree" },
	{ "Ruins", "Shrine" },
	{ "Shrine", "MotherTree" },
}
-- Salle secrète sous l'Arbre-mère : 3 × 3 cases sans dalle, vides jusqu'à ROOM_FLOOR (le décor pose le plancher du tronc)
local HOLLOW = { i0 = 0, i1 = 2, k0 = 36, k1 = 38 }
local ROOM_FLOOR = 11

type Palette = { grass: Color3, cap: { Color3 }, dirt: { Color3 }, mid: { Color3 }, low: { Color3 }, deep: { Color3 } }
local function hex(list: { string }): { Color3 }
	local out = {}
	for _, s in list do
		table.insert(out, Color3.fromHex(s))
	end
	return out
end
-- Les blocs du bas virent au vert : la lueur du vide
local GREEN: Palette = {
	grass = Color3.fromHex("6f9f3c"),
	cap = hex({ "7fa83a", "6b9638", "8cb03f" }),
	dirt = hex({ "6b4a3a", "5d4034", "77543f" }),
	mid = hex({ "6b686e", "5d5a62", "7a7679" }),
	low = hex({ "474a5c", "3c4254", "50556a" }),
	deep = hex({ "2f5f60", "2a5058", "387a6e" }),
}
local PALETTES: { [string]: Palette } = {
	Clearing = GREEN,
	Ruins = {
		grass = Color3.fromHex("688f3d"),
		cap = hex({ "728f3a", "62853a", "839b46" }),
		dirt = GREEN.dirt,
		mid = hex({ "7d7a78", "6c6a6c", "8b8782" }),
		low = GREEN.low,
		deep = GREEN.deep,
	},
	DarkWood = {
		grass = Color3.fromHex("4c7a48"),
		cap = hex({ "4a7547", "3f6846", "557f4c" }),
		dirt = hex({ "4a3350", "3f2b48", "55395c" }),
		mid = hex({ "54436a", "4a3a5e", "604d78" }),
		low = hex({ "3f2d58", "362850", "493566" }),
		deep = hex({ "2f4a62", "2a3f58", "34606e" }),
	},
	MotherTree = {
		grass = Color3.fromHex("78a83c"),
		cap = hex({ "86ad36", "739c36", "98b83e" }),
		dirt = GREEN.dirt,
		mid = hex({ "6e666c", "605860", "7d7476" }),
		low = hex({ "4a4560", "3f3c56", "55506c" }),
		deep = GREEN.deep,
	},
	Shrine = GREEN,
}
local STONE = hex({ "a39d8a", "938e80", "b0a994" })
local MOSS = hex({ "5f8f34", "527f33", "6f9c38" })
local BARK = hex({ "6d4540", "5c3a3a", "7a5046" })

type Cell = { i: number, k: number, y: number, owner: string, group: string, e: number, rim: boolean }

local Forest = {}

local function world(): any
	return (Workspace :: any).Map.Worlds.EnchantedForest
end

local function isHollow(i: number, k: number): boolean
	return i >= HOLLOW.i0 and i <= HOLLOW.i1 and k >= HOLLOW.k0 and k <= HOLLOW.k1
end

local function frameOf(bridge: Instance): CFrame
	local hub: Vector3 = bridge:GetAttribute("HubEnd") :: any
	local isle: Vector3 = bridge:GetAttribute("IslandEnd") :: any
	local dir = (Vector3.new(isle.X, 0, isle.Z) - Vector3.new(hub.X, 0, hub.Z)).Unit
	return CFrame.lookAt(Vector3.new(isle.X, 0, isle.Z), Vector3.new(isle.X, 0, isle.Z) + dir)
end

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function model(parent: Instance?, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function key(i: number, k: number): string
	return `{i},{k}`
end

-- Bord irrégulier, toujours le même pour un disque donné
local function inDisc(x: number, z: number, cx: number, cz: number, r: number, wobble: number): boolean
	local dx, dz = x - cx, z - cz
	-- Avancées franches vers l'extérieur, creux limités (le disque des monstres reste entier)
	local n = math.max(-7, math.noise(x / 46 + cx * 0.13, z / 46 + cz * 0.17, 8.4) * 2 * wobble)
	return dx * dx + dz * dz < (r + n) ^ 2
end

-- Sol plat réservé aux monstres : ni rocher, ni autre niveau
local function isCore(x: number, z: number, isle: Isle): boolean
	return (x - isle.x) ^ 2 + (z - isle.z) ^ 2 < (isle.r + 8) ^ 2
end

-- Hauteur des rochers moussus au bord des îles (0 = pas de rocher), par paliers de 5 studs
local function mesaHeight(x: number, z: number, e: number): number
	if e > 3 then
		return 0
	end
	for _, isle in ISLES do
		if isCore(x, z, isle) then
			return 0
		end
	end
	local n = math.noise(x / 55 - 3.7, z / 55 + 6.1, 2.9) + 0.06
	return if n <= 0 then 0 else math.min(5, math.ceil(n * 10)) * 5
end

-- Passage de plain-pied entre la terrasse et les ruines
local function onTerraceWalk(x: number, z: number): boolean
	return x > -195 and x < 38 and math.abs(z - 322.5) < 23
end

local function classify(x: number, z: number): (number?, string, string)
	-- Couloirs des escaliers : limites de niveaux droites
	if math.abs(x - 15) < 23 and z > 255 and z < 390 then
		if z < 300 then
			return 12.2, "Clearing", "Main"
		end
		return if z < 360 then 24.2 else 36.2, if z < 360 then "Ruins" else "MotherTree", "Main"
	end
	if math.abs(x + 105) < 23 and z > 210 and z < 285 then
		return if z < 255 then 12.2 else 24.2, if z < 255 then "Clearing" else "Ruins", "Main"
	end
	if onTerraceWalk(x, z) then
		return 24.2, "Ruins", "Main"
	end
	if math.abs(x) < 53 and z > 0 and z < 60 then
		return 12.2, "Clearing", "Main"
	end
	for _, isle in ISLES do
		if isCore(x, z, isle) then
			return isle.y, isle.id, isle.group
		end
	end
	for _, id in { "MotherTree", "Ruins", "Clearing", "DarkWood" } do
		for _, isle in ISLES do
			if isle.id == id and inDisc(x, z, isle.x, isle.z, isle.r + MARGIN, 32) and z > 0 then
				return isle.y, isle.id, isle.group
			end
		end
	end
	for _, f in FILLERS do
		if inDisc(x, z, f.x, f.z, f.r, 6) then
			return 24.2, "Ruins", "Main"
		end
	end
	for _, s in ISLETS do
		if inDisc(x, z, s.x, s.z, s.r, 5) then
			return s.y, s.id, s.id
		end
	end
	return nil, "", ""
end

local NEIGHBOURS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

local function buildCells(): { [string]: Cell }
	local cells: { [string]: Cell } = {}
	for i = I_MIN, I_MAX do
		for k = K_MIN, K_MAX do
			local y, owner, group = classify(i * CELL, (k + 0.5) * CELL)
			if y then
				cells[key(i, k)] = { i = i, k = k, y = y, owner = owner, group = group, e = 0, rim = false }
			end
		end
	end
	-- Pas de morceau détaché : on ne garde que les cases reliées au centre d'une île
	local linked: { [string]: boolean } = {}
	local stack: { Cell } = {}
	for _, list in { ISLES :: { any }, ISLETS :: { any } } do
		for _, s in list do
			table.insert(stack, cells[key(math.round(s.x / CELL), math.floor(s.z / CELL))])
		end
	end
	while #stack > 0 do
		local c = table.remove(stack) :: Cell
		if not linked[key(c.i, c.k)] then
			linked[key(c.i, c.k)] = true
			for _, n in NEIGHBOURS do
				local o = cells[key(c.i + n[1], c.k + n[2])]
				if o and o.group == c.group then
					table.insert(stack, o)
				end
			end
		end
	end
	for id in cells do
		if not linked[id] then
			cells[id] = nil
		end
	end
	-- e = nombre de cases jusqu'au vide (1 = bord)
	local front: { Cell } = {}
	for _, c in cells do
		for _, n in NEIGHBOURS do
			if cells[key(c.i + n[1], c.k + n[2])] == nil then
				c.e = 1
				table.insert(front, c)
				break
			end
		end
	end
	while #front > 0 do
		local nextFront: { Cell } = {}
		for _, c in front do
			for _, n in NEIGHBOURS do
				local o = cells[key(c.i + n[1], c.k + n[2])]
				if o and o.e == 0 then
					o.e = c.e + 1
					table.insert(nextFront, o)
				end
			end
		end
		front = nextFront
	end
	return cells
end

-- Regroupe les cases retenues en rectangles, une pièce par rectangle
local function merge(cells: { [string]: Cell }, keep: (Cell) -> string?, emit: (string, Cell, number, number) -> ())
	local used: { [string]: boolean } = {}
	for k = K_MIN, K_MAX do
		for i = I_MIN, I_MAX do
			local c = cells[key(i, k)]
			local tag = c and keep(c)
			if c == nil or tag == nil or used[key(i, k)] then
				continue
			end
			local function free(ii: number, kk: number): boolean
				local o = cells[key(ii, kk)]
				return o ~= nil and not used[key(ii, kk)] and keep(o) == tag
			end
			local w = 1
			while free(i + w, k) do
				w += 1
			end
			local l = 1
			while true do
				local full = true
				for ii = i, i + w - 1 do
					if not free(ii, k + l) then
						full = false
						break
					end
				end
				if not full then
					break
				end
				l += 1
			end
			for ii = i, i + w - 1 do
				for kk = k, k + l - 1 do
					used[key(ii, kk)] = true
				end
			end
			emit(tag, c, w, l)
		end
	end
end

local function find(id: string): any
	for _, s in ISLES do
		if s.id == id then
			return s
		end
	end
	for _, s in ISLETS do
		if s.id == id then
			return s
		end
	end
	error(id)
end

-- Bout d'un pont : dernier point au sol en partant du centre d'une île vers l'autre
local function shore(cells: { [string]: Cell }, from: any, to: any): Vector2
	local a, b = Vector2.new(from.x, from.z), Vector2.new(to.x, to.z)
	local dir = (b - a).Unit
	local last = a
	for d = 0, (b - a).Magnitude do
		local p = a + dir * d
		local c = cells[key(math.round(p.X / CELL), math.floor(p.Y / CELL))]
		if c and c.group == from.group or c and c.group == from.id then
			last = p
		end
	end
	return last
end

-- Pont vivant : un tablier d'écorce entre deux racines qui ondulent, amarrées à des bornes moussues
local function buildRootBridge(parent: Instance, at: any, name: string, a: Vector3, b: Vector3, rng: Random)
	local m = model(parent, name)
	local length = Vector3.new(b.X - a.X, 0, b.Z - a.Z).Magnitude
	local bulge = if math.abs(b.Y - a.Y) > 15 then 0 else 2.5
	local spans = math.ceil(length / 8)
	local function point(t: number): Vector3
		local p = a:Lerp(b, t)
		return at(p.X, p.Y + bulge * 4 * t * (1 - t), p.Z).Position
	end
	local dirA, dirB = at(a.X, 0, a.Z).Position, at(b.X, 0, b.Z).Position
	local side = CFrame.lookAt(dirA, dirB).RightVector
	local function rail(t: number, s: number, phase: number): Vector3
		local swell = math.sin(t * math.pi) * 0.8
		return point(t)
			+ side * s * (5 + swell + math.sin(t * 17 + phase) * 0.5)
			+ Vector3.new(0, 1.3 + math.sin(t * 23 + phase * 2) * 0.9, 0)
	end
	local function link(
		n: string,
		p: Vector3,
		q: Vector3,
		w: number,
		h: number,
		color: Color3,
		mat: Enum.Material
	): Part
		return part(m, n, Vector3.new(w, h, (q - p).Magnitude + w * 0.35), CFrame.lookAt((p + q) / 2, q), color, mat)
	end
	for n = 1, spans do
		local t0, t1 = (n - 1) / spans, n / spans
		local p, q = point(t0), point(t1)
		local cf = CFrame.lookAt((p + q) / 2, q)
		local len = (q - p).Magnitude
		part(
			m,
			"Deck",
			Vector3.new(9.4 - n % 2 * 0.15, 1.4, len + 0.1),
			cf * CFrame.new(0, -0.7 - n % 2 * 0.06, 0), -- planches décalées : pas de faces confondues
			BARK[n % 3 + 1],
			Enum.Material.Wood
		)
		local pad = part(
			m,
			"MossPad",
			Vector3.new(rng:NextNumber(3, 6), 0.3, len * rng:NextNumber(0.4, 0.8)),
			cf * CFrame.new(rng:NextNumber(-1.5, 1.5), 0, rng:NextNumber(-1, 1)),
			MOSS[n % 3 + 1],
			Enum.Material.Grass
		)
		pad.CanCollide = false
		for _, s in { -1, 1 } do
			link("RootRail", rail(t0, s, s), rail(t1, s, s), 1.9, 1.9, BARK[(n + s) % 3 + 1], Enum.Material.Wood)
			local low = Vector3.new(0, -3.2, 0)
			local r = link(
				"RootUnder",
				rail(t0, s, 2) * 1 + low,
				rail(t1, s, 2) + low,
				2.4,
				2,
				BARK[(n + 1) % 3 + 1],
				Enum.Material.Wood
			)
			r.CanCollide = false
		end
		if n % 2 == 0 then
			local s = if n % 4 == 0 then 1 else -1
			local drop = rng:NextNumber(5, 14)
			local v = part(
				m,
				"Vine",
				Vector3.new(0.4, drop, 0.4),
				CFrame.new(rail(t1, s, 2) - Vector3.new(0, 3.6 + drop / 2, 0)),
				MOSS[2],
				Enum.Material.Grass
			)
			v.CanCollide = false
		end
	end
	for _, e in { { dirA, a }, { dirB, b } } do
		for _, s in { -1, 1 } do
			local foot = e[1] + side * s * 7.2 + Vector3.new(0, e[2].Y, 0)
			local cf = CFrame.lookAt(foot, foot + (dirB - dirA))
			part(m, "Pillar", Vector3.new(3, 9, 3), cf * CFrame.new(0, 2.5, 0), STONE[1], Enum.Material.Slate)
			part(m, "PillarCap", Vector3.new(3.8, 0.9, 3.8), cf * CFrame.new(0, 7.4, 0), STONE[3], Enum.Material.Slate)
			part(
				m,
				"PillarMoss",
				Vector3.new(3.3, 0.5, 2.6),
				cf * CFrame.new(0.2, 8, 0.3),
				MOSS[1],
				Enum.Material.Grass
			)
		end
	end
end

function Forest.buildGround(): string
	local w = world()
	local frame = frameOf(w.Parkour)
	local function at(x: number, y: number, z: number): CFrame
		return frame * CFrame.new(x, y, -z)
	end
	local rng = Random.new(1222)
	local cells = buildCells()

	local root = model(nil, "Island")
	root.WorldPivot = at(15, 12.2, 300)
	root:SetAttribute("Frame", frame)
	root:SetAttribute("TopY", 12.2)
	local tops: { [string]: Model }, cliffs: { [string]: Model }, unders: { [string]: Model } = {}, {}, {}
	local function register(id: string, name: string)
		local m = model(root, name)
		tops[id], cliffs[id], unders[id] = model(m, "Top"), model(m, "Cliffs"), model(m, "Underside")
		return m
	end
	for _, isle in ISLES do
		local m = register(isle.id, "Isle_" .. isle.id)
		m:SetAttribute("Label", isle.label)
		m:SetAttribute("Tier", isle.tier)
		m:SetAttribute("TopY", isle.y)
		m:SetAttribute("LocalCenter", Vector2.new(isle.x, isle.z))
		m:SetAttribute("CenterWorld", at(isle.x, isle.y, isle.z).Position)
		-- WorldAreas mesure jusqu'à Radius + 10 puis retire 4 : les monstres restent à `r` du centre
		m:SetAttribute("Radius", isle.r - 6)
	end
	for _, islet in ISLETS do
		local m = register(islet.id, "Islet_" .. islet.id)
		m:SetAttribute("TopY", islet.y)
		-- Emprise lue par SkyController (ciel et musique du monde)
		m:SetAttribute("CenterWorld", at(islet.x, islet.y, islet.z).Position)
		m:SetAttribute("Radius", islet.r)
	end

	-- Bouts des ponts : pas de rebord à cet endroit
	local ends: { { p: Vector2, from: Vector2 } } = {}
	local spans = {}
	for _, pair in BRIDGES do
		local a, b = find(pair[1]), find(pair[2])
		local p, q = shore(cells, a, b), shore(cells, b, a)
		local dir = (q - p).Unit
		p, q = p - dir * 3, q + dir * 3
		table.insert(ends, { p = p, from = Vector2.new(a.x, a.z) })
		table.insert(ends, { p = q, from = Vector2.new(b.x, b.z) })
		table.insert(spans, {
			name = `Bridge_{pair[1]}_{pair[2]}`,
			a = Vector3.new(p.X, a.y + 0.15, p.Y),
			b = Vector3.new(q.X, b.y + 0.15, q.Y),
		})
	end
	local function open(c: Cell): boolean
		local x, z = c.i * CELL, (c.k + 0.5) * CELL
		if math.abs(c.i) <= 2 and z < 60 or onTerraceWalk(x, z) then
			return true
		end
		for _, s in STAIRS do
			if math.abs(x - s.x) < 23 and z > s.foot - 15 and z < s.foot + 60 then
				return true
			end
		end
		-- et un passage dégagé entre le centre de l'île et le pont
		for _, e in ends do
			local along = e.p - e.from
			local t = math.clamp((Vector2.new(x, z) - e.from):Dot(along) / along:Dot(along), 0, 1)
			if (Vector2.new(x, z) - e.from - along * t).Magnitude < 17 then
				return true
			end
		end
		return false
	end

	-- 1. Falaises : une colonne de blocs par case au bord du vide ou d'un niveau plus bas
	local depthOf = { Main = 1, DarkWood = 0.85, Shrine = 0.55 }
	local columns = 0
	for k = K_MIN, K_MAX do
		for i = I_MIN, I_MAX do
			local c = cells[key(i, k)]
			if c == nil then
				continue
			end
			local pal = PALETTES[c.owner]
			local lowest = c.y
			for _, n in NEIGHBOURS do
				local o = cells[key(i + n[1], k + n[2])]
				if o then
					lowest = math.min(lowest, o.y)
				end
			end
			local x, z = i * CELL, (k + 0.5) * CELL
			local mesa = if open(c) or c.group == "Shrine" then 0 else mesaHeight(x, z, c.e)
			if c.e > 1 and lowest == c.y and mesa == 0 then
				continue
			end
			c.rim = not open(c)
			columns += 1
			local scale = (depthOf :: any)[c.group]
			-- Deux colonnes voisines n'ont jamais la même largeur ni la même hauteur : aucune face confondue
			local slot = i % 3 + 3 * (k % 3)
			local wide = CELL + 0.3 + slot * 0.18
			local function snap(v: number): number
				return c.y + math.floor((v - c.y) / 0.6) * 0.6 + 0.06 + slot * 0.06
			end
			local function block(
				name: string,
				top: number,
				bottom: number,
				colors: { Color3 },
				s: number,
				mat: Enum.Material
			)
				part(
					cliffs[c.owner],
					name,
					Vector3.new(s, top - bottom, s),
					at(x, (top + bottom) / 2, z),
					colors[rng:NextInteger(1, #colors)],
					mat
				)
			end
			local bodyTop = c.y - 2
			local capTop: number? = nil
			if mesa > 0 then
				-- le bord descend d'un palier ou deux : silhouette en escalier
				capTop = snap(
					c.y
						+ math.max(4, mesa - (if c.e == 1 then rng:NextInteger(0, 2) * 4 else 0))
						+ rng:NextNumber(0, 2.5)
				)
			elseif c.rim then
				capTop = snap(
					c.y
						+ (
							if c.e > 1
								then rng:NextNumber(0.6, 1.7)
								elseif rng:NextNumber() < 0.16 then rng:NextNumber(4, 7.5)
								else rng:NextNumber(0.4, 3)
						)
				)
			end
			if capTop then
				bodyTop = snap(c.y - rng:NextNumber(3.5, 7))
				local turf = capTop - rng:NextNumber(1.8, 2.8)
				block("Turf", capTop, turf, pal.cap, wide + 0.45, Enum.Material.Grass)
				if mesa > 0 then
					block("Boulder", turf, bodyTop, pal.mid, wide - 0.45, Enum.Material.Slate)
				else
					block("Dirt", turf, bodyTop, pal.dirt, wide - 0.45, Enum.Material.Ground)
				end
			end
			if c.e > 1 then
				block("Ledge", bodyTop, snap(lowest - 3), pal.mid, wide, Enum.Material.Slate)
			else
				local b1 = snap(c.y - rng:NextNumber(14, 30) * math.max(scale, 0.7))
				local b2 = snap(b1 - rng:NextNumber(16, 38) * scale)
				block("Cliff", bodyTop, b1, pal.mid, wide, Enum.Material.Slate)
				block("Cliff", b1, b2, pal.low, wide - 0.63, Enum.Material.Slate)
				if rng:NextNumber() < 0.75 then
					block(
						"Cliff",
						b2,
						b2 - rng:NextNumber(10, 34) * scale,
						pal.deep,
						CELL - 1.2 - slot * 0.18,
						Enum.Material.Slate
					)
				end
			end
			-- Mousse qui déborde, du côté du vide ou du niveau plus bas
			local top = capTop or c.y
			for _, n in NEIGHBOURS do
				local o = cells[key(i + n[1], k + n[2])]
				if (o == nil or o.y < c.y - 5) and c.rim and rng:NextNumber() < 0.42 then
					local drop, len = rng:NextNumber(4, 13), rng:NextNumber(3, 7.5)
					local out = wide / 2 + 0.35
					local along = rng:NextNumber(-3.4, 3.4)
					local drip = part(
						cliffs[c.owner],
						"MossDrip",
						Vector3.new(if n[1] ~= 0 then 0.8 else len, drop, if n[1] ~= 0 then len else 0.8),
						at(
							x + n[1] * out + (if n[1] ~= 0 then 0 else along),
							top - 0.4 - drop / 2,
							z + n[2] * out + (if n[2] ~= 0 then 0 else along)
						),
						pal.cap[rng:NextInteger(1, 3)],
						Enum.Material.Grass
					)
					drip.CanCollide = false
					drip.CastShadow = false
				end
			end
		end
	end

	-- 2. Herbe et masse sous le sol
	merge(cells, function(c)
		return if c.rim or isHollow(c.i, c.k) then nil else `{c.owner}|{c.y}`
	end, function(_tag, c, wide, long)
		local x, z = (c.i + (wide - 1) / 2) * CELL, (c.k + long / 2) * CELL
		part(
			tops[c.owner],
			"Grass",
			Vector3.new(wide * CELL, 2, long * CELL),
			at(x, c.y - 1, z),
			PALETTES[c.owner].grass,
			Enum.Material.Grass
		)
	end)
	local layers = {
		{ top = nil :: number?, bottom = -10, e = 2, tone = "mid" },
		{ top = -10, bottom = -32, e = 2, tone = "low" },
		{ top = -32, bottom = -58, e = 4, tone = "low" },
		{ top = -58, bottom = -88, e = 6, tone = "deep" },
		{ top = -88, bottom = -122, e = 9, tone = "deep" },
	}
	for n, layer in layers do
		merge(cells, function(c)
			if c.e < layer.e or (n == 1 and isHollow(c.i, c.k)) then
				return nil
			end
			return if n == 1 then `{c.owner}|{c.y}` else c.group
		end, function(_tag, c, wide, long)
			local x, z = (c.i + (wide - 1) / 2) * CELL, (c.k + long / 2) * CELL
			local top = layer.top or c.y - 2
			part(
				unders[c.owner],
				"Mass",
				Vector3.new(wide * CELL, top - layer.bottom, long * CELL),
				at(x, (top + layer.bottom) / 2, z),
				(PALETTES[c.owner] :: any)[layer.tone][1],
				Enum.Material.Slate
			)
		end)
	end
	local side = (HOLLOW.i1 - HOLLOW.i0 + 1) * CELL
	part(
		unders.MotherTree,
		"Mass",
		Vector3.new(side, ROOM_FLOOR + 10, side),
		at((HOLLOW.i0 + HOLLOW.i1) / 2 * CELL, (ROOM_FLOOR - 10) / 2, (HOLLOW.k0 + HOLLOW.k1 + 1) / 2 * CELL),
		PALETTES.MotherTree.mid[1],
		Enum.Material.Slate
	)
	-- Blocs qui pendent sous les paliers : cône renversé irrégulier
	for k = K_MIN, K_MAX do
		for i = I_MIN, I_MAX do
			local c = cells[key(i, k)]
			if c == nil or (c.e ~= 3 and c.e ~= 5 and c.e ~= 8) or rng:NextNumber() < 0.35 then
				continue
			end
			local top = if c.e == 3 then -32 elseif c.e == 5 then -58 else -88
			local drop = rng:NextNumber(8, 26)
			local s = CELL - rng:NextNumber(0.3, 2)
			part(
				unders[c.owner],
				"Hanging",
				Vector3.new(s, drop, s),
				at(i * CELL, top - drop / 2, (k + 0.5) * CELL),
				PALETTES[c.owner].deep[rng:NextInteger(1, 3)],
				Enum.Material.Slate
			)
		end
	end

	-- 3. Escaliers de pierre entre deux murets moussus
	local stairs = model(root, "Stairs")
	for _, s in STAIRS do
		local m = model(stairs, s.name)
		for n = 1, 20 do
			-- la 20e marche arrive à fleur du niveau haut (0,05 dessous : pas de faces confondues)
			local top = s.y + 0.6 * n - (if n == 20 then 0.05 else 0)
			part(
				m,
				"Step",
				Vector3.new(s.width, top - s.y + 1, 1.5),
				at(s.x, (top + s.y - 1) / 2, s.foot + 1.5 * n - 0.75),
				STONE[n % 3 + 1],
				Enum.Material.Slate
			)
		end
		for _, sd in { -1, 1 } do
			for n = 1, 4 do
				local top = s.y + 3 * n + 1.6
				local cf = at(s.x + sd * (s.width / 2 + 1.5), (top + s.y - 1) / 2, s.foot + 7.5 * n - 3.75)
				part(m, "Wall", Vector3.new(3, top - s.y + 1, 7.5), cf, GREEN.mid[n % 3 + 1], Enum.Material.Slate)
				part(
					m,
					"WallMoss",
					Vector3.new(3.4, 0.7, rng:NextNumber(4, 7)),
					cf * CFrame.new(0, (top - s.y + 1) / 2 + 0.2, rng:NextNumber(-0.2, 0.2)),
					MOSS[n % 3 + 1],
					Enum.Material.Grass
				)
			end
		end
	end

	-- 4. Ponts-racines
	local bridges = model(root, "Bridges")
	for _, s in spans do
		buildRootBridge(bridges, at, s.name, s.a, s.b, rng)
	end

	local old = w:FindFirstChild("Island")
	-- Insertion par morceaux : une seule grosse insertion fige Studio
	local children = root:GetChildren()
	for _, m in children do
		m.Parent = nil
	end
	if old then
		old:Destroy()
	end
	root.Parent = w
	for _, m in children do
		m.Parent = root
		task.wait()
	end
	w:SetAttribute("Center", at(15, 36.2, 508).Position)
	local out = { `{columns} colonnes de falaise` }
	for _, m in children do
		local n = 0
		for _, d in m:GetDescendants() do
			n += if d:IsA("BasePart") then 1 else 0
		end
		table.insert(out, `{m.Name} : {n}`)
	end
	for _, s in spans do
		table.insert(out, `{s.name} : {math.round((s.b - s.a).Magnitude)} studs`)
	end
	return table.concat(out, "\n")
end

-- Efface le terrain (collines, herbe) de l'ancienne Forêt ; le hub (x < 500) n'est pas touché.
function Forest.clearTerrain()
	for x = 500, 1476, 128 do
		Workspace.Terrain:FillBlock(CFrame.new(x + 64, 0, 280), Vector3.new(128, 400, 1100), Enum.Material.Air)
		task.wait()
	end
end

-- Faces horizontales ou verticales confondues (< 0,045), de couleur ou de matériau différents, sur les pièces alignées
-- à la grille. Seules comptent les faces tournées du même côté (deux faces opposées qui se touchent ne se voient pas).
-- Dernières faces confondues des falaises et du tronc (blocs de tons différents) : on resserre le plus petit de 0,1.
-- À lancer après le décor. Renvoie le nombre de blocs retouchés.
function Forest.separate(): number
	local w = world()
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { w.Island }
	local fixed, seen = 0, 0
	for _, a: any in w.Island:GetDescendants() do
		if not a:IsA("BasePart") or (a.Parent.Name ~= "Cliffs" and a.Parent.Name ~= "Trunk") then
			continue
		end
		seen += 1
		if seen % 200 == 0 then
			task.wait()
		end
		for _, b: any in Workspace:GetPartBoundsInBox(a.CFrame, a.Size + Vector3.one * 0.1, params) do
			local rel = a.CFrame:ToObjectSpace(b.CFrame)
			if
				b == a
				or (a.Color == b.Color and a.Material == b.Material)
				or rel.LookVector.Z > -0.9999
				or rel.UpVector.Y < 0.9999
				or a.Size.X * a.Size.Z > b.Size.X * b.Size.Z
			then
				continue
			end
			local o: any = rel.Position
			for _, axis in { "X", "Z" } do
				local other = if axis == "X" then "Z" else "X"
				if
					math.abs(o.Y) < (a.Size.Y + b.Size.Y) / 2 - 0.05
					and math.abs(o[other]) < (a.Size[other] + b.Size[other]) / 2 - 0.05
				then
					for _, sign in { -1, 1 } do
						if math.abs(o[axis] + sign * (b.Size[axis] - a.Size[axis]) / 2) < 0.045 then
							a.Size -= if axis == "X" then Vector3.new(0.1, 0, 0) else Vector3.new(0, 0, 0.1)
							fixed += 1
							break
						end
					end
				end
			end
		end
	end
	return fixed
end

function Forest.audit(): string
	local w = world()
	local frame = frameOf(w:FindFirstChild("Parkour") or w.Bridge)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { w }
	local cases, out, seen = 0, {}, 0
	local axes = { "X", "Y", "Z" }
	for _, a: any in w.Island:GetDescendants() do
		if not a:IsA("BasePart") or a:FindFirstAncestor("Bridges") then
			continue
		end
		seen += 1
		if seen % 200 == 0 then
			task.wait()
		end
		for _, b: any in Workspace:GetPartBoundsInBox(a.CFrame, a.Size + Vector3.one * 0.1, params) do
			if b == a or (a.Color == b.Color and a.Material == b.Material) then
				continue
			end
			if b.CFrame.LookVector:Dot(frame.LookVector) < 0.9999 or b:FindFirstAncestor("Bridges") then
				continue
			end
			local o = a.CFrame:PointToObjectSpace(b.Position)
			for _, axis in axes do
				local overlap = true
				for _, other in axes do
					if other ~= axis and math.abs((o :: any)[other]) >= (a.Size[other] + b.Size[other]) / 2 - 0.05 then
						overlap = false
					end
				end
				if overlap then
					for _, sign in { -1, 1 } do
						if math.abs((o :: any)[axis] + sign * (b.Size[axis] - a.Size[axis]) / 2) < 0.045 then
							cases += 1
							if #out < 25 then
								local p = frame:PointToObjectSpace(a.Position)
								table.insert(
									out,
									string.format(
										"%s%+d %s/%s - %s/%s en (%.0f, %.1f, %.0f)",
										axis,
										sign,
										a.Parent.Parent.Name,
										a.Name,
										b.Parent.Parent.Name,
										b.Name,
										p.X,
										p.Y,
										-p.Z
									)
								)
							end
						end
					end
				end
			end
		end
	end
	table.insert(out, `{cases / 2} cas (chaque paire est vue deux fois)`)
	return table.concat(out, "\n")
end

return Forest
