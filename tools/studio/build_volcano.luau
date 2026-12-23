--!strict
-- Générateur du Volcan maudit (Workspace.Map.Worlds.CursedVolcano). Outil de construction, PAS mappé par Rojo.
-- Lancement (Studio, Edit) : copier un moment ce fichier dans assets/monsters/models/ (synchronisé par Rojo), puis
--   local Volcano = require(game.ServerStorage.MonsterModels.build_volcano:Clone())
--   Volcano.build()   -- remplace Island et Backdrop (EntryPad, ReturnPortalSpot et Bridge ou Parkour sont gardés)
--   Volcano.buildSecret()   -- refait seulement la grotte secrète (déjà appelé par build)
--   Volcano.audit()   -- faces confondues
-- et supprimer la copie. Graine fixe : le résultat est toujours le même.
--
-- Repère : z = distance depuis le bout du pont du hub, x = vers la droite en arrivant, y = hauteur absolue.
-- Un cratère flottant : un anneau de basalte rempli de lave, d'où sortent les plateaux et deux volcans.
-- La surface de la lave est au-dessus de LobbyService.VOID_RESCUE_Y (-42) : on s'y enfonce, puis on est ramené.

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local M = Enum.Material

local CELL = 12
local MARGIN = 18 -- sol ajouté autour du disque des monstres (rebords compris)
local LAVA_Y = -41
local RING = { x = 15, z = 335, r = 420, width = 38 }
local I_MIN, I_MAX, K_MIN, K_MAX = -38, 41, -10, 66

type Isle = {
	id: string,
	label: string,
	tier: string,
	x: number,
	z: number,
	r: number,
	y: number,
	group: string,
	wobble: number,
}
local ISLES: { Isle } = {
	{
		id = "Shore",
		label = "Rivage des braises",
		tier = "Beginner",
		x = 0,
		z = 125,
		r = 88,
		y = 12.2,
		group = "Main",
		wobble = 16,
	},
	{
		id = "Arches",
		label = "Plateau des arches",
		tier = "Intermediate",
		x = -150,
		z = 325,
		r = 80,
		y = 24.2,
		group = "Main",
		wobble = 16,
	},
	{
		id = "Forge",
		label = "Fosse d'obsidienne",
		tier = "Advanced",
		x = 280,
		z = 235,
		r = 78,
		y = 4.2,
		group = "Forge",
		wobble = 8,
	},
	{
		id = "Crater",
		label = "Trône du volcan",
		tier = "Landmark",
		x = 130,
		z = 500,
		r = 105,
		y = 48.2,
		group = "Main",
		wobble = 14,
	},
}
local LOOKOUT = { x = -250, z = 560, r = 32, y = 48.2 }

-- Volées de marches de 0,6 × 1,5. `axis` : sens de la montée. `foot` : pied, sur cet axe ; `at` : position sur l'autre.
local STAIRS = {
	{ name = "Stairs_Shore_Arches", axis = "z", at = -72, foot = 210, y = 12.2, flights = 1, width = 24 },
	{ name = "Stairs_Arches_Crater", axis = "x", at = 426, foot = -72, y = 24.2, flights = 2, width = 24 },
}
local LANDING = 6 -- palier entre deux volées

-- Coulées qui tombent du bord d'un plateau, côté arrivée (colonne i de la grille)
local SPOUTS = {
	{ isle = "Shore", i = -5 },
	{ isle = "Arches", i = -14 },
	{ isle = "Crater", i = 13 },
	{ isle = "Forge", i = 27 },
}

-- Pics de basalte (h = sommet) ; ceux qui sortent de la lave entre les plateaux sont plus petits
local PEAKS = {
	{ x = -86, z = 634, h = 232, r = 116, pow = 1.15 },
	{ x = -12, z = 652, h = 196, r = 92, pow = 1.15 },
	{ x = -160, z = 660, h = 112, r = 66, pow = 1.1 },
	{ x = 162, z = 700, h = 262, r = 92, pow = 1.35 },
	{ x = 226, z = 690, h = 134, r = 60, pow = 1.2 },
	{ x = 88, z = 706, h = 112, r = 54, pow = 1.2 },
	{ x = 290, z = 620, h = 84, r = 58, pow = 1.1 },
	{ x = 60, z = 300, h = -4, r = 28, pow = 0.9 },
	{ x = 190, z = 70, h = 10, r = 36, pow = 1 },
	{ x = -190, z = 130, h = 22, r = 42, pow = 1 },
	{ x = 366, z = 430, h = 52, r = 54, pow = 1.1 },
	{ x = 250, z = 372, h = -6, r = 28, pow = 0.9 },
	{ x = -330, z = 420, h = 58, r = 52, pow = 1.1 },
	{ x = -310, z = 240, h = 12, r = 36, pow = 1 },
}
-- Lave qui descend un pic, marche par marche (colonne i ; drift = zigzag)
local FLOWS = {
	{ i = -4, z = 640, width = 11.6, drift = false },
	{ i = 13, z = 704, width = 2.2, drift = true },
	{ i = 15, z = 690, width = 1.6, drift = true },
	{ i = 11, z = 690, width = 1.6, drift = true },
	{ i = -3, z = 628, width = 8, drift = false },
}

local function hex(list: { string }): { Color3 }
	local out = {}
	for _, s in list do
		table.insert(out, Color3.fromHex(s))
	end
	return out
end

local C = {
	ground = Color3.fromHex("8a8382"),
	paving = hex({ "a49b97", "978f8c", "aea49f", "6f6869" }),
	stair = hex({ "9a918e", "8e8684" }),
	cap = hex({ "4d474a", "575053", "443e42" }),
	rock = hex({ "3a3438", "433c40", "4c4549" }),
	warm = hex({ "6b3026", "7a3622", "5a2a27" }), -- pied des falaises, rougi par la lave
	deep = hex({ "2a1d22", "33211f", "241a1f" }),
	lava = Color3.fromHex("ff5a0c"),
	lavaHot = Color3.fromHex("ff8212"),
	lavaRed = Color3.fromHex("cc3c08"),
	crust = hex({ "4a201a", "3a1c1b", "57261b" }),
	coral = hex({ "7a201b", "912a1e", "661a1c" }),
	coralTip = Color3.fromHex("d9482a"),
	obsidian = hex({ "1d1826", "261d30", "17141d" }),
	iron = hex({ "2b272d", "39333a" }),
	bronze = Color3.fromHex("8a4a28"),
	light = Color3.fromHex("ff8a3c"),
}

type Cell = { i: number, k: number, y: number, owner: string, group: string, e: number, rim: boolean }
type Cells = { [number]: Cell }

local Volcano = {}
local frame = CFrame.identity
local rng = Random.new(666)

local function world(): any
	return (Workspace :: any).Map.Worlds.CursedVolcano
end

local function frameOf(bridge: Instance): CFrame
	local hub: Vector3 = bridge:GetAttribute("HubEnd") :: any
	local isle: Vector3 = bridge:GetAttribute("IslandEnd") :: any
	local dir = (Vector3.new(isle.X, 0, isle.Z) - Vector3.new(hub.X, 0, hub.Z)).Unit
	return CFrame.lookAt(Vector3.new(isle.X, 0, isle.Z), Vector3.new(isle.X, 0, isle.Z) + dir)
end

local function at(x: number, y: number, z: number): CFrame
	return frame * CFrame.new(x, y, -z)
end

local function pick(list: { Color3 }): Color3
	return list[rng:NextInteger(1, #list)]
end

local function key(i: number, k: number): number
	return i * 1000 + k
end

local function cellAt(x: number, z: number): (number, number)
	return math.round(x / CELL), math.floor(z / CELL)
end

local function part(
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
	p.Material = material or M.Basalt
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function ghost(p: Part): Part
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	return p
end

local function neon(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3): Part
	local p = ghost(part(parent, name, size, cf, color, M.Neon))
	p.CastShadow = false
	return p
end

local function model(parent: Instance?, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function light(p: Instance, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = C.light
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = p
end

local function emitter(p: BasePart, props: { [string]: any })
	local e = Instance.new("ParticleEmitter")
	for name, value in props do
		(e :: any)[name] = value
	end
	e.Parent = p
end

local function range(a: number, b: number): NumberRange
	return NumberRange.new(a, b)
end

local function fade(from: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, from),
		NumberSequenceKeypoint.new(0.6, from),
		NumberSequenceKeypoint.new(1, 1),
	})
end

local function smoke(p: BasePart, size: number, rate: number, rise: number)
	emitter(p, {
		Name = "VolcanoSmoke",
		Texture = "rbxasset://textures/particles/smoke_main.dds",
		Color = ColorSequence.new(Color3.fromHex("6e4334"), Color3.fromHex("2c2224")),
		Size = NumberSequence.new(size * 0.5, size * 1.6),
		Transparency = fade(0.55),
		Lifetime = range(5, 8),
		Rate = rate,
		Speed = range(rise * 0.7, rise),
		SpreadAngle = Vector2.new(14, 14),
		RotSpeed = range(-12, 12),
		Rotation = range(0, 360),
		LightEmission = 0.05,
	})
end

------------------------------------------------------------------------------------------------------- Plan de l'île

local function inDisc(x: number, z: number, isle: Isle): boolean
	local dx, dz = x - isle.x, z - isle.z
	local n = math.max(-7, math.noise(x / 48 + isle.x * 0.13, z / 48 + isle.z * 0.17, 8.6) * 2 * isle.wobble)
	return dx * dx + dz * dz < (isle.r + MARGIN + n) ^ 2
end

local function isCore(x: number, z: number, isle: Isle): boolean
	return (x - isle.x) ^ 2 + (z - isle.z) ^ 2 < (isle.r + 8) ^ 2
end

local function classify(x: number, z: number): (number?, string, string)
	-- Couloirs des escaliers : limites de niveaux droites
	if math.abs(x + 72) < 30 and z > 180 and z < 300 then
		return if z < 240 then 12.2 else 24.2, if z < 240 then "Shore" else "Arches", "Main"
	end
	if z > 396 and z < 456 and x > -114 and x < 54 then
		return if x < -6 then 24.2 else 48.2, if x < -6 then "Arches" else "Crater", "Main"
	end
	-- Arrivée : dalle et portail de retour
	if x > -30 and x < 54 and z > 0 and z < 48 then
		return 12.2, "Shore", "Main"
	end
	if z < 0 then
		return nil, "", ""
	end
	for _, isle in ISLES do
		if isCore(x, z, isle) then
			return isle.y, isle.id, isle.group
		end
	end
	for _, isle in ISLES do
		if inDisc(x, z, isle) then
			return isle.y, isle.id, isle.group
		end
	end
	return nil, "", ""
end

local NEIGHBOURS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

local function buildCells(): Cells
	local cells: Cells = {}
	for i = I_MIN, I_MAX do
		for k = K_MIN, K_MAX do
			local y, owner, group = classify(i * CELL, (k + 0.5) * CELL)
			if y then
				cells[key(i, k)] = { i = i, k = k, y = y, owner = owner, group = group, e = 0, rim = false }
			end
		end
	end
	-- Pas de morceau détaché
	local linked: { [number]: boolean } = {}
	local stack: { Cell } = {}
	for _, isle in ISLES do
		table.insert(stack, cells[key(cellAt(isle.x, isle.z))])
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
	-- e = nombre de cases jusqu'au bord (1 = bord)
	local front: { Cell } = {}
	for _, c in cells do
		for _, n in NEIGHBOURS do
			local o = cells[key(c.i + n[1], c.k + n[2])]
			if o == nil or o.group ~= c.group then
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

-- Regroupe les cases de même étiquette en rectangles
local function merge(tagOf: (number, number) -> string?, emit: (string, number, number, number, number) -> ())
	local used: { [number]: boolean } = {}
	for k = K_MIN, K_MAX do
		for i = I_MIN, I_MAX do
			local tag = tagOf(i, k)
			if tag == nil or used[key(i, k)] then
				continue
			end
			local function free(ii: number, kk: number): boolean
				return ii <= I_MAX and kk <= K_MAX and not used[key(ii, kk)] and tagOf(ii, kk) == tag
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
			emit(tag, i, k, w, l)
		end
	end
end

local function ringDistance(x: number, z: number): (number, number)
	local dx, dz = x - RING.x, z - RING.z
	return math.sqrt(dx * dx + dz * dz), RING.r + math.noise(dx / 90, dz / 90, 3.3) * 26
end

-- Deux colonnes voisines n'ont jamais la même largeur ni la même hauteur : aucune face confondue
local function slotOf(i: number, k: number): number
	return i % 3 + 3 * (k % 3)
end

local function widthOf(i: number, k: number): number
	return CELL + 0.3 + slotOf(i, k) * 0.16
end

local function snap(v: number, i: number, k: number): number
	return math.floor(v / 0.6) * 0.6 + 0.07 + slotOf(i, k) * 0.055
end

------------------------------------------------------------------------------------------------------------- Objets

local function buildStairs(parent: Instance, s: any)
	local m = model(parent, s.name)
	local base = if s.axis == "z" then at(s.at, 0, s.foot) else at(s.foot, 0, s.at) * CFrame.Angles(0, math.rad(-90), 0)
	local d, y = 0, s.y
	for f = 1, s.flights do
		for n = 1, 20 do
			-- la dernière marche arrive à fleur du niveau haut (0,05 dessous)
			local top = y + 0.6 * n - (if n == 20 then 0.05 else 0)
			local cf = base * CFrame.new(0, (top + s.y - 1) / 2, -(d + 0.75))
			part(m, "Step", Vector3.new(s.width, top - s.y + 1, 1.5), cf, C.stair[n % 2 + 1])
			if n % 4 == 1 then
				for _, side in { -1, 1 } do
					local wallTop = top + 2 + rng:NextNumber(0.6, 4.5)
					local w = rng:NextNumber(3, 4.6)
					part(
						m,
						"Wall",
						Vector3.new(w, wallTop - s.y + 1, 6),
						base * CFrame.new(side * (s.width / 2 + w / 2), (wallTop + s.y - 1) / 2, -(d + 3)),
						pick(C.cap)
					)
				end
			end
			d += 1.5
		end
		y += 12
		if f < s.flights then
			local top = y - 0.02
			part(
				m,
				"Landing",
				Vector3.new(s.width, top - s.y + 1, LANDING),
				base * CFrame.new(0, (top + s.y - 1) / 2, -(d + LANDING / 2)),
				C.stair[1]
			)
			for _, side in { -1, 1 } do
				part(
					m,
					"Wall",
					Vector3.new(5, top - s.y + 5, LANDING),
					base * CFrame.new(side * (s.width / 2 + 2.5), (top + 4 + s.y - 1) / 2, -(d + LANDING / 2)),
					C.cap[1]
				)
			end
			d += LANDING
		end
	end
end

-- Pont naturel : une arche de basalte, plus épaisse à ses bouts, en marches de 0,6 au plus
local function buildRockBridge(parent: Instance, name: string, a: Vector3, b: Vector3)
	local m = model(parent, name)
	local p, q = at(a.X, 0, a.Z).Position, at(b.X, 0, b.Z).Position
	local base = CFrame.lookAt(p, q)
	local length = (q - p).Magnitude
	local count = math.ceil(length / 2)
	assert(math.abs(b.Y - a.Y) / count <= 0.6, name .. " : trop raide")
	for n = 1, count do
		local t = (n - 0.5) / count
		local top = a.Y + (b.Y - a.Y) * (n / (count + 1)) + 0.1
		local thick = 2.4 + 20 * math.abs(2 * t - 1) ^ 3 + rng:NextNumber(0, 1.6)
		local width = 11 + rng:NextNumber(0, 2.2)
		local cf = base * CFrame.new(rng:NextNumber(-0.3, 0.3), 0, -t * length)
		part(
			m,
			"Tread",
			Vector3.new(width, thick, length / count),
			cf * CFrame.new(0, top - thick / 2, 0),
			C.stair[n % 2 + 1]
		)
		if n % 2 == 0 then
			for _, side in { -1, 1 } do
				local h = rng:NextNumber(1.6, 4)
				part(
					m,
					"Kerb",
					Vector3.new(if n % 4 == 0 then 2.6 else 2, h + 3, rng:NextNumber(3, 4.4)),
					base * CFrame.new(0, 0, -t * length) * CFrame.new(side * 6.4, top + h / 2 - 1.5, 0),
					pick(C.cap)
				)
			end
		end
	end
end

-- Arche en ruine : ouverture 14 × 15 à l'échelle 1
local function buildArch(parent: Instance, x: number, y: number, z: number, yaw: number, s: number, lit: boolean)
	local m = model(parent, "BasaltArch")
	local base = at(x, y, z) * CFrame.Angles(0, math.rad(yaw), 0)
	local function block(w: number, h: number, l: number, cx: number, cy: number, cz: number, color: Color3)
		return part(m, "ArchStone", Vector3.new(w, h, l) * s, base * CFrame.new(cx * s, cy * s, cz * s), color)
	end
	for _, side in { -1, 1 } do
		block(9.4, 3.4, 9.2, side * 11.6, 1.2, 0, C.cap[2])
		block(7, 5.6, 7, side * 11.2, 5.6, 0.2, C.rock[2])
		block(7.6, 4.2, 7.7, side * 11.4, 10.4, -0.1, C.cap[1])
		block(6.6, 3.8, 6.8, side * 11, 14.3, 0.15, C.rock[3])
		block(8.6, 3, 8.2, side * 10.4, 17.4, 0, C.cap[3])
		block(4.4, 2.6, 4.2, side * 15.5, 1, 4.6, C.rock[1])
		if lit then
			neon(
				m,
				"ArchCrack",
				Vector3.new(0.9, 7, 0.5) * s,
				base * CFrame.new(side * 11 * s, 7.4 * s, 3.8 * s),
				C.lava
			)
			neon(
				m,
				"ArchCrack",
				Vector3.new(3, 0.9, 0.5) * s,
				base * CFrame.new(side * 12 * s, 11 * s, 3.78 * s),
				C.lava
			)
			neon(
				m,
				"ArchCrack",
				Vector3.new(0.9, 7, 0.5) * s,
				base * CFrame.new(side * 11 * s, 7.4 * s, -3.8 * s),
				C.lava
			)
		end
	end
	block(27.5, 4.4, 7.4, 0, 21, 0, C.cap[2])
	block(17, 3, 6.6, -1.5, 24.6, 0.2, C.rock[2])
	block(7.4, 2.6, 5.2, 3, 27.3, -0.2, C.cap[1])
	block(4, 3.4, 4.6, -10.8, 24.8, -0.6, C.rock[1])
	if lit then
		local p = neon(m, "ArchHeart", Vector3.new(4.2, 2.2, 8) * s, base * CFrame.new(0, 21 * s, 0), C.lava)
		light(p, 34, 1.6)
	end
end

-- Arbre mort, rouge comme du corail
local function buildCoral(parent: Instance, x: number, y: number, z: number, h: number)
	local m = model(parent, "CoralTree")
	local base = at(x, y, z) * CFrame.Angles(0, math.rad(rng:NextInteger(0, 3) * 90 + rng:NextNumber(-12, 12)), 0)
	local w = h * 0.11 + 0.5
	local color = pick(C.coral)
	part(m, "Root", Vector3.new(w * 2.2, w, w * 1.5), base * CFrame.new(0, w * 0.3, 0), C.coral[3], M.Slate)
	part(m, "Trunk", Vector3.new(w, h * 0.56, w), base * CFrame.new(0, h * 0.28, 0), color, M.Slate)
	part(m, "Trunk", Vector3.new(w * 0.86, h * 0.36, w * 0.86), base * CFrame.new(w * 0.4, h * 0.7, 0), color, M.Slate)
	local function limb(turn: number, up: number, reach: number, rise: number)
		local dir = base * CFrame.Angles(0, math.rad(turn), 0)
		local t = w * 0.66
		ghost(part(m, "Branch", Vector3.new(t, t, reach), dir * CFrame.new(0, up, -reach / 2), color, M.Slate))
		local arm = dir * CFrame.new(0, up + rise / 2 - t * 0.3, -reach)
		ghost(part(m, "Branch", Vector3.new(t * 0.92, rise, t * 0.92), arm, pick(C.coral), M.Slate))
		local twig = arm * CFrame.new(0, rise * 0.12, -t * 1.3)
		ghost(part(m, "Twig", Vector3.new(t * 0.7, t * 0.7, t * 2), twig, color, M.Slate))
		local tipSize = Vector3.new(t * 0.74, t * 1.5, t * 0.74)
		ghost(part(m, "Tip", tipSize, twig * CFrame.new(0, t * 0.75, -t * 1.1), C.coralTip, M.Slate))
		ghost(part(m, "Tip", tipSize * 1.1, arm * CFrame.new(0, rise / 2 + t * 0.5, 0), C.coralTip, M.Slate))
	end
	limb(0, h * 0.46, h * 0.26, h * 0.3)
	limb(180, h * 0.58, h * 0.3, h * 0.24)
	limb(90, h * 0.72, h * 0.2, h * 0.22)
	limb(270, h * 0.38, h * 0.2, h * 0.2)
	ghost(
		part(
			m,
			"Tip",
			Vector3.new(w * 0.7, h * 0.14, w * 0.7),
			base * CFrame.new(w * 0.4, h * 0.94, 0),
			C.coralTip,
			M.Slate
		)
	)
end

-- Orgues de basalte
local function buildColumns(parent: Instance, x: number, y: number, z: number, s: number)
	local m = model(parent, "BasaltColumns")
	local base = at(x, y, z) * CFrame.Angles(0, math.rad(rng:NextNumber(0, 90)), 0)
	for n = 0, 6 do
		local a = math.rad(n * 60)
		local d = if n == 0 then 0 else 2.7 * s
		local h = (if n == 0 then 9 else rng:NextNumber(2, 7.5)) * s
		local w = (2.9 - n * 0.07) * s
		part(
			m,
			"Column",
			Vector3.new(w, h + 1, w),
			base * CFrame.new(math.cos(a) * d, h / 2 - 0.5, math.sin(a) * d) * CFrame.Angles(0, math.rad(n * 11), 0),
			if n == 0 then C.cap[2] else pick(C.rock)
		)
	end
end

local function buildShards(parent: Instance, x: number, y: number, z: number, s: number, lit: boolean)
	local m = model(parent, "ObsidianShards")
	local base = at(x, y, z) * CFrame.Angles(0, math.rad(rng:NextNumber(0, 360)), 0)
	for n = 0, 4 do
		local tilt = if n == 0 then 4 else rng:NextNumber(16, 30)
		local h = (if n == 0 then 15 else rng:NextNumber(6, 11)) * s
		local w = (if n == 0 then 3.4 else 2.3) * s
		local cf = base * CFrame.Angles(0, math.rad(n * 90), 0) * CFrame.Angles(math.rad(-tilt), 0, 0)
		local shift = if n == 0 then 0 else -1.6 * s
		part(m, "Shard", Vector3.new(w, h, w * 0.8), cf * CFrame.new(0, h / 2 - 1, shift), pick(C.obsidian), M.Glass)
		part(
			m,
			"ShardTip",
			Vector3.new(w * 0.6, h * 0.3, w * 0.5),
			cf * CFrame.new(0, h * 1.1 - 1, shift),
			C.obsidian[2],
			M.Glass
		)
		if lit and n < 2 then
			neon(
				m,
				"ShardGlow",
				Vector3.new(w * 0.24, h * 0.7, w * 0.8 + 0.3),
				cf * CFrame.new(w * 0.2, h * 0.45, shift),
				C.lavaRed
			)
		end
	end
	if lit then
		light(neon(m, "ShardHeart", Vector3.new(2, 1.2, 2) * s, base * CFrame.new(0, 0.4, 0), C.lava), 18, 0.8)
	end
end

local function flat(
	parent: Instance,
	name: string,
	w: number,
	l: number,
	cf: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local p = ghost(part(parent, name, Vector3.new(w, 0.3, l), cf, color, material))
	p.CastShadow = false
	return p
end

-- Fissures de lave en zigzag autour d'un point, sur un sol dallé (décor plat, sans collision)
local function buildSeal(parent: Instance, x: number, y: number, z: number, r: number, arms: number)
	local m = model(parent, "LavaSeal")
	for n = 0, 23 do
		local cf = at(x, y - 0.03, z) * CFrame.Angles(0, math.rad(n * 15), 0) * CFrame.new(0, 0, -r)
		flat(m, "SealStone", r * 0.2, r * 0.13, cf, C.paving[n % 2 * 3 + 1], M.Slate)
	end
	for n = 1, arms do
		local a = n / arms * 360 + rng:NextNumber(-14, 14)
		local pos = at(x, y + 0.02, z) * CFrame.Angles(0, math.rad(a), 0)
		local d, w = 0, 1.7
		while d < r * 0.86 do
			local step = rng:NextNumber(4, 7.5)
			pos *= CFrame.Angles(0, math.rad((if rng:NextNumber() < 0.5 then -1 else 1) * rng:NextNumber(12, 34)), 0)
			flat(m, "SealCrack", w, step + w * 0.5, pos * CFrame.new(0, 0, -step / 2), C.lava, M.Neon)
			pos *= CFrame.new(0, 0, -step)
			d += step * 0.9
			w = math.max(0.6, w - 0.18)
		end
	end
	light(flat(m, "SealHeart", r * 0.13, r * 0.13, at(x, y + 0.06, z), C.lavaHot, M.Neon), 30, 1.2)
end

local function buildPool(parent: Instance, x: number, y: number, z: number, s: number)
	local m = model(parent, "LavaPool")
	local cf = at(x, y, z) * CFrame.Angles(0, math.rad(rng:NextInteger(0, 3) * 90), 0)
	for n, r in { { 9, 5 }, { 6.4, 7.4 }, { 3.6, 9 } } do
		flat(
			m,
			"PoolCrust",
			r[1] * s + 1.8,
			r[2] * s + 1.8,
			cf * CFrame.new(0, -0.08 + n * 0.012, 0),
			C.crust[n],
			M.Basalt
		)
		flat(m, "Pool", r[1] * s, r[2] * s, cf * CFrame.new(0, 0.03 + n * 0.012, 0), C.lava, M.Neon)
	end
	light(flat(m, "PoolHeart", 3.4 * s, 3.6 * s, cf * CFrame.new(0.6 * s, 0.13, -0.4 * s), C.lavaHot, M.Neon), 26, 1.3)
end

-- Rideau de lave du bord d'un plateau jusqu'à la mer de lave
local function buildFall(parent: Instance, x: number, z: number, top: number, width: number)
	local m = model(parent, "LavaFall")
	local y, n = top, 0
	while y > LAVA_Y do
		local h = math.min(rng:NextNumber(9, 15), y - LAVA_Y + 1)
		local t = (top - y) / (top - LAVA_Y)
		n += 1
		neon(
			m,
			"Fall",
			Vector3.new(width - n % 3 * 0.8, h, 2 + n % 2 * 0.5),
			at(x + (n % 3 - 1) * 0.3, y - h / 2, z),
			C.lavaHot:Lerp(C.lavaRed, t * 0.75)
		)
		if n % 3 == 1 then
			neon(
				m,
				"FallStreak",
				Vector3.new(1.4, h * 0.9, 0.6),
				at(x + rng:NextNumber(-0.3, 0.3) * width, y - h * 0.5, z - 1.3),
				C.lavaHot
			)
		end
		y -= h
	end
	-- gouttes et braises qui coulent : le mouvement du rideau, sans code
	local lip = ghost(part(m, "FallLip", Vector3.new(width * 0.8, 1, 1), at(x, top - 1, z - 1.4), C.lava, M.Neon))
	lip.Transparency = 1
	emitter(lip, {
		Name = "FallDrops",
		Texture = "rbxasset://textures/particles/fire_main.dds",
		Color = ColorSequence.new(Color3.fromHex("ffd061"), Color3.fromHex("ff5410")),
		Size = NumberSequence.new(2.6, 1.6),
		Transparency = fade(0.2),
		Lifetime = range(2, 2.4),
		Rate = 14,
		EmissionDirection = Enum.NormalId.Bottom,
		Speed = range((top - LAVA_Y) * 0.32, (top - LAVA_Y) * 0.42),
		LightEmission = 0.9,
	})
	local splash = neon(m, "Splash", Vector3.new(width + 9, 0.8, 10), at(x, LAVA_Y + 0.55, z - 2), C.lavaHot)
	light(splash, 60, 2.4)
	smoke(splash, 9, 3, 7)
	light(m:FindFirstChild("Fall") :: Instance, 40, 1.8)
end

-- Rocher flottant : colonnes en cône renversé, dessus plat
local function buildFloater(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	z: number,
	r: number,
	size: number
): Model
	local m = model(parent, name)
	local n = math.ceil(r / size)
	for i = -n, n do
		for k = -n, n do
			local d = math.sqrt(i * i + k * k) * size
			if d > r + math.noise(i * 0.7 + x, k * 0.7, 2) * size then
				continue
			end
			local depth = 5 + (1 - math.min(1, d / r)) * r * 1.25 + rng:NextNumber(0, size)
			local lip = if d > r - size * 0.9 then 0 else 0
			local cf = at(x + i * size, 0, z + k * size)
			part(m, "Top", Vector3.new(size, 3, size), cf * CFrame.new(0, y - 1.5 + lip, 0), C.ground)
			local w = size - 0.2 - (i + k * 2) % 4 * 0.2
			part(m, "Hang", Vector3.new(w, depth, w), cf * CFrame.new(0, y - 3 - depth / 2, 0), pick(C.rock))
		end
	end
	return m
end

-- Serre géante plantée au fond du trône : le Croc de braise, grappin de cette zone
local function buildClaw(parent: Instance, x: number, y: number, z: number)
	local m = model(parent, "EmberClaw")
	for n, w in { 30, 24, 18 } do
		part(m, "Plinth", Vector3.new(w, 2.4, w), at(x, y - 1.2 + n * 1.8, z), C.cap[n])
	end
	local base = at(x, y + 6.6, z)
	part(m, "Socket", Vector3.new(9, 5, 9), base * CFrame.new(0, 2, 0), C.iron[1], M.SmoothPlastic)
	part(m, "SocketBand", Vector3.new(10, 1.4, 10), base * CFrame.new(0, 3.2, 0), C.bronze, M.SmoothPlastic)
	for n = 0, 3 do
		local cf = base
			* CFrame.Angles(0, math.rad(n * 90 + 45), 0)
			* CFrame.new(0, 3, -4)
			* CFrame.Angles(math.rad(-58), 0, 0)
		for s = 1, 5 do
			local len, w = 8.4 - s * 0.5, 4.4 - s * 0.62
			part(
				m,
				"Claw",
				Vector3.new(w, len, w * 1.15),
				cf * CFrame.new(0, len / 2, 0),
				C.iron[s % 2 + 1],
				M.SmoothPlastic
			)
			neon(
				m,
				"ClawVein",
				Vector3.new(w * 0.26, len * 0.8, w * 1.15 + 0.3),
				cf * CFrame.new(0, len / 2, 0),
				C.lava
			)
			cf *= CFrame.new(0, len - 0.8, 0) * CFrame.Angles(math.rad(23), 0, 0)
		end
	end
	local heart = model(m, "EmberHeart")
	heart:SetAttribute("SpinSpeed", 24)
	heart:SetAttribute("BobHeight", 0.8)
	heart:SetAttribute("BobSpeed", 0.25)
	CollectionService:AddTag(heart, "DecorSpin")
	local center = base * CFrame.new(0, 17, 0)
	light(neon(heart, "Heart", Vector3.one * 6, center * CFrame.Angles(0.6, 0.4, 0.8), C.lava), 50, 2.2)
	neon(heart, "Heart", Vector3.one * 5.6, center * CFrame.Angles(0.2, 1.1, 0.3), C.lavaHot)
	heart.WorldPivot = center
end

--------------------------------------------------------------------------------------------------------- Construction

function Volcano.build(): string
	local w = world()
	frame = frameOf(w:FindFirstChild("Parkour") or w.Bridge)
	rng = Random.new(666)
	local cells = buildCells()

	local root = model(nil, "Island")
	root:SetAttribute("Frame", frame)
	root:SetAttribute("TopY", 12.2)
	local tops: { [string]: Model }, cliffs: { [string]: Model }, decors: { [string]: Model } = {}, {}, {}
	local byId: { [string]: Isle } = {}
	for _, isle in ISLES do
		local m = model(root, "Isle_" .. isle.id)
		byId[isle.id] = isle
		tops[isle.id], cliffs[isle.id], decors[isle.id] = model(m, "Top"), model(m, "Cliffs"), model(m, "Decor")
		m:SetAttribute("Label", isle.label)
		m:SetAttribute("Tier", isle.tier)
		m:SetAttribute("TopY", isle.y)
		m:SetAttribute("LocalCenter", Vector2.new(isle.x, isle.z))
		m:SetAttribute("CenterWorld", at(isle.x, isle.y, isle.z).Position)
		-- WorldAreas mesure jusqu'à Radius + 10 puis retire 4 : les monstres restent à `r` du centre
		m:SetAttribute("Radius", isle.r - 6)
	end
	local crags, lava, under, bridges =
		model(root, "Crags"), model(root, "Lava"), model(root, "Underside"), model(root, "Bridges")

	-- Bouts des ponts naturels
	local function shore(isle: Isle, tx: number, tz: number): Vector2
		local a = Vector2.new(isle.x, isle.z)
		local dir = (Vector2.new(tx, tz) - a).Unit
		local last = a
		for d = 0, isle.r + 70 do
			local p = a + dir * d
			local c = cells[key(cellAt(p.X, p.Y))]
			if c and c.group == isle.group then
				last = p
			end
		end
		return last - dir * 3
	end
	local forge, shoreIsle, arches = byId.Forge, byId.Shore, byId.Arches
	local b1, b2 = shore(shoreIsle, forge.x, forge.z), shore(forge, shoreIsle.x, shoreIsle.z)
	local b3 = shore(arches, LOOKOUT.x, LOOKOUT.z)
	local center = Vector2.new(LOOKOUT.x, LOOKOUT.z)
	local b4 = center + (b3 - center).Unit * (LOOKOUT.r - 7)

	-- Passages à garder dégagés (rebords et décor)
	local paths = {
		{ Vector2.new(0, 0), Vector2.new(0, 125) },
		{ Vector2.new(0, 125), Vector2.new(-72, 205) },
		{ Vector2.new(-72, 200), Vector2.new(-72, 262) },
		{ Vector2.new(-72, 245), Vector2.new(-150, 325) },
		{ Vector2.new(-150, 325), Vector2.new(-80, 426) },
		{ Vector2.new(-90, 426), Vector2.new(24, 426) },
		{ Vector2.new(4, 426), Vector2.new(130, 500) },
		{ Vector2.new(shoreIsle.x, shoreIsle.z), b1 },
		{ Vector2.new(forge.x, forge.z), b2 },
		{ Vector2.new(arches.x, arches.z), b3 },
	}
	local function pathDistance(x: number, z: number): number
		local best = math.huge
		local p = Vector2.new(x, z)
		for _, s in paths do
			local along = s[2] - s[1]
			local t = math.clamp((p - s[1]):Dot(along) / along:Dot(along), 0, 1)
			best = math.min(best, (p - s[1] - along * t).Magnitude)
		end
		return best
	end

	-- Coulées : première case du plateau dans la colonne, en venant de l'arrivée
	local spoutK: { [number]: number } = {}
	local spoutAt: { { isle: Isle, i: number, k: number } } = {}
	for _, s in SPOUTS do
		local isle = byId[s.isle]
		for k = K_MIN, K_MAX do
			local c = cells[key(s.i, k)]
			if c and c.owner == s.isle then
				spoutK[s.i] = k
				table.insert(spoutAt, { isle = isle, i = s.i, k = k })
				break
			end
		end
	end
	local function atSpout(i: number, k: number): boolean
		local k0 = spoutK[i]
		return k0 ~= nil and k >= k0 - 4 and k <= k0 + 2
	end
	local function open(c: Cell): boolean
		local x, z = c.i * CELL, (c.k + 0.5) * CELL
		return (c.i >= -2 and c.i <= 4 and z < 60) or pathDistance(x, z) < 17 or atSpout(c.i, c.k)
	end

	-- 1. Rebords et falaises des plateaux
	for k = K_MIN, K_MAX do
		for i = I_MIN, I_MAX do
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
			local free = open(c)
			local jag = math.noise(x / 34 + 5.1, z / 34, 6.6)
			local core = isCore(x, z, byId[c.owner])
			local crag = not free and not core and c.e == 2 and jag > 0.12
			if c.e > 1 and lowest == c.y and not crag then
				continue
			end
			c.rim = not free and (c.e == 1 or crag or lowest < c.y)
			local size = widthOf(i, k)
			local function block(name: string, top: number, bottom: number, color: Color3)
				top, bottom = snap(top, i, k), snap(bottom, i, k)
				part(cliffs[c.owner], name, Vector3.new(size, top - bottom, size), at(x, (top + bottom) / 2, z), color)
			end
			local capBottom = c.y - rng:NextNumber(4, 9)
			if c.rim then
				local rise = if c.e == 1
					then rng:NextNumber(0.6, 3) + math.max(0, jag) * 24
					elseif crag then rng:NextNumber(1, 3) + jag * 16
					else rng:NextNumber(0.6, 1.8)
				block("Rim", c.y + rise, capBottom, pick(C.cap))
			end
			local bodyTop = if c.rim then capBottom else c.y - 2
			if c.e > 1 then
				if lowest < c.y then
					block("Ledge", bodyTop, lowest - 3, pick(C.rock))
				end
			else
				local foot = LAVA_Y - 5
				local split = foot + (bodyTop - foot) * rng:NextNumber(0.22, 0.45)
				block("Cliff", bodyTop, split, pick(C.rock))
				block("CliffFoot", split, foot, pick(C.warm))
			end
		end
	end

	-- 2. Sol
	merge(function(i, k)
		local c = cells[key(i, k)]
		return if c and not c.rim then c.owner else nil
	end, function(owner, i, k, wide, long)
		part(
			tops[owner],
			"Ground",
			Vector3.new(wide * CELL, 3, long * CELL),
			at((i + (wide - 1) / 2) * CELL, byId[owner].y - 1.5, (k + long / 2) * CELL),
			C.ground
		)
	end)

	-- 3. Pics, anneau du cratère, contreforts : une colonne par case
	local tall: { [number]: number } = {}
	local outside: { [number]: boolean } = {}
	for i = I_MIN, I_MAX do
		for k = K_MIN, K_MAX do
			local id = key(i, k)
			if cells[id] then
				continue
			end
			local x, z = i * CELL, (k + 0.5) * CELL
			local d, r = ringDistance(x, z)
			if d > r then
				outside[id] = true
				continue
			end
			local h = -math.huge
			if d > r - RING.width then
				local t = (d - (r - RING.width)) / RING.width
				local back = math.clamp((z - 430) / 250, 0, 1)
				h = -36 + t * 16 + math.max(0, math.noise(x / 40 + 3.1, z / 40, 1.7) + 0.08) * 66 + back * 34
				if z < 150 then
					h = math.min(h, if math.abs(x) < 48 and z < 0 then -20 else -4)
				end
			end
			for _, p in PEAKS do
				local far = math.sqrt((x - p.x) ^ 2 + (z - p.z) ^ 2) / p.r
				if far < 1 then
					h = math.max(h, LAVA_Y + (p.h - LAVA_Y) * (1 - far) ^ p.pow + math.noise(x / 17, z / 17, 9.1) * 26)
				end
			end
			-- contreforts au pied des plateaux
			if h < LAVA_Y + 2 and not atSpout(i, k) and pathDistance(x, z) > 14 then
				for _, n in NEIGHBOURS do
					local o = cells[key(i + n[1], k + n[2])]
					if o and rng:NextNumber() < 0.15 then
						h = LAVA_Y + (o.y - LAVA_Y - 8) * rng:NextNumber(0.15, 0.95)
					end
				end
			end
			if atSpout(i, k) and h > LAVA_Y + 2 then
				h = -math.huge
			end
			if h > LAVA_Y + 2 then
				tall[id] = snap(h + rng:NextNumber(-3, 5), i, k)
			end
		end
	end
	-- Lit des coulées : creusé, et toujours plus haut vers le sommet
	local flowCells: { [number]: { number } } = {}
	for n, f in FLOWS do
		local kTop = math.floor(f.z / CELL)
		local list = {}
		local k = kTop
		while tall[key(f.i, k)] do
			table.insert(list, k)
			k -= 1
		end
		local last = math.huge
		for _, kk in list do
			local id = key(f.i, kk)
			local h = math.min(tall[id] - (if f.drift then 0 else 9), last - 2)
			tall[id] = math.max(h, LAVA_Y + 1)
			last = tall[id]
		end
		flowCells[n] = list
	end
	for id, top in tall do
		local i = math.round(id / 1000)
		local k = id - i * 1000
		local bottom = top - 8
		for _, n in NEIGHBOURS do
			local o = key(i + n[1], k + n[2])
			if outside[o] or math.abs(i + n[1]) > 60 then
				bottom = math.min(bottom, -66 - rng:NextNumber(0, 34))
			elseif not cells[o] then
				bottom = math.min(bottom, (tall[o] or LAVA_Y) - 6)
			end
		end
		local x, z, size = i * CELL, (k + 0.5) * CELL, widthOf(i, k)
		local function block(a: number, b: number, color: Color3)
			part(crags, "Crag", Vector3.new(size, a - b, size), at(x, (a + b) / 2, z), color)
		end
		if top - bottom > 30 and bottom < LAVA_Y then
			local split = snap(math.min(top - 8, LAVA_Y + rng:NextNumber(10, 26)), i, k)
			block(top, split, pick(if top > 40 then C.cap else C.rock))
			block(split, bottom, pick(C.warm))
		else
			block(
				top,
				bottom,
				pick(if top < LAVA_Y + 16 then C.warm elseif rng:NextNumber() < 0.5 then C.cap else C.rock)
			)
		end
	end

	-- 4. Lave qui descend les pics, sur les colonnes
	local flows = model(root, "Flows")
	for n, f in FLOWS do
		local m = model(flows, if f.drift then "Crack" else "GreatLavaFall")
		local x = f.i * CELL
		for index, k in flowCells[n] do
			local h = tall[key(f.i, k)]
			local size = widthOf(f.i, k)
			local face = (k + 0.5) * CELL - size / 2
			local h0 = tall[key(f.i, k - 1)] or LAVA_Y
			local tone = C.lavaHot:Lerp(C.lava, math.clamp(index / #flowCells[n], 0, 1))
			-- dessus de la colonne, jusqu'au pied de la suivante
			local shift = if f.drift then rng:NextNumber(-3.6, 3.6) else 0
			neon(m, "Run", Vector3.new(f.width, 0.8, CELL + 1), at(x, h + 0.2, face + CELL / 2), tone)
			if f.drift then
				neon(
					m,
					"Run",
					Vector3.new(math.abs(shift) + f.width, 0.7, f.width),
					at(x + shift / 2, h + 0.15, face + 0.6),
					tone
				)
			end
			local middle = h0 + (h - h0) * rng:NextNumber(0.35, 0.65)
			local function drop(a: number, b: number, dx: number)
				neon(m, "Drop", Vector3.new(f.width, a - b + 0.6, 1.2), at(x + dx, (a + b) / 2, face - 0.2), tone)
			end
			if f.drift then
				drop(h, middle, shift)
				neon(
					m,
					"Drop",
					Vector3.new(math.abs(shift) + f.width, f.width, 1.1),
					at(x + shift / 2, middle, face - 0.2),
					tone
				)
				drop(middle, h0, 0)
			else
				drop(h, h0, 0)
				neon(
					m,
					"Streak",
					Vector3.new(2, h - h0, 0.8),
					at(x + rng:NextNumber(-3, 3), (h + h0) / 2, face - 0.7),
					C.lavaHot
				)
				if index % 3 == 1 then
					light(m:FindFirstChild("Streak") :: Instance, 60, 1.6)
				end
			end
		end
		local kTop = flowCells[n][1]
		if kTop and n <= 2 then
			local h = tall[key(f.i, kTop)]
			local source =
				neon(m, "Source", Vector3.new(f.width + 1.4, 2.4, 9), at(x, h + 0.8, (kTop + 0.6) * CELL), C.lavaHot)
			light(source, 60, 2)
			smoke(source, 26, 2.5, 13)
		end
	end

	-- 5. Mer de lave, fond et dessous du cratère flottant
	local function lavaTag(i: number, k: number): string?
		local id = key(i, k)
		if cells[id] or tall[id] or outside[id] or i < I_MIN or k < K_MIN then
			return nil
		end
		local x, z = i * CELL, (k + 0.5) * CELL
		if math.noise(x / 26 + 40, z / 26, 5.5) > 0.42 then
			return "Crust"
		end
		local n = math.noise(x / 62, z / 62, 2.2)
		for _, o in NEIGHBOURS do
			if tall[key(i + o[1], k + o[2])] or cells[key(i + o[1], k + o[2])] then
				n -= 0.3
				break
			end
		end
		return if n > 0.12 then "Hot" elseif n > -0.32 then "Lava" else "Red"
	end
	-- plus sombres que les coulées : sur une grande surface, le Bloom éclaircit beaucoup le Neon
	local tones = {
		Hot = { y = 0, color = Color3.fromHex("e0640c") },
		Lava = { y = 0.35, color = Color3.fromHex("cc4408") },
		Red = { y = 0.7, color = Color3.fromHex("9c2806") },
	}
	merge(lavaTag, function(tag, i, k, wide, long)
		local cf = at((i + (wide - 1) / 2) * CELL, 0, (k + long / 2) * CELL)
		if tag == "Crust" then
			local p = part(
				lava,
				"Crust",
				Vector3.new(wide * CELL - 0.6, 4, long * CELL - 0.6),
				cf * CFrame.new(0, LAVA_Y - 0.8, 0),
				pick(C.crust)
			)
			p.CanCollide = false -- on s'enfonce partout pareil
			return
		end
		local tone = (tones :: any)[tag]
		neon(
			lava,
			"Lava",
			Vector3.new(wide * CELL, 4, long * CELL),
			cf * CFrame.new(0, LAVA_Y - 2 + tone.y, 0),
			tone.color
		)
	end)
	-- lueur jusque sous les croûtes et entre les blocs
	for _, layer in { { -47, -64, 1 }, { -64, -90, 0.84 }, { -90, -122, 0.62 }, { -122, -160, 0.38 } } do
		merge(function(i, k)
			local d, r = ringDistance(i * CELL, (k + 0.5) * CELL)
			return if d < r * layer[3] - (if layer[3] == 1 then CELL else 0) then "Bed" else nil
		end, function(_tag, i, k, wide, long)
			part(
				under,
				"Bed",
				Vector3.new(wide * CELL, layer[1] - layer[2], long * CELL),
				at((i + (wide - 1) / 2) * CELL, (layer[1] + layer[2]) / 2, (k + long / 2) * CELL),
				if layer[3] == 1 then C.crust[2] else C.deep[1]
			)
		end)
	end
	for _ = 1, 150 do
		local a, t = rng:NextNumber(0, math.pi * 2), math.sqrt(rng:NextNumber(0.05, 0.98))
		local top = if t > 0.84 then -64 elseif t > 0.62 then -90 elseif t > 0.38 then -122 else -160
		local drop, s = rng:NextNumber(12, 40), rng:NextNumber(12, 24)
		local d = t * (RING.r - 24)
		part(
			under,
			"Hanging",
			Vector3.new(s, drop + 2, s * rng:NextNumber(0.8, 1.2)),
			at(RING.x + math.cos(a) * d, top - drop / 2 + 1, RING.z + math.sin(a) * d),
			pick(C.deep)
		)
	end

	-- 6. Escaliers, ponts naturels, belvédère flottant
	local stairs = model(root, "Stairs")
	for _, s in STAIRS do
		buildStairs(stairs, s)
	end
	buildRockBridge(bridges, "Bridge_Shore_Forge", Vector3.new(b1.X, 12.2, b1.Y), Vector3.new(b2.X, 4.2, b2.Y))
	buildRockBridge(bridges, "Bridge_Arches_Lookout", Vector3.new(b3.X, 24.2, b3.Y), Vector3.new(b4.X, LOOKOUT.y, b4.Y))
	local lookout = buildFloater(root, "Islet_Lookout", LOOKOUT.x, LOOKOUT.y, LOOKOUT.z, LOOKOUT.r, 10)
	lookout:SetAttribute("TopY", LOOKOUT.y)
	buildCoral(lookout, LOOKOUT.x - 14, LOOKOUT.y, LOOKOUT.z + 12, 22)
	buildCoral(lookout, LOOKOUT.x + 16, LOOKOUT.y, LOOKOUT.z + 14, 14)
	buildColumns(lookout, LOOKOUT.x - 20, LOOKOUT.y, LOOKOUT.z - 8, 0.9)
	buildSeal(lookout, LOOKOUT.x + 2, LOOKOUT.y, LOOKOUT.z - 4, 9, 4)

	-- 7. Décor des plateaux
	local occupied: { { x: number, z: number, r: number } } = {}
	local function reserve(x: number, z: number, r: number)
		table.insert(occupied, { x = x, z = z, r = r })
	end
	local function clear(x: number, z: number, r: number): boolean
		for _, o in occupied do
			if (x - o.x) ^ 2 + (z - o.z) ^ 2 < (r + o.r) ^ 2 then
				return false
			end
		end
		return true
	end
	reserve(0, 20, 24)
	reserve(26, 20, 16)

	-- coulées : canal sur le plateau, puis rideau contre la falaise
	for _, s in spoutAt do
		local decor, x, edge = decors[s.isle.id], s.i * CELL, s.k * CELL
		local channel = model(decor, "LavaChannel")
		flat(channel, "ChannelCrust", 11.4, 30, at(x, s.isle.y - 0.08, edge + 13), C.crust[1], M.Basalt)
		flat(channel, "Channel", 8.6, 29, at(x, s.isle.y + 0.03, edge + 12.5), C.lava, M.Neon)
		flat(channel, "ChannelHeart", 3, 24, at(x - 1, s.isle.y + 0.09, edge + 11), C.lavaHot, M.Neon)
		buildPool(decor, x, s.isle.y + 0.05, edge + 30, 1.7)
		reserve(x, edge + 8, 9)
		reserve(x, edge + 30, 13)
		buildFall(decor, x, edge - 2.2, s.isle.y + 0.4, 10)
	end

	local shoreY, archY, forgeY, craterY = 12.2, 24.2, 4.2, 48.2
	buildSeal(decors.Shore, 0, shoreY, 125, 24, 5)
	buildSeal(decors.Arches, -150, archY, 325, 21, 5)
	buildSeal(decors.Forge, 280, forgeY, 235, 19, 6)
	buildSeal(decors.Crater, 130, craterY, 500, 32, 8)

	buildArch(decors.Shore, 4, shoreY, 60, 0, 1.15, true)
	for _, a in
		{
			{ "Arches", -179.4, archY, 394, 23, 1.25, false },
			{ "Arches", -218, archY, 300, 72, 1.1, true },
			{ "Arches", -88, archY, 352, -66, 1, false },
			{ "Crater", 58, craterY, 548, 56, 1.2, true },
			{ "Crater", 202, craterY, 548, -56, 1.2, true },
			{ "Forge", 330, forgeY, 268, 58, 1, false },
		} :: { any }
	do
		buildArch(decors[a[1]], a[2], a[3], a[4], a[5], a[6], a[7])
		reserve(a[2], a[4], 18 * a[6])
	end
	reserve(4, 60, 20)
	buildClaw(decors.Crater, 130, craterY, 588)
	reserve(130, 588, 24)

	local function scatter(isle: Isle, count: number, r: number, inner: number, build: (number, number, number) -> ())
		local done, tries = 0, 0
		while done < count and tries < 400 do
			tries += 1
			local a, d = rng:NextNumber(0, math.pi * 2), rng:NextNumber(inner, isle.r + 12)
			local x, z = isle.x + math.cos(a) * d, isle.z + math.sin(a) * d
			local c = cells[key(cellAt(x, z))]
			if
				c
				and c.owner == isle.id
				and not c.rim
				and c.e >= 2
				and pathDistance(x, z) > r + 9
				and clear(x, z, r)
			then
				reserve(x, z, r)
				build(x, isle.y, z)
				done += 1
			end
		end
	end
	local counts = {
		Shore = { coral = 9, columns = 8, shards = 0, pools = 2, vents = 2 },
		Arches = { coral = 8, columns = 7, shards = 0, pools = 2, vents = 1 },
		Forge = { coral = 2, columns = 4, shards = 11, pools = 3, vents = 3 },
		Crater = { coral = 6, columns = 9, shards = 3, pools = 5, vents = 2 },
	}
	for _, isle in ISLES do
		local n, decor = (counts :: any)[isle.id], decors[isle.id]
		scatter(isle, n.pools, 9, 56, function(x, y, z)
			buildPool(decor, x, y + 0.05, z, rng:NextNumber(1, 1.5))
		end)
		scatter(isle, n.shards, 6, 50, function(x, y, z)
			buildShards(decor, x, y, z, rng:NextNumber(0.8, 1.6), rng:NextNumber() < 0.55)
		end)
		scatter(isle, n.coral, 5, 52, function(x, y, z)
			buildCoral(decor, x, y, z, rng:NextNumber(13, 24))
		end)
		scatter(isle, n.columns, 6, 54, function(x, y, z)
			buildColumns(decor, x, y, z, rng:NextNumber(0.8, 1.5))
		end)
		scatter(isle, n.vents, 4, 52, function(x, y, z)
			local m = model(decor, "Vent")
			for s = 0, 5 do
				local cf = at(x, y, z) * CFrame.Angles(0, math.rad(s * 60), 0) * CFrame.new(0, 0.6, -2.7)
				part(m, "VentStone", Vector3.new(2.6, 2 + s % 3 * 0.6, 1.8), cf, C.rock[s % 3 + 1])
			end
			smoke(flat(m, "VentGlow", 3.4, 3.4, at(x, y + 0.3, z), C.lava, M.Neon), 5, 4, 8)
		end)
		-- dalles claires posées sur la roche (décor plat)
		local paving = model(decor, "Paving")
		local reach = math.floor((isle.r + 20) / 9)
		for a = -reach, reach do
			for b = -reach, reach do
				local x, z = isle.x + a * 9, isle.z + b * 9
				local c = cells[key(cellAt(x, z))]
				local dense = 0.2 + math.noise(x / 30, z / 30, 7.7) * 0.6
				if rng:NextNumber() > dense or not (c and c.owner == isle.id and not c.rim and c.e >= 2) then
					continue
				end
				local onStairs = (math.abs(x + 72) < 24 and z > 200 and z < 250)
					or (math.abs(z - 426) < 24 and x > -82 and x < 6)
				if onStairs or not clear(x, z, 6) then
					continue
				end
				local wide, long = rng:NextNumber(4, 8.6), rng:NextNumber(4, 8.6)
				flat(paving, "Slab", wide, long, at(x, isle.y - 0.09, z), pick(C.paving), M.Slate)
			end
		end
	end

	-- 8. Radeaux de croûte qui flottent sur la lave, braises dans l'air
	local rafts, tries = 0, 0
	while rafts < 22 and tries < 900 do
		tries += 1
		local i, k = rng:NextInteger(I_MIN, I_MAX), rng:NextInteger(2, 44)
		if lavaTag(i, k) == "Lava" or lavaTag(i, k) == "Hot" then
			rafts += 1
			local m = model(lava, "Raft")
			local cf = at(i * CELL, LAVA_Y + 0.9, (k + 0.5) * CELL) * CFrame.Angles(0, rng:NextNumber(0, 3), 0)
			local s = rng:NextNumber(5, 9)
			ghost(part(m, "RaftStone", Vector3.new(s, 1.6, s * 0.8), cf, pick(C.crust)))
			ghost(
				part(m, "RaftStone", Vector3.new(s * 0.5, 1.9, s * 0.6), cf * CFrame.new(s * 0.6, 0, 1), pick(C.crust))
			)
			m.WorldPivot = cf
			m:SetAttribute("SpinSpeed", rng:NextNumber(-5, 5))
			m:SetAttribute("BobHeight", 0.5)
			m:SetAttribute("BobSpeed", 0.14)
			CollectionService:AddTag(m, "DecorSpin")
		end
	end
	for _, e in { { 20, 60 }, { 90, 300 }, { -230, 200 }, { 250, 380 }, { 10, 540 }, { 380, 200 } } do
		local p = ghost(part(lava, "EmberCloud", Vector3.new(170, 1, 150), at(e[1], LAVA_Y + 4, e[2]), C.lava, M.Neon))
		p.Transparency = 1
		p.CastShadow = false
		emitter(p, {
			Name = "Embers",
			Texture = "rbxasset://textures/particles/sparkles_main.dds",
			Color = ColorSequence.new(Color3.fromHex("ffc255"), Color3.fromHex("ff4a12")),
			Size = NumberSequence.new(1.1, 0.3),
			Transparency = fade(0),
			Lifetime = range(8, 13),
			Rate = 16,
			EmissionDirection = Enum.NormalId.Top,
			Speed = range(7, 13),
			SpreadAngle = Vector2.new(22, 22),
			LightEmission = 1,
			LightInfluence = 0,
		})
	end

	-- 9. Lointain, hors de Island : rochers flottants autour du cratère
	local backdrop = model(nil, "Backdrop")
	for n, f in
		{
			{ 352, 96, 505, 22 },
			{ -430, 70, 600, 30 },
			{ 470, 40, 180, 34 },
			{ 330, 120, 800, 34 },
			{ -210, 130, 800, 28 },
			{ -480, 20, 330, 26 },
		}
	do
		local m = buildFloater(backdrop, "FloatingRock", f[1], f[2], f[3], f[4], 9)
		buildCoral(m, f[1] - 4, f[2], f[3], if n % 2 == 1 then 24 else 17)
		buildColumns(m, f[1] + 9, f[2], f[3] + 4, 1)
	end

	-- Insertion par morceaux : une seule grosse insertion fige Studio
	for _, name in { "Island", "Backdrop", "LandmarkBlock" } do
		local old = w:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local children = root:GetChildren()
	for _, m in children do
		m.Parent = nil
	end
	root.Parent = w
	for _, m in children do
		m.Parent = root
		task.wait()
	end
	backdrop.Parent = w
	Volcano.buildSecret()
	w:SetAttribute("Center", at(130, 48.2, 500).Position)
	for _, name in { "EntryPad", "ReturnPortalSpot" } do
		w[name].Color = C.paving[1]
		w[name].Material = M.Basalt
	end

	local out, total = {}, 0
	for _, m in w:GetDescendants() do
		total += if m:IsA("BasePart") then 1 else 0
	end
	for _, m in children do
		local n = 0
		for _, d in m:GetDescendants() do
			n += if d:IsA("BasePart") then 1 else 0
		end
		table.insert(out, `{m.Name} : {n}`)
	end
	table.insert(out, `monde : {total}`)
	return table.concat(out, "\n")
end

------------------------------------------------------------------------------------------- Grotte secrète (Forge oubliée)
-- Creusée dans le pic, derrière la grande coulée (i = -4) : chemin de colonnes depuis le Trône, couloir derrière le
-- rideau de lave, puis la forge. Les colonnes du pic sont creuses : la salle a ses propres murs, sol et plafond.

local CAVE_FLOOR = 47
local CAVE_TOP = 61
-- Cases vidées : { i, k, haut }
local function caveCells(): { [number]: number }
	local out: { [number]: number } = {}
	for i = -7, -4 do
		for k = 50, 52 do
			out[key(i, k)] = CAVE_TOP + 2
		end
	end
	out[key(-5, 49)], out[key(-4, 49)] = 60, 60
	out[key(-3, 49)] = 55.6 -- le dessus de cette colonne porte une coulée : il sert de plafond
	out[key(-2, 49)] = math.huge
	return out
end

local function carve(crags: Instance)
	local cells = caveCells()
	local low = CAVE_FLOOR - 2
	for _, p in crags:GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		local pos = frame:PointToObjectSpace(p.Position)
		local high = cells[key(math.round(pos.X / CELL), math.floor(-pos.Z / CELL))]
		local top, bottom = pos.Y + p.Size.Y / 2, pos.Y - p.Size.Y / 2
		if high == nil or top <= low + 0.01 or bottom >= high - 0.01 then
			continue
		end
		for _, span in { { bottom, low }, { high, top } } do
			if span[2] - span[1] > 0.4 then
				local piece = p:Clone()
				piece.Size = Vector3.new(p.Size.X, span[2] - span[1], p.Size.Z)
				piece.CFrame = frame * CFrame.new(pos.X, (span[1] + span[2]) / 2, pos.Z)
				piece.Parent = crags
			end
		end
		p:Destroy()
	end
end

function Volcano.buildSecret(): string
	local island = world().Island
	frame = island:GetAttribute("Frame") or frame
	rng = Random.new(1492)
	local old = island:FindFirstChild("SecretForge")
	if old then
		old:Destroy()
	end
	carve(island.Crags)
	-- Emprise du cratère entier, lue par SkyController : le ciel de cendre couvre aussi l'arrivée, la lave et la grotte
	island.Lava:SetAttribute("CenterWorld", at(RING.x, 0, RING.z).Position)
	island.Lava:SetAttribute("Radius", RING.r - 40)
	local m = model(nil, "SecretForge")
	local F, T = CAVE_FLOOR, CAVE_TOP

	-- Bloc donné par ses bornes (x, y, z)
	local function box(
		name: string,
		x0: number,
		x1: number,
		y0: number,
		y1: number,
		z0: number,
		z1: number,
		color: Color3
	): Part
		return part(
			m,
			name,
			Vector3.new(x1 - x0, y1 - y0, z1 - z0),
			at((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
			color
		)
	end

	-- 1. Rebord du Trône rabaissé, puis chemin de colonnes de basalte, sans vide (une chute finirait dans un creux du pic)
	for _, p in island.Isle_Crater.Cliffs:GetChildren() do
		local pos = frame:PointToObjectSpace(p.Position)
		if p.Name == "Rim" and math.round(pos.X / CELL) == 3 and math.floor(-pos.Z / CELL) == 47 then
			local bottom = pos.Y - p.Size.Y / 2
			p.Size = Vector3.new(p.Size.X, 48.15 - bottom, p.Size.Z)
			p.CFrame = frame * CFrame.new(pos.X, (48.15 + bottom) / 2, pos.Z)
		end
	end
	local from, to = Vector3.new(30, 0, 570), Vector3.new(-18, 0, 594)
	local along = (to - from).Unit
	for n = 1, 7 do
		local c = from + along * (n - 0.5) * 7.67
		local yaw = math.atan2(along.Z, along.X)
		local top = 48.2 - n * 0.16
		local cf = at(c.X, 0, c.Z) * CFrame.Angles(0, yaw, 0)
		part(
			m,
			"PathColumn",
			Vector3.new(7.9, top + 46, 7.4 + n % 2 * 0.8),
			cf * CFrame.new(0, (top - 46) / 2, 0),
			pick(C.cap)
		)
		local side = if n % 2 == 0 then 1 else -1
		local h = top - rng:NextNumber(5, 14)
		part(
			m,
			"PathColumn",
			Vector3.new(4.6, h + 46, 5),
			cf * CFrame.new(rng:NextNumber(-1, 1), (h - 46) / 2, side * 5.6),
			pick(C.rock)
		)
		if n % 2 == 1 then
			local shard = cf * CFrame.new(-2.6, top + 0.9, -side * 2.9) * CFrame.Angles(0.2, 0.5, 0.25)
			light(neon(m, "PathEmber", Vector3.new(0.7, 2, 0.7), shard, C.lava), 12, 0.8)
		end
	end

	-- 2. Coque : sol, plafonds, murs
	box("CaveFloor", -66, -18, F - 2, F, 588, 600, C.paving[4])
	box("CaveFloor", -90, -42, F - 2, F, 600, 636, C.paving[4])
	box("CaveRoof", -66, -42.4, 58, 60, 588.4, 600, C.cap[1])
	box("CaveRoof", -90, -42, T, T + 2, 600, 636, C.cap[3])
	box("CaveWall", -90, -88, F, T, 600, 636, C.rock[1])
	box("CaveWall", -44, -42, F, T, 600, 636, C.rock[1])
	box("CaveWall", -88, -44, F, T, 634, 636, C.rock[2])
	box("CaveWall", -88, -61, F, T, 600, 602, C.rock[2])
	box("CaveWall", -46, -44, F, T, 600, 602, C.rock[2])
	box("CaveWall", -61, -46, 57, T, 600, 602, C.cap[1]) -- linteau
	box("CaveWall", -66, -64, F, 58, 588, 600, C.rock[1])
	box("CaveWall", -64, -54, F, 58, 588, 589.6, C.rock[2])
	box("CaveWall", -46, -30, F, 55.55, 598.4, 600, C.rock[2])
	box("CaveWall", -44, -42, 55.6, 58, 589, 598.4, C.cap[1]) -- raccord des deux plafonds
	-- entrée et garde-corps de pierre côté coulée
	box("CavePost", -32.4, -30, F, 55.5, 588.2, 590.2, C.obsidian[1])
	box("CavePost", -32.4, -30, F, 55.5, 596.2, 598.3, C.obsidian[1])
	for n = 0, 3 do
		box("Parapet", -42 + n * 2.4, -39.7 + n * 2.4, F, F + 1.4 + n % 2 * 0.7, 588.1, 589.4, C.rock[n % 3 + 1])
	end

	-- 3. Relief des murs et stalactites, hors du passage
	local function rib(x: number, z: number, turned: boolean)
		local w, h, d = rng:NextNumber(3, 5.4), rng:NextNumber(4, 12), rng:NextNumber(1.4, 3.2)
		local size = if turned then Vector3.new(d, h, w) else Vector3.new(w, h, d)
		part(m, "CaveRib", size, at(x, F - 0.2 + h / 2, z), pick(if rng:NextNumber() < 0.3 then C.warm else C.rock))
	end
	for z = 605, 631, 6.5 do
		rib(-87.6 + rng:NextNumber(0, 0.5), z, true)
		rib(-44.4 - rng:NextNumber(0, 0.5), z, true)
	end
	for _, x in { -84, -78, -54, -48.5 } do
		rib(x, 633.6, false)
	end
	for _ = 1, 16 do
		local h, w = rng:NextNumber(1.5, 4.6), rng:NextNumber(1.2, 2.6)
		local x, z = rng:NextNumber(-85, -47), rng:NextNumber(605, 631)
		part(m, "Stalactite", Vector3.new(w, h, w), at(x, T - h / 2 + 0.1, z), pick(C.cap))
	end
	for n = 1, 26 do
		local x, z = rng:NextNumber(-84, -48), rng:NextNumber(605, 630)
		local s = rng:NextNumber(3, 6)
		flat(m, "Slab", s, s * 0.8, at(x, F - 0.1 + n * 0.006, z), pick(C.paving), M.Slate)
	end

	-- 4. Lave de la forge : filet au fond, rigole, bassin
	neon(m, "ForgeFall", Vector3.new(5, 13, 0.8), at(-66, F + 6.5, 633.4), C.lava)
	neon(m, "ForgeStreak", Vector3.new(1.6, 13, 0.5), at(-66.6, F + 6.5, 632.9), C.lavaHot)
	flat(m, "ForgeCrust", 8, 11, at(-66, F + 0.12, 628), C.crust[1], M.Basalt)
	light(flat(m, "ForgePool", 6, 10, at(-66, F + 0.22, 628.4), C.lava, M.Neon), 30, 1)

	-- 5. Enclume sur son estrade, braise du premier grappin au-dessus
	for n, w in { 13, 10.4, 7.8 } do
		part(m, "Dais", Vector3.new(w, 0.6, w * 0.8), at(-66, F - 0.3 + n * 0.6, 616), C.obsidian[n])
	end
	local anvil = model(m, "Anvil")
	local top = F + 1.8
	for _, b in
		{
			{ 3.4, 0.7, 2.4, 0.35, 0 },
			{ 2.2, 1, 1.5, 1.2, 0 },
			{ 4.6, 1.1, 2.2, 2.25, 0 },
			{ 1.6, 0.7, 1.4, 2.4, -3.05 },
		} :: { { number } }
	do
		part(
			anvil,
			"AnvilBlock",
			Vector3.new(b[1], b[2], b[3]),
			at(-66 + b[5], top + b[4], 616),
			C.iron[2],
			M.SmoothPlastic
		)
	end
	local relic = model(m, "FirstEmber")
	local center = at(-66, top + 6, 616)
	light(neon(relic, "Ember", Vector3.one * 1.5, center * CFrame.Angles(0.6, 0.4, 0.8), C.lavaHot), 20, 1)
	for n = 0, 2 do
		local cf = center * CFrame.Angles(0, math.rad(n * 120), 0) * CFrame.new(0, -1.2, -0.7)
		for s = 1, 3 do
			local bend = cf * CFrame.Angles(math.rad(-50 + s * 38), 0, 0)
			ghost(
				part(
					relic,
					"Hook",
					Vector3.new(0.7 - s * 0.12, 1.7, 0.7 - s * 0.12),
					bend * CFrame.new(0, 0.85, 0),
					C.bronze,
					M.SmoothPlastic
				)
			)
			cf = bend * CFrame.new(0, 1.55, 0)
		end
	end
	relic.WorldPivot = center
	relic:SetAttribute("SpinSpeed", 32)
	relic:SetAttribute("BobHeight", 0.35)
	relic:SetAttribute("BobSpeed", 0.3)
	CollectionService:AddTag(relic, "DecorSpin")

	-- 6. Atelier abandonné : marteau, râtelier de crochets, caisses, chaînes
	local hammer = at(-56.5, F, 622) * CFrame.Angles(0, 0.6, 0) * CFrame.Angles(0, 0, math.rad(-14))
	part(m, "HammerHead", Vector3.new(4.4, 2.4, 2.4), hammer * CFrame.new(0, 1.7, 0), C.iron[1], M.SmoothPlastic)
	part(m, "HammerBand", Vector3.new(1, 2.7, 2.7), hammer * CFrame.new(0, 1.7, 0), C.bronze, M.SmoothPlastic)
	part(m, "HammerHandle", Vector3.new(0.8, 7, 0.8), hammer * CFrame.new(0, 6.2, 0), Color3.fromHex("5b3a26"), M.Wood)
	local wood = Color3.fromHex("5b3a26")
	for _, y in { 4, 8 } do
		part(m, "RackBeam", Vector3.new(0.6, 0.6, 14), at(-84.4, F + y, 618), wood, M.Wood)
	end
	for _, z in { 611, 625 } do
		part(m, "RackPost", Vector3.new(0.8, 9, 0.8), at(-84.4, F + 4.5, z), wood, M.Wood)
	end
	for n = 0, 3 do
		local cf = at(-83.7, F + 7.4, 612.8 + n * 3.5)
		ghost(part(m, "RackRope", Vector3.new(0.25, 2, 0.25), cf * CFrame.new(0, -0.8, 0), C.paving[1], M.Fabric))
		ghost(part(m, "RackHook", Vector3.new(0.5, 1.6, 0.5), cf * CFrame.new(0, -2.4, 0), C.iron[2], M.SmoothPlastic))
		for _, s in { -1, 1 } do
			local tine = cf * CFrame.new(0, -3.1, s * 0.6) * CFrame.Angles(math.rad(s * 40), 0, 0)
			ghost(part(m, "RackHook", Vector3.new(0.4, 1.5, 0.4), tine, C.bronze, M.SmoothPlastic))
		end
	end
	for n, c in { { -79, 630, 2.2 }, { -76.4, 630.4, 1.7 }, { -80.5, 627.4, 1.6 } } do
		local cf = at(c[1], F + c[3] / 2, c[2]) * CFrame.Angles(0, n * 0.35, 0)
		part(m, "ForgeCrate", Vector3.one * c[3], cf, wood, M.WoodPlanks)
	end
	for _, c in { { -74, 612 }, { -58, 612 }, { -74, 624 } } do
		for n = 0, 4 do
			local size = if n % 2 == 0 then Vector3.new(0.9, 1, 0.25) else Vector3.new(0.25, 1, 0.9)
			ghost(part(m, "Chain", size, at(c[1], T - 0.6 - n * 0.85, c[2]), C.iron[2], M.SmoothPlastic))
		end
	end
	for n, c in { { -80, 606 }, { -52, 629 } } do
		local bowl = at(c[1], F, c[2])
		part(m, "Brazier", Vector3.new(1.2, 2.6, 1.2), bowl * CFrame.new(0, 1.3, 0), C.iron[1], M.SmoothPlastic)
		part(m, "Brazier", Vector3.new(2.8, 0.8, 2.8), bowl * CFrame.new(0, 3, 0), C.bronze, M.SmoothPlastic)
		local fire = neon(m, "BrazierFire", Vector3.new(1.9, 1, 1.9), bowl * CFrame.new(0, 3.7, 0), C.lavaHot)
		light(fire, 20, 0.7)
		if n == 1 then
			smoke(fire, 1.6, 2, 3)
		end
	end

	-- 7. Repères lus par le jeu : découverte, et place du futur monstre secret
	local spawnPoint = flat(m, "SecretSpawnPoint", 7, 7, at(-66, F + 0.13, 607), C.crust[2], M.Basalt)
	spawnPoint:SetAttribute("WorldId", "CursedVolcano")
	CollectionService:AddTag(spawnPoint, "SecretMonsterSpawn")
	local zone = ghost(part(m, "SecretZone_ForgottenForge", Vector3.new(44, 13, 32), at(-66, F + 6.5, 618), C.lava))
	zone.Transparency = 1
	zone.CastShadow = false
	zone:SetAttribute("WorldId", "CursedVolcano")
	zone:SetAttribute("SecretId", "ForgottenForge")
	CollectionService:AddTag(zone, "SecretZone")

	m.Parent = island
	return `SecretForge : {#m:GetDescendants()} instances`
end

-- Faces confondues (< 0,045) et tournées du même côté, de couleur ou de matériau différents, entre pièces alignées.
function Volcano.audit(): string
	local w = world()
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { w }
	local cases, out, seen = 0, {}, 0
	local kinds: { [string]: number } = {}
	local axes = { "X", "Y", "Z" }
	frame = frameOf(w:FindFirstChild("Parkour") or w.Bridge)
	for _, a: any in w.Island:GetDescendants() do
		if not a:IsA("BasePart") or a.Transparency == 1 then
			continue
		end
		seen += 1
		if seen % 200 == 0 then
			task.wait()
		end
		for _, b: any in Workspace:GetPartBoundsInBox(a.CFrame, a.Size + Vector3.one * 0.1, params) do
			if b == a or (a.Color == b.Color and a.Material == b.Material) or b.Transparency == 1 then
				continue
			end
			local rel = a.CFrame:ToObjectSpace(b.CFrame)
			if rel.UpVector.Y < 0.9999 or math.abs(rel.LookVector.Z) < 0.9999 then
				continue
			end
			local o = rel.Position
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
							local kind = `{axis}{sign} {a.Name} / {b.Name}`
							kinds[kind] = (kinds[kind] or 0) + 1
							if #out < 12 then
								local p = frame:PointToObjectSpace(a.Position)
								table.insert(
									out,
									string.format(
										"%s%+d %s/%s - %s/%s en (%.0f, %.1f, %.0f)",
										axis,
										sign,
										a.Parent.Name,
										a.Name,
										b.Parent.Name,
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
	for kind, n in kinds do
		table.insert(out, `{kind} : {n}`)
	end
	table.insert(out, `{cases / 2} cas (chaque paire est vue deux fois)`)
	return table.concat(out, "\n")
end

return Volcano
