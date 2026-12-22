--!strict
-- Générateur du décor de la Forêt enchantée, lieu par lieu, d'après l'image du porteur (22/12/2026). Outil de
-- construction, PAS mappé par Rojo (lancement : voir build_forest.luau, à relancer après buildGround()).
--   Decor.buildMotherTree(painting)  -- arbre géant creux, salle secrète, arène (painting = tableau à cloner : le SecretPainting
--                                       de l'île en place ou de la copie assets/map-backups/EnchantedForest_v2_loop_islands.rbxm)
--   Decor.buildClearing() / buildRuins() / buildDarkWood() / buildShrine()
--   Decor.buildBackdrop()            -- îlots lointains et brume verte du vide (hors Island, purement visuel)
--
-- Repère : le même que build_forest (x vers la droite en arrivant, z = distance depuis le parcours), mais y = hauteur
-- au-dessus du sol du lieu. Angles : 0° = vers l'entrée du monde, 90° = vers la droite.
-- Décor plat ou au-dessus de la tête : sans collision ni requête (les monstres et le grappin passent).

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local M = Enum.Material
local WORLD_ID = "EnchantedForest"

local function hex(s: string): Color3
	return Color3.fromHex(s)
end
local function shades(...: string): { Color3 }
	local out = {}
	for _, s in { ... } do
		table.insert(out, hex(s))
	end
	return out
end

local C = {
	bark = shades("6d4540", "5a393b", "7f5548"),
	barkDark = shades("47303a", "3b2834", "543a41"),
	stone = shades("a39d8a", "8d8879", "b5ae98"),
	stoneDark = shades("6b686e", "5d5a62", "7a7679"),
	path = shades("b39c84", "a18a78", "c0a98c"),
	moss = shades("7fa83a", "6b9638", "95b53f"),
	mossDark = shades("4f7f38", "446f36", "5c8f3c"),
	wood = hex("7a5038"),
	woodDark = hex("4d3329"),
	iron = hex("3b3a45"),
	lamp = hex("ffc65c"),
	lampLight = hex("ffc98a"),
	cyan = hex("4fe3f0"),
	cyanLight = hex("bfeaff"),
	green = hex("5dffb0"),
	violet = hex("b06bff"),
	violetLight = hex("d9c2ff"),
	stem = hex("e6dcc6"),
	water = hex("2f9fa8"),
	cloth = hex("7a4fa0"),
	clothLight = hex("e2d2a8"),
}
type Leaves = { colors: { Color3 }, under: Color3 }
local LEAVES: { [string]: Leaves } = {
	turquoise = { colors = shades("3fb5ae", "2f969c", "62cfc0", "3a7f8c"), under = hex("9c5526") },
	violet = { colors = shades("7c5ca6", "674a8f", "9374bd", "54407a"), under = hex("a05a2a") },
	night = { colors = shades("35496b", "2b3b58", "465c84", "4b3f70"), under = hex("824326") },
	mixed = { colors = shades("3fb5ae", "7c5ca6", "35496b", "2f969c", "62cfc0"), under = hex("a65f28") },
	green = { colors = shades("6f9f3c", "5b8a3a", "8ab544", "4a7a44"), under = hex("8a6428") },
	teal = { colors = shades("4a9a74", "3a8468", "69b586", "7fa83a"), under = hex("8a6428") },
}

local Decor = {}

type Disc = { x: number, z: number, r: number }
type Site = {
	folder: Instance,
	y: number,
	frame: CFrame,
	rng: Random,
	ground: RaycastParams,
	taken: { Disc },
}

local function world(): any
	return (Workspace :: any).Map.Worlds[WORLD_ID]
end

----------------------------------------------------------------------------------------------------------------- Outils

local function at(s: Site, x: number, y: number, z: number): CFrame
	return s.frame * CFrame.new(x, y + s.y, -z)
end

local function pos(s: Site, x: number, y: number, z: number): Vector3
	return at(s, x, y, z).Position
end

local function polar(cx: number, cz: number, degrees: number, d: number): (number, number)
	local a = math.rad(degrees)
	return cx + math.sin(a) * d, cz - math.cos(a) * d
end

-- Hauteur du sol (rochers du bord compris) au-dessus du niveau du lieu
local function groundAt(s: Site, x: number, z: number): number?
	local hit = Workspace:Raycast(pos(s, x, 70, z), Vector3.new(0, -90, 0), s.ground)
	return if hit then hit.Position.Y - s.y else nil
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

local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))
local function cylinder(
	parent: Instance,
	name: string,
	d: number,
	h: number,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local p = part(parent, name, Vector3.new(h, d, d), cf * UPRIGHT, color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- Poutre entre deux points du monde ; `roll` la fait tourner sur elle-même (troncs moins réguliers)
local function beam(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	w: number,
	color: Color3,
	material: Enum.Material?,
	roll: number?
): Part
	local cf = CFrame.lookAt((a + b) / 2, b, if math.abs((b - a).Unit.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis)
	return part(
		parent,
		name,
		Vector3.new(w, w, (b - a).Magnitude + w * 0.4),
		cf * CFrame.Angles(0, 0, math.rad(roll or 0)),
		color,
		material
	)
end

local function light(p: BasePart, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = p
end

local function sway(m: Model, pivot: CFrame, angle: number, speed: number)
	m.WorldPivot = pivot
	m:SetAttribute("SwayAngle", angle)
	m:SetAttribute("SwaySpeed", speed)
	CollectionService:AddTag(m, "DecorSway")
end

local function spin(m: Model, pivot: CFrame, speed: number, bob: number)
	m.WorldPivot = pivot
	m:SetAttribute("SpinSpeed", speed)
	m:SetAttribute("BobHeight", bob)
	m:SetAttribute("BobSpeed", 0.15)
	CollectionService:AddTag(m, "DecorSpin")
end

local function pick<T>(s: Site, list: { T }): T
	return list[s.rng:NextInteger(1, #list)]
end

local function reserve(s: Site, x: number, z: number, r: number)
	table.insert(s.taken, { x = x, z = z, r = r })
end

local function isFree(s: Site, x: number, z: number, r: number): boolean
	for _, d in s.taken do
		if (x - d.x) ^ 2 + (z - d.z) ^ 2 < (r + d.r) ^ 2 then
			return false
		end
	end
	return true
end

-- Pose `count` objets au hasard entre deux rayons autour de (cx, cz), sans chevauchement, sur un sol à moins de `maxY`
local function scatter(
	s: Site,
	center: { number },
	range: { number },
	count: number,
	r: number,
	maxY: number,
	build: (number, number, number) -> ()
)
	local placed = 0
	for _ = 1, count * 25 do
		if placed >= count then
			break
		end
		local d = math.sqrt(s.rng:NextNumber(range[1] ^ 2, range[2] ^ 2))
		local x, z = polar(center[1], center[2], s.rng:NextNumber(0, 360), d)
		local y = groundAt(s, x, z)
		if y and y > -0.5 and y < maxY and isFree(s, x, z, r) then
			-- d'aplomb : les quatre coins au même niveau
			local flat = true
			for _, o in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
				local h = groundAt(s, x + o[1] * r * 0.6, z + o[2] * r * 0.6)
				flat = flat and h ~= nil and math.abs(h - y) < 0.3
			end
			if flat then
				reserve(s, x, z, r)
				placed += 1
				build(x, y, z)
			end
		end
	end
end

--------------------------------------------------------------------------------------------------------------- Végétal

-- Grand feuillage en cubes : une colonne par case, dessous chaud comme éclairé par les lanternes
local function canopy(
	s: Site,
	parent: Instance,
	center: CFrame,
	rx: number,
	rz: number,
	h: number,
	cube: number,
	leaves: Leaves
)
	local nx, nz = math.ceil(rx / cube), math.ceil(rz / cube)
	for gx = -nx, nx do
		for gz = -nz, nz do
			local d = (gx * cube / rx) ^ 2 + (gz * cube / rz) ^ 2
			if d > 1 + s.rng:NextNumber(-0.22, 0.12) then
				continue
			end
			local dome = math.sqrt(math.max(0.12, 1 - d))
			local slot = (gx % 3) * 0.07 + (gz % 3) * 0.21
			local function snap(v: number): number
				return math.round(v / (cube / 2)) * cube / 2 + slot
			end
			local top = snap(h * dome * s.rng:NextNumber(0.6, 1.1)) + cube / 2
			local bottom = snap(-h * 0.4 * dome * s.rng:NextNumber(0.5, 1.2))
			local w = cube + 0.1 + slot * 0.4
			local x, z = gx * cube, gz * cube
			local function leaf(name: string, t: number, b: number, color: Color3, mat: Enum.Material?): Part
				return ghost(
					part(parent, name, Vector3.new(w, t - b, w), center * CFrame.new(x, (t + b) / 2, z), color, mat)
				)
			end
			if top - bottom > cube * 1.3 then
				local split = bottom + (top - bottom) * s.rng:NextNumber(0.4, 0.65)
				leaf("Leaf", top, split, pick(s, leaves.colors))
				leaf("Leaf", split, bottom, pick(s, leaves.colors)).CastShadow = false
			else
				leaf("Leaf", top, bottom, pick(s, leaves.colors))
			end
			if s.rng:NextNumber() < 0.55 then
				w -= 0.6
				leaf("LeafGlow", bottom, bottom - cube * s.rng:NextNumber(0.15, 0.4), leaves.under, M.Neon).CastShadow =
					false
			end
		end
	end
end

-- Petit feuillage : trois dalles décalées et quelques cubes
local function tuft(s: Site, parent: Instance, center: CFrame, w: number, leaves: Leaves)
	local cf = center * CFrame.Angles(0, math.rad(s.rng:NextInteger(0, 3) * 22), 0)
	local function leaf(size: Vector3, x: number, y: number, z: number, color: Color3)
		ghost(part(parent, "Leaf", size, cf * CFrame.new(x, y, z), color))
	end
	leaf(Vector3.new(w, w * 0.34, w), 0, 0, 0, leaves.colors[1])
	leaf(Vector3.new(w * 0.78, w * 0.3, w * 0.74), w * 0.07, w * 0.3, -w * 0.05, leaves.colors[2])
	leaf(Vector3.new(w * 0.46, w * 0.24, w * 0.5), -w * 0.06, w * 0.55, w * 0.04, leaves.colors[3])
	for i = 1, 2 do
		local a = i * 2.6 + s.rng:NextNumber(0, 1)
		local k = w * s.rng:NextNumber(0.28, 0.4)
		leaf(
			Vector3.one * k,
			math.cos(a) * w * 0.52,
			s.rng:NextNumber(-0.12, 0.16) * w,
			math.sin(a) * w * 0.52,
			leaves.colors[(i + 1) % #leaves.colors + 1]
		)
	end
	local glow = ghost(
		part(
			parent,
			"LeafGlow",
			Vector3.new(w * 0.7, w * 0.1, w * 0.66),
			cf * CFrame.new(0, -w * 0.2, 0),
			leaves.under,
			M.Neon
		)
	)
	glow.CastShadow = false
end

-- Arbre tordu : tronc en S, racines, deux ou trois feuillages en parasol
local function tree(s: Site, x: number, y: number, z: number, height: number, leaves: Leaves)
	local m = model(s.folder, "Tree")
	local base = at(s, x, y, z) * CFrame.Angles(0, math.rad(s.rng:NextNumber(0, 360)), 0)
	local w = height * 0.13
	local bend = height * 0.16
	local function point(t: number): Vector3
		return (base * CFrame.new(math.sin(t * 5) * bend * t, t * height, math.cos(t * 4) * bend * t * 0.6)).Position
	end
	local bark = if leaves == LEAVES.night or leaves == LEAVES.violet then C.barkDark else C.bark
	local last = point(0) - Vector3.new(0, 0.8, 0)
	for i = 1, 4 do
		local p = point(i / 4)
		local b = beam(m, "Trunk", last, p, w * (1.25 - i * 0.17), bark[i % 3 + 1], M.Wood, i * 25)
		if i > 2 then
			ghost(b)
		end
		last = p
	end
	for i = 1, 2 do
		local out = base * CFrame.Angles(0, i * 2.6, 0)
		ghost(
			beam(
				m,
				"Root",
				(out * CFrame.new(0, height * 0.12, 0)).Position,
				(out * CFrame.new(0, -0.4, -height * 0.2)).Position,
				w * 0.55,
				bark[2],
				M.Wood
			)
		)
	end
	tuft(s, m, CFrame.new(last), height * 0.5, leaves)
	local low = point(0.66)
	local sides = if height > 20 then 2 else 1
	for i = 1, sides do
		local tip = (CFrame.new(low) * base.Rotation * CFrame.Angles(0, i * 2.6, 0) * CFrame.new(
			0,
			height * 0.08,
			-height * 0.3
		)).Position
		ghost(beam(m, "Branch", low, tip, w * 0.5, bark[1], M.Wood))
		tuft(s, m, CFrame.new(tip), height * 0.32, leaves)
	end
end

local MUSHROOMS = { { C.violet, C.violetLight }, { C.cyan, C.cyanLight }, { hex("8f7bff"), C.violetLight } }
local function mushroom(_s: Site, parent: Instance, cf: CFrame, h: number, kind: number, lit: boolean)
	local look = MUSHROOMS[kind]
	ghost(part(parent, "MushroomStem", Vector3.new(h * 0.24, h, h * 0.24), cf * CFrame.new(0, h / 2, 0), C.stem))
	local cap = ghost(
		part(parent, "MushroomCap", Vector3.new(h * 0.95, h * 0.3, h * 0.95), cf * CFrame.new(0, h, 0), look[1], M.Neon)
	)
	cap.CastShadow = false
	if h > 2.2 then
		ghost(
			part(
				parent,
				"MushroomTop",
				Vector3.new(h * 0.6, h * 0.24, h * 0.6),
				cf * CFrame.new(0, h * 1.24, 0),
				look[1]:Lerp(C.stem, 0.35)
			)
		)
	end
	if lit then
		light(cap, look[2], 16, 1.1)
	end
end

local function mushrooms(s: Site, x: number, y: number, z: number, size: number, lit: boolean)
	local m = model(s.folder, "Mushrooms")
	local kind = s.rng:NextInteger(1, 3)
	for i = 1, 3 do
		local px, pz = polar(x, z, i * 125 + s.rng:NextNumber(0, 40), if i == 1 then 0 else size * 0.9)
		local cf = at(s, px, y - 0.1, pz) * CFrame.Angles(0, i, 0)
		mushroom(s, m, cf, size * (1.25 - i * 0.28), kind, lit and i == 1)
	end
end

-- Champignon géant : sert de repère et d'abri
local function giantMushroom(
	s: Site,
	x: number,
	y: number,
	z: number,
	h: number,
	color: Color3,
	glow: Color3,
	lit: boolean
)
	local m = model(s.folder, "GiantMushroom")
	local base = at(s, x, y, z) * CFrame.Angles(0, math.rad(s.rng:NextNumber(0, 90)), 0)
	local w = h * 0.17
	part(m, "Trunk", Vector3.new(w * 1.5, h * 0.18, w * 1.5), base * CFrame.new(0, h * 0.08, 0), C.stem)
	part(
		m,
		"Trunk",
		Vector3.new(w, h * 0.75, w),
		base * CFrame.new(0, h * 0.45, 0) * CFrame.Angles(0, 0.4, 0),
		C.stem:Lerp(color, 0.15)
	)
	local r = h * 0.95
	local under = ghost(
		part(m, "Gills", Vector3.new(r * 0.72, h * 0.05, r * 0.72), base * CFrame.new(0, h * 0.77, 0), glow, M.Neon)
	)
	under.CastShadow = false
	if lit then
		light(under, glow:Lerp(Color3.new(1, 1, 1), 0.4), 34, 1.2)
	end
	for i, k in { 1, 0.82, 0.5 } do
		local y0 = h * (0.72 + i * 0.12)
		local tone = color:Lerp(Color3.new(1, 1, 1), (i - 1) * 0.08)
		ghost(part(m, "Cap", Vector3.new(r * k, h * 0.13, r * k * 0.72), base * CFrame.new(0, y0, 0), tone))
		ghost(
			part(m, "Cap", Vector3.new(r * k * 0.7, h * 0.125, r * k * 1.02), base * CFrame.new(0, y0 - 0.06, 0), tone)
		)
	end
	for i = 1, 4 do
		local a = i * 1.7
		ghost(
			part(
				m,
				"CapDot",
				Vector3.new(h * 0.13, h * 0.05, h * 0.13),
				base * CFrame.new(math.cos(a) * r * 0.3, h * 1.025, math.sin(a) * r * 0.3),
				C.stem
			)
		)
	end
end

local function fern(s: Site, x: number, y: number, z: number, colors: { Color3 })
	local m = model(s.folder, "Fern")
	local base = at(s, x, y, z) * CFrame.Angles(0, s.rng:NextNumber(0, 6), 0)
	for i = 1, 3 do
		local tall = s.rng:NextNumber(1.8, 3)
		local cf = base * CFrame.Angles(0, i * 2.1, 0) * CFrame.Angles(math.rad(-38), 0, 0)
		ghost(
			part(
				m,
				"Blade",
				Vector3.new(0.8, tall, 0.25),
				cf * CFrame.new(0, tall / 2, 0),
				colors[i % #colors + 1],
				M.Grass
			)
		).CastShadow =
			false
	end
end

local function boulder(s: Site, x: number, y: number, z: number, size: number, colors: { Color3 })
	local m = model(s.folder, "Boulder")
	local cf = at(s, x, y, z) * CFrame.Angles(0, s.rng:NextNumber(0, 3), 0)
	part(m, "Rock", Vector3.new(size, size * 0.8, size * 0.9), cf * CFrame.new(0, size * 0.3, 0), colors[1], M.Slate)
	part(
		m,
		"RockSide",
		Vector3.new(size * 0.6, size * 0.5, size * 0.6),
		cf * CFrame.new(size * 0.6, size * 0.18, size * 0.2) * CFrame.Angles(0, 0.5, 0),
		colors[2],
		M.Slate
	)
	ghost(
		part(
			m,
			"RockMoss",
			Vector3.new(size * 0.8, size * 0.16, size * 0.72),
			cf * CFrame.new(-0.05 * size, size * 0.72, 0),
			pick(s, C.moss),
			M.Grass
		)
	)
end

local function crystals(s: Site, x: number, y: number, z: number, h: number, color: Color3, glow: Color3, lit: boolean)
	local m = model(s.folder, "Crystals")
	local base = at(s, x, y, z)
	for i = 1, 4 do
		local tall = h * (1.2 - i * 0.2)
		local cf = base
			* CFrame.Angles(0, i * 1.7, 0)
			* CFrame.Angles(math.rad(if i == 1 then 4 else 26), 0, 0)
			* CFrame.new(0, tall / 2 - 0.4, 0)
		local p = part(
			m,
			"Crystal",
			Vector3.new(tall * 0.26, tall, tall * 0.26),
			cf,
			if i % 2 == 0 then glow else color,
			if i % 2 == 0 then M.Neon else M.Glass
		)
		if i > 1 then
			ghost(p)
		elseif lit then
			light(p, glow:Lerp(Color3.new(1, 1, 1), 0.4), 22, 1.2)
		end
	end
end

------------------------------------------------------------------------------------------------------ Pierre et lanternes

-- Dalles irrégulières posées dans l'herbe ; réserve aussi le passage
local function path(s: Site, points: { { number } })
	local m = s.folder:FindFirstChild("Path") or model(s.folder, "Path")
	local n = 0
	for i = 2, #points do
		local a, b = Vector2.new(points[i - 1][1], points[i - 1][2]), Vector2.new(points[i][1], points[i][2])
		local dir = (b - a).Unit
		local side = Vector2.new(-dir.Y, dir.X)
		for d = 0, (b - a).Magnitude, 7 do
			local mid = a + dir * d
			reserve(s, mid.X, mid.Y, 5)
			for _, lane in if n % 3 == 0 then { 0 } else { -2.4, 2.4 } do
				n += 1
				local p = mid + side * (lane + s.rng:NextNumber(-0.7, 0.7)) + dir * s.rng:NextNumber(-1, 1)
				local y = groundAt(s, p.X, p.Y)
				if y and y < 0.3 and y > -0.3 then
					local w = if lane == 0 then s.rng:NextNumber(5, 6.5) else s.rng:NextNumber(3, 4.4)
					local slab = ghost(
						part(
							m,
							"PathSlab",
							Vector3.new(w, 0.5, s.rng:NextNumber(3.2, 4.8)),
							at(s, p.X, y - 0.12 + (n % 4) * 0.06, p.Y)
								* CFrame.Angles(0, s.rng:NextNumber(-0.4, 0.4), 0),
							pick(s, C.path),
							M.Slate
						)
					)
					slab.CastShadow = false
				end
			end
		end
	end
end

-- Lanterne-pagode en bois, comme au bord du chemin de l'image
local function shrineLantern(s: Site, x: number, z: number, lit: boolean)
	local m = model(s.folder, "ShrineLantern")
	local cf = at(s, x, groundAt(s, x, z) or 0, z)
	reserve(s, x, z, 4)
	part(m, "Foot", Vector3.new(4.4, 1.2, 4.4), cf * CFrame.new(0, 0.5, 0), C.stone[2], M.Slate)
	part(m, "Post", Vector3.new(2, 3.4, 2), cf * CFrame.new(0, 2.7, 0), C.wood, M.Wood)
	part(m, "Tray", Vector3.new(4, 0.6, 4), cf * CFrame.new(0, 4.6, 0), C.woodDark, M.Wood)
	local lamp = part(m, "Lamp", Vector3.new(2.2, 2.4, 2.2), cf * CFrame.new(0, 6.1, 0), C.lamp, M.Neon)
	for _, dx in { -1.4, 1.4 } do
		for _, dz in { -1.4, 1.4 } do
			ghost(part(m, "Rail", Vector3.new(0.45, 2.5, 0.45), cf * CFrame.new(dx, 6.1, dz), C.woodDark, M.Wood))
		end
	end
	part(m, "Roof", Vector3.new(5, 0.8, 5), cf * CFrame.new(0, 7.7, 0), C.wood, M.Wood)
	part(m, "Roof", Vector3.new(3.4, 0.8, 3.4), cf * CFrame.new(0, 8.5, 0), C.woodDark, M.Wood)
	part(m, "Finial", Vector3.new(1, 1.5, 1), cf * CFrame.new(0, 9.5, 0), C.lamp:Lerp(C.wood, 0.5), M.Wood)
	if lit then
		light(lamp, C.lampLight, 26, 1.4)
	end
end

-- Stèle gravée d'une rune lumineuse, coiffée de mousse et d'un champignon
local function stele(s: Site, x: number, z: number, yaw: number, h: number, rune: Color3)
	local m = model(s.folder, "Stele")
	local cf = at(s, x, groundAt(s, x, z) or 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
	reserve(s, x, z, h * 0.5)
	part(m, "SteleStep", Vector3.new(h * 0.95, 0.6, h * 0.75), cf * CFrame.new(0, 0.2, 0), C.stone[2], M.Slate)
	part(m, "SteleStep", Vector3.new(h * 0.75, 0.6, h * 0.55), cf * CFrame.new(0, 0.75, 0), C.stone[1], M.Slate)
	part(
		m,
		"SteleSlab",
		Vector3.new(h * 0.52, h, h * 0.24),
		cf * CFrame.new(0, h / 2 + 0.6, 0),
		C.stoneDark[3],
		M.Slate
	)
	part(m, "SteleHead", Vector3.new(h * 0.6, h * 0.12, h * 0.32), cf * CFrame.new(0, h + 0.8, 0), C.stone[1], M.Slate)
	ghost(
		part(
			m,
			"SteleMoss",
			Vector3.new(h * 0.4, h * 0.07, h * 0.36),
			cf * CFrame.new(-h * 0.06, h * 1.09 + 0.8, 0),
			C.moss[1],
			M.Grass
		)
	)
	for _, r in
		{
			{ -0.08, 0.72, 0.24, -40 },
			{ 0.08, 0.72, 0.24, 40 },
			{ -0.08, 0.52, 0.24, -40 },
			{ 0.08, 0.52, 0.24, 40 },
			{ 0, 0.32, 0.08, 45 },
		}
	do
		local mark = cf * CFrame.new(h * r[1], h * r[2] + 0.6, h * 0.12 + 0.05) * CFrame.Angles(0, 0, math.rad(r[4]))
		ghost(part(m, "Rune", Vector3.new(h * 0.06, h * r[3], 0.2), mark, rune, M.Neon))
	end
	mushroom(s, m, cf * CFrame.new(h * 0.16, h * 1.06 + 0.8, 0), h * 0.16, s.rng:NextInteger(1, 3), false)
end

-- Arche en pierres voxel ; `veil` = voile magique (traversable)
local function arch(s: Site, x: number, z: number, yaw: number, w: number, h: number, veil: Color3?)
	local m = model(s.folder, "RuinArch")
	local cf = at(s, x, groundAt(s, x, z) or 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
	local px, pz = x, z
	reserve(s, px, pz, w * 0.75)
	local t = w * 0.24
	local spring = h - w / 2
	local rows = math.max(1, math.round(spring / t))
	for _, sd in { -1, 1 } do
		for i = 1, rows do
			local bh = spring / rows
			part(
				m,
				"ArchStone",
				Vector3.new(t * s.rng:NextNumber(1, 1.25), bh, t * s.rng:NextNumber(1, 1.3)),
				cf
					* CFrame.new(sd * (w + t) / 2, bh * (i - 0.5), 0)
					* CFrame.Angles(0, s.rng:NextNumber(-0.08, 0.08), 0),
				pick(s, C.stone),
				M.Slate
			)
		end
		part(
			m,
			"ArchFoot",
			Vector3.new(t * 1.7, t * 0.5, t * 1.8),
			cf * CFrame.new(sd * (w + t) / 2, t * 0.2, 0),
			C.stoneDark[1],
			M.Slate
		)
	end
	local count = 7
	for i = 1, count do
		local a = math.rad(180 * (i - 0.5) / count)
		local r = (w + t) / 2
		local grow = s.rng:NextNumber(1, 1.3)
		part(
			m,
			"ArchStone",
			Vector3.new(t * grow, r * math.pi / count * 1.12, t * s.rng:NextNumber(1, 1.35)),
			cf * CFrame.new(math.cos(a) * r, spring + math.sin(a) * r, 0) * CFrame.Angles(0, 0, a),
			pick(s, C.stone),
			M.Slate
		)
		if i % 2 == 1 then
			local r2 = r + t * grow * 0.5
			ghost(
				part(
					m,
					"ArchMoss",
					Vector3.new(t * 0.35, r * 0.4, t * 1.45),
					cf * CFrame.new(math.cos(a) * r2, spring + math.sin(a) * r2, 0) * CFrame.Angles(0, 0, a),
					pick(s, C.moss),
					M.Grass
				)
			)
		end
	end
	if veil then
		local v = ghost(
			part(
				m,
				"Veil",
				Vector3.new(w, spring + w * 0.2, 0.4),
				cf * CFrame.new(0, (spring + w * 0.2) / 2, 0),
				veil,
				M.ForceField
			)
		)
		v.CastShadow = false
		local core = ghost(
			part(
				m,
				"VeilGlow",
				Vector3.new(w * 0.98, spring + w * 0.16, 0.2),
				cf * CFrame.new(0, (spring + w * 0.16) / 2, 0),
				veil,
				M.Neon
			)
		)
		core.Transparency = 0.65
		core.CastShadow = false
		light(core, veil:Lerp(Color3.new(1, 1, 1), 0.45), 26, 1.5)
	end
end

local function column(s: Site, x: number, z: number, h: number, w: number)
	local m = model(s.folder, "RuinColumn")
	local cf = at(s, x, groundAt(s, x, z) or 0, z) * CFrame.Angles(0, s.rng:NextNumber(0, 1), 0)
	reserve(s, x, z, w)
	part(
		m,
		"ColumnFoot",
		Vector3.new(w * 1.5, w * 0.4, w * 1.5),
		cf * CFrame.new(0, w * 0.15, 0),
		C.stoneDark[2],
		M.Slate
	)
	local drums = math.max(1, math.round(h / (w * 1.5)))
	for i = 1, drums do
		local dh = h / drums
		part(
			m,
			"ColumnDrum",
			Vector3.new(w - i * 0.05, dh, w - i * 0.05),
			cf * CFrame.new(0, w * 0.3 + dh * (i - 0.5), 0) * CFrame.Angles(0, i * 0.12, 0),
			C.stone[i % 3 + 1],
			M.Slate
		)
	end
	if h > 14 then
		part(
			m,
			"ColumnHead",
			Vector3.new(w * 1.6, w * 0.45, w * 1.6),
			cf * CFrame.new(0, h + w * 0.5, 0),
			C.stone[3],
			M.Slate
		)
	end
	ghost(
		part(
			m,
			"ColumnMoss",
			Vector3.new(w * 1.05, w * 0.3, w * 0.9),
			cf * CFrame.new(w * 0.08, h + w * (if h > 14 then 0.85 else 0.4), 0),
			pick(s, C.moss),
			M.Grass
		)
	)
end

local function fallenColumn(s: Site, x: number, z: number, yaw: number, w: number)
	local m = model(s.folder, "FallenColumn")
	local cf = at(s, x, groundAt(s, x, z) or 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
	reserve(s, x, z, w * 2.5)
	for i = -1, 1 do
		part(
			m,
			"ColumnDrum",
			Vector3.new(w, w, w * 1.6),
			cf * CFrame.new(i * 0.4, w * 0.42, i * w * 1.75) * CFrame.Angles(0, i * 0.12, i * 0.35),
			C.stone[i + 2],
			M.Slate
		)
	end
	ghost(
		part(m, "ColumnMoss", Vector3.new(w * 0.8, 0.5, w * 2.6), cf * CFrame.new(0, w * 0.98, 0.4), C.moss[2], M.Grass)
	)
end

local function wall(s: Site, x: number, z: number, yaw: number, heights: { number })
	local m = model(s.folder, "RuinWall")
	local cf = at(s, x, groundAt(s, x, z) or 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
	reserve(s, x, z, #heights * 2.6)
	for i, h in heights do
		local dx = (i - (#heights + 1) / 2) * 5
		part(
			m,
			"WallBlock",
			Vector3.new(5, h, 3 + i % 2 * 0.3),
			cf * CFrame.new(dx, h / 2 - 0.2, 0),
			C.stone[i % 3 + 1],
			M.Slate
		)
		ghost(part(m, "WallMoss", Vector3.new(4.2, 0.6, 3.7), cf * CFrame.new(dx, h, 0), C.moss[i % 3 + 1], M.Grass))
	end
end

local function sign(s: Site, x: number, z: number, yaw: number, title: string, detail: string)
	local m = model(s.folder, "Sign")
	local cf = at(s, x, groundAt(s, x, z) or 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
	reserve(s, x, z, 4)
	for _, dx in { -3, 3 } do
		part(m, "SignPost", Vector3.new(0.7, 6.4, 0.7), cf * CFrame.new(dx, 3, 0), C.woodDark, M.Wood)
	end
	local board = part(m, "SignBoard", Vector3.new(8.4, 3.4, 0.6), cf * CFrame.new(0, 4.8, 0.4), C.wood, M.WoodPlanks)
	ghost(part(m, "SignMoss", Vector3.new(5, 0.5, 1), cf * CFrame.new(-1, 6.6, 0.4), C.moss[1], M.Grass))
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.3
	gui.MaxDistance = 120
	gui.Parent = board
	for i, text in { title, detail } do
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(0.92, if i == 1 then 0.5 else 0.32)
		label.Position = UDim2.fromScale(0.04, if i == 1 then 0.08 else 0.6)
		label.Text = text
		label.TextScaled = true
		label.TextColor3 = if i == 1 then hex("fff1c9") else hex("bff5d2")
		label.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
		label.Parent = gui
	end
end

-- Lanterne pendue à une chaîne, bercée par le vent
local function hangingLantern(s: Site, parent: Instance, top: Vector3, drop: number, scale: number, lit: boolean)
	local m = model(parent, "HangingLantern")
	local cf = CFrame.new(top) * s.frame.Rotation
	ghost(part(m, "Chain", Vector3.new(0.35 * scale, drop, 0.35 * scale), cf * CFrame.new(0, -drop / 2, 0), C.iron))
	local c = cf * CFrame.new(0, -drop, 0)
	ghost(part(m, "LanternTop", Vector3.new(3, 0.7, 3) * scale, c * CFrame.new(0, -0.3 * scale, 0), C.woodDark, M.Wood))
	local lamp =
		ghost(part(m, "Lamp", Vector3.new(2, 2.8, 2) * scale, c * CFrame.new(0, -2 * scale, 0), C.lamp, M.Neon))
	for _, dx in { -1, 1 } do
		ghost(
			part(
				m,
				"LanternBar",
				Vector3.new(0.4, 2.8, 2.4) * scale,
				c * CFrame.new(dx * 1.1 * scale, -2 * scale, 0),
				C.woodDark,
				M.Wood
			)
		)
	end
	ghost(
		part(
			m,
			"LanternFoot",
			Vector3.new(2.8, 0.6, 2.8) * scale,
			c * CFrame.new(0, -3.7 * scale, 0),
			C.woodDark,
			M.Wood
		)
	)
	if lit then
		light(lamp, C.lampLight, 42, 1.7)
	end
	sway(m, CFrame.new(top), 3, 0.16)
end

-- Volume invisible qui émet des particules (coupées en effets réduits par le client)
local function haze(parent: Instance, name: string, size: Vector3, cf: CFrame, setup: (ParticleEmitter) -> ())
	local p = ghost(part(parent, name, size, cf, Color3.new(1, 1, 1)))
	p.Transparency = 1
	p.CastShadow = false
	local e = Instance.new("ParticleEmitter")
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	setup(e)
	e.Parent = p
end

local function fireflies(s: Site, x: number, z: number, w: number, color: Color3)
	haze(s.folder, "Fireflies", Vector3.new(w, 12, w), at(s, x, 8, z), function(e)
		e.Color = ColorSequence.new(color)
		e.LightEmission = 1
		e.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.3, 0.45),
			NumberSequenceKeypoint.new(0.7, 0.45),
			NumberSequenceKeypoint.new(1, 0),
		})
		e.Lifetime = NumberRange.new(4, 7)
		e.Rate = 7
		e.Speed = NumberRange.new(0.3, 1.2)
		e.SpreadAngle = Vector2.new(180, 180)
	end)
end

local function groundMist(parent: Instance, cf: CFrame, w: number, color: Color3, size: number, rate: number)
	haze(parent, "Mist", Vector3.new(w, 3, w), cf, function(e)
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(color)
		e.LightEmission = 0.35
		e.LightInfluence = 0.2
		e.Size = NumberSequence.new(size * 0.7, size)
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.8),
			NumberSequenceKeypoint.new(0.7, 0.82),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Lifetime = NumberRange.new(10, 16)
		e.Rate = rate
		e.Speed = NumberRange.new(0.5, 1.5)
		e.SpreadAngle = Vector2.new(180, 20)
		e.RotSpeed = NumberRange.new(-6, 6)
		e.Rotation = NumberRange.new(0, 360)
	end)
end

------------------------------------------------------------------------------------------------------------- Arbre-mère

local TX, TZ = 15, 562.5 -- axe du tronc = centre des 3 × 3 cases sans dalle de build_forest
local FLOOR = 0.65 -- plancher du tronc : assez haut pour que WorldAreas y voie du décor, pas un trou
local ROOM = -25.2 -- sol de la salle secrète (y absolu 11)
local HALL = 22 -- hauteur sous plafond

-- Centre et rayon du tronc à la hauteur h
local function trunkAt(h: number): (number, number, number)
	local t = math.clamp(h / 105, 0, 1)
	return TX - math.sin(t * 2.6) * 9, TZ + math.sin(t * 3.4) * 5, 23 - 13 * t ^ 0.8
end

local function trunkPoint(s: Site, h: number, degrees: number, out: number): Vector3
	local cx, cz, r = trunkAt(h)
	local x, z = polar(cx, cz, degrees, r + out)
	return pos(s, x, h, z)
end

local function limb(
	s: Site,
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	rise: number,
	w0: number,
	w1: number,
	n: number,
	solid: boolean
)
	local last = a
	for i = 1, n do
		local t = i / n
		local p = a:Lerp(b, t)
			+ Vector3.new(0, rise * 4 * t * (1 - t), 0)
			+ (if i < n then Vector3.new(s.rng:NextNumber(-2, 2), 0, s.rng:NextNumber(-2, 2)) else Vector3.zero)
		local b2 = beam(parent, name, last, p, w0 + (w1 - w0) * (t - 0.5 / n), C.bark[i % 3 + 1], M.Wood, i * 31)
		if not solid then
			ghost(b2)
		end
		last = p
	end
end

local function buildTrunk(s: Site, m: Model)
	-- Base creuse : 5 rangs de 14 blocs, porte de 3 rangs du côté de l'entrée
	local shell = model(m, "Trunk")
	local rowH = HALL / 5
	for row = 1, 5 do
		for j = 0, 13 do
			if row <= 3 and (j == 0 or j == 13) then
				continue
			end
			local a = (j + 0.5) * 360 / 14 + (if row > 3 then row * 5 else 0)
			local thick = 8 + s.rng:NextNumber(0, 2.2)
			local x, z = polar(TX, TZ, a, 16 + row * 0.07 + thick / 2)
			part(
				shell,
				"TrunkBlock",
				Vector3.new(11.2 - row * 0.15, rowH + 0.4, thick),
				at(s, x, FLOOR + rowH * (row - 0.5), z) * CFrame.Angles(0, math.rad(-a), 0),
				pick(s, C.bark),
				M.Wood
			)
		end
	end
	part(
		shell,
		"TrunkCeiling",
		Vector3.new(37, 3, 37),
		at(s, TX, HALL + 1.6, TZ) * CFrame.Angles(0, 0.35, 0),
		C.barkDark[1],
		M.Wood
	)
	-- Fût qui se tord et s'affine
	local n = 9
	local h0 = HALL + 2.6
	local step = (105 - h0) / n
	for i = 1, n do
		local h = h0 + step * (i - 0.5)
		local cx, cz, r = trunkAt(h)
		for q = 0, 1 do
			part(
				shell,
				"TrunkCore",
				Vector3.new(r * 1.62, step + 1.5 - q * 0.6, r * 1.62),
				at(s, cx, h, cz) * CFrame.Angles(0, math.rad(i * 17 + q * 45), 0),
				(if q == 0 then C.bark else C.barkDark)[i % 3 + 1],
				M.Wood
			)
		end
	end
	-- 8 grosses veines : racine au sol, spirale le long du tronc, puis branche
	local heights = { 0, 6, 14, 23, 34, 46, 58, 70, 82, 94, 104 }
	local strands, roots = model(m, "Strands"), model(m, "Roots")
	local tips: { Vector3 } = {}
	for j = 0, 7 do
		local a0 = j * 45 + 22.5
		-- les deux veines de devant s'écartent de la porte
		local flare = if j == 0 then 9 elseif j == 7 then -9 else 0
		local function strand(h: number): Vector3
			local a = a0 + flare * math.exp(-h / 12) + 85 * math.max(0, h - 22) / 83
			return trunkPoint(s, h, a, 1.2 + 9 * math.exp(-h / 6))
		end
		for i = 2, #heights do
			local w = 9.5 - i * 0.5 + (j % 3) * 0.4
			beam(
				strands,
				"Strand",
				strand(heights[i - 1]),
				strand(heights[i]),
				w,
				C.bark[(i + j) % 3 + 1],
				M.Wood,
				i * 20 + j * 10
			)
		end
		table.insert(tips, strand(104))
		-- racines : une sur deux forme une arche où l'on passe
		local a = a0 + flare * 1.6
		local high = j % 2 == 1
		local r0 = 31
		local list = if high
			then { { r0, 5 }, { r0 + 9, 15 }, { r0 + 20, 14 }, { r0 + 28, 5 }, { r0 + 33, -2 } }
			else { { r0, 4 }, { r0 + 9, 5.5 }, { r0 + 19, 2.5 }, { r0 + 30, -1.6 } }
		for i = 2, #list do
			local x1, z1 = polar(TX, TZ, a + (i - 2) * 5, list[i - 1][1])
			local x2, z2 = polar(TX, TZ, a + (i - 1) * 5, list[i][1])
			beam(
				roots,
				"Root",
				pos(s, x1, list[i - 1][2], z1),
				pos(s, x2, list[i][2], z2),
				6.4 - i * 0.8,
				C.bark[(i + j) % 3 + 1],
				M.Wood,
				i * 24
			)
			if i == 3 then
				ghost(
					beam(
						roots,
						"RootMoss",
						pos(s, x1, list[2][2] + 2.1, z1),
						pos(s, x2, list[3][2] + 2.1, z2),
						2.6,
						C.moss[j % 3 + 1],
						M.Grass
					)
				)
			end
		end
		for r = 28, 66, 7 do
			local x, z = polar(TX, TZ, a + 6, r)
			reserve(s, x, z, 6)
		end
	end
	return tips
end

-- { angle, distance, hauteur, rayon x, rayon z, épaisseur, couleurs }
local TOP_CLUSTERS = {
	{ 107, 52, 122, 30, 25, 17, "turquoise" },
	{ 152, 50, 132, 28, 28, 17, "night" },
	{ 197, 46, 124, 26, 25, 15, "violet" },
	{ 242, 52, 131, 30, 26, 17, "night" },
	{ 287, 56, 119, 32, 25, 17, "mixed" },
	{ 332, 46, 135, 29, 25, 17, "turquoise" },
	{ 17, 40, 143, 28, 24, 16, "violet" },
	{ 62, 50, 131, 30, 26, 17, "mixed" },
}
local LOW_CLUSTERS = {
	{ 292, 74, 80, 34, 26, 17, "mixed", 58 },
	{ 64, 68, 66, 24, 21, 14, "turquoise", 48 },
	{ 116, 66, 90, 25, 23, 15, "turquoise", 66 },
	{ 215, 62, 84, 26, 24, 15, "violet", 62 },
}

local function buildCrown(s: Site, m: Model, tips: { Vector3 })
	local branches, leaves = model(m, "Branches"), model(m, "Canopy")
	for i, c in TOP_CLUSTERS :: { any } do
		local x, z = polar(TX, TZ, c[1], c[2])
		limb(s, branches, "Branch", tips[i], pos(s, x, c[3], z), 5, 5.5, 3, 3, false)
		canopy(s, leaves, at(s, x, c[3], z), c[4], c[5], c[6], 9.6, LEAVES[c[7]])
	end
	canopy(s, leaves, at(s, TX - 4, 152, TZ + 4), 36, 32, 20, 11, LEAVES.night)
	for i, c in LOW_CLUSTERS :: { any } do
		local x, z = polar(TX, TZ, c[1], c[2])
		limb(s, branches, "Branch", trunkPoint(s, c[8], c[1], -4), pos(s, x, c[3], z), 6, 6.5, 3, 4, false)
		canopy(s, leaves, at(s, x, c[3], z), c[4], c[5], c[6], 8.4, LEAVES[c[7]])
		for v = 1, 4 do
			local vx, vz = polar(x, z, v * 90 + i * 20, c[5] * 0.7)
			local drop = s.rng:NextNumber(10, 26)
			local vine = ghost(
				part(
					leaves,
					"Vine",
					Vector3.new(0.7, drop, 0.7),
					at(s, vx, c[3] - 3 - drop / 2, vz),
					C.mossDark[v % 3 + 1],
					M.Grass
				)
			)
			vine.CastShadow = false
		end
	end
	-- Lanternes au-dessus de l'arène : leur bas reste à plus de 15 du sol
	local lamps = model(m, "Lanterns")
	for _, l in
		{
			{ 64, 62, 60, 30, true },
			{ 58, 82, 62, 40, true },
			{ 300, 70, 74, 40, true },
			{ 286, 88, 74, 52, false },
			{ 338, 54, 57, 24, true },
			{ 118, 62, 84, 46, false },
			{ 214, 66, 78, 40, false },
		}
	do
		local x, z = polar(TX, TZ, l[1] :: number, l[2] :: number)
		hangingLantern(s, lamps, pos(s, x, l[3] :: number, z), l[4] :: number, 1.7, l[5] :: boolean)
	end
	-- Anneau de fer pendu au tronc
	local ring = model(m, "IronRing")
	local hook = trunkPoint(s, 44, 330, 5)
	for i = 0, 7 do
		local a = i * math.pi / 4
		ghost(
			part(
				ring,
				"RingPiece",
				Vector3.new(1.1, 4, 1.1),
				CFrame.new(hook)
					* s.frame.Rotation
					* CFrame.new(math.cos(a) * 4.4, math.sin(a) * 4.4 - 5, 0)
					* CFrame.Angles(0, 0, a),
				C.iron
			)
		)
	end
end

local function buildHall(s: Site, m: Model, painting: Model)
	local hall = model(m, "TrunkHall")
	-- Plancher de 45 × 45 autour de la trappe (6 × 6,8, derrière le tableau) ; il ferme aussi le plafond de la salle
	local hx0, hx1, hz0, hz1 = TX - 3, TX + 3, TZ + 7.2, TZ + 14
	local x0, x1, z0, z1 = TX - 22.5, TX + 22.5, TZ - 22.5, TZ + 22.5
	for _, b in { { x0, x1, z0, hz0 }, { x0, x1, hz1, z1 }, { x0, hx0, hz0, hz1 }, { hx1, x1, hz0, hz1 } } do
		part(
			hall,
			"HallFloor",
			Vector3.new(b[2] - b[1], FLOOR + 2.2, b[4] - b[3]),
			at(s, (b[1] + b[2]) / 2, (FLOOR - 2.2) / 2, (b[3] + b[4]) / 2),
			C.stone[2],
			M.Slate
		)
	end
	part(hall, "DoorStep", Vector3.new(16, 0.7, 3), at(s, TX, 0, z0 - 1.5), C.stone[1], M.Slate)
	-- Faux mur du fond, ouvert de 8 × 9 derrière le tableau
	local wz = TZ + 6.2
	for _, sd in { -1, 1 } do
		part(
			hall,
			"FalseWall",
			Vector3.new(13, HALL, 1),
			at(s, TX + sd * 10.5, FLOOR + HALL / 2, wz),
			C.barkDark[1],
			M.Wood
		)
	end
	part(
		hall,
		"FalseWall",
		Vector3.new(8, HALL - 9, 1),
		at(s, TX, FLOOR + 9 + (HALL - 9) / 2, wz),
		C.barkDark[1],
		M.Wood
	)
	for i = -4, 4 do
		if math.abs(i) > 1 then
			ghost(
				part(
					hall,
					"WallVein",
					Vector3.new(1, HALL - 1, 0.5),
					at(s, TX + i * 3.2, FLOOR + HALL / 2, wz - 0.6),
					C.bark[math.abs(i) % 3 + 1],
					M.Wood
				)
			)
		end
	end
	local picture = painting:Clone()
	picture.Name = "SecretPainting"
	picture.Parent = hall
	local box = picture:GetBoundingBox()
	local glow = picture:FindFirstChild("PaintingGlow") :: BasePart
	local front = math.sign(box:PointToObjectSpace(glow.Position).Z)
	local facing = at(s, TX, FLOOR + 4.8, wz - 0.4) * CFrame.Angles(0, if front > 0 then 0 else math.pi, 0)
	picture.WorldPivot = box
	picture:PivotTo(facing)

	-- Cercle runique et cœur de l'arbre
	for i = 0, 11 do
		local cf = at(s, TX, FLOOR, TZ - 5) * CFrame.Angles(0, i * math.pi / 6, 0) * CFrame.new(0, 0, -7)
		ghost(part(hall, "RuneRing", Vector3.new(2.6, 0.2, 0.7), cf, C.green, M.Neon))
	end
	local heart = model(hall, "TreeHeart")
	local hc = at(s, TX, 13, TZ - 5)
	local core = ghost(part(heart, "Heart", Vector3.one * 3.4, hc * CFrame.Angles(0.6, 0.6, 0), C.green, M.Neon))
	light(core, hex("c8ffe2"), 40, 1.6)
	ghost(part(heart, "HeartShell", Vector3.one * 5.4, hc * CFrame.Angles(0.6, 0.6, 0), C.cyan, M.ForceField))
	for i = 0, 5 do
		ghost(
			part(
				heart,
				"HeartShard",
				Vector3.new(0.7, 2.2, 0.7),
				hc * CFrame.Angles(0, i * math.pi / 3, 0) * CFrame.new(0, 0, -5),
				C.cyan,
				M.Neon
			)
		)
	end
	spin(heart, hc, 28, 0.7)
	for i = 1, 6 do
		local a = 50 + i * 37
		if a > 150 and a < 210 then
			continue
		end
		local x, z = polar(TX, TZ, a, 15.6)
		ghost(
			part(
				hall,
				"SapVein",
				Vector3.new(0.6, HALL - 3, 0.5),
				at(s, x, FLOOR + HALL / 2, math.min(z, wz - 1.2)) * CFrame.Angles(0, math.rad(-a), 0.05),
				C.green,
				M.Neon
			)
		)
	end
	for _, p in { { -11, -7, 2.6 }, { 11.5, -5, 3 }, { -10, 3, 3.4 }, { 10.5, 3.6, 2.4 } } do
		mushroom(s, hall, at(s, TX + p[1], FLOOR, TZ + p[2]), p[3], 2, false)
	end
	-- Rideau de lianes en haut de la porte
	for i = -3, 3 do
		local drop = s.rng:NextNumber(1.5, 4.6)
		ghost(
			part(
				hall,
				"Curtain",
				Vector3.new(0.7, drop, 0.5),
				at(s, TX + i * 1.9, 13.4 - drop / 2, TZ - 22.5),
				C.moss[math.abs(i) % 3 + 1],
				M.Grass
			)
		)
	end
end

local function buildSecretRoom(s: Site, m: Model)
	local room = model(m, "SecretRoom")
	local top = -2.2
	local tall = top - ROOM
	local mid = (top + ROOM) / 2
	part(room, "RoomFloor", Vector3.new(45, 0.6, 45), at(s, TX, ROOM + 0.3, TZ), C.stoneDark[2], M.Slate)
	for _, w in { { 22, 0, 1, 45 }, { -22, 0, 1, 45 }, { 0, 22, 43, 1 }, { 0, -22, 43, 1 } } do
		part(
			room,
			"RoomWall",
			Vector3.new(w[3], tall - 0.6, w[4]),
			at(s, TX + w[1], mid + 0.3, TZ + w[2]),
			C.stoneDark[1],
			M.Slate
		)
	end
	local floor = ROOM + 0.6
	for _, dx in { -15, 15 } do
		for _, dz in { -15, 15 } do
			local cf = at(s, TX + dx, 0, TZ + dz)
			part(
				room,
				"RoomPillar",
				Vector3.new(3.6, top - floor, 3.6),
				cf * CFrame.new(0, (top + floor) / 2, 0),
				C.stone[2],
				M.Slate
			)
			part(
				room,
				"RoomPillarFoot",
				Vector3.new(5, 1.2, 5),
				cf * CFrame.new(0, floor + 0.6, 0),
				C.stone[1],
				M.Slate
			)
			ghost(
				part(room, "RoomPillarRune", Vector3.new(1, 7, 3.8), cf * CFrame.new(0, floor + 8, 0), C.green, M.Neon)
			)
		end
	end
	-- Échelle collée au bord de la trappe, mur derrière elle : on ne la grimpe que par devant
	local lz = TZ + 13
	local ladder = Instance.new("TrussPart")
	ladder.Name = "SecretLadder"
	ladder.Size = Vector3.new(2, 26, 2)
	ladder.CFrame = at(s, TX, floor + 13, lz)
	ladder.Color = C.wood
	ladder.Material = M.Wood
	ladder.Anchored = true
	ladder.Parent = room
	part(room, "LadderWall", Vector3.new(7, tall - 0.6, 0.9), at(s, TX, mid + 0.3, lz + 1.5), C.stone[1], M.Slate)
	-- Autel au cristal
	local az = TZ - 14
	for i, w in { 13, 10, 7 } do
		part(room, "AltarStep", Vector3.new(w, 0.6, w * 0.8), at(s, TX, floor + i * 0.6 - 0.3, az), C.stone[i], M.Slate)
	end
	local gem = model(room, "AltarCrystal")
	local gc = at(s, TX, floor + 8, az)
	local core = ghost(part(gem, "Crystal", Vector3.new(2.4, 6, 2.4), gc * CFrame.Angles(0, 0.8, 0), C.violet, M.Neon))
	light(core, C.violetLight, 44, 1.8)
	ghost(part(gem, "CrystalShell", Vector3.new(4, 8, 4), gc * CFrame.Angles(0, 0.8, 0), C.cyan, M.ForceField))
	spin(gem, gc, 35, 0.6)
	-- Point d'apparition du futur monstre secret et volume de découverte (lus par le jeu)
	local spawnPoint =
		ghost(cylinder(room, "SecretSpawnPoint", 11, 0.2, at(s, TX, floor + 0.05, TZ - 2), C.green, M.Neon))
	spawnPoint.Transparency = 0.45
	spawnPoint:SetAttribute("WorldId", WORLD_ID)
	CollectionService:AddTag(spawnPoint, "SecretMonsterSpawn")
	local zone = ghost(
		part(room, "SecretZone_MotherTreeHollow", Vector3.new(41, 13, 26), at(s, TX, floor + 6.5, TZ - 7), C.green)
	)
	zone.Transparency = 1
	zone:SetAttribute("WorldId", WORLD_ID)
	zone:SetAttribute("SecretId", "MotherTreeHollow")
	CollectionService:AddTag(zone, "SecretZone")
	for i, p in { { -18, -18 }, { 18, -17 }, { -18, 6 }, { 18.5, 8 }, { -9, 19 }, { 10, 19 } } do
		local cf = at(s, TX + p[1], floor, TZ + p[2])
		if i % 2 == 0 then
			mushroom(s, room, cf, 3 + i * 0.4, i % 3 + 1, i == 4)
		else
			for q = 1, 3 do
				local t = 6 - q * 1.2
				ghost(
					part(
						room,
						"Crystal",
						Vector3.new(t * 0.28, t, t * 0.28),
						cf * CFrame.Angles(0, q * 2, 0.3) * CFrame.new(0, t / 2 - 0.4, 0),
						if q == 2 then C.cyan else C.violet,
						M.Neon
					)
				)
			end
		end
	end
	for i = 1, 7 do
		local x, z = polar(TX, TZ, i * 51, 9 + i % 3 * 4)
		local drop = s.rng:NextNumber(3, 8)
		if z < TZ + 5 or math.abs(x - TX) > 6 then
			ghost(
				part(
					room,
					"HangingRoot",
					Vector3.new(0.9, drop, 0.9),
					at(s, x, top - drop / 2, z),
					C.bark[i % 3 + 1],
					M.Wood
				)
			)
		end
	end
end

---------------------------------------------------------------------------------------------------- Ouverture / fermeture

local function open(id: string): (Site, Instance)
	local island = world().Island
	local isle = island:FindFirstChild("Isle_" .. id) or island:FindFirstChild("Islet_" .. id)
	assert(isle, id)
	local old = isle:FindFirstChild("Decor")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Model")
	folder.Name = "Decor"
	local ground = RaycastParams.new()
	ground.FilterType = Enum.RaycastFilterType.Include
	local filter: { Instance } = { island.Stairs, island.Bridges }
	for _, m in island:GetChildren() do
		for _, name in { "Top", "Cliffs" } do
			local g = m:FindFirstChild(name)
			if g then
				table.insert(filter, g)
			end
		end
	end
	ground.FilterDescendantsInstances = filter
	local seed = 0
	for _, byte in { string.byte(id, 1, -1) } do
		seed += byte
	end
	return {
		folder = folder,
		y = isle:GetAttribute("TopY"),
		frame = island:GetAttribute("Frame"),
		rng = Random.new(seed),
		ground = ground,
		taken = {},
	},
		isle
end

local function close(s: Site, parent: Instance): string
	local children = s.folder:GetChildren()
	local parts, lights, emitters = 0, 0, 0
	for _, d in s.folder:GetDescendants() do
		parts += if d:IsA("BasePart") then 1 else 0
		lights += if d:IsA("Light") then 1 else 0
		emitters += if d:IsA("ParticleEmitter") then 1 else 0
	end
	-- Insertion par lots : une seule grosse insertion fige Studio
	for _, c in children do
		c.Parent = nil
	end
	s.folder.Parent = parent
	for i, c in children do
		c.Parent = s.folder
		if i % 25 == 0 then
			task.wait()
		end
	end
	return `{parent.Name} : {parts} pièces, {lights} lumières, {emitters} émetteurs`
end

-- Arbres du pourtour, rochers, fougères et champignons d'un lieu
local function wild(
	s: Site,
	c: { number },
	r: number,
	n: { [string]: number },
	leaves: { string },
	rocks: { Color3 },
	ferns: { Color3 }
)
	scatter(s, c, { r * 0.6, r + 34 }, n.trees, 7, 14, function(x, y, z)
		tree(s, x, y, z, s.rng:NextNumber(15, 25), LEAVES[pick(s, leaves)])
	end)
	scatter(s, c, { r * 0.35, r + 20 }, n.rocks, 4, 8, function(x, y, z)
		boulder(s, x, y, z, s.rng:NextNumber(2.4, 5.5), rocks)
	end)
	local i = 0
	scatter(s, c, { r * 0.25, r + 20 }, n.mushrooms, 2.5, 26, function(x, y, z)
		i += 1
		mushrooms(s, x, y, z, s.rng:NextNumber(1.6, 3), i % 4 == 1)
	end)
	scatter(s, c, { r * 0.2, r + 20 }, n.ferns, 2, 26, function(x, y, z)
		fern(s, x, y, z, ferns)
	end)
end

function Decor.buildMotherTree(painting: Model): string
	local s, isle = open("MotherTree")
	local m = model(s.folder, "MotherTree")
	reserve(s, TX, TZ, 34)
	for z = 520, 535, 5 do
		reserve(s, TX, z, 10)
	end
	path(s, { { 15, 363 }, { 15, 440 } })
	path(s, { { 15, 497 }, { 15, 536 } })
	path(s, { { -5, 470 }, { -118, 480 } })
	path(s, { { 34, 460 }, { 112, 428 } })
	local tips = buildTrunk(s, m)
	buildCrown(s, m, tips)
	buildHall(s, m, painting)
	buildSecretRoom(s, m)
	-- Arène : soleil de dalles et runes, plat (les monstres y vivent)
	local arena = model(s.folder, "ArenaSeal")
	for ring, r in { 24, 17, 9 } do
		local count = ({ 24, 16, 8 })[ring]
		for i = 1, count do
			local a = i * 360 / count
			local x, z = polar(15, 468, a, r)
			local neon = ring == 2 and i % 4 == 0
			ghost(
				part(
					arena,
					"SealStone",
					Vector3.new(r * 6.28 / count * 0.86, 0.5, if ring == 2 then 2.4 else 4.4),
					at(s, x, -0.05 + ring * 0.03, z) * CFrame.Angles(0, math.rad(-a), 0),
					if neon then C.green else pick(s, C.path),
					if neon then M.Neon else M.Slate
				)
			).CastShadow =
				false
		end
	end
	-- Blocs moussus empilés à droite du tronc
	local steps = model(s.folder, "MossSteps")
	for i, b in
		{
			{ 45, 526, 13, 5 },
			{ 57, 534, 12, 9 },
			{ 47, 541, 11, 13 },
			{ 60, 549, 12, 17 },
			{ 71, 541, 11, 6 },
			{ -20, 527, 11, 4 },
			{ -32, 535, 12, 8 },
		}
	do
		part(
			steps,
			"StepRock",
			Vector3.new(b[3], b[4] + 1, b[3] * 0.94),
			at(s, b[1], b[4] / 2 - 0.6, b[2]) * CFrame.Angles(0, i * 0.21, 0),
			C.stoneDark[i % 3 + 1],
			M.Slate
		)
		part(
			steps,
			"StepMoss",
			Vector3.new(b[3] + 0.7, 1.2, b[3] * 0.94 + 0.7),
			at(s, b[1], b[4] + 0.2, b[2]) * CFrame.Angles(0, i * 0.21, 0),
			C.moss[i % 3 + 1],
			M.Grass
		)
		reserve(s, b[1], b[2], 9)
	end
	stele(s, 34, 508, 8, 11, C.cyan)
	stele(s, -8, 512, -12, 8, C.green)
	arch(s, 92, 512, -38, 12, 14, C.cyan)
	arch(s, -58, 516, 34, 10, 12, nil)
	arch(s, -88, 560, 60, 11, 13, C.cyan)
	for i, p in { { 0, 372 }, { 30, 372 }, { -8, 432 }, { 38, 432 }, { -34, 486 }, { 66, 484 } } do
		shrineLantern(s, p[1], p[2], i % 2 == 1)
	end
	column(s, -52, 420, 9, 3.4)
	column(s, 84, 440, 16, 3.6)
	fallenColumn(s, -70, 440, 40, 3.4)
	sign(s, -4, 376, 0, "Arbre-mère", "★★★★ Lieu remarquable")
	-- Gros champignons au pied de l'arbre, comme sur l'image
	for i, p in
		{ { 2, 519, 3.4 }, { 27, 517, 2.6 }, { 48, 512, 4.2 }, { -26, 516, 3.8 }, { 75, 527, 3.6 }, { -44, 540, 4 } }
	do
		mushrooms(s, p[1], groundAt(s, p[1], p[2]) or 0, p[2], p[3], i % 2 == 1)
		reserve(s, p[1], p[2], 3)
	end
	wild(
		s,
		{ 15, 508 },
		140,
		{ trees = 13, rocks = 9, mushrooms = 11, ferns = 16 },
		{ "turquoise", "violet", "teal" },
		C.stoneDark,
		C.moss
	)
	fireflies(s, 15, 470, 90, hex("9dffd0"))
	fireflies(s, 15, 540, 80, hex("ffd890"))
	fireflies(s, -80, 500, 80, hex("9dffd0"))
	return close(s, isle)
end

function Decor.buildClearing(): string
	local s, isle = open("Clearing")
	reserve(s, 5, 18, 34)
	for z = 40, 60, 5 do
		reserve(s, 0, z, 14)
	end
	path(s, { { 0, 40 }, { 0, 130 } })
	path(s, { { 4, 180 }, { 15, 268 } })
	path(s, { { -14, 165 }, { -80, 200 }, { -105, 222 } })
	path(s, { { 16, 160 }, { 118, 206 } })
	-- Porte de racines : deux racines géantes se rejoignent au-dessus du chemin
	local gate = model(s.folder, "RootGate")
	local arcPoints =
		{ { -21, -2 }, { -21.5, 10 }, { -16, 19 }, { -6, 24 }, { 5, 24.5 }, { 15, 20 }, { 21, 11 }, { 20.5, -2 } }
	for i = 2, #arcPoints do
		local a, b = arcPoints[i - 1], arcPoints[i]
		beam(
			gate,
			"GateRoot",
			pos(s, a[1], a[2], 62),
			pos(s, b[1], b[2], 62),
			5.2 - math.abs(i - 5) * 0.2,
			C.bark[i % 3 + 1],
			M.Wood,
			i * 27
		)
		beam(
			gate,
			"GateRoot",
			pos(s, a[1] * 1.06, a[2] - 2.4, 65 + i * 0.4),
			pos(s, b[1] * 1.06, b[2] - 2.4, 65.4 + i * 0.4),
			2.8,
			C.barkDark[i % 3 + 1],
			M.Wood,
			i * 19
		)
		if i > 2 and i < 8 then
			ghost(
				beam(
					gate,
					"GateMoss",
					pos(s, a[1], a[2] + 2.2, 61.6),
					pos(s, b[1], b[2] + 2.2, 61.6),
					2.4,
					C.moss[i % 3 + 1],
					M.Grass
				)
			)
		end
	end
	for i, x in { -12, -7, 9, 14 } do
		local drop = 3 + i % 3 * 1.6
		ghost(
			part(gate, "Vine", Vector3.new(0.6, drop, 0.6), at(s, x, 18 - drop / 2, 63.5), C.moss[i % 3 + 1], M.Grass)
		)
	end
	hangingLantern(s, gate, pos(s, -11, 20.5, 62), 3, 1.1, true)
	hangingLantern(s, gate, pos(s, 11, 21, 62), 3, 1.1, true)
	reserve(s, -21, 63, 6)
	reserve(s, 21, 63, 6)
	-- Arche du portail de retour (repère ReturnPortalSpot, gardé)
	arch(s, 26, 20, 90, 15, 15.5, C.cyan)

	-- Cercle des fées, au centre
	local ring = model(s.folder, "FairyRing")
	for i = 1, 14 do
		local a = i * 360 / 14
		local x, z = polar(2, 155, a, 17)
		if i % 2 == 0 then
			mushroom(s, ring, at(s, x, -0.1, z), 1.6 + i % 3 * 0.5, i % 3 + 1, i % 6 == 0)
		else
			ghost(
				part(
					ring,
					"RingSlab",
					Vector3.new(5, 0.5, 3),
					at(s, x, -0.05, z) * CFrame.Angles(0, math.rad(-a), 0),
					pick(s, C.path),
					M.Slate
				)
			).CastShadow =
				false
		end
	end
	for i = 0, 5 do
		local cf = at(s, 2, 0, 155) * CFrame.Angles(0, i * math.pi / 3, 0) * CFrame.new(0, 0.02, -7)
		ghost(part(ring, "RingRune", Vector3.new(0.8, 0.3, 6), cf, C.green, M.Neon)).CastShadow = false
	end
	reserve(s, 2, 155, 30)

	-- Mare aux lucioles : cases d'eau, berge de pierres, nénuphars
	local pond = model(s.folder, "FireflyPond")
	local px, pz = -66, 118
	for gx = -4, 4 do
		local half = math.floor(math.sqrt(math.max(0, 1 - (gx / 4.6) ^ 2)) * 3.6)
		local length = (half * 2 + 1) * 6
		ghost(
			part(
				pond,
				"Water",
				Vector3.new(6, 0.5, length),
				at(s, px + gx * 6, -0.1 + gx % 2 * 0.005, pz),
				C.water,
				M.Glass
			)
		).CastShadow =
			false
		for _, sd in { -1, 1 } do
			ghost(
				part(
					pond,
					"Bank",
					Vector3.new(s.rng:NextNumber(4.5, 6), s.rng:NextNumber(0.9, 1.6), 3),
					at(s, px + gx * 6, 0.2, pz + sd * (length / 2 + 0.8))
						* CFrame.Angles(0, s.rng:NextNumber(-0.3, 0.3), 0),
					pick(s, C.stoneDark),
					M.Slate
				)
			)
		end
	end
	for i, p in { { -12, 4 }, { 4, -8 }, { 13, 5 }, { -4, 11 } } do
		ghost(cylinder(pond, "LilyPad", 3 + i % 2, 0.3, at(s, px + p[1], 0.22, pz + p[2]), C.moss[i % 3 + 1]))
		if i % 2 == 0 then
			ghost(
				part(
					pond,
					"LilyFlower",
					Vector3.one * 1.1,
					at(s, px + p[1], 0.8, pz + p[2]) * CFrame.Angles(0.5, 0.6, 0),
					hex("ff9ad5"),
					M.Neon
				)
			)
		end
	end
	reserve(s, px, pz, 30)
	fireflies(s, px, pz, 56, hex("ffe58a"))
	giantMushroom(s, -98, groundAt(s, -98, 132) or 0, 132, 17, hex("7c5ca6"), C.violet, true)
	giantMushroom(s, -88, groundAt(s, -88, 146) or 0, 146, 11, hex("3f8fae"), C.cyan, false)
	reserve(s, -94, 138, 12)

	-- Camp de chasseurs
	local camp = model(s.folder, "HunterCamp")
	local cc = at(s, 68, 0, 96) * CFrame.Angles(0, math.rad(35), 0)
	for i = -2, 2 do
		for _, sd in { -1, 1 } do
			ghost(
				part(
					camp,
					"Tent",
					Vector3.new(3, 0.4, 10.5),
					cc * CFrame.new(i * 3, 4.3, sd * 3.7) * CFrame.Angles(math.rad(sd * 48), 0, 0),
					if i % 2 == 0 then C.cloth else C.clothLight,
					M.Fabric
				)
			)
		end
	end
	for _, x in { -7.2, 7.2 } do
		part(camp, "TentPole", Vector3.new(0.7, 9.4, 0.7), cc * CFrame.new(x, 4.5, 0), C.woodDark, M.Wood)
	end
	local fire = at(s, 52, 0, 112)
	for i = 0, 5 do
		ghost(
			part(
				camp,
				"FireStone",
				Vector3.new(1.6, 1.2, 1.2),
				fire * CFrame.Angles(0, i * math.pi / 3, 0) * CFrame.new(0, 0.4, -2.7),
				C.stone[i % 3 + 1],
				M.Slate
			)
		)
	end
	for i = 0, 2 do
		ghost(
			part(
				camp,
				"FireLog",
				Vector3.new(0.7, 0.7, 4),
				fire * CFrame.Angles(0, i * 1.05, 0) * CFrame.new(0, 0.6, 0),
				C.woodDark,
				M.Wood
			)
		)
	end
	local ember =
		ghost(part(camp, "Ember", Vector3.new(1.6, 1, 1.6), fire * CFrame.new(0, 0.9, 0), hex("ff8a3c"), M.Neon))
	light(ember, hex("ffb070"), 26, 1.6)
	local flame = Instance.new("Fire")
	flame.Size, flame.Heat = 4, 6
	flame.Parent = ember
	for _, a in { 60, 180 } do
		local lx, lz = polar(52, 112, a, 8)
		local log = cylinder(
			camp,
			"LogSeat",
			2,
			7,
			at(s, lx, 0.8, lz) * CFrame.Angles(0, math.rad(-a), 0) * CFrame.Angles(0, 0, math.rad(90)),
			C.bark[1],
			M.Wood
		)
		log.Name = "LogSeat"
	end
	for i, p in { { 78, 84, 2.4 }, { 80.5, 86, 1.9 } } do
		part(
			camp,
			"Crate",
			Vector3.one * p[3],
			at(s, p[1], p[3] / 2, p[2]) * CFrame.Angles(0, i * 0.4, 0),
			C.wood,
			M.WoodPlanks
		)
	end
	reserve(s, 66, 98, 15)
	reserve(s, 52, 112, 11)

	arch(s, 72, 176, 48, 10, 12, nil)
	stele(s, -34, 205, 20, 9, C.green)
	column(s, 60, 214, 8, 3.2)
	fallenColumn(s, -44, 76, 65, 3)
	for i, p in { { -9, 44 }, { 9, 44 }, { -10, 108 }, { 24, 252 }, { 0, 252 }, { -92, 212 }, { 100, 190 } } do
		shrineLantern(s, p[1], p[2], i % 2 == 1)
	end
	sign(s, 14, 76, -14, "Clairière des lucioles", "★ Débutant")
	sign(s, 32, 250, -10, "Vers l'Arbre-mère", "★★★★ Tout en haut")
	sign(s, -88, 192, 14, "Vers les ruines", "★★ Intermédiaire")
	sign(s, 98, 210, -50, "Vers le Bois sombre", "★★★ Avancé")
	wild(
		s,
		{ 0, 145 },
		117,
		{ trees = 12, rocks = 7, mushrooms = 10, ferns = 16 },
		{ "green", "teal", "green", "turquoise" },
		C.stoneDark,
		C.moss
	)
	fireflies(s, 2, 155, 80, hex("b8ff9a"))
	return close(s, isle)
end

function Decor.buildRuins(): string
	local s, isle = open("Ruins")
	local cx, cz = -195, 300
	-- La terrasse entre les deux escaliers appartient à ce lieu
	for x = -20, 50, 10 do
		reserve(s, x, 315, 17)
	end
	path(s, { { 15, 303 }, { 15, 328 } })
	path(s, { { -2, 316 }, { -80, 318 }, { -170, 306 } })
	path(s, { { -105, 258 }, { -120, 285 }, { -168, 298 } })
	path(s, { { -205, 322 }, { -236, 385 } })
	-- Place runique
	local plaza = model(s.folder, "RunePlaza")
	for ring, r in { 21, 13 } do
		local count = ({ 18, 11 })[ring]
		for i = 1, count do
			local a = i * 360 / count
			local x, z = polar(cx, cz, a, r)
			ghost(
				part(
					plaza,
					"PlazaStone",
					Vector3.new(r * 6.28 / count * 0.88, 0.5, 6.4),
					at(s, x, -0.08 + ring * 0.05, z) * CFrame.Angles(0, math.rad(-a), 0),
					pick(s, C.stone),
					M.Slate
				)
			).CastShadow =
				false
		end
	end
	for i = 0, 7 do
		local cf = at(s, cx, 0.02, cz) * CFrame.Angles(0, i * math.pi / 4, 0) * CFrame.new(0, 0, -5.4)
		ghost(part(plaza, "PlazaRune", Vector3.new(0.9, 0.4, if i % 2 == 0 then 7 else 4), cf, C.cyan, M.Neon)).CastShadow =
			false
	end
	reserve(s, cx, cz, 27)
	for i = 0, 7 do
		local x, z = polar(cx, cz, i * 45 + 22, 37)
		if i ~= 2 then
			column(s, x, z, ({ 18, 9, 15, 6, 18, 11, 18, 5 })[i + 1], 4)
		end
	end
	-- Grande arche lumineuse au fond, regard vers la place
	arch(s, -205, 372, 4, 17, 21, C.cyan)
	arch(s, -122, 300, 92, 13, 16, nil)
	arch(s, -262, 338, 58, 11, 13, nil)
	-- Gardien de pierre à demi enterré, envahi par la mousse
	local g = model(s.folder, "StoneGuardian")
	local gc = at(s, -262, 0, 284) * CFrame.Angles(0, math.rad(-82), 0) * CFrame.Angles(math.rad(-6), 0, math.rad(7))
	local function face(
		name: string,
		x: number,
		y: number,
		z: number,
		w: number,
		h: number,
		d: number,
		color: Color3,
		mat: Enum.Material?
	)
		return part(g, name, Vector3.new(w, h, d), gc * CFrame.new(x, y, -z), color, mat or M.Slate)
	end
	face("Head", 0, 8, 0, 18, 18, 14, C.stone[2])
	face("Brow", 0, 13.4, 7.4, 19, 3.4, 3, C.stone[1])
	face("Nose", 0, 8.6, 8, 3.4, 7, 3.4, C.stone[3])
	face("Jaw", 0, 1.6, 7.6, 14, 4.4, 2.6, C.stone[1])
	for _, sd in { -1, 1 } do
		face("Socket", sd * 5, 10.4, 7.05, 5, 3, 0.4, C.stoneDark[2])
		ghost(face("Eye", sd * 5, 10.4, 7.4, 2.6, 1.6, 0.4, C.cyan, M.Neon))
		face("Ear", sd * 9.8, 8, 0, 2.4, 9, 6, C.stoneDark[3])
		face("Cheek", sd * 6.4, 5, 7.3, 4, 4, 1.6, C.stone[3])
	end
	face("Crown", 0, 17.8, 0, 15, 2.4, 11, C.stoneDark[1])
	ghost(face("HeadMoss", -1.5, 19.3, 0.6, 13, 1, 10, C.moss[1], M.Grass))
	ghost(face("HeadMoss", 7.5, 12, 6.4, 3.4, 8, 2.8, C.moss[2], M.Grass))
	ghost(face("HeadMoss", -8, 15, 5.6, 4, 5, 4, C.moss[3], M.Grass))
	light(g:FindFirstChild("Eye") :: BasePart, C.cyanLight, 24, 1.2)
	reserve(s, -262, 284, 15)

	wall(s, -150, 246, 30, { 8, 11, 6, 3 })
	wall(s, -232, 238, -24, { 4, 9, 12, 7, 3 })
	wall(s, -142, 352, -30, { 3, 7, 10 })
	fallenColumn(s, -172, 262, 75, 3.8)
	fallenColumn(s, -232, 330, 20, 3.8)
	stele(s, -176, 340, 10, 10, C.cyan)
	stele(s, -218, 262, 200, 9, C.green)
	for i, p in { { -8, 305 }, { 38, 305 }, { -62, 326 }, { -118, 262 }, { -96, 262 }, { -222, 378 }, { -140, 322 } } do
		shrineLantern(s, p[1], p[2], i % 2 == 1)
	end
	sign(s, -92, 274, 8, "Ruines moussues", "★★ Intermédiaire")
	sign(s, -248, 372, 20, "Vers le Sanctuaire", "Vue sur la vallée")
	wild(
		s,
		{ cx, cz },
		95,
		{ trees = 9, rocks = 8, mushrooms = 8, ferns = 14 },
		{ "green", "teal", "teal" },
		C.stone,
		C.mossDark
	)
	fireflies(s, cx, cz, 80, hex("9defff"))
	return close(s, isle)
end

function Decor.buildDarkWood(): string
	local s, isle = open("DarkWood")
	local cx, cz = 300, 300
	path(s, { { 205, 251 }, { 262, 282 } })
	path(s, { { 280, 318 }, { 222, 357 } })
	-- Clairière centrale : cercle de cristaux
	local ring = model(s.folder, "WitchRing")
	for i = 1, 12 do
		local a = i * 30
		local x, z = polar(cx, cz, a, 22)
		ghost(
			part(
				ring,
				"RingSlab",
				Vector3.new(7, 0.5, 3.4),
				at(s, x, -0.05, z) * CFrame.Angles(0, math.rad(-a), 0),
				pick(s, C.stoneDark),
				M.Slate
			)
		).CastShadow =
			false
	end
	for i = 0, 2 do
		local cf = at(s, cx, 0.02 + i * 0.05, cz) * CFrame.Angles(0, i * math.pi / 3 + math.pi / 6, 0)
		ghost(part(ring, "RingRune", Vector3.new(0.9, 0.3, 30), cf, C.violet, M.Neon)).CastShadow = false
	end
	reserve(s, cx, cz, 30)

	-- Maison-champignon, lumière allumée
	local hut = model(s.folder, "MushroomHut")
	local hc = at(s, 352, 0, 346) * CFrame.Angles(0, math.rad(45), 0)
	for i = 0, 7 do
		local cf = hc * CFrame.Angles(0, i * math.pi / 4, 0)
		if i == 4 then -- ouverture, vers la clairière
			part(hut, "HutLintel", Vector3.new(7, 4, 1.4), cf * CFrame.new(0, 11, -8.2), C.stem, M.SmoothPlastic)
		else
			part(
				hut,
				"HutWall",
				Vector3.new(7, 13, 1.4),
				cf * CFrame.new(0, 6.3, -8.2),
				C.stem:Lerp(C.barkDark[3], i % 2 * 0.12)
			)
			if i % 2 == 0 then
				ghost(part(hut, "HutWindow", Vector3.new(2.6, 3, 1.7), cf * CFrame.new(0, 7, -8.2), C.lamp, M.Neon))
			end
		end
	end
	for i, k in { 30, 25, 18, 10 } do
		local tone = hex("7a3f8f"):Lerp(hex("b56bc4"), (i - 1) * 0.2)
		ghost(part(hut, "HutCap", Vector3.new(k, 3.6, k * 0.72), hc * CFrame.new(0, 11.6 + i * 3.2, 0), tone))
		ghost(part(hut, "HutCap", Vector3.new(k * 0.72, 3.5, k), hc * CFrame.new(0, 11.6 + i * 3.2, 0), tone))
	end
	for i = 1, 5 do
		local a = i * 1.26
		ghost(
			part(
				hut,
				"HutDot",
				Vector3.new(3, 0.8, 3),
				hc * CFrame.new(math.cos(a) * 11, 16.6, math.sin(a) * 11),
				C.stem
			)
		)
	end
	local bulb = ghost(part(hut, "HutLamp", Vector3.one * 1.6, hc * CFrame.new(0, 10, 0), C.lamp, M.Neon))
	light(bulb, C.lampLight, 30, 1.5)
	part(hut, "HutTable", Vector3.new(4, 2.6, 3), hc * CFrame.new(-3, 1.2, -4), C.wood, M.WoodPlanks)
	part(hut, "Cauldron", Vector3.new(3.4, 2.8, 3.4), hc * CFrame.new(3.4, 1.3, -3), C.iron)
	ghost(part(hut, "Brew", Vector3.new(2.6, 0.3, 2.6), hc * CFrame.new(3.4, 2.8, -3), C.green, M.Neon))
	reserve(s, 352, 346, 19)
	path(s, { { 316, 314 }, { 340, 335 } })

	-- Tronc creux couché : on le traverse
	local log = model(s.folder, "HollowLog")
	local lc = at(s, 262, 5.4, 240) * CFrame.Angles(0, math.rad(62), 0)
	for i = 0, 9 do
		local a = i * 36
		if i ~= 5 then
			part(
				log,
				"LogStave",
				Vector3.new(4.5, 2, 34 - i % 3 * 3),
				lc * CFrame.Angles(0, 0, math.rad(a)) * CFrame.new(0, 6.4, i % 3 - 1),
				C.barkDark[i % 3 + 1],
				M.Wood
			)
		end
	end
	for i = -1, 1 do
		ghost(
			part(
				log,
				"LogMoss",
				Vector3.new(5, 0.8, 7),
				lc * CFrame.Angles(0, 0, i * 0.5) * CFrame.new(0, 7.5, i * 9),
				C.mossDark[i + 2],
				M.Grass
			)
		)
		mushroom(s, log, lc * CFrame.new(2.6, 7, i * 7 + 2), 2.4, i + 2, i == 0)
	end
	reserve(s, 262, 240, 20)

	for i, p in
		{
			{ 232, 292, 26, 1 },
			{ 246, 316, 17, 2 },
			{ 356, 266, 28, 1 },
			{ 372, 288, 18, 2 },
			{ 306, 374, 24, 2 },
			{ 288, 386, 15, 1 },
			{ 322, 222, 22, 2 },
			{ 386, 322, 20, 1 },
		}
	do
		local y = groundAt(s, p[1], p[2])
		if y then
			local violet = p[4] == 1
			giantMushroom(
				s,
				p[1],
				y,
				p[2],
				p[3],
				if violet then hex("6b4596") else hex("2f6f94"),
				if violet then C.violet else C.cyan,
				i % 2 == 1
			)
			reserve(s, p[1], p[2], p[3] * 0.32)
		end
	end
	local n = 0
	scatter(s, { cx, cz }, { 50, 118 }, 9, 5, 14, function(x, y, z)
		n += 1
		crystals(
			s,
			x,
			y,
			z,
			s.rng:NextNumber(5, 10),
			hex("7a45c8"),
			if n % 2 == 0 then C.violet else hex("6f8dff"),
			n % 3 == 1
		)
	end)
	stele(s, 250, 268, 40, 9, C.violet)
	for i, p in { { 218, 246 }, { 212, 262 }, { 230, 362 }, { 336, 324 } } do
		shrineLantern(s, p[1], p[2], i ~= 2)
	end
	sign(s, 226, 274, 62, "Bois sombre", "★★★ Avancé")
	sign(s, 246, 352, 215, "Vers l'Arbre-mère", "★★★★ Tout en haut")
	wild(
		s,
		{ cx, cz },
		100,
		{ trees = 14, rocks = 6, mushrooms = 9, ferns = 12 },
		{ "night", "violet", "night" },
		shades("54436a", "4a3a5e"),
		shades("3f6a58", "4c5a8a", "446f36")
	)
	for i = 0, 3 do
		local x, z = polar(cx, cz, i * 90 + 45, 58)
		groundMist(s.folder, at(s, x, 2, z), 70, hex("8f7ac8"), 20, 1.6)
	end
	fireflies(s, cx, cz, 100, hex("c79bff"))
	return close(s, isle)
end

function Decor.buildShrine(): string
	local s, isle = open("Shrine")
	local x, z = -292, 496
	local m = model(s.folder, "SkyShrine")
	local cf = at(s, x, 0, z) * CFrame.Angles(0, math.rad(-30), 0)
	for i, w in { 20, 17, 14 } do
		part(m, "ShrineStep", Vector3.new(w, 0.6, w), cf * CFrame.new(0, i * 0.6 - 0.35, 0), C.stone[i], M.Slate)
	end
	for _, dx in { -5, 5 } do
		for _, dz in { -5, 5 } do
			part(m, "ShrinePost", Vector3.new(1.5, 11, 1.5), cf * CFrame.new(dx, 6.9, dz), C.wood, M.Wood)
		end
	end
	for i, w in { 17, 13, 8 } do
		part(
			m,
			"ShrineRoof",
			Vector3.new(w, 1.3, w),
			cf * CFrame.new(0, 12 + i * 1.3, 0),
			if i % 2 == 1 then hex("4d6f86") else C.woodDark,
			M.Wood
		)
	end
	local bell = model(m, "ShrineLight")
	local lamp = ghost(part(bell, "Lamp", Vector3.new(2.6, 3.4, 2.6), cf * CFrame.new(0, 8, 0), C.lamp, M.Neon))
	light(lamp, C.lampLight, 34, 1.6)
	spin(bell, cf * CFrame.new(0, 8, 0), 20, 0.5)
	reserve(s, x, z, 14)
	stele(s, -306, 512, -150, 8, C.cyan)
	wild(
		s,
		{ -290, 492 },
		24,
		{ trees = 3, rocks = 2, mushrooms = 3, ferns = 3 },
		{ "turquoise", "violet" },
		C.stoneDark,
		C.moss
	)
	return close(s, isle)
end

------------------------------------------------------------------------------------------------ Lointain et brume du vide

-- Îlot flottant inaccessible : roche en cône renversé et arbre tordu à étages, comme au fond de l'image
local function farIslet(s: Site, x: number, y: number, z: number, scale: number, leaves: Leaves)
	local m = model(s.folder, "FarIslet")
	local base = at(s, x, y, z) * CFrame.Angles(0, s.rng:NextNumber(0, 6), 0)
	local function rock(dx: number, dz: number, w: number, top: number, h: number, color: Color3, mat: Enum.Material)
		ghost(
			part(
				m,
				"IsletRock",
				Vector3.new(w, h, w * 0.92) * scale,
				base * CFrame.new(dx * scale, (top - h / 2) * scale, dz * scale),
				color,
				mat
			)
		)
	end
	rock(0, 0, 46, 0, 4, C.moss[2], M.Grass)
	rock(0, 0, 44, -4, 12, C.stoneDark[1], M.Slate)
	rock(3, -2, 31, -16, 15, hex("474a5c"), M.Slate)
	rock(-2, 3, 18, -31, 17, hex("2f5f60"), M.Slate)
	for i = 1, 6 do
		local a = i * 1.05
		rock(
			math.cos(a) * 22,
			math.sin(a) * 22,
			14 + i % 3 * 3,
			2 - i % 2 * 3,
			15 + i % 3 * 7,
			C.stoneDark[i % 3 + 1],
			M.Slate
		)
		rock(math.cos(a) * 22, math.sin(a) * 22, 14.6 + i % 3 * 3, 2.6 - i % 2 * 3, 2, C.moss[i % 3 + 1], M.Grass)
	end
	local last = (base * CFrame.new(0, -1, 0)).Position
	for i = 1, 6 do
		local p = (base * CFrame.new(math.sin(i * 1.15) * 11 * scale, i * 11 * scale, math.cos(i * 0.9) * 6 * scale)).Position
		ghost(beam(m, "IsletTrunk", last, p, (13 - i * 1.4) * scale, C.barkDark[i % 3 + 1], M.Wood, i * 25))
		last = p
		if i == 2 or i == 4 then
			local side = CFrame.new(p) * CFrame.Angles(0, i * 1.3, 0) * CFrame.new(0, 7 * scale, -20 * scale)
			ghost(beam(m, "IsletBranch", p, side.Position, 3.6 * scale, C.barkDark[1], M.Wood))
			canopy(s, m, side, 14 * scale, 12 * scale, 9 * scale, 9 * scale, leaves)
		end
	end
	canopy(s, m, CFrame.new(last), 25 * scale, 22 * scale, 15 * scale, 11 * scale, leaves)
	for i = 1, 2 do
		local lamp = ghost(
			part(
				m,
				"IsletLamp",
				Vector3.new(3, 4, 3) * scale,
				base * CFrame.new((i * 26 - 39) * scale, (4 + i * 24) * scale, 12 * scale),
				C.lamp,
				M.Neon
			)
		)
		lamp.CastShadow = false
	end
end

function Decor.buildBackdrop(): string
	local w = world()
	local old = w:FindFirstChild("Backdrop")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Model")
	folder.Name = "Backdrop"
	local s: Site = {
		folder = folder,
		y = 0,
		frame = w.Island:GetAttribute("Frame"),
		rng = Random.new(77),
		ground = RaycastParams.new(),
		taken = {},
	}
	farIslet(s, 205, 52, 700, 1.5, LEAVES.night)
	farIslet(s, -190, 66, 735, 1.25, LEAVES.mixed)
	farIslet(s, -400, 40, 340, 1.1, LEAVES.night)
	farIslet(s, 330, 74, 560, 0.95, LEAVES.violet)
	-- Mer de brume : disques translucides empilés (les falaises s'y fondent peu à peu), puis volutes de fumée
	local fog = model(folder, "VoidFog")
	for i = 1, 7 do
		local layer = ghost(
			cylinder(
				fog,
				"FogLayer",
				900 - i * 12,
				1,
				at(s, -30, -52 - i * 8, 380),
				hex("07493a"):Lerp(hex("167a5c"), i / 7),
				M.Neon
			)
		)
		layer.Transparency = 0.96 - i * 0.012
		layer.CastShadow = false
	end
	for i = 0, 15 do
		local x, z = polar(0, 340, i * 22.5, if i % 2 == 0 then 330 else 230)
		groundMist(folder, at(s, x, -50, z), 150, hex("4dffc0"), 95, 1.4)
	end
	return close(s, w)
end

return Decor
