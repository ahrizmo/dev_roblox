--!strict
-- Générateur du décor du Désert, lieu par lieu. Outil de construction, PAS mappé par Rojo (lancement : build_desert.luau).
--   Decor.buildTemple()     -- Temple des Obélisques (pyramide creuse, sanctuaire, tombeau caché)
--   Decor.buildCanyon()     -- Canyon des machines (gorge, foreuses et engrenages animés, tuyaux, wagonnet)
--   Decor.buildWindmills()  -- Champ des éoliennes (rotors animés, câbles, maison du gardien, squelette)
--   Decor.buildOasis()   -- refait Island/Isle_Oasis/Decor (grue-grappin, point d'eau, palmiers, camp, ruines…)
-- À relancer après Desert.buildGround(), qui remplace toute l'île.
--
-- Repère : le même que build_desert (x vers la droite en arrivant, z = distance depuis le pont du hub), mais y = hauteur
-- au-dessus du sol du lieu. Le centre de l'arène (rayon ~55) reste libre pour les captures.
-- Décor plat ou au-dessus de la tête : sans collision ni requête (les monstres et le grappin passent).

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local M = Enum.Material

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

-- Pas de matériau Metal : il reflète le ciel et l'or vire au vert
local C = {
	sand = hex("e8c27a"),
	sandLight = hex("efcf8d"),
	sandDark = hex("d6a75e"),
	stone = hex("d99445"),
	stoneLight = hex("e8b066"),
	stoneDark = hex("bd6833"),
	metal = hex("2f2c38"),
	metalLight = hex("4a4556"),
	gold = hex("e0a83a"),
	bronze = hex("8a5a35"),
	bronzeDark = hex("5b3a26"),
	glow = hex("ffe27a"),
	cyan = hex("4ff0e6"),
	cyanLight = hex("d8ecff"), -- lumière des pièces cyan : cyan pur, elle verdirait le grès
	crystal = hex("35cfd6"),
	water = hex("2fb9b5"),
	waterDeep = hex("177a86"),
	cactus = hex("4f9a45"),
	cactusDark = hex("3c7f3a"),
	leaf = hex("5fae3f"),
	leafDark = hex("3f8a3a"),
	flower = hex("ff6fa0"),
	dry = hex("b99a4a"),
	cloth = hex("c8463a"),
	clothLight = hex("f1dcae"),
	wood = hex("8a5a35"),
	clay = hex("b5603a"),
}

local Decor = {}

type Site = { folder: Instance, y: number, frame: CFrame, rng: Random, ground: RaycastParams }

local function world(): any
	return (Workspace :: any).Map.Worlds.AncientDesert
end

local function at(s: Site, x: number, y: number, z: number): CFrame
	return s.frame * CFrame.new(x, y + s.y, -z)
end

-- Hauteur du sol (gradins compris) au-dessus du niveau du lieu
local function groundAt(s: Site, x: number, z: number): number?
	local hit = Workspace:Raycast(at(s, x, 70, z).Position, Vector3.new(0, -90, 0), s.ground)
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

local function cylinder(
	parent: Instance,
	name: string,
	d: number,
	l: number,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local p = part(parent, name, Vector3.new(l, d, d), cf, color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

local function model(s: Site, name: string, parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent or s.folder
	return m
end

-- Poutre entre deux points du monde
local function beam(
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

local function light(p: BasePart, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = p
end

-- Balancement au vent autour de `pivot` (HubDecorController)
local function sway(m: Model, pivot: CFrame, angle: number, speed: number)
	m.WorldPivot = pivot
	m:SetAttribute("SwayAngle", angle)
	m:SetAttribute("SwaySpeed", speed)
	CollectionService:AddTag(m, "DecorSway")
end

-- Câble qui pend entre deux points (décor)
local function cable(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	sag: number,
	n: number,
	w: number,
	color: Color3,
	material: Enum.Material
)
	-- Câble lumineux en plusieurs morceaux : modèle parcouru par une impulsion (HubDecorController)
	local holder = parent
	if material == M.Neon and n >= 4 then
		local line = Instance.new("Model")
		line.Name = name .. "Line"
		line.Parent = parent
		CollectionService:AddTag(line, "EnergyLine")
		holder = line
	end
	local last = a
	for i = 1, n do
		local t = i / n
		local p = a:Lerp(b, t) - Vector3.new(0, sag * 4 * t * (1 - t), 0)
		local piece = ghost(beam(holder, name, last, p, w, w, color, material))
		piece.CastShadow = false
		piece:SetAttribute("Order", i)
		last = p
	end
end

----------------------------------------------------------------------------------------------------------------- Végétal

local function palm(s: Site, x: number, z: number, height: number, lean: number)
	local y = groundAt(s, x, z) or 0
	local m = model(s, "Palm")
	local yaw = s.rng:NextNumber(0, 360)
	local base = at(s, x, y, z) * CFrame.Angles(0, math.rad(yaw), 0)
	local segments = 6
	local step = height / segments
	local cf = base
	for i = 1, segments do
		local w = 2.6 - i * 0.2
		cf *= CFrame.Angles(0, 0, math.rad(lean))
		part(
			m,
			if i == 1 then "Trunk" else "PalmTrunk",
			Vector3.new(w, step + 0.3, w),
			cf * CFrame.new(0, step / 2, 0),
			C.wood,
			M.Wood
		)
		ghost(
			part(m, "Bark", Vector3.new(w + 0.4, 0.5, w + 0.4), cf * CFrame.new(0, step - 0.1, 0), C.bronzeDark, M.Wood)
		)
		cf *= CFrame.new(0, step, 0)
	end
	local top = CFrame.new(cf.Position)
	local crown = model(s, "Crown", m) -- palmes et noix : bercées par le vent autour du sommet du tronc
	for i = 0, 7 do
		local dir = top * CFrame.Angles(0, math.rad(i * 45 + yaw), 0)
		local color = if i % 2 == 0 then C.leaf else C.leafDark
		local a = dir * CFrame.new(0, 0.6, 0) * CFrame.Angles(math.rad(14), 0, 0)
		ghost(part(crown, "Leaf", Vector3.new(2, 0.45, 4.6), a * CFrame.new(0, 0, -2.3), color, M.Grass))
		local b = a * CFrame.new(0, 0, -4.4) * CFrame.Angles(math.rad(-32), 0, 0)
		ghost(part(crown, "Leaf", Vector3.new(2.5, 0.4, 4.4), b * CFrame.new(0, 0, -2.1), color, M.Grass))
		local c = b * CFrame.new(0, 0, -4) * CFrame.Angles(math.rad(-34), 0, 0)
		ghost(part(crown, "Leaf", Vector3.new(1.5, 0.35, 3.4), c * CFrame.new(0, 0, -1.6), color, M.Grass))
	end
	for i = 0, 2 do
		local c = top * CFrame.Angles(0, math.rad(i * 120 + yaw), 0) * CFrame.new(0, -0.7, -1.2)
		ghost(part(crown, "Coconut", Vector3.one * 1.1, c, C.bronzeDark, M.Wood))
	end
	sway(crown, top, 6, 0.28)
end

local function cactus(s: Site, x: number, z: number, h: number)
	local y = groundAt(s, x, z)
	if y == nil then
		return
	end
	local m = model(s, "Cactus")
	local base = at(s, x, y, z) * CFrame.Angles(0, math.rad(s.rng:NextNumber(0, 360)), 0)
	local w = h * 0.2 + 0.6
	part(m, "Trunk", Vector3.new(w, h, w), base * CFrame.new(0, h / 2 - 0.2, 0), C.cactus)
	for _, side in { -1, 1 } do
		ghost(
			part(
				m,
				"Rib",
				Vector3.new(0.3, h - 1, w + 0.2),
				base * CFrame.new(side * w * 0.28, h / 2 - 0.4, 0),
				C.cactusDark
			)
		)
		local up = h * (if side == 1 then 0.42 else 0.58)
		local aw = w * 0.7
		local reach = w / 2 + aw * 0.9
		part(m, "Branch", Vector3.new(aw * 1.8, aw, aw), base * CFrame.new(side * reach, up, 0), C.cactus)
		local tall = h * (if side == 1 then 0.36 else 0.26)
		part(
			m,
			"Branch",
			Vector3.new(aw - 0.1, tall, aw - 0.12),
			base * CFrame.new(side * (reach + aw * 0.5), up + tall / 2 + aw * 0.4, 0),
			C.cactusDark
		)
	end
	if h > 5 then
		ghost(part(m, "Flower", Vector3.new(1.2, 0.6, 1.2), base * CFrame.new(0.2, h, 0), C.flower))
		ghost(part(m, "FlowerHeart", Vector3.new(0.5, 0.3, 0.5), base * CFrame.new(0.2, h + 0.4, 0), C.glow))
	end
end

local function tuft(s: Site, x: number, z: number, colors: { Color3 }, h: number)
	local y = groundAt(s, x, z)
	if y == nil then
		return
	end
	local m = model(s, "Tuft")
	local base = at(s, x, y, z) * CFrame.Angles(0, math.rad(s.rng:NextNumber(0, 360)), 0)
	for i = 1, 3 do
		local tilt = CFrame.Angles(0, math.rad(i * 120), 0) * CFrame.Angles(math.rad(-20), 0, 0)
		local tall = h * s.rng:NextNumber(0.7, 1.15)
		local blade = part(
			m,
			"Blade",
			Vector3.new(0.6, tall, 0.3),
			base * tilt * CFrame.new(0, tall / 2 - 0.1, -0.35),
			colors[i % #colors + 1],
			M.Grass
		)
		ghost(blade).CastShadow = false
	end
end

local function pebbles(s: Site, x: number, z: number, size: number)
	local y = groundAt(s, x, z)
	if y == nil then
		return
	end
	local m = model(s, "Pebbles")
	for i = 1, 3 do
		local k = size * (1.15 - i * 0.25)
		local cf = at(s, x + (i - 2) * size * 0.9, y + k * 0.25, z + s.rng:NextNumber(-1, 1) * size * 0.6)
			* CFrame.Angles(0, math.rad(s.rng:NextNumber(0, 90)), 0)
		local p = part(
			m,
			"Pebble",
			Vector3.new(k, k * 0.75, k * 0.85),
			cf,
			if i == 2 then C.stoneDark else C.stone,
			M.Sandstone
		)
		if size < 1.6 then
			ghost(p)
		end
	end
end

-- Dune basse en fines couches (0,5 stud : se monte en marchant)
local function dune(s: Site, x: number, z: number, rx: number, rz: number, layers: number, yaw: number)
	local m = model(s, "DuneLayers")
	local base = at(s, x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
	for i = 1, layers do
		local k = 1 - (i - 1) / layers * 0.85
		local top = i * 0.5
		-- sommet décalé : pente douce d'un côté, raide de l'autre
		local c = base * CFrame.new((1 - k) * rx * 0.45, top - 0.5, 0)
		local color = if i % 2 == 0 then C.sandLight else C.sand
		part(m, "SandLayer", Vector3.new(rx * 2 * k, 1, rz * 1.1 * k), c, color, M.Sand)
		part(m, "SandLayer", Vector3.new(rx * 1.5 * k, 1, rz * 1.65 * k), c, color, M.Sand)
		part(m, "SandLayer", Vector3.new(rx * 0.95 * k, 1, rz * 2 * k), c, color, M.Sand)
	end
end

------------------------------------------------------------------------------------------------------------ Grue-grappin

local function buildCrane(s: Site)
	local m = model(s, "GrappleCrane")
	local cx, cz = -28, 278
	-- Socle à degrés
	for i, w in { 26, 22, 18 } do
		part(
			m,
			"Plinth",
			Vector3.new(w, 2.4, w),
			at(s, cx, i * 2.2 - 1.2, cz),
			if i % 2 == 1 then C.stone else C.stoneLight,
			M.Sandstone
		)
	end
	for _, dx in { -1, 1 } do
		for _, dz in { -1, 1 } do
			part(
				m,
				"PlinthPost",
				Vector3.new(3, 5.4, 3),
				at(s, cx + dx * 11.2, 2.7, cz + dz * 11.2),
				C.stoneDark,
				M.Sandstone
			)
			part(
				m,
				"PlinthPostCap",
				Vector3.new(3.6, 0.7, 3.6),
				at(s, cx + dx * 11.2, 5.7, cz + dz * 11.2),
				C.gold,
				M.SmoothPlastic
			)
		end
	end
	-- Tourelle
	cylinder(m, "Turntable", 15, 1.6, at(s, cx, 6.2, cz) * UPRIGHT, C.metal, M.SmoothPlastic)
	cylinder(m, "TurntableRing", 15.8, 0.7, at(s, cx, 6.4, cz) * UPRIGHT, C.gold, M.SmoothPlastic)
	cylinder(m, "Turret", 11.5, 9, at(s, cx, 11.4, cz) * UPRIGHT, C.bronzeDark, M.SmoothPlastic)
	for _, y in { 8.2, 14.4 } do
		cylinder(m, "TurretRing", 12.4, 0.9, at(s, cx, y, cz) * UPRIGHT, C.gold, M.SmoothPlastic)
	end
	for i = 0, 5 do
		local cf = at(s, cx, 11.3, cz) * CFrame.Angles(0, math.rad(i * 60), 0) * CFrame.new(0, 0, -5.75)
		ghost(part(m, "TurretGlow", Vector3.new(1.2, 3, 0.5), cf, C.cyan, M.Neon))
	end
	-- Contrepoids, à l'arrière
	part(m, "CounterBeam", Vector3.new(4, 2, 14), at(s, cx, 17, cz + 8), C.bronze, M.SmoothPlastic)
	part(m, "Counterweight", Vector3.new(9, 8, 5), at(s, cx, 15, cz + 15.5), C.metal, M.SmoothPlastic)
	part(m, "CounterBand", Vector3.new(9.5, 1.2, 5.5), at(s, cx, 15, cz + 15.5), C.gold, M.SmoothPlastic)

	-- Flèche en deux tronçons : deux longerons et des traverses
	local pivot = at(s, cx, 19, cz - 1)
	local elbow = at(s, cx - 9, 78, cz - 16)
	local tip = at(s, cx + 24, 66, cz - 94)
	local function boom(a: Vector3, b: Vector3, width: number, ties: number)
		local look = CFrame.lookAt(a, b)
		local side, up = look.RightVector * width / 2, look.UpVector * width * 0.42
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				ghost(
					beam(
						m,
						"Boom",
						a + side * sx + up * sy,
						b + side * sx * 0.65 + up * sy * 0.6,
						1,
						1,
						C.bronze,
						M.SmoothPlastic
					)
				)
			end
		end
		for i = 1, ties do
			local t = (i - 0.5) / ties
			local p, k = a:Lerp(b, t), 1 - 0.35 * t
			ghost(
				part(
					m,
					"BoomTie",
					Vector3.new(width * k + 0.6, 0.7, 0.7),
					look.Rotation + (p + up * k),
					C.bronzeDark,
					M.SmoothPlastic
				)
			)
			ghost(
				part(
					m,
					"BoomTie",
					Vector3.new(width * k + 0.6, 0.7, 0.7),
					look.Rotation + (p - up * k),
					C.bronzeDark,
					M.SmoothPlastic
				)
			)
			local q = a:Lerp(b, math.min(1, t + 0.5 / ties))
			local sgn = if i % 2 == 0 then 1 else -1
			for _, sx in { -1, 1 } do
				ghost(
					beam(
						m,
						"BoomBrace",
						p + side * sx * k + up * k * sgn,
						q + side * sx * k - up * k * sgn,
						0.5,
						0.5,
						C.bronzeDark,
						M.SmoothPlastic
					)
				)
			end
		end
	end
	boom(pivot.Position, elbow.Position, 7.4, 7)
	boom(elbow.Position, tip.Position, 6.4, 9)
	-- Articulations dorées (axe horizontal, en travers de la flèche)
	for _, j in { { pivot, 8, 9.6 }, { elbow, 9.4, 9.4 }, { tip, 6.4, 6.6 } } do
		local cf: CFrame = CFrame.lookAt(
			(j[1] :: CFrame).Position,
			(j[1] :: CFrame).Position + (tip.Position - elbow.Position) * Vector3.new(1, 0, 1)
		)
		ghost(cylinder(m, "Joint", j[2] :: number, j[3] :: number, cf, C.gold, M.SmoothPlastic))
		ghost(cylinder(m, "JointCore", (j[2] :: number) * 0.5, (j[3] :: number) + 0.8, cf, C.metal, M.SmoothPlastic))
	end
	-- Câble lumineux : tourelle -> coude -> pointe -> grappin
	local high = Vector3.new(0, 5.6, 0)
	cable(m, "GlowCable", at(s, cx, 20, cz + 14).Position, elbow.Position + high, 0, 1, 0.5, C.glow, M.Neon)
	cable(m, "GlowCable", elbow.Position + high, tip.Position + Vector3.new(0, 2.8, 0), 4, 8, 0.5, C.glow, M.Neon)
	local hookY = tip.Position - Vector3.new(0, 32, 0)
	cable(m, "GlowCable", tip.Position - Vector3.new(0, 2.4, 0), hookY, 0, 1, 0.6, C.glow, M.Neon)

	-- Grappin géant suspendu, qui tourne doucement
	local claw = model(s, "GiantClaw", m)
	local hub = CFrame.new(hookY - Vector3.new(0, 1.5, 0))
	local core = ghost(cylinder(claw, "ClawHub", 4.6, 3, hub * UPRIGHT, C.gold, M.SmoothPlastic))
	ghost(cylinder(claw, "ClawBand", 5.2, 0.9, hub * UPRIGHT, C.metal, M.SmoothPlastic))
	ghost(
		part(
			claw,
			"ClawGem",
			Vector3.one * 2.2,
			hub * CFrame.new(0, -2.4, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45)),
			C.cyan,
			M.Neon
		)
	)
	light(core, C.cyanLight, 26, 0.6)
	for i = 0, 3 do
		local f = hub * CFrame.Angles(0, math.rad(i * 90 + 45), 0)
		local points = {
			Vector3.new(0, -0.6, -1.8),
			Vector3.new(0, -1.4, -6),
			Vector3.new(0, -5.6, -7.6),
			Vector3.new(0, -9.4, -5),
		}
		for n = 1, 3 do
			local w = 2.1 - n * 0.35
			ghost(
				beam(
					claw,
					"ClawFinger",
					f * points[n],
					f * points[n + 1],
					w,
					w,
					if n == 3 then C.gold else C.metalLight,
					M.SmoothPlastic
				)
			)
		end
	end
	claw.WorldPivot = hub
	claw:ScaleTo(1.6)
	claw:SetAttribute("SpinSpeed", 14)
	CollectionService:AddTag(claw, "DecorSpin")
	-- Marches du socle, côté arène
	for i = 1, 12 do
		part(
			m,
			"PlinthStep",
			Vector3.new(8, 0.55 * i - 0.05, 1.5),
			at(s, cx, 0.275 * i - 0.025, cz - 27.75 + i * 1.5),
			C.sandLight,
			M.Sandstone
		)
	end
	-- Pupitre de commande : leviers et cadran
	part(m, "Console", Vector3.new(4.4, 2.6, 1.8), at(s, cx + 5.2, 6.7, cz - 7.9), C.bronzeDark, M.SmoothPlastic)
	ghost(part(m, "ConsoleTop", Vector3.new(4.8, 0.4, 2.2), at(s, cx + 5.2, 8.2, cz - 7.9), C.gold, M.SmoothPlastic))
	for i = -1, 1 do
		ghost(
			part(
				m,
				"Lever",
				Vector3.new(0.35, 2, 0.35),
				at(s, cx + 5.2 + i * 1.3, 9.2, cz - 7.9) * CFrame.Angles(math.rad(i * 18), 0, 0),
				C.metal,
				M.SmoothPlastic
			)
		)
		ghost(part(m, "LeverKnob", Vector3.one * 0.7, at(s, cx + 5.2 + i * 1.3, 10.3, cz - 7.9 + i * 0.35), C.cloth))
	end
end

------------------------------------------------------------------------------------------------------------- Point d'eau

local function buildPond(s: Site, cx: number, cz: number, rx: number, rz: number)
	local m = model(s, "Pond")
	local step = 4
	local function half(dz: number): number
		local k = 1 - (dz / rz) ^ 2
		return if k <= 0 then 0 else math.sqrt(k) * rx * (1 + 0.12 * math.sin(dz * 0.35 + 1))
	end
	local rowsN = math.floor(rz / step)
	for r = -rowsN, rowsN do
		local dz = r * step
		local w = math.floor(half(dz) / 2) * 4
		if w > 0 then
			ghost(part(m, "PondBed", Vector3.new(w, 0.2, step), at(s, cx, 0, cz + dz), C.waterDeep, M.Slate))
			local water = ghost(part(m, "Water", Vector3.new(w, 0.3, step), at(s, cx, 0.32, cz + dz), C.water, M.Glass))
			water.Transparency = 0.25
			water.Reflectance = 0.12
			water.CastShadow = false
		end
	end
	-- Bordure de pierres
	local n = 34
	for i = 1, n do
		local a = i / n * 2 * math.pi
		local dz = math.sin(a) * (rz + 1.6)
		local x = cx + math.cos(a) * (rx + 2.6) * (1 + 0.12 * math.sin(dz * 0.35 + 1))
		local w = s.rng:NextNumber(3.4, 5.4)
		local h = s.rng:NextNumber(0.5, 1.5) + (i % 3) * 0.05
		local cf = at(s, x, h / 2 - 0.2, cz + dz) * CFrame.Angles(0, a + s.rng:NextNumber(-0.3, 0.3), 0)
		part(
			m,
			"Bank",
			Vector3.new(s.rng:NextNumber(3, 4.4), h + 0.4, w),
			cf,
			if i % 3 == 0 then C.stoneDark elseif i % 3 == 1 then C.stone else C.stoneLight,
			M.Sandstone
		)
	end
	-- Nénuphars et roseaux
	for i = 1, 7 do
		local a = i * 2.4
		local x, z = cx + math.cos(a) * rx * 0.62, cz + math.sin(a) * rz * 0.6
		ghost(
			part(m, "LilyPad", Vector3.new(2.6, 0.12, 2.6), at(s, x, 0.55, z) * CFrame.Angles(0, a, 0), C.leaf, M.Grass)
		)
		if i % 2 == 0 then
			ghost(
				part(
					m,
					"LilyFlower",
					Vector3.new(1, 0.7, 1),
					at(s, x, 0.95, z) * CFrame.Angles(0, a + 0.7, 0),
					C.flower
				)
			)
		end
	end
	for i = 1, 16 do
		local a = i / 16 * 2 * math.pi + 0.2
		tuft(
			s,
			cx + math.cos(a) * (rx + 6.5),
			cz + math.sin(a) * (rz + 5),
			{ C.leaf, C.leafDark },
			s.rng:NextNumber(2, 3.6)
		)
	end
	local anchor = ghost(part(m, "WaterSparkles", Vector3.new(rx * 1.3, 0.2, rz * 1.3), at(s, cx, 0.6, cz), C.water))
	anchor.Transparency = 1
	anchor.CastShadow = false
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(hex("c9fffb"))
	e.LightEmission = 0.8
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.4, 0.35),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Lifetime = NumberRange.new(1, 2)
	e.Rate = 7
	e.Speed = NumberRange.new(0.3, 1)
	e.Parent = anchor
end

local function crystals(s: Site, x: number, z: number, scale: number, lit: boolean)
	local y = groundAt(s, x, z) or 0
	local m = model(s, "Crystals")
	for i, d in
		{
			{ 0, 0, 9, 3, 0 },
			{ 2.6, 0.6, 6, 2.2, 16 },
			{ -2.4, 0.8, 5, 2, -18 },
			{ 0.5, -2.4, 4, 1.8, 8 },
			{ -0.8, 2.4, 3.4, 1.5, -10 },
		}
	do
		local h, w = d[3] * scale, d[4] * scale
		local cf = at(s, x + d[1] * scale, y, z + d[2] * scale) * CFrame.Angles(0, i * 0.9, math.rad(-d[5]))
		local body = part(
			m,
			"Crystal",
			Vector3.new(w, h, w),
			cf * CFrame.new(0, h / 2 - 0.6, 0),
			if i % 2 == 0 then C.cyan else C.crystal,
			M.Glass
		)
		body.Transparency = 0.12
		body.Reflectance = 0.08
		ghost(
			part(
				m,
				"CrystalTip",
				Vector3.new(w * 0.62, w * 0.62, w * 0.62),
				cf * CFrame.new(0, h - 0.6, 0) * CFrame.Angles(math.rad(45), 0, math.rad(35)),
				C.cyan,
				M.Neon
			)
		)
		if i == 1 and lit then
			light(body, C.cyanLight, 26 * math.max(1, scale * 0.8), 1.3)
			body:SetAttribute("MaxBrightness", 4)
			CollectionService:AddTag(body, "DecorPulseLight")
		end
	end
end

--------------------------------------------------------------------------------------------------------- Machines, ruines

-- Tourelle sombre à dôme, avec un gros tuyau qui plonge dans le sol
local function buildPump(s: Site, x: number, z: number)
	local m = model(s, "PumpTower")
	part(m, "Base", Vector3.new(16, 2, 16), at(s, x, 0.8, z), C.stone, M.Sandstone)
	part(m, "Base", Vector3.new(13.4, 1.6, 13.4), at(s, x, 2.5, z), C.stoneLight, M.Sandstone)
	cylinder(m, "Tower", 9.4, 13, at(s, x, 9.6, z) * UPRIGHT, C.metal, M.SmoothPlastic)
	for _, y in { 4.4, 10, 15.6 } do
		cylinder(m, "TowerRing", 10.4, 1, at(s, x, y, z) * UPRIGHT, C.gold, M.SmoothPlastic)
	end
	for i = 0, 3 do
		local cf = at(s, x, 7.4, z) * CFrame.Angles(0, math.rad(i * 90), 0) * CFrame.new(0, 0, -4.6)
		ghost(part(m, "Window", Vector3.new(1.8, 3, 0.6), cf, C.cyan, M.Neon))
		ghost(part(m, "WindowFrame", Vector3.new(2.6, 0.6, 1), cf * CFrame.new(0, 1.8, 0), C.gold, M.SmoothPlastic))
	end
	for i, d in { 12.6, 10, 7, 4 } do
		cylinder(
			m,
			"Roof",
			d,
			1.5,
			at(s, x, 15.4 + i * 1.4, z) * UPRIGHT,
			if i % 2 == 0 then C.metal else C.metalLight,
			M.SmoothPlastic
		)
	end
	part(m, "Spire", Vector3.new(1, 4, 1), at(s, x, 24, z), C.gold, M.SmoothPlastic)
	-- Tuyau coudé
	local a, d = at(s, x + 4, 7, z - 1), 6
	cylinder(m, "Pipe", d, 9, a * CFrame.new(4.5, 0, 0), C.metalLight, M.SmoothPlastic)
	cylinder(m, "PipeRing", d + 1.2, 1.2, a * CFrame.new(4, 0, 0), C.gold, M.SmoothPlastic)
	local ball = part(m, "PipeElbow", Vector3.one * d, a * CFrame.new(9, 0, 0), C.metalLight, M.SmoothPlastic)
	ball.Shape = Enum.PartType.Ball
	cylinder(m, "Pipe", d, 8, a * CFrame.new(9, -4, 0) * UPRIGHT, C.metalLight, M.SmoothPlastic)
	cylinder(m, "PipeRing", d + 1.2, 1.2, a * CFrame.new(9, -5.6, 0) * UPRIGHT, C.gold, M.SmoothPlastic)
end

-- Gros tuyau qui sort de la falaise et plonge vers le vide (vu depuis le pont)
local function cliffPipe(s: Site, x: number, y: number)
	local from = at(s, x, y, -90).Position
	local hit = Workspace:Raycast(from, s.frame.LookVector * 130, s.ground)
	if hit == nil then
		return
	end
	local z = -90 + hit.Distance
	local m = model(s, "CliffPipe")
	local along = CFrame.Angles(0, math.rad(90), 0)
	local d = 9
	cylinder(m, "Pipe", d, 16, at(s, x, y, z) * along, C.metal, M.SmoothPlastic)
	cylinder(m, "PipeRing", d + 2, 2, at(s, x, y, z - 1.5) * along, C.gold, M.SmoothPlastic)
	cylinder(m, "PipeRing", d + 1.2, 1.4, at(s, x, y, z - 6.5) * along, C.gold, M.SmoothPlastic)
	part(m, "PipeElbow", Vector3.one * d, at(s, x, y, z - 8), C.metal, M.SmoothPlastic).Shape = Enum.PartType.Ball
	cylinder(m, "Pipe", d, 20, at(s, x, y - 10, z - 8) * UPRIGHT, C.metal, M.SmoothPlastic)
	cylinder(m, "PipeRing", d + 1.2, 1.4, at(s, x, y - 6, z - 8) * UPRIGHT, C.gold, M.SmoothPlastic)
	cylinder(m, "PipeRing", d + 2, 2, at(s, x, y - 19.4, z - 8) * UPRIGHT, C.gold, M.SmoothPlastic)
	ghost(cylinder(m, "PipeMouth", d - 2, 0.6, at(s, x, y - 20.4, z - 8) * UPRIGHT, C.cyan, M.Neon))
end

local function pylon(s: Site, x: number, z: number): Vector3
	local m = model(s, "Pylon")
	part(m, "Base", Vector3.new(6.4, 2, 6.4), at(s, x, 0.9, z), C.stoneDark, M.Sandstone)
	part(m, "Base", Vector3.new(5.2, 1.4, 5.2), at(s, x, 2.5, z), C.stone, M.Sandstone)
	for i = 1, 4 do
		local w = 4.2 - i * 0.35
		part(
			m,
			"Shaft",
			Vector3.new(w, 4.2, w),
			at(s, x, 1.1 + i * 4.1, z),
			if i % 2 == 0 then C.stoneLight else C.stone,
			M.Sandstone
		)
		if i < 4 then
			ghost(
				part(m, "Rune", Vector3.new(0.9, 1.9, w + 0.3), at(s, x, 1.2 + i * 4.1, z), C.bronzeDark, M.Sandstone)
			)
		end
	end
	part(m, "Tip", Vector3.new(2.2, 1.4, 2.2), at(s, x, 20.2, z), C.gold, M.SmoothPlastic)
	part(m, "Tip", Vector3.new(1.2, 1.4, 1.2), at(s, x, 21.4, z), C.gold, M.SmoothPlastic)
	return at(s, x, 18.6, z).Position
end

local function column(s: Site, x: number, z: number, drums: number, fallen: boolean)
	local m = model(s, "RuinColumn")
	part(m, "Foot", Vector3.new(6, 1.2, 6), at(s, x, 0.4, z), C.stoneDark, M.Sandstone)
	for i = 1, drums do
		local cf = at(s, x, 1 + (i - 0.5) * 3, z) * CFrame.Angles(0, i * 0.4, 0)
		cylinder(
			m,
			"Drum",
			if i % 2 == 0 then 4 else 4.3,
			3,
			cf * UPRIGHT,
			if i % 2 == 0 then C.stone else C.stoneLight,
			M.Sandstone
		)
	end
	if fallen then
		local side = at(s, x + 8, 1.6, z + 2) * CFrame.Angles(0, 0.5, 0)
		cylinder(m, "Drum", 4.1, 7, side, C.stone, M.Sandstone)
		cylinder(m, "DrumBand", 4.5, 0.8, side * CFrame.new(2.4, 0, 0), C.stoneDark, M.Sandstone)
	else
		part(m, "Capital", Vector3.new(5.6, 1.2, 5.6), at(s, x, 1.6 + drums * 3, z), C.stoneDark, M.Sandstone)
	end
end

-- Portail de retour : arche autour de la dalle ReturnPortalSpot (z 12 à 28, x 26)
local function buildReturnArch(s: Site)
	local m = model(s, "ReturnArch")
	for _, z in { 10.4, 29.6 } do
		part(m, "Pillar", Vector3.new(4.4, 13, 3), at(s, 26, 6.5, z), C.stone, M.Sandstone)
		part(m, "PillarFoot", Vector3.new(5.4, 1.4, 4), at(s, 26, 0.6, z), C.stoneDark, M.Sandstone)
		ghost(part(m, "PillarGlow", Vector3.new(4.8, 6, 0.7), at(s, 26, 6.8, z), C.cyan, M.Neon))
	end
	part(m, "Lintel", Vector3.new(5, 2.6, 24.4), at(s, 26, 14.3, 20), C.stoneLight, M.Sandstone)
	part(m, "LintelTop", Vector3.new(4, 1.6, 15), at(s, 26, 16.4, 20), C.stone, M.Sandstone)
	part(m, "LintelGem", Vector3.new(5.6, 1.8, 2.4), at(s, 26, 14.3, 20), C.gold, M.SmoothPlastic)
	local veil = ghost(part(m, "Veil", Vector3.new(0.4, 11.8, 16.2), at(s, 26, 7, 20), C.cyan, M.ForceField))
	veil.Transparency = 0.2
	veil.CastShadow = false
	light(veil, C.cyanLight, 20, 1)
end

---------------------------------------------------------------------------------------------------------- Camp, panneaux

local function buildCamp(s: Site, x: number, z: number)
	local m = model(s, "ExplorerCamp")
	local base = at(s, x, 0, z) * CFrame.Angles(0, math.rad(-35), 0)
	ghost(part(m, "Rug", Vector3.new(13, 0.16, 10), base * CFrame.new(0, 0.06, 0), C.cloth, M.Fabric))
	ghost(part(m, "RugTrim", Vector3.new(10.5, 0.16, 7.5), base * CFrame.new(0, 0.12, 0), C.clothLight, M.Fabric))
	for _, dx in { -7, 7 } do
		for _, dz in { -5.5, 5.5 } do
			local h = if dz > 0 then 9 else 11.4
			part(m, "TentPole", Vector3.new(0.6, h, 0.6), base * CFrame.new(dx, h / 2, dz), C.wood, M.Wood)
		end
	end
	for i = -3, 3 do
		local color = if i % 2 == 0 then C.cloth else C.clothLight
		ghost(
			part(
				m,
				"Awning",
				Vector3.new(2.3, 0.3, 13.4),
				base * CFrame.new(i * 2.3, 10.3, 0) * CFrame.Angles(math.rad(12.3), 0, 0),
				color,
				M.Fabric
			)
		)
	end
	part(m, "Table", Vector3.new(5, 0.4, 3), base * CFrame.new(1, 2.5, 1.4), C.wood, M.WoodPlanks)
	for _, dx in { -2, 2 } do
		part(m, "TableLeg", Vector3.new(0.5, 2.3, 2.6), base * CFrame.new(1 + dx, 1.15, 1.4), C.bronzeDark, M.Wood)
	end
	ghost(
		part(
			m,
			"Map",
			Vector3.new(2.6, 0.08, 1.9),
			base * CFrame.new(0.6, 2.75, 1.4) * CFrame.Angles(0, 0.2, 0),
			C.clothLight,
			M.Fabric
		)
	)
	for _, c in { { -5, 2.5, 2.2 }, { -5.3, 0, 1.8 }, { 5.4, 3, 2 } } do
		part(
			m,
			"Crate",
			Vector3.one * c[3],
			base * CFrame.new(c[1], c[3] / 2, c[2]) * CFrame.Angles(0, c[2] * 0.2, 0),
			C.bronze,
			M.WoodPlanks
		)
	end
	for _, c in { { 8.6, 0, 2.4 }, { 9.4, 2.4, 1.9 }, { -8.8, -3, 2.2 } } do
		cylinder(m, "Jar", c[3], c[3], base * CFrame.new(c[1], c[3] / 2, c[2]) * UPRIGHT, C.clay)
		cylinder(m, "JarNeck", c[3] * 0.55, 0.8, base * CFrame.new(c[1], c[3] + 0.35, c[2]) * UPRIGHT, C.gold)
	end
end

local function lantern(s: Site, x: number, z: number, lit: boolean)
	local m = model(s, "SunLantern")
	part(m, "PostFoot", Vector3.new(2.2, 0.9, 2.2), at(s, x, 0.35, z), C.stoneDark, M.Sandstone)
	part(m, "Post", Vector3.new(0.7, 7, 0.7), at(s, x, 4, z), C.bronzeDark, M.Wood)
	part(m, "LampBase", Vector3.new(1.9, 0.4, 1.9), at(s, x, 7.6, z), C.gold, M.SmoothPlastic)
	local lamp = part(m, "Lamp", Vector3.new(1.3, 1.6, 1.3), at(s, x, 8.6, z), C.glow, M.Neon)
	part(m, "LampCap", Vector3.new(2.1, 0.5, 2.1), at(s, x, 9.6, z), C.gold, M.SmoothPlastic)
	if lit then
		light(lamp, C.glow, 24, 0.9)
	end
end

local function sign(s: Site, x: number, z: number, lookX: number, lookZ: number, title: string, sub: string)
	local m = model(s, "WaySign")
	local p = at(s, x, 0, z)
	local cf = CFrame.lookAt(p.Position, at(s, lookX, 0, lookZ).Position)
	part(m, "SignPost", Vector3.new(0.7, 5.4, 0.7), cf * CFrame.new(0, 2.6, 0.3), C.bronzeDark, M.Wood)
	local board = part(m, "SignBoard", Vector3.new(7.4, 2.8, 0.4), cf * CFrame.new(0, 5, 0), C.wood, M.WoodPlanks)
	part(m, "SignTrim", Vector3.new(7.8, 0.4, 0.8), cf * CFrame.new(0, 6.6, 0), C.gold, M.SmoothPlastic)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0.3
		for i, text in { title, sub } do
			local l = Instance.new("TextLabel")
			l.Size = UDim2.fromScale(0.94, if i == 1 then 0.52 else 0.34)
			l.Position = UDim2.fromScale(0.03, if i == 1 then 0.08 else 0.6)
			l.BackgroundTransparency = 1
			l.Text = text
			l.TextScaled = true
			l.TextColor3 = if i == 1 then hex("fff4d6") else C.glow
			l.FontFace = Font.fromName("BuilderSans", Enum.FontWeight.Bold)
			l.Parent = gui
		end
		gui.Parent = board
	end
end

-- Dalles à demi ensablées d'un point à un autre
local function path(s: Site, points: { Vector2 })
	local m = model(s, "Path")
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		local n = math.floor((b - a).Magnitude / 6.5)
		local dir = (b - a).Unit
		local side = Vector2.new(-dir.Y, dir.X)
		for k = 0, n do
			for _, lane in { -1, 1 } do
				if s.rng:NextNumber() < 0.24 then
					continue
				end
				local p = a + dir * (k * 6.5 + s.rng:NextNumber(-0.6, 0.6)) + side * lane * 2.7
				local cf = at(s, p.X, 0.02, p.Y)
					* CFrame.Angles(0, -math.atan2(dir.X, dir.Y) + s.rng:NextNumber(-0.09, 0.09), 0)
				local tone = s.rng:NextInteger(1, 3)
				-- épaisseurs différentes : deux dalles qui se touchent n'ont pas la même hauteur
				local slab = part(
					m,
					"Slab",
					Vector3.new(4.7, 0.12 + tone * 0.1, 5.4),
					cf,
					if tone == 1 then C.stone elseif tone == 2 then C.stoneLight else C.sandDark,
					M.Sandstone
				)
				ghost(slab).CastShadow = false
			end
		end
	end
end

-- Mosaïque du centre de l'arène : cercle de dalles et grappin doré à trois crocs
local function buildMosaic(s: Site, cx: number, cz: number)
	local m = model(s, "ArenaMosaic")
	local c = at(s, cx, 0, cz)
	local function flat(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material)
		ghost(part(m, name, size, cf, color, material)).CastShadow = false
	end
	for i = 0, 23 do
		local cf = c * CFrame.Angles(0, math.rad(i * 15), 0) * CFrame.new(0, 0, -22)
		flat(
			"RingSlab",
			Vector3.new(5.4, if i % 2 == 0 then 0.24 else 0.36, 4),
			cf,
			if i % 2 == 0 then C.stone else C.stoneDark,
			M.Sandstone
		)
	end
	for i = 0, 11 do
		flat(
			"InnerSlab",
			Vector3.new(4.6, if i % 2 == 0 then 0.26 else 0.38, 2),
			c * CFrame.Angles(0, math.rad(i * 30), 0) * CFrame.new(0, 0, -7.6),
			if i % 2 == 0 then C.stoneLight else C.stoneDark,
			M.Sandstone
		)
	end
	flat("Heart", Vector3.new(4.4, 0.5, 4.4), c * CFrame.Angles(0, math.rad(45), 0), C.gold, M.SmoothPlastic)
	flat("HeartGem", Vector3.new(2.2, 0.66, 2.2), c * CFrame.Angles(0, math.rad(45), 0), C.cyan, M.Neon)
	for i = 0, 2 do
		local r = c * CFrame.Angles(0, math.rad(i * 120), 0)
		flat("HookShaft", Vector3.new(2, 0.46, 13), r * CFrame.new(0, 0, -10.4), C.gold, M.SmoothPlastic)
		flat("HookBend", Vector3.new(6, 0.5, 2), r * CFrame.new(2.4, 0, -17), C.gold, M.SmoothPlastic)
		flat(
			"HookPoint",
			Vector3.new(2, 0.54, 4.6),
			r * CFrame.new(5, 0, -14.8) * CFrame.Angles(0, math.rad(18), 0),
			C.gold,
			M.SmoothPlastic
		)
	end
end

local function sandDrift(s: Site, x: number, y: number, z: number, w: number)
	local p = ghost(part(s.folder, "SandDrift", Vector3.new(w, 1, 4), at(s, x, y, z), C.sand))
	p.Transparency = 1
	p.CastShadow = false
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(C.sandLight)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.78),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Size = NumberSequence.new(5, 11)
	e.Lifetime = NumberRange.new(5, 8)
	e.Rate = 6
	e.Speed = NumberRange.new(9, 14)
	e.EmissionDirection = Enum.NormalId.Right
	e.SpreadAngle = Vector2.new(4, 8)
	e.Parent = p
end

------------------------------------------------------------------------------------------------------------------ Oasis

local function open(id: string): (Site, Instance)
	local island = world().Island
	local isle = island["Isle_" .. id]
	local old = isle:FindFirstChild("Decor")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Decor"
	local ground = RaycastParams.new()
	ground.FilterType = Enum.RaycastFilterType.Include
	-- le sol seulement : pas le décor d'un autre lieu
	local filter = { island.Stairs }
	for _, child in island:GetChildren() do
		for _, name in { "Top", "Cliffs", "Underside" } do
			table.insert(filter, child:FindFirstChild(name))
		end
	end
	ground.FilterDescendantsInstances = filter
	local s: Site = {
		folder = folder,
		y = isle:GetAttribute("TopY"),
		frame = island:GetAttribute("Frame"),
		rng = Random.new(31),
		ground = ground,
	}
	return s, isle
end

local function close(s: Site, isle: Instance): string
	s.folder.Parent = isle
	local parts, lights, emitters = 0, 0, 0
	for _, d in s.folder:GetDescendants() do
		parts += if d:IsA("BasePart") then 1 else 0
		lights += if d:IsA("Light") then 1 else 0
		emitters += if d:IsA("ParticleEmitter") then 1 else 0
	end
	return `{isle.Name} : {parts} pièces, {lights} lumières, {emitters} émetteurs`
end

function Decor.buildOasis(): string
	local s, isle = open("Oasis")
	local rng = s.rng

	buildMosaic(s, 0, 165)
	buildCrane(s)
	buildPond(s, -78, 128, 25, 18)
	for _, p in
		{
			{ -108, 118, 21, 6 },
			{ -104, 146, 17, 4 },
			{ -86, 155, 22, 5 },
			{ -60, 153, 16, 7 },
			{ -48, 121, 19, 4 },
			{ -66, 101, 15, 6 },
			{ -92, 101, 18, 5 },
		}
	do
		palm(s, p[1], p[2], p[3], p[4])
	end
	palm(s, 74, 262, 18, 5)
	palm(s, 84, 254, 14, 7)

	-- Entrée : deux petits obélisques reliés par un câble lumineux
	local a, b = pylon(s, -19, 47), pylon(s, 19, 47)
	cable(s.folder, "GlowCable", a, b, 3.5, 10, 0.4, C.glow, M.Neon)
	buildReturnArch(s)
	-- Dalle d'arrivée et socle du portail aux couleurs du grès (les repères tagués ne bougent pas)
	for name, color in { EntryPad = C.stoneLight, ReturnPortalSpot = C.stoneDark } do
		local pad = world()[name]
		pad.Color = color
		pad.Material = M.Sandstone
	end
	buildCamp(s, -54, 70)
	buildPump(s, 100, 222)
	crystals(s, 82, 236, 1, true)
	crystals(s, -113, 171, 0.8, true)
	crystals(s, 66, 58, 0.7, false)
	for _, p in { { 58, 24 }, { -70, 45 }, { 143, 110 } } do
		if groundAt(s, p[1], p[2]) then
			crystals(s, p[1], p[2], 0.9, false)
		end
	end
	cliffPipe(s, -36, -7)
	cliffPipe(s, 50, -4)

	column(s, 112, 196, 4, false)
	column(s, 104, 142, 3, true)
	column(s, -100, 200, 4, false)
	column(s, -78, 212, 2, true)
	column(s, 70, 78, 3, true)

	for _, d in
		{
			{ -88, 184, 25, 15, 7, 25 },
			{ 58, 236, 17, 12, 6, -30 },
			{ 60, 90, 21, 13, 7, 40 },
			{ -34, 98, 15, 11, 5, -20 },
			{ 80, 194, 18, 12, 6, 80 },
			{ -72, 246, 20, 13, 6, 10 },
			{ 102, 122, 15, 10, 5, 60 },
		}
	do
		dune(s, d[1], d[2], d[3], d[4], d[5], d[6])
	end

	path(s, { Vector2.new(0, 38), Vector2.new(0, 138) })
	path(s, { Vector2.new(9, 192), Vector2.new(45, 280) })
	path(s, { Vector2.new(-24, 177), Vector2.new(-120, 222) })
	path(s, { Vector2.new(27, 167), Vector2.new(140, 173) })
	path(s, { Vector2.new(22, 150), Vector2.new(104, 92) })

	sign(s, 24, 268, 0, 165, "Temple des Obélisques", "★★★★")
	sign(s, -98, 224, 0, 165, "Champ des éoliennes", "★★")
	sign(s, 122, 160, 0, 165, "Canyon des machines", "★★★")
	sign(s, 100, 78, 0, 165, "Tour de forage", "Point de vue")
	sign(s, -26, 60, 0, 20, "Oasis du grappin", "★")
	for i, p in
		{ { -10, 62 }, { 10, 96 }, { 30, 262 }, { 62, 270 }, { -104, 210 }, { -134, 214 }, { 118, 184 }, { -36, 140 } }
	do
		lantern(s, p[1], p[2], i % 2 == 1)
	end

	-- Cactus : au sol sur le pourtour, et sur les gradins
	for _, p in
		{
			{ -40, 50, 7 },
			{ 40, 52, 6 },
			{ -96, 82, 8 },
			{ 84, 66, 7 },
			{ 116, 126, 8 },
			{ 113, 210, 6 },
			{ 60, 244, 8 },
			{ -122, 160, 7 },
			{ -114, 188, 9 },
			{ -92, 236, 6 },
			{ -56, 262, 8 },
			{ 14, 292, 7 },
			{ 60, 30, 7 },
			{ -60, 45, 6 },
			{ -105, 60, 8 },
			{ 135, 120, 8 },
			{ 165, 135, 6 },
			{ -150, 195, 7 },
			{ 105, 285, 7 },
		}
	do
		cactus(s, p[1], p[2], p[3])
	end
	-- Petits détails : herbes sèches et cailloux, loin du centre
	for i = 1, 52 do
		local angle = rng:NextNumber(0, 2 * math.pi)
		local r = rng:NextNumber(58, 126)
		local x, z = math.cos(angle) * r, 165 + math.sin(angle) * r
		if ((x + 78) / 34) ^ 2 + ((z - 128) / 27) ^ 2 < 1 or (math.abs(x + 28) < 16 and z > 250) then
			continue
		end
		if (groundAt(s, x, z) or 1) > 0.1 then
			continue
		end
		if i % 2 == 0 then
			tuft(s, x, z, { C.dry, C.sandDark }, rng:NextNumber(1.4, 2.4))
		else
			pebbles(s, x, z, rng:NextNumber(0.9, 2.2))
		end
	end
	sandDrift(s, -110, 3, 190, 30)
	sandDrift(s, -60, 4, 230, 30)
	sandDrift(s, -20, 2, 110, 24)

	return close(s, isle)
end

---------------------------------------------------------------------------------------------------- Champ des éoliennes

-- Éolienne : socle de grès, pylône en treillis, nacelle et rotor. Le rotor tourne autour de son axe Y, couché face à
-- `face` (tag DecorSpin, animé localement par HubDecorController). Renvoie le sommet, pour y accrocher un câble.
type Mill = {
	x: number,
	z: number,
	height: number,
	blade: number,
	blades: number,
	levels: number,
	base: number,
	spin: number,
	far: number?,
}
local function windmill(s: Site, w: Mill, faceX: number, faceZ: number): Vector3
	local m = model(s, "Windmill")
	local foot = at(s, w.x, 0, w.z)
	local cf = CFrame.lookAt(foot.Position, at(s, faceX, 0, faceZ).Position)
	local b = w.base
	local plinth = b * 0.22
	part(m, "Plinth", Vector3.new(b, plinth, b), cf * CFrame.new(0, plinth / 2 - 0.4, 0), C.stone, M.Sandstone)
	part(
		m,
		"Plinth",
		Vector3.new(b * 0.82, plinth, b * 0.82),
		cf * CFrame.new(0, plinth * 1.4 - 0.4, 0),
		C.stoneLight,
		M.Sandstone
	)
	local bottom, top = plinth * 1.9 - 0.5, w.height - 3
	local wide, thin = b * 0.32, b * 0.1
	local function corner(level: number, sx: number, sz: number): Vector3
		local t = level / w.levels
		local half = wide + (thin - wide) * t
		return cf * Vector3.new(sx * half, bottom + (top - bottom) * t, sz * half)
	end
	local leg = math.max(0.8, b * 0.055)
	local ring = { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }
	for i, c in ring do
		part(
			m,
			"LegFoot",
			Vector3.new(leg * 2.2, 1, leg * 2.2),
			CFrame.new(corner(0, c[1], c[2])) * cf.Rotation,
			C.gold
		)
		beam(m, "Leg", corner(0, c[1], c[2]), corner(w.levels, c[1], c[2]), leg, leg, C.bronze, M.Wood)
		local n = ring[i % 4 + 1]
		for level = 0, w.levels - 1 do
			if level > 0 then
				ghost(
					beam(
						m,
						"Tie",
						corner(level, c[1], c[2]),
						corner(level, n[1], n[2]),
						leg * 0.7,
						leg * 0.7,
						C.bronzeDark,
						M.Wood
					)
				)
			end
			local p, q = if (level + i) % 2 == 0 then c else n, if (level + i) % 2 == 0 then n else c
			ghost(
				beam(
					m,
					"Brace",
					corner(level, p[1], p[2]),
					corner(level + 1, q[1], q[2]),
					leg * 0.55,
					leg * 0.55,
					C.bronzeDark,
					M.Wood
				)
			)
		end
	end
	-- Nacelle
	local k = b * 0.2
	local cabin = cf * CFrame.new(0, w.height, 0)
	ghost(part(m, "Cabin", Vector3.new(k * 1.5, k * 1.4, k * 2.6), cabin, C.metal))
	ghost(part(m, "CabinRoof", Vector3.new(k * 1.8, k * 0.35, k * 2.9), cabin * CFrame.new(0, k * 0.8, 0), C.gold))
	ghost(part(m, "CabinBand", Vector3.new(k * 1.62, k * 0.3, k * 2.72), cabin * CFrame.new(0, -k * 0.35, 0), C.gold))
	ghost(
		part(m, "TailBoom", Vector3.new(k * 0.3, k * 0.3, k * 3), cabin * CFrame.new(0, 0, k * 2.6), C.bronze, M.Wood)
	)
	ghost(
		part(
			m,
			"TailFin",
			Vector3.new(k * 0.2, k * 1.8, k * 1.6),
			cabin * CFrame.new(0, k * 0.3, k * 4.2),
			C.cloth,
			M.Fabric
		)
	)

	local rotor = model(s, "Rotor", m)
	local axis = cabin * CFrame.new(0, 0, -k * 1.9) * CFrame.Angles(math.rad(-90), 0, 0) -- axe Y vers l'avant
	ghost(cylinder(rotor, "Hub", k * 1.1, k * 1.3, axis * UPRIGHT, C.metalLight))
	ghost(cylinder(rotor, "HubRing", k * 1.4, k * 0.4, axis * UPRIGHT, C.gold))
	ghost(
		part(
			rotor,
			"HubGem",
			Vector3.one * k * 0.55,
			axis * CFrame.new(0, k * 0.75, 0) * CFrame.Angles(0, math.rad(45), 0),
			C.cyan,
			M.Neon
		)
	)
	for i = 1, w.blades do
		local d = axis * CFrame.Angles(0, i / w.blades * 2 * math.pi, 0)
		local len, wide2 = w.blade, w.blade * 0.2
		ghost(
			part(
				rotor,
				"BladeArm",
				Vector3.new(leg * 0.8, leg * 0.8, len),
				d * CFrame.new(0, 0, -len / 2),
				C.bronzeDark,
				M.Wood
			)
		)
		local pitch = d * CFrame.new(0, 0, -len * 0.64) * CFrame.Angles(0, 0, math.rad(16))
		ghost(
			part(
				rotor,
				"Blade",
				Vector3.new(wide2, leg * 0.45, len * 0.62),
				pitch * CFrame.new(0, leg * 0.5, 0),
				if i % 2 == 0 then C.wood else C.bronze,
				M.WoodPlanks
			)
		)
		for _, t in { -0.24, 0.24 } do
			ghost(
				part(
					rotor,
					"BladeStrap",
					Vector3.new(wide2 + 0.4, leg * 0.7, leg * 0.8),
					pitch * CFrame.new(0, leg * 0.5, len * t),
					C.gold
				)
			)
		end
	end
	rotor.WorldPivot = axis
	rotor:SetAttribute("SpinSpeed", w.spin)
	if w.far then
		rotor:SetAttribute("SpinDistance", w.far) -- vue de loin : tourne aussi depuis l'Oasis
	end
	CollectionService:AddTag(rotor, "DecorSpin")
	return (cabin * CFrame.new(0, k, 0)).Position
end

-- Accumulateur : colonne de verre qui stocke l'énergie des éoliennes
local function capacitor(s: Site, x: number, z: number): Vector3
	local m = model(s, "Capacitor")
	part(m, "Base", Vector3.new(11, 1.6, 11), at(s, x, 0.6, z), C.stone, M.Sandstone)
	cylinder(m, "Socket", 8, 2, at(s, x, 2.3, z) * UPRIGHT, C.metal)
	local core = cylinder(m, "Core", 3, 9, at(s, x, 7.6, z) * UPRIGHT, C.cyan, M.Neon)
	light(core, C.cyanLight, 28, 1.2)
	CollectionService:AddTag(core, "DecorPulseLight")
	local glass = cylinder(m, "Glass", 6, 9, at(s, x, 7.6, z) * UPRIGHT, C.crystal, M.Glass)
	glass.Transparency = 0.6
	for _, y in { 3.6, 7.6, 11.6 } do
		cylinder(m, "Ring", 7, 0.8, at(s, x, y, z) * UPRIGHT, C.gold)
	end
	cylinder(m, "Cap", 6.4, 2, at(s, x, 13, z) * UPRIGHT, C.metal)
	part(m, "Rod", Vector3.new(0.8, 4, 0.8), at(s, x, 16, z), C.gold)
	return at(s, x, 18, z).Position
end

-- Squelette géant à demi ensablé
local function skeleton(s: Site, x: number, z: number, yaw: number)
	local m = model(s, "GiantSkeleton")
	local base = at(s, x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
	local bone, boneDark = hex("dcc79a"), hex("c2a877")
	for i = 0, 5 do
		local p = base * CFrame.new(0, 0, i * 6.5 - 16)
		local h = 11 * math.sin((i + 1.4) / 7.4 * math.pi) + 1
		part(m, "Vertebra", Vector3.new(2.6, 2, 4.4), p * CFrame.new(0, h, 0), if i % 2 == 0 then bone else boneDark)
		for _, side in { -1, 1 } do
			local a, b, c =
				p * Vector3.new(side * 1, h, 0),
				p * Vector3.new(side * h * 0.85, h * 0.72, 0),
				p * Vector3.new(side * h * 0.8, -0.6, 0)
			beam(m, "Rib", a, b, 1.3, 1.3, bone)
			beam(m, "Rib", b, c, 1.15, 1.15, boneDark)
		end
	end
	-- Crâne : museau vers l'avant, orbites sombres, deux cornes
	local head = base * CFrame.new(0, 3.4, -27) * CFrame.Angles(math.rad(-8), math.rad(12), 0)
	part(m, "Skull", Vector3.new(8, 6, 8), head, bone)
	part(m, "Snout", Vector3.new(5.6, 3.4, 6), head * CFrame.new(0, -1.2, -6.6), boneDark)
	for _, side in { -1, 1 } do
		ghost(part(m, "Socket", Vector3.new(2, 2, 1.2), head * CFrame.new(side * 2.2, 0.8, -3.7), C.metal))
		part(
			m,
			"Horn",
			Vector3.new(1.6, 1.6, 6),
			head * CFrame.new(side * 4.4, 2.8, 2.6) * CFrame.Angles(math.rad(28), math.rad(side * 24), 0),
			boneDark
		)
	end
end

-- Maison du gardien : une pièce, porte de 6 × 8,5 côté champ
local function keeperHouse(s: Site, x: number, z: number, faceX: number, faceZ: number)
	local m = model(s, "KeeperHouse")
	local cf = CFrame.lookAt(at(s, x, 0, z).Position, at(s, faceX, 0, faceZ).Position)
	local w, d, h = 20, 17, 11
	local function p(
		name: string,
		size: Vector3,
		px: number,
		py: number,
		pz: number,
		color: Color3,
		material: Enum.Material?
	): Part
		return part(m, name, size, cf * CFrame.new(px, py, pz), color, material)
	end
	ghost(p("Floor", Vector3.new(w - 1, 0.3, d - 1), 0, 0, 0, C.wood, M.WoodPlanks))
	p("Wall", Vector3.new(w, h, 1.2), 0, h / 2 - 0.3, d / 2, C.stoneLight, M.Sandstone)
	for _, side in { -1, 1 } do
		-- mur latéral avec fenêtre 3 × 3,5
		p("Wall", Vector3.new(1.2, h, 6.4), side * (w / 2 - 0.6), h / 2 - 0.3, -d / 2 + 3.8, C.stoneLight, M.Sandstone)
		p("Wall", Vector3.new(1.2, h, 5.4), side * (w / 2 - 0.6), h / 2 - 0.3, d / 2 - 3.3, C.stoneLight, M.Sandstone)
		p("Wall", Vector3.new(1.1, 3.3, 4.2), side * (w / 2 - 0.6), 1.35, 0.7, C.stoneLight, M.Sandstone)
		p("Wall", Vector3.new(1.1, 4.2, 4.2), side * (w / 2 - 0.6), 8.6, 0.7, C.stoneLight, M.Sandstone)
		p("Sill", Vector3.new(1.8, 0.4, 5), side * (w / 2 - 0.5), 3.1, 0.7, C.wood, M.Wood)
		p("Wall", Vector3.new(6.4, h, 1.2), side * 6.8, h / 2 - 0.3, -d / 2, C.stoneLight, M.Sandstone)
		p("DoorPost", Vector3.new(0.8, 8.8, 1.8), side * 3.5, 4.2, -d / 2, C.bronzeDark, M.Wood)
	end
	p("DoorTop", Vector3.new(7.4, 2, 1.2), 0, 9.8, -d / 2, C.stoneLight, M.Sandstone)
	p("DoorLintel", Vector3.new(8.6, 0.8, 2), 0, 9, -d / 2, C.bronzeDark, M.Wood)
	p("Roof", Vector3.new(w + 1.6, 1.2, d + 1.6), 0, h + 0.2, 0, C.stoneDark, M.Sandstone)
	p("RoofTop", Vector3.new(w - 4, 1.6, d - 4), 0, h + 1.5, 0, C.stone, M.Sandstone)
	for i = -2, 2 do
		ghost(
			part(
				m,
				"Awning",
				Vector3.new(2, 0.25, 6),
				cf * CFrame.new(i * 2, 9.9, -d / 2 - 3.4) * CFrame.Angles(math.rad(-10), 0, 0),
				if i % 2 == 0 then C.cloth else C.clothLight,
				M.Fabric
			)
		)
	end
	-- Intérieur : établi, plan au mur, caisses, lampe
	p("Bench", Vector3.new(7, 0.5, 2.6), -4.6, 2.8, d / 2 - 2.4, C.wood, M.WoodPlanks)
	p("BenchFoot", Vector3.new(6, 2.6, 1.8), -4.6, 1.3, d / 2 - 2.4, C.bronzeDark, M.Wood)
	ghost(p("Plan", Vector3.new(5, 3, 0.2), -4.6, 6, d / 2 - 0.75, C.clothLight, M.Fabric))
	-- Indice : le plan montre la pyramide, marquée à droite (vu de l'intérieur, la droite est en -x)
	for k = 0, 2 do
		ghost(p("PlanDrawing", Vector3.new(3 - k, 0.6, 0.1), -4.6, 5.3 + k * 0.62, d / 2 - 0.9, C.bronze))
	end
	ghost(p("PlanMark", Vector3.new(0.45, 0.45, 0.12), -5.6, 5.3, d / 2 - 0.95, C.cyan, M.Neon))
	ghost(p("Gear", Vector3.new(1.4, 0.5, 1.4), -3.4, 3.3, d / 2 - 2.4, C.gold))
	p("Crate", Vector3.one * 2.4, 7, 1.2, d / 2 - 2.4, C.bronze, M.WoodPlanks)
	p("Crate", Vector3.one * 1.8, 4.6, 0.9, d / 2 - 2.2, C.bronze, M.WoodPlanks)
	light(ghost(p("Lamp", Vector3.new(1.2, 1.4, 1.2), 0, 9.6, 1, C.glow, M.Neon)), C.glow, 20, 0.9)
end

function Decor.buildWindmills(): string
	local s, isle = open("Windmills")
	local rng = s.rng
	local cx, cz = -185, 340
	-- La grande regarde l'arrivée du pont
	local big = windmill(
		s,
		{ x = -230, z = 390, height = 78, blade = 36, blades = 6, levels = 6, base = 27, spin = 26, far = 620 },
		0,
		60
	)
	local west = windmill(
		s,
		{ x = -258, z = 294, height = 38, blade = 16, blades = 4, levels = 3, base = 14, spin = -48, far = 480 },
		0,
		200
	)
	local east = windmill(
		s,
		{ x = -96, z = 390, height = 44, blade = 18, blades = 4, levels = 3, base = 15, spin = 42, far = 480 },
		0,
		100
	)
	local store = capacitor(s, -214, 300)
	cable(s.folder, "GlowCable", big, west, 10, 10, 0.45, C.glow, M.Neon)
	cable(s.folder, "GlowCable", west, store, 4, 6, 0.4, C.glow, M.Neon)
	cable(s.folder, "GlowCable", big, east, 12, 12, 0.45, C.glow, M.Neon)
	-- Alimente la grue de l'Oasis : arrive au coude de la flèche (voir buildCrane)
	cable(s.folder, "GlowCable", east, at(s, -37, 12.2 + 83.5 - s.y, 262).Position, 12, 12, 0.45, C.glow, M.Neon)

	keeperHouse(s, -262, 345, cx, cz)
	skeleton(s, -152, 392, 74)
	crystals(s, -218, 364, 1.1, true) -- au pied de la grande éolienne
	crystals(s, -190, 262, 0.9, false)
	crystals(s, -176, 268, 0.55, false)
	crystals(s, -48, 372, 0.8, true)
	for _, p in { { -270, 270 }, { -285, 372 }, { -165, 225 } } do
		if groundAt(s, p[1], p[2]) then
			crystals(s, p[1], p[2], 0.9, false)
		end
	end
	column(s, -28, 384, 3, true)
	column(s, -66, 412, 4, false)

	for _, d in
		{
			{ -222, 330, 20, 12, 6, 30 },
			{ -152, 276, 17, 11, 5, -20 },
			{ -200, 424, 16, 10, 5, 100 },
			{ -118, 350, 17, 11, 5, 60 },
			{ -224, 264, 15, 10, 5, 0 },
			{ -58, 392, 18, 11, 5, -50 },
		}
	do
		dune(s, d[1], d[2], d[3], d[4], d[5], d[6])
	end
	path(s, { Vector2.new(-120, 262), Vector2.new(-168, 318) })
	path(s, { Vector2.new(-160, 335), Vector2.new(20, 326) })
	path(s, { Vector2.new(-203, 342), Vector2.new(-244, 345) })
	sign(s, -100, 266, -120, 300, "Oasis du grappin", "★")
	sign(s, 18, 344, -60, 330, "Temple des Obélisques", "★★★★")
	sign(s, -4, 318, 60, 326, "Champ des éoliennes", "★★")
	for i, p in { { -136, 262 }, { -84, 334 }, { 10, 336 }, { -240, 334 } } do
		lantern(s, p[1], p[2], i % 2 == 1)
	end
	for _, p in
		{
			{ -262, 318, 8 },
			{ -276, 330, 6 },
			{ -178, 426, 8 },
			{ -112, 288, 7 },
			{ -206, 248, 7 },
			{ -130, 372, 6 },
			{ -40, 350, 6 },
			{ -80, 432, 8 },
			{ -285, 285, 7 },
			{ -195, 225, 8 },
			{ -120, 420, 8 },
			{ -285, 255, 6 },
		}
	do
		cactus(s, p[1], p[2], p[3])
	end
	for i = 1, 36 do
		local angle, r = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(34, 94)
		local x, z = cx + math.cos(angle) * r, cz + math.sin(angle) * r
		local taken = (math.abs(x + 230) < 17 and math.abs(z - 390) < 17)
			or (math.abs(x + 262) < 14 and math.abs(z - 345) < 14)
		if taken or math.abs(groundAt(s, x, z) or 1) > 0.1 then
			continue
		end
		if i % 3 == 0 then
			pebbles(s, x, z, rng:NextNumber(0.9, 2.2))
		else
			tuft(s, x, z, { C.dry, C.sandDark }, rng:NextNumber(1.4, 2.4))
		end
	end
	sandDrift(s, -270, 5, 320, 40)
	sandDrift(s, -210, 6, 390, 40)
	sandDrift(s, -100, 4, 350, 30)
	return close(s, isle)
end

---------------------------------------------------------------------------------------------------- Canyon des machines

-- Bloc de muraille : pied sombre, corps, chapeau clair, chacun en retrait du précédent
local function crag(s: Site, m: Model, x: number, z: number, w: number, d: number, h: number, yaw: number)
	local cf = at(s, x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
	local low, mid = h * 0.3, h * 0.72
	part(m, "Wall", Vector3.new(w, low + 1, d), cf * CFrame.new(0, low / 2 - 0.5, 0), hex("9c4d38"), M.Sandstone)
	part(
		m,
		"Wall",
		Vector3.new(w - 1.6, mid - low, d - 1.8),
		cf * CFrame.new(0, (low + mid) / 2, 0),
		hex("bd6833"),
		M.Sandstone
	)
	part(
		m,
		"Wall",
		Vector3.new(w - 0.7, h - mid, d - 0.8),
		cf * CFrame.new(0, (mid + h) / 2, 0),
		C.stoneLight,
		M.Sandstone
	)
end

type P3 = { number }
-- Tuyau coudé passant par des points { x, y, z }, avec une bague près de chaque coude
local function pipeRun(s: Site, points: { P3 }, d: number)
	local m = model(s, "PipeRun")
	for i = 2, #points do
		local a = at(s, points[i - 1][1], points[i - 1][2], points[i - 1][3]).Position
		local b = at(s, points[i][1], points[i][2], points[i][3]).Position
		local len = (b - a).Magnitude
		local cf = CFrame.lookAt(
			(a + b) / 2,
			b,
			if math.abs((b - a).Unit.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
		) * CFrame.Angles(0, math.rad(90), 0)
		cylinder(m, "Pipe", d, len, cf, C.metalLight)
		for _, side in { -1, 1 } do
			cylinder(m, "PipeRing", d + 1, 1, cf * CFrame.new(side * (len / 2 - d * 0.7), 0, 0), C.gold)
		end
		if i < #points then
			part(m, "PipeElbow", Vector3.one * d, CFrame.new(b), C.metalLight).Shape = Enum.PartType.Ball
		end
	end
end

-- Foreuse : tour en treillis et vérin qui frappe (tag DecorPiston) ; le puits s'éclaire à chaque coup
local function drillRig(s: Site, x: number, z: number, k: number, period: number, lit: boolean)
	local m = model(s, "DrillRig")
	local c = at(s, x, 0, z)
	cylinder(m, "Pad", 24 * k, 0.6, c * CFrame.new(0, 0.2, 0) * UPRIGHT, C.stoneDark, M.Sandstone)
	cylinder(m, "Collar", 10 * k, 3 * k + 0.5, c * CFrame.new(0, 1.5 * k, 0) * UPRIGHT, C.metal)
	cylinder(m, "CollarRing", 11 * k, 0.8 * k, c * CFrame.new(0, 2.6 * k, 0) * UPRIGHT, C.gold)
	local pit = ghost(cylinder(m, "PitGlow", 7 * k, 0.6, c * CFrame.new(0, 3 * k + 0.25, 0) * UPRIGHT, C.cyan, M.Neon))
	if lit then
		light(pit, C.cyanLight, 34, 1.2)
	end
	local sparks = Instance.new("ParticleEmitter")
	sparks.Enabled = false
	sparks.Color = ColorSequence.new(C.glow, C.cyan)
	sparks.Size = NumberSequence.new(0.7 * k, 0)
	sparks.Lifetime = NumberRange.new(0.4, 0.8)
	sparks.Speed = NumberRange.new(14 * k, 26 * k)
	sparks.SpreadAngle = Vector2.new(60, 60)
	sparks.EmissionDirection = Enum.NormalId.Right -- cylindre debout : son axe X est vertical
	sparks.Acceleration = Vector3.new(0, -40, 0)
	sparks.LightEmission = 0.8
	sparks.Parent = pit

	local top, levels = 46 * k, 4
	local leg = math.max(0.8, 1.6 * k)
	local ring = { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }
	local function corner(level: number, q: { number }): Vector3
		local half = (10 - 6.2 * level / levels) * k
		return c * Vector3.new(q[1] * half, top * level / levels, q[2] * half)
	end
	for i, q in ring do
		beam(m, "Leg", corner(0, q), corner(levels, q), leg, leg, C.metal)
		part(m, "LegFoot", Vector3.new(leg * 2.4, 1.4, leg * 2.4), CFrame.new(corner(0, q)) * c.Rotation, C.gold)
		local n = ring[i % 4 + 1]
		for level = 1, levels - 1 do
			ghost(beam(m, "Tie", corner(level, q), corner(level, n), leg * 0.7, leg * 0.7, C.bronze))
			local a, b = if (level + i) % 2 == 0 then q else n, if (level + i) % 2 == 0 then n else q
			ghost(beam(m, "Brace", corner(level, a), corner(level + 1, b), leg * 0.5, leg * 0.5, C.bronzeDark))
		end
	end
	ghost(part(m, "Crown", Vector3.new(10, 3, 10) * k, c * CFrame.new(0, top + k, 0), C.metal))
	ghost(part(m, "CrownBand", Vector3.new(11, 1, 11) * k, c * CFrame.new(0, top + 0.6 * k, 0), C.gold))
	ghost(part(m, "Beacon", Vector3.new(2, 3, 2) * k, c * CFrame.new(0, top + 4 * k, 0), C.cyan, M.Neon))

	local drill = model(s, "Drill", m)
	ghost(cylinder(drill, "Shaft", 2.4 * k, 26 * k, c * CFrame.new(0, 28 * k, 0) * UPRIGHT, C.metalLight))
	ghost(part(drill, "Hammer", Vector3.new(6, 5, 6) * k, c * CFrame.new(0, 33 * k, 0), C.gold))
	ghost(part(drill, "HammerCore", Vector3.new(6.4, 1.4, 6.4) * k, c * CFrame.new(0, 33 * k, 0), C.metal))
	for i, w in { 2.2, 3.6, 5 } do
		ghost(
			cylinder(
				drill,
				"Bit",
				w * k,
				1.6 * k,
				c * CFrame.new(0, (10.4 + i * 1.6) * k, 0) * UPRIGHT,
				if i == 2 then C.gold else C.metal
			)
		)
	end
	drill.WorldPivot = c * CFrame.new(0, 12 * k, 0)
	drill:SetAttribute("Stroke", 7.6 * k)
	drill:SetAttribute("Period", period)
	drill:SetAttribute("FlashTarget", "PitGlow")
	CollectionService:AddTag(drill, "DecorPiston")
end

-- Engrenage : `cf` au centre, axe Y = axe de rotation
local function gear(s: Site, parent: Model, cf: CFrame, r: number, teeth: number, spin: number)
	local g = model(s, "Gear", parent)
	ghost(cylinder(g, "Disc", r * 2, 1.2, cf * UPRIGHT, C.gold))
	ghost(cylinder(g, "DiscFace", r * 1.45, 1.5, cf * UPRIGHT, C.bronzeDark))
	ghost(cylinder(g, "Axle", r * 0.6, 2.2, cf * UPRIGHT, C.metal))
	ghost(part(g, "AxleGem", Vector3.new(r * 0.24, 2.6, r * 0.24), cf, C.cyan, M.Neon))
	for i = 1, teeth do
		local d = cf * CFrame.Angles(0, i / teeth * 2 * math.pi, 0)
		ghost(part(g, "Tooth", Vector3.new(r * 0.3, 1, 1.8), d * CFrame.new(0, 0, -r - 0.4), C.gold))
	end
	g.WorldPivot = cf
	g:SetAttribute("SpinSpeed", spin)
	CollectionService:AddTag(g, "DecorSpin")
end

-- Salle des engrenages adossée à la muraille, façade vers la gorge (z décroissant)
local function gearHouse(s: Site, x: number, z: number)
	local m = model(s, "GearHouse")
	local c = at(s, x, 0, z)
	part(m, "Base", Vector3.new(25, 2, 10), c * CFrame.new(0, 0.7, 0), C.stoneDark, M.Sandstone)
	part(m, "Body", Vector3.new(23, 17, 8), c * CFrame.new(0, 10, 0), C.metal)
	part(m, "Band", Vector3.new(23.6, 1, 8.6), c * CFrame.new(0, 2.6, 0), C.gold)
	part(m, "Band", Vector3.new(23.6, 1, 8.6), c * CFrame.new(0, 18, 0), C.gold)
	part(m, "Roof", Vector3.new(19, 2.4, 6.4), c * CFrame.new(0, 19.6, 0), C.metalLight)
	for _, side in { -1, 1 } do
		cylinder(m, "Chimney", 3, 9, c * CFrame.new(side * 6.5, 24, 0) * UPRIGHT, C.metal).Name = "Stack"
		cylinder(m, "StackRing", 3.8, 1, c * CFrame.new(side * 6.5, 27.6, 0) * UPRIGHT, C.gold)
	end
	local front = c * CFrame.new(0, 0, 5.2) * CFrame.Angles(math.rad(90), 0, 0) -- axe Y vers la gorge
	gear(s, m, front * CFrame.new(-4.4, 0, -10.6), 5.6, 10, 30)
	gear(s, m, front * CFrame.new(6, 0, -7.6), 3.9, 7, -43)
	ghost(part(m, "Gauge", Vector3.new(4, 1.4, 0.5), c * CFrame.new(6.4, 14.6, 4.2), C.cyan, M.Neon))
end

local function tank(s: Site, x: number, z: number, d: number, h: number)
	local m = model(s, "Tank")
	cylinder(m, "TankBase", d + 2.4, 1.6, at(s, x, 0.5, z) * UPRIGHT, C.stoneDark, M.Sandstone)
	cylinder(m, "TankBody", d, h, at(s, x, h / 2 + 1, z) * UPRIGHT, C.metal)
	for _, t in { 0.16, 0.5, 0.86 } do
		cylinder(m, "TankRing", d + 0.9, 0.9, at(s, x, 1 + h * t, z) * UPRIGHT, C.gold)
	end
	cylinder(m, "TankCap", d * 0.72, 1.6, at(s, x, h + 1.7, z) * UPRIGHT, C.metalLight)
	ghost(part(m, "Level", Vector3.new(1.2, h * 0.24, d + 0.5), at(s, x, 1 + h * 0.33, z), C.cyan, M.Neon))
end

-- Bouche de vapeur au ras du sol
local function vent(s: Site, x: number, z: number)
	local m = model(s, "SteamVent")
	local frame = ghost(part(m, "VentFrame", Vector3.new(6, 0.5, 6), at(s, x, 0.1, z), C.metal))
	for i = -1, 1 do
		ghost(part(m, "VentBar", Vector3.new(0.9, 0.4, 5), at(s, x + i * 1.7, 0.3, z), C.gold))
	end
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(hex("fff1d8"))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 7) })
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.72),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(2, 3)
	e.Rate = 5
	e.Speed = NumberRange.new(5, 8)
	e.SpreadAngle = Vector2.new(8, 8)
	e.Parent = frame
end

-- Voie étroite et wagonnet chargé de cristaux
local function mineTrack(s: Site, ax: number, az: number, bx: number, bz: number, cartAt: number)
	local m = model(s, "MineTrack")
	local a, b = at(s, ax, 0, az).Position, at(s, bx, 0, bz).Position
	local len = (b - a).Magnitude
	local cf = CFrame.lookAt(a, b)
	for i = 0, math.floor(len / 5) do
		ghost(part(m, "Sleeper", Vector3.new(6.4, 0.4, 1.4), cf * CFrame.new(0, 0.05, -i * 5), C.bronzeDark, M.Wood))
	end
	for _, side in { -1, 1 } do
		ghost(part(m, "Rail", Vector3.new(0.5, 0.6, len), cf * CFrame.new(side * 2, 0.5, -len / 2), C.metalLight))
	end
	local c = cf * CFrame.new(0, 0, -len * cartAt)
	part(m, "Cart", Vector3.new(5, 3, 7), c * CFrame.new(0, 3, 0), C.metal)
	part(m, "CartRim", Vector3.new(5.6, 0.6, 7.6), c * CFrame.new(0, 4.6, 0), C.gold)
	for _, w in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		ghost(cylinder(m, "Wheel", 1.8, 0.6, c * CFrame.new(w[1] * 2, 1.5, w[2] * 2.2), C.bronze))
	end
	for i, o in { { -1, -1.6, 2.6 }, { 0.9, 0.2, 3.4 }, { -0.6, 1.9, 2.4 } } do
		ghost(
			part(
				m,
				"Ore",
				Vector3.new(1.5, o[3], 1.5),
				c * CFrame.new(o[1], 5.4, o[2]) * CFrame.Angles(0.3 * i, i, 0.25),
				C.cyan,
				M.Neon
			)
		)
	end
end

function Decor.buildCanyon(): string
	local s, isle = open("Canyon")
	local rng = s.rng
	local walls = model(s, "GorgeWalls")
	for i, w in
		{
			-- muraille nord
			{ 258, 212, 16, 18, 21 },
			{ 273, 208, 17, 18, 27 },
			{ 289, 209, 17, 19, 34 },
			{ 305, 207, 17, 18, 29 },
			{ 321, 211, 17, 19, 37 },
			{ 337, 215, 17, 18, 28 },
			{ 351, 224, 16, 17, 20 },
			-- muraille sud, percée d'un passage couvert en x 303
			{ 271, 156, 16, 18, 23 },
			{ 287, 153, 17, 19, 31 },
			{ 320, 153, 17, 19, 35 },
			{ 336, 155, 17, 18, 30 },
			{ 350, 148, 16, 17, 24 },
			{ 362, 139, 15, 16, 17 },
			-- aiguilles de la salle de forage
			{ 408, 124, 15, 14, 34 },
			{ 419, 133, 11, 12, 20 },
			{ 432, 176, 10, 12, 26 },
			{ 372, 262, 14, 13, 30 },
		}
	do
		crag(s, walls, w[1], w[2], w[3], w[4], w[5] + (i % 5) * 0.3, rng:NextNumber(-7, 7))
	end
	-- Linteau du passage et arche d'entrée
	part(walls, "Lintel", Vector3.new(17, 9, 14), at(s, 303.5, 18, 153), hex("bd6833"), M.Sandstone)
	part(walls, "Lintel", Vector3.new(15, 3, 15), at(s, 303.5, 23.5, 153), C.stoneLight, M.Sandstone)
	for i, seg in { { 260, 18, 206, 263, 25, 193 }, { 263, 25, 194, 267, 25, 173 }, { 267, 25, 174, 270, 19, 160 } } do
		local a, b = at(s, seg[1], seg[2], seg[3]).Position, at(s, seg[4], seg[5], seg[6]).Position
		beam(walls, "Arch", a, b, 9 + i * 0.3, 7 + i * 0.3, if i == 2 then C.stoneLight else hex("bd6833"), M.Sandstone)
	end

	drillRig(s, 396, 188, 1, 3.6, true)
	drillRig(s, 300, 108, 0.55, 2.6, false)
	drillRig(s, 322, 256, 0.55, 3.1, false)
	gearHouse(s, 322, 196)
	tank(s, 414, 232, 15, 19)
	tank(s, 397, 246, 11, 13)

	-- Tuyaux : au-dessus de la gorge, le long de la muraille, puis des cuves à la foreuse
	pipeRun(s, { { 268, 13, 197 }, { 296, 13, 197 }, { 296, 21, 197 }, { 296, 21, 160 } }, 4)
	pipeRun(s, { { 341, 22, 210 }, { 341, 22, 158 } }, 5)
	pipeRun(s, { { 414, 19, 232 }, { 414, 27, 232 }, { 414, 27, 206 }, { 401, 27, 192 } }, 3.4)
	pipeRun(s, { { 397, 13, 246 }, { 397, 18, 246 }, { 414, 18, 246 }, { 414, 18, 236 } }, 2.6)

	-- Toiles d'ombrage tendues entre les murailles
	for n, sail in { { 281, 20 }, { 311, 23 } } do
		local m = model(s, "ShadeSail")
		local cf = CFrame.lookAt(at(s, sail[1], sail[2], 181).Position, at(s, sail[1], sail[2] - 4, 200).Position)
		for i = -2, 2 do
			local cloth = part(
				m,
				"Sail",
				Vector3.new(2.6, 0.25, 34 - math.abs(i) * 3),
				cf * CFrame.new(i * 2.6, 0, 0),
				if (i + n) % 2 == 0 then C.cloth else C.clothLight,
				M.Fabric
			)
			ghost(cloth)
		end
		sway(m, cf, 4, 0.35)
	end

	mineTrack(s, 272, 122, 372, 124, 0.62)
	vent(s, 288, 176)
	vent(s, 366, 196)
	vent(s, 402, 158)
	crystals(s, 280, 143, 0.8, true)
	crystals(s, 356, 238, 1, true)
	crystals(s, 424, 150, 1.2, true)
	crystals(s, 378, 104, 0.7, false)
	crystals(s, 292, 264, 0.8, false)
	crystals(s, 262, 236, 0.6, false)

	path(s, { Vector2.new(234, 183), Vector2.new(344, 180) })
	path(s, { Vector2.new(344, 180), Vector2.new(378, 186) })
	path(s, { Vector2.new(303, 172), Vector2.new(303, 132) })
	sign(s, 240, 171, 222, 180, "Canyon des machines", "★★★")
	sign(s, 262, 98, 250, 82, "Canyon des machines", "★★★")
	sign(s, 252, 195, 280, 184, "Oasis du grappin", "★")
	for i, p in
		{
			{ 246, 172 },
			{ 276, 192 },
			{ 334, 170 },
			{ 372, 172 },
			{ 310, 140 },
			{ 268, 104 },
			{ 348, 250 },
			{ 420, 212 },
		}
	do
		lantern(s, p[1], p[2], i % 2 == 1)
	end
	for _, d in { { 262, 252, 16, 10, 5, 30 }, { 350, 100, 17, 10, 5, 10 }, { 408, 268, 15, 9, 4, -30 } } do
		dune(s, d[1], d[2], d[3], d[4], d[5], d[6])
	end
	for _, p in { { 250, 130, 7 }, { 330, 98, 6 }, { 282, 236, 7 }, { 384, 270, 6 }, { 432, 122, 7 } } do
		cactus(s, p[1], p[2], p[3])
	end
	local solid = OverlapParams.new()
	solid.FilterType = Enum.RaycastFilterType.Include
	s.folder.Parent = isle -- pour que la recherche de place voie le décor déjà posé
	solid.FilterDescendantsInstances = { s.folder }
	for i = 1, 40 do
		local angle, r = rng:NextNumber(0, 2 * math.pi), 100 * math.sqrt(rng:NextNumber())
		local x, z = 340 + math.cos(angle) * r, 185 + math.sin(angle) * r
		if math.abs(groundAt(s, x, z) or 1) > 0.1 then
			continue
		end
		if #Workspace:GetPartBoundsInBox(at(s, x, 2, z), Vector3.new(5, 3, 5), solid) > 0 then
			continue
		end
		if i % 2 == 0 then
			pebbles(s, x, z, rng:NextNumber(1, 2.6))
		else
			tuft(s, x, z, { C.dry, C.sandDark }, rng:NextNumber(1.2, 2.2))
		end
	end
	sandDrift(s, 300, 5, 184, 36)
	return close(s, isle)
end

-------------------------------------------------------------------------------------------------- Temple des Obélisques

-- Obélisque de hauteur h : fût effilé, runes lumineuses, pointe dorée. Renvoie le sommet (accroche des câbles).
local function obelisk(s: Site, x: number, z: number, h: number, lit: boolean): Vector3
	local m = model(s, "Obelisk")
	local w = h * 0.15
	part(m, "Base", Vector3.new(w * 1.9, h * 0.05, w * 1.9), at(s, x, h * 0.025 - 0.4, z), C.stoneDark, M.Sandstone)
	part(m, "Base", Vector3.new(w * 1.5, h * 0.06, w * 1.5), at(s, x, h * 0.075 - 0.4, z), C.stone, M.Sandstone)
	local y = h * 0.1 - 0.4
	for i = 1, 4 do
		local seg, side = h * 0.2, w * (1.08 - i * 0.12)
		part(
			m,
			"Shaft",
			Vector3.new(side, seg, side),
			at(s, x, y + seg / 2, z),
			if i % 2 == 0 then C.stoneLight else C.stone,
			M.Sandstone
		)
		local rune = ghost(
			part(m, "Rune", Vector3.new(side * 0.22, seg * 0.55, side + 0.3), at(s, x, y + seg / 2, z), C.cyan, M.Neon)
		)
		if i == 1 and lit then
			light(rune, C.cyanLight, 30, 1)
			CollectionService:AddTag(rune, "DecorPulseLight")
		end
		y += seg
	end
	part(m, "TipBand", Vector3.new(w * 0.78, h * 0.02, w * 0.78), at(s, x, y + h * 0.01, z), C.gold)
	part(m, "Tip", Vector3.new(w * 0.52, h * 0.04, w * 0.52), at(s, x, y + h * 0.04, z), C.gold)
	part(m, "Tip", Vector3.new(w * 0.28, h * 0.04, w * 0.28), at(s, x, y + h * 0.08, z), C.glow, M.Neon)
	return at(s, x, y + h * 0.05, z).Position
end

-- Gardien de pierre assis, grappin doré à la main. `yaw` 0 = regarde l'arrivée (z décroissant)
local function guardian(s: Site, x: number, z: number, side: number)
	local m = model(s, "GuardianStatue")
	local c = at(s, x, 0, z) * CFrame.Angles(0, math.rad(180), 0)
	local function b(
		name: string,
		size: Vector3,
		px: number,
		py: number,
		pz: number,
		color: Color3,
		material: Enum.Material?
	): Part
		return part(m, name, size, c * CFrame.new(px, py, pz), color, material)
	end
	b("Plinth", Vector3.new(13, 4, 16), 0, 1.6, 0, C.stoneDark, M.Sandstone)
	b("Throne", Vector3.new(10, 8, 7), 0, 7.6, 3.6, C.stone, M.Sandstone)
	b("ThroneBack", Vector3.new(10.6, 9, 2.4), 0, 15, 6, C.stoneDark, M.Sandstone)
	b("Body", Vector3.new(7, 9, 5), 0, 15.6, 2, C.stoneLight, M.Sandstone)
	b("Belt", Vector3.new(7.5, 1.2, 5.5), 0, 12.4, 2, C.gold)
	b("Collar", Vector3.new(8, 1.4, 5.8), 0, 19.6, 2, C.gold)
	b("Head", Vector3.new(5, 5, 5), 0, 22.8, 1.6, C.stoneLight, M.Sandstone)
	b("Headdress", Vector3.new(7.4, 6.4, 3.4), 0, 22.6, 3, C.water, M.Sandstone)
	b("Crown", Vector3.new(5.6, 1, 5.6), 0, 25.7, 1.6, C.gold)
	b("Beard", Vector3.new(1.4, 2.6, 1.2), 0, 19.6, -1.4, C.gold)
	ghost(b("Mouth", Vector3.new(2, 0.4, 0.3), 0, 21.4, -1, C.bronzeDark))
	for _, i in { -1, 1 } do
		b("Leg", Vector3.new(3, 3, 8), i * 2.2, 11.4, -2.6, C.stoneLight, M.Sandstone)
		b("Shin", Vector3.new(2.8, 7, 3), i * 2.2, 6.9, -5, C.stoneLight, M.Sandstone)
		b("Anklet", Vector3.new(3.2, 0.8, 3.4), i * 2.2, 4.4, -5, C.gold)
		-- Pans de la coiffe de chaque côté du visage, sinon la tête vue de face est un simple cube
		b("Lappet", Vector3.new(1.4, 6.4, 3.4), i * 3.15, 21.6, 0.4, C.water, M.Sandstone)
		b("Arm", Vector3.new(2.2, 7, 3), i * 4.7, 16, 1.4, C.stone, M.Sandstone)
		ghost(b("Eye", Vector3.new(1, 0.7, 0.4), i * 1.2, 23.2, -1, C.cyan, M.Neon))
	end
	-- Lance-grappin tenu debout
	local px = -side * 7.2
	b("SpearShaft", Vector3.new(0.9, 20, 0.9), px, 13.4, -3, C.bronzeDark, M.Wood)
	b("SpearHead", Vector3.new(2, 2, 2), px, 24, -3, C.gold)
	for i = 0, 2 do
		local d = c * CFrame.new(px, 24.6, -3) * CFrame.Angles(0, math.rad(i * 120), 0)
		ghost(
			part(
				m,
				"Hook",
				Vector3.new(0.8, 0.8, 3),
				d * CFrame.new(0, 0.6, -1.8) * CFrame.Angles(math.rad(25), 0, 0),
				C.gold
			)
		)
		ghost(part(m, "Hook", Vector3.new(0.7, 2.4, 0.7), d * CFrame.new(0, 0.2, -3.2), C.gold))
	end
end

-- Brasero à flamme turquoise ; y = hauteur du sol où il est posé
local function brazier(s: Site, x: number, y: number, z: number, lit: boolean)
	local m = model(s, "Brazier")
	part(m, "Foot", Vector3.new(2.6, 0.8, 2.6), at(s, x, y + 0.3, z), C.stoneDark, M.Sandstone)
	part(m, "Stem", Vector3.new(1.2, 3.4, 1.2), at(s, x, y + 2.3, z), C.gold)
	cylinder(m, "Bowl", 3.6, 1.2, at(s, x, y + 4.5, z) * UPRIGHT, C.metal)
	local flame = ghost(
		part(m, "Flame", Vector3.new(1.6, 1.8, 1.6), at(s, x, y + 5.9, z) * CFrame.Angles(0, 0.7, 0), C.cyan, M.Neon)
	)
	ghost(
		part(m, "FlameTip", Vector3.new(0.8, 1.2, 0.8), at(s, x, y + 7.2, z) * CFrame.Angles(0, 0.2, 0), C.cyan, M.Neon)
	)
	if lit then
		light(flame, C.cyanLight, 24, 1)
	end
end

-- Relique : grappin doré qui tourne et flotte
local function relic(s: Site, parent: Model, cf: CFrame, k: number)
	local r = model(s, "HookRelic", parent)
	ghost(part(r, "Shaft", Vector3.new(0.9, 4, 0.9) * k, cf * CFrame.new(0, 2 * k, 0), C.gold))
	ghost(part(r, "Core", Vector3.new(1.7, 1.7, 1.7) * k, cf * CFrame.Angles(0, 0.78, 0), C.cyan, M.Neon))
	for i = 0, 2 do
		local d = cf * CFrame.Angles(0, math.rad(i * 120), 0)
		ghost(
			part(
				r,
				"Claw",
				Vector3.new(0.7, 0.7, 2.6) * k,
				d * CFrame.new(0, -0.3 * k, -1.7 * k) * CFrame.Angles(math.rad(-20), 0, 0),
				C.gold
			)
		)
		ghost(part(r, "ClawTip", Vector3.new(0.6, 2.2, 0.6) * k, d * CFrame.new(0, -1.8 * k, -2.7 * k), C.gold))
	end
	r.WorldPivot = cf
	r:SetAttribute("SpinSpeed", 28)
	r:SetAttribute("BobHeight", 0.35 * k)
	r:SetAttribute("BobSpeed", 0.25)
	CollectionService:AddTag(r, "DecorSpin")
end

local TX = 90 -- axe du temple

-- Terrasse, pyramide creuse, porche, sanctuaire et tombeau caché. z = 524 (façade) à 612 (arrière).
-- Le tombeau (z 569 à 604) est derrière la fresque de DROITE du sanctuaire : un pan de mur sans collision.
local function buildTemple(s: Site): Vector3
	local m = model(s, "Temple")
	local function b(
		name: string,
		size: Vector3,
		x: number,
		y: number,
		z: number,
		color: Color3,
		material: Enum.Material?
	): Part
		return part(m, name, size, at(s, TX + x, y, z), color, material or M.Sandstone)
	end
	-- Terrasse de 6 de haut, évidée sous le tombeau, et ses 10 marches
	b("Terrace", Vector3.new(96, 6.5, 45), 0, 2.75, 546.5, C.stone)
	for _, i in { -1, 1 } do
		b("Terrace", Vector3.new(28, 6.5, 43), i * 34, 2.75, 590.5, C.stone)
		b("StairWall", Vector3.new(4, 7.6, 17), i * 14.2, 3.3, 516, C.stoneDark)
		b("StairCap", Vector3.new(5, 1, 18), i * 14.2, 7.5, 516, C.gold, M.SmoothPlastic)
		b("TerraceTrim", Vector3.new(34, 1.2, 1.4), i * 31.4, 5.6, 523.9, C.stoneLight)
	end
	b("Terrace", Vector3.new(40, 6.5, 8), 0, 2.75, 608, C.stone)
	for i = 1, 10 do
		b(
			"Step",
			Vector3.new(24.4, 0.6 * i + 0.4, 1.5),
			0,
			0.3 * i - 0.2,
			508.25 + i * 1.5,
			if i % 2 == 0 then C.stoneLight else C.stone
		)
	end

	-- Premier étage : murs pleins autour du sanctuaire et du tombeau
	for _, i in { -1, 1 } do
		b("FrontWall", Vector3.new(28, 11, 4), i * 18, 11.5, 546, C.stoneLight)
		b("SideWall", Vector3.new(12, 11, 56), i * 26, 11.5, 576, C.stoneLight)
		b("DoorPost", Vector3.new(1.6, 10.2, 5.2), i * 4.7, 11.1, 545.8, C.gold, M.SmoothPlastic)
	end
	b("BackWall", Vector3.new(64, 11, 4), 0, 11.5, 606, C.stoneLight)
	b("DoorTop", Vector3.new(8, 1.5, 4), 0, 16.25, 546, C.stoneLight)
	b("DoorLintel", Vector3.new(12.4, 1.4, 5.6), 0, 16.7, 545.8, C.gold, M.SmoothPlastic)
	b("Ceiling", Vector3.new(65.4, 1.6, 65.4), 0, 17.8, 576, C.stoneDark)
	-- Étages pleins, chacun avec une corniche
	for i, t in { { 52, 9 }, { 40, 9 }, { 28, 9 }, { 16, 8 } } do
		local y = 18.6 + (i - 1) * 9
		b("Tier", Vector3.new(t[1], t[2], t[1]), 0, y + t[2] / 2, 576, if i % 2 == 0 then C.stoneLight else C.stone)
		b(
			"Cornice",
			Vector3.new(t[1] + 1.4, 1.2, t[1] + 1.4),
			0,
			y + t[2] - 0.7,
			576,
			if i == 3 then C.gold else C.stoneDark,
			if i == 3 then M.SmoothPlastic else M.Sandstone
		)
		if i <= 3 then
			ghost(b("Rune", Vector3.new(3.4 - i * 0.4, 4.6, 0.6), 0, y + 4, 576 - t[1] / 2, C.cyan, M.Neon))
			for _, e in { -1, 1 } do
				ghost(b("Rune", Vector3.new(1.2, 3, 0.6), e * (5.4 - i * 0.6), y + 4, 576 - t[1] / 2, C.cyan, M.Neon))
			end
		end
	end
	-- Pyramidion flottant
	local cap = model(s, "Capstone", m)
	local apex = at(s, TX, 58.4, 576)
	ghost(part(cap, "Cap", Vector3.new(10, 2, 10), apex, C.gold))
	ghost(part(cap, "Cap", Vector3.new(7, 2, 7), apex * CFrame.new(0, 2, 0), C.gold))
	ghost(part(cap, "Cap", Vector3.new(4, 2, 4), apex * CFrame.new(0, 4, 0), C.gold))
	ghost(part(cap, "CapGem", Vector3.new(2, 2.4, 2), apex * CFrame.new(0, 6, 0), C.cyan, M.Neon))
	ghost(part(cap, "CapGlow", Vector3.new(5, 0.8, 5), apex * CFrame.new(0, -1.3, 0), C.cyan, M.Neon))
	cap.WorldPivot = apex
	cap:SetAttribute("SpinSpeed", 14)
	cap:SetAttribute("BobHeight", 0.8)
	cap:SetAttribute("BobSpeed", 0.12)
	cap:SetAttribute("SpinDistance", 620)
	CollectionService:AddTag(cap, "DecorSpin")

	-- Porche à six colonnes
	for _, x in { -31, -20, -9, 9, 20, 31 } do
		b("ColumnBase", Vector3.new(6, 1.4, 6), x, 6.6, 531, C.stoneDark)
		cylinder(m, "Column", 4, 12.4, at(s, TX + x, 13.4, 531) * UPRIGHT, C.stoneLight, M.Sandstone)
		cylinder(m, "ColumnRing", 4.6, 0.9, at(s, TX + x, 17.6, 531) * UPRIGHT, C.gold)
		b("ColumnHead", Vector3.new(6, 1.6, 6), x, 20.2, 531, C.stoneDark)
	end
	b("Architrave", Vector3.new(70, 2.6, 6.4), 0, 22.2, 531, C.stoneLight)
	b("PorchRoof", Vector3.new(72, 1.4, 23), 0, 24.1, 539, C.stone)
	b("PorchCrest", Vector3.new(20, 4, 3), 0, 26.6, 529.4, C.stoneLight)
	ghost(b("CrestDisc", Vector3.new(4.4, 2.6, 0.6), 0, 26.6, 527.8, C.cyan, M.Neon))
	for _, i in { -1, 1 } do
		b("CrestWing", Vector3.new(11, 2, 2.4), i * 15.4, 25.7, 529.4, C.gold, M.SmoothPlastic)
	end

	-- Sanctuaire (z 548 à 566)
	ghost(b("Carpet", Vector3.new(7, 0.3, 15), 0, 6.05, 553.5, C.cloth, M.Fabric)).CastShadow = false
	b("Altar", Vector3.new(9, 2, 5), 0, 6.9, 562, C.stoneDark)
	b("AltarTop", Vector3.new(7, 1, 3.6), 0, 8.3, 562, C.gold, M.SmoothPlastic)
	relic(s, m, at(s, TX, 12, 562), 0.8)
	brazier(s, TX - 7.6, 6, 562, true)
	brazier(s, TX + 7.6, 6, 562, false)
	-- Mur du fond : le pan de x 11 à 17 est un leurre
	b("Partition", Vector3.new(31, 11, 3), -4.5, 11.5, 567.5, C.stoneLight)
	b("Partition", Vector3.new(3, 11, 3), 18.5, 11.5, 567.5, C.stoneLight)
	b("Partition", Vector3.new(6, 2.5, 3), 14, 15.75, 567.5, C.stoneLight)
	ghost(b("FalseWall", Vector3.new(6, 8.6, 0.6), 14, 10.2, 566.4, C.stoneLight))
	for _, i in { -1, 1 } do
		-- deux fresques jumelles ; celle de droite a une fente lumineuse au ras du sol
		for _, e in { -1, 1 } do
			ghost(b("MuralFrame", Vector3.new(0.7, 9, 0.7), i * 14 + e * 3.3, 10.5, 565.9, C.gold, M.SmoothPlastic))
		end
		ghost(b("MuralFrame", Vector3.new(7.8, 0.7, 0.8), i * 14, 15.2, 565.9, C.gold, M.SmoothPlastic))
		for k = 0, 2 do
			ghost(b("Mural", Vector3.new(4.2 - k * 1.3, 0.9, 0.3), i * 14, 8.6 + k * 1.05, 566, C.bronze))
		end
		ghost(b("MuralSun", Vector3.new(1.2, 1.2, 0.3), i * 14, 12.6, 566, C.gold, M.SmoothPlastic))
	end
	ghost(b("Hint", Vector3.new(5.6, 0.15, 0.3), 14, 6.1, 565.95, C.cyan, M.Neon))

	-- Tombeau : sol à 1 de haut (les monstres, qui apparaissent au niveau de l'île, n'y ont pas la place)
	b("TombFloor", Vector3.new(40, 1.4, 35), 0, 0.3, 586.5, C.stoneDark)
	for i = 1, 8 do
		local top = 6 - i * 0.6
		b(
			"TombStep",
			Vector3.new(6, top - 0.6, 1.5),
			14,
			0.6 + (top - 0.6) / 2,
			568.25 + i * 1.5,
			if i % 2 == 0 then C.stone else C.stoneLight
		)
	end
	b("TombRail", Vector3.new(1, 6.4, 12), 10.5, 3.6, 575, C.stone)
	local chest = at(s, TX - 4, 1, 591)
	part(m, "TombDais", Vector3.new(15, 0.6, 20), chest * CFrame.new(0, 0.25, 0), C.stoneLight, M.Sandstone)
	part(m, "Sarcophagus", Vector3.new(7, 4, 13), chest * CFrame.new(0, 2.5, 0), C.water, M.Sandstone)
	part(m, "SarcophagusLid", Vector3.new(7.8, 1, 13.8), chest * CFrame.new(0, 4.9, 0), C.gold)
	part(m, "Mask", Vector3.new(3.4, 1.4, 3.6), chest * CFrame.new(0, 6, -3.8), C.gold)
	part(m, "MaskHood", Vector3.new(4.8, 1, 4.6), chest * CFrame.new(0, 5.8, -4), C.water, M.Sandstone)
	for _, i in { -1, 1 } do
		ghost(part(m, "MaskEye", Vector3.new(0.7, 0.3, 0.5), chest * CFrame.new(i * 0.8, 6.75, -3.6), C.cyan, M.Neon))
		ghost(part(m, "LidBand", Vector3.new(8, 1.2, 0.8), chest * CFrame.new(0, 4.9, 1.6 + i * 2.6), C.metal))
	end
	relic(s, m, chest * CFrame.new(0, 11, 1), 0.6)
	-- Trésor : tas d'or et coffres ouverts
	for i = 1, 18 do
		local a, r = s.rng:NextNumber(0, 6.28), s.rng:NextNumber(0, 4.4)
		local h = s.rng:NextNumber(0.5, 2.6) * (1.2 - r / 5)
		local w = s.rng:NextNumber(1, 2)
		local cf = at(s, TX - 15 + math.cos(a) * r, 1 + h / 2, 598.5 + math.sin(a) * r) * CFrame.Angles(0, a, 0)
		part(m, "Gold", Vector3.new(w, h, w), cf, if i % 3 == 0 then C.glow else C.gold)
	end
	for _, q in { { 14, 599, 20 }, { 3, 601, -8 } } do
		local cf = at(s, TX + q[1], 1, q[2]) * CFrame.Angles(0, math.rad(q[3]), 0)
		part(m, "Chest", Vector3.new(5, 2.4, 3), cf * CFrame.new(0, 1.1, 0), C.bronze, M.WoodPlanks)
		ghost(part(m, "ChestGold", Vector3.new(4.2, 0.8, 2.2), cf * CFrame.new(0, 2.5, 0), C.gold))
		part(
			m,
			"ChestLid",
			Vector3.new(5, 0.6, 3),
			cf * CFrame.new(0, 3.6, -1.9) * CFrame.Angles(math.rad(70), 0, 0),
			C.bronze,
			M.WoodPlanks
		)
		ghost(part(m, "ChestBand", Vector3.new(0.8, 2.6, 3.2), cf * CFrame.new(0, 1.15, 0), C.gold))
	end
	for _, z in { 578, 588, 598 } do
		for _, i in { -1, 1 } do
			ghost(b("TombRune", Vector3.new(0.5, 4, 1.4), i * 19.9, 10, z, C.cyan, M.Neon))
		end
	end
	brazier(s, TX - 15, 1, 580, true)
	brazier(s, TX + 8, 1, 596, true)
	-- Volume de découverte (SecretService, ZoneConfig.world.secrets)
	local zone = ghost(b("SecretZone_FirstHunterTomb", Vector3.new(38, 14, 24), 0, 8, 591, C.cyan))
	zone.Transparency = 1
	zone.CastShadow = false
	zone:SetAttribute("WorldId", "AncientDesert")
	zone:SetAttribute("SecretId", "FirstHunterTomb")
	zone:AddTag("SecretZone")
	return apex.Position
end

function Decor.buildTemple(): string
	local s, isle = open("Temple")
	local rng = s.rng
	local apex = buildTemple(s)
	-- Deux géants dans l'axe du grand escalier (x 45), visibles depuis l'arrivée
	local left, right = obelisk(s, 17, 396, 66, true), obelisk(s, 73, 396, 66, true)
	cable(s.folder, "GlowCable", left, right, 7, 10, 0.5, C.glow, M.Neon)
	cable(s.folder, "GlowCable", left, apex, 13, 14, 0.5, C.glow, M.Neon)
	cable(s.folder, "GlowCable", right, apex, 13, 14, 0.5, C.glow, M.Neon)
	for i, p in { { 6, 470 }, { 176, 420 }, { 180, 500 }, { 14, 545 } } do
		obelisk(s, p[1], p[2], 28, i == 2)
	end
	guardian(s, 60, 508, -1)
	guardian(s, 120, 508, 1)
	brazier(s, 52, 6, 533, false)
	brazier(s, 128, 6, 533, false)

	-- Soleil de l'esplanade : cercle et rayons à plat, sans collision
	local sun = model(s, "SunMosaic")
	local c = at(s, TX, 0, 450)
	local function flat(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material)
		ghost(part(sun, "SunSlab", size, cf, color, material)).CastShadow = false
	end
	for i = 0, 27 do
		local d = c * CFrame.Angles(0, i / 28 * 2 * math.pi, 0)
		flat(
			Vector3.new(7.2, if i % 2 == 0 then 0.24 else 0.36, 5),
			d * CFrame.new(0, 0, -34),
			if i % 2 == 0 then C.stone else C.stoneDark,
			M.Sandstone
		)
	end
	for i = 0, 11 do
		local d = c * CFrame.Angles(0, (i + 0.5) / 12 * 2 * math.pi, 0)
		local long = i % 2 == 0
		flat(
			Vector3.new(3, if long then 0.26 else 0.2, if long then 15 else 9),
			d * CFrame.new(0, 0, if long then -20 else -17),
			if long then C.gold else C.stoneLight,
			if long then M.SmoothPlastic else M.Sandstone
		)
	end
	for i, w in { 14, 10, 4 } do
		flat(
			Vector3.new(w, 0.2 + i * 0.12, w),
			c * CFrame.Angles(0, i * 0.785, 0),
			if i == 1 then C.stoneDark elseif i == 2 then C.gold else C.cyan,
			if i == 3 then M.Neon else M.SmoothPlastic
		)
	end

	path(s, { Vector2.new(45, 364), Vector2.new(45, 400), Vector2.new(66, 424) })
	path(s, { Vector2.new(90, 486), Vector2.new(90, 506) })
	path(s, { Vector2.new(125, 460), Vector2.new(236, 513) })
	sign(s, 28, 372, 45, 345, "Temple des Obélisques", "★★★★")
	sign(s, 214, 516, 180, 480, "Belvédère", "★")
	for i, p in { { 60, 372 }, { 32, 418 }, { 150, 462 }, { 210, 492 } } do
		lantern(s, p[1], p[2], i % 2 == 0)
	end
	column(s, 150, 396, 4, false)
	column(s, 140, 412, 2, true)
	column(s, 196, 452, 4, false)
	column(s, 0, 500, 3, true)
	column(s, 164, 560, 4, false)
	column(s, 24, 584, 3, false)
	for _, p in
		{ { 34, 518, 17, 3 }, { 146, 518, 18, -3 }, { 152, 592, 16, 3 }, { 196, 548, 17, -2 }, { -8, 440, 16, 2 } }
	do
		palm(s, p[1], p[2], p[3], p[4])
	end
	for _, d in
		{
			{ 176, 450, 20, 12, 6, 40 },
			{ 12, 424, 17, 10, 5, -20 },
			{ 200, 585, 14, 9, 4, 10 },
			{ 120, 392, 17, 9, 5, 5 },
			{ 4, 520, 15, 10, 5, 70 },
		}
	do
		dune(s, d[1], d[2], d[3], d[4], d[5], d[6])
	end
	crystals(s, 190, 402, 0.9, false)
	crystals(s, 206, 520, 0.8, false)
	crystals(s, -18, 482, 1, true)
	crystals(s, 162, 598, 0.8, false)
	for _, p in { { 104, 384, 7 }, { 206, 432, 8 }, { -24, 455, 7 }, { -10, 556, 8 }, { 186, 580, 7 }, { 172, 384, 6 } } do
		cactus(s, p[1], p[2], p[3])
	end
	s.folder.Parent = isle
	local solid = OverlapParams.new()
	solid.FilterType = Enum.RaycastFilterType.Include
	solid.FilterDescendantsInstances = { s.folder }
	for i = 1, 44 do
		local angle, r = rng:NextNumber(0, 2 * math.pi), 118 * math.sqrt(rng:NextNumber(0.12, 1))
		local x, z = TX + math.cos(angle) * r, 495 + math.sin(angle) * r
		if (Vector2.new(x, z) - Vector2.new(TX, 450)).Magnitude < 40 then
			continue -- le soleil au sol reste propre
		end
		if math.abs(groundAt(s, x, z) or 1) > 0.1 then
			continue
		end
		if #Workspace:GetPartBoundsInBox(at(s, x, 2, z), Vector3.new(5, 3, 5), solid) > 0 then
			continue
		end
		if i % 2 == 0 then
			pebbles(s, x, z, rng:NextNumber(1, 2.4))
		else
			tuft(s, x, z, { C.dry, C.sandDark }, rng:NextNumber(1.2, 2.2))
		end
	end
	sandDrift(s, 60, 5, 450, 40)
	sandDrift(s, 150, 5, 470, 40)
	return close(s, isle)
end

return Decor
