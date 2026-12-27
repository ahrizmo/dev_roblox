--!strict
-- Générateur des trois derniers mondes : Montagnes glacées (FrozenMountains), Îles célestes (SkyIslands) et Dimension
-- mystérieuse (ForgottenDimension), d'après les images du porteur. Outil de construction, PAS mappé par Rojo.
-- Lancement (Studio, Edit) : copier un moment ce fichier dans assets/monsters/models/ (synchronisé par Rojo), puis
--   local Worlds = require(game.ServerStorage.MonsterModels.build_upper_worlds:Clone())
--   Worlds.build("FrozenMountains")   -- remplace Island et Backdrop (EntryPad, ReturnPortalSpot, Bridge ou Parkour gardés)
--   Worlds.audit("FrozenMountains")   -- faces confondues
-- et supprimer la copie. Graines fixes : le résultat est toujours le même.
--
-- Même méthode que build_volcano : z = distance depuis le bout du pont du hub, x = vers la droite en arrivant,
-- y = hauteur absolue ; sol en cases de 12 studs regroupées en rectangles, falaises et dessous en cône renversé.

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local M = Enum.Material
local CELL = 12
local MARGIN = 18
local I_MIN, I_MAX, K_MIN, K_MAX = -36, 36, -4, 66
local LANDING = 6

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
-- Zone rectangulaire au niveau d'un lieu, prioritaire sur les disques (escaliers, avenues) : x0, x1, z0, z1
type Rect = { x0: number, x1: number, z0: number, z1: number, isle: string }
type Stair = { name: string, x: number, top: number, y: number, flights: number, width: number }
type Peak = { x: number, z: number, h: number, r: number, pow: number }
type Style = {
	ground: Color3,
	groundMaterial: Enum.Material,
	cap: { Color3 }, -- dessus des rebords
	capMaterial: Enum.Material,
	capDepth: number,
	rise: number, -- hauteur irrégulière des rebords
	jag: number,
	rock: { Color3 },
	low: { Color3 }, -- pied des falaises
	deep: { Color3 }, -- dessous
	rockMaterial: Enum.Material,
	stair: { Color3 },
	stairMaterial: Enum.Material,
	paving: { Color3 },
	light: Color3,
}
type World = {
	folder: string,
	seed: number,
	isles: { Isle },
	rects: { Rect },
	stairs: { Stair },
	peaks: { Peak },
	paths: { { number } }, -- x1, z1, x2, z2 : passages gardés dégagés
	style: Style,
	cut: ((number, number) -> number?)?, -- ouverture au pied d'une falaise (i, k) -> hauteur du linteau
	decorate: (any) -> (),
}
type Cell = { i: number, k: number, y: number, owner: string, group: string, e: number, rim: boolean }

local frame = CFrame.identity
local rng = Random.new(1)
local lightColor = Color3.new(1, 1, 1)

------------------------------------------------------------------------------------------------------------- Outils

local function hex(list: { string }): { Color3 }
	local out = {}
	for _, s in list do
		table.insert(out, Color3.fromHex(s))
	end
	return out
end
local H = Color3.fromHex

local function at(x: number, y: number, z: number): CFrame
	return frame * CFrame.new(x, y, -z)
end

local function pick(list: { Color3 }): Color3
	return list[rng:NextInteger(1, #list)]
end

local function key(i: number, k: number): number
	return i * 1000 + k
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
	p.Material = material or M.SmoothPlastic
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

local function flat(parent: Instance, name: string, w: number, l: number, cf: CFrame, color: Color3, material): Part
	local p = ghost(part(parent, name, Vector3.new(w, 0.3, l), cf, color, material))
	p.CastShadow = false
	return p
end

local function model(parent: Instance?, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function light(p: Instance, range: number, brightness: number, color: Color3?)
	local l = Instance.new("PointLight")
	l.Color = color or lightColor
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

-- Modèle qui tourne et flotte doucement (HubDecorController, local au client)
local function spin(m: Model, center: CFrame, speed: number, height: number, rate: number)
	m.WorldPivot = center
	m:SetAttribute("SpinSpeed", speed)
	m:SetAttribute("BobHeight", height)
	m:SetAttribute("BobSpeed", rate)
	CollectionService:AddTag(m, "DecorSpin")
end

-- Cercle de blocs posés au sol ou debout (`stand` = anneau vertical face à l'arrivée)
local function ring(
	parent: Instance,
	name: string,
	base: CFrame,
	r: number,
	count: number,
	size: Vector3,
	color: (number) -> Color3,
	material: Enum.Material,
	stand: boolean?
)
	for n = 0, count - 1 do
		local a = math.rad(n / count * 360)
		local cf = if stand
			then base * CFrame.Angles(0, 0, a) * CFrame.new(0, r, 0)
			else base * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -r)
		local p =
			part(parent, name, if stand then size else Vector3.new(size.X, size.Y, size.Z), cf, color(n), material)
		if material == M.Neon or size.Y < 0.5 then
			ghost(p).CastShadow = false
		end
	end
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

local NEIGHBOURS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

local function buildCells(w: World, byId: { [string]: Isle }): { [number]: Cell }
	local cells: { [number]: Cell } = {}
	local function classify(x: number, z: number): Isle?
		for _, r in w.rects do
			if x > r.x0 and x < r.x1 and z > r.z0 and z < r.z1 then
				return byId[r.isle]
			end
		end
		if z < 0 then
			return nil
		end
		for _, isle in w.isles do
			if isCore(x, z, isle) then
				return isle
			end
		end
		for _, isle in w.isles do
			if inDisc(x, z, isle) then
				return isle
			end
		end
		return nil
	end
	for i = I_MIN, I_MAX do
		for k = K_MIN, K_MAX do
			local isle = classify(i * CELL, (k + 0.5) * CELL)
			if isle then
				cells[key(i, k)] = { i = i, k = k, y = isle.y, owner = isle.id, group = isle.group, e = 0, rim = false }
			end
		end
	end
	-- Pas de morceau détaché
	local linked: { [number]: boolean } = {}
	local stack: { Cell } = {}
	for _, isle in w.isles do
		table.insert(stack, cells[key(math.round(isle.x / CELL), math.floor(isle.z / CELL))])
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

--------------------------------------------------------------------------------------------- Escaliers, ponts, rochers

local function buildStairs(parent: Instance, s: Stair, st: Style)
	local m = model(parent, s.name)
	local run = s.flights * 30 + (s.flights - 1) * LANDING
	local base = at(s.x, 0, s.top - run)
	local d, y = 0, s.y
	for f = 1, s.flights do
		for n = 1, 20 do
			local top = y + 0.6 * n - (if n == 20 then 0.05 else 0)
			local cf = base * CFrame.new(0, (top + s.y - 1) / 2, -(d + 0.75))
			part(m, "Step", Vector3.new(s.width, top - s.y + 1, 1.5), cf, st.stair[n % 2 + 1], st.stairMaterial)
			if n % 5 == 1 then
				for _, side in { -1, 1 } do
					local wallTop = top + 3 + rng:NextNumber(0.4, 2)
					part(
						m,
						"Wall",
						Vector3.new(3.4 + n % 2 * 0.3, wallTop - s.y + 1, 7.5),
						base * CFrame.new(side * (s.width / 2 + 1.7), (wallTop + s.y - 1) / 2, -(d + 3.75)),
						pick(st.cap),
						st.capMaterial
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
				st.stair[1],
				st.stairMaterial
			)
			d += LANDING
		end
	end
end

-- Pont à marches de 0,6 au plus entre deux bords ; `rail(m, cf, top, n)` habille un pas sur deux
local function buildBridge(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	width: number,
	colors: { Color3 },
	material: Enum.Material,
	rail: (Model, CFrame, number, number) -> ()
)
	local m = model(parent, name)
	local p, q = at(a.X, 0, a.Z).Position, at(b.X, 0, b.Z).Position
	local base = CFrame.lookAt(p, q)
	local length = (q - p).Magnitude
	local count = math.max(math.ceil(length / 3), math.ceil(math.abs(b.Y - a.Y) / 0.55))
	assert(length / count >= 1.45, name .. " : trop raide")
	for n = 1, count do
		local t = (n - 0.5) / count
		local top = a.Y + (b.Y - a.Y) * (n / (count + 1)) + 0.08
		local thick = 1.8 + 9 * math.abs(2 * t - 1) ^ 3
		local cf = base * CFrame.new(0, 0, -t * length)
		part(
			m,
			"Tread",
			Vector3.new(width, thick, length / count),
			cf * CFrame.new(0, top - thick / 2, 0),
			colors[n % #colors + 1],
			material
		)
		rail(m, cf, top, n)
	end
end

-- Îlot flottant : dessus plat, colonnes en cône renversé
local function buildFloater(
	parent: Instance,
	x: number,
	y: number,
	z: number,
	r: number,
	size: number,
	st: Style
): Model
	local m = model(parent, "FloatingIslet")
	local n = math.ceil(r / size)
	for i = -n, n do
		for k = -n, n do
			local d = math.sqrt(i * i + k * k) * size
			if d > r + math.noise(i * 0.7 + x, k * 0.7, 2) * size then
				continue
			end
			local depth = 4 + (1 - math.min(1, d / r)) * r * 1.3 + rng:NextNumber(0, size)
			local cf = at(x + i * size, 0, z + k * size)
			part(m, "Top", Vector3.new(size, 2.4, size), cf * CFrame.new(0, y - 1.2, 0), st.ground, st.groundMaterial)
			local w = size - 0.2 - (i + k * 2) % 4 * 0.2
			part(
				m,
				"Hang",
				Vector3.new(w, depth, w),
				cf * CFrame.new(0, y - 2.4 - depth / 2, 0),
				pick(if d > r * 0.55 then st.rock else st.low),
				st.rockMaterial
			)
		end
	end
	return m
end

-- Portail de retour : arche autour de la dalle gardée ReturnPortalSpot (x 26, z 12 à 28), dans le plan du chemin
local function buildReturnPortal(parent: Instance, y: number, stone: { Color3 }, material: Enum.Material, glow: Color3)
	local m = model(parent, "ReturnPortal")
	for n, z in { 9.6, 30.4 } do
		for s = 0, 3 do
			local w = 4.6 - s * 0.35
			part(m, "Pillar", Vector3.new(w, 4.1, w), at(26, y + 2 + s * 4, z), stone[(s + n) % #stone + 1], material)
		end
	end
	part(m, "Lintel", Vector3.new(5, 3.4, 27), at(26, y + 18, 20), stone[1], material)
	part(m, "Crown", Vector3.new(3.6, 2.6, 13), at(26, y + 21, 20), stone[2] or stone[1], material)
	local heart = neon(m, "Crest", Vector3.new(4.2, 2, 2), at(26, y + 21, 20) * CFrame.Angles(math.rad(45), 0, 0), glow)
	light(heart, 26, 1.2, glow)
	local veil = ghost(part(m, "Veil", Vector3.new(0.5, 15.4, 16.6), at(26, y + 8.4, 20), glow, M.Neon))
	veil.Transparency = 0.72
	veil.CastShadow = false
end

local function sparkles(parent: Instance, name: string, x: number, y: number, z: number, size: Vector3, props: any)
	local p = ghost(part(parent, name, size, at(x, y, z), Color3.new(1, 1, 1)))
	p.Transparency = 1
	p.CastShadow = false
	emitter(p, props)
end

------------------------------------------------------------------------------------------------- Montagnes glacées

local ICE = {
	ice = hex({ "7cc8ea", "62b4e4", "95d8f0" }),
	iceDeep = hex({ "3f93d0", "2f7cc0", "4fa6dc" }),
	glow = H("2fb8e8"),
	glowHot = H("6fe0ff"),
	fir = hex({ "2f5a4a", "27503f", "376654" }),
	snow = H("eef4fa"),
	wood = hex({ "7a5236", "6a452c", "8a6042" }),
	stone = hex({ "8b94a2", "7b8492", "9aa3b0" }),
	rope = H("d8c8a4"),
	iron = H("4c5666"),
}

local function ice(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3?): Part
	local p = part(parent, name, size, cf, color or pick(ICE.ice), M.Ice)
	p.Transparency = 0.08
	return p
end

local function buildFir(parent: Instance, x: number, y: number, z: number, h: number)
	local m = model(parent, "SnowFir")
	local base = at(x, y, z) * CFrame.Angles(0, math.rad(rng:NextInteger(0, 3) * 90 + rng:NextNumber(-10, 10)), 0)
	part(m, "Trunk", Vector3.new(h * 0.09, h * 0.36, h * 0.09), base * CFrame.new(0, h * 0.17, 0), ICE.wood[2], M.Wood)
	for n = 0, 3 do
		local w = h * (0.5 - n * 0.115)
		local up = h * (0.32 + n * 0.18)
		local turn = CFrame.Angles(0, math.rad(n * 14), 0)
		part(m, "Boughs", Vector3.new(w, h * 0.15, w), base * CFrame.new(0, up, 0) * turn, pick(ICE.fir), M.Grass)
		part(
			m,
			"Snow",
			Vector3.new(w * 0.8, h * 0.05, w * 0.8),
			base * CFrame.new(0, up + h * 0.095, 0) * turn,
			ICE.snow,
			M.Snow
		)
	end
	part(m, "Tip", Vector3.new(h * 0.07, h * 0.12, h * 0.07), base * CFrame.new(0, h * 1.02, 0), ICE.snow, M.Snow)
end

local function buildIceShards(parent: Instance, x: number, y: number, z: number, s: number, lit: boolean)
	local m = model(parent, "IceShards")
	local base = at(x, y, z) * CFrame.Angles(0, math.rad(rng:NextNumber(0, 360)), 0)
	for n = 0, 5 do
		local h = (if n == 0 then 14 else rng:NextNumber(4.5, 10)) * s
		local w = (if n == 0 then 3.4 else 2.2) * s
		local cf = base
			* CFrame.Angles(0, math.rad(n * 72), 0)
			* CFrame.Angles(math.rad(if n == 0 then -4 else -rng:NextNumber(14, 32)), 0, 0)
		local shift = if n == 0 then 0 else -1.5 * s
		ice(m, "Shard", Vector3.new(w, h, w), cf * CFrame.new(0, h / 2 - 1, shift))
		ice(m, "ShardTip", Vector3.new(w * 0.6, h * 0.3, w * 0.6), cf * CFrame.new(0, h * 1.08 - 1, shift), ICE.ice[3])
	end
	if lit then
		light(neon(m, "ShardHeart", Vector3.new(2.6, 1.2, 2.6) * s, base * CFrame.new(0, 0.4, 0), ICE.glow), 20, 0.9)
	end
end

local function buildSnowRock(parent: Instance, x: number, y: number, z: number, s: number)
	local m = model(parent, "SnowRock")
	local base = at(x, y, z) * CFrame.Angles(0, rng:NextNumber(0, 3), 0)
	part(m, "Rock", Vector3.new(6, 4, 5) * s, base * CFrame.new(0, 1.6 * s, 0), ICE.stone[1], M.Slate)
	part(m, "Rock", Vector3.new(3.4, 3, 4) * s, base * CFrame.new(3 * s, 1 * s, 1 * s), ICE.stone[2], M.Slate)
	part(m, "Snow", Vector3.new(5.4, 0.9, 4.4) * s, base * CFrame.new(-0.2 * s, 3.9 * s, 0), ICE.snow, M.Snow)
	part(m, "Snow", Vector3.new(3, 0.7, 3.2) * s, base * CFrame.new(3.1 * s, 2.7 * s, 1 * s), ICE.snow, M.Snow)
end

-- Petite lanterne de pierre et de bois, cristal cyan (premier plan de l'image)
local function buildIceLantern(parent: Instance, x: number, y: number, z: number, lit: boolean)
	local m = model(parent, "IceLantern")
	local base = at(x, y, z)
	part(m, "Foot", Vector3.new(4.4, 1.4, 4.4), base * CFrame.new(0, 0.6, 0), ICE.stone[2], M.Slate)
	part(m, "Block", Vector3.new(3, 3.4, 3), base * CFrame.new(0, 2.9, 0), ICE.stone[1], M.Slate)
	part(m, "Tray", Vector3.new(4, 0.7, 4), base * CFrame.new(0, 4.9, 0), ICE.wood[1], M.Wood)
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local cf = base * CFrame.new(c[1] * 1.55, 6.7, c[2] * 1.55)
		ghost(part(m, "Post", Vector3.new(0.5, 3, 0.5), cf, ICE.wood[2], M.Wood))
	end
	local core = neon(m, "Crystal", Vector3.new(1.5, 2.4, 1.5), base * CFrame.new(0, 6.6, 0), ICE.glow)
	if lit then
		light(core, 24, 1.1)
	end
	part(m, "Roof", Vector3.new(4.8, 0.8, 4.8), base * CFrame.new(0, 8.6, 0), ICE.wood[1], M.Wood)
	part(m, "Snow", Vector3.new(4.2, 0.8, 4.2), base * CFrame.new(0, 9.35, 0), ICE.snow, M.Snow)
end

-- Portique-treuil du sommet : deux tours de bois, tambour, corde et grappin géant pris dans la lumière
local function buildWinch(parent: Instance, x: number, y: number, z: number, s: number)
	local m = model(parent, "GreatWinch")
	local base = at(x, y, z)
	local function wood(
		w: number,
		h: number,
		l: number,
		cx: number,
		cy: number,
		cz: number,
		tone: number,
		turn: CFrame?
	)
		local cf = base * CFrame.new(cx * s, cy * s, cz * s) * (turn or CFrame.identity)
		return part(m, "Beam", Vector3.new(w, h, l) * s, cf, ICE.wood[tone], M.Wood)
	end
	for _, side in { -1, 1 } do
		for _, d in { -1, 1 } do
			wood(2.2, 30, 2.2, side * 13 + d * 0.2, 15, d * 4.4, if d == 1 then 1 else 2)
			part(
				m,
				"Footing",
				Vector3.new(4.4, 3, 4.4) * s,
				base * CFrame.new(side * 13 * s, 1.2 * s, d * 4.4 * s),
				ICE.stone[1],
				M.Slate
			)
		end
		for n = 0, 2 do
			wood(1.6, 1.4, 9, side * 13, 8 + n * 8, 0, 3)
			local tilt = CFrame.Angles(math.rad(if n % 2 == 0 then 42 else -42), 0, 0)
			wood(1.1, 11, 1.1, side * 13, 12 + n * 8 - (if n == 2 then 2 else 0), 0, 2, tilt)
		end
		wood(4, 1.4, 12, side * 13, 30.6, 0, 1)
		part(
			m,
			"Snow",
			Vector3.new(3.6, 0.9, 11.4) * s,
			base * CFrame.new(side * 13 * s, 31.7 * s, 0),
			ICE.snow,
			M.Snow
		)
	end
	wood(34, 2.6, 2.6, 0, 27, 0, 1)
	wood(31, 1.6, 1.6, 0, 23.6, 3.6, 3)
	for n = 0, 3 do -- tambour
		local turn = CFrame.Angles(math.rad(n * 22.5), 0, 0)
		wood(10, 5.6 - n * 0.02, 5.6 - n * 0.02, 0, 27, 0, n % 3 + 1, turn)
	end
	for n = -2, 2 do
		ghost(
			part(
				m,
				"Rope",
				Vector3.new(1.2, 6.8, 6.8) * s,
				base * CFrame.new(n * 1.7 * s, 27 * s, 0),
				ICE.rope,
				M.Fabric
			)
		)
	end
	ghost(part(m, "Rope", Vector3.new(0.7, 9, 0.7) * s, base * CFrame.new(0, 19 * s, 0), ICE.rope, M.Fabric))
	local hook = model(m, "IceHook")
	local center = base * CFrame.new(0, 13 * s, 0)
	light(neon(hook, "Heart", Vector3.one * 2.8 * s, center * CFrame.Angles(0.6, 0.4, 0.8), ICE.glowHot), 46, 2)
	for n = 0, 3 do
		local cf = center * CFrame.Angles(0, math.rad(n * 90), 0) * CFrame.new(0, 1.4 * s, -1.4 * s)
		for q = 1, 3 do
			local bend = cf * CFrame.Angles(math.rad(-128 + q * 34), 0, 0)
			local w = (1.3 - q * 0.22) * s
			ghost(part(hook, "Claw", Vector3.new(w, 3.4 * s, w), bend * CFrame.new(0, 1.7 * s, 0), ICE.iron, M.Metal))
			cf = bend * CFrame.new(0, 3.2 * s, 0)
		end
	end
	spin(hook, center, 16, 0.5, 0.2)
end

local function buildIceArch(parent: Instance, x: number, y: number, z: number, yaw: number, s: number)
	local m = model(parent, "IceArch")
	local base = at(x, y, z) * CFrame.Angles(0, math.rad(yaw), 0)
	for n = 0, 12 do
		local a = math.rad(n * 15)
		local w = (6.4 - math.sin(a) * 1.6 + n % 2 * 0.5) * s
		local cf = base * CFrame.new(math.cos(a) * 15 * s, math.sin(a) * 19 * s, 0) * CFrame.Angles(0, 0, a)
		ice(m, "ArchIce", Vector3.new(w, 5.6 * s, w * 1.1), cf, ICE.ice[n % 3 + 1])
		if n > 1 and n < 11 and n % 2 == 0 then
			local drop = rng:NextNumber(3, 6) * s
			local tip = base * CFrame.new(math.cos(a) * 12.4 * s, math.sin(a) * 15.4 * s - drop / 2, 0)
			ghost(ice(m, "Icicle", Vector3.new(1.2 * s, drop, 1.2 * s), tip, ICE.iceDeep[1]))
		end
		if n > 3 and n < 9 then
			part(
				m,
				"Snow",
				Vector3.new(4.4, 1, 5) * s,
				base * CFrame.new(math.cos(a) * 18 * s, (math.sin(a) * 22.6) * s, 0),
				ICE.snow,
				M.Snow
			)
		end
	end
end

-- Porche d'une grotte dans la paroi de glace (bas de la falaise, z = face)
local function buildCaveMouth(parent: Instance, x: number, y: number, face: number, open: boolean)
	local m = model(parent, "IceCave")
	for _, side in { -1, 1 } do
		for n = 0, 2 do
			local w = 4.6 - n * 0.5
			ice(
				m,
				"Jamb",
				Vector3.new(w, 4.6, 6 - n * 0.4),
				at(x + side * (6.4 + w / 2 - n * 0.5), y + 2.2 + n * 4.4, face - 1.4),
				ICE.ice[(n + (if side > 0 then 1 else 0)) % 3 + 1]
			)
		end
	end
	ice(m, "Lintel", Vector3.new(21, 4.4, 6.2), at(x, y + 14.4, face - 1.3), ICE.ice[1])
	ice(m, "Lintel", Vector3.new(13, 3.2, 5), at(x + 0.8, y + 18, face - 1), ICE.ice[3])
	for n = -2, 2 do
		local drop = 1.6 + (n + 7) % 3 * 0.9
		ghost(
			ice(
				m,
				"Icicle",
				Vector3.new(1.1, drop, 1.1),
				at(x + n * 2.3, y + 12.3 - drop / 2, face - 3.4),
				ICE.iceDeep[3]
			)
		)
	end
	if not open then
		-- grotte peu profonde : fond lumineux et cristaux
		local z = face + 10
		part(m, "Back", Vector3.new(13, 13, 1), at(x, y + 6.2, z), ICE.iceDeep[2], M.Glacier)
		part(m, "Floor", Vector3.new(12.6, 1, 13), at(x, y - 0.4, face + 4), ICE.iceDeep[3], M.Glacier)
		for _, side in { -1, 1 } do
			part(m, "Side", Vector3.new(1, 13, 11), at(x + side * 6.4, y + 6.2, face + 5), ICE.iceDeep[1], M.Glacier)
		end
		part(m, "Roof", Vector3.new(12.6, 1, 11), at(x, y + 12.6, face + 5), ICE.iceDeep[1], M.Glacier)
		light(neon(m, "Glow", Vector3.new(7, 5, 0.4), at(x, y + 4, z - 0.7), ICE.glow), 30, 1.8)
		buildIceShards(m, x + 1, y, z - 3, 0.5, false)
	end
end

local FROZEN: World = {
	folder = "FrozenMountains",
	seed = 451,
	isles = {
		{
			id = "Camp",
			label = "Winch Camp",
			tier = "Beginner",
			x = 0,
			z = 125,
			r = 84,
			y = 12.2,
			group = "Main",
			wobble = 14,
		},
		{
			id = "Caverns",
			label = "Cavern Terrace",
			tier = "Intermediate",
			x = -156,
			z = 300,
			r = 78,
			y = 24.2,
			group = "Main",
			wobble = 14,
		},
		{
			id = "Crevasse",
			label = "Frost Wood",
			tier = "Advanced",
			x = 156,
			z = 300,
			r = 78,
			y = 24.2,
			group = "Main",
			wobble = 14,
		},
		{
			id = "Summit",
			label = "Great Winch Summit",
			tier = "Landmark",
			x = 0,
			z = 536,
			r = 98,
			y = 48.2,
			group = "Main",
			wobble = 12,
		},
	},
	rects = {
		{ x0 = -30, x1 = 54, z0 = 0, z1 = 48, isle = "Camp" },
		{ x0 = -104, x1 = -52, z0 = 168, z1 = 240, isle = "Camp" },
		{ x0 = -104, x1 = -52, z0 = 240, z1 = 444, isle = "Caverns" },
		{ x0 = -104, x1 = -52, z0 = 444, z1 = 500, isle = "Summit" },
		{ x0 = 52, x1 = 104, z0 = 168, z1 = 240, isle = "Camp" },
		{ x0 = 52, x1 = 104, z0 = 240, z1 = 444, isle = "Crevasse" },
		{ x0 = 52, x1 = 104, z0 = 444, z1 = 500, isle = "Summit" },
		{ x0 = -52, x1 = 52, z0 = 168, z1 = 240, isle = "Camp" },
		{ x0 = -52, x1 = 52, z0 = 240, z1 = 444, isle = "Summit" }, -- éperon au-dessus des trois grottes
	},
	stairs = {
		{ name = "Stairs_Camp_Caverns", x = -78, top = 240, y = 12.2, flights = 1, width = 22 },
		{ name = "Stairs_Camp_Crevasse", x = 78, top = 240, y = 12.2, flights = 1, width = 22 },
		{ name = "Stairs_Caverns_Summit", x = -78, top = 444, y = 24.2, flights = 2, width = 22 },
		{ name = "Stairs_Crevasse_Summit", x = 78, top = 444, y = 24.2, flights = 2, width = 22 },
	},
	peaks = {
		{ x = -78, z = 668, h = 205, r = 104, pow = 1.15 },
		{ x = 66, z = 684, h = 250, r = 116, pow = 1.2 },
		{ x = -168, z = 600, h = 112, r = 62, pow = 1.1 },
		{ x = 176, z = 610, h = 124, r = 66, pow = 1.15 },
		{ x = -270, z = 372, h = 86, r = 52, pow = 1.1 },
		{ x = 268, z = 250, h = 74, r = 46, pow = 1.1 },
		{ x = -122, z = 96, h = 44, r = 34, pow = 1 },
		{ x = 124, z = 116, h = 52, r = 36, pow = 1 },
	},
	paths = {
		{ 0, 0, 0, 130 },
		{ 0, 130, -78, 205 },
		{ 0, 130, 78, 205 },
		{ 0, 130, 0, 240 },
		{ -78, 200, -78, 460 },
		{ 78, 200, 78, 460 },
		{ -78, 300, -156, 300 },
		{ 78, 300, 156, 300 },
		{ -78, 456, 0, 536 },
		{ 78, 456, 0, 536 },
		{ 0, 250, 0, 536 },
		{ 156, 300, 250, 400 },
	},
	style = {
		ground = H("e4ecf4"),
		groundMaterial = M.Snow,
		cap = hex({ "eef3f9", "e2eaf3", "d6e1ee" }),
		capMaterial = M.Snow,
		capDepth = 5,
		rise = 2,
		jag = 12,
		rock = hex({ "8a93a2", "7a8494", "969fad" }),
		low = hex({ "5fb2e0", "4a9dd4", "78c6ea" }),
		deep = hex({ "3b78a8", "4a88b8", "346a98" }),
		rockMaterial = M.Slate,
		stair = hex({ "c9d5e2", "b8c7d8" }),
		stairMaterial = M.Slate,
		paving = hex({ "b9e2f2", "a4d5ec", "cdebf6" }),
		light = H("66d4ff"),
	},
	cut = function(i: number, k: number): number?
		return if k == 20 and (i == 0 or i == -3 or i == 3) then 24.9 else nil
	end,
	decorate = function(b: any)
		local d = b.decors
		local y0, y1, y2 = 12.2, 24.2, 48.2
		buildReturnPortal(d.Camp, y0, ICE.stone, M.Slate, ICE.glow)
		for n, p in { { -19, 44 }, { 19, 50 }, { -52, 176 }, { 52, 176 }, { -17, 214 }, { 17, 214 } } do
			buildIceLantern(d.Camp, p[1], y0, p[2], n % 2 == 1)
			b.reserve(p[1], p[2], 5)
		end
		for n, p in { { -56, 262 }, { 56, 262 }, { -54, 470 }, { 54, 470 } } do
			buildIceLantern(
				if n == 1 then d.Caverns elseif n == 2 then d.Crevasse else d.Summit,
				p[1],
				if n < 3 then y1 else y2,
				p[2],
				true
			)
			b.reserve(p[1], p[2], 5)
		end
		-- Petit treuil de bois du camp (à gauche sur l'image)
		buildWinch(d.Camp, -56, y0, 110, 0.5)
		b.reserve(-56, 110, 13)
		buildWinch(d.Summit, 0, y2, 566, 1.15)
		b.reserve(0, 566, 24)
		-- Étang gelé du camp, étoile de glace au sommet
		local pond = model(d.Camp, "FrozenPond")
		-- Bandes côte à côte au même niveau, jamais empilées : des plaques superposées scintillaient de loin.
		-- { décalage en X, largeur, longueur, teinte }
		for _, s in { { 0, 14, 38, 3 }, { -9.5, 5, 32, 2 }, { 9.5, 5, 32, 2 }, { -14.5, 5, 22, 1 }, { 14.5, 5, 22, 1 } } do
			local cf = at(44, y0 + 0.03, 130) * CFrame.new(s[1], 0, 0)
			local p = flat(pond, "PondIce", s[2], s[3], cf, ICE.ice[s[4]], M.Ice)
			p.CanQuery = false
		end
		b.reserve(44, 130, 22)
		ring(d.Summit, "FrostSeal", at(0, y2 - 0.02, 520), 17, 24, Vector3.new(4.2, 0.3, 1), function(n)
			return if n % 3 == 0 then ICE.glow else ICE.ice[2]
		end, M.Neon)
		buildIceArch(d.Crevasse, 212, y1, 330, 68, 1)
		b.reserve(212, 330, 18)
		buildIceArch(d.Caverns, -212, y1, 262, -58, 0.9)
		b.reserve(-212, 262, 17)
		-- Flèche de glace, à gauche du sommet
		for n = 0, 6 do
			local w = 15 - n * 1.9
			ice(
				d.Summit,
				"IceSpire",
				Vector3.new(w, 15, w * 0.9),
				at(-86 + n * 0.5, y2 + 6 + n * 13, 590),
				ICE.ice[n % 3 + 1]
			)
		end
		b.reserve(-86, 590, 14)
		for _, x in { -36, 36 } do
			buildCaveMouth(d.Camp, x, y0, 240, false)
		end
		buildCaveMouth(d.Camp, 0, y0, 240, true)

		b.scatter("Camp", 13, 6, 46, function(x, y, z)
			buildFir(d.Camp, x, y, z, rng:NextNumber(15, 24))
		end)
		b.scatter("Caverns", 12, 6, 40, function(x, y, z)
			buildFir(d.Caverns, x, y, z, rng:NextNumber(15, 26))
		end)
		b.scatter("Crevasse", 26, 6, 34, function(x, y, z)
			buildFir(d.Crevasse, x, y, z, rng:NextNumber(17, 30))
		end)
		b.scatter("Summit", 10, 6, 50, function(x, y, z)
			buildFir(d.Summit, x, y, z, rng:NextNumber(14, 21))
		end)
		for id, n in { Camp = 5, Caverns = 12, Crevasse = 6, Summit = 12 } :: { [string]: number } do
			b.scatter(id, n, 6, 44, function(x, y, z)
				buildIceShards(d[id], x, y, z, rng:NextNumber(0.7, 1.4), rng:NextNumber() < 0.45)
			end)
			b.scatter(id, 6, 6, 44, function(x, y, z)
				buildSnowRock(d[id], x, y, z, rng:NextNumber(0.7, 1.4))
			end)
			b.paving(id, 0.12, M.Ice)
		end
		-- Belvédère de l'arche de glace, relié au Bois de givre
		local islet = buildFloater(b.root, 296, 36.2, 440, 34, 10, b.style)
		islet.Name = "Islet_Lookout"
		-- Emprise lue par SkyController (ciel et musique du monde)
		islet:SetAttribute("CenterWorld", at(296, 36.2, 440).Position)
		islet:SetAttribute("Radius", 34)
		buildIceArch(islet, 304, 36.2, 448, 40, 1.1)
		buildFir(islet, 278, 36.2, 452, 17)
		local from, dir = b.shore("Crevasse", 296, 440), Vector2.new(0, 0)
		dir = (Vector2.new(from.X, from.Y) - Vector2.new(296, 440)).Unit * 27
		buildBridge(
			b.bridges,
			"Bridge_Crevasse_Lookout",
			Vector3.new(from.X, y1, from.Y),
			Vector3.new(296 + dir.X, 36.2, 440 + dir.Y),
			10,
			ICE.wood,
			M.WoodPlanks,
			function(m, cf, top, n)
				for _, side in { -1, 1 } do
					if n % 3 == 1 then
						part(
							m,
							"Post",
							Vector3.new(0.8, 4, 0.8),
							cf * CFrame.new(side * 4.8, top + 1.8, 0),
							ICE.wood[2],
							M.Wood
						)
					end
					ghost(
						part(
							m,
							"Rope",
							Vector3.new(0.4, 0.4, 3.4),
							cf * CFrame.new(side * 4.8, top + 3.2, 0),
							ICE.rope,
							M.Fabric
						)
					)
				end
			end
		)
		-- Stalactites géantes sous les rebords
		b.edges(0.55, function(c: any, x: number, z: number, out: any)
			local h, s = rng:NextNumber(14, 40), rng:NextNumber(4, 8)
			local cf = at(x + out.X * 6.2, c.y - 7 - h / 2, z + out.Y * 6.2)
			ghost(ice(b.cliffs[c.owner], "GreatIcicle", Vector3.new(s, h, s * 0.9), cf)).CanQuery = false
			local tip = h * 0.5
			ghost(
				ice(
					b.cliffs[c.owner],
					"IcicleTip",
					Vector3.new(s * 0.55, tip, s * 0.5),
					cf * CFrame.new(0, -h / 2 - tip / 2 + 1, 0),
					ICE.iceDeep[3]
				)
			)
		end)
		for _, p in { { 0, 130, 12.2 }, { -156, 300, 24.2 }, { 156, 300, 24.2 }, { 0, 530, 48.2 } } do
			sparkles(b.root, "SnowCloud", p[1], p[3] + 46, p[2], Vector3.new(170, 1, 170), {
				Name = "Snowflakes",
				Color = ColorSequence.new(Color3.new(1, 1, 1)),
				Size = NumberSequence.new(0.55, 0.4),
				Transparency = fade(0.1),
				Lifetime = range(9, 13),
				Rate = 26,
				EmissionDirection = Enum.NormalId.Bottom,
				Speed = range(3, 5.5),
				SpreadAngle = Vector2.new(24, 24),
				LightEmission = 0.3,
			})
		end
		for n, f in
			{
				{ -330, 60, 560, 30 },
				{ 340, 90, 620, 34 },
				{ -300, 30, 170, 26 },
				{ 300, 40, 90, 28 },
				{ 0, 130, 830, 30 },
				{ -400, 110, 380, 24 },
			}
		do
			local m = buildFloater(b.backdrop, f[1], f[2], f[3], f[4], 9, b.style)
			buildFir(m, f[1] - 6, f[2], f[3] + 5, 19)
			if n % 2 == 0 then
				buildIceArch(m, f[1], f[2], f[3], n * 30, 0.9)
			else
				buildIceShards(m, f[1] + 7, f[2], f[3], 1.5, false)
			end
		end
	end,
}

-- Cœur du glacier : tunnel derrière la grotte du milieu, rideau de glace que l'on traverse, salle du grappin gelé
local function buildFrozenHeart(root: Instance)
	local m = model(root, "Secret_FrozenHeart")
	local y = 12.2
	local function box(
		name: string,
		x0: number,
		x1: number,
		a: number,
		b: number,
		z0: number,
		z1: number,
		color: Color3
	)
		return part(
			m,
			name,
			Vector3.new(x1 - x0, b - a, z1 - z0),
			at((x0 + x1) / 2, (a + b) / 2, (z0 + z1) / 2),
			color,
			M.Glacier
		)
	end
	box("CaveFloor", -7, 7, y - 2, y + 0.05, 238, 278, ICE.iceDeep[3])
	box("CaveWall", -8.4, -6, y - 1, y + 13, 246, 278, ICE.iceDeep[1])
	box("CaveWall", 6, 8.4, y - 1, y + 13, 246, 278, ICE.iceDeep[2])
	box("CaveRoof", -8.3, 8.3, y + 12, y + 14, 246, 278, ICE.iceDeep[2])
	box("CaveFloor", -30, 30, y - 2, y, 278, 330, ICE.iceDeep[3])
	box("CaveRoof", -30, 30, y + 22, y + 24, 278, 330, ICE.iceDeep[2])
	box("CaveWall", -31.5, -29, y - 1, y + 23, 278, 330, ICE.iceDeep[1])
	box("CaveWall", 29, 31.5, y - 1, y + 23, 278, 330, ICE.iceDeep[1])
	box("CaveWall", -30, 30, y - 1, y + 23, 329, 331.5, ICE.iceDeep[2])
	box("CaveWall", -30, -6.1, y - 1, y + 22.6, 276.5, 279, ICE.iceDeep[2])
	box("CaveWall", 6.1, 30, y - 1, y + 22.6, 276.5, 279, ICE.iceDeep[2])
	box("CaveWall", -6.6, 6.6, y + 12.1, y + 22.7, 276.7, 279.1, ICE.iceDeep[1])
	-- faux fond de la grotte : rideau de glace traversable
	for n = -2, 2 do
		local p = ghost(
			ice(m, "IceVeil", Vector3.new(2.6, 12, 1), at(n * 2.4, y + 6, 262 + n % 2 * 0.6), ICE.ice[(n + 2) % 3 + 1])
		)
		p.Transparency = 0.25
	end
	light(neon(m, "VeilGlow", Vector3.new(4, 0.3, 1), at(0, y + 0.3, 263), ICE.glow), 26, 1.4)
	for n = 1, 22 do
		local side = if n % 2 == 0 then 1 else -1
		local h, s = rng:NextNumber(4, 13), rng:NextNumber(2, 4.4)
		ice(
			m,
			"Crystal",
			Vector3.new(s, h, s),
			at(side * rng:NextNumber(19, 27), y + h / 2 - 0.5, rng:NextNumber(284, 326))
		)
		local drop = rng:NextNumber(2, 6)
		ghost(
			ice(
				m,
				"Icicle",
				Vector3.new(1.6, drop, 1.6),
				at(rng:NextNumber(-26, 26), y + 22.1 - drop / 2, rng:NextNumber(282, 326)),
				ICE.ice[3]
			)
		)
	end
	for n, s in { 15, 11.6, 8.4 } do
		part(m, "Dais", Vector3.new(s, 0.6, s), at(0, y - 0.25 + n * 0.55, 310), ICE.stone[n], M.Slate)
	end
	-- grappin de givre pris dans un bloc
	local center = at(0, y + 8, 310)
	local block = ice(m, "FrozenBlock", Vector3.new(6.6, 9.4, 6.6), center, ICE.ice[3])
	block.Transparency = 0.55
	light(neon(m, "Heart", Vector3.one * 1.7, center * CFrame.Angles(0.6, 0.4, 0.8), ICE.glowHot), 40, 1.8)
	for n = 0, 3 do
		local cf = center * CFrame.Angles(0, math.rad(n * 90 + 45), 0) * CFrame.new(0, 0.6, -0.8)
		for q = 1, 2 do
			local bend = cf * CFrame.Angles(math.rad(-120 + q * 42), 0, 0)
			ghost(part(m, "Claw", Vector3.new(0.7, 2, 0.7), bend * CFrame.new(0, 1, 0), ICE.iron, M.Metal))
			cf = bend * CFrame.new(0, 1.9, 0)
		end
	end
	return m, Vector3.new(0, y + 10, 304), Vector3.new(58, 20, 50)
end

------------------------------------------------------------------------------------------------------- Îles célestes

local SKY = {
	marble = hex({ "f3eee4", "e8e0d2", "faf6ee" }),
	marbleDark = hex({ "d5cab8", "c9bda9" }),
	gold = hex({ "e0a83a", "c98f2a", "f0c45a" }),
	glow = H("e0a024"),
	leaf = hex({ "f0b83a", "e6a228", "f7cf5c" }),
	grass = hex({ "7ec04a", "6fb040", "8fcc58" }),
	water = hex({ "9fdcf4", "bfeaf8", "82cdec" }),
	pink = hex({ "f4a8c4", "f7d27a", "ffffff" }),
	cloud = hex({ "fff4e6", "ffe6d2", "ffdcc8", "fff9f2" }),
}

local function buildColumn(parent: Instance, base: CFrame, h: number, w: number)
	part(
		parent,
		"ColumnBase",
		Vector3.new(w * 1.5, 1.2, w * 1.5),
		base * CFrame.new(0, 0.55, 0),
		SKY.marbleDark[1],
		M.Marble
	)
	part(parent, "Column", Vector3.new(w, h - 2.4, w), base * CFrame.new(0, h / 2, 0), SKY.marble[1], M.Marble)
	part(
		parent,
		"Column",
		Vector3.new(w * 0.92, h - 2.5, w * 0.92),
		base * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, math.rad(45), 0),
		SKY.marble[2],
		M.Marble
	)
	part(parent, "ColumnRing", Vector3.new(w * 1.36, 0.5, w * 1.36), base * CFrame.new(0, h - 1.75, 0), SKY.gold[1])
	part(
		parent,
		"ColumnCap",
		Vector3.new(w * 1.55, 1.4, w * 1.55),
		base * CFrame.new(0, h - 0.7, 0),
		SKY.marble[3],
		M.Marble
	)
end

-- Soleil d'or : disque et rayons, dans le plan vertical face à l'arrivée
local function buildSun(parent: Instance, center: CFrame, s: number)
	for n = 0, 1 do
		local turn = CFrame.Angles(0, 0, math.rad(n * 45))
		part(parent, "SunDisc", Vector3.new(5, 5, 1 + n * 0.15) * s, center * turn, SKY.gold[n + 1])
	end
	for n = 0, 7 do
		local cf = center * CFrame.Angles(0, 0, math.rad(n * 45 + 22.5)) * CFrame.new(0, 4.6 * s, 0)
		ghost(part(parent, "SunRay", Vector3.new(0.9, if n % 2 == 0 then 3 else 2, 0.7) * s, cf, SKY.gold[3]))
	end
	light(
		neon(parent, "SunHeart", Vector3.new(2.6, 2.6, 1.5) * s, center * CFrame.Angles(0, 0, 0.785), SKY.glow),
		30,
		1.2
	)
end

-- Rotonde à coupole : 8 colonnes
local function buildRotunda(parent: Instance, x: number, y: number, z: number, s: number)
	local m = model(parent, "Rotunda")
	local base = at(x, y, z)
	for n = 0, 1 do
		for q = 0, 1 do
			local w = (24 - n * 3) * s
			part(
				m,
				"Plinth",
				Vector3.new(w, 1.1, w * 0.72),
				base * CFrame.new(0, 0.02 + n * 0.6 + q * 0.02, 0) * CFrame.Angles(0, math.rad(q * 90), 0),
				SKY.marble[n + 1],
				M.Marble
			)
		end
	end
	for n = 0, 7 do
		local cf = base * CFrame.Angles(0, math.rad(n * 45 + 22.5), 0)
		buildColumn(m, cf * CFrame.new(0, 1, -8.4 * s), 13 * s, 1.7 * s)
		part(
			m,
			"Entablature",
			Vector3.new(7.9 * s, 2 * s, 2.6 * s),
			cf * CFrame.new(0, 1 + 14 * s, -8.4 * s) * CFrame.Angles(0, math.rad(0), 0),
			SKY.marble[3],
			M.Marble
		)
		part(
			m,
			"Entablature",
			Vector3.new(7.6 * s, 1.9 * s, 2.4 * s),
			base * CFrame.Angles(0, math.rad(n * 45), 0) * CFrame.new(0, 1 + 14.05 * s, -8.2 * s),
			SKY.marble[2],
			M.Marble
		)
	end
	for n = 0, 4 do
		local w = (18.4 - n * n * 0.85) * s
		for q = 0, 1 do
			part(
				m,
				"Dome",
				Vector3.new(w, 1.9 * s, w) * Vector3.new(0.8 + q * 0.06, 1, 0.8 + q * 0.06),
				base * CFrame.new(0, 1 + (15.9 + n * 1.75) * s + q * 0.07, 0) * CFrame.Angles(0, math.rad(q * 45), 0),
				if n == 0 then SKY.gold[q + 1] else SKY.marble[(n + q) % 3 + 1],
				if n == 0 then M.SmoothPlastic else M.Marble
			)
		end
	end
	part(m, "Finial", Vector3.new(1.6, 4.4, 1.6) * s, base * CFrame.new(0, 1 + 25.6 * s, 0), SKY.gold[1])
	local relic = model(m, "RotundaRelic")
	local center = base * CFrame.new(0, 1 + 5 * s, 0)
	light(neon(relic, "Star", Vector3.one * 2 * s, center * CFrame.Angles(0.6, 0.4, 0.8), SKY.glow), 24, 1)
	spin(relic, center, 24, 0.5, 0.25)
	part(m, "Pedestal", Vector3.new(3, 2.4, 3) * s, base * CFrame.new(0, 1 + 1.2 * s, 0), SKY.marbleDark[1], M.Marble)
end

local function buildGoldTree(parent: Instance, x: number, y: number, z: number, h: number)
	local m = model(parent, "GoldenTree")
	local base = at(x, y, z) * CFrame.Angles(0, math.rad(rng:NextNumber(0, 90)), 0)
	local w = h * 0.07
	part(m, "Trunk", Vector3.new(w, h * 0.56, w), base * CFrame.new(0, h * 0.27, 0), H("f0eae0"), M.Wood)
	for n, l in
		{
			{ 0, 0.72, 0, 0.42 },
			{ 0.17, 0.6, 0.08, 0.28 },
			{ -0.18, 0.64, -0.06, 0.3 },
			{ 0.05, 0.62, -0.2, 0.27 },
			{ -0.04, 0.88, 0.05, 0.26 },
		}
	do
		local s = l[4] * h
		local cf = base * CFrame.new(l[1] * h, l[2] * h, l[3] * h) * CFrame.Angles(0, n, 0)
		ghost(part(m, "Leaves", Vector3.new(s, s * 0.72, s), cf, SKY.leaf[n % 3 + 1]))
	end
end

local function buildFlowers(parent: Instance, x: number, y: number, z: number)
	local m = model(parent, "Flowers")
	for n = 1, 5 do
		local a, d = rng:NextNumber(0, 6.28), rng:NextNumber(0.5, 3)
		local cf = at(x + math.cos(a) * d, y, z + math.sin(a) * d)
		local h = rng:NextNumber(0.7, 1.5)
		ghost(part(m, "Stem", Vector3.new(0.2, h, 0.2), cf * CFrame.new(0, h / 2, 0), SKY.grass[2]))
		ghost(part(m, "Petals", Vector3.new(0.8, 0.5, 0.8), cf * CFrame.new(0, h, 0), SKY.pink[n % 3 + 1]))
	end
end

local function buildRuneStone(parent: Instance, x: number, y: number, z: number, yaw: number)
	local m = model(parent, "RuneStone")
	local base = at(x, y, z) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(-5), 0, 0)
	part(m, "Slab", Vector3.new(5.6, 11, 2), base * CFrame.new(0, 4.9, 0), SKY.marbleDark[1], M.Marble)
	part(m, "SlabTop", Vector3.new(4, 1.6, 1.9), base * CFrame.new(0, 11, 0), SKY.marble[2], M.Marble)
	for n, g in
		{
			{ 0, 8.4, 2.4, 0.5 },
			{ 0, 7.2, 0.5, 2.6 },
			{ -1.1, 5.2, 0.5, 1.8 },
			{ 1.1, 5.2, 0.5, 1.8 },
			{ 0, 3.4, 2.6, 0.5 },
			{ 0, 2.2, 0.5, 1.4 },
		}
	do
		neon(m, "Rune", Vector3.new(g[3], g[4], 0.24 + n * 0.01), base * CFrame.new(g[1], g[2], 1.02), SKY.glow)
	end
end

local function buildBrazier(parent: Instance, x: number, y: number, z: number, lit: boolean)
	local m = model(parent, "GoldenBrazier")
	local base = at(x, y, z)
	part(m, "Foot", Vector3.new(3.6, 1, 3.6), base * CFrame.new(0, 0.45, 0), SKY.marble[2], M.Marble)
	part(m, "Stem", Vector3.new(1.3, 4.4, 1.3), base * CFrame.new(0, 3, 0), SKY.gold[2])
	part(m, "Bowl", Vector3.new(4, 1.2, 4), base * CFrame.new(0, 5.6, 0), SKY.gold[1])
	local fire = neon(m, "Fire", Vector3.new(2.2, 1.8, 2.2), base * CFrame.new(0, 6.8, 0), H("ff9a1e"))
	neon(m, "Fire", Vector3.new(1.2, 1.6, 1.2), base * CFrame.new(0.2, 8.2, 0), H("ffc030"))
	if lit then
		light(fire, 26, 1.2, H("ffb850"))
	end
end

-- Cascade : bassin au bord du plateau, puis rideau d'eau qui se perd dans le vide
-- Étang aux contours arrondis : disques qui se recouvrent (berge, eau claire, eau profonde), galets et nénuphars
local function buildPond(parent: Instance, x: number, y: number, z: number)
	local m = model(parent, "GardenPond")
	local function disc(name: string, dx: number, top: number, dz: number, r: number, color: Color3, material)
		local cf = at(x + dx, y + top - 0.15, z + dz) * CFrame.Angles(0, 0, math.pi / 2)
		local p = ghost(part(m, name, Vector3.new(0.3, r * 2, r * 2), cf, color, material))
		p.Shape = Enum.PartType.Cylinder
		p.CastShadow = false
		return p
	end
	local lobes = { { -7, 2, 10 }, { 3, 5, 9 }, { 8, -3, 8.5 }, { -1, -5, 8 } }
	for _, l in lobes do
		disc("PondBank", l[1], 0.12, l[2], l[3] + 1.4, SKY.marble[2], M.Marble)
		disc("PondWater", l[1], 0.18, l[2], l[3], SKY.water[1])
		disc("PondDeep", l[1], 0.24, l[2], l[3] - 3.2, SKY.water[3])
	end
	disc("PondDeep", 1, 0.24, 0, 4, SKY.water[3]) -- comble le creux entre les quatre disques
	-- Galets sur la berge, seulement là où aucun autre disque ne passe
	for n = 0, 25 do
		local a = n / 26 * math.pi * 2
		local reach = 0
		for _, l in lobes do
			local along = l[1] * math.cos(a) + l[2] * math.sin(a)
			local across = l[2] * math.cos(a) - l[1] * math.sin(a)
			local r = l[3] + 0.7
			if math.abs(across) < r then
				reach = math.max(reach, along + math.sqrt(r * r - across * across))
			end
		end
		local s = 1 + n * 7 % 5 * 0.25
		local cf = at(x + math.cos(a) * reach, y + 0.25, z + math.sin(a) * reach) * CFrame.Angles(0, n * 1.3, 0)
		ghost(part(m, "PondStone", Vector3.new(s * 1.5, s * 0.8, s * 1.2), cf, SKY.marbleDark[n % 2 + 1], M.Slate))
	end
	for n, p in { { -10, 5, 3.4 }, { -6.5, 7, 2.4 }, { 8, -6, 3 }, { 5, 8, 2.6 } } do
		disc("LilyPad", p[1], 0.34, p[2], p[3] / 2, SKY.grass[n % 2 + 1])
		if n % 2 == 1 then
			local cf = at(x + p[1], y + 0.6, z + p[2]) * CFrame.Angles(0, 0.6, 0)
			ghost(part(m, "LilyFlower", Vector3.new(0.9, 0.6, 0.9), cf, SKY.pink[1]))
		end
	end
end

local function buildWaterfall(parent: Instance, x: number, y: number, edge: number, w: number)
	local m = model(parent, "Waterfall")
	for n, s in { { w + 5, 20 }, { w + 2.4, 17.4 }, { w, 15.6 } } do
		local tone = if n == 1 then SKY.marble[2] else SKY.water[n]
		flat(
			m,
			"Basin",
			s[1],
			s[2],
			at(x, y - 0.1 + n * 0.05, edge + 9),
			tone,
			if n == 1 then M.Marble else M.SmoothPlastic
		)
	end
	local top = y + 0.2
	for n = 1, 5 do
		local h = 17 + n * 1.5
		local p = neon(
			m,
			"Fall",
			Vector3.new(w - n * 0.7, h, 1.4 + n % 2 * 0.4),
			at(x + n % 2 * 0.4, top - h / 2, edge - 7.6 - n * 0.2),
			H("8fc4dc")
		)
		p.Transparency = 0.12 + n * 0.14
		top -= h - 0.8
	end
	local lip = ghost(part(m, "FallLip", Vector3.new(w * 0.8, 1, 1), at(x, y - 1, edge - 9), SKY.water[2]))
	lip.Transparency = 1
	emitter(lip, {
		Name = "Mist",
		Texture = "rbxasset://textures/particles/smoke_main.dds",
		Color = ColorSequence.new(Color3.new(1, 1, 1)),
		Size = NumberSequence.new(3, 7),
		Transparency = fade(0.7),
		Lifetime = range(3, 4),
		Rate = 7,
		EmissionDirection = Enum.NormalId.Bottom,
		Speed = range(16, 22),
		LightEmission = 0.3,
	})
end

-- Grand temple (façade vers l'arrivée). Le soubassement est creux : salle secrète, entrée par l'arrière, sous le lierre
local TEMPLE = { w = 66, d = 52, h = 10.8 }
local function buildTemple(parent: Instance, x: number, y: number, z: number)
	local m = model(parent, "SunTemple")
	local function box(
		name: string,
		w: number,
		h: number,
		l: number,
		cx: number,
		cy: number,
		cz: number,
		color: Color3,
		mat: Enum.Material?
	)
		return part(m, name, Vector3.new(w, h, l), at(x + cx, y + cy, z + cz), color, mat or M.Marble)
	end
	local W, D, HP = TEMPLE.w, TEMPLE.d, TEMPLE.h
	-- soubassement : quatre murs et un plancher
	box("Podium", W, HP - 1.2, 2, 0, (HP - 1.2) / 2 - 0.1, -D / 2 + 1, SKY.marble[2])
	for _, side in { -1, 1 } do
		box("Podium", 2, HP - 1.2, D - 4.1, side * (W / 2 - 1), (HP - 1.2) / 2 - 0.1, 0, SKY.marble[2])
		box("Podium", W / 2 - 4, HP - 1.2, 2, side * (W / 4 + 2), (HP - 1.2) / 2 - 0.1, D / 2 - 1, SKY.marble[2])
	end
	box("Podium", 8.2, 1.4, 2.1, 0, HP - 1.95, D / 2 - 1, SKY.marble[1])
	box("Floor", W + 2, 1.3, D + 2, 0, HP - 0.65, 0, SKY.marble[1])
	box("GoldBand", W + 2.5, 0.5, D + 2.5, 0, HP - 1.4, 0, SKY.gold[1], M.SmoothPlastic)
	for n = 1, 18 do
		local top = n * 0.6 - (if n == 18 then 0.05 else 0)
		box("Step", 32, top + 0.5, 1.5, 0, top / 2 - 0.25, -D / 2 - 1.05 - (18 - n) * 1.5 - 0.7, SKY.marble[n % 2 + 1])
	end
	for _, side in { -1, 1 } do
		box("StairWall", 4, 7, 24, side * 18.2, 3, -D / 2 - 13.2, SKY.marbleDark[1])
		box("StairWall", 4.4, 5, 8, side * 18.2, 9, -D / 2 - 5.2, SKY.marble[1])
	end
	-- colonnade
	local H0 = 24
	for n = 0, 5 do
		for _, side in { -1, 1 } do
			buildColumn(m, at(x - 27.5 + n * 11, y + HP, z + side * (D / 2 - 3)), H0, 3)
		end
	end
	for n = 1, 3 do
		for _, side in { -1, 1 } do
			buildColumn(m, at(x + side * 27.5, y + HP, z - D / 2 + 3 + n * 11.5), H0, 3)
		end
	end
	local top = HP + H0
	box("Entablature", W - 2, 3.4, D - 1, 0, top + 1.7, 0, SKY.marble[3])
	box("GoldBand", W - 1.2, 0.8, D - 0.2, 0, top + 3.6, 0, SKY.gold[1], M.SmoothPlastic)
	for n = 0, 6 do
		box("Pediment", (W + 1) * (1 - n / 7.4), 2.3, D + 1 - n * 0.6, 0, top + 5.1 + n * 2.2, 0, SKY.marble[n % 3 + 1])
	end
	box("RoofRidge", 5, 1.6, D - 6, 0, top + 20.8, 0, SKY.gold[1], M.SmoothPlastic)
	buildSun(m, at(x, y + top + 9.6, z - D / 2 - 1.2) * CFrame.Angles(0, 0, 0), 1.15)
	-- sanctuaire
	for _, side in { -1, 1 } do
		box("Cella", 1.6, H0 - 0.2, 26, side * 17, HP + H0 / 2, 6, SKY.marble[2])
		box("Cella", 12, H0 - 0.3, 1.6, side * 11.7, HP + H0 / 2, -6.4, SKY.marble[2])
	end
	box("Cella", 34, H0 - 0.25, 1.6, 0, HP + H0 / 2, 18.4, SKY.marble[2])
	box("CellaDoorTop", 12, 9, 1.7, 0, top - 4.6, -6.4, SKY.marble[1])
	box("Altar", 8, 3, 4, 0, HP + 1.4, 10, SKY.gold[2], M.SmoothPlastic)
	local relic = model(m, "AstralAnchor")
	local c = at(x, y + HP + 9, z + 10)
	light(
		neon(relic, "AnchorHeart", Vector3.one * 2.6, c * CFrame.Angles(0.6, 0.4, 0.8), H("8a6cf0")),
		36,
		1.5,
		H("b8a0ff")
	)
	ring(relic, "AnchorRing", c, 4.2, 12, Vector3.new(2.3, 0.7, 0.7), function(n)
		return SKY.gold[n % 3 + 1]
	end, M.SmoothPlastic, true)
	spin(relic, c, 20, 0.6, 0.22)
	return m
end

-- Anneau-grappin d'or géant sur un socle à degrés
local function buildGreatRing(parent: Instance, x: number, y: number, z: number, s: number)
	local m = model(parent, "GreatRing")
	for n, w in { 26, 20, 14 } do
		part(m, "Plinth", Vector3.new(w, 1.8, w * 0.7) * s, at(x, y + (n * 1.6 - 0.75) * s, z), SKY.marble[n], M.Marble)
	end
	local c = at(x, y + 21 * s, z)
	ring(m, "Ring", c, 14 * s, 22, Vector3.new(4.5, 2.8, 2.8) * s, function(n)
		return SKY.gold[n % 3 + 1]
	end, M.SmoothPlastic, true)
	ring(m, "RingGlow", c, 12.4 * s, 22, Vector3.new(3.6, 0.6, 1.2) * s, function()
		return SKY.glow
	end, M.Neon, true)
	for _, side in { -1, 0, 1 } do
		local cf = c * CFrame.Angles(0, 0, math.rad(180 + side * 34)) * CFrame.new(0, 14 * s, 0)
		if side ~= 0 then
			for q = 1, 3 do
				local w = (3 - q * 0.6) * s
				cf *= CFrame.Angles(0, 0, math.rad(side * -26)) * CFrame.new(0, 2.4 * s, 0)
				part(m, "Claw", Vector3.new(w, 5.2 * s, w), cf, SKY.gold[2])
				cf *= CFrame.new(0, 2.2 * s, 0)
			end
		end
	end
end

local function marbleRail(m: Model, cf: CFrame, top: number, n: number)
	for _, side in { -1, 1 } do
		if n % 3 == 1 then
			part(
				m,
				"Baluster",
				Vector3.new(1.4, 3.4, 1.4),
				cf * CFrame.new(side * 6.3, top + 1.6, 0),
				SKY.marble[3],
				M.Marble
			)
			ghost(
				part(
					m,
					"BalusterCap",
					Vector3.new(1.7, 0.5, 1.7),
					cf * CFrame.new(side * 6.3, top + 3.5, 0),
					SKY.gold[1]
				)
			)
		end
		part(m, "Rail", Vector3.new(0.9, 0.9, 3.2), cf * CFrame.new(side * 6.3, top + 2.6, 0), SKY.marble[2], M.Marble)
	end
end

local SKYWORLD: World = {
	folder = "SkyIslands",
	seed = 777,
	isles = {
		{
			id = "Plaza",
			label = "Cloud Plaza",
			tier = "Beginner",
			x = 0,
			z = 125,
			r = 84,
			y = 8.6,
			group = "Plaza",
			wobble = 12,
		},
		{
			id = "Gardens",
			label = "Golden Gardens",
			tier = "Intermediate",
			x = -210,
			z = 320,
			r = 76,
			y = 20.6,
			group = "Gardens",
			wobble = 14,
		},
		{
			id = "Rotundas",
			label = "Wind Rotundas",
			tier = "Advanced",
			x = 212,
			z = 330,
			r = 76,
			y = 26.6,
			group = "Rotundas",
			wobble = 14,
		},
		{
			id = "Temple",
			label = "Temple of the Sun",
			tier = "Landmark",
			x = 0,
			z = 540,
			r = 104,
			y = 44.6,
			group = "Temple",
			wobble = 12,
		},
	},
	rects = { { x0 = -30, x1 = 54, z0 = 0, z1 = 48, isle = "Plaza" } },
	stairs = {},
	peaks = {},
	paths = {
		{ 0, 0, 0, 230 },
		{ 0, 125, -140, 250 },
		{ 0, 125, 140, 255 },
		{ -210, 320, -280, 380 },
		{ -210, 320, -70, 460 },
		{ 212, 330, 80, 460 },
		{ 0, 410, 0, 540 },
		{ -210, 320, -130, 240 },
		{ 212, 330, 130, 250 },
	},
	style = {
		ground = H("7fbf4c"),
		groundMaterial = M.Grass,
		cap = hex({ "86c653", "74b344", "92d060" }),
		capMaterial = M.Grass,
		capDepth = 3.2,
		rise = 1,
		jag = 1.6,
		rock = hex({ "9c7a5a", "8c6c50", "a88868" }),
		low = hex({ "8d8a94", "7f7c88", "9b98a2" }),
		deep = hex({ "77737f", "6b6874", "85818c" }),
		rockMaterial = M.Slate,
		stair = hex({ "f3eee4", "e8e0d2" }),
		stairMaterial = M.Marble,
		paving = hex({ "f3eee4", "e3dac8", "d5cab8" }),
		light = H("ffd27a"),
	},
	decorate = function(b: any)
		local d = b.decors
		local yP, yG, yR, yT = 8.6, 20.6, 26.6, 44.6
		buildReturnPortal(d.Plaza, yP, SKY.marble, M.Marble, SKY.glow)
		-- Parvis circulaire de marbre, anneau de runes d'or
		local plaza = model(d.Plaza, "MarblePlaza")
		for r = 1, 5 do
			local count = 6 + r * 6
			ring(
				plaza,
				"PlazaStone",
				at(0, yP - 0.12 + r % 2 * 0.05, 125),
				r * 7.4,
				count,
				Vector3.new(r * 7.4 * 6.4 / count, 0.3, 7),
				function(n)
					return SKY.marble[(n + r) % 3 + 1]
				end,
				M.Marble
			)
		end
		flat(plaza, "PlazaHeart", 9, 9, at(0, yP - 0.02, 125), SKY.gold[1], M.SmoothPlastic)
		light(
			flat(plaza, "PlazaSun", 5, 5, at(0, yP + 0.05, 125) * CFrame.Angles(0, 0.785, 0), SKY.glow, M.Neon),
			30,
			1
		)
		for _, r in { 22.4, 33.4 } do
			ring(plaza, "RuneRing", at(0, yP + 0.03, 125), r, 40, Vector3.new(r * 0.158, 0.3, 0.8), function()
				return SKY.glow
			end, M.Neon)
		end
		ring(plaza, "RuneMark", at(0, yP + 0.03, 125), 27.8, 16, Vector3.new(1, 0.3, 4.4), function()
			return SKY.glow
		end, M.Neon)
		b.reserve(0, 125, 40)
		for n, p in { { -14, 60 }, { 14, 60 }, { -46, 160 }, { 46, 160 }, { -46, 90 }, { 48, 92 } } do
			buildBrazier(d.Plaza, p[1], yP, p[2], n % 2 == 1)
			b.reserve(p[1], p[2], 4)
		end
		buildGreatRing(d.Plaza, -76, yP, 130, 0.62)
		b.reserve(-76, 130, 12)
		buildGreatRing(d.Temple, -72, yT, 575, 1)
		b.reserve(-72, 575, 17)
		buildTemple(d.Temple, 0, yT, 572)
		b.reserve(0, 560, 46)
		b.reserve(0, 585, 44)
		for _, p in { { -30, 480 }, { 30, 480 } } do
			buildBrazier(d.Temple, p[1], yT, p[2], true)
			b.reserve(p[1], p[2], 4)
		end
		for n, p in { { 212, 345, 1.15 }, { 160, 300, 0.75 }, { 256, 296, 0.8 } } do
			buildRotunda(d.Rotundas, p[1], yR, p[2], p[3])
			b.reserve(p[1], p[2], 15 * p[3] + 2)
			if n == 1 then
				ring(d.Rotundas, "RotundaPath", at(p[1], yR - 0.05, p[2]), 19, 20, Vector3.new(5, 0.3, 4), function(q)
					return SKY.marble[q % 3 + 1]
				end, M.Marble)
			end
		end
		buildRotunda(d.Gardens, -236, yG, 360, 0.9)
		b.reserve(-236, 360, 16)
		buildRotunda(d.Temple, 78, yT, 560, 0.8)
		b.reserve(78, 560, 15)
		buildPond(d.Gardens, -196, yG, 300)
		b.reserve(-196, 300, 21)
		for _, s in
			{
				{ "Plaza", -5, 9 },
				{ "Gardens", -19, 11 },
				{ "Rotundas", 19, 11 },
				{ "Temple", -6, 13 },
				{ "Temple", 6, 10 },
			} :: { any }
		do
			local isle = b.byId[s[1]]
			local k = b.firstRow(s[2], s[1])
			if k then
				buildWaterfall(d[s[1]], s[2] * CELL, isle.y, k * CELL, s[3])
				b.reserve(s[2] * CELL, k * CELL + 9, 12)
			end
		end
		for n, p in
			{
				{ "Gardens", -170, 350, 30 },
				{ "Gardens", -262, 306, -50 },
				{ "Temple", 50, 468, 24 },
				{ "Temple", -50, 468, -24 },
				{ "Rotundas", 190, 276, 16 },
				{ "Plaza", 74, 140, 60 },
			} :: { any }
		do
			buildRuneStone(d[p[1]], p[2], b.byId[p[1]].y, p[3], p[4])
			b.reserve(p[2], p[3], 5 + n % 2)
		end
		-- Ponts de marbre
		local function link(a: string, c: string)
			local ia, ic = b.byId[a], b.byId[c]
			local p, q = b.shore(a, ic.x, ic.z), b.shore(c, ia.x, ia.z)
			buildBridge(
				b.bridges,
				`Bridge_{a}_{c}`,
				Vector3.new(p.X, ia.y, p.Y),
				Vector3.new(q.X, ic.y, q.Y),
				13,
				SKY.marble,
				M.Marble,
				marbleRail
			)
		end
		link("Plaza", "Gardens")
		link("Plaza", "Rotundas")
		link("Plaza", "Temple")
		link("Gardens", "Temple")
		link("Rotundas", "Temple")

		for id, n in { Plaza = 7, Gardens = 20, Rotundas = 9, Temple = 11 } :: { [string]: number } do
			b.scatter(id, n, 6, 42, function(x, y, z)
				buildGoldTree(d[id], x, y, z, rng:NextNumber(16, 25))
			end)
			b.scatter(id, if id == "Gardens" then 26 else 11, 3, 30, function(x, y, z)
				buildFlowers(d[id], x, y, z)
			end)
			b.scatter(id, 6, 4, 40, function(x, y, z)
				local s = rng:NextNumber(3, 5.4)
				local m = model(d[id], "Bush")
				part(m, "Bush", Vector3.new(s, s * 0.7, s), at(x, y + s * 0.3, z), SKY.grass[1], M.Grass)
				part(
					m,
					"Bush",
					Vector3.new(s * 0.7, s * 0.6, s * 0.7),
					at(x + s * 0.55, y + s * 0.22, z + 0.8),
					SKY.grass[2],
					M.Grass
				)
			end)
			b.paving(id, 0.02, M.Marble)
		end
		-- Mer de nuages, îlots, arc-en-ciel
		local sea = model(b.backdrop, "CloudSea")
		for n = 1, 130 do
			local a, r = rng:NextNumber(0, math.pi * 2), math.sqrt(rng:NextNumber(0, 1)) * 520
			local s = rng:NextNumber(50, 120)
			local p = ghost(
				part(
					sea,
					"Cloud",
					Vector3.new(s, rng:NextNumber(14, 26), s * rng:NextNumber(0.6, 1)),
					at(math.cos(a) * r, -66 - rng:NextNumber(0, 12) + n * 0.02, 350 + math.sin(a) * r),
					pick(SKY.cloud)
				)
			)
			p.CastShadow = false
		end
		for n = 1, 34 do
			local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(330, 500)
			local m = model(sea, "Cumulus")
			local x, z, y = math.cos(a) * r, 350 + math.sin(a) * r, rng:NextNumber(-20, 90)
			if z < 40 and math.abs(x) < 90 then
				continue
			end
			for q = 1, 4 do
				local s = rng:NextNumber(16, 34)
				local cf = at(
					x + (q - 2.5) * 15,
					y + (if q == 2 or q == 3 then 5 else 0) + n * 0.03 + q * 0.1,
					z + rng:NextNumber(-7, 7)
				)
				ghost(part(m, "Puff", Vector3.new(s, s * 0.6, s * 0.8), cf, pick(SKY.cloud))).CastShadow = false
			end
		end
		for n, f in
			{
				{ -100, 40, 330, 17 },
				{ 98, 34, 280, 15 },
				{ -330, 60, 480, 26 },
				{ 336, 74, 500, 28 },
				{ 120, 88, 720, 26 },
				{ -150, 96, 740, 24 },
				{ -300, 30, 150, 24 },
				{ 310, 40, 160, 24 },
			}
		do
			local m = buildFloater(b.backdrop, f[1], f[2], f[3], f[4], 8, b.style)
			buildGoldTree(m, f[1] - 3, f[2], f[3] + 3, 17)
			if n > 2 and n % 2 == 1 then
				buildRotunda(m, f[1] + 6, f[2], f[3] - 4, 0.55)
			end
		end
		local rainbow = model(b.backdrop, "Rainbow")
		for c, color in { "ff6b6b", "ffa552", "ffe066", "7ddc78", "62b6f0", "a583ea" } do
			for n = 0, 26 do
				local a = math.rad(12 + n * 6)
				local r = 330 - c * 7
				local cf = at(math.cos(a) * r, -30 + math.sin(a) * r * 0.8, 800)
					* CFrame.Angles(0, 0, math.atan2(math.cos(a) * 0.8, -math.sin(a))) -- tangente de l'arc
				local p = ghost(part(rainbow, "Band", Vector3.new(38, 7.2, 1), cf, H(color), M.SmoothPlastic))
				p.Transparency = 0.6
				p.CastShadow = false
			end
		end
		for _, p in { { 0, 125, 8.6 }, { -210, 320, 20.6 }, { 212, 330, 26.6 }, { 0, 530, 44.6 } } do
			sparkles(b.root, "SunMotes", p[1], p[3] + 9, p[2], Vector3.new(150, 16, 150), {
				Name = "Motes",
				Texture = "rbxasset://textures/particles/sparkles_main.dds",
				Color = ColorSequence.new(H("fff0b0"), H("ffc85a")),
				Size = NumberSequence.new(0.7, 0.3),
				Transparency = fade(0.1),
				Lifetime = range(5, 8),
				Rate = 13,
				Speed = range(0.5, 2),
				SpreadAngle = Vector2.new(180, 180),
				LightEmission = 1,
				LightInfluence = 0,
			})
		end
	end,
}

-- Observatoire oublié : salle dans le soubassement du temple, derrière un rideau de lierre (face arrière)
local function buildSkySecret(root: Instance)
	local m = model(root, "Secret_HiddenObservatory")
	local x, y, z = 0, 44.6, 572
	for n = -2, 2 do
		local h = 8.2 - n % 2 * 0.8
		ghost(
			part(
				m,
				"Ivy",
				Vector3.new(1.9, h, 0.7),
				at(x + n * 1.7, y + 9.3 - h / 2, z + 26.4 + n % 2 * 0.3),
				SKY.grass[(n + 2) % 3 + 1],
				M.Grass
			)
		)
	end
	flat(m, "RoomFloor", 60, 46, at(x, y + 0.02, z), SKY.marbleDark[2], M.Marble)
	local dome = H("1f2a5c")
	local ceiling = part(m, "StarVault", Vector3.new(61.6, 0.5, 47.6), at(x, y + 9.1, z), dome)
	ceiling.CastShadow = false
	for n = 1, 46 do
		local s = if n % 7 == 0 then 0.9 else 0.45
		neon(
			m,
			"Star",
			Vector3.new(s, 0.2, s),
			at(x + rng:NextNumber(-28, 28), y + 8.8, z + rng:NextNumber(-21, 21)),
			H("e8d8a0")
		)
	end
	for n, s in { 14, 10.8, 7.6 } do
		part(m, "Dais", Vector3.new(s, 0.5, s), at(x, y - 0.1 + n * 0.42, z), SKY.marble[n], M.Marble)
	end
	local globe = model(m, "StarGlobe")
	local c = at(x, y + 4.6, z)
	light(neon(globe, "Sun", Vector3.one * 1.5, c * CFrame.Angles(0.6, 0.4, 0.8), SKY.glow), 40, 1.6)
	for q = 0, 1 do
		ring(globe, "Orbit", c * CFrame.Angles(0, q * 1.57, 0.5 - q), 3, 14, Vector3.new(1.5, 0.35, 0.35), function(n)
			return SKY.gold[n % 3 + 1]
		end, M.SmoothPlastic, true)
	end
	spin(globe, c, 18, 0.2, 0.2)
	for _, p in { { -24, -17 }, { 24, -17 }, { -24, 17 }, { 24, 17 } } do
		part(m, "Pillar", Vector3.new(3, 9, 3), at(x + p[1], y + 4.4, z + p[2]), SKY.marble[1], M.Marble)
		light(neon(m, "PillarLamp", Vector3.new(3.2, 0.7, 3.2), at(x + p[1], y + 6.4, z + p[2]), SKY.glow), 18, 0.6)
	end
	for n = -1, 1 do
		local shelf = at(x + n * 13, y + 3, z - 22.4)
		part(m, "Shelf", Vector3.new(9, 6, 2), shelf, H("8a6040"), M.Wood)
		for q = -3, 3 do
			ghost(
				part(
					m,
					"Book",
					Vector3.new(0.8, 1.6, 0.4),
					shelf * CFrame.new(q * 1.1, 1.2 - math.abs(q) % 2 * 2.6, 1.1),
					pick(hex({ "b0402e", "2f6ca8", "d6a83a", "3f8f5a" }))
				)
			)
		end
	end
	return m, Vector3.new(x, y + 5, z), Vector3.new(58, 9, 44)
end

-------------------------------------------------------------------------------------------- Dimension mystérieuse

local DIM = {
	black = hex({ "1c1526", "241b30", "171120" }),
	dark = hex({ "33264a", "2b2040", "3c2d56" }),
	stone = hex({ "b9b2c4", "a8a0b6", "c8c2d0" }),
	stoneDark = hex({ "857c96", "766d88" }),
	glow = H("c81ea8"),
	glowSoft = H("8a1c9c"),
	violet = H("7a3cf0"),
	warm = H("ff9a3a"),
}

local function runeCircle(parent: Instance, x: number, y: number, z: number, r: number, lit: boolean)
	local m = model(parent, "RuneCircle")
	local base = at(x, y, z)
	ring(m, "RuneRing", base * CFrame.new(0, 0.02, 0), r, 32, Vector3.new(r * 0.2, 0.3, 0.9), function()
		return DIM.glow
	end, M.Neon)
	ring(m, "RuneRing", base * CFrame.new(0, 0.02, 0), r * 0.64, 20, Vector3.new(r * 0.2, 0.3, 0.7), function()
		return DIM.glowSoft
	end, M.Neon)
	ring(m, "RuneMark", base * CFrame.new(0, 0.04, 0), r * 0.82, 12, Vector3.new(0.8, 0.3, r * 0.2), function()
		return DIM.glow
	end, M.Neon)
	for n = 0, 1 do
		for q = 0, 3 do
			local cf = base
				* CFrame.new(0, 0.03 + n * 0.02, 0)
				* CFrame.Angles(0, math.rad(q * 90 + n * 45), 0)
				* CFrame.new(0, 0, -r * 0.36)
			flat(m, "RuneStar", r * 0.74, 0.7, cf, DIM.glowSoft, M.Neon)
		end
	end
	local heart = flat(m, "RuneHeart", r * 0.2, r * 0.2, base * CFrame.new(0, 0.07, 0), DIM.glow, M.Neon)
	if lit then
		light(heart, r * 2.4, 1.4)
	end
end

-- Pyramide à degrés ; `hollow` : chambre au niveau du sol, faux mur traversable côté arrivée
local function buildPyramid(parent: Instance, x: number, y: number, z: number, size: number, hollow: boolean): Model
	local m = model(parent, "StepPyramid")
	local tiers = math.floor(size / 7)
	local step = size * 0.115
	for n = 0, tiers - 1 do
		local w = size - n * size / tiers * 0.96
		local cy = y + n * step + step / 2 - 0.1
		if hollow and n < 2 then
			-- murs creux
			local t = 5 - n * 1.6
			for _, side in { -1, 1 } do
				part(
					m,
					"Tier",
					Vector3.new(t, step, w),
					at(x + side * (w - t) / 2, cy, z),
					DIM.black[n % 3 + 1],
					M.Slate
				)
			end
			part(m, "Tier", Vector3.new(w - 2 * t, step, t), at(x, cy, z + (w - t) / 2), DIM.black[n % 3 + 1], M.Slate)
			if n == 0 then
				for _, side in { -1, 1 } do
					local l = (w - 2 * t - 7) / 2
					part(
						m,
						"Tier",
						Vector3.new(l, step, t),
						at(x + side * (3.5 + l / 2), cy, z - (w - t) / 2),
						DIM.black[1],
						M.Slate
					)
				end
				-- faux mur : même pierre, traversable, joints à peine lumineux
				ghost(
					part(
						m,
						"FalseWall",
						Vector3.new(7, step, t - 1.2),
						at(x, cy, z - (w - t) / 2 + 0.3),
						DIM.black[1],
						M.Slate
					)
				)
				for _, side in { -1, 1 } do
					neon(
						m,
						"FalseWallSeam",
						Vector3.new(0.2, step * 0.8, 0.3),
						at(x + side * 3.4, cy, z - w / 2 - 0.05),
						DIM.glowSoft
					)
				end
			else
				-- la porte (6,5 studs sous ce degré) monte dans celui-ci : 8,7 studs de haut pour le plus grand avatar
				local l, open, front = (w - 2 * t - 7) / 2, 2.4, z - (w - t) / 2
				for _, side in { -1, 1 } do
					part(
						m,
						"Tier",
						Vector3.new(l, step, t),
						at(x + side * (3.5 + l / 2), cy, front),
						DIM.black[2],
						M.Slate
					)
				end
				part(m, "Tier", Vector3.new(7, step - open, t), at(x, cy + open / 2, front), DIM.black[2], M.Slate)
				ghost(
					part(
						m,
						"FalseWall",
						Vector3.new(7, open, t - 0.8),
						at(x, cy - (step - open) / 2, front + 0.3),
						DIM.black[2],
						M.Slate
					)
				)
			end
		else
			part(m, "Tier", Vector3.new(w, step, w), at(x, cy, z), DIM.black[n % 3 + 1], M.Slate)
		end
		local trim = part(
			m,
			"TierTrim",
			Vector3.new(w + 0.5, 0.8, w + 0.5),
			at(x, cy + step / 2 - 0.55, z),
			DIM.dark[n % 3 + 1],
			M.Slate
		)
		if hollow and n < 2 then
			trim:Destroy()
		end
		if n % 2 == 1 then
			for _, side in { -1, 1 } do
				neon(
					m,
					"TierGlow",
					Vector3.new(w * 0.34, 0.5, 0.4),
					at(x + side * w * 0.2, cy, z - w / 2 - 0.12),
					DIM.glowSoft
				)
			end
		end
	end
	local top = y + tiers * step
	light(
		neon(
			m,
			"Apex",
			Vector3.one * size * 0.045,
			at(x, top + size * 0.05, z) * CFrame.Angles(0.6, 0.4, 0.8),
			DIM.glow
		),
		34,
		1.4
	)
	return m
end

local function buildMonolith(parent: Instance, x: number, y: number, z: number, h: number, yaw: number, lit: boolean)
	local m = model(parent, "Monolith")
	local base = at(x, y, z) * CFrame.Angles(0, math.rad(yaw), 0)
	local w = 3.4 + h * 0.07
	part(m, "MonolithFoot", Vector3.new(w * 1.5, 1.6, w * 1.3), base * CFrame.new(0, 0.7, 0), DIM.dark[1], M.Slate)
	part(m, "Monolith", Vector3.new(w, h, w * 0.7), base * CFrame.new(0, h / 2, 0), DIM.black[1])
	part(m, "MonolithTop", Vector3.new(w * 0.72, h * 0.12, w * 0.52), base * CFrame.new(0, h * 1.05, 0), DIM.black[2])
	-- œil
	local face = base * CFrame.new(0, h * 0.8, w * 0.35 + 0.02)
	local eye = neon(m, "Eye", Vector3.new(w * 0.62, w * 0.24, 0.3), face, DIM.glow)
	neon(m, "Eye", Vector3.new(w * 0.24, w * 0.44, 0.36), face, DIM.glow)
	neon(m, "Pupil", Vector3.new(w * 0.12, w * 0.26, 0.42), face, H("ffd0f4"))
	for n = 1, 3 do
		neon(
			m,
			"Mark",
			Vector3.new(w * (0.5 - n * 0.1), 0.35, 0.3),
			base * CFrame.new(0, h * (0.62 - n * 0.1), w * 0.35 + 0.02),
			DIM.glowSoft
		)
	end
	if lit then
		light(eye, 26, 1.1)
	end
end

local function buildVoidLantern(parent: Instance, x: number, y: number, z: number, lit: boolean, warm: boolean?)
	local m = model(parent, "VoidLantern")
	local base = at(x, y, z)
	local color = if warm then DIM.warm else DIM.glow
	part(m, "Foot", Vector3.new(3, 1.2, 3), base * CFrame.new(0, 0.5, 0), DIM.stoneDark[1], M.Slate)
	part(m, "Post", Vector3.new(1.4, 5.6, 1.4), base * CFrame.new(0, 3.8, 0), DIM.stoneDark[2], M.Slate)
	local core = neon(m, "Lamp", Vector3.new(1.9, 2.2, 1.9), base * CFrame.new(0, 7.7, 0), color)
	part(m, "Cap", Vector3.new(3, 0.8, 3), base * CFrame.new(0, 9.2, 0), DIM.black[2], M.Slate)
	if lit then
		light(core, 24, 1.1, color)
	end
end

local function buildFloatingCube(parent: Instance, x: number, y: number, z: number, s: number, halo: boolean)
	local m = model(parent, "FloatingCube")
	local c = at(x, y, z) * CFrame.Angles(rng:NextNumber(0, 0.6), rng:NextNumber(0, 3), rng:NextNumber(0, 0.6))
	ghost(part(m, "Cube", Vector3.one * s, c, pick(DIM.black), M.Slate))
	ghost(part(m, "Cube", Vector3.one * s * 0.55, c * CFrame.new(s * 0.42, s * 0.4, s * 0.1), pick(DIM.dark), M.Slate))
	if halo then
		ring(
			m,
			"Halo",
			CFrame.new(c.Position) * CFrame.Angles(0.35, 0, 0.2),
			s * 1.05,
			18,
			Vector3.new(s * 0.38, 0.5, 0.5),
			function()
				return DIM.glow
			end,
			M.Neon
		)
	else
		neon(m, "Seam", Vector3.new(s * 1.02, s * 0.1, s * 0.4), c * CFrame.new(0, -s * 0.2, 0), DIM.glowSoft)
	end
	spin(m, c, rng:NextNumber(-9, 9), rng:NextNumber(0.8, 2), rng:NextNumber(0.08, 0.16))
end

local function buildPixels(parent: Instance, x: number, y: number, z: number, spread: number)
	local m = model(parent, "PixelShards")
	for n = 1, 7 do
		local s = rng:NextNumber(0.5, 1.6)
		local cf = at(
			x + rng:NextNumber(-spread, spread),
			y + rng:NextNumber(-spread, spread) * 0.6,
			z + rng:NextNumber(-spread, spread)
		)
		neon(m, "Pixel", Vector3.one * s, cf, if n % 3 == 0 then DIM.violet else DIM.glow)
	end
	spin(m, at(x, y, z), rng:NextNumber(-14, 14), 1.2, 0.12)
end

-- Cube-miroir du fond : grand escalier, cadre carré, verre violet, silhouette d'un chasseur à l'intérieur
local function buildMirror(parent: Instance, x: number, y: number, z: number)
	local m = model(parent, "MirrorCube")
	local tiers = 10
	for n = 1, tiers do
		local w = 52 - n * 1.6
		part(
			m,
			"MirrorStep",
			Vector3.new(w, 0.65, 46 - n * 3),
			at(x, y - 0.33 + n * 0.6, z + n * 0.75),
			DIM.stone[n % 2 + 1],
			M.Slate
		)
	end
	local top = y + tiers * 0.6
	local c = at(x, top + 14, z + 10)
	for _, side in { -1, 1 } do
		part(m, "Frame", Vector3.new(3, 31, 3.4), c * CFrame.new(side * 14, 1.4, 0), DIM.black[1], M.Slate)
		part(m, "Frame", Vector3.new(31.2, 3, 3.2), c * CFrame.new(0, side * 14.2 + 0.6, 0), DIM.black[2], M.Slate)
		neon(m, "FrameGlow", Vector3.new(0.7, 25, 0.5), c * CFrame.new(side * 12.3, 0.6, 1.6), DIM.glow)
		neon(m, "FrameGlow", Vector3.new(24.6, 0.7, 0.5), c * CFrame.new(0, side * 12.3 + 0.6, 1.6), DIM.glow)
	end
	local glass =
		ghost(part(m, "MirrorGlass", Vector3.new(24.6, 24.6, 10), c * CFrame.new(0, 0.6, -5.4), H("7a5cd8"), M.Glass))
	glass.Transparency = 0.45
	light(
		neon(m, "MirrorDepth", Vector3.new(20, 20, 0.4), c * CFrame.new(0, 0.6, -10.6), H("3a1c6c")),
		46,
		1.6,
		H("b070ff")
	)
	-- silhouette et son grappin
	local s = c * CFrame.new(0, -7.6, -6)
	for _, b in
		{
			{ 2.6, 4, 1.4, 0, 3.6 },
			{ 1.2, 3.8, 1.3, -0.7, 0 },
			{ 1.2, 3.8, 1.3, 0.7, 0 },
			{ 1.9, 1.9, 1.9, 0, 6.6 },
			{ 1, 3.6, 1.1, -1.9, 3.8 },
			{ 3.8, 1, 1.1, 3, 5 },
			{ 1.6, 1.8, 1.8, 5.4, 5 },
		}
	do
		ghost(part(m, "Silhouette", Vector3.new(b[1], b[2], b[3]), s * CFrame.new(b[4], b[5], 0), H("0d0914")))
	end
	for _, side in { -1, 1 } do
		buildVoidLantern(m, x + side * 20, y + 1.7, z - 14, true, true)
	end
end

local DIMENSION: World = {
	folder = "ForgottenDimension",
	seed = 1313,
	isles = {
		{
			id = "Runes",
			label = "Rune Esplanade",
			tier = "Beginner",
			x = 0,
			z = 125,
			r = 84,
			y = 12.2,
			group = "Main",
			wobble = 10,
		},
		{
			id = "Monoliths",
			label = "Monolith Field",
			tier = "Intermediate",
			x = -172,
			z = 306,
			r = 80,
			y = 12.2,
			group = "Main",
			wobble = 12,
		},
		{
			id = "Pyramids",
			label = "Inverted Pyramids",
			tier = "Advanced",
			x = 172,
			z = 312,
			r = 80,
			y = 24.2,
			group = "Main",
			wobble = 12,
		},
		{
			id = "Mirror",
			label = "Mirror Plaza",
			tier = "Landmark",
			x = 0,
			z = 548,
			r = 98,
			y = 36.2,
			group = "Main",
			wobble = 10,
		},
	},
	rects = {
		{ x0 = -30, x1 = 54, z0 = 0, z1 = 48, isle = "Runes" },
		{ x0 = 58, x1 = 110, z0 = 168, z1 = 240, isle = "Runes" },
		{ x0 = 58, x1 = 110, z0 = 240, z1 = 300, isle = "Pyramids" },
		{ x0 = -110, x1 = -28, z0 = 240, z1 = 324, isle = "Monoliths" },
		{ x0 = -28, x1 = 28, z0 = 180, z1 = 444, isle = "Runes" },
		{ x0 = -40, x1 = 40, z0 = 444, z1 = 500, isle = "Mirror" },
	},
	stairs = {
		{ name = "Stairs_Runes_Pyramids", x = 84, top = 240, y = 12.2, flights = 1, width = 22 },
		{ name = "Stairs_Runes_Mirror", x = 0, top = 444, y = 12.2, flights = 2, width = 26 },
	},
	peaks = {},
	paths = {
		{ 0, 0, 0, 548 },
		{ 0, 130, 84, 200 },
		{ 84, 200, 84, 256 },
		{ 84, 256, 172, 312 },
		{ 0, 282, -172, 306 },
	},
	style = {
		ground = H("3d3052"),
		groundMaterial = M.Slate,
		cap = hex({ "2d2240", "352849", "271d38" }),
		capMaterial = M.Slate,
		capDepth = 6,
		rise = 1.6,
		jag = 9,
		rock = hex({ "2a1f3b", "231932", "32264a" }),
		low = hex({ "1b1328", "221833", "160f21" }),
		deep = hex({ "181024", "1f152f", "120c1b" }),
		rockMaterial = M.Slate,
		stair = hex({ "b9b2c4", "a8a0b6" }),
		stairMaterial = M.Slate,
		paving = hex({ "544566", "493b5c", "605073" }),
		light = H("e060ff"),
	},
	decorate = function(b: any)
		local d = b.decors
		local y0, yP, yM = 12.2, 24.2, 36.2
		buildReturnPortal(d.Runes, y0, DIM.black, M.Slate, DIM.glow)
		-- Avenue de pierre pâle, de l'arrivée au grand escalier
		local avenue = model(d.Runes, "PaleAvenue")
		for n = 0, 48 do
			local z = 39 + n * 7
			if z > 374 or math.abs(z - 125) < 30 then
				continue
			end
			for q = -1, 1 do
				flat(
					avenue,
					"AvenueStone",
					6.6,
					6.6,
					at(q * 6.8, y0 - 0.06 + (n + q) % 2 * 0.05, z),
					DIM.stone[(n + q) % 3 + 1],
					M.Slate
				)
			end
			if n % 4 == 0 and (z < 90 or z > 190) then
				for _, side in { -1, 1 } do
					buildVoidLantern(avenue, side * 14, y0, z, n % 8 == 0)
					b.reserve(side * 14, z, 3)
				end
			end
			if z > 196 then
				for _, side in { -1, 1 } do
					local open = side < 0 and z > 246 and z < 322 -- passage vers les monolithes
					if not open then
						part(
							avenue,
							"Kerb",
							Vector3.new(1.6, 2.2, 6.8),
							at(side * 17.6, y0 + 1, z),
							DIM.stoneDark[n % 2 + 1],
							M.Slate
						)
						neon(avenue, "KerbGlow", Vector3.new(0.5, 0.5, 6.4), at(side * 17.6, y0 + 2.3, z), DIM.glow)
					end
				end
			end
		end
		-- Plate-forme centrale à degrés, trois cercles de runes
		for n = 1, 3 do
			local w = 52 - n * 7
			for q = 0, 1 do
				local cf = at(0, y0 - 0.32 + n * 0.55 + q * 0.03, 125) * CFrame.Angles(0, math.rad(q * 45), 0)
				part(
					d.Runes,
					"CentralStep",
					Vector3.new(w * 0.86, 0.6, w * 0.86),
					cf,
					DIM.stone[(n + q) % 3 + 1],
					M.Slate
				)
			end
		end
		runeCircle(d.Runes, 0, y0 + 1.46, 125, 12, true)
		b.reserve(0, 125, 34)
		runeCircle(d.Runes, -56, y0, 138, 13, true)
		b.reserve(-56, 138, 15)
		runeCircle(d.Runes, 56, y0, 118, 11, false)
		b.reserve(56, 118, 13)
		runeCircle(d.Monoliths, -172, y0, 306, 20, true)
		b.reserve(-172, 306, 22)
		runeCircle(d.Pyramids, 150, yP, 330, 14, true)
		b.reserve(150, 330, 16)
		runeCircle(d.Mirror, 0, yM, 512, 22, true)
		b.reserve(0, 512, 24)
		buildPyramid(d.Pyramids, 214, yP, 318, 56, true)
		b.reserve(214, 318, 40)
		buildPyramid(d.Pyramids, 158, yP, 376, 30, false)
		b.reserve(158, 376, 21)
		buildPyramid(d.Pyramids, 150, yP, 262, 20, false)
		b.reserve(150, 262, 14)
		buildPyramid(d.Monoliths, -234, y0, 356, 28, false)
		b.reserve(-234, 356, 20)
		buildPyramid(d.Mirror, -74, yM, 580, 34, false)
		b.reserve(-74, 580, 24)
		buildPyramid(d.Mirror, 76, yM, 574, 26, false)
		b.reserve(76, 574, 19)
		buildMirror(d.Mirror, 0, yM, 590)
		b.reserve(0, 590, 34)
		for n = 0, 9 do
			local a = math.rad(n * 36 + 18)
			local x, z = -172 + math.cos(a) * 46, 306 + math.sin(a) * 46
			if b.free(x, z, 5) then
				buildMonolith(
					d.Monoliths,
					x,
					y0,
					z,
					24 + n * 17 % 22,
					-math.deg(math.atan2(math.cos(a) * -46, math.sin(a) * 46)),
					n % 3 == 0
				)
				b.reserve(x, z, 5)
			end
		end
		for id, n in { Runes = 5, Monoliths = 12, Pyramids = 7, Mirror = 9 } :: { [string]: number } do
			b.scatter(id, n, 6, 46, function(x, y, z)
				buildMonolith(d[id], x, y, z, rng:NextNumber(15, 38), rng:NextNumber(-25, 25), rng:NextNumber() < 0.3)
			end)
			b.scatter(id, 7, 5, 42, function(x, y, z)
				local m = model(d[id], "VoidRubble")
				for q = 1, 3 do
					local s = rng:NextNumber(1.6, 4)
					part(
						m,
						"Rubble",
						Vector3.one * s,
						at(x + rng:NextNumber(-3, 3), y + s * 0.3, z + rng:NextNumber(-3, 3)) * CFrame.Angles(0, q, 0),
						pick(DIM.dark),
						M.Slate
					)
				end
				neon(m, "RubbleGlow", Vector3.new(1, 0.6, 1), at(x, y + 0.3, z), DIM.glowSoft)
			end)
			b.paving(id, 0.3, M.Slate)
			local isle = b.byId[id]
			for _ = 1, 6 do
				local a, r = rng:NextNumber(0, 6.28), rng:NextNumber(20, isle.r)
				buildFloatingCube(
					b.root,
					isle.x + math.cos(a) * r,
					isle.y + rng:NextNumber(24, 48),
					isle.z + math.sin(a) * r,
					rng:NextNumber(4, 9),
					false
				)
				buildPixels(
					b.root,
					isle.x - math.cos(a) * r,
					isle.y + rng:NextNumber(12, 34),
					isle.z - math.sin(a) * r,
					7
				)
			end
		end
		buildFloatingCube(b.root, 74, 74, 420, 18, true)
		buildFloatingCube(b.root, -84, 66, 200, 11, true)
		-- Veines lumineuses des falaises
		b.edges(0.22, function(c: any, x: number, z: number, out: any)
			local h = rng:NextNumber(5, 14)
			local cf = at(x + out.X * 6.9, c.y - 5 - h / 2, z + out.Y * 6.9)
			neon(
				b.cliffs[c.owner],
				"CliffVein",
				Vector3.new(if out.X ~= 0 then 0.5 else 1, h, if out.X ~= 0 then 1 else 0.5),
				cf,
				DIM.glowSoft
			)
		end)
		for _, p in { { 0, 125, 12.2 }, { -172, 306, 12.2 }, { 172, 312, 24.2 }, { 0, 540, 36.2 } } do
			sparkles(b.root, "VoidMist", p[1], p[3] + 3, p[2], Vector3.new(160, 4, 160), {
				Name = "Mist",
				Texture = "rbxasset://textures/particles/smoke_main.dds",
				Color = ColorSequence.new(H("8a78a8"), H("4c3a68")),
				Size = NumberSequence.new(12, 24),
				Transparency = fade(0.86),
				Lifetime = range(8, 12),
				Rate = 5,
				Speed = range(0.6, 2),
				SpreadAngle = Vector2.new(180, 20),
				RotSpeed = range(-8, 8),
				Rotation = range(0, 360),
			})
			sparkles(b.root, "VoidMotes", p[1], p[3] + 16, p[2], Vector3.new(160, 26, 160), {
				Name = "Motes",
				Color = ColorSequence.new(H("ff5ad8"), H("8a3cff")),
				Size = NumberSequence.new(0.5, 0.2),
				Transparency = fade(0),
				Lifetime = range(5, 9),
				Rate = 12,
				Speed = range(1, 3),
				EmissionDirection = Enum.NormalId.Top,
				SpreadAngle = Vector2.new(40, 40),
				LightEmission = 1,
				LightInfluence = 0,
			})
		end
		for n, f in
			{
				{ -320, 60, 520, 28 },
				{ 330, 90, 560, 30 },
				{ -290, 24, 130, 24 },
				{ 300, 30, 130, 26 },
				{ -60, 120, 800, 30 },
				{ 170, 140, 780, 22 },
			}
		do
			local m = buildFloater(b.backdrop, f[1], f[2], f[3], f[4], 9, b.style)
			if n % 2 == 1 then
				buildPyramid(m, f[1], f[2], f[3], 26, false)
			else
				buildMonolith(m, f[1], f[2], f[3], 34, 0, true)
			end
		end
	end,
}

-- Chambre du premier rêve : dans la grande pyramide, derrière un faux mur
local function buildDimensionSecret(root: Instance)
	local m = model(root, "Secret_DreamVault")
	local x, y, z = 214, 24.2, 318
	local ceiling = y + 56 * 0.115 * 2 - 0.5
	part(m, "VaultCeiling", Vector3.new(47, 0.6, 47), at(x, ceiling, z), DIM.dark[1], M.Slate)
	flat(m, "VaultFloor", 45.6, 45.6, at(x, y + 0.02, z), DIM.stoneDark[2], M.Slate)
	runeCircle(m, x, y + 0.2, z, 14, true)
	for n = 0, 7 do
		local a = math.rad(n * 45 + 22.5)
		local cf = at(x + math.cos(a) * 18.5, y, z + math.sin(a) * 18.5)
		part(
			m,
			"VaultPillar",
			Vector3.new(2.6, ceiling - y, 2.6),
			cf * CFrame.new(0, (ceiling - y) / 2, 0),
			DIM.stone[n % 3 + 1],
			M.Slate
		)
		neon(m, "VaultRune", Vector3.new(2.8, 0.7, 2.8), cf * CFrame.new(0, 7.4, 0), DIM.glowSoft)
	end
	for n, s in { 8, 5.6 } do
		part(m, "Dais", Vector3.new(s, 0.6, s), at(x, y - 0.02 + n * 0.55, z), DIM.stone[n], M.Slate)
	end
	-- Fil du destin : pelote de lumière et ses anneaux
	local relic = model(m, "FirstThread")
	local c = at(x, y + 6.2, z)
	light(neon(relic, "Thread", Vector3.one * 1.8, c * CFrame.Angles(0.6, 0.4, 0.8), H("ffb0f0")), 34, 1.8)
	for q = 0, 2 do
		ring(
			relic,
			"ThreadLoop",
			c * CFrame.Angles(q * 1.05, q * 0.9, 0),
			2.6,
			14,
			Vector3.new(1.3, 0.24, 0.24),
			function()
				return if q == 1 then DIM.violet else DIM.glow
			end,
			M.Neon,
			true
		)
	end
	spin(relic, c, 30, 0.3, 0.25)
	return m, Vector3.new(x, y + 6, z), Vector3.new(42, 11, 42)
end

----------------------------------------------------------------------------------------------------- Construction

local WORLDS: { [string]: World } = { FrozenMountains = FROZEN, SkyIslands = SKYWORLD, ForgottenDimension = DIMENSION }
local SECRETS: { [string]: { id: string, build: (Instance) -> (Model, Vector3, Vector3) } } = {
	FrozenMountains = { id = "FrozenHeart", build = buildFrozenHeart },
	SkyIslands = { id = "HiddenObservatory", build = buildSkySecret },
	ForgottenDimension = { id = "DreamVault", build = buildDimensionSecret },
}

local Worlds = {}

local function folderOf(id: string): any
	return (Workspace :: any).Map.Worlds[id]
end

local function frameOf(bridge: Instance): CFrame
	local hub: Vector3 = bridge:GetAttribute("HubEnd") :: any
	local isle: Vector3 = bridge:GetAttribute("IslandEnd") :: any
	local dir = (Vector3.new(isle.X, 0, isle.Z) - Vector3.new(hub.X, 0, hub.Z)).Unit
	return CFrame.lookAt(Vector3.new(isle.X, 0, isle.Z), Vector3.new(isle.X, 0, isle.Z) + dir)
end

-- Paires de faces confondues (< 0,045), même orientation, couleur ou matériau différents, entre pièces alignées.
local function coplanar(folder: Instance, found: (a: any, b: any, axis: string, sign: number) -> ()): number
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { folder }
	local axes = { "X", "Y", "Z" }
	local seen = 0
	for _, a: any in (folder :: any).Island:GetDescendants() do
		if not a:IsA("BasePart") or a.Transparency == 1 then
			continue
		end
		seen += 1
		if seen % 250 == 0 then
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
							found(a, b, axis, sign)
						end
					end
				end
			end
		end
	end
	return seen
end

-- Écarte les faces confondues : la plus petite pièce des deux rentre de 0,06 à 0,1 stud (jamais le sol ni une marche).
local FIXED = { Ground = true, Step = true, CaveFloor = true, Floor = true }
local function separate(folder: Instance)
	for pass = 1, 3 do
		local done: { [any]: boolean } = {}
		coplanar(folder, function(a, b, axis, sign)
			if done[a] or done[b] then
				return
			end
			local small = a
			if
				FIXED[a.Name] or (not FIXED[b.Name] and b.Size.X * b.Size.Y * b.Size.Z < a.Size.X * a.Size.Y * a.Size.Z)
			then
				small = b
			end
			if FIXED[small.Name] then
				return
			end
			if small.Size[axis] < 0.4 then
				if axis == "Y" and sign == 1 then -- dalle ou rune posée à plat : elle dépasse au lieu de rétrécir
					small.CFrame += small.CFrame.UpVector * 0.07
					done[small] = true
				end
				return
			end
			done[small] = true
			local inset = 0.1 + pass * 0.02
			small.Size -= Vector3.new(
				if axis == "X" then inset else 0,
				if axis == "Y" then inset else 0,
				if axis == "Z" then inset else 0
			)
		end)
	end
end

function Worlds.build(id: string): string
	local w = WORLDS[id]
	assert(w, `monde inconnu : {id}`)
	local folder = folderOf(id)
	frame = frameOf(folder:FindFirstChild("Parkour") or folder.Bridge)
	rng = Random.new(w.seed)
	lightColor = w.style.light
	local st = w.style
	local byId: { [string]: Isle } = {}
	for _, isle in w.isles do
		byId[isle.id] = isle
	end
	local cells = buildCells(w, byId)
	local entry = w.isles[1].y

	local root = model(nil, "Island")
	root:SetAttribute("Frame", frame)
	root:SetAttribute("TopY", entry)
	local backdrop = model(nil, "Backdrop")
	local tops, cliffs, decors = {} :: any, {} :: any, {} :: any
	for _, isle in w.isles do
		local m = model(root, "Isle_" .. isle.id)
		tops[isle.id], cliffs[isle.id], decors[isle.id] = model(m, "Top"), model(m, "Cliffs"), model(m, "Decor")
		m:SetAttribute("Label", isle.label)
		m:SetAttribute("Tier", isle.tier)
		m:SetAttribute("TopY", isle.y)
		m:SetAttribute("LocalCenter", Vector2.new(isle.x, isle.z))
		m:SetAttribute("CenterWorld", at(isle.x, isle.y, isle.z).Position)
		m:SetAttribute("Radius", isle.r - 6)
	end
	local under, crags, bridges = model(root, "Underside"), model(root, "Crags"), model(root, "Bridges")
	local groupBase: { [string]: number } = {}
	for _, isle in w.isles do
		groupBase[isle.group] = math.min(groupBase[isle.group] or math.huge, isle.y)
	end

	local function pathDistance(x: number, z: number): number
		local best = math.huge
		local p = Vector2.new(x, z)
		for _, s in w.paths do
			local a = Vector2.new(s[1], s[2])
			local along = Vector2.new(s[3], s[4]) - a
			local t = math.clamp((p - a):Dot(along) / along:Dot(along), 0, 1)
			best = math.min(best, (p - a - along * t).Magnitude)
		end
		return best
	end

	-- 1. Rebords et falaises
	for k = K_MIN, K_MAX do
		for i = I_MIN, I_MAX do
			local c = cells[key(i, k)]
			if c == nil then
				continue
			end
			local lowest = c.y
			for _, n in NEIGHBOURS do
				local o = cells[key(i + n[1], k + n[2])]
				if o and o.group == c.group then
					lowest = math.min(lowest, o.y)
				end
			end
			if c.e > 1 and lowest == c.y then
				continue
			end
			local x, z = i * CELL, (k + 0.5) * CELL
			local free = (z < 60 and math.abs(x - 12) < 44) or pathDistance(x, z) < 17
			local size, parent = widthOf(i, k), cliffs[c.owner]
			local function block(name: string, top: number, bottom: number, color: Color3, material: Enum.Material)
				top, bottom = snap(top, i, k), snap(bottom, i, k)
				part(parent, name, Vector3.new(size, top - bottom, size), at(x, (top + bottom) / 2, z), color, material)
			end
			c.rim = not free
			local bodyTop = c.y - 2
			if c.rim then
				local jag = math.max(0, math.noise(x / 34 + 5.1, z / 34, 6.6)) * (if c.e == 1 then st.jag else 0)
				bodyTop = c.y - st.capDepth
				block("Rim", c.y + 0.5 + rng:NextNumber(0, st.rise) + jag, bodyTop, pick(st.cap), st.capMaterial)
			end
			if c.e > 1 then
				local cut = w.cut and w.cut(i, k)
				block(
					"Ledge",
					bodyTop,
					cut or lowest - 3,
					pick(if (i + k) % 3 == 0 then st.low else st.rock),
					st.rockMaterial
				)
			else
				local foot = groupBase[c.group] - 12 - rng:NextNumber(0, 12)
				local split = foot + (bodyTop - foot) * rng:NextNumber(0.35, 0.6)
				block("Cliff", bodyTop, split, pick(st.rock), st.rockMaterial)
				block("CliffFoot", split, foot, pick(st.low), st.rockMaterial)
			end
		end
	end
	task.wait()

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
			st.ground,
			st.groundMaterial
		)
	end)

	-- 3. Pics de roche enneigés, une colonne par case
	local tall: { [number]: number } = {}
	for i = I_MIN - 4, I_MAX + 4 do
		for k = K_MIN, K_MAX + 6 do
			if cells[key(i, k)] then
				continue
			end
			local x, z = i * CELL, (k + 0.5) * CELL
			local h = -math.huge
			for _, p in w.peaks do
				local far = math.sqrt((x - p.x) ^ 2 + (z - p.z) ^ 2) / p.r
				if far < 1 then
					h = math.max(
						h,
						entry - 10 + (p.h - entry + 10) * (1 - far) ^ p.pow + math.noise(x / 17, z / 17, 9.1) * 22
					)
				end
			end
			if h > entry - 6 then
				tall[key(i, k)] = snap(h + rng:NextNumber(-3, 5), i, k)
			end
		end
	end
	for cell, top in tall do
		local i = math.round(cell / 1000)
		local k = cell - i * 1000
		local bottom = top - 9
		for _, n in NEIGHBOURS do
			local o = key(i + n[1], k + n[2])
			if cells[o] then
				bottom = math.min(bottom, cells[o].y - 14)
			else
				bottom = math.min(bottom, if tall[o] then tall[o] - 8 else entry - 24 - rng:NextNumber(0, 30))
			end
		end
		local x, z, size = i * CELL, (k + 0.5) * CELL, widthOf(i, k)
		local function block(name: string, a: number, b: number, color: Color3, material: Enum.Material)
			part(crags, name, Vector3.new(size, a - b, size), at(x, (a + b) / 2, z), color, material)
		end
		local snow = snap(top - rng:NextNumber(4, 9), i, k)
		block("PeakSnow", top, snow, pick(st.cap), st.capMaterial)
		if snow - bottom > 34 then
			local split = bottom + (snow - bottom) * 0.35
			block("Peak", snow, split, pick(st.rock), st.rockMaterial)
			block("PeakFoot", split, bottom, pick(st.low), st.rockMaterial)
		elseif snow > bottom then
			block("Peak", snow, bottom, pick(if top < entry + 20 then st.low else st.rock), st.rockMaterial)
		end
	end
	task.wait()

	-- 4. Dessous en cône renversé
	for _, layer in { { 2, 2, 17 }, { 3, 17, 36 }, { 5, 36, 60 }, { 7, 60, 90 } } do
		merge(function(i, k)
			local c = cells[key(i, k)]
			return if c and c.e >= layer[1] then c.group elseif layer[1] == 2 and tall[key(i, k)] then "peak" else nil
		end, function(group, i, k, wide, long)
			local base = groupBase[group] or entry
			part(
				under,
				"Bed",
				Vector3.new(wide * CELL, layer[3] - layer[2], long * CELL),
				at((i + (wide - 1) / 2) * CELL, base - (layer[2] + layer[3]) / 2 - 1, (k + long / 2) * CELL),
				st.deep[layer[1] % 3 + 1],
				st.rockMaterial
			)
		end)
	end
	for _, c in cells do
		if c.e >= 2 and rng:NextNumber() < 0.17 then
			local depth = if c.e < 3 then 18 elseif c.e < 5 then 37 elseif c.e < 7 then 61 else 91
			local drop, s = rng:NextNumber(10, 30), rng:NextNumber(8, 17)
			part(
				under,
				"Hanging",
				Vector3.new(s, drop, s * rng:NextNumber(0.8, 1.2)),
				at(c.i * CELL, groupBase[c.group] - depth - drop / 2 + 1.3, (c.k + 0.5) * CELL),
				pick(st.low),
				st.rockMaterial
			)
		end
	end
	task.wait()

	-- 5. Escaliers et décor
	local stairs = model(root, "Stairs")
	for _, s in w.stairs do
		buildStairs(stairs, s, st)
	end
	local occupied: { { x: number, z: number, r: number } } = {}
	local b: any = {
		root = root,
		backdrop = backdrop,
		bridges = bridges,
		tops = tops,
		cliffs = cliffs,
		decors = decors,
		byId = byId,
		style = st,
	}
	function b.reserve(x: number, z: number, r: number)
		table.insert(occupied, { x = x, z = z, r = r })
	end
	function b.free(x: number, z: number, r: number): boolean
		for _, o in occupied do
			if (x - o.x) ^ 2 + (z - o.z) ^ 2 < (r + o.r) ^ 2 then
				return false
			end
		end
		return true
	end
	-- Première rangée d'un lieu dans la colonne i, en venant de l'arrivée
	function b.firstRow(i: number, owner: string): number?
		for k = K_MIN, K_MAX do
			local c = cells[key(i, k)]
			if c and c.owner == owner then
				return k
			end
		end
		return nil
	end
	-- Bord d'un lieu en direction d'un point
	function b.shore(owner: string, tx: number, tz: number): Vector2
		local isle = byId[owner]
		local a = Vector2.new(isle.x, isle.z)
		local dir = (Vector2.new(tx, tz) - a).Unit
		local last = a
		for step = 0, isle.r + 70 do
			local p = a + dir * step
			local c = cells[key(math.round(p.X / CELL), math.floor(p.Y / CELL))]
			if c and c.group == isle.group then
				last = p
			end
		end
		return last - dir * 3
	end
	function b.scatter(owner: string, count: number, r: number, inner: number, build: (number, number, number) -> ())
		local isle = byId[owner]
		local done, tries = 0, 0
		while done < count and tries < 500 do
			tries += 1
			local a, dist = rng:NextNumber(0, math.pi * 2), rng:NextNumber(inner, isle.r + 12)
			local x, z = isle.x + math.cos(a) * dist, isle.z + math.sin(a) * dist
			local c = cells[key(math.round(x / CELL), math.floor(z / CELL))]
			if c and c.owner == owner and not c.rim and c.e >= 2 and pathDistance(x, z) > r + 8 and b.free(x, z, r) then
				b.reserve(x, z, r)
				build(x, isle.y, z)
				done += 1
			end
		end
	end
	-- Dalles claires dispersées (décor plat, sans collision)
	function b.paving(owner: string, density: number, material: Enum.Material)
		local isle = byId[owner]
		local paving = model(decors[owner], "Paving")
		local reach = math.floor((isle.r + 20) / 9)
		for p = -reach, reach do
			for q = -reach, reach do
				local x, z = isle.x + p * 9, isle.z + q * 9
				local c = cells[key(math.round(x / CELL), math.floor(z / CELL))]
				local dense = density + math.noise(x / 30, z / 30, 7.7) * 0.5
				if
					rng:NextNumber() > dense
					or not (c and c.owner == owner and not c.rim and c.e >= 2)
					or not b.free(x, z, 6)
				then
					continue
				end
				local onStairs = false
				for _, s in w.stairs do
					if math.abs(x - s.x) < s.width / 2 + 8 and z > s.top - 76 and z < s.top + 6 then
						onStairs = true
					end
				end
				if not onStairs then
					flat(
						paving,
						"Slab",
						rng:NextNumber(4, 8.4),
						rng:NextNumber(4, 8.4),
						at(x, isle.y - 0.09, z),
						pick(st.paving),
						material
					)
				end
			end
		end
	end
	-- Cases du bord : `each(case, x, z, direction du vide)`
	function b.edges(chance: number, each: (Cell, number, number, Vector2) -> ())
		for k = K_MIN, K_MAX do
			for i = I_MIN, I_MAX do
				local c = cells[key(i, k)]
				if c == nil or c.e ~= 1 or rng:NextNumber() > chance then
					continue
				end
				for _, n in NEIGHBOURS do
					local o = key(i + n[1], k + n[2])
					if cells[o] == nil and tall[o] == nil then
						each(c, i * CELL, (k + 0.5) * CELL, Vector2.new(n[1], n[2]))
						break
					end
				end
			end
		end
	end
	b.reserve(0, 20, 24)
	b.reserve(26, 20, 16)
	w.decorate(b)
	task.wait()

	-- 6. Salle secrète : volume de découverte et place du futur monstre secret
	local secret = SECRETS[id]
	local room, center, size = secret.build(root)
	local zone = ghost(part(room, "SecretZone_" .. secret.id, size, at(center.X, center.Y, center.Z), st.light))
	zone.Transparency = 1
	zone.CastShadow = false
	zone:SetAttribute("WorldId", id)
	zone:SetAttribute("SecretId", secret.id)
	CollectionService:AddTag(zone, "SecretZone")

	for _, name in { "Island", "Backdrop", "LandmarkBlock" } do
		local old = folder:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	folder:SetAttribute("Center", at(w.isles[4].x, w.isles[4].y, w.isles[4].z).Position)
	for name, color in { EntryPad = st.stair[1], ReturnPortalSpot = st.stair[2] } :: { [string]: Color3 } do
		local p = folder:FindFirstChild(name) :: BasePart
		p.Color = color
		p.Material = st.stairMaterial
	end
	for _, m in { root, backdrop } do
		m.Parent = folder
		task.wait()
	end
	separate(folder)
	local parts, lights, emitters = 0, 0, 0
	for _, o in folder:GetDescendants() do
		parts += if o:IsA("BasePart") then 1 else 0
		lights += if o:IsA("Light") then 1 else 0
		emitters += if o:IsA("ParticleEmitter") then 1 else 0
	end
	return `{id} : {parts} pièces, {lights} lumières, {emitters} émetteurs`
end

function Worlds.audit(id: string): string
	local folder = folderOf(id)
	frame = frameOf(folder:FindFirstChild("Parkour") or folder.Bridge)
	local cases = 0
	local kinds: { [string]: number } = {}
	local places: { [string]: string } = {}
	local seen = coplanar(folder, function(a, b, axis, sign)
		cases += 1
		local kind = `{axis}{sign} {a.Name} / {b.Name}`
		kinds[kind] = (kinds[kind] or 0) + 1
		local p = frame:PointToObjectSpace(a.Position)
		places[kind] = string.format("(%.0f, %.1f, %.0f)", p.X, p.Y, -p.Z)
	end)
	local out = { `{id} : {cases / 2} cas (chaque paire est vue deux fois), {seen} pièces` }
	for kind, n in kinds do
		table.insert(out, `{kind} : {n} ex. {places[kind]}`)
	end
	return table.concat(out, "\n")
end

return Worlds
