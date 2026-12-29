--!strict
-- Ville de Port-Écaille : spawn, 8 boutiques, 6 portails, maisons, étangs, habitants et végétation du hub.
-- Outil de construction, PAS mappé par Rojo : voir build_hub.luau (à lancer avant), puis
--   local Town = require(game.ServerStorage.HubTown:Clone())
--   Town.buildSpawn() ; Town.buildShops() ; Town.buildPortals() ; Town.buildLife()
-- Chaque bâtiment est construit dans le repère de son écaille : origine au sol, -Z = vers la place centrale.
-- Les boutiques sont des pavillons ouverts : comptoir visible et accessible sans porte (caméra mobile).

local ServerStorage = game:GetService("ServerStorage")

local Hub = require((script :: any).Parent:FindFirstChild("HubTool") or ServerStorage:FindFirstChild("HubTool")) :: any

local M = Enum.Material
local C = Hub.C
local hex, part, ghost, cylinder, model, tag, light =
	Hub.hex, Hub.part, Hub.ghost, Hub.cylinder, Hub.model, Hub.tag, Hub.light

local Town = {}
local hexBlock = Hub.hexBlock
local GROUND = 0.12 -- dessus du pavé intérieur d'une écaille

-- Repère d'une écaille : angle en degrés depuis le nord (horaire), rayon depuis le centre, tourné vers la place
local function site(q: number, r: number, y: number): CFrame
	local center = Hub.hexAt(q, r, y + GROUND)
	return CFrame.lookAt(center, Vector3.new(Hub.CENTER.X, center.Y, Hub.CENTER.Z))
end

type Ctx = { m: Instance, f: CFrame }

-- Pavé posé dans le repère du site ; y = bas de la pièce
local function b(
	c: Ctx,
	name: string,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: Color3,
	material: Enum.Material?,
	rot: CFrame?
): Part
	return part(
		c.m,
		name,
		Vector3.new(sx, sy, sz),
		c.f * CFrame.new(x, y + sy / 2, z) * (rot or CFrame.identity),
		color,
		material
	)
end

local function cyl(
	c: Ctx,
	name: string,
	x: number,
	y: number,
	z: number,
	d: number,
	h: number,
	color: Color3,
	material: Enum.Material?
): Part
	return cylinder(c.m, name, d, h, c.f * CFrame.new(x, y + h / 2, z), color, material)
end

local function sub(c: Ctx, name: string): Ctx
	return { m = model(c.m, name), f = c.f }
end

local function sign(
	c: Ctx,
	name: string,
	x: number,
	y: number,
	z: number,
	w: number,
	h: number,
	text: string,
	back: Color3,
	front: Color3
)
	return Hub.sign(c.m, name, Vector3.new(w, h, 0.5), c.f * CFrame.new(x, y + h / 2, z), text, back, front)
end

local WHITE = hex("fff4d8")

-- PNJ en blocs, face vers -Z du repère donné ; salué par HubDecorController (WavingNpc)
local function npc(
	parent: Instance,
	name: string,
	role: string,
	greeting: string,
	at: CFrame,
	shirt: Color3,
	hair: Color3,
	hat: Color3?
)
	local m = model(parent, `NPC_{name}`)
	local skin = hex("e8b98a")
	local s = 1.15
	local function p(
		n: string,
		x: number,
		y: number,
		z: number,
		sx: number,
		sy: number,
		sz: number,
		color: Color3
	): Part
		return part(m, n, Vector3.new(sx, sy, sz) * s, at * CFrame.new(x * s, y * s, z * s), color)
	end
	p("LegL", -0.5, 1, 0, 0.98, 2, 0.98, hex("4a3626"))
	p("LegR", 0.5, 1, 0, 0.98, 2, 0.98, hex("4a3626"))
	p("Torso", 0, 3, 0, 2, 2, 1, shirt)
	p("ArmL", -1.5, 3, 0, 1, 2, 1, shirt:Lerp(Color3.new(), 0.2))
	p("ArmR", 1.5, 3, 0, 1, 2, 1, shirt:Lerp(Color3.new(), 0.2))
	p("HandL", -1.5, 1.75, 0, 0.94, 0.5, 0.94, skin)
	p("HandR", 1.5, 1.75, 0, 0.94, 0.5, 0.94, skin)
	local head = p("Head", 0, 4.6, 0, 1.2, 1.2, 1.2, skin)
	p("Hair", 0, 5.3, 0.12, 1.34, 0.42, 1.34, hair)
	if hat then
		p("Hat", 0, 5.62, 0, 1.9, 0.26, 1.9, hat)
		p("HatTop", 0, 6, 0, 1.1, 0.55, 1.1, hat)
	end
	local face = Instance.new("Decal")
	face.Texture = "rbxasset://textures/face.png"
	face.Face = Enum.NormalId.Front
	face.Parent = head
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(170, 40)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 45
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.RichText = true
	label.TextScaled = true
	label.Font = Enum.Font.BuilderSansBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Text = `<b>{name}</b>\n{role}`
	label.Parent = gui
	gui.Parent = head
	m.WorldPivot = at
	tag(m, "WavingNpc", { NpcName = name, Greeting = greeting })
end

local function tree(parent: Instance, foot: Vector3, kind: number, scale: number, yaw: number)
	local palettes = {
		{ "3f8443", "55a04c", "74b85a" },
		{ "c86f98", "dd8fb2", "eeb0cb" },
		{ "2f8878", "44a68e", "66c0a2" },
		{ "bf7f2a", "d99a3c", "eab75e" },
	}
	local dark, mid, bright = hex(palettes[kind][1]), hex(palettes[kind][2]), hex(palettes[kind][3])
	local m = model(parent, "Tree")
	local at = CFrame.new(foot) * CFrame.Angles(0, yaw, 0)
	local function p(name: string, x: number, y: number, z: number, sx: number, sy: number, sz: number, color: Color3)
		return part(m, name, Vector3.new(sx, sy, sz) * scale, at * CFrame.new(Vector3.new(x, y, z) * scale), color)
	end
	p("Root", 0, 0.5, 0, 3.6, 1.2, 1.4, hex("5f4030"))
	p("Root", 0.2, 0.45, 0.1, 1.4, 1, 3.4, hex("5f4030"))
	p("Trunk", 0, 3, 0, 2.1, 6, 2.1, hex("7a5236"))
	p("Trunk", 0.5, 7.6, 0.1, 1.7, 5, 1.7, hex("875d3e"))
	ghost(p("Branch", -1.7, 7.2, 0.6, 3.4, 0.9, 0.9, hex("7a5236")))
	-- Houppier en étages : ombre dessous, cœur, puis touches de lumière décalées
	for _, leaf in
		{
			p("Leaves", 0.4, 9.7, 0, 9.4, 2.4, 9, dark),
			p("Leaves", 0.5, 12, 0.1, 11.2, 3.4, 8.2, mid),
			p("Leaves", 0.5, 12.1, 0.1, 8, 3, 10.8, mid),
			p("Leaves", 0.7, 14.7, -0.2, 7.8, 2.6, 7.4, bright),
			p("Leaves", 0.4, 16.5, 0.2, 4.4, 1.7, 4.6, bright),
			p("Leaves", -4, 9, 1.4, 4.2, 2.8, 4.2, mid),
			p("Leaves", 4.6, 10.4, -3, 3.8, 2.6, 3.8, bright),
		}
	do
		leaf.CanCollide = false
	end
end

local function bush(parent: Instance, foot: Vector3, color: Color3, flower: Color3?)
	local at = CFrame.new(foot) * CFrame.Angles(0, foot.X * 0.7, 0)
	local light2 = color:Lerp(Color3.new(1, 1, 1), 0.14)
	for _, l in
		{
			{ 0, 1, 0, 4, 2.2, 3.4 },
			{ -1.9, 0.75, 0.9, 2.4, 1.6, 2.4 },
			{ 1.6, 0.8, -1, 2.8, 1.7, 2.6 },
			{ 0.2, 2.4, 0.1, 2.6, 1.2, 2.4 },
		}
	do
		ghost(
			part(
				parent,
				"Bush",
				Vector3.new(l[4], l[5], l[6]),
				at * CFrame.new(l[1], l[2], l[3]),
				if l[2] > 2 then light2 else color
			)
		)
	end
	if flower then
		for _, o in { Vector3.new(-1.9, 1.8, 0.8), Vector3.new(0.5, 3.2, 0.3), Vector3.new(1.7, 1.9, -1.2) } do
			ghost(part(parent, "Flower", Vector3.new(0.7, 0.6, 0.7), at * CFrame.new(o), flower))
		end
	end
end

local function crate(c: Ctx, x: number, y: number, z: number, s: number, yaw: number)
	b(c, "Crate", x, y, z, s, s, s, C.wood, nil, CFrame.Angles(0, yaw, 0))
	b(c, "CrateLid", x, y + s, z, s + 0.2, 0.25, s + 0.2, C.woodDark, nil, CFrame.Angles(0, yaw, 0))
end

local function barrel(c: Ctx, x: number, z: number)
	cyl(c, "Barrel", x, 0, z, 1.9, 2.6, C.wood)
	cyl(c, "BarrelBand", x, 0.6, z, 2.05, 0.3, C.goldDark)
	cyl(c, "BarrelBand", x, 1.7, z, 2.05, 0.3, C.goldDark)
end

-- Spawn -------------------------------------------------------------------------------------------------------

-- Les six mondes : planche du panneau, couleur et dessin (7 x 7, haut = nord) gravé dans la rosace
type World = { name: string, color: string, icon: { string } }
local WORLDS: { [string]: World } = {
	Forest = {
		name = "Forest",
		color = "3f8f48",
		icon = { "...#...", "..###..", ".#####.", "..###..", ".#####.", "#######", "...#..." },
	},
	Desert = {
		name = "Desert",
		color = "c9792c",
		icon = { "...#...", "#..#...", "#..#..#", "####..#", "...####", "...#...", "...#..." },
	},
	Dimension = {
		name = "Dimension",
		color = "7a45c0",
		icon = { "...#...", "..#.#..", ".#.#.#.", "#.###.#", ".#.#.#.", "..#.#..", "...#..." },
	},
	Ice = {
		name = "Ice",
		color = "3f9fd8",
		icon = { "...#...", ".#.#.#.", "..###..", "#######", "..###..", ".#.#.#.", "...#..." },
	},
	Volcano = {
		name = "Volcano",
		color = "c8452a",
		icon = { "...#...", "..##...", "..###.#", ".#####.", "###.###", "##...##", ".##.##." },
	},
	Sky = {
		name = "Sky Islands",
		color = "d99a2b",
		icon = { ".......", "..##...", ".####..", ".#####.", "#######", "#######", "......." },
	},
}
local HOOK_ICON = { "..###..", "..#.#..", "...#...", "#..#..#", "##.#.##", ".#####.", "...#..." }
local QUAYS = {
	[-1] = { title = "WEST PIER", worlds = { WORLDS.Ice, WORLDS.Volcano, WORLDS.Sky } },
	[1] = { title = "EAST PIER", worlds = { WORLDS.Forest, WORLDS.Desert, WORLDS.Dimension } },
}
local CREAM = hex("f4e6c4")

-- Bordure hexagonale : six barres ; y = dessus de la barre
local function hexBorder(
	parent: Instance,
	name: string,
	center: Vector3,
	apothem: number,
	width: number,
	height: number,
	color: Color3
)
	for i = 0, 5 do
		part(
			parent,
			name,
			Vector3.new(2 * (apothem + width / 2) / math.sqrt(3), height, width),
			CFrame.new(center) * CFrame.Angles(0, math.rad(60 * i), 0) * CFrame.new(0, -height / 2, -apothem),
			color
		)
	end
end

-- Dessin en pixels posé à plat ; les cases voisines d'une ligne sont réunies en une seule pièce
local function floorIcon(parent: Instance, center: Vector3, rows: { string }, color: Color3)
	local cell = 0.48
	for z, row in rows do
		local x = 1
		while x <= #row do
			local from = x
			while x <= #row and row:sub(x, x) == "#" do
				x += 1
			end
			if x > from then
				local at = center + Vector3.new(((from + x - 1) / 2 - 4) * cell, 0, (z - 4) * cell)
				part(parent, "Icon", Vector3.new((x - from) * cell, 0.2, cell), CFrame.new(at), color)
			else
				x += 1
			end
		end
	end
end

-- Courbe lisse (Catmull-Rom) passant par les points donnés
local function smooth(points: { Vector3 }, perSegment: number): { Vector3 }
	local out = {}
	for i = 1, #points - 1 do
		local p0, p1 = points[math.max(i - 1, 1)], points[i]
		local p2, p3 = points[i + 1], points[math.min(i + 2, #points)]
		for k = 0, perSegment - 1 do
			local t = k / perSegment
			table.insert(
				out,
				0.5
					* (
						2 * p1
						+ (p2 - p0) * t
						+ (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
						+ (3 * p1 - p0 - 3 * p2 + p3) * t * t * t
					)
			)
		end
	end
	table.insert(out, points[#points])
	return out
end

-- Rosace : une vraie carapace en relief, entourée d'un canal que remplissent les deux tortues
local function rosette(parent: Instance, middle: Vector3)
	local m = model(parent, "Rosette")
	local function up(y: number): Vector3
		return middle + Vector3.new(0, y, 0)
	end
	Hub.hexPrism(m, "Channel", up(0.12), 11.8, 0.5, C.water)
	hexBorder(m, "ChannelRim", up(0.4), 12, 0.7, 0.8, C.stoneDark)
	Hub.hexPrism(m, "Dais", up(0.45), 10.3, 0.9, C.gold)
	Hub.hexPrism(m, "Shell", up(0.55), 9.8, 0.8, C.shellDark)

	local function tile(at: Vector3, color: Color3, icon: { string }, ink: Color3)
		Hub.hexPrism(m, "Tile", at + Vector3.new(0, 0.75, 0), 2.85, 0.6, color:Lerp(Color3.new(), 0.28))
		Hub.hexPrism(m, "TileTop", at + Vector3.new(0, 0.95, 0), 2.45, 0.6, color)
		floorIcon(m, at + Vector3.new(0, 0.92, 0), icon, ink)
	end
	tile(middle, hex("20606a"), HOOK_ICON, C.gold)
	-- Sens horaire depuis le nord ; les mondes de l'est à droite, ceux de l'ouest à gauche
	for i, world in { WORLDS.Sky, WORLDS.Dimension, WORLDS.Forest, WORLDS.Desert, WORLDS.Volcano, WORLDS.Ice } do
		local angle = math.rad(60 * (i - 1))
		tile(
			middle + Vector3.new(math.sin(angle) * 6.15, 0, -math.cos(angle) * 6.15),
			hex(world.color),
			world.icon,
			hex("d2c4a0") -- plus sombre que CREAM : le Bloom éblouit au soleil
		)
	end
	-- Bornes à cristal aux quatre angles qui ne touchent pas les fontaines
	for _, degrees in { 30, 150, 210, 330 } do
		local angle = math.rad(degrees)
		local foot = middle + Vector3.new(math.sin(angle) * 13.9, 0, -math.cos(angle) * 13.9)
		hexBlock(m, "Bollard", CFrame.new(foot + Vector3.new(0, 1.7, 0)), 0.75, 2, C.shellDark)
		hexBlock(m, "BollardRing", CFrame.new(foot + Vector3.new(0, 1.95, 0)), 0.95, 0.4, C.gold)
		part(
			m,
			"BollardGem",
			Vector3.new(0.8, 1, 0.8),
			CFrame.new(foot + Vector3.new(0, 2.4, 0)) * CFrame.Angles(0, math.rad(45), 0),
			C.heart,
			M.Neon
		)
	end
end

-- Pavés en écailles, teintes au hasard (graine fixe), autour de ce qui est posé
local function scalePaving(parent: Instance, center: Vector3)
	local m = model(parent, "Paving")
	local rng = Random.new(12)
	local tones = { hex("bfa478"), hex("b89c70"), hex("c6ac80") }
	for q = -5, 5 do
		for r = -8, 8 do
			local x, z = q * 3.9, (r + q / 2) * 4.5
			local a, bz = math.abs(x), math.abs(z)
			local inside = math.max(bz, a * 0.866 + bz * 0.5) < 18.5
			local dz = math.abs(z - 6)
			local onRosette = math.max(dz, a * 0.866 + dz * 0.5) < 14.6
			local onStairs = z < -9.6 and a < 13
			local onPath = a < 7.6 and z < 0
			if inside and not onRosette and not onStairs and not onPath then
				local tone = rng:NextInteger(1, 3)
				Hub.hexPrism(m, "Scale", center + Vector3.new(x, 0.06, z), 2, 0.3, tones[tone])
			end
		end
	end
end

-- Tortue-fontaine : la ville en miniature sur son dos, l'eau coule dans le canal de la rosace
local function turtleFountain(parent: Instance, foot: Vector3, middle: Vector3, side: number)
	local m = model(parent, "TurtleFountain")
	Hub.hexPrism(m, "Basin", foot + Vector3.new(0, 0.9, 0), 4, 1.3, C.stoneDark)
	Hub.hexPrism(m, "BasinWater", foot + Vector3.new(0, 1.1, 0), 3.6, 0.4, C.water)
	hexBorder(m, "BasinRim", foot + Vector3.new(0, 1.5, 0), 3.8, 0.7, 0.9, C.stone)
	-- Déversoir vers le canal
	local vertex = middle + Vector3.new(side * 13.3, 0, 0)
	local spout = CFrame.lookAt(foot, vertex)
	local reach = (vertex - foot).Magnitude
	local length = reach - 3.6
	local mid = -(3.6 + length / 2)
	part(m, "Spillway", Vector3.new(2.6, 0.8, length), spout * CFrame.new(0, -0.05, mid), C.stoneDark)
	part(m, "SpillWater", Vector3.new(1.7, 0.8, length + 1), spout * CFrame.new(0, 0.1, mid - 0.2), C.water)
	ghost(part(m, "SpillFall", Vector3.new(1.5, 1.35, 0.35), spout * CFrame.new(0, 0.94, -4.25), C.water))

	local s = 1.12
	local f = CFrame.lookAt(foot, Vector3.new(middle.X, foot.Y, middle.Z)) * CFrame.new(0, 0, 1)
	local function p(name: string, x: number, y: number, z: number, size: Vector3, color: Color3, rot: CFrame?): Part
		return part(m, name, size * s, f * CFrame.new(Vector3.new(x, y, z) * s) * (rot or CFrame.identity), color)
	end
	local function tier(name: string, y: number, apothem: number, height: number, color: Color3)
		hexBlock(m, name, f * CFrame.new(0, y * s, 0), apothem * s, height * s, color)
	end
	tier("Pedestal", 2, 1.7, 1.4, C.stoneDark)
	tier("Belly", 2.6, 2.3, 0.7, C.belly)
	tier("ShellSeam", 2.9, 2.75, 0.35, C.gold)
	tier("Shell", 3.8, 2.6, 0.95, C.shell)
	tier("Shell", 4.6, 2.1, 0.85, C.shellLight)
	tier("Meadow", 5, 1.75, 0.5, C.mossLight)
	-- Cerisier et maisonnette
	p("TinyTrunk", side * 0.6, 5.8, 0.4, Vector3.new(0.4, 1.8, 0.4), C.woodDark)
	ghost(p("TinyLeaves", side * 0.6, 7.1, 0.4, Vector3.new(2.3, 1, 2.1), hex("e58fb6")))
	ghost(p("TinyLeaves", side * 0.75, 7.9, 0.3, Vector3.new(1.5, 0.8, 1.5), hex("f2abc9")))
	p("TinyHouse", -side * 0.8, 5.45, -0.5, Vector3.new(1, 1, 1), CREAM)
	p("TinyRoof", -side * 0.8, 6.15, -0.5, Vector3.new(1.4, 0.45, 1.4), hex("2f6fd6"))
	p("TinyRoof", -side * 0.8, 6.5, -0.5, Vector3.new(0.8, 0.4, 0.8), hex("2f6fd6"))
	-- Cou, tête, nageoires
	p("Neck", 0, 3.3, -2.8, Vector3.new(1.1, 1.1, 1.6), C.skin, CFrame.Angles(math.rad(22), 0, 0))
	p("Head", 0, 4.2, -3.7, Vector3.new(1.9, 1.6, 1.9), C.skinLight)
	p("Brow", 0, 5.05, -3.75, Vector3.new(1.5, 0.25, 1.4), C.skin)
	p("Beak", 0, 3.8, -4.7, Vector3.new(1.5, 0.4, 0.3), C.skinDark)
	for _, eye in { -1, 1 } do
		p("Eye", eye * 0.96, 4.45, -4.1, Vector3.new(0.14, 0.75, 0.62), C.mouth)
		p("EyeGlint", eye * 1.05, 4.62, -4.22, Vector3.new(0.1, 0.24, 0.24), WHITE)
		p("Flipper", eye * 2.75, 2.2, -1.5, Vector3.new(2.2, 0.4, 1.3), C.skin, CFrame.Angles(0, eye * 0.45, eye * 0.2))
		p("Flipper", eye * 2.35, 2.1, 1.8, Vector3.new(1.5, 0.4, 1), C.skin, CFrame.Angles(0, -eye * 0.5, eye * 0.15))
	end
end

-- Griffe géante : le bras courbe d'un grappin, un cristal au bout, les planches du quai à son pied
local function harborClaw(parent: Instance, center: Vector3, side: number)
	local m = model(parent, "HarborClaw")
	local foot = center + Vector3.new(side * 14.2, 0, -17.2)
	hexBlock(m, "ClawBase", CFrame.new(foot + Vector3.new(0, 1.1, 0)), 2.5, 1.5, C.stoneDark)
	hexBlock(m, "ClawCollar", CFrame.new(foot + Vector3.new(0, 1.7, 0)), 2, 0.8, C.bronze)
	hexBlock(m, "ClawCollar", CFrame.new(foot + Vector3.new(0, 2.1, 0)), 1.7, 0.6, C.gold)
	local curve = smooth({
		Vector3.new(0, 1.8, 0),
		Vector3.new(1.9, 6.5, 0),
		Vector3.new(2.5, 11.5, 0),
		Vector3.new(1.5, 16.5, 0),
		Vector3.new(-0.9, 20, 0),
		Vector3.new(-3.2, 19.6, 0),
		Vector3.new(-4.2, 16.6, 0),
	}, 3)
	local count = #curve - 1
	local function at(i: number): Vector3
		return foot + Vector3.new(curve[i].X * side, curve[i].Y, 0)
	end
	for i = 1, count do
		local from, to = at(i), at(i + 1)
		local t = (i - 1) / (count - 1)
		local w = 2.5 - 1.75 * t
		local dir = (to - from).Unit
		local over = dir * 0.22
		local tip = i > count - 3
		Hub.beam(m, "Claw", from - over, to + over, w, w, if tip then CREAM else C.goldDark)
		-- Arête claire sur le dos de la griffe
		local out = dir:Cross(Vector3.zAxis) * -side
		if not tip then
			local lift = out * (w / 2)
			Hub.beam(m, "ClawRidge", from - over + lift, to + over + lift, w * 0.45, 0.5, C.gold)
		end
		-- Cordage enroulé
		if i == 7 or i == 9 or i == 11 then
			local c0 = from:Lerp(to, 0.5)
			Hub.beam(m, "ClawRope", c0 - dir * 0.35, c0 + dir * 0.35, w + 0.65, w + 0.65, C.rope)
		end
	end
	local hang = at(count + 1)
	ghost(part(m, "Chain", Vector3.new(0.22, 1.6, 0.22), CFrame.new(hang - Vector3.new(0, 0.6, 0)), C.bronze))
	local lantern = CFrame.new(hang - Vector3.new(0, 2.9, 0))
	ghost(part(m, "LanternCap", Vector3.new(2, 0.4, 2), lantern * CFrame.new(0, 1.6, 0), C.gold))
	ghost(part(m, "LanternFoot", Vector3.new(1.6, 0.35, 1.6), lantern * CFrame.new(0, -1.6, 0), C.gold))
	local crystal = model(m, "Crystal")
	local core = ghost(part(crystal, "Core", Vector3.new(0.95, 2.3, 0.95), lantern, C.heart, M.Neon))
	local cross = lantern * CFrame.Angles(0, math.rad(45), 0)
	ghost(part(crystal, "Core", Vector3.new(1.25, 1.3, 1.25), cross, C.heart, M.Neon))
	crystal.PrimaryPart = core
	Hub.light(core, hex("5fe0c8"), 24, 0.9)
	tag(crystal, "DecorSpin", { SpinSpeed = 40 })

	-- Planches en flèche vers le quai ; dans ce repère, le côté du quai est à -side
	local board: Ctx = {
		m = model(m, "QuaySign"),
		f = CFrame.new(center + Vector3.new(side * 15.8, 0, -13.7))
			* CFrame.Angles(0, side * math.rad(-14) + math.pi, 0),
	}
	for _, x in { -3, 3 } do
		b(board, "Post", x, -0.4, 0.55, 0.7, 9.6, 0.7, C.woodDark)
		b(board, "PostCap", x, 9.2, 0.55, 1, 0.4, 1, C.gold)
	end
	local quay = QUAYS[side]
	b(board, "TitleFrame", 0, 7, 0.05, 9, 2.1, 0.5, C.gold)
	sign(board, "Title", 0, 7.2, -0.15, 8.6, 1.7, quay.title, hex("23506b"), hex("ffd257"))
	for i, world in quay.worlds do
		local y, shift = 6.95 - i * 1.7, if i == 2 then 0.35 else -0.15
		local color = hex(world.color)
		sign(board, "WorldBoard", -side * shift, y, 0, 8, 1.5, world.name, color, CREAM)
		local edge = 1.5 / math.sqrt(2)
		part(
			board.m,
			"WorldArrow",
			Vector3.new(edge, edge, 0.5),
			board.f * CFrame.new(-side * (4 + shift), y + 0.75, 0) * CFrame.Angles(0, 0, math.rad(45)),
			color
		)
	end
end

-- Porte du port, dans le dos du joueur : double poutre relevée aux bouts, nom du jeu, grappin doré au sommet
local function harborGate(root: Instance, center: Vector3)
	local c: Ctx = { m = model(root, "HarborGate"), f = CFrame.new(center + Vector3.new(0, 0, 21.3)) }
	for _, side in { -1, 1 } do
		local x = side * 11.6
		hexBlock(c.m, "GateFoot", c.f * CFrame.new(x, 1.3, 0), 1.6, 1.7, C.stoneDark)
		hexBlock(c.m, "GateRing", c.f * CFrame.new(x, 1.7, 0), 1.3, 0.6, C.gold)
		b(c, "GatePost", x, 1.5, 0, 1.6, 12.6, 1.6, C.shell)
		for _, y in { 3.4, 9.4 } do
			b(c, "GateRope", x, y, 0, 1.95, 0.9, 1.95, C.rope)
		end
		-- Bouts relevés de la poutre haute
		local ends =
			{ Vector3.new(10, 14.6, 0), Vector3.new(14, 14.9, 0), Vector3.new(16.4, 16, 0), Vector3.new(17.6, 17.6, 0) }
		for i = 1, 3 do
			local from = c.f * Vector3.new(ends[i].X * side, ends[i].Y, 0)
			local to = c.f * Vector3.new(ends[i + 1].X * side, ends[i + 1].Y, 0)
			local over = (to - from).Unit * 0.25
			Hub.beam(c.m, "RoofEnd", from - over, to + over, 2.2 - i * 0.3, 1.3 - i * 0.2, C.gold)
		end
		ghost(b(c, "LampChain", side * 8.6, 10.3, 0, 0.2, 1.1, 0.2, C.bronze))
		ghost(b(c, "LampCap", side * 8.6, 10, 0, 1.7, 0.35, 1.7, C.goldDark))
		local lamp = ghost(b(c, "Lamp", side * 8.6, 8.4, 0, 1.2, 1.6, 1.2, C.lamp, M.Neon))
		Hub.light(lamp, hex("ffc56b"), 26, 1.1)
	end
	b(c, "GateBeam", 0, 11.2, 0, 26, 1, 1.3, C.shellDark)
	b(c, "GateRoof", 0, 14, 0, 21, 1.2, 2.3, C.gold)
	b(c, "GateRoofTop", 0, 15.2, 0, 17, 0.5, 1.6, C.shellDark)
	-- Fanions aux couleurs des mondes
	local order = { WORLDS.Volcano, WORLDS.Sky, WORLDS.Ice, WORLDS.Dimension, WORLDS.Forest, WORLDS.Desert }
	for i, world in order do
		local x = (i - 3.5) * 2.3
		ghost(b(c, "Pennant", x, 9.9, 0, 1.5, 1.35, 0.2, hex(world.color)))
		ghost(
			part(
				c.m,
				"PennantTip",
				Vector3.new(1.05, 1.05, 0.18),
				c.f * CFrame.new(x, 9.9, 0) * CFrame.Angles(0, 0, math.rad(45)),
				hex(world.color)
			)
		)
	end
	-- Grappin doré
	b(c, "CrestShaft", 0, 15.7, 0, 0.9, 5, 0.9, C.goldDark)
	b(c, "CrestRope", 0, 18.6, 0, 1.3, 1.1, 1.3, C.rope)
	part(
		c.m,
		"CrestRing",
		Vector3.new(1.7, 1.7, 0.6),
		c.f * CFrame.new(0, 21.3, 0) * CFrame.Angles(0, 0, math.rad(45)),
		C.gold
	)
	part(
		c.m,
		"CrestHole",
		Vector3.new(0.8, 0.8, 0.72),
		c.f * CFrame.new(0, 21.3, 0) * CFrame.Angles(0, 0, math.rad(45)),
		C.shellDark
	)
	for _, side in { -1, 1 } do
		local arm = smooth({
			Vector3.new(0, 16.4, 0),
			Vector3.new(side * 1.9, 16.5, 0),
			Vector3.new(side * 3.4, 17.8, 0),
			Vector3.new(side * 3.7, 19.8, 0),
		}, 2)
		for i = 1, #arm - 1 do
			local from, to = c.f * arm[i], c.f * arm[i + 1]
			local over = (to - from).Unit * 0.15
			Hub.beam(c.m, "CrestHook", from - over, to + over, 0.95 - i * 0.07, 0.95 - i * 0.07, C.gold)
		end
	end
	-- Enseigne des deux côtés, entre les poutres
	for _, face in { { 0, "HOOK HUNTERS", hex("ffd257") }, { math.pi, "SHELLPORT", WHITE } } do
		local at = c.f * CFrame.Angles(0, face[1] :: number, 0)
		part(c.m, "SignFrame", Vector3.new(18.6, 3.9, 0.5), at * CFrame.new(0, 12.95, -1.35), C.gold)
		Hub.sign(
			c.m,
			"GateSign",
			Vector3.new(18, 3.3, 0.5),
			at * CFrame.new(0, 12.95, -1.5),
			face[2] :: string,
			hex("23506b"),
			face[3] :: Color3
		)
	end
end

-- Deux bacs fleuris de chaque côté de la porte du port
local function flowerTubs(root: Instance, center: Vector3, side: number)
	local m = model(root, "FlowerTubs")
	local at = CFrame.new(center + Vector3.new(side * 15.4, 0, 13.4)) * CFrame.Angles(0, side * math.rad(60), 0)
	local c: Ctx = { m = m, f = at }
	for i, x in { -5, 5 } do
		hexBlock(m, "Tub", at * CFrame.new(x, 1.3, 0), 1.35, 1.7, C.shell)
		hexBlock(m, "TubRim", at * CFrame.new(x, 1.6, 0), 1.6, 0.4, C.gold)
		ghost(b(c, "TubLeaves", x, 1.5, 0, 2.3, 1.1, 2.1, hex("3f8f48")))
		ghost(b(c, "TubLeaves", x + 0.2, 2.6, 0.1, 1.5, 0.7, 1.4, hex("5cae58")))
		local bloom = if i == 1 then hex("f2abc9") else hex("ffd257")
		for _, spot in
			{
				Vector3.new(-0.9, 2.5, -0.6),
				Vector3.new(0.9, 2.45, -0.7),
				Vector3.new(0.3, 3.2, 0.1),
				Vector3.new(-0.7, 2.45, 0.8),
			}
		do
			ghost(b(c, "Flower", x + spot.X, spot.Y, spot.Z, 0.6, 0.55, 0.6, bloom))
		end
	end
end

function Town.buildSpawn(): string
	local root = Hub.section("Spawn")
	local center = Hub.hexAt(0, 2, Hub.LEVEL.mid + GROUND)
	local middle = center + Vector3.new(0, 0, 6)

	-- Point d'apparition invisible, au cœur de la rosace (petit : la caméra reste devant la porte du port)
	local pad = Instance.new("SpawnLocation")
	pad.Name = "HubSpawn"
	pad.Size = Vector3.new(6, 0.4, 6)
	pad.CFrame = CFrame.new(middle + Vector3.new(0, 0.6, 0))
	pad.Transparency = 1
	pad.Anchored = true
	pad.Neutral = true
	pad.Duration = 0
	pad.Parent = root

	rosette(root, middle)
	scalePaving(root, center)

	-- Allée jusqu'à l'escalier de la place
	local path: Ctx = { m = model(root, "Path"), f = CFrame.new(center) }
	for i = 0, 1 do
		b(path, "Slab", 0, -0.2, -7.8 - i * 2.7, 11, 0.34, 2.5, if i == 0 then hex("dcc9a0") else hex("cbb285"))
	end
	for _, side in { -1, 1 } do
		b(path, "PathEdge", side * 5.9, -0.2, -9.15, 0.6, 0.5, 5.2, C.gold)
		for i = 0, 1 do
			b(
				path,
				"Chevron",
				side * 1.15,
				-0.2,
				-7.7 - i * 2.4,
				3,
				0.42,
				0.8,
				C.rune,
				nil,
				CFrame.Angles(0, side * math.rad(-35), 0)
			)
		end
		turtleFountain(root, center + Vector3.new(side * 20.2, 0, 3), middle, side)
		harborClaw(root, center, side)
		flowerTubs(root, center, side)
	end
	harborGate(root, center)

	local guide = center + Vector3.new(7.2, 0, -10.6)
	npc(
		root,
		"Nino",
		"Harbor Guide",
		"Welcome to Shellport, hunter!",
		CFrame.lookAt(guide, Vector3.new(middle.X, guide.Y, middle.Z)),
		hex("2f8f8a"),
		hex("5a3a22"),
		C.gold
	)

	-- Pétales des cerisiers (coupés par QualityManager en effets réduits)
	local breeze =
		ghost(part(root, "Petals", Vector3.new(44, 1, 36), CFrame.new(center + Vector3.new(0, 24, 4)), CREAM))
	breeze.Transparency = 1
	local petals = Instance.new("ParticleEmitter")
	petals.Name = "Petals"
	petals.Color = ColorSequence.new(hex("f2abc9"))
	petals.Texture = "rbxasset://textures/whiteCircle.png"
	petals.LightInfluence = 1
	petals.Squash = NumberSequence.new(-0.8)
	petals.Size = NumberSequence.new(0.3)
	petals.Rate = 5
	petals.Lifetime = NumberRange.new(8, 11)
	petals.Speed = NumberRange.new(1.5, 2.5)
	petals.EmissionDirection = Enum.NormalId.Bottom
	petals.SpreadAngle = Vector2.new(35, 35)
	petals.Rotation = NumberRange.new(0, 360)
	petals.RotSpeed = NumberRange.new(-60, 60)
	petals.Parent = breeze
	return Hub.close(root)
end

-- Boutiques ---------------------------------------------------------------------------------------------------

type Look = { wall: Color3, trim: Color3, roof: Color3, title: string, signAt: Vector2? }

-- Pavillon ouvert : plancher, mur du fond, ailes, colonnes, linteau et enseigne. Le toit est propre à chaque boutique.
local function pavilion(c: Ctx, look: Look)
	b(c, "Floor", 0, 0, 10, 28, 0.4, 17, C.woodLight)
	b(c, "FloorEdge", 0, 0, 1.2, 28.6, 0.3, 0.8, look.trim)
	b(c, "BackWall", 0, 0.4, 18, 27, 11.2, 0.8, look.wall)
	for _, side in { -1, 1 } do
		b(c, "SideWall", side * 13.4, 0.4, 14.4, 0.8, 11.2, 6.4, look.wall)
		b(c, "SideTrim", side * 13.4, 0.4, 14.4, 1.1, 1.4, 6.8, look.trim)
		b(c, "Column", side * 13, 0.4, 2.6, 1.6, 11.2, 1.6, look.trim)
		b(c, "ColumnFoot", side * 13, 0.4, 2.6, 2.3, 1.2, 2.3, C.stoneDark)
	end
	b(c, "Lintel", 0, 9.6, 2.6, 24.4, 2, 1.2, look.trim)
	b(c, "Ceiling", 0, 11.6, 10, 29, 0.8, 18.4, look.trim:Lerp(Color3.new(), 0.25))
	local at = look.signAt or Vector2.new(8.85, 0.45) -- hauteur, profondeur
	sign(c, "Sign", 0, at.X, at.Y, 19, 3.4, look.title, look.trim:Lerp(Color3.new(), 0.45), WHITE)
	local lamp = b(c, "Lamp", 0, 10.6, 10, 2.4, 1, 2.4, C.lamp, M.Neon)
	light(lamp, hex("ffd9a0"), 28, 1.2)
end

local function counter(
	c: Ctx,
	shopId: string,
	wing: string?,
	x: number,
	z: number,
	w: number,
	color: Color3,
	top: Color3
)
	local p = b(c, `{shopId}{wing or ""}Counter`, x, 0.4, z, w, 2.7, 2, color)
	b(c, "CounterTop", x, 3.1, z, w + 0.5, 0.35, 2.5, top)
	tag(p, "ShopCounter", { ShopId = shopId, Wing = wing })
end

local function steppedRoof(c: Ctx, color: Color3, layers: number, y: number)
	for i = 0, layers - 1 do
		local shade = if i % 2 == 0 then color else color:Lerp(Color3.new(1, 1, 1), 0.1)
		b(c, "Roof", 0, y + i * 1.6, 10, 31 - i * 5.4, 1.6, 20.4 - i * 3.6, shade)
	end
end

local function emitter(name: string, parent: Instance): ParticleEmitter?
	local kit: any = ServerStorage:FindFirstChild("HubKit")
	local source = kit and kit:FindFirstChild(`Emit_{name}`)
	if source then
		local e = source:Clone()
		e.Parent = parent
		return e
	end
	return nil
end

local function displayed(c: Ctx, id: string, source: string, at: CFrame, scale: number, spin: number?)
	local kit: any = ServerStorage:FindFirstChild("HubKit")
	local clone = kit[source]:Clone() :: Model
	clone.Name = source
	local current = clone:GetAttribute("DisplayScale") :: number
	clone:ScaleTo(clone:GetScale() * scale / current)
	clone:PivotTo(c.f * at)
	clone.Parent = c.m
	tag(clone, "GrappleDisplay", { DisplayGrapple = id, DisplayScale = scale })
	if spin then
		tag(clone, "DecorSpin", { SpinSpeed = spin })
	else
		clone:SetAttribute("SpinSpeed", nil)
	end
end

local SHOPS: { { id: string, q: number, r: number, build: (Ctx) -> () } } = {}
local function shop(id: string, q: number, r: number, build: (Ctx) -> ())
	table.insert(SHOPS, { id = id, q = q, r = r, build = build })
end

-- Magasin de grappins : un grappin géant tourne sur le toit
shop("Hall_GrappleStore", 1, 1, function(c)
	pavilion(c, { wall = hex("3f6fb8"), trim = hex("8a4f26"), roof = hex("2b4f96"), title = "GRAPPLES" })
	steppedRoof(c, hex("2b4f96"), 3, 12.4)
	cyl(c, "GiantStand", 0, 17.2, 10, 8, 1.6, C.goldDark)
	displayed(c, "Starter", "Giant", CFrame.new(0, 19.6, 10), 4.6, 30)
	counter(c, "GrappleStore", nil, 0, 11.5, 9, C.woodDark, C.gold)
	npc(
		c.m,
		"Corda",
		"Grapple Merchant",
		"Come see my grapples!",
		c.f * CFrame.new(0, 0.4, 14.6),
		hex("2f6fd6"),
		hex("8a4a20"),
		hex("8a6038")
	)
	local ids = { "Vine", "Amber", "Frost", "Ember", "Astral", "Destiny" }
	for i, id in ids do
		local side = if i <= 3 then -1 else 1
		local k = (i - 1) % 3
		local x, z = side * (11.4 - k * 0.3), 5 + k * 3.6
		cyl(c, "Stand", x, 0.4, z, 2.4, 1.6, C.stoneDark)
		cyl(c, "StandTop", x, 2, z, 2.7, 0.3, C.gold)
		displayed(c, id, `Grapple_{id}`, CFrame.new(x, 2.5, z) * CFrame.Angles(0, math.rad(90), 0), 1.4)
	end
	local anchor = ghost(b(c, "EquippedShowcase", 0, 13.4, -0.4, 0.4, 0.4, 0.4, WHITE))
	anchor.Transparency = 1
	anchor.CFrame = c.f * CFrame.new(6.6, 4, 11.5)
	tag(anchor, "EquippedGrappleShowcase", { Scale = 1.1, SpinSpeed = 15 })
end)

-- Atelier : forge, enclume, presse
shop("Hall_Upgrades", 2, 0, function(c)
	pavilion(c, { wall = hex("8c4a3a"), trim = hex("3f3a40"), roof = hex("a5452e"), title = "WORKSHOP" })
	steppedRoof(c, hex("a5452e"), 3, 12.4)
	b(c, "Chimney", 9, 12.4, 14, 4.6, 14, 4.6, hex("6a3a30"))
	b(c, "ChimneyTop", 9, 26.4, 14, 5.6, 1.4, 5.6, hex("3f3a40"))
	local ember = b(c, "ChimneyGlow", 9, 27.4, 14, 3.4, 0.6, 3.4, hex("e0641a"), M.Neon)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(hex("cfc4bd"))
	smoke.Transparency = NumberSequence.new(0.6, 1)
	smoke.Size = NumberSequence.new(3, 9)
	smoke.Lifetime = NumberRange.new(4, 5)
	smoke.Speed = NumberRange.new(5, 7)
	smoke.Rate = 4
	smoke.Parent = ember
	-- Forge
	b(c, "Forge", 9, 0.4, 14.8, 7, 5, 5, hex("5a4a48"))
	light(b(c, "ForgeFire", 9, 1.6, 12.2, 4.4, 2.4, 0.4, hex("e0641a"), M.Neon), hex("ff9a4a"), 18, 1.6)
	counter(c, "Upgrades", nil, -1, 11.5, 9, hex("4a3a34"), hex("6a6a74"))
	npc(
		c.m,
		"Master Bolt",
		"Blacksmith",
		"Does your grapple need a tune-up?",
		c.f * CFrame.new(-1, 0.4, 14.6),
		hex("a5452e"),
		hex("3a2a22"),
		nil
	)
	-- Enclume : le grappin équipé y est posé
	b(c, "AnvilBase", 7.5, 0.4, 6, 2.4, 1.6, 2, hex("4a4650"))
	b(c, "AnvilTop", 7.5, 2, 6, 4, 1.1, 2.4, hex("6a6672"))
	local anvil = ghost(b(c, "AnvilShowcase", 7.5, 3.5, 6, 0.3, 0.3, 0.3, WHITE))
	anvil.Transparency = 1
	tag(anvil, "EquippedGrappleShowcase", { Scale = 1, SpinSpeed = 0 })
	local spark = ghost(b(c, "UpgradeSparkPoint", 7.5, 3.3, 6, 2, 0.2, 1.2, WHITE))
	spark.Transparency = 1
	emitter("UpgradeSparkPoint", spark)
	tag(spark, "UpgradeSparkPoint")
	-- Presse
	b(c, "PressBase", -9.4, 0.4, 12, 5, 1.6, 4, hex("4a4650"))
	emitter("PressCore", b(c, "PressCore", -9.4, 2, 12, 2.6, 0.5, 2, hex("d8701a"), M.Neon))
	for _, side in { -1, 1 } do
		b(c, "PressArm", -9.4 + side * 2.1, 2, 12, 0.8, 6.4, 1.6, hex("6a6672"))
	end
	b(c, "PressHead", -9.4, 8.4, 12, 5.6, 1.2, 2.6, hex("4a4650"))
	local piston = sub(c, "PressPiston")
	local ram = b(piston, "PressRam", -9.4, 5.2, 12, 3, 2.6, 1.5, hex("8a8692"));
	(piston.m :: Model).WorldPivot = ram.CFrame
	tag(piston.m, "DecorPiston", { Stroke = 2.4, Period = 3.2, FlashTarget = "PressCore" })
end)

-- Invocation : temple rond à ciel ouvert, grand œuf et cercle de runes
shop("Hall_Summoning", 2, -2, function(c)
	local violet, deep = hex("6d4bc0"), hex("3f2c7a")
	cyl(c, "Platform", 0, 0, 7, 32, 0.4, hex("8d7bb8"))
	cyl(c, "PlatformInner", 0, 0.1, 7, 27, 0.4, hex("a594cc"))
	local rune = cyl(c, "RuneRing", 0, 0.16, 7, 17, 0.42, violet, M.Neon)
	tag(rune, "SummonCircle", { Radius = 11 })
	cyl(c, "RuneInner", 0, 0.22, 7, 15.4, 0.42, hex("a594cc"))
	cyl(c, "Dais", 0, 0.5, 7, 9, 1, deep)
	cyl(c, "DaisTop", 0, 1.5, 7, 7.6, 0.4, C.gold)
	local holder = ghost(b(c, "SummonParticles", 0, 0.8, 7, 12, 0.2, 12, violet))
	holder.Transparency = 1
	local sparkles = emitter("SummonParticles", holder)
	if sparkles then
		sparkles.Enabled = false
	end
	-- L'œuf
	local egg = sub(c, "GiantEgg")
	for i, ring in { { 4.4, 1.4 }, { 6, 1.6 }, { 6.8, 2 }, { 6.2, 1.8 }, { 4.8, 1.5 }, { 2.8, 1.2 } } do
		local y = ({ 3.4, 4.8, 6.4, 8.4, 10.2, 11.7 })[i]
		local color = if i % 2 == 0 then hex("8f6be0") else hex("e6d8ff")
		ghost(b(egg, "EggLayer", 0, y, 7, ring[1], ring[2], ring[1], color))
	end
	(egg.m :: Model).WorldPivot = c.f * CFrame.new(0, 7, 7)
	tag(egg.m, "DecorSpin", { SpinSpeed = 22, BobHeight = 0.5, BobSpeed = 0.2 })
	-- Colonnes et couronne
	for i = 0, 5 do
		local a = math.rad(180 + (i - 2.5) * 38)
		local x, z = math.sin(a) * 14, 7 - math.cos(a) * 14
		cyl(c, "Pillar", x, 0.4, z, 2.2, 13 + (i % 2) * 3, hex("d8ccee"))
		cyl(c, "PillarCap", x, 13.4 + (i % 2) * 3, z, 3, 1, C.goldDark)
		local gem = ghost(
			b(
				c,
				"PillarGem",
				x,
				15.4 + (i % 2) * 3,
				z,
				1.8,
				1.8,
				1.8,
				violet,
				M.Neon,
				CFrame.Angles(math.rad(45), 0, math.rad(35))
			)
		)
		if i % 3 == 1 then
			light(gem, hex("b89cff"), 24, 1.3)
		end
	end
	local crown = sub(c, "CrystalRing")
	for i = 0, 9 do
		local a = math.rad(i * 36)
		ghost(
			b(
				crown,
				"CrystalShard",
				math.sin(a) * 7,
				19,
				7 - math.cos(a) * 7,
				1.1,
				3.4,
				1.1,
				if i % 2 == 0 then violet else C.gold,
				M.Neon,
				CFrame.Angles(0, -a, math.rad(20))
			)
		)
	end
	(crown.m :: Model).WorldPivot = c.f * CFrame.new(0, 20, 7)
	tag(crown.m, "DecorSpin", { SpinSpeed = -18, BobHeight = 0.8, BobSpeed = 0.12, SpinDistance = 260 })
	counter(c, "Summoning", "Free", -10.4, 7, 5, deep, C.gold)
	counter(c, "Summoning", "Premium", 10.4, 7, 5, C.goldDark, violet)
	npc(
		c.m,
		"Sage Lumen",
		"Summons",
		"The eggs are waiting for you, hunter!",
		c.f * CFrame.new(-10.4, 0.5, 10),
		violet,
		hex("e8e8f0"),
		deep
	)
	npc(
		c.m,
		"Astra",
		"Star Shop",
		"Fancy a star summon?",
		c.f * CFrame.new(10.4, 0.5, 10),
		hex("d8a02c"),
		hex("5a3a80"),
		nil
	)
	sign(c, "Sign", 0, 1.7, 1.9, 11, 2.2, "SUMMON", deep, WHITE)
end)

-- Boutique cosmétique : toile rose, gemme géante, cabine d'essayage
shop("Hall_Cosmetics", 1, -2, function(c)
	local pink, teal = hex("e0669e"), hex("2fa8a8")
	pavilion(
		c,
		{ wall = hex("f0a8c8"), trim = teal, roof = pink, title = "COSMETICS", signAt = Vector2.new(12.6, -0.8) }
	)
	for i = 0, 9 do
		b(
			c,
			"Awning",
			-13.5 + i * 3,
			11.2,
			-0.2,
			3,
			0.7,
			5,
			if i % 2 == 0 then pink else WHITE,
			nil,
			CFrame.Angles(math.rad(-16), 0, 0)
		)
	end
	steppedRoof(c, pink, 2, 12.4)
	local gem = sub(c, "GiantGem")
	for _, g in { { 0, 5.4, 1.6 }, { 1.6, 7.4, 1.6 }, { 3.2, 5.6, 1.4 }, { 4.6, 3.4, 1.2 } } do
		ghost(
			b(gem, "GemLayer", 0, 17.4 + g[1], 10, g[2], g[3], g[2], if g[2] > 6 then hex("c23f86") else pink, M.Neon)
		)
	end
	(gem.m :: Model).WorldPivot = c.f * CFrame.new(0, 20, 10)
	tag(gem.m, "DecorSpin", { SpinSpeed = 25, BobHeight = 0.6, BobSpeed = 0.3 })
	counter(c, "Cosmetics", nil, 2, 12, 8, teal, WHITE)
	npc(
		c.m,
		"Glitter",
		"Rope Stylist",
		"Want to try on a style?",
		c.f * CFrame.new(2, 0.4, 15),
		pink,
		hex("f0d060"),
		nil
	)
	-- Cabine d'essayage : même contrat que StylePreview (PreviewHook = point haut de la corde)
	local cabin = sub(c, "StylePreview")
	cyl(cabin, "PreviewStand", -8.5, 0.4, 9, 3.4, 0.6, C.gold)
	cyl(cabin, "PreviewGlow", -8.5, 1, 9, 2.8, 0.12, pink, M.Neon)
	b(cabin, "PreviewHook", -8.5, 8, 9, 0.6, 0.3, 0.6, C.gold)
	local point = ghost(b(cabin, "PreviewPoint", -8.5, 3, 9, 0.4, 0.4, 0.4, WHITE))
	point.Transparency = 1
	tag(point, "StylePreview", { RopeTop = "PreviewHook", Scale = 1.6 })
	for i, color in { hex("f5ad24"), hex("8f5fd0"), hex("2f8fd0"), hex("4fae5a"), hex("d8483a") } do
		cyl(c, "RopeSpool", 9 + ((i - 1) % 2) * 2.6, 0.4 + math.floor((i - 1) / 2) * 1.7, 15.6, 2.2, 1.5, color)
	end
	local bulbs = sub(c, "Marquee")
	for i = 0, 15 do
		local bulb = b(bulbs, "MarqueeBulb", -9 + i * 1.2, 12.5, 1.2, 0.5, 0.5, 0.5, hex("f0b040"), M.Neon)
		bulb:SetAttribute("Order", i)
	end
	tag(bulbs.m, "MarqueeLights", { Speed = 7 })
end)

-- Bureau des missions : relais de chasse, grand parchemin
shop("Hall_Missions", -1, 2, function(c)
	pavilion(c, { wall = hex("a9764a"), trim = hex("3f7a48"), roof = hex("2f6a3c"), title = "MISSIONS" })
	steppedRoof(c, hex("2f6a3c"), 4, 12.4)
	-- Cible géante plantée d'un grappin
	local target = c.f * CFrame.new(0, 20.4, 0.6) * CFrame.Angles(math.rad(90), 0, 0)
	for i, ring in { { 11, "d8483a" }, { 8.4, "fff4d8" }, { 5.6, "d8483a" }, { 2.8, "f5ad24" } } do
		cylinder(c.m, "Target", ring[1], 0.8, target * CFrame.new(0, -i * 0.16, 0), hex(ring[2] :: string))
	end
	b(c, "TargetPost", 0, 14, 2, 1.6, 8, 1.6, C.woodDark)
	for _, x in { -8.4, 0, 8.4 } do
		b(c, "Parchment", x, 4, 17.4, 6, 5.6, 0.3, hex("f0dfb0"))
		for i = 0, 2 do
			b(c, "ParchmentLine", x, 5 + i * 1.3, 17.2, 4.4, 0.4, 0.2, hex("8a6a48"))
		end
		b(c, "Seal", x + 2, 4.3, 17.05, 1, 1, 0.4, hex("d8483a"))
	end
	counter(c, "Missions", nil, 0, 11.5, 10, C.woodDark, hex("3f7a48"))
	npc(
		c.m,
		"Captain Bramble",
		"Daily Missions",
		"Three missions await you every day!",
		c.f * CFrame.new(0, 0.4, 14.4),
		hex("3f7a48"),
		hex("c06a30"),
		hex("2f4a34")
	)
	crate(c, -10, 0.4, 7, 2.2, 0.3)
	crate(c, -10.6, 0.4, 10, 1.8, 0)
	barrel({ m = c.m, f = c.f * CFrame.new(0, 0.4, 0) }, 10.4, 7)
	barrel({ m = c.m, f = c.f * CFrame.new(0, 0.4, 0) }, 10.8, 9.6)
end)

-- Archives du bestiaire : un livre ouvert en guise de toit
shop("Hall_Bestiary", -2, 2, function(c)
	pavilion(c, { wall = hex("4f7f7a"), trim = hex("5f3f2a"), roof = hex("8a2f3a"), title = "BESTIARY" })
	for _, side in { -1, 1 } do
		local tilt = CFrame.Angles(0, 0, side * math.rad(20))
		b(c, "BookCover", side * 8, 14.4, 10, 17, 1, 21, hex("8a2f3a"), nil, tilt)
		b(c, "BookPages", side * 7.6, 15.5, 10, 15.6, 1.3, 19, hex("f3e6c4"), nil, tilt)
		for i = 0, 4 do
			b(c, "BookLine", side * 7.4, 16.9, 4 + i * 3, 11, 0.16, 0.9, hex("8a7a60"), nil, tilt)
		end
		b(c, "BookPillar", side * 13, 12.4, 10, 1.4, 3.4, 12, hex("5f3f2a"))
	end
	b(c, "BookSpine", 0, 12.4, 10, 3, 1.4, 21.4, C.goldDark)
	-- Étagères
	for _, x in { -8.6, 8.6 } do
		b(c, "Shelf", x, 0.4, 16.8, 8, 8, 1.5, C.woodDark)
		for row = 0, 2 do
			for i = 0, 5 do
				b(
					c,
					"Book",
					x - 3.1 + i * 1.24,
					1.2 + row * 2.5,
					15.95,
					0.9,
					1.6 + ((i + row) % 3) * 0.2,
					0.7,
					({ hex("d8483a"), hex("2f8fd0"), hex("e2a838"), hex("4fae5a"), hex("8f5fd0") })[(i * 2 + row) % 5 + 1]
				)
			end
		end
	end
	counter(c, "Bestiary", nil, 0, 11.5, 8, C.woodDark, hex("8a2f3a"))
	npc(
		c.m,
		"Archivist Quill",
		"Bestiary Keeper",
		"Every monster has a story.",
		c.f * CFrame.new(0, 0.4, 14.4),
		hex("5a4a8a"),
		hex("d8d8e0"),
		nil
	)
	b(c, "Globe", -9.6, 0.4, 7, 1.2, 2, 1.2, C.woodDark)
	local globe = b(c, "GlobeBall", -9.6, 2.4, 7, 2.8, 2.8, 2.8, hex("2f8fa8"))
	globe.Shape = Enum.PartType.Ball
end)

-- Boutique (Étoiles) : à la place du Pavillon des événements depuis le 26/12/2026. Le monstre exclusif est exposé au
-- centre, trois skins de grappin à droite. Les modèles sont posés par le client (tag ModelShowcase, HubDecorController).
local STAR_ROWS = {
	"....#....",
	"...###...",
	"...###...",
	"#########",
	".#######.",
	"..#####..",
	"..#####..",
	".###.###.",
	".#.....#.",
}

-- Étoile en blocs, debout, centrée en (x, y, z) ; `unit` = côté d'un bloc. Tourne sur elle-même si `spin`.
local function blockStar(c: Ctx, name: string, x: number, y: number, z: number, unit: number, spin: number?)
	local star = sub(c, name)
	for row, line in STAR_ROWS do
		local col = 1
		while col <= #line do
			if line:sub(col, col) == "#" then
				local first = col
				while line:sub(col + 1, col + 1) == "#" do
					col += 1
				end
				local w = col - first + 1
				local tone = if row <= 4 then hex("ffd84a") else hex("f2b52e")
				ghost(
					b(
						star,
						"StarRow",
						x + ((first + col) / 2 - 5) * unit,
						y + (4.5 - row) * unit,
						z,
						w * unit,
						unit,
						unit * 1.8,
						tone
					)
				)
			end
			col += 1
		end
	end
	(star.m :: Model).WorldPivot = c.f * CFrame.new(x, y, z)
	if spin then
		tag(star.m, "DecorSpin", { SpinSpeed = spin })
	end
end

-- Point où le client pose un modèle publié par le serveur (dossier, nom, hauteur voulue en studs)
local function showcase(c: Ctx, x: number, y: number, z: number, attributes: { [string]: any })
	local anchor = ghost(b(c, "ModelShowcase", x, y, z, 0.4, 0.4, 0.4, WHITE))
	anchor.Transparency = 1
	anchor.CFrame = c.f * CFrame.new(x, y, z)
	tag(anchor, "ModelShowcase", attributes)
end

-- Podium du monstre du calendrier de connexion (Chrono-Kraken), sur le parvis de la Boutique, à gauche en arrivant.
-- Posé en biais, face à l'escalier ; son invite ouvre la fenêtre Quêtes, onglet Connexion.
local function dailyPodium(c: Ctx)
	local teal, dark = hex("2f9c92"), hex("16403f")
	local p: Ctx = {
		m = model(c.m, "DailyPodium"),
		f = c.f * CFrame.new(14, 0, -5.6) * CFrame.Angles(0, math.rad(30), 0),
	}
	cyl(p, "PodiumBase", 0, 0, 0, 8.6, 0.7, dark)
	cyl(p, "PodiumGlow", 0, 0.7, 0, 7, 0.2, hex("3fd8e8"), M.Neon)
	cyl(p, "PodiumTop", 0, 0.9, 0, 6.6, 0.3, C.gold)
	-- Douze heures autour du socle
	for i = 0, 11 do
		local turn = CFrame.Angles(0, math.rad(i * 30), 0)
		local long = if i % 3 == 0 then 0.55 else 0.35
		b({ m = p.m, f = p.f * turn }, "Hour", 0, 0.7, 3.9, 0.3, 0.14, long, C.gold)
	end
	showcase(p, 0, 1.2, 0, {
		PreviewFolder = "MonsterPreviews",
		PreviewModel = "DailyChampion",
		PreviewHeight = 6.4,
		SpinSpeed = 0, -- toujours de face : son cadran
		BobHeight = 0,
	})
	b(p, "DeskFoot", 0, 0, -4.6, 4, 0.9, 0.7, dark)
	local desk = { m = p.m, f = p.f * CFrame.new(0, 0, -5) * CFrame.Angles(math.rad(20), 0, 0) }
	b(desk, "DeskFrame", 0, 0.7, 0.3, 7, 2.25, 0.3, C.goldDark)
	sign(desk, "MonsterName", 0, 1.85, 0, 6.6, 0.9, "CHRONO-KRAKEN", dark, hex("ffd84a"))
	local reward = sign(desk, "MonsterReward", 0, 0.85, 0, 6.6, 0.9, ":gift: FREE · DAY 7 LOGIN REWARD", teal, WHITE)
	local label = reward:FindFirstChildWhichIsA("TextLabel", true)
	if label then
		tag(label, "IconText")
	end
	local touch = ghost(b(p, "DailyMonsterCounter", 0, 2.2, -4.6, 1, 1, 1, WHITE))
	touch.Transparency = 1
	tag(touch, "ShopCounter", { ShopId = "Missions", Wing = "Login" })
end

shop("Hall_Shop", -2, 0, function(c)
	dailyPodium(c)
	local violet = hex("7a3fd0")
	pavilion(c, { wall = hex("4a3490"), trim = hex("5a34a8"), roof = violet, title = "SHOP" })
	steppedRoof(c, violet, 3, 12.4)
	cyl(c, "GiantStand", 0, 17.2, 10, 7, 1, C.goldDark)
	blockStar(c, "GiantStar", 0, 23.2, 10, 1.1, 30)
	local launcher = ghost(b(c, "FireworkLauncher", 0, 30, 10, 1, 1, 1, WHITE))
	launcher.Transparency = 1
	tag(launcher, "FireworkLauncher", { Interval = 30, Height = 18 })
	-- Comptoir et marchande, à gauche
	counter(c, "Shop", nil, 9.4, 11, 5, violet, C.gold)
	npc(
		c.m,
		"Stella",
		"Shopkeeper",
		"Come and see our exclusive monsters!",
		c.f * CFrame.new(9.4, 0.4, 14.2),
		hex("8f5fd0"),
		hex("e0669e"),
		C.gold
	)
	-- Podium du monstre exclusif : nom et prix sur le pupitre (prix écrit par le client, offre comprise)
	local podium = sub(c, "ExclusivePodium")
	cyl(podium, "PodiumBase", 0, 0.4, 11, 9, 0.7, hex("2f2060"))
	cyl(podium, "PodiumGlow", 0, 1.1, 11, 8.2, 0.2, hex("a070ff"), M.Neon)
	cyl(podium, "PodiumTop", 0, 1.3, 11, 7.8, 0.3, C.gold)
	showcase(podium, 0, 1.6, 11, {
		PreviewFolder = "MonsterPreviews",
		PreviewModel = "AstralNexus", -- remplacé par le client : monstre en offre (PriceSign)
		PreviewHeight = 7.6,
		SpinSpeed = 0, -- toujours de face : ailes déployées, il est plus large que profond
		BobHeight = 0.2,
		BobSpeed = 0.2,
		PriceSign = "MonsterPrice",
	})
	local desk = { m = podium.m, f = c.f * CFrame.new(0, 0.4, 5.9) * CFrame.Angles(math.rad(20), 0, 0) }
	b(podium, "DeskFoot", 0, 0.4, 6.4, 5, 1, 0.8, hex("2f2060"))
	b(desk, "DeskFrame", 0, 0.7, 0.3, 8.4, 2.45, 0.3, C.goldDark)
	sign(desk, "MonsterName", 0, 1.95, 0, 8, 1, "ASTRAL-NEXUS", hex("2f2060"), hex("ffd84a"))
	local price = sign(desk, "MonsterPrice", 0, 0.9, 0, 8, 1, "EXCLUSIVE", hex("5a34a8"), WHITE)
	local label = price:FindFirstChildWhichIsA("TextLabel", true)
	if label then
		tag(label, "IconText")
	end
	local touch = ghost(b(podium, "ShopMonsterCounter", 0, 2.6, 6.6, 1, 1, 1, WHITE))
	touch.Transparency = 1
	tag(touch, "ShopCounter", { ShopId = "Shop", Wing = "Monster" })
	light(b(podium, "PodiumLamp", 0, 0.5, 6.9, 1, 0.4, 0.4, hex("c8a0ff"), M.Neon), hex("c8a0ff"), 14, 1.4)
	-- Trois skins de grappin, en escalier du plus bas au plus haut
	for i, id in { "Kraken", "Dragonet", "CosmicYoyo" } do
		local x, z, h = -11.1, 5.8 + (i - 1) * 4, 1 + (i - 1) * 1.1
		cyl(c, "SkinStand", x, 0.4, z, 2.7, h, hex("2f2060"))
		cyl(c, "SkinStandTop", x, 0.4 + h, z, 3, 0.3, C.gold)
		showcase(c, x, 0.9 + h, z, {
			PreviewFolder = "GrapplePreviews",
			PreviewModel = `Skin_{id}`,
			PreviewHeight = 4.3,
			SpinSpeed = 28,
			BobHeight = 0.15,
			BobSpeed = 0.3,
		})
	end
	local bulbs = sub(c, "Marquee")
	for i = 0, 17 do
		local bulb = b(bulbs, "MarqueeBulb", -10.2 + i * 1.2, 12.5, 0.4, 0.5, 0.5, 0.5, hex("f0b040"), M.Neon)
		bulb:SetAttribute("Order", i)
	end
	tag(bulbs.m, "MarqueeLights", { Speed = 8 })
end)

-- Aile « Endless » du monument des Classements : meilleurs niveaux du mode Infini, à droite du mur, tournée vers le podium
local function endlessWing(c: Ctx)
	local angle = math.rad(40)
	local x, z = -(18.6 + 5.4 * math.cos(angle)), 14.6 - 5.4 * math.sin(angle)
	local g: Ctx = { m = model(c.m, "EndlessWing"), f = c.f * CFrame.new(x, 0, z) * CFrame.Angles(0, -angle, 0) }
	local violet = hex("3a2470")
	b(g, "WingFoot", 0, -0.3, 0.6, 10.8, 1.4, 2.4, hex("3f3a40"))
	b(g, "WingWall", 0, 1.1, 0.8, 10.2, 14, 1.2, violet)
	b(g, "WingCap", 0, 15.1, 0.8, 11.2, 1, 2, C.gold)
	b(g, "WingFrame", 0, 5, -0.05, 9.5, 9.6, 0.5, C.goldDark)
	b(g, "WingGlow", 0, 3.2, 0.1, 8.8, 0.5, 0.4, hex("a45cff"), M.Neon)
	local panel = b(g, "Panel_endless", 0, 5.4, -0.35, 8.8, 8.8, 0.3, hex("1c2546"))
	local gui = (ServerStorage :: any).HubKit.Board_streak:Clone()
	gui.Face = Enum.NormalId.Front
	gui.Name = "SurfaceGui"
	gui.Heading.Text = ":infinity: Endless Level"
	gui.Parent = panel
	tag(panel, "LeaderboardPanel", { Stat = "endless" })
end

-- Classements : mur des trophées et podium
shop("Monument_Leaderboards", -1, -1, function(c)
	local navy = hex("2c3a6a")
	cyl(c, "Plinth", 0, 0, 9, 32, 0.4, hex("a88a5c"))
	b(c, "Wall", 0, 0.4, 15.4, 32, 15, 1.6, navy)
	b(c, "WallCap", 0, 15.4, 15.4, 33.4, 1.4, 2.8, C.gold)
	for _, x in { -15.6, 15.6 } do
		b(c, "WallPillar", x, 0.4, 15.4, 2.4, 17, 2.6, C.goldDark)
	end
	local kit: any = ServerStorage:FindFirstChild("HubKit")
	for i, stat in { "coins", "captures", "streak" } do
		local x = (i - 2) * -9.9
		b(c, "PanelFrame", x, 5, 14.5, 9.5, 9.6, 0.5, C.goldDark)
		local panel = b(c, `Panel_{stat}`, x, 5.4, 14.2, 8.8, 8.8, 0.3, hex("1c2546"))
		local gui = kit[`Board_{stat}`]:Clone()
		gui.Face = Enum.NormalId.Front
		gui.Name = "SurfaceGui"
		gui.Parent = panel
		tag(panel, "LeaderboardPanel", { Stat = stat })
	end
	sign(c, "Sign", 0, 16.9, 15, 22, 4, ":trophy: WORLD TOP HUNTERS", navy, hex("ffd98a"))
	endlessWing(c)
	-- Podium
	for i, step in { { 0, 2.4, "f5ad24" }, { -4.4, 1.7, "c0c8d0" }, { 4.4, 1.1, "c07a40" } } do
		local x, h = step[1] :: number, step[2] :: number
		local block = b(c, "PodiumStep", x, 0.4, 6.4, 4.2, h, 4, hex(step[3] :: string))
		Hub.sign(
			c.m,
			"PodiumNumber",
			Vector3.new(1.6, 1, 0.2),
			block.CFrame * CFrame.new(0, 0, -2.08),
			tostring(i),
			hex(step[3] :: string),
			hex("3a2a20")
		)
	end
	-- Coupe
	cyl(c, "CupFoot", 0, 2.8, 6.4, 2, 0.6, C.goldDark)
	cyl(c, "CupStem", 0, 3.4, 6.4, 0.8, 1.6, C.gold)
	local cup = cyl(c, "Cup", 0, 5, 6.4, 3, 2.8, C.gold)
	light(cup, hex("ffd070"), 18, 1)
	tag(cup, "DecorPulseLight", { MinBrightness = 0.3, MaxBrightness = 2.2, Period = 2.4 })
	local zone = ghost(b(c, "ConfettiZone", 0, 1, 6, 13.4, 6, 5, WHITE))
	zone.Transparency = 1
	zone.CanQuery = false
	emitter("ConfettiZone", zone)
	tag(zone, "ConfettiZone", { Burst = 60 })
end)

-- Habillage extérieur des boutiques : l'arrière et les côtés se voient depuis les hameaux et les quais.
-- Rangé à part (« Facade ») : dressShops peut le refaire sans reconstruire les boutiques.
local FACADES: { [string]: { trim: string, cloth: string, plant: string } } = {
	Hall_GrappleStore = { trim = "8a4f26", cloth = "e2a838", plant = "e8b23c" },
	Hall_Upgrades = { trim = "4a3a3a", cloth = "e0641a", plant = "d8583f" },
	Hall_Cosmetics = { trim = "2f9c92", cloth = "e58fb6", plant = "e58fb6" },
	Hall_Missions = { trim = "2f5a3a", cloth = "d9c39a", plant = "e8b23c" },
	Hall_Bestiary = { trim = "4a3226", cloth = "8f3a4a", plant = "8f5fd0" },
	Hall_Shop = { trim = "5a34a8", cloth = "7a3fd0", plant = "e58fb6" },
}

local function facade(c: Ctx, look: { trim: string, cloth: string, plant: string })
	local trim = hex(look.trim)
	b(c, "BackPlinth", 0, 0, 18.75, 28.2, 1.8, 0.9, C.stoneDark)
	b(c, "BackBeam", 0, 10.2, 18.7, 28, 1.2, 0.8, trim)
	for _, x in { -13.2, -4.6, 4.6, 13.2 } do
		b(c, "BackPost", x, 1.8, 18.7, 1.1, 8.4, 0.75, trim)
	end
	for _, x in { -8.9, 8.9 } do
		b(c, "WindowFrame", x, 4, 18.65, 4.4, 4.6, 0.6, WHITE)
		b(c, "Window", x, 4.4, 18.8, 3.6, 3.8, 0.5, hex("9a6222"), M.Neon)
		for _, side in { -1, 1 } do
			b(c, "Shutter", x + side * 2.95, 4, 18.7, 1.4, 4.6, 0.5, trim)
		end
		b(c, "FlowerBox", x, 3, 19.4, 4.6, 0.9, 1.2, C.woodDark)
		ghost(b(c, "Leaves", x, 3.8, 19.4, 4.3, 0.6, 1, hex("4f9a48")))
		for k = -1, 1 do
			ghost(b(c, "Flower", x + k * 1.3, 4.2, 19.5, 0.7, 0.7, 0.7, hex(look.plant)))
		end
	end
	-- Bannière à l'emblème du grappin, entre les fenêtres
	b(c, "Banner", 0, 3.4, 18.75, 5, 6.8, 0.3, hex(look.cloth))
	b(c, "BannerRod", 0, 10, 19.3, 6, 0.5, 0.5, C.goldDark)
	b(c, "HookStem", 0, 5, 19, 0.7, 4, 0.3, CREAM)
	b(c, "HookEye", 0, 8.7, 19, 1.5, 0.8, 0.32, CREAM)
	b(c, "HookBar", 0, 5.2, 19, 2.8, 0.7, 0.28, CREAM)
	for _, side in { -1, 1 } do
		b(c, "HookTip", side * 1.4, 5.2, 19, 0.7, 1.6, 0.32, CREAM)
	end
	-- Devant : pots fleuris et lanternes suspendues
	for _, side in { -1, 1 } do
		hexBlock(c.m, "Pot", c.f * CFrame.new(side * 15.8, 1.5, 3.4), 1, 1.5, C.shellLight)
		ghost(b(c, "PotLeaves", side * 15.8, 1.5, 3.4, 2.2, 1.4, 2.2, hex("3f8a4a")))
		ghost(b(c, "PotFlower", side * 15.8, 2.8, 3.4, 1.3, 0.8, 1.3, hex(look.plant)))
		ghost(b(c, "LanternRope", side * 11.4, 8.3, 1.3, 0.2, 1.4, 0.2, C.woodDark))
		ghost(b(c, "LanternCap", side * 11.4, 8.2, 1.3, 1.5, 0.3, 1.5, C.goldDark))
		ghost(b(c, "Lantern", side * 11.4, 7.5, 1.3, 1.1, 0.8, 1.1, C.lamp, M.Neon))
	end
end

function Town.dressShops(only: string?): string
	local count = 0
	local folder: any = (workspace :: any).Map.Shops
	for _, s2 in SHOPS do
		local look, shopModel = FACADES[s2.id], folder:FindFirstChild(s2.id)
		if look and shopModel and (only == nil or only == s2.id) then
			local old = shopModel:FindFirstChild("Facade")
			if old then
				old:Destroy()
			end
			local m = model(shopModel, "Facade")
			facade({ m = m, f = site(s2.q, s2.r, Hub.LEVEL.mid) }, look)
			count += #m:GetDescendants()
		end
	end
	return `Façades : {count} pièces`
end

function Town.buildShops(): { string }
	local out = {}
	for _, s in SHOPS do
		local m = Hub.section(s.id, "Shops")
		s.build({ m = m, f = site(s.q, s.r, Hub.LEVEL.mid) })
		table.insert(out, Hub.close(m, "Shops"))
	end
	table.insert(out, Town.dressShops())
	table.insert(out, Town.detailShops())
	return out
end

-- Refait seulement l'aile « Endless » du monument des Classements
function Town.buildEndlessWing(): string
	local monument: any = (workspace :: any).Map.Shops.Monument_Leaderboards
	local old = monument:FindFirstChild("EndlessWing")
	if old then
		old:Destroy()
	end
	endlessWing({ m = monument, f = site(-1, -1, Hub.LEVEL.mid) })
	return `Aile Endless : {#monument.EndlessWing:GetDescendants()} objets`
end

-- Refait seulement le podium du monstre du calendrier
function Town.buildDailyPodium(): string
	local hall: any = (workspace :: any).Map.Shops.Hall_Shop
	local old = hall:FindFirstChild("DailyPodium")
	if old then
		old:Destroy()
	end
	dailyPodium({ m = hall, f = site(-2, 0, Hub.LEVEL.mid) })
	return `Podium du calendrier : {#hall.DailyPodium:GetDescendants()} objets`
end

-- Refait une seule boutique, sans toucher aux autres
function Town.buildShop(id: string): { string }
	for _, s in SHOPS do
		if s.id == id then
			local m = Hub.section(s.id, "Shops")
			s.build({ m = m, f = site(s.q, s.r, Hub.LEVEL.mid) })
			return { Hub.close(m, "Shops"), Town.dressShops(id), Town.detailShops(id) }
		end
	end
	error(`Boutique inconnue : {id}`)
end

-- Portails ----------------------------------------------------------------------------------------------------

type Portal =
	{ id: string, name: string, x: number, z: number, look: Vector3, stone: string, glow: string, veil: string }

-- Trois portails par quai, du même côté que leur monde
local PORTALS: { Portal } = {
	{
		id = "ForgottenDimension",
		name = "Mystery Dimension",
		x = 141,
		z = 24,
		look = Vector3.new(96, 0, 58),
		stone = "4a3a6a",
		glow = "a04fe0",
		veil = "46236e",
	},
	{
		id = "EnchantedForest",
		name = "Enchanted Forest",
		x = 176,
		z = 60,
		look = Vector3.new(90, 0, 60),
		stone = "3f7a48",
		glow = "3fbf6a",
		veil = "1e5a32",
	},
	{
		id = "AncientDesert",
		name = "Mysterious Desert",
		x = 141,
		z = 96,
		look = Vector3.new(96, 0, 62),
		stone = "c98f4a",
		glow = "e09a2a",
		veil = "785a28",
	},
	{
		id = "SkyIslands",
		name = "Sky Islands",
		x = -141,
		z = 24,
		look = Vector3.new(-96, 0, 58),
		stone = "c8d4e4",
		glow = "5fa8e0",
		veil = "6e82a0",
	},
	{
		id = "FrozenMountains",
		name = "Frozen Mountains",
		x = -176,
		z = 60,
		look = Vector3.new(-90, 0, 60),
		stone = "7fb0d0",
		glow = "3fb0e0",
		veil = "32648c",
	},
	{
		id = "CursedVolcano",
		name = "Cursed Volcano",
		x = -141,
		z = 96,
		look = Vector3.new(-96, 0, 62),
		stone = "4a3a3a",
		glow = "e0501a",
		veil = "822814",
	},
}

local DRESS: { [string]: (Ctx, Color3, Color3) -> () } = {
	EnchantedForest = function(c)
		for _, m in { { -14, 4, 5.4 }, { -11.6, -3.4, 3.4 }, { 14, 3, 6.4 }, { 11.8, -3.6, 3 } } do
			local x, z, h = m[1], m[2], m[3]
			cyl(c, "MushStem", x, 0, z, h * 0.3, h, hex("efe0c0"))
			cyl(c, "MushCap", x, h * 0.86, z, h, h * 0.28, hex("c14a6b"))
			cyl(c, "MushTop", x, h * 1.1, z, h * 0.62, h * 0.2, hex("d8658a"))
		end
		for i = 0, 5 do
			ghost(b(c, "Vine", -7.5 + i * 3, 17.6 + (i % 3) * 1.2, -1.6, 0.6, 5.4 - (i % 3) * 1.2, 0.4, hex("5cb048")))
		end
	end,
	AncientDesert = function(c, stone, glow)
		for _, side in { -1, 1 } do
			b(c, "Obelisk", side * 14, 0, 1, 3.4, 15, 3.4, stone)
			b(c, "ObeliskBand", side * 14, 9, 1, 3.7, 0.8, 3.7, glow, M.Neon)
			b(c, "ObeliskCap", side * 14, 15, 1, 2.2, 2, 2.2, C.gold)
			for i = 0, 2 do
				b(c, "Dune", side * 12.4, 0, -3.4, 7 - i * 2, 0.7 * (i + 1), 5 - i * 1.4, hex("e8c27a"))
			end
		end
	end,
	FrozenMountains = function(c, stone, glow)
		for _, s in
			{
				{ -14, 1, 13, 8 },
				{ -11.6, -3, 7, -12 },
				{ -15.6, 5, 8, 14 },
				{ 14, 1, 15, -8 },
				{ 11.8, -3, 6, 13 },
				{ 15.8, 5, 9, -14 },
			}
		do
			b(
				c,
				"IceSpike",
				s[1],
				-0.8,
				s[2],
				2.6,
				s[3],
				2.6,
				if s[3] > 8 then hex("9fd4ec") else glow,
				nil,
				CFrame.Angles(0, math.rad(30), math.rad(s[4]))
			)
		end
		for i = 0, 5 do
			ghost(b(c, "Icicle", -7.5 + i * 3, 19 + (i % 2) * 1.4, -1.6, 0.9, 4 - (i % 2) * 1.4, 0.7, hex("d4f0fb")))
		end
	end,
	CursedVolcano = function(c, stone, glow)
		for _, side in { -1, 1 } do
			for i = 0, 3 do
				b(
					c,
					"Basalt",
					side * (12.6 + (i % 2) * 2.4),
					0,
					-2.6 + i * 2.5,
					2.7,
					4 + ((i * 7) % 5) * 2,
					2.7,
					if i % 2 == 0 then hex("3a3034") else stone
				)
			end
			local fire = b(c, "LavaPot", side * 9.6, 25.4, 0, 3, 1.2, 3, glow, M.Neon)
			local flame = Instance.new("Fire")
			flame.Size = 7
			flame.Heat = 10
			flame.Parent = fire
			b(c, "LavaCrack", side * 8.4, 0.62, -6, 0.6, 0.1, 9, glow, M.Neon, CFrame.Angles(0, side * 0.3, 0))
		end
	end,
	SkyIslands = function(c)
		for _, s in
			{ { -14, 0, 9 }, { -12, 6, 6.4 }, { 14, 0, 9.6 }, { 12.6, 7, 6 }, { -8, 25.6, 7 }, { 8.6, 26.4, 6 } }
		do
			ghost(b(c, "CloudPuff", s[1], s[2], 0.4, s[3], s[3] * 0.42, s[3] * 0.7, C.cloud))
			ghost(
				b(
					c,
					"CloudPuff",
					s[1] + 0.8,
					s[2] + s[3] * 0.36,
					0.2,
					s[3] * 0.6,
					s[3] * 0.34,
					s[3] * 0.5,
					C.cloudShade
				)
			)
		end
	end,
	ForgottenDimension = function(c, stone, glow)
		for i, s in
			{ { -14, 5, 3.4 }, { -13, 13, 2.4 }, { -15, 21, 2.8 }, { 14, 7, 3 }, { 15, 15, 3.6 }, { 13, 23, 2.2 } }
		do
			local cube = sub(c, "VoidCube")
			ghost(
				b(
					cube,
					"Cube",
					s[1],
					s[2],
					0,
					s[3],
					s[3],
					s[3],
					if i % 2 == 0 then glow else stone,
					if i % 2 == 0 then M.Neon else nil,
					CFrame.Angles(math.rad(35), math.rad(i * 40), 0)
				)
			);
			(cube.m :: Model).WorldPivot = c.f * CFrame.new(s[1], s[2] + s[3] / 2, 0)
			tag(cube.m, "DecorSpin", { SpinSpeed = 20 + i * 6, BobHeight = 0.9, BobSpeed = 0.15 })
		end
	end,
}

-- Arc en gradins, crête et bornes lumineuses, communs aux six portails (modèle « Arch »)
function Town.dressPortals(): string
	local count = 0
	local folder: any = (workspace :: any).Map.Portals
	for _, p in PORTALS do
		local portal = folder:FindFirstChild(`Portal_{p.id}`)
		if not portal then
			continue
		end
		local old = portal:FindFirstChild("Arch")
		if old then
			old:Destroy()
		end
		local y = Hub.LEVEL.low + GROUND
		local c: Ctx = {
			m = model(portal, "Arch"),
			f = CFrame.lookAt(Vector3.new(p.x, y, p.z), Vector3.new(p.look.X, y, p.look.Z)),
		}
		local stone, glow = hex(p.stone), hex(p.glow)
		local dark = stone:Lerp(Color3.new(), 0.3)
		local pale = stone:Lerp(Color3.new(1, 1, 1), 0.18)
		for _, side in { -1, 1 } do
			for i, step in { { 6.6, 21.4, 2.2, 3.2 }, { 4.6, 22.8, 2.2, 1.8 } } do
				b(
					c,
					"ArchStep",
					side * step[1],
					step[2],
					0,
					step[3],
					step[4],
					2.6 - i * 0.3,
					if i == 1 then dark else stone
				)
			end
			b(c, "PillarFoot", side * 9.6, 0.55, 0, 4.8, 2.2, 4.8, dark)
			b(c, "PillarCap", side * 9.6, 22.9, 0, 4.6, 1.5, 4.6, pale)
			b(c, "Crest", side * 11, 27.55, 0, 2.6, 2.4, 3, dark)
			b(c, "CrestTop", side * 11, 29.95, 0, 1.6, 1.8, 1.8, pale)
			-- Bornes au bord de l'aire d'attente
			local x = side * 9.3
			b(c, "Bollard", x, 0, -15, 2.2, 2.6, 2.2, dark)
			b(c, "BollardCap", x, 2.6, -15, 2.7, 0.5, 2.7, pale)
			ghost(
				b(
					c,
					"BollardGem",
					x,
					3.4,
					-15,
					1.1,
					1.1,
					1.1,
					glow,
					M.Neon,
					CFrame.Angles(math.rad(45), 0.6, math.rad(35))
				)
			)
			b(c, "Kerb", side * 7.9, 0, -8.2, 0.7, 0.75, 10.8, stone)
		end
		b(c, "Step", 0, 0.35, -3.6, 15, 0.25, 1.5, pale)
		count += #c.m:GetDescendants()
	end
	return `Arcs des portails : {count} pièces`
end

function Town.buildPortals(): { string }
	local out = {}
	for _, p in PORTALS do
		local m = Hub.section(`Portal_{p.id}`, "Portals")
		m:SetAttribute("WorldId", p.id)
		m:SetAttribute("DisplayName", p.name)
		local y = Hub.LEVEL.low + GROUND
		local at = Vector3.new(p.x, y, p.z)
		local c: Ctx = { m = m, f = CFrame.lookAt(at, Vector3.new(p.look.X, y, p.look.Z)) }
		local stone, glow = hex(p.stone), hex(p.glow)
		local dark = stone:Lerp(Color3.new(), 0.3)
		b(c, "Base", 0, 0, 0, 24, 0.55, 6, C.stoneDark)
		for _, side in { -1, 1 } do
			for i = 0, 5 do
				b(
					c,
					"PillarBlock",
					side * (9.6 + (i % 2) * 0.2),
					0.55 + i * 4,
					0,
					3.6 - (i % 2) * 0.4,
					4,
					3.6 - (i % 2) * 0.4,
					if i % 2 == 0 then stone else dark
				)
			end
			ghost(b(c, "GlowEdge", side * 7.7, 0.55, 0, 0.5, 23.4, 1.2, glow, M.Neon))
		end
		b(c, "Lintel", 0, 24.55, 0, 25, 3, 4, stone)
		b(c, "LintelTop", 0, 27.55, 0, 17, 1.8, 3.2, dark)
		local key = b(c, "Keystone", 0, 24.2, -1.4, 3.4, 3.8, 2.2, glow, M.Neon)
		light(key, glow:Lerp(Color3.new(1, 1, 1), 0.35), 34, 1.6)
		sign(c, "NameBoard", 0, 29.4, 0, 18, 3.4, p.name, hex("3c2d23"), WHITE)
		-- Surface du portail : invite posée par LobbyService (le bas doit rester à hauteur de joueur)
		local veil =
			part(m, "Membrane", Vector3.new(15.2, 23.6, 0.4), c.f * CFrame.new(0, 12.4, 0), hex(p.veil), M.Neon)
		veil.Transparency = 0.35
		veil.CanCollide = false
		veil.CastShadow = false
		tag(veil, "PortalMembrane")
		local pad = b(c, "GatherPad", 0, 0, -9.6, 15, 0.35, 13, dark)
		tag(pad, "PortalPad")
		for i = 0, 6 do
			local tile = b(c, `Tile_{p.id}`, -6 + i * 2, 0.35, -15, 1.5, 0.08, 1.5, glow)
			tile.Transparency = 0.45
			tag(tile, "PortalGlowTile", { WorldId = p.id })
		end
		DRESS[p.id](sub(c, "Dressing"), stone, glow)
		table.insert(out, Hub.close(m, "Portals"))
	end
	table.insert(out, Town.dressPortals())
	return out
end

-- Vie du quartier ---------------------------------------------------------------------------------------------

-- Fenêtre à volets et jardinière ; at = bas de la fenêtre, face vers -Z
local function window(c: Ctx, at: CFrame, shutter: Color3, bloom: Color3)
	local w: Ctx = { m = c.m, f = at }
	b(w, "WindowFrame", 0, 0, 0, 3, 3.6, 0.5, WHITE)
	b(w, "Window", 0, 0.4, -0.15, 2.2, 2.8, 0.5, hex("9a6222"), M.Neon)
	for _, side in { -1, 1 } do
		b(w, "Shutter", side * 2, 0, -0.05, 0.95, 3.6, 0.5, shutter)
	end
	b(w, "FlowerBox", 0, -0.8, -0.7, 3.2, 0.8, 1.1, C.woodDark)
	ghost(b(w, "Flowers", 0, -0.1, -0.7, 2.8, 0.6, 0.8, bloom))
end

local function door(c: Ctx, z: number, color: Color3)
	b(c, "DoorFrame", 0, 0.9, z + 0.05, 5, 8, 0.5, CREAM)
	b(c, "Door", 0, 0.9, z - 0.1, 4, 7.4, 0.5, color)
	b(c, "DoorKnob", 1.4, 4, z - 0.5, 0.4, 0.4, 0.4, C.gold)
	b(c, "DoorStep", 0, 0, z - 1.3, 5.4, 0.5, 1.9, C.stone)
end

-- Détails des boutiques : rangés à part (« Details »), donc refaits sans reconstruire les boutiques (ni HubKit) ----

-- Barre entre deux points du repère du site
local function bar(c: Ctx, name: string, from: Vector3, to: Vector3, w: number, color: Color3): Part
	local a, z = c.f * from, c.f * to
	return ghost(part(c.m, name, Vector3.new(w, w, (z - a).Magnitude), CFrame.lookAt(a:Lerp(z, 0.5), z), color))
end

-- Disque debout, face vers -Z du site
local function disc(c: Ctx, name: string, x: number, y: number, z: number, d: number, t: number, color: Color3): Part
	local at = c.f * CFrame.new(x, y, z) * CFrame.Angles(math.rad(90), 0, 0)
	return ghost(cylinder(c.m, name, d, t, at, color))
end

-- Bordure d'écailles sur les gradins d'un toit de boutique, et cornes aux quatre coins
local function roofTiles(c: Ctx, color: Color3, layers: number)
	local dark, pale = color:Lerp(Color3.new(), 0.22), color:Lerp(Color3.new(1, 1, 1), 0.22)
	for i = 0, layers - 1 do
		local w, d, y = 31 - i * 5.4, 20.4 - i * 3.6, 12.15 + i * 1.6
		local tone = if i % 2 == 0 then dark else pale
		local across, along = math.floor(w / 3.4), math.floor(d / 3.4)
		for k = 0, across - 1 do
			local x = -w / 2 + (k + 0.5) * w / across
			for _, side in { -1, 1 } do
				ghost(b(c, "RoofTile", x, y, 10 + side * (d / 2 + 0.18), w / across - 0.7, 1.1, 0.7, tone)).CastShadow =
					false
			end
		end
		for k = 0, along - 1 do
			local z = 10 - d / 2 + (k + 0.5) * d / along
			for _, side in { -1, 1 } do
				ghost(b(c, "RoofTile", side * (w / 2 + 0.18), y, z, 0.5, 1.1, d / along - 0.7, tone)).CastShadow = false
			end
		end
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local corner = Vector3.new(sx * 15, 13.8, 10 + sz * 9.8)
			bar(c, "RoofHorn", corner, corner + Vector3.new(sx * 2.2, 1, sz * 2.2), 1.3, C.goldDark)
			bar(
				c,
				"RoofHornTip",
				corner + Vector3.new(sx * 2, 0.9, sz * 2),
				corner + Vector3.new(sx * 3, 2.7, sz * 3),
				0.9,
				C.gold
			)
		end
	end
end

-- Ossature commune : enseigne encadrée, chapiteaux, poutres du plafond, tapis, comptoir à panneaux, côtés vitrés
local function enrich(
	c: Ctx,
	look: { trim: string, cloth: string, plant: string },
	counterAt: Vector3,
	signed: boolean,
	rugX: number
)
	local trim, cloth = hex(look.trim), hex(look.cloth)
	local dark = trim:Lerp(Color3.new(), 0.3)
	if signed then
		b(c, "SignBottom", 0, 8.45, 0.45, 20, 0.4, 0.8, C.goldDark)
		for _, side in { -1, 1 } do
			b(c, "SignSide", side * 9.75, 8.85, 0.45, 0.5, 3.4, 0.8, C.goldDark)
			disc(c, "SignStud", side * 8.7, 10.6, 0.15, 0.9, 0.3, C.gold)
		end
	end
	for _, side in { -1, 1 } do
		b(c, "ColumnBand", side * 13, 2.4, 2.6, 2, 0.5, 2, C.goldDark)
		b(c, "ColumnBand", side * 13, 6.8, 2.6, 2, 0.4, 2, C.goldDark)
		bar(c, "ColumnBrace", Vector3.new(side * 12.3, 7.4, 2.6), Vector3.new(side * 9.8, 9.8, 2.6), 0.7, dark)
		-- Côté extérieur : colombage et fenêtre fleurie
		for _, z in { 11.5, 17.3 } do
			b(c, "SidePost", side * 13.85, 1.8, z, 0.6, 9.4, 0.8, trim)
		end
		b(c, "SideBeam", side * 13.87, 10, 14.4, 0.5, 1, 5, trim)
		window(
			c,
			c.f * CFrame.new(side * 13.95, 4.4, 14.4) * CFrame.Angles(0, side * math.rad(-90), 0),
			trim,
			hex(look.plant)
		)
	end
	for _, x in { -8, -4, 4, 8 } do
		b(c, "CeilingBeam", x, 10.7, 10.4, 0.8, 0.95, 14.2, dark)
	end
	b(c, "WallCornice", 0, 10.1, 17.45, 26, 0.5, 0.4, C.goldDark)
	b(c, "Rug", rugX, 0.4, 6.6, 9.6, 0.1, 5.6, cloth)
	b(c, "RugInner", rugX, 0.4, 6.6, 8, 0.16, 4, CREAM)
	b(c, "RugMark", rugX, 0.4, 6.6, 2, 0.22, 2, cloth, nil, CFrame.Angles(0, math.rad(45), 0))
	-- Comptoir : counterAt = (centre x, largeur, centre z)
	local front, w = counterAt.Z - 1.05, counterAt.Y
	b(c, "CounterFoot", counterAt.X, 0.4, counterAt.Z, w + 0.3, 0.5, 2.3, dark)
	for i = -1, 1 do
		b(c, "CounterPanel", counterAt.X + i * w / 3, 1.2, front, w / 3 - 0.6, 1.5, 0.2, trim)
		b(c, "CounterStud", counterAt.X + i * w / 3, 1.6, front - 0.1, 0.7, 0.7, 0.2, C.gold)
	end
end

local function smokeFrom(p: Instance, rate: number, size: number)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(hex("d8d0ca"))
	smoke.Transparency = NumberSequence.new(0.65, 1)
	smoke.Size = NumberSequence.new(size, size * 3)
	smoke.Lifetime = NumberRange.new(3, 5)
	smoke.Speed = NumberRange.new(3, 5)
	smoke.Rate = rate
	smoke.Parent = p
end

local DETAILS: { [string]: (Ctx) -> () } = {
	Hall_GrappleStore = function(c)
		roofTiles(c, hex("2b4f96"), 3)
		-- Rouleaux de corde et râtelier de crochets au mur du fond
		for _, side in { -1, 1 } do
			for i, color in { C.rope, hex("c9a878") } do
				local y = if i == 1 then 7.4 else 3.6
				disc(c, "RopeCoil", side * 9.2, y, 17.3, 3.2, 0.6, color)
				disc(c, "RopeCoilLine", side * 9.2, y, 17.2, 2.5, 0.6, color:Lerp(Color3.new(), 0.25))
				disc(c, "RopeCoilInner", side * 9.2, y, 17.1, 1.8, 0.6, color)
				disc(c, "RopeCoilHole", side * 9.2, y, 17, 1, 0.6, hex("28406e"))
			end
			-- Haubans du grappin géant
			for _, z in { 1.4, 18.6 } do
				bar(c, "RoofRope", Vector3.new(side * 3.4, 18.6, 10), Vector3.new(side * 14, 14, z), 0.35, C.rope)
			end
		end
		b(c, "HookBoard", 0, 5.2, 17.4, 11, 4.4, 0.4, C.woodDark)
		b(c, "HookBoardIn", 0, 5.5, 17.3, 10.3, 3.8, 0.4, C.wood)
		for i, color in { hex("9aa2ae"), hex("e2a838"), hex("7fc8e8") } do
			local x = (i - 2) * 3.3
			b(c, "BoardHook", x, 6.4, 17, 0.45, 2.4, 0.3, color)
			b(c, "BoardHookBar", x, 6.2, 17, 1.8, 0.45, 0.26, color)
			for _, side in { -1, 1 } do
				b(c, "BoardHookTip", x + side * 0.9, 6.2, 17, 0.45, 1, 0.3, color)
			end
		end
		b(c, "Till", 3, 3.45, 11.8, 1.8, 1.1, 1.2, C.goldDark)
		b(c, "TillTop", 3, 4.55, 12, 1.4, 0.5, 0.8, C.bronze)
		cyl(c, "CounterRope", -3, 3.45, 11.6, 1.5, 0.7, C.rope)
	end,
	Hall_Upgrades = function(c)
		roofTiles(c, hex("a5452e"), 3)
		-- Engrenage d'enseigne sur le toit
		local iron, brass = hex("6a6672"), hex("b8863a")
		for i = 0, 7 do
			local a = math.rad(i * 45)
			ghost(
				b(
					c,
					"GearTooth",
					math.sin(a) * 3.2,
					17.2 + math.cos(a) * 3.2 - 0.7,
					0.4,
					1.4,
					1.4,
					0.8,
					iron,
					nil,
					CFrame.Angles(0, 0, -a)
				)
			)
		end
		disc(c, "Gear", 0, 17.2, 0.4, 6.2, 0.9, iron)
		disc(c, "GearRing", 0, 17.2, 0.3, 4.4, 0.9, brass)
		disc(c, "GearHub", 0, 17.2, 0.2, 1.9, 0.9, iron)
		b(c, "GearPost", 0, 13.6, 1.6, 1.4, 3.4, 1.6, hex("3f3a40"))
		-- Cheminée cerclée, hotte et briques de la forge
		b(c, "ChimneyBand", 9, 17, 14, 5, 0.7, 5, hex("3f3a40"))
		b(c, "ChimneyBand", 9, 22, 14, 5, 0.7, 5, hex("3f3a40"))
		b(c, "Hood", 9, 5.4, 15.2, 6, 2, 4, hex("6a3a30"))
		b(c, "HoodTop", 9, 7.4, 15.6, 4.2, 3.2, 3.2, hex("7c4638"))
		for row = 0, 2 do
			for i = 0, 3 do
				b(
					c,
					"Brick",
					6.3 + i * 1.8 - (row % 2) * 0.5,
					0.55 + row * 1.6 + (if row > 0 then 0 else -0.05),
					12.22,
					1.3,
					0.6,
					0.2,
					if (i + row) % 2 == 0 then hex("8a5244") else hex("6f463c")
				)
			end
		end
		-- Panneau d'outils
		b(c, "ToolBoard", -1.4, 4.6, 17.4, 9, 5.1, 0.4, hex("4a3226"))
		for i, tool in { { -4.4, 1.7, 1.1 }, { -2.4, 0.9, 1.6 }, { -0.4, 2, 0.8 }, { 1.6, 1.2, 1.2 } } do
			b(c, "ToolHandle", tool[1], 5.2, 17.1, 0.4, 3, 0.3, C.woodLight)
			b(c, "ToolHead", tool[1], 8, 17.02, tool[2], tool[3], 0.4, if i % 2 == 0 then brass else iron)
		end
		-- Lingots et seau de trempe
		for i, p in { { 11.2, 0.4 }, { 12.4, 0.4 }, { 11.8, 1.1 } } do
			b(c, "Ingot", p[1], p[2], 9.4, 1, 0.65, 2.2, if i == 3 then brass else hex("b8bcc8"))
		end
		cyl(c, "Bucket", 4, 0.4, 14.6, 2, 1.8, C.woodDark)
		cyl(c, "BucketWater", 4, 2, 14.6, 1.6, 0.3, C.water)
		b(c, "CounterGear", -4, 3.45, 11.6, 1.4, 0.3, 1.4, brass, nil, CFrame.Angles(0, 0.5, 0))
		b(c, "Plans", 1.6, 3.45, 11.5, 2.4, 0.1, 1.6, hex("7fa8d8"), nil, CFrame.Angles(0, -0.2, 0))
	end,
	Hall_Cosmetics = function(c)
		local pink, teal = hex("e0669e"), hex("2fa8a8")
		roofTiles(c, pink, 2)
		-- Miroir en pied, entouré d'or
		b(c, "MirrorFrame", -12.75, 1.2, 14.4, 0.4, 7.6, 4.6, C.goldDark)
		b(c, "MirrorGlass", -12.6, 1.6, 14.4, 0.4, 6.8, 3.8, hex("a8d4dc"))
		b(c, "MirrorShine", -12.5, 3, 13.6, 0.3, 4, 0.5, hex("d4eef2"), nil, CFrame.Angles(math.rad(18), 0, 0))
		b(c, "MirrorCrown", -12.7, 8.8, 14.4, 0.6, 0.8, 2, C.gold)
		-- Mannequin à cape
		cyl(c, "MannequinFoot", 11, 0.4, 7.4, 2.8, 0.5, C.goldDark)
		b(c, "MannequinPole", 11, 0.9, 7.4, 0.5, 2.4, 0.5, C.goldDark)
		b(c, "MannequinBody", 11, 3.2, 7.4, 1.1, 2.4, 2, CREAM)
		b(c, "MannequinHead", 11, 5.8, 7.4, 1.1, 1.2, 1.1, CREAM)
		b(c, "Cape", 11.75, 1.9, 7.4, 0.3, 3.7, 2.8, hex("8f5fd0"))
		b(c, "Collar", 11, 5.3, 7.4, 1.7, 0.5, 2.3, C.gold)
		-- Étagère de flacons derrière la styliste
		for row = 0, 1 do
			b(c, "BottleShelf", 2, 4.6 + row * 2.6, 16.9, 9, 0.35, 1.4, teal)
			for i = 0, 5 do
				local color = ({ hex("d8483a"), hex("f5ad24"), hex("4fae5a"), hex("2f8fd0"), hex("8f5fd0"), pink })[(i + row * 2) % 6 + 1]
				b(c, "Bottle", -1.7 + i * 1.5, 4.95 + row * 2.6, 16.9, 0.8, 1.1, 0.8, color)
				b(c, "Cork", -1.7 + i * 1.5, 6.05 + row * 2.6, 16.9, 0.4, 0.3, 0.4, CREAM)
			end
		end
		-- Festons sous l'auvent
		for i = 0, 19 do
			local flap =
				ghost(b(c, "Scallop", -14.25 + i * 1.5, 9.85, -2.65, 1.1, 0.9, 0.25, if i % 4 < 2 then pink else WHITE))
			flap.CastShadow = false
		end
		-- Rubans et étoiles sur le toit
		for _, side in { -1, 1 } do
			b(c, "RoofRibbon", side * 9.8, 15.6, 10, 1.6, 0.18, 16.9, WHITE)
			for k = 0, 1 do
				ghost(
					b(
						c,
						"RoofStar",
						side * 13,
						14.8,
						5 + k * 9,
						1.8,
						1.8,
						0.6,
						C.gold,
						nil,
						CFrame.Angles(0, 0, math.rad(45))
					)
				)
			end
		end
	end,
	Hall_Missions = function(c)
		roofTiles(c, hex("2f6a3c"), 4)
		-- Toit végétal : touffes et fleurs sur les gradins
		for i = 0, 2 do
			local w = 31 - i * 5.4
			for k = 0, 3 do
				for _, side in { -1, 1 } do
					local x, z = side * (w / 2 - 1.2), 4 + k * 3.8 + i * 0.6
					ghost(b(c, "RoofMoss", x, 13.9 + i * 1.6, z, 1.8, 0.7, 2.2, hex("6fae4b")))
					if (k + i) % 2 == 0 then
						ghost(b(c, "RoofFlower", x, 14.6 + i * 1.6, z, 0.7, 0.5, 0.7, hex("e8b23c")))
					end
				end
			end
		end
		-- Flèches plantées dans la cible et deux fanions de chasse
		bar(c, "Arrow", Vector3.new(1.4, 21.6, 0), Vector3.new(3.4, 23.2, -4), 0.35, C.woodLight)
		bar(c, "ArrowTail", Vector3.new(3, 22.9, -3.2), Vector3.new(3.6, 23.4, -4.4), 0.9, hex("2f8fd0"))
		bar(c, "Arrow", Vector3.new(-1.9, 19.6, 0), Vector3.new(-3.6, 20.4, -4), 0.35, C.woodLight)
		bar(c, "ArrowTail", Vector3.new(-3.3, 20.2, -3.2), Vector3.new(-3.8, 20.5, -4.4), 0.9, hex("e2a838"))
		for _, side in { -1, 1 } do
			local flag = sub(c, "HuntFlag")
			b(flag, "FlagPole", side * 13.4, 14, 3, 0.5, 9, 0.5, C.woodDark)
			ghost(b(flag, "FlagCloth", side * 11.6, 19.4, 3, 3.2, 3, 0.25, hex("e2a838")))
			ghost(
				b(
					flag,
					"FlagMark",
					side * 11.6,
					20.3,
					3,
					1.2,
					1.2,
					0.35,
					hex("2f5a3a"),
					nil,
					CFrame.Angles(0, 0, math.rad(45))
				)
			);
			(flag.m :: Model).WorldPivot = c.f * CFrame.new(side * 13.4, 20, 3)
			tag(flag.m, "DecorSway", { SwayAngle = 5, SwaySpeed = 0.3 })
		end
		-- Avis de recherche encadrés, trophée de chasse et cloche de départ
		for _, x in { -8.4, 0, 8.4 } do
			b(c, "NoticeFrame", x, 3.7, 17.5, 6.6, 6.2, 0.3, C.woodDark)
			b(c, "NoticePin", x, 9, 17.15, 0.6, 0.7, 0.4, C.gold)
		end
		bar(c, "BellArm", Vector3.new(10.8, 9, 2.6), Vector3.new(10.8, 9, 6), 0.5, C.woodDark)
		ghost(b(c, "Bell", 10.8, 7.5, 5.4, 1.4, 1.3, 1.4, C.gold))
		ghost(b(c, "BellRim", 10.8, 7.2, 5.4, 1.9, 0.35, 1.9, C.goldDark))
		b(c, "MapSheet", -2.4, 3.45, 11.4, 3, 0.1, 1.8, hex("f0dfb0"), nil, CFrame.Angles(0, 0.15, 0))
		b(c, "MapRoute", -2.4, 3.55, 11.4, 1.8, 0.06, 0.25, hex("d8483a"), nil, CFrame.Angles(0, 0.7, 0))
		b(c, "Inkwell", 2.8, 3.45, 11.7, 0.7, 0.7, 0.7, hex("2c3a6a"))
	end,
	Hall_Bestiary = function(c)
		-- Tranches dorées du livre, signet et grande plume
		for _, side in { -1, 1 } do
			local tilt = CFrame.Angles(0, 0, side * math.rad(20))
			for _, z in { 0.1, 19.9 } do
				local at = c.f * CFrame.new(side * 8, 14.9, 10) * tilt * CFrame.new(side * 7.6, 0, z - 10)
				part(c.m, "BookCorner", Vector3.new(2.4, 1.3, 2.4), at, C.goldDark)
			end
		end
		b(c, "Bookmark", 0, 13.9, 10, 1.7, 0.2, 21.9, hex("e2a838"))
		ghost(b(c, "BookmarkTail", 0, 12.35, -1, 1.7, 1.6, 0.2, hex("e2a838")))
		bar(c, "QuillStem", Vector3.new(8.4, 17.4, 15), Vector3.new(12, 29, 17), 0.5, CREAM)
		for i = 0, 5 do
			local t = 0.3 + i * 0.13
			local p = Vector3.new(8.4, 17.4, 15):Lerp(Vector3.new(12, 29, 17), t)
			ghost(
				b(
					c,
					"QuillVane",
					p.X,
					p.Y,
					p.Z,
					4 - math.abs(i - 2) * 0.6,
					1.55,
					0.4,
					if i % 2 == 0 then hex("8f5fd0") else hex("a87fe0"),
					nil,
					CFrame.Angles(0, 0, math.rad(-18))
				)
			)
		end
		-- Échelle de bibliothèque, pupitre au grimoire, piles de livres
		for _, side in { -1, 1 } do
			bar(
				c,
				"Ladder",
				Vector3.new(6.6 + side * 0.9, 0.5, 14.2),
				Vector3.new(6.6 + side * 0.9, 9.4, 16),
				0.35,
				C.goldDark
			)
		end
		for i = 1, 6 do
			local t = i / 7
			ghost(b(c, "LadderRung", 6.6, 0.5 + 8.9 * t, 14.2 + 1.8 * t, 1.8, 0.3, 0.4, C.woodLight))
		end
		b(c, "Lectern", 9.8, 0.4, 7, 1.4, 2.6, 1.4, C.woodDark)
		b(c, "LecternTop", 9.8, 3, 7, 3.6, 0.35, 2.6, C.wood, nil, CFrame.Angles(math.rad(14), 0, 0))
		for _, side in { -1, 1 } do
			b(
				c,
				"OpenBook",
				9.8 + side * 0.8,
				3.45,
				7,
				1.5,
				0.25,
				2,
				hex("f3e6c4"),
				nil,
				CFrame.Angles(math.rad(14), 0, side * math.rad(8))
			)
		end
		for i, color in { "d8483a", "2f8fd0", "e2a838", "4fae5a" } do
			b(
				c,
				"BookStack",
				-11.4,
				0.4 + (i - 1) * 0.6,
				11.2,
				2,
				0.58,
				1.5,
				hex(color),
				nil,
				CFrame.Angles(0, i * 0.35, 0)
			)
		end
		-- Empreinte de monstre au mur
		b(c, "PrintBoard", 0, 5.6, 17.4, 5.6, 4.4, 0.4, C.goldDark)
		b(c, "PrintPaper", 0, 5.9, 17.3, 5, 3.8, 0.4, hex("f0dfb0"))
		disc(c, "PrintPalm", 0, 7.2, 17.05, 1.9, 0.3, hex("5a3a80"))
		for i = -1, 1 do
			disc(c, "PrintToe", i * 1.2, 8.7 - math.abs(i) * 0.4, 17.05, 0.9, 0.3, hex("5a3a80"))
		end
		b(c, "CounterBook", -2.4, 3.45, 11.5, 2, 0.4, 1.5, hex("4f7f7a"), nil, CFrame.Angles(0, 0.3, 0))
		b(c, "Candle", 2.8, 3.45, 11.7, 0.5, 1.2, 0.5, CREAM)
		ghost(b(c, "CandleFlame", 2.8, 4.7, 11.7, 0.35, 0.5, 0.35, hex("e08a2a"), M.Neon))
	end,
	Hall_Shop = function(c)
		roofTiles(c, hex("7a3fd0"), 3)
		-- Ciel étoilé au mur du fond, derrière le monstre
		b(c, "NightPanel", 0, 1.8, 17.5, 25, 8.2, 0.2, hex("1d1440"))
		for i, p in
			{
				{ -11, 8 },
				{ -8.2, 4.6 },
				{ -5.8, 8.8 },
				{ -3.4, 6.2 },
				{ 3.2, 8.9 },
				{ 5, 6 },
				{ 7.8, 8.4 },
				{ 10.8, 6.6 },
			}
		do
			local size = 0.35 + (i % 3) * 0.2
			local tone = if i % 2 == 0 then hex("ffd84a") else hex("b48cff")
			ghost(b(c, "WallStar", p[1], p[2], 17.3, size, size, 0.2, tone, M.Neon, CFrame.Angles(0, 0, math.rad(45))))
		end
		-- Tentures aux couleurs de la boutique, de part et d'autre de l'entrée
		for _, side in { -1, 1 } do
			ghost(b(c, "Drape", side * 11.3, 8.2, 3.6, 1.8, 2.6, 0.3, hex("d23f9a")))
			ghost(b(c, "DrapeEnd", side * 11.8, 5.6, 3.6, 0.8, 2.6, 0.3, hex("d23f9a")))
			ghost(b(c, "DrapeTie", side * 11.7, 7.9, 3.45, 1.1, 0.4, 0.3, C.gold))
		end
		-- Étoiles sur le comptoir et coffre ouvert au fond
		blockStar(c, "CounterStar", 11, 4.45, 11, 0.22, 40)
		b(c, "StarChest", 5, 0.4, 15.6, 2.6, 1.6, 1.8, hex("6a3fb8"))
		b(c, "StarChestBand", 5, 0.4, 15.6, 0.5, 1.7, 1.9, C.gold)
		b(c, "StarChestGold", 5, 2, 15.6, 2.2, 0.5, 1.4, hex("ffd84a"))
	end,
	Hall_Summoning = function(c)
		local violet, deep = hex("6d4bc0"), hex("3f2c7a")
		local function top(i: number): Vector3
			local a = math.rad(180 + (i - 2.5) * 38)
			return Vector3.new(math.sin(a) * 14, 14.4 + (i % 2) * 3, 7 - math.cos(a) * 14)
		end
		for i = 0, 5 do
			local p = top(i)
			-- Socle, bagues et étendard de chaque colonne
			cyl(c, "PillarFoot", p.X, 0.4, p.Z, 3.2, 1.2, C.goldDark)
			cyl(c, "PillarRing", p.X, 9.6, p.Z, 2.6, 0.5, C.goldDark)
			local at = CFrame.lookAt(Vector3.new(p.X, 0, p.Z), Vector3.new(0, 0, 7))
			local cloth: Ctx = { m = c.m, f = c.f * at }
			ghost(b(cloth, "PillarCloth", 0, 4.4, -1.35, 1.7, 5, 0.2, if i % 2 == 0 then violet else deep))
			ghost(b(cloth, "PillarStar", 0, 6.6, -1.5, 0.9, 0.9, 0.2, C.gold, nil, CFrame.Angles(0, 0, math.rad(45))))
			if i < 5 then
				local q = top(i + 1)
				local mid = p:Lerp(q, 0.5) + Vector3.new(0, 1.4, 0)
				bar(c, "Arch", p - Vector3.new(0, 0.4, 0), mid, 0.9, deep)
				bar(c, "Arch", mid, q - Vector3.new(0, 0.4, 0), 0.9, deep)
				ghost(
					b(
						c,
						"ArchGem",
						mid.X,
						mid.Y - 1.6,
						mid.Z,
						1,
						1.6,
						1,
						C.gold,
						nil,
						CFrame.Angles(0, math.rad(45), 0)
					)
				)
			end
		end
		-- Griffes d'or qui tiennent l'œuf, runes du dallage, cristaux autour de l'estrade
		for i = 0, 5 do
			local a = math.rad(30 + i * 60)
			local out = Vector3.new(math.sin(a), 0, -math.cos(a))
			local foot = Vector3.new(0, 1.4, 7) + out * 3.6
			bar(c, "EggClaw", foot, foot + out * 2.1 + Vector3.new(0, 1.1, 0), 0.8, C.goldDark)
			bar(
				c,
				"EggClawTip",
				foot + out * 1.9 + Vector3.new(0, 0.9, 0),
				foot + out * 1.6 + Vector3.new(0, 3.2, 0),
				0.6,
				C.gold
			)
		end
		for i = 0, 11 do
			local a = math.rad(i * 30 + 15)
			local at = CFrame.new(math.sin(a) * 11, 0, 7 - math.cos(a) * 11) * CFrame.Angles(0, -a, 0)
			local rune: Ctx = { m = c.m, f = c.f * at }
			b(rune, "RuneTile", 0, 0.4, 0, 2, 0.16, 2, deep).CastShadow = false
			b(rune, "RuneMark", 0, 0.45, 0, 0.35, 0.17, 1.3, C.gold).CastShadow = false
			b(rune, "RuneMark", (i % 3 - 1) * 0.4, 0.46, 0.3, 0.9, 0.17, 0.3, C.gold).CastShadow = false
		end
		for i, s in { { 118, 3.2 }, { 142, 4.6 }, { 180, 5.4 }, { 218, 4.2 }, { 242, 3.4 } } do
			local a = math.rad(s[1])
			local x, z = math.sin(a) * 17.6, 7 - math.cos(a) * 17.6
			for k = -1, 1 do
				local h = s[2] - math.abs(k) * 1.3
				b(
					c,
					"Crystal",
					x + k * 1.1,
					-0.3,
					z + (k % 2) * 0.5,
					1.2,
					h,
					1.2,
					if (i + k) % 2 == 0 then hex("8f6be0") else hex("b8a0ec"),
					nil,
					CFrame.Angles(math.rad(8), math.rad(45), k * math.rad(-14))
				)
			end
		end
		for _, side in { -1, 1 } do
			local x = side * 10.4
			b(c, "CounterFoot", x, 0.5, 7, 5.4, 0.5, 2.4, C.goldDark)
			b(
				c,
				"CounterStar",
				x,
				1.4,
				5.9,
				1.2,
				1.2,
				0.2,
				if side < 0 then C.gold else violet,
				nil,
				CFrame.Angles(0, 0, math.rad(45))
			)
			local orb = ghost(b(c, "CounterOrb", x - side * 1.4, 3.7, 7, 1.2, 1.2, 1.2, hex("b8a0ec")))
			orb.Shape = Enum.PartType.Ball
			cyl(c, "OrbStand", x - side * 1.4, 3.45, 7, 1, 0.3, C.goldDark)
		end
	end,
	Monument_Leaderboards = function(c)
		-- La coupe laisse le podium aux avatars des trois meilleurs : elle monte au-dessus de l'enseigne
		for name, y in { CupFoot = 21.2, CupStem = 22.3, Cup = 24.5 } do
			local piece = (c.m.Parent :: Instance):FindFirstChild(name)
			if piece and piece:IsA("BasePart") then
				piece.CFrame = CFrame.new((c.f * CFrame.new(0, y, 15)).Position) * CFrame.Angles(0, 0, math.rad(90))
			end
		end
		for rank, place in { { 0, 2.8 }, { -4.4, 2.1 }, { 4.4, 1.5 } } do
			local spot = ghost(b(c, "PodiumSpot", place[1], place[2], 6.4, 2, 0.05, 2, WHITE))
			spot.Transparency = 1
			spot.CastShadow = false
			spot.CFrame = c.f * CFrame.new(place[1], place[2], 6.4)
			tag(spot, "PodiumSpot", { Rank = rank })
		end
		local navy, stone = hex("2c3a6a"), hex("958d7e")
		-- Tapis d'honneur, liseré du socle, lauriers de la coupe
		b(c, "Carpet", 0, 0.4, -0.9, 5, 0.12, 10.4, hex("a8323a"))
		for _, side in { -1, 1 } do
			b(c, "CarpetEdge", side * 2.36, 0.4, -0.9, 0.4, 0.18, 10.55, C.gold)
			b(c, "CupHandle", side * 1.9, 22.9, 15, 0.9, 0.4, 0.6, C.goldDark)
			b(c, "CupHandle", side * 1.9, 24.4, 15, 0.9, 0.4, 0.6, C.goldDark)
			b(c, "CupHandle", side * 2.2, 23, 15, 0.4, 1.7, 0.6, C.goldDark)
			-- Vasque allumée sur chaque pilier
			local bowl = b(c, "Brazier", side * 15.6, 17.4, 15.4, 3.4, 1.1, 3.4, C.goldDark)
			local fire = Instance.new("Fire")
			fire.Size = 5
			fire.Heat = 7
			fire.Parent = bowl
			b(c, "PillarFoot", side * 15.6, 0.4, 15.4, 3.2, 1.4, 3.4, hex("3f3a40"))
			b(c, "PillarBanner", side * 15.6, 5, 13.95, 1.6, 8, 0.25, hex("a8323a"))
			b(
				c,
				"PillarBannerMark",
				side * 15.6,
				9,
				13.85,
				0.9,
				0.9,
				0.25,
				C.gold,
				nil,
				CFrame.Angles(0, 0, math.rad(45))
			)
			-- Chasseur de pierre, grappin levé
			local x, z = side * 11, 8.4
			hexBlock(c.m, "StatueBase", c.f * CFrame.new(x, 1.6, z), 2, 1.3, hex("7f776a"))
			hexBlock(c.m, "StatueBaseTop", c.f * CFrame.new(x, 2, z), 2.2, 0.4, C.goldDark)
			for _, leg in { -0.6, 0.6 } do
				b(c, "StatueLeg", x + leg, 2, z, 1, 2.2, 1.1, stone)
			end
			b(c, "StatueTorso", x, 4.2, z, 2.3, 2.3, 1.2, stone)
			b(c, "StatueHead", x, 6.55, z, 1.3, 1.3, 1.3, stone)
			b(c, "StatueHat", x, 7.7, z, 2, 0.4, 2, hex("716a5e"))
			b(c, "StatueArm", x - side * 1.6, 4.4, z, 0.9, 2.1, 1, stone)
			b(c, "StatueArm", x + side * 1.6, 5.8, z, 0.9, 2.6, 1, stone)
			b(c, "StatueHook", x + side * 1.6, 8.4, z, 0.4, 2.2, 0.4, C.goldDark)
			b(c, "StatueHook", x + side * 1.6, 10.28, z, 2.2, 0.4, 0.52, C.gold)
			for _, tip in { -1, 1 } do
				b(c, "StatueHook", x + side * 1.6 + tip, 9.4, z, 0.4, 1.1, 0.4, C.gold)
			end
			-- Palmes d'or autour de l'enseigne
			for k = 0, 3 do
				ghost(
					b(
						c,
						"Laurel",
						side * (11.8 + k * 0.35),
						16.9 + k * 1.1,
						14.9,
						0.8,
						1.7,
						0.5,
						if k % 2 == 0 then C.gold else C.goldDark,
						nil,
						CFrame.Angles(0, 0, side * math.rad(-38))
					)
				)
			end
		end
		-- Frise basse et dos du mur, visible depuis les hameaux
		b(c, "WallBase", 0, 0.4, 14.5, 28.4, 1.2, 0.6, C.goldDark)
		for i = -4, 4 do
			b(c, "WallStud", i * 3.3, 2.6, 14.5, 1, 1, 0.3, C.gold, nil, CFrame.Angles(0, 0, math.rad(45)))
		end
		b(c, "BackBase", 0, 0.4, 16.5, 30, 1.8, 0.7, hex("3f3a40"))
		for _, x in { -10, 0, 10 } do
			b(c, "BackCloth", x, 4, 16.3, 5, 9, 0.35, hex("a8323a"))
			b(c, "BackClothMark", x, 7.6, 16.4, 2, 2, 0.4, C.gold, nil, CFrame.Angles(0, 0, math.rad(45)))
			b(c, "BackRod", x, 13, 16.5, 6, 0.5, 0.5, C.goldDark)
		end
		for _, x in { -5, 5 } do
			b(c, "BackPost", x, 2.2, 16.45, 1.4, 13, 0.6, navy:Lerp(Color3.new(1, 1, 1), 0.12))
		end
	end,
}

-- Comptoir de chaque pavillon : (centre x, largeur, centre z)
local COUNTERS: { [string]: Vector3 } = {
	Hall_GrappleStore = Vector3.new(0, 9, 11.5),
	Hall_Upgrades = Vector3.new(-1, 9, 11.5),
	Hall_Cosmetics = Vector3.new(2, 8, 12),
	Hall_Missions = Vector3.new(0, 10, 11.5),
	Hall_Bestiary = Vector3.new(0, 8, 11.5),
	Hall_Shop = Vector3.new(9.4, 5, 11),
}

function Town.detailShops(only: string?): string
	local count = 0
	local folder: any = (workspace :: any).Map.Shops
	for _, s in SHOPS do
		local shopModel, details = folder:FindFirstChild(s.id), DETAILS[s.id]
		if not shopModel or not details or (only and only ~= s.id) then
			continue
		end
		local old = shopModel:FindFirstChild("Details")
		if old then
			old:Destroy()
		end
		local c: Ctx = { m = model(shopModel, "Details"), f = site(s.q, s.r, Hub.LEVEL.mid) }
		local look, counterAt = FACADES[s.id], COUNTERS[s.id]
		if look and counterAt then
			-- L'enseigne passe devant le plafond, qui lui coupait le haut des lettres
			local signed = s.id ~= "Hall_Cosmetics"
			local board = shopModel:FindFirstChild("Sign")
			if signed and board then
				board.CFrame = c.f * CFrame.new(0, 10.55, 0.45)
			end
			enrich(c, look, counterAt, signed, if s.id == "Hall_Shop" then 0 else counterAt.X)
		end
		details(c)
		for _, d in c.m:GetDescendants() do
			if d:IsA("BasePart") then
				count += 1
				if math.max(d.Size.X, d.Size.Y, d.Size.Z) < 2.5 then
					d.CastShadow = false
				end
			end
		end
	end
	return `Détails des boutiques : {count} pièces`
end

-- Maison à colombages : étage en encorbellement, pignons, lucarne et cheminée
local function house(parent: Instance, f: CFrame, wall: Color3, roof: Color3, w: number)
	local c: Ctx = { m = model(parent, "House"), f = f }
	local light2 = roof:Lerp(Color3.new(1, 1, 1), 0.13)
	b(c, "Foot", 0, 0, 0, w + 1, 1.1, 11, C.stoneDark)
	b(c, "Walls", 0, 1.1, 0, w, 8.4, 10, wall)
	b(c, "Sill", 0, 9.5, 0, w + 2, 0.8, 11.8, C.woodDark)
	b(c, "Upper", 0, 10.3, 0, w + 1.2, 5.6, 11, wall:Lerp(Color3.new(1, 1, 1), 0.2))
	for _, x in { -w / 2, w / 2 } do
		for _, z in { -5, 5 } do
			b(c, "Corner", x, 1.1, z, 0.9, 8.4, 0.9, C.woodDark)
			b(c, "UpperCorner", x * 1.09, 10.3, z * 1.1, 0.8, 5.6, 0.8, C.woodDark)
		end
		b(c, "Brace", x * 1.02, 3, 0, 0.6, 1, 9, C.woodDark)
	end
	door(c, -5.1, roof:Lerp(Color3.new(), 0.35))
	for _, side in { -1, 1 } do
		local x = side * (w / 2 - 1.9)
		b(c, "Window", x, 4.6, -5.15, 2, 2.6, 0.5, hex("9a6222"), M.Neon)
		b(c, "WindowSill", x, 4.1, -5.4, 2.6, 0.5, 0.9, CREAM)
		window(c, f * CFrame.new(side * w * 0.24, 11.4, -5.6), roof, hex("d8658a"))
		window(
			c,
			f * CFrame.new(side * (w / 2 + 0.05), 4.4, 0) * CFrame.Angles(0, side * math.rad(-90), 0),
			roof,
			hex("e8b23c")
		)
	end
	window(c, f * CFrame.new(0, 4.4, 5.05) * CFrame.Angles(0, math.pi, 0), roof, hex("d8658a"))
	for _, side in { -1, 1 } do
		window(c, f * CFrame.new(side * w * 0.24, 11.4, 5.6) * CFrame.Angles(0, math.pi, 0), roof, hex("e8b23c"))
	end
	-- Toit à deux pans, en rangs d'écailles
	for i = 0, 5 do
		b(
			c,
			"Roof",
			0,
			15.9 + i * 1.15,
			0,
			w + 3.4 - (i % 2) * 0.3,
			1.15,
			14 - i * 2.3,
			if i % 2 == 0 then roof else light2
		)
	end
	b(c, "RoofRidge", 0, 22.8, 0, w + 3.8, 0.7, 1.5, C.goldDark)
	b(c, "Chimney", w * 0.3, 17, 3, 2, 7, 2, hex("7a4a3a"))
	smokeFrom(b(c, "ChimneyTop", w * 0.3, 24, 3, 2.6, 0.6, 2.6, C.stoneDark), 2, 1.4)
	-- Tuiles en écailles au bord de chaque rang
	local dark = roof:Lerp(Color3.new(), 0.2)
	for i = 0, 5 do
		local width, count = w + 3.2, 6
		for k = 0, count - 1 do
			local x = -width / 2 + (k + 0.5) * width / count + (i % 2) * 0.25
			for _, side in { -1, 1 } do
				ghost(
					b(
						c,
						"RoofTile",
						x,
						15.65 + i * 1.15,
						side * (7 - i * 1.15 + 0.1),
						width / count - 0.6,
						0.9,
						0.4,
						dark
					)
				).CastShadow =
					false
			end
		end
	end
	-- Lucarne au-dessus de la porte
	b(c, "Dormer", 0, 16.6, -4.6, 4, 3.6, 4.4, wall:Lerp(Color3.new(1, 1, 1), 0.2))
	b(c, "DormerWindow", 0, 17.4, -6.75, 2, 2, 0.4, hex("9a6222"), M.Neon)
	b(c, "DormerSill", 0, 17, -6.95, 2.8, 0.4, 0.7, C.woodDark)
	b(c, "DormerRoof", 0, 20.2, -5, 5.4, 0.7, 5.6, roof)
	b(c, "DormerRoof", 0, 20.9, -4.9, 3.4, 0.7, 5.2, light2)
	b(c, "DormerRidge", 0, 21.6, -4.9, 1.2, 0.4, 5.5, C.goldDark)
	-- Colombages croisés de l'étage, porche et lanterne
	b(c, "UpperPost", 0, 10.3, -5.6, 0.7, 5.6, 0.5, C.woodDark)
	b(c, "UpperBeam", 0, 15.24, -5.62, w + 1.4, 0.6, 0.5, C.woodDark)
	for _, side in { -1, 1 } do
		b(c, "PorchPost", side * 3, 0, -8.2, 0.7, 9, 0.7, C.woodDark)
		ghost(
			b(
				c,
				"PorchBrace",
				side * 2.4,
				7.7,
				-8.2,
				0.5,
				1.8,
				0.5,
				C.woodDark,
				nil,
				CFrame.Angles(0, 0, side * math.rad(-42))
			)
		)
	end
	b(c, "PorchRoof", 0, 9, -7.3, 7.6, 0.5, 4, roof)
	b(c, "PorchRoofTop", 0, 9.5, -7, 6.2, 0.45, 2.8, light2)
	ghost(b(c, "PorchLanternCap", 0, 8.75, -8.4, 1.1, 0.25, 1.1, C.goldDark))
	ghost(b(c, "PorchLantern", 0, 7.85, -8.4, 0.8, 0.9, 0.8, C.lamp, M.Neon))
	-- Lierre qui grimpe à un angle, tonneau de pluie, tas de bois
	for k = 0, 5 do
		local x = -w / 2 - 0.35 + (k % 2) * 0.5
		ghost(
			b(
				c,
				"Ivy",
				x,
				1 + k * 1.4,
				-5.45 + (k % 3) * 0.3,
				1.5 - k * 0.12,
				1.7,
				0.7,
				if k % 2 == 0 then hex("4f9a48") else hex("6fae4b")
			)
		).CastShadow =
			false
	end
	cyl(c, "RainBarrel", w / 2 + 1.6, 0, -3.8, 2.2, 2.8, C.wood)
	cyl(c, "RainWater", w / 2 + 1.6, 2.6, -3.8, 1.8, 0.26, C.water)
	for k = 0, 4 do
		local log = c.f
			* CFrame.new(
				-w / 2 - 1.5 + (k % 3) * 0.95 - (if k > 2 then -0.5 else 0.4),
				0.55 + (if k > 2 then 0.85 else 0),
				3
			)
		cylinder(
			c.m,
			"Firewood",
			0.95,
			3.4,
			log * CFrame.Angles(math.rad(90), 0, 0),
			if k % 2 == 0 then C.wood else C.woodLight
		)
	end
end

-- Maison-tortue : six pans et une carapace pour toit, clin d'œil à celle qui porte la ville
local function turtleHouse(parent: Instance, f: CFrame, wall: Color3, roof: Color3)
	local c: Ctx = { m = model(parent, "TurtleHouse"), f = f }
	local light2 = roof:Lerp(Color3.new(1, 1, 1), 0.16)
	hexBlock(c.m, "Foot", f * CFrame.new(0, 1, 0), 6.7, 1, C.stoneDark)
	hexBlock(c.m, "Walls", f * CFrame.new(0, 9.4, 0), 6, 8.4, wall)
	hexBlock(c.m, "Eave", f * CFrame.new(0, 10.2, 0), 8.6, 0.8, C.woodDark)
	for i, layer in { { 8.2, 1.7 }, { 7.5, 1.7 }, { 6.2, 1.6 }, { 4.3, 1.4 }, { 2.2, 1 } } do
		local top = 10.2 + ({ 1.7, 3.4, 5, 6.4, 7.4 })[i]
		hexBlock(c.m, "Shell", f * CFrame.new(0, top, 0), layer[1], layer[2], if i % 2 == 1 then roof else light2)
	end
	-- Écailles en relief sur la carapace
	for i = 0, 5 do
		local at = f * CFrame.new(0, 13.3, 0) * CFrame.Angles(0, math.rad(60 * i), 0)
		part(c.m, "ShellPlate", Vector3.new(4, 2.6, 0.8), at * CFrame.new(0, 0, -7.5), light2)
	end
	door(c, -6.1, roof:Lerp(Color3.new(), 0.35))
	-- La tête veille au-dessus de la porte
	b(c, "Head", 0, 10.4, -9, 3.4, 2.8, 3.8, C.skin)
	b(c, "Snout", 0, 10.4, -11.2, 2.6, 1.6, 1, C.skinLight)
	for _, side in { -1, 1 } do
		b(c, "Eye", side * 1.55, 11.9, -10, 0.5, 0.9, 0.9, hex("1c2a30"))
		window(c, f * CFrame.Angles(0, side * math.rad(60), 0) * CFrame.new(0, 4, -6.05), roof, hex("e8b23c"))
		window(c, f * CFrame.Angles(0, side * math.rad(120), 0) * CFrame.new(0, 4, -6.05), roof, hex("d8658a"))
	end
	b(c, "Tail", 0, 10.4, 8.8, 1.6, 1.2, 2.6, C.skin)
	-- Colombages d'angle, pattes, bord d'écailles et cœurs clairs sur la carapace
	for i = 0, 5 do
		local corner = f * CFrame.Angles(0, math.rad(60 * i + 30), 0)
		part(c.m, "CornerPost", Vector3.new(1.1, 8.4, 1), corner * CFrame.new(0, 5.2, -6.8), C.woodDark)
		local face = f * CFrame.Angles(0, math.rad(60 * i), 0)
		part(c.m, "ShellHeart", Vector3.new(2.2, 1.3, 0.6), face * CFrame.new(0, 13.3, -7.75), C.goldDark)
		for k = -1, 1 do
			local fringe = ghost(
				part(
					c.m,
					"ShellFringe",
					Vector3.new(2.5, 1, 0.4),
					face * CFrame.new(k * 3.1, 10.3, -8.7),
					roof:Lerp(Color3.new(), 0.2)
				)
			)
			fringe.CastShadow = false
		end
	end
	for _, yaw in { 50, 130, -50, -130 } do
		local paw = f * CFrame.Angles(0, math.rad(yaw), 0)
		part(c.m, "Paw", Vector3.new(3, 1.5, 3.4), paw * CFrame.new(0, 0.7, -8.4), C.skin)
		for k = -1, 1 do
			part(c.m, "Claw", Vector3.new(0.6, 0.6, 0.8), paw * CFrame.new(k * 0.95, 0.4, -10.3), CREAM)
		end
	end
	-- Clin d'œil, petite cheminée et lanterne sous le museau
	for _, side in { -1, 1 } do
		b(c, "EyeShine", side * 1.62, 12.3, -10.2, 0.5, 0.35, 0.35, WHITE)
		b(c, "Cheek", side * 1.35, 10.75, -11, 0.4, 0.5, 0.5, hex("e58fb6"))
	end
	b(c, "Chimney", 3.6, 14.6, 3, 1.8, 4.4, 1.8, hex("7a4a3a"))
	smokeFrom(b(c, "ChimneyTop", 3.6, 19, 3, 2.4, 0.5, 2.4, C.stoneDark), 2, 1.2)
	ghost(b(c, "SnoutLanternRope", 0, 9.5, -10.4, 0.2, 0.9, 0.2, C.woodDark))
	ghost(b(c, "SnoutLantern", 0, 8.4, -10.4, 0.9, 1.1, 0.9, C.lamp, M.Neon))
end

-- Phare du port : rayures, galerie et faisceau qui tourne
local function lighthouse(parent: Instance, foot: Vector3)
	local c: Ctx = { m = model(parent, "Lighthouse"), f = CFrame.lookAt(foot, Vector3.new(0, foot.Y, 60)) }
	local red, cream = hex("b83a30"), hex("e2d3b0")
	hexBlock(c.m, "Base", c.f * CFrame.new(0, 1.6, 0), 11, 3, C.stoneDark)
	hexBlock(c.m, "Base", c.f * CFrame.new(0, 3, 0), 9, 1.6, C.stone)
	for i = 0, 5 do
		cyl(c, "Tower", 0, 3 + i * 6.5, 0, 13.4 - i * 0.9, 6.5, if i % 2 == 0 then cream else red)
		if i % 2 == 0 and i > 0 then
			b(c, "Window", 0, 4.6 + i * 6.5, -(13.4 - i * 0.9) / 2, 1.8, 3, 0.6, hex("9a6222"), M.Neon)
		end
	end
	b(c, "DoorFrame", 0, 3, -6.6, 5, 7.6, 0.8, C.woodDark)
	b(c, "Door", 0, 3, -6.9, 4, 7, 0.6, red)
	b(c, "DoorStep", 0, 1.6, -9.6, 5, 0.7, 2, C.stone)
	b(c, "DoorStep", 0, 0, -11.6, 5, 0.9, 2.4, C.stone)
	hexBlock(c.m, "Gallery", c.f * CFrame.new(0, 43, 0), 6.4, 1, C.woodDark)
	for i = 0, 5 do
		local at = c.f * CFrame.new(0, 43, 0) * CFrame.Angles(0, math.rad(60 * i), 0)
		part(c.m, "GalleryRail", Vector3.new(7, 0.4, 0.4), at * CFrame.new(0, 2.6, -6), C.goldDark)
		part(
			c.m,
			"GalleryPost",
			Vector3.new(0.5, 2.6, 0.5),
			at * CFrame.Angles(0, math.rad(30), 0) * CFrame.new(0, 1.3, -6.8),
			C.goldDark
		)
		part(c.m, "LampPost", Vector3.new(0.6, 6, 0.6), at * CFrame.new(0, 3, -3.6), C.woodDark)
	end
	local lamp = cyl(c, "LampCore", 0, 43.4, 0, 4, 4.6, C.lamp, M.Neon)
	light(lamp, hex("ffd070"), 50, 1.4)
	hexBlock(c.m, "Roof", c.f * CFrame.new(0, 50.4, 0), 5.4, 1.4, red)
	hexBlock(c.m, "Roof", c.f * CFrame.new(0, 52, 0), 3.8, 1.6, red:Lerp(WHITE, 0.15))
	hexBlock(c.m, "Roof", c.f * CFrame.new(0, 53.6, 0), 2, 1.6, red)
	b(c, "RoofTip", 0, 53.6, 0, 1.2, 2.4, 1.2, C.gold)
	local beams = model(c.m, "Beams")
	for _, side in { -1, 1 } do
		for i, size in { 2.4, 4, 6 } do
			local ray = ghost(
				part(
					beams,
					"Ray",
					Vector3.new(16, size, size),
					CFrame.new(foot + Vector3.new(side * (i * 16 - 5), 45.7, 0)),
					hex("ffd98a"),
					M.Neon
				)
			)
			ray.Transparency = 0.8 + i * 0.045
			ray.CastShadow = false
		end
	end
	beams.WorldPivot = CFrame.new(foot + Vector3.new(0, 45.7, 0))
	tag(beams, "DecorSpin", { SpinSpeed = 14, SpinDistance = 420 })
end

-- Ballon amarré : une carapace gonflée, nacelle prête à partir
local function balloon(parent: Instance, foot: Vector3)
	local mooring: Ctx = { m = model(parent, "BalloonMooring"), f = CFrame.lookAt(foot, Vector3.new(0, foot.Y, 60)) }
	hexBlock(mooring.m, "Pad", mooring.f * CFrame.new(0, 0.9, 0), 9, 1.4, C.stoneDark)
	hexBlock(mooring.m, "PadTop", mooring.f * CFrame.new(0, 1.05, 0), 8, 0.6, C.woodLight)
	for i = 0, 2 do
		local at = mooring.f * CFrame.Angles(0, math.rad(120 * i + 60), 0)
		part(mooring.m, "Stake", Vector3.new(1.2, 2.4, 1.2), at * CFrame.new(0, 2, -6.4), C.woodDark)
		ghost(
			Hub.beam(
				mooring.m,
				"Tether",
				(at * CFrame.new(0, 3, -6.4)).Position,
				(at * CFrame.new(0, 14.4, -2)).Position,
				0.3,
				0.3,
				C.rope
			)
		)
	end
	local c: Ctx = { m = model(parent, "Balloon"), f = mooring.f * CFrame.new(0, 12, 0) }
	b(c, "Basket", 0, 0, 0, 6, 3.6, 6, C.wood)
	b(c, "BasketRim", 0, 3.6, 0, 6.8, 0.7, 6.8, C.woodDark)
	b(c, "BasketBand", 0, 1.4, 0, 6.3, 0.6, 6.3, C.goldDark)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			ghost(
				Hub.beam(
					c.m,
					"Rope",
					(c.f * CFrame.new(x * 2.9, 4, z * 2.9)).Position,
					(c.f * CFrame.new(x * 3.4, 12.4, z * 3.4)).Position,
					0.35,
					0.35,
					C.rope
				)
			)
			ghost(b(c, "Sandbag", x * 3.5, 1.2, z * 1.6, 1, 1.6, 1.2, C.rope))
		end
	end
	b(c, "Burner", 0, 7.6, 0, 1.6, 1.2, 1.6, C.goldDark)
	ghost(b(c, "Flame", 0, 8.8, 0, 1, 2, 1, hex("e0801a"), M.Neon))
	local y = 12
	for i, r in { 5, 8, 10.4, 11.4, 11.2, 9.6, 6.8, 3.4 } do
		y += 3.6
		hexBlock(
			c.m,
			"Envelope",
			c.f * CFrame.new(0, y, 0),
			r,
			3.6,
			if i % 3 == 1 then hex("b83a30") elseif i % 3 == 2 then hex("dba03a") else hex("e2d3b0")
		)
	end
	hexBlock(c.m, "Crown", c.f * CFrame.new(0, y + 0.8, 0), 1.6, 0.8, C.goldDark)
	for _, d in c.m:GetDescendants() do
		if d:IsA("BasePart") then
			ghost(d)
		end
	end
	(c.m :: Model).WorldPivot = c.f
	tag(c.m, "DecorSpin", { SpinSpeed = 0, BobHeight = 0.7, BobSpeed = 0.09, SpinDistance = 420 })
end

-- Potager clôturé
local function garden(parent: Instance, f: CFrame, crop: Color3)
	local c: Ctx = { m = model(parent, "Garden"), f = f }
	b(c, "Soil", 0, 0, 0, 8, 0.4, 6, hex("6a4630"))
	for row = -1, 1 do
		for k = -1, 1 do
			ghost(b(c, "Sprout", k * 2.4, 0.4, row * 1.8, 1.2, 0.8, 1.1, hex("5aa850")))
			ghost(b(c, "Crop", k * 2.4 + 0.1, 1.1, row * 1.8, 0.7, 0.7, 0.7, crop))
		end
	end
	for _, side in { -1, 1 } do
		b(c, "Fence", side * 4.5, 1.1, 0, 0.35, 0.4, 7, C.woodLight)
		for _, z in { -3.4, 0, 3.4 } do
			b(c, "FencePost", side * 4.5, 0, z, 0.6, 2, 0.6, C.wood)
		end
	end
	b(c, "Fence", 0, 1.1, 3.4, 8.6, 0.4, 0.35, C.woodLight)
end

local function stall(parent: Instance, f: CFrame, cloth: Color3, goods: { string })
	local c: Ctx = { m = model(parent, "Stall"), f = f }
	b(c, "Table", 0, 0, 0, 9, 2.7, 3, C.wood)
	b(c, "TableTop", 0, 2.7, 0, 9.6, 0.3, 3.6, C.woodLight)
	for i, color in goods do
		b(c, "Goods", -3.4 + (i - 1) * 2.3, 3, 0, 1.7, 1, 1.9, hex(color))
	end
	-- Cagettes devant l'étal, festons et ardoise
	for i = 0, 4 do
		ghost(b(c, "StallScallop", -4.4 + i * 2.2, 7.1, -3.5, 1.6, 0.9, 0.25, if i % 2 == 0 then cloth else WHITE))
	end
	for i, x in { -3, 0, 3 } do
		b(c, "StallPanel", x, 0.5, -1.55, 2.4, 1.7, 0.2, C.woodLight)
		b(c, "StallCrate", x, 3, -1, 1.9, 0.5, 0.3, C.woodDark)
		if i == 2 then
			b(c, "StallMark", x, 0.95, -1.65, 0.9, 0.9, 0.2, cloth, nil, CFrame.Angles(0, 0, math.rad(45)))
		end
	end
	for _, x in { -4.4, 4.4 } do
		b(c, "Pole", x, 0, 2.4, 0.6, 9.4, 0.6, C.woodDark)
		b(c, "Pole", x, 0, -2.4, 0.6, 8.2, 0.6, C.woodDark)
	end
	for i = 0, 4 do
		b(
			c,
			"Cloth",
			-4.4 + i * 2.2,
			8.7,
			0,
			2.2,
			0.4,
			7,
			if i % 2 == 0 then cloth else WHITE,
			nil,
			CFrame.Angles(math.rad(-13), 0, 0)
		)
	end
end

function Town.buildLife(): string
	local root = Hub.section("Life")
	local low = Hub.LEVEL.low + GROUND

	-- Quatre hameaux, au bord de la carapace
	local hamlets = {
		{ q = 2, r = -3, wall = "f0d9b0", roof = "b8543a", wall2 = "bcd8c8", roof2 = "3f7f8c" },
		{ q = -2, r = -1, wall = "e8c8a8", roof = "7a4fa0", wall2 = "f0e0b8", roof2 = "4f8f48" },
		{ q = 2, r = 1, wall = "f0d9b0", roof = "3f7f8c", wall2 = "e8c0a8", roof2 = "c8842c" },
		{ q = -2, r = 3, wall = "c8d8e4", roof = "b8543a", wall2 = "f0d9b0", roof2 = "5a6fb0" },
	}
	for _, h in hamlets do
		local f = site(h.q, h.r, Hub.LEVEL.low)
		house(root, f * CFrame.new(-9.4, 0, 9) * CFrame.Angles(0, math.rad(-12), 0), hex(h.wall), hex(h.roof), 13)
		turtleHouse(root, f * CFrame.new(9.4, 0, 10.4) * CFrame.Angles(0, math.rad(14), 0), hex(h.wall2), hex(h.roof2))
		garden(root, f * CFrame.new(-15, 0, -6) * CFrame.Angles(0, math.rad(-60), 0), hex(h.roof))
		-- Pas japonais, de l'escalier aux deux portes
		for _, stone in
			{ { 0, -13 }, { 0.6, -9.6 }, { -0.4, -6.2 }, { -3, -3.4 }, { -5.8, -1 }, { 2.8, -3.6 }, { 5.2, -0.8 } }
		do
			cylinder(root, "SteppingStone", 2.6, 0.24, f * CFrame.new(stone[1], 0.04, stone[2]), C.stone)
		end
	end
	local function on(q: number, r: number, x: number, z: number, yaw: number): CFrame
		return site(q, r, Hub.LEVEL.low) * CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
	end
	stall(root, on(2, -3, 14, -5, 40), hex("d8483a"), { "d8483a", "e2a838", "6fae4b", "e0669e" })
	npc(
		root,
		"Mila",
		"Sky Fruit",
		"These apples grew on a turtle!",
		on(2, -3, 16.4, -2.2, 40),
		hex("4fae5a"),
		hex("8a4a20"),
		hex("e2a838")
	)
	stall(root, on(-2, 3, 14, -5, 40), hex("2f8fd0"), { "c07a40", "e8c890", "c07a40", "e8c890" })
	npc(
		root,
		"Gaspard",
		"Baker",
		"Hot bread! The shell keeps it warm.",
		on(-2, 3, 16.4, -2.2, 40),
		WHITE,
		hex("5a3a22"),
		WHITE
	)
	npc(
		root,
		"Tobin",
		"Ropemaker",
		"A good rope never lets go.",
		on(3, 0, 13, 4, 10),
		hex("c8842c"),
		hex("3a2a22"),
		nil
	)
	npc(
		root,
		"Odette",
		"Village Elder",
		"She has been swimming for a thousand years. Shh, she's listening.",
		CFrame.lookAt(Vector3.new(10, 38.02, 346), Vector3.new(0, 38.02, 310)),
		hex("8f5fd0"),
		hex("e8e8f0"),
		hex("5a3a80")
	)

	-- Étangs : passerelle et cascade qui tombe dans le vide
	for _, side in { -1, 1 } do
		local q, r = side, if side > 0 then -3 else -2
		local center = Hub.hexAt(q, r, Hub.LEVEL.low)
		local pond = model(root, "Pond")
		local from, to = Hub.hexAt(0, -3, 0), Hub.hexAt(side * 2, if side > 0 then -3 else -1, 0)
		local bridge = CFrame.lookAt(center, center + (to - from) * Vector3.new(1, 0, 1))
		part(pond, "Bridge", Vector3.new(9, 0.7, 40), bridge * CFrame.new(0, 0.2, 0), C.woodLight)
		for i = -5, 5 do
			part(pond, "BridgePlank", Vector3.new(9.4, 0.1, 1.6), bridge * CFrame.new(0, 0.56, i * 3.6), C.wood)
		end
		-- Garde-corps, eau profonde, rochers et roseaux de la berge
		for _, edge in { -1, 1 } do
			for i = -2, 2 do
				part(
					pond,
					"BridgePost",
					Vector3.new(0.9, 3.2, 0.9),
					bridge * CFrame.new(edge * 4.9, 1.6, i * 9),
					C.woodDark
				)
			end
			part(pond, "BridgeRail", Vector3.new(0.6, 0.5, 37), bridge * CFrame.new(edge * 4.9, 2.9, 0), C.wood)
		end
		hexBlock(pond, "DeepWater", CFrame.new(center + Vector3.new(0, 0.17, 0)), 12, 0.2, hex("23809f"))
		for i = 0, 17 do
			local a = i / 18 * 2 * math.pi
			local p = center + Vector3.new(math.cos(a) * 19, 0, math.sin(a) * 19)
			local flowDir = ((center - Hub.CENTER) * Vector3.new(1, 0, 1)).Unit
			local away = (p - center).Unit
			if math.abs(bridge:PointToObjectSpace(p).X) < 7 or away:Dot(flowDir) > 0.9 then
				continue
			end
			local size = 1.8 + (i * 5 % 4) * 0.45
			part(
				pond,
				"BankRock",
				Vector3.new(size * 1.3, size, size),
				CFrame.new(p + Vector3.new(0, size * 0.3, 0)) * CFrame.Angles(0.2, a * 2, 0.1),
				if i % 2 == 0 then hex("8d8778") else hex("a39c88")
			)
			if i % 3 == 0 then
				for k = 0, 2 do
					local reed = p - away * (2.4 + k * 0.6) + Vector3.new(0, 0, k * 0.5)
					ghost(
						part(
							pond,
							"Reed",
							Vector3.new(0.35, 4 + k, 0.35),
							CFrame.new(reed + Vector3.new(0, 2 + k / 2, 0)),
							hex("5a8f42")
						)
					)
					ghost(
						part(
							pond,
							"ReedTip",
							Vector3.new(0.6, 1.2, 0.6),
							CFrame.new(reed + Vector3.new(0, 4.2 + k, 0)),
							hex("7a4a2a")
						)
					)
				end
			end
		end
		local out = (center - Hub.CENTER) * Vector3.new(1, 0, 1)
		local dir = out.Unit
		local edge = Hub.CENTER + dir * 196
		local flow = CFrame.lookAt(center + dir * 24, center + dir * 60)
		local length = (Vector3.new(edge.X, 0, edge.Z) - Vector3.new(center.X, 0, center.Z)).Magnitude - 22
		ghost(part(pond, "Stream", Vector3.new(11, 0.5, length), flow * CFrame.new(0, 0, -length / 2 + 6), C.water))
		local lip = flow * CFrame.new(0, 0, -length + 6)
		local fall = ghost(part(pond, "Waterfall", Vector3.new(11, 84, 1.6), lip * CFrame.new(0, -41.7, -0.8), C.water))
		fall.Transparency = 0.25
		for i = -1, 1 do
			local foam =
				ghost(part(pond, "Foam", Vector3.new(1.6, 84, 0.4), lip * CFrame.new(i * 3.4, -41.7, -1.9), C.cloud))
			foam.Transparency = 0.35
		end
		local mist = Instance.new("ParticleEmitter")
		mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
		mist.Color = ColorSequence.new(hex("eaf6ff"))
		mist.Transparency = NumberSequence.new(0.7, 1)
		mist.Size = NumberSequence.new(8, 20)
		mist.Lifetime = NumberRange.new(3, 5)
		mist.Speed = NumberRange.new(3, 6)
		mist.Rate = 5
		local foot = ghost(part(pond, "Mist", Vector3.new(12, 1, 6), lip * CFrame.new(0, -80, -3), C.cloud))
		foot.Transparency = 1
		mist.Parent = foot
		for i = 0, 6 do
			local a = i * 0.9 + side
			local p = center + Vector3.new(math.cos(a) * 13, 0.2, math.sin(a) * 13)
			if Hub.pathDistance(p) > 10 and math.abs(bridge:PointToObjectSpace(p).X) > 6.5 then
				ghost(cylinder(pond, "LilyPad", 3, 0.2, CFrame.new(p), hex("4f9a48")))
				ghost(
					part(
						pond,
						"LilyFlower",
						Vector3.new(0.9, 0.7, 0.9),
						CFrame.new(p + Vector3.new(0.3, 0.4, 0)),
						hex("f2abc9")
					)
				)
			end
		end
	end

	-- Quais : caisses, tonneaux, cordages près des pontons
	for _, side in { -1, 1 } do
		for _, z in { -12, 132 } do
			local c: Ctx =
				{ m = model(root, "Cargo"), f = CFrame.new(side * 122, low, z + (if z < 0 then -15 else 14)) }
			crate(c, 0, 0, 0, 3, 0.2)
			crate(c, 3.4, 0, 0.6, 2.4, -0.3)
			crate(c, 0.3, 3.25, 0.1, 2, 0.6)
			barrel(c, -3, 0.4)
			cyl(c, "RopeCoil", 6.6, 0, 0, 2.8, 0.9, C.rope)
		end
	end

	-- Lanternes de la place, chacune dans son bac fleuri
	for i = 0, 5 do
		local a = math.rad(30 + i * 60)
		local p = Hub.CENTER + Vector3.new(math.sin(a) * 47, Hub.LEVEL.high + GROUND, -math.cos(a) * 47)
		local at = CFrame.lookAt(p, Vector3.new(Hub.CENTER.X, p.Y, Hub.CENTER.Z))
		hexBlock(root, "LanternBed", at * CFrame.new(0, 1.2, 0), 3, 1.2, C.shell)
		hexBlock(root, "LanternBedRim", at * CFrame.new(0, 1.5, 0), 3.3, 0.4, C.bronze)
		for k = 0, 5 do
			local leaf = at * CFrame.Angles(0, math.rad(60 * k + 30), 0) * CFrame.new(0, 1.9, -2)
			ghost(part(root, "BedLeaves", Vector3.new(1.7, 0.9, 1.3), leaf, hex("4f9a48")))
			ghost(
				part(
					root,
					"BedFlower",
					Vector3.new(0.7, 0.6, 0.7),
					leaf * CFrame.new(0, 0.7, 0),
					if (k + i) % 2 == 0 then hex("e58fb6") else hex("e8b23c")
				)
			)
		end
		Hub.lantern(root, p + Vector3.new(0, 1.5, 0), true)
	end

	-- Arche de la queue : vers les bases
	local gate: Ctx =
		{ m = model(root, "BaseGate"), f = CFrame.lookAt(Vector3.new(0, low, -88), Vector3.new(0, low, 0)) }
	local red, blade = hex("b83a30"), hex("9aa2ae")
	for _, side in { -1, 1 } do
		local x = side * 14.5
		b(gate, "GateFoot", x, 0, 0, 7, 2.4, 7, C.stoneDark)
		b(gate, "GateFootCap", x, 2.4, 0, 7.6, 0.6, 7.6, C.goldDark)
		b(gate, "GatePillar", x, 3, 0, 5, 17.6, 5, C.shell)
		b(gate, "GateBand", x, 4.6, 0, 5.5, 0.8, 5.5, C.goldDark)
		b(gate, "GateBand", x, 18.4, 0, 5.5, 0.8, 5.5, C.goldDark)
		b(gate, "GateCap", x, 20.6, 0, 6.6, 1.2, 6.6, C.goldDark)
		-- Étendard à écu des deux côtés
		for _, face in { -1, 1 } do
			ghost(b(gate, "GateBanner", x, 7.4, face * 2.7, 3.6, 10, 0.3, red))
			ghost(b(gate, "GateBannerRod", x, 17.2, face * 2.8, 4.6, 0.5, 0.6, C.gold))
			for _, tail in { -1, 1 } do
				ghost(b(gate, "GateBannerTail", x + tail * 1.1, 6.2, face * 2.7, 1.4, 1.3, 0.3, red))
			end
			ghost(
				b(
					gate,
					"GateBannerMark",
					x,
					11.4,
					face * 2.85,
					2,
					2,
					0.3,
					C.gold,
					nil,
					CFrame.Angles(0, 0, math.rad(45))
				)
			)
		end
		-- Vasque tenue par quatre griffes
		local bowl = b(gate, "Brazier", x, 21.8, 0, 5, 1.8, 5, C.bronze)
		for _, cx in { -1, 1 } do
			for _, cz in { -1, 1 } do
				bar(
					gate,
					"BrazierClaw",
					Vector3.new(x + cx * 2.4, 21.8, cz * 2.4),
					Vector3.new(x + cx * 3.1, 25, cz * 3.1),
					0.8,
					C.gold
				)
			end
		end
		local flame = Instance.new("Fire")
		flame.Size = 9
		flame.Heat = 12
		flame.Parent = bowl
		light(bowl, hex("ff9a40"), 30, 1.2)
		-- Jambe de force, lanterne pendue et corne du linteau
		bar(gate, "GateBrace", Vector3.new(side * 12, 11.6, 0), Vector3.new(side * 8.4, 15.2, 0), 1.2, C.woodDark)
		ghost(b(gate, "GateLanternRope", side * 8.4, 12.6, 0, 0.25, 2.8, 0.25, C.rope))
		ghost(b(gate, "GateLanternCap", side * 8.4, 12.2, 0, 1.9, 0.4, 1.9, C.goldDark))
		ghost(b(gate, "GateLantern", side * 8.4, 10.6, 0, 1.4, 1.6, 1.4, C.lamp, M.Neon))
		bar(gate, "GateHorn", Vector3.new(side * 16.6, 19.4, 0), Vector3.new(side * 20.4, 21.4, 0), 1.7, C.goldDark)
		bar(gate, "GateHornTip", Vector3.new(side * 20, 21.1, 0), Vector3.new(side * 21.6, 24.4, 0), 1.1, C.gold)
	end
	b(gate, "GateBeam", 0, 15.2, 0, 24.2, 3.8, 3.4, C.shellLight)
	b(gate, "GateBeamTop", 0, 19, 0, 24.4, 0.8, 4.2, C.goldDark)
	-- Épées croisées sur un écu, au milieu du linteau
	for _, face in { -1, 1 } do
		disc(gate, "GateShield", 0, 22.6, face * 0.45, 6.6, 0.5, C.goldDark)
		disc(gate, "GateShieldIn", 0, 22.6, face * 0.6, 5.4, 0.5, red)
		for i, side in { -1, 1 } do
			local z = face * (0.95 + i * 0.12)
			local turn = CFrame.new(0, 22.6, z) * CFrame.Angles(0, 0, side * math.rad(42))
			local sword: Ctx = { m = gate.m, f = gate.f * turn }
			ghost(b(sword, "SwordBlade", 0, -2.2, 0, 0.9, 7.4, 0.25, blade))
			ghost(b(sword, "SwordTip", 0, 4.9, 0, 0.64, 0.64, 0.24, blade, nil, CFrame.Angles(0, 0, math.rad(45))))
			ghost(b(sword, "SwordGuard", 0, -2.8, 0, 2.8, 0.6, 0.4, C.gold))
			ghost(b(sword, "SwordGrip", 0, -4.4, 0, 0.6, 1.6, 0.36, C.woodDark))
		end
	end
	b(gate, "GateShieldFoot", 0, 19.8, 0, 3, 1.4, 1, C.goldDark)
	sign(gate, "GateSign", 0, 14.6, -2, 21, 4.6, "THE BASES", C.woodDark, WHITE)
	sign(
		{ m = gate.m, f = gate.f * CFrame.Angles(0, math.pi, 0) },
		"GateSignBack",
		0,
		14.6,
		-2,
		21,
		4.6,
		"SHELLPORT",
		C.woodDark,
		WHITE
	)
	for _, face in { -1, 1 } do
		for _, y in { 14.2, 19.1 } do
			b(gate, "GateSignRim", 0, y, face * 2, 21.8, 0.5, 0.8, C.gold)
		end
	end
	-- Et celle de la nuque
	local nape: Ctx =
		{ m = model(root, "NapeGate"), f = CFrame.lookAt(Vector3.new(0, low, 219), Vector3.new(0, low, 0)) }
	for _, side in { -1, 1 } do
		b(nape, "GatePost", side * 9, 0, 0, 1.4, 11, 1.4, C.woodDark)
	end
	b(nape, "GateBeam", 0, 10.4, 0, 21, 1.2, 1.6, C.woodDark)
	sign(nape, "GateSign", 0, 7.8, 0, 14, 2.4, "SKULL LOOKOUT", C.wood, WHITE)

	-- Deux silhouettes visibles de loin, sur la mousse au sud
	local towerFoot, balloonFoot = Vector3.new(113, 10.35, 186), Vector3.new(-113, 10.35, 186)
	lighthouse(root, towerFoot)
	balloon(root, balloonFoot)

	-- Végétation : sur le pourtour moussu, loin des passages, et quelques arbres dans les hameaux
	local green = model(root, "Greenery")
	local rng = Random.new(77)
	local scutes = Hub.scutes()
	local placed: { Vector3 } = {}
	local function clearOfLandmarks(p: Vector3): boolean
		return (p - towerFoot).Magnitude > 19 and (p - balloonFoot).Magnitude > 19
	end
	local trees, bushes = 0, 0
	for _ = 1, 3000 do
		if trees >= 46 and bushes >= 60 then
			break
		end
		local x, z = rng:NextNumber(-205, 205), rng:NextNumber(-125, 245)
		local p = Vector3.new(x, 10.4, z)
		local ratio = Hub.shellRatio(x, z)
		if ratio > 0.85 or Hub.pathDistance(p) < 17 then
			continue
		end
		local ok = clearOfLandmarks(p)
		for _, s in scutes do
			if ((s.center - p) * Vector3.new(1, 0, 1)).Magnitude < 28.5 then
				ok = false
			end
		end
		for _, o in placed do
			if (o - p).Magnitude < 9 then
				ok = false
			end
		end
		-- Lits des cascades
		local offset = p - Hub.CENTER
		if offset.Z < 0 and math.abs(math.deg(math.atan2(math.abs(offset.X), -offset.Z)) - 19) < 7 then
			ok = false
		end
		if not ok then
			continue
		end
		table.insert(placed, p)
		if trees < 46 and #placed % 2 == 0 then
			trees += 1
			-- Un arbre frôlait le portique de la Dimension : il recule, sans changer le tirage des autres
			if (p - Vector3.new(160, 10.4, 13)).Magnitude < 5 then
				p += Vector3.new(-1, 0, 6)
			end
			tree(green, p, rng:NextInteger(1, 4), rng:NextNumber(0.8, 1.35), rng:NextNumber(0, 6))
		else
			bushes += 1
			bush(
				green,
				p,
				if rng:NextNumber() < 0.5 then hex("4f9a48") else hex("3f8f6a"),
				({ hex("f2abc9"), hex("ffd257"), hex("fff4d8") })[rng:NextInteger(1, 3)]
			)
		end
	end
	-- Sous-bois : touffes d'herbe et pierres, jamais solides ni ombrées
	local under = model(root, "Undergrowth")
	local made = 0
	for _ = 1, 4000 do
		if made >= 120 then
			break
		end
		local x, z = rng:NextNumber(-205, 205), rng:NextNumber(-125, 245)
		local p = Vector3.new(x, 10.33, z)
		if Hub.shellRatio(x, z) > 0.9 or Hub.pathDistance(p) < 10 or not clearOfLandmarks(p) then
			continue
		end
		local free = true
		for _, s in scutes do
			if ((s.center - p) * Vector3.new(1, 0, 1)).Magnitude < 28 then
				free = false
			end
		end
		if not free then
			continue
		end
		made += 1
		local at = CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, 6), 0)
		local pieces: { BasePart } = {}
		if made % 4 == 0 then
			local size = rng:NextNumber(1.4, 3)
			table.insert(
				pieces,
				part(
					under,
					"Rock",
					Vector3.new(size * 1.4, size, size),
					at * CFrame.new(0, size * 0.25, 0) * CFrame.Angles(0.2, 0, 0.15),
					hex("8d8778")
				)
			)
		else
			for k = -1, 1 do
				table.insert(
					pieces,
					part(
						under,
						"Grass",
						Vector3.new(0.5, 1.7 - math.abs(k) * 0.4, 0.5),
						at * CFrame.new(k * 0.6, 0.6, k * 0.3) * CFrame.Angles(0, 0, k * -0.35),
						if k == 0 then hex("83bf5c") else hex("5aa04a")
					)
				)
			end
		end
		for _, piece in pieces do
			ghost(piece).CastShadow = false
		end
	end
	-- Crâne de la tortue : un petit cerisier, bien gagné
	tree(green, Vector3.new(-17, 38, 322), 2, 1.1, 0.4)
	bush(green, Vector3.new(18.3, 37.9, 320.3), hex("4f9a48"), hex("ffd257"))
	bush(green, Vector3.new(20.3, 37.9, 330.3), hex("3f8f6a"), hex("f2abc9"))
	-- Cerisiers derrière le spawn
	for _, side in { -1, 1 } do
		tree(green, Vector3.new(side * 21, Hub.LEVEL.low + 0.1, 186), 2, 0.95, side)
	end
	return Hub.close(root)
end

return Town
