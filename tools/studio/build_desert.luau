--!strict
-- Générateur du sol du Désert (Workspace.Map.Worlds.AncientDesert). Outil de construction, PAS mappé par Rojo.
-- Lancement (Studio, Edit) : ajouter temporairement ce fichier dans default.project.json sous ServerStorage, puis
--   local Desert = require(game.ServerStorage.DesertTool:Clone())
--   Desert.shortenBridge()  -- une seule fois : pont du hub 700 -> 220 studs, dalle d'entrée et portail suivent
--   Desert.buildGround()    -- remplace Island : île principale à 3 niveaux, canyon, 2 îlots, escaliers, ponts de corde
--   Desert.audit()          -- faces confondues
-- Copie de l'ancienne île : assets/map-backups/AncientDesert_v232_single_island.rbxm.
--
-- Repère : z = distance depuis le bout du pont du hub, x = vers la droite en arrivant, y = hauteur absolue.
-- Le sol est une grille de cases de 15 studs, fusionnées en grandes dalles ; seules les falaises gardent leurs blocs.

local Workspace = game:GetService("Workspace")

local CELL = 15
local MARGIN = 22 -- sol ajouté autour du disque où vivent les monstres (falaises et rebords compris)
local BRIDGE_LENGTH = 220
local BRIDGE_CUT = 240 -- multiple de 40 : le motif des lanternes du pont se raccorde

type Isle = { id: string, label: string, tier: string, x: number, z: number, r: number, y: number, group: string }
local ISLES: { Isle } = {
	{ id = "Oasis", label = "Oasis du grappin", tier = "Beginner", x = 0, z = 165, r = 130, y = 12.2, group = "Main" },
	{
		id = "Windmills",
		label = "Champ des éoliennes",
		tier = "Intermediate",
		x = -185,
		z = 340,
		r = 95,
		y = 24.2,
		group = "Main",
	},
	{
		id = "Canyon",
		label = "Canyon des machines",
		tier = "Advanced",
		x = 340,
		z = 185,
		r = 100,
		y = 4.2,
		group = "Canyon",
	},
	{
		id = "Temple",
		label = "Temple des Obélisques",
		tier = "Landmark",
		x = 90,
		z = 495,
		r = 125,
		y = 36.2,
		group = "Main",
	},
}
-- Terrasse intermédiaire entre l'oasis et le temple, à la hauteur des éoliennes
local FILLERS = { { x = 40, z = 345, r = 62 }, { x = -60, z = 385, r = 85 } }
-- Îlots satellites, sans monstres
local ISLETS = {
	{ id = "Derrick", x = 200, z = 25, r = 36, y = 12.2 },
	{ id = "Lookout", x = 320, z = 520, r = 34, y = 36.2 },
}
-- Volées de 20 marches de 0,6 × 1,5 : pied en z = foot, haut en z = foot + 30
local STAIRS = {
	{ name = "Stairs_Oasis_Terrace", x = 45, foot = 285, y = 12.2, width = 26 },
	{ name = "Stairs_Terrace_Temple", x = 45, foot = 330, y = 24.2, width = 26 },
	{ name = "Stairs_Oasis_Windmills", x = -120, foot = 225, y = 12.2, width = 20 },
}
local BRIDGES = {
	{ "Oasis", "Canyon" },
	{ "Oasis", "Derrick" },
	{ "Derrick", "Canyon" },
	{ "Temple", "Lookout" },
}

local C = {
	sand = Color3.fromHex("e8c27a"),
	cap = { Color3.fromHex("e2a553"), Color3.fromHex("d99445"), Color3.fromHex("e8b066") },
	mid = { Color3.fromHex("cc7a3d"), Color3.fromHex("bd6833"), Color3.fromHex("d4864a") },
	low = { Color3.fromHex("9c4d38"), Color3.fromHex("87413a"), Color3.fromHex("a85a3c") },
	deep = { Color3.fromHex("633349"), Color3.fromHex("4f2b47"), Color3.fromHex("713b46") },
	wood = Color3.fromHex("8a5a35"),
	woodDark = Color3.fromHex("5b3a26"),
	rope = Color3.fromHex("c9a56a"),
	stair = Color3.fromHex("eebd74"),
}

type Cell = { i: number, k: number, y: number, owner: string, group: string, e: number, rim: boolean }

local Desert = {}

local function world(): any
	return (Workspace :: any).Map.Worlds.AncientDesert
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
	local n = math.max(-7, math.noise(x / 52 + cx * 0.13, z / 52 + cz * 0.17, 4.2) * 2 * wobble)
	return dx * dx + dz * dz < (r + n) ^ 2
end

-- Sol plat réservé aux monstres : ni gradin, ni autre niveau
local function isCore(x: number, z: number, isle: Isle): boolean
	return (x - isle.x) ^ 2 + (z - isle.z) ^ 2 < (isle.r + 8) ^ 2
end

-- Hauteur des gradins de grès au bord des îles (0 = pas de gradin), par paliers de 5 studs
local function mesaHeight(x: number, z: number, e: number): number
	if e > 4 then
		return 0
	end
	for _, isle in ISLES do
		if isCore(x, z, isle) then
			return 0
		end
	end
	local n = math.noise(x / 60 + 7.3, z / 60 - 2.1, 9.7) + 0.12
	return if n <= 0 then 0 else math.min(5, math.ceil(n * 9)) * 5
end

-- Passage de plain-pied entre l'escalier de la terrasse et le champ des éoliennes
local function onTerraceWalk(x: number, z: number): boolean
	return x > -185 and x < 68 and math.abs(z - 338) < 23
end

local function classify(x: number, z: number): (number?, string, string)
	-- Couloirs des escaliers : limites de niveaux droites
	if math.abs(x - 45) < 23 and z > 270 and z < 390 then
		if z < 315 then
			return 12.2, "Oasis", "Main"
		end
		return if z < 360 then 24.2 else 36.2, if z < 360 then "Windmills" else "Temple", "Main"
	end
	if math.abs(x + 120) < 23 and z > 210 and z < 285 then
		return if z < 255 then 12.2 else 24.2, if z < 255 then "Oasis" else "Windmills", "Main"
	end
	if onTerraceWalk(x, z) then
		return 24.2, "Windmills", "Main"
	end
	-- Cap de l'oasis vers le canyon : le pont de corde part de son bout
	if x > 100 and x < 190 and math.abs(z - 165 - x * 20 / 340) < 23 then
		return 12.2, "Oasis", "Main"
	end
	if math.abs(x) < 53 and z > 0 and z < 60 then
		return 12.2, "Oasis", "Main"
	end
	for _, isle in ISLES do
		if isCore(x, z, isle) then
			return isle.y, isle.id, isle.group
		end
	end
	for _, id in { "Temple", "Windmills", "Oasis", "Canyon" } do
		for _, isle in ISLES do
			if isle.id == id and inDisc(x, z, isle.x, isle.z, isle.r + MARGIN, 34) and z > 0 then
				return isle.y, isle.id, isle.group
			end
		end
	end
	for _, f in FILLERS do
		if inDisc(x, z, f.x, f.z, f.r, 6) then
			return 24.2, "Windmills", "Main"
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
	for i = -26, 36 do
		for k = -4, 48 do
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
	for k = -4, 48 do
		for i = -26, 36 do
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

local function buildRopeBridge(parent: Instance, at: any, name: string, a: Vector3, b: Vector3)
	local m = model(parent, name)
	local flat = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local length = flat.Magnitude
	local count = math.ceil(length / 2.2)
	local sag = math.min(3, length * 0.05)
	local function point(t: number): Vector3
		local p = a:Lerp(b, t)
		return p - Vector3.new(0, sag * 4 * t * (1 - t), 0)
	end
	local function cf(p: Vector3): CFrame
		return at(p.X, p.Y, p.Z)
	end
	local function between(t0: number, t1: number, side: number, up: number): (CFrame, number)
		local p, q = cf(point(t0)).Position, cf(point(t1)).Position
		local look = CFrame.lookAt(p, q)
		local mid = CFrame.lookAt((p + q) / 2, q)
		return mid * CFrame.new(side, up, 0), (q - p).Magnitude + 0 * look.X
	end
	for n = 1, count do
		local plank, len = between((n - 1) / count, n / count, 0, 0)
		local tone = if n % 3 == 0 then C.woodDark else C.wood
		part(
			m,
			"Plank",
			Vector3.new(9, 0.5, len - 0.15),
			plank * CFrame.new(0, -0.25, 0),
			tone,
			Enum.Material.WoodPlanks
		)
	end
	local spans = math.max(2, math.ceil(length / 9))
	for _, side in { -1, 1 } do
		for n = 1, spans do
			local t0, t1 = (n - 1) / spans, n / spans
			local top, len = between(t0, t1, side * 4.3, 2.9)
			part(m, "Rope", Vector3.new(0.3, 0.3, len + 0.1), top, C.rope, Enum.Material.Fabric)
			local under = between(t0, t1, side * 3.4, -0.75)
			part(m, "Beam", Vector3.new(0.6, 0.5, len + 0.1), under, C.woodDark, Enum.Material.Wood)
			if n < spans then
				local p = cf(point(t1))
				local dir = CFrame.lookAt(p.Position, cf(b).Position * Vector3.new(1, 0, 1) + Vector3.new(0, p.Y, 0))
				part(
					m,
					"Hanger",
					Vector3.new(0.25, 3, 0.25),
					dir * CFrame.new(side * 4.3, 1.4, 0),
					C.rope,
					Enum.Material.Fabric
				)
			end
		end
		for _, t in { 0, 1 } do
			local p = cf(point(t)).Position
			local q = cf(point(1 - t)).Position
			local base = CFrame.lookAt(p, Vector3.new(q.X, p.Y, q.Z)) * CFrame.new(side * 5.4, 0, 0)
			part(m, "Pillar", Vector3.new(2.2, 7, 2.2), base * CFrame.new(0, 1.5, 0), C.mid[1], Enum.Material.Sandstone)
			part(
				m,
				"PillarCap",
				Vector3.new(2.8, 0.7, 2.8),
				base * CFrame.new(0, 5.35, 0),
				C.cap[1],
				Enum.Material.Sandstone
			)
		end
	end
end

-- Pont du hub raccourci : on retire deux tronçons de part et d'autre du belvédère.
function Desert.shortenBridge(): string
	local w = world()
	local bridge = w.Bridge
	local hub: Vector3, isle: Vector3 = bridge:GetAttribute("HubEnd"), bridge:GetAttribute("IslandEnd")
	local length = (isle - hub).Magnitude
	if length < BRIDGE_LENGTH + 1 then
		return "déjà raccourci"
	end
	assert(math.abs(length - BRIDGE_LENGTH - 2 * BRIDGE_CUT) < 1, "longueur inattendue : " .. length)
	local dir = (isle - hub).Unit
	local origin = CFrame.lookAt(hub, isle)
	local removed = 0
	for _, child in bridge:GetChildren() do
		local d = -origin:PointToObjectSpace(child:GetPivot().Position).Z
		if child:IsA("BasePart") and child.Size.Z > 100 then
			-- longues pièces du tablier : une de chaque côté du belvédère, raccourcies au lieu d'être retirées
			child.Size -= Vector3.new(0, 0, BRIDGE_CUT)
			child.CFrame -= dir * (if d < length / 2 then BRIDGE_CUT / 2 else BRIDGE_CUT * 1.5)
		elseif (d > 46 and d < 46 + BRIDGE_CUT) or (d > 368 and d < 368 + BRIDGE_CUT) then
			child:Destroy()
			removed += 1
		elseif d > 46 then
			child:PivotTo(child:GetPivot() - dir * (if d > 368 then 2 * BRIDGE_CUT else BRIDGE_CUT))
		end
	end
	local shift = dir * 2 * BRIDGE_CUT
	bridge:SetAttribute("IslandEnd", isle - shift)
	for _, name in { "EntryPad", "ReturnPortalSpot" } do
		w[name].CFrame -= shift
	end
	return `pont : {removed} éléments retirés, longueur {length - 2 * BRIDGE_CUT}`
end

function Desert.buildGround(): string
	local w = world()
	local frame = frameOf(w:FindFirstChild("Parkour") or w.Bridge)
	local function at(x: number, y: number, z: number): CFrame
		return frame * CFrame.new(x, y, -z)
	end
	local rng = Random.new(2026)
	local cells = buildCells()

	local root = model(nil, "Island")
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
		if math.abs(c.i) <= 2 and z < 60 then
			return true
		end
		if onTerraceWalk(x, z) then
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
	local depthOf = { Main = 1, Canyon = 0.8, Derrick = 0.5, Lookout = 0.55 }
	local columns = 0
	for k = -4, 48 do
		for i = -26, 36 do
			local c = cells[key(i, k)]
			if c == nil then
				continue
			end
			local lowest = c.y
			for _, n in NEIGHBOURS do
				local o = cells[key(i + n[1], k + n[2])]
				if o then
					lowest = math.min(lowest, o.y)
				end
			end
			local x, z = i * CELL, (k + 0.5) * CELL
			local mesa = if open(c) or c.group == "Derrick" or c.group == "Lookout" then 0 else mesaHeight(x, z, c.e)
			if c.e > 1 and lowest == c.y and mesa == 0 then
				continue
			end
			c.rim = not open(c)
			columns += 1
			local scale = (depthOf :: any)[c.group]
			-- Deux colonnes voisines n'ont jamais la même largeur ni la même hauteur : aucune face confondue
			local slot = i % 3 + 3 * (k % 3)
			local function snap(v: number): number
				return c.y + math.floor((v - c.y) / 0.6) * 0.6 + 0.06 + slot * 0.06
			end
			local function block(
				parent: Instance,
				name: string,
				top: number,
				bottom: number,
				colors: { Color3 },
				grow: boolean
			)
				local s = CELL + (if grow then 0.3 + slot * 0.18 else -1.2 - slot * 0.18)
				top, bottom = snap(top), snap(bottom)
				part(
					parent,
					name,
					Vector3.new(s, top - bottom, s),
					at(x, (top + bottom) / 2, z),
					colors[rng:NextInteger(1, #colors)],
					Enum.Material.Sandstone
				)
			end
			local capBottom = c.y - rng:NextNumber(3.5, 6)
			if mesa > 0 then
				-- le bord descend d'un palier ou deux : silhouette en escalier
				local h = math.max(4, mesa - (if c.e == 1 then rng:NextInteger(0, 2) * 4 else 0))
					+ rng:NextNumber(0, 2.5)
				local split = c.y + h * rng:NextNumber(0.35, 0.6)
				block(cliffs[c.owner], "Mesa", c.y + h, split, C.cap, true)
				block(cliffs[c.owner], "Mesa", split, capBottom, C.mid, true)
			elseif c.rim then
				local rise = if c.e > 1
					then rng:NextNumber(0.6, 1.7)
					elseif rng:NextNumber() < 0.18 then rng:NextNumber(4, 7.5)
					else rng:NextNumber(0.4, 3.2)
				block(cliffs[c.owner], "Rim", c.y + rise, capBottom, C.cap, true)
			end
			local bodyTop = if c.rim then capBottom else c.y - 2
			if c.e > 1 then
				block(cliffs[c.owner], "Ledge", bodyTop, lowest - 3, C.mid, true)
			else
				local b1 = c.y - rng:NextNumber(16, 32) * math.max(scale, 0.7)
				local b2 = b1 - rng:NextNumber(16, 38) * scale
				block(cliffs[c.owner], "Cliff", bodyTop, b1, C.mid, true)
				block(cliffs[c.owner], "Cliff", b1, b2, C.low, true)
				if rng:NextNumber() < 0.75 then
					block(cliffs[c.owner], "Cliff", b2, b2 - rng:NextNumber(10, 34) * scale, C.deep, false)
				end
			end
		end
	end

	-- 2. Sol de sable et masse sous le sol
	merge(cells, function(c)
		return if c.rim then nil else `{c.owner}|{c.y}`
	end, function(_tag, c, wide, long)
		local x, z = (c.i + (wide - 1) / 2) * CELL, (c.k + long / 2) * CELL
		part(
			tops[c.owner],
			"Sand",
			Vector3.new(wide * CELL, 2, long * CELL),
			at(x, c.y - 1, z),
			C.sand,
			Enum.Material.Sand
		)
	end)
	local layers = {
		{ top = nil :: number?, bottom = -10, e = 2, colors = C.mid },
		{ top = -10, bottom = -32, e = 2, colors = C.low },
		{ top = -32, bottom = -58, e = 4, colors = C.deep },
		{ top = -58, bottom = -88, e = 6, colors = C.deep },
		{ top = -88, bottom = -122, e = 9, colors = C.deep },
	}
	for n, layer in layers do
		merge(cells, function(c)
			if c.e < layer.e then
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
				layer.colors[1],
				Enum.Material.Sandstone
			)
		end)
	end
	-- Blocs qui pendent sous les paliers : cône renversé irrégulier
	for k = -4, 48 do
		for i = -26, 36 do
			local c = cells[key(i, k)]
			if c == nil or (c.e ~= 3 and c.e ~= 5 and c.e ~= 8) or rng:NextNumber() < 0.35 then
				continue
			end
			local top = if c.e == 3 then -32 elseif c.e == 5 then -58 else -88
			local drop = rng:NextNumber(8, 24)
			local s = CELL - rng:NextNumber(0.3, 2)
			part(
				unders[c.owner],
				"Hanging",
				Vector3.new(s, drop, s),
				at(i * CELL, top - drop / 2, (k + 0.5) * CELL),
				C.deep[rng:NextInteger(1, 3)],
				Enum.Material.Sandstone
			)
		end
	end

	-- 3. Escaliers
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
				C.stair,
				Enum.Material.Sandstone
			)
		end
		for _, side in { -1, 1 } do
			for n = 1, 4 do
				local top = s.y + 3 * n + 1.6
				part(
					m,
					"Wall",
					Vector3.new(3, top - s.y + 1, 7.5),
					at(s.x + side * (s.width / 2 + 1.5), (top + s.y - 1) / 2, s.foot + 7.5 * n - 3.75),
					C.cap[n % 3 + 1],
					Enum.Material.Sandstone
				)
			end
		end
	end

	-- 4. Ponts de corde
	local bridges = model(root, "Bridges")
	for _, s in spans do
		buildRopeBridge(bridges, at, s.name, s.a, s.b)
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
	local block = w:FindFirstChild("LandmarkBlock")
	if block then
		block:Destroy()
	end
	w:SetAttribute("Center", at(90, 36.2, 495).Position)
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

-- Faces horizontales ou verticales confondues (< 0,045), de couleur ou de matériau différents, sur les pièces alignées
-- à la grille. Seules comptent les faces tournées du même côté (deux faces opposées qui se touchent ne se voient pas).
function Desert.audit(): string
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

return Desert
