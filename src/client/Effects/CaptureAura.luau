--!strict
-- CaptureAura : aura en blocs autour du joueur pendant toute la capture, une par rareté de monstre
-- (d'après les 7 planches du porteur, 24/12/2026). Appelée par CaptureFx, sur l'écran du joueur seulement.
-- Effets réduits : version légère (light), les mêmes formes avec environ trois fois moins de blocs ; rien en Performance.
-- Couleur, matière et transparence sont fixées à la création : ensuite, seules la place et l'échelle changent.

local RarityConfig = require(game:GetService("ReplicatedStorage").Shared.Config.RarityConfig)

local CaptureAura = {}

export type Aura = {
	-- feet : milieu des pieds ; target : le monstre ; g : enveloppe de 0 à 1 ; age : secondes depuis le début
	update: (self: Aura, feet: Vector3, target: Vector3, camera: CFrame, g: number, age: number) -> (),
	hide: (self: Aura) -> (),
	destroy: (self: Aura) -> (),
}

type Frame = {
	age: number,
	open: number, -- ouverture des anneaux, de 0 à 1
	g: number,
	face: CFrame, -- tourne une pièce vers la caméra
	yaw: CFrame, -- pareil, sans l'inclinaison : l'arrière de l'aura (-Z) est à l'opposé de la caméra
	side: number, -- monstre vu de la caméra : de -1 (à gauche du joueur) à 1 (à droite)
}
-- Place et taille d'une pièce, par rapport aux pieds du joueur
type Motion = (f: Frame) -> (CFrame, Vector3)
type Look = { colors: { Color3 }, glow: boolean, clear: number?, exact: boolean? } -- exact : couleur Neon sans correction
type Piece = { color: Color3, glow: boolean, clear: number, motion: Motion }
type Builder = (kit: Kit) -> ()
type Kit = {
	rng: Random,
	light: boolean,
	few: (count: number, light: number) -> number, -- nombre de blocs selon la version
	add: (look: Look, motion: Motion) -> (),
	ring: (look: Look, def: Ring) -> (),
	ribbon: (look: Look, def: Ribbon) -> (),
	rise: (look: Look, def: Rise) -> (),
	stars: (look: Look, count: number, near: number, far: number, size: number) -> (),
}
type Ring = {
	count: number,
	radius: number,
	y: number,
	width: number,
	height: number,
	spin: number, -- radians par seconde
	gap: number?, -- part de blocs absents
	jitter: number?, -- irrégularité du rayon et de la hauteur (studs)
	tilt: CFrame?,
}
type Ribbon = {
	count: number,
	radius: number,
	from: number, -- hauteurs
	to: number,
	turns: number,
	start: number, -- angle de départ
	spin: number,
	size: number,
	leafy: number?, -- désordre des blocs (feuilles)
}
type Rise = { count: number, near: number, far: number, height: number, size: Vector3, speed: number, tumble: boolean? }

local TAU = 2 * math.pi
local HIDDEN = CFrame.new(0, -5000, 0)
local OPEN_TIME = 0.35
local SCALE = 0.75 -- toute l'aura : au-delà, elle cache le monstre et le câble
local PIXEL = 0.16 -- marche des rubans : ils montent par paliers, comme sur les planches

local function hex(...: string): { Color3 }
	local colors = {}
	for _, code in { ... } do
		table.insert(colors, Color3.fromHex(code))
	end
	return colors
end

-- Le Neon éclaircit beaucoup les teintes vives (le vert vire au cyan, l'or au jaune) : on les assombrit d'avance
local function forNeon(color: Color3): Color3
	local hue, saturation, value = color:ToHSV()
	return Color3.fromHSV(hue, saturation, value * (1 - 0.45 * math.min(1, saturation * 1.3)))
end

local function makeKit(pieces: { Piece }, seed: number, light: boolean): Kit
	local rng = Random.new(seed)
	local kit = {} :: Kit
	kit.rng = rng
	kit.light = light

	function kit.few(count, lightCount)
		return if light then lightCount else count
	end

	function kit.add(look, motion)
		local color = look.colors[rng:NextInteger(1, #look.colors)]
		table.insert(pieces, {
			color = if look.glow and not look.exact then forNeon(color) else color,
			glow = look.glow,
			clear = look.clear or 0,
			motion = motion,
		})
	end

	-- Anneau de blocs, plat ou penché
	function kit.ring(look, def)
		local tilt, jitter = def.tilt or CFrame.identity, def.jitter or 0
		local count = kit.few(def.count, math.ceil(def.count * 0.5))
		local length = TAU * def.radius / count * 1.04
		for i = 1, count do
			if rng:NextNumber() >= (def.gap or 0) then
				local angle = i / count * TAU
				local radius = def.radius + rng:NextNumber(-jitter, jitter)
				local height = def.height + rng:NextNumber(0, jitter)
				kit.add(look, function(f)
					local turn = CFrame.Angles(0, angle + f.age * def.spin, 0)
					local at = tilt * turn * CFrame.new(radius * f.open, height * f.g / 2, 0)
					return CFrame.new(0, def.y, 0) * at, Vector3.new(def.width, height, length * f.open) * f.g
				end)
			end
		end
	end

	-- Ruban en spirale : il se déroule depuis le bas, plus épais au milieu
	function kit.ribbon(look, def)
		local leafy = def.leafy or 0
		local count = kit.few(def.count, math.ceil(def.count * 0.45))
		for i = 1, count do
			local s = (i - 0.5) / count
			local offset = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)) * leafy
			local tumble = CFrame.Angles(rng:NextNumber(-1, 1) * leafy * 3, rng:NextNumber(-1, 1) * leafy * 3, 0)
			local scale = def.size * (0.35 + 0.65 * math.sin(math.pi * s)) * (1 + rng:NextNumber(-1, 1) * leafy)
			if leafy > 0 then
				scale *= kit.few(1, 1.5) -- moins de feuilles, plus grosses : la liane reste continue
			end
			local y = math.round((def.from + (def.to - def.from) * s) / PIXEL) * PIXEL
			local length = math.max(scale, TAU * def.radius * math.abs(def.turns) / count * 1.1)
			kit.add(look, function(f)
				local shown = math.clamp((f.age * 2.2 - s) * 8, 0, 1) * f.g
				local turn = CFrame.Angles(0, def.start + s * def.turns * TAU + f.age * def.spin, 0)
				local at = CFrame.new(0, y, 0) * turn * CFrame.new(Vector3.xAxis * def.radius + offset) * tumble
				return at, Vector3.new(scale * 0.6, scale, if leafy > 0 then scale else length) * shown
			end)
		end
	end

	-- Éclats qui montent en boucle
	function kit.rise(look, def)
		for _ = 1, kit.few(def.count, math.ceil(def.count * 0.3)) do
			local angle, radius = rng:NextNumber(0, TAU), rng:NextNumber(def.near, def.far)
			local phase, speed = rng:NextNumber(), def.speed * rng:NextNumber(0.7, 1.3)
			local size = def.size * rng:NextNumber(0.6, 1.2)
			local spin = if def.tumble then rng:NextNumber(-3, 3) else 0
			kit.add(look, function(f)
				local t = (f.age * speed + phase) % 1
				local at = Vector3.new(math.cos(angle) * radius, 0.2 + def.height * t, math.sin(angle) * radius)
				local turn = CFrame.Angles(spin * (f.age + phase), angle + spin * f.age, 0)
				return CFrame.new(at) * turn, size * math.sin(math.pi * t) * f.g
			end)
		end
	end

	-- Étoiles « + » tournées vers la caméra, qui scintillent
	function kit.stars(look, count, near, far, size)
		for _ = 1, kit.few(count, math.ceil(count * 0.4)) do
			local angle, radius, y = rng:NextNumber(0, TAU), rng:NextNumber(near, far), rng:NextNumber(1.2, 6)
			local phase, scale = rng:NextNumber(0, TAU), size * rng:NextNumber(0.6, 1.2)
			local at = Vector3.new(math.cos(angle) * radius, y, math.sin(angle) * radius)
			for _, shape in { Vector3.new(1, 0.2, 0.2), Vector3.new(0.2, 1, 0.2) } do
				kit.add(look, function(f)
					local twinkle = 0.55 + 0.45 * math.sin(f.age * 7 + phase)
					return CFrame.new(at) * f.face, shape * scale * twinkle * f.g
				end)
			end
		end
	end

	return kit
end

-- Paroi de lumière au-dessus d'un anneau, en deux étages de plus en plus transparents
local function wall(kit: Kit, colors: { Color3 }, radius: number, height: number, clear: number)
	if kit.light then
		return -- grandes surfaces transparentes : le plus coûteux sur mobile
	end
	for i = 0, 1 do
		kit.ring({ colors = colors, glow = true, clear = clear + (1 - clear) * 0.5 * i }, {
			count = 28,
			radius = radius,
			y = height * i / 2,
			width = 0.04,
			height = height / 2,
			spin = 0,
		})
	end
end

-- ===================================================================== une aura par rareté

-- Commun : deux anneaux blancs brisés, un cercle de points, quelques pixels
local function common(kit: Kit)
	local white, grey = hex("ffffff", "e6f5ea"), hex("a9bdb0", "c3d3c8")
	kit.ring(
		{ colors = white, glow = true },
		{ count = 40, radius = 2.9, y = 0.06, width = 0.2, height = 0.14, spin = 0.7, gap = 0.18 }
	)
	kit.ring(
		{ colors = grey, glow = false },
		{ count = 30, radius = 3.2, y = 0.05, width = 0.26, height = 0.2, spin = -0.45, gap = 0.45 }
	)
	wall(kit, white, 3.05, 1.8, 0.82)
	local dots = kit.few(40, 20)
	for i = 1, dots do
		local angle = i / dots * TAU
		kit.add({ colors = white, glow = true }, function(f)
			local turn = CFrame.Angles(0, angle - f.age * 0.5, 0)
			return turn * CFrame.new(3.1 * f.open, 2.9 * f.open, 0), Vector3.one * 0.1 * f.g
		end)
	end
	kit.rise(
		{ colors = white, glow = true },
		{ count = 14, near = 1.5, far = 3.2, height = 4.5, size = Vector3.one * 0.17, speed = 0.5 }
	)
end

-- Peu commun : deux lianes de feuilles, des fleurs de pixels, un cercle vert
local function uncommon(kit: Kit)
	local leaves = hex("3f7d2c", "5a9e2f", "7fbf3a", "2f6b34", "96cc48")
	local glow = hex("18c964", "25e07c")
	kit.ring(
		{ colors = glow, glow = true },
		{ count = 44, radius = 3, y = 0.05, width = 0.16, height = 0.1, spin = 0.3 }
	)
	kit.ring(
		{ colors = glow, glow = true, clear = 0.72 },
		{ count = 36, radius = 3.25, y = 0.04, width = 0.5, height = 0.03, spin = 0 }
	)
	wall(kit, glow, 3, 2, 0.8)
	for i = 0, 1 do
		kit.ribbon({ colors = leaves, glow = false }, {
			count = 46,
			radius = 3,
			from = 0.9,
			to = 5.2,
			turns = 1.05,
			start = i * math.pi,
			spin = 1.5,
			size = 0.42,
			leafy = 0.22,
		})
	end
	-- Fleurs : une croix verte, un cœur clair
	local flowers = kit.few(8, 4)
	for i = 1, flowers do
		local angle, radius, y = i / flowers * TAU, kit.rng:NextNumber(2.6, 3.7), kit.rng:NextNumber(1.2, 5.8)
		local size = kit.rng:NextNumber(0.45, 0.7)
		local function place(f: Frame): CFrame
			local bob = 0.2 * math.sin(f.age * 3 + i)
			return CFrame.Angles(0, angle + f.age * 0.6, 0) * CFrame.new(radius, y + bob, 0)
		end
		for _, shape in { Vector3.new(1, 0.33, 0.12), Vector3.new(0.33, 1, 0.12), Vector3.new(0.66, 0.66, 0.1) } do
			kit.add({ colors = hex("0fae4e", "17c25a"), glow = true }, function(f)
				return CFrame.new(place(f).Position) * f.face, shape * size * f.open * f.g
			end)
		end
		kit.add({ colors = hex("d9ffd0"), glow = true }, function(f)
			return CFrame.new(place(f).Position) * f.face, Vector3.new(0.3, 0.3, 0.2) * size * f.open * f.g
		end)
	end
	kit.rise(
		{ colors = hex("e9ffb0", "a6f56a", "4fe08a"), glow = true },
		{ count = 20, near = 1.6, far = 3.6, height = 5.5, size = Vector3.one * 0.16, speed = 0.55 }
	)
end

-- Rare : couronne de runes, trois rubans d'énergie
local function rare(kit: Kit)
	local stone, edge = hex("0f5f86", "14729c", "0c4f73"), hex("28b4f0", "7fe0ff")
	kit.ring(
		{ colors = stone, glow = false },
		{ count = 40, radius = 2.8, y = 0.04, width = 0.85, height = 0.2, spin = 0.35 }
	)
	kit.ring(
		{ colors = edge, glow = true },
		{ count = 36, radius = 3.3, y = 0.04, width = 0.12, height = 0.3, spin = 0.35, gap = 0.14 }
	)
	-- Runes : trois ou quatre traits posés sur la couronne (x, z, longueur, angle)
	local runes: { { { number } } } = {
		{ { -0.16, 0, 0.6, 0 }, { 0.04, -0.14, 0.42, 0.9 }, { 0.04, 0.14, 0.42, -0.9 } },
		{ { -0.16, 0, 0.6, 0 }, { 0.16, 0, 0.6, 0 }, { 0, 0, 0.42, 0.8 } },
		{ { -0.1, 0, 0.62, 0.35 }, { 0.1, 0, 0.62, -0.35 }, { 0, 0.08, 0.3, 1.57 } },
	}
	local marks = kit.few(11, 6)
	for i = 1, marks do
		local angle = i / marks * TAU
		for _, stroke in runes[i % #runes + 1] do
			kit.add({ colors = hex("c4f4ff"), glow = true }, function(f)
				local turn = CFrame.Angles(0, angle + f.age * 0.35, 0) * CFrame.new(2.8 * f.open, 0.3 * f.g, 0)
				local at = turn * CFrame.new(stroke[2], 0, stroke[1]) * CFrame.Angles(0, stroke[4] + math.pi / 2, 0)
				return at, Vector3.new(0.11, 0.1, stroke[3]) * f.g
			end)
		end
	end
	local ribbons: { { any } } = {
		{ hex("1a9fe0", "35b9f2", "e4fbff"), 2.7, 0.7, 5.6, 0.95, 0.3 },
		{ hex("0f86c4", "22a6e6"), 2.45, 1.1, 4.6, 0.8, 0.24 },
		{ hex("bff2ff", "5fd2ff"), 2.95, 0.5, 3.4, 0.7, 0.22 },
	}
	for i, r in ribbons do
		if kit.light and i == 2 then
			continue
		end
		kit.ribbon({ colors = r[1], glow = true }, {
			count = 44,
			radius = r[2],
			from = r[3],
			to = r[4],
			turns = r[5],
			start = i / 3 * TAU,
			spin = 2.4,
			size = r[6],
		})
	end
	kit.rise(
		{ colors = hex("2f86a8", "79d6f2"), glow = false, clear = 0.2 },
		{ count = 10, near = 2.4, far = 3.6, height = 5.8, size = Vector3.one * 0.26, speed = 0.4, tumble = true }
	)
	kit.rise(
		{ colors = hex("9fe9ff", "ffffff"), glow = true },
		{ count = 16, near = 1.6, far = 3.4, height = 5, size = Vector3.one * 0.13, speed = 0.6 }
	)
end

-- Épique : sol brisé en cercles, éclairs, colonne torsadée au-dessus du joueur
local function epic(kit: Kit)
	local rock, light = hex("5b2bb0", "6b35c9", "4a2196"), hex("a02bff", "d05cff")
	local radii = { 1.2, 1.9, 2.6, 3.3, 3.95 }
	for i, radius in radii do
		if kit.light and i % 2 == 0 then
			continue
		end
		kit.ring({ colors = rock, glow = false }, {
			count = 12 + i * 5,
			radius = radius,
			y = 0.03,
			width = 0.5,
			height = 0.12 + 0.04 * i,
			spin = if i % 2 == 0 then 0.25 else -0.2,
			gap = 0.02 + 0.03 * i,
			jitter = 0.03 * i,
		})
	end
	for i, radius in { 1.55, 2.95 } do
		kit.ring(
			{ colors = light, glow = true },
			{ count = 30, radius = radius, y = 0.05, width = 0.12, height = 0.16, spin = 0.9 - i * 0.6, gap = 0.2 }
		)
	end
	for _ = 1, kit.few(22, 6) do
		local angle, radius, size =
			kit.rng:NextNumber(0, TAU), kit.rng:NextNumber(4.1, 5.2), kit.rng:NextNumber(0.14, 0.38)
		kit.add({ colors = rock, glow = false }, function(f)
			local hop = math.abs(math.sin(f.age * 4 + angle * 5)) * 0.25
			local at = CFrame.Angles(0, angle, 0) * CFrame.new(radius * f.open, size / 2 + hop, 0)
			return at * CFrame.Angles(0, angle * 3, 0), Vector3.one * size * f.g
		end)
	end
	-- Colonne : quatre brins qui s'enroulent, du sombre au rose
	for strand = 0, 3, kit.few(1, 2) do
		for i = 1, 20, kit.few(1, 2) do
			local y, wide = 5.2 + i * 0.42, kit.rng:NextNumber(0.24, 0.5)
			local tall = kit.rng:NextNumber(0.45, 0.95) * kit.few(1, 1.6)
			local radius = 0.5 + 0.2 * math.sin(i * 0.9 + strand)
			local colors = if (if kit.light then i % 4 ~= 1 else strand % 2 == 0)
				then hex("6a1fd0", "7d2cf0", "5418ad")
				else light
			kit.add({ colors = colors, glow = true }, function(f)
				local shown = math.clamp((f.age * 3 - (20 - i) / 20) * 6, 0, 1) * f.g -- elle descend du ciel
				local turn = CFrame.Angles(0, strand / 4 * TAU + i * 0.32 + f.age * 5, 0)
				return turn * CFrame.new(radius, y, 0), Vector3.new(wide, tall, wide) * shown
			end)
		end
	end
	-- Éclairs : ils changent de forme douze fois par seconde
	for bolt = 1, kit.few(5, 3) do
		local base = CFrame.Angles(0, bolt / 5 * TAU + 0.4, 0)
		local function joint(f: Frame, i: number): Vector3
			local shape = math.floor(f.age * 12) + bolt * 31
			local side = math.noise(i * 0.83 + 0.37, shape * 0.71 + 0.13) * 1.5
			local out = math.noise(i * 0.67 + 9.21, shape * 0.59 + 0.41) * 0.9
			return base * Vector3.new((2.5 + out) * f.open, 0.2 + i * 0.55, side)
		end
		for i = 0, 5 do
			kit.add({ colors = hex("ffb8ff", "ffffff"), glow = true }, function(f)
				local a, b = joint(f, i), joint(f, i + 1)
				return CFrame.lookAt((a + b) / 2, b), Vector3.new(0.12 * f.g, 0.12 * f.g, (b - a).Magnitude * f.g)
			end)
		end
	end
	kit.rise(
		{ colors = rock, glow = false },
		{ count = 14, near = 2.3, far = 4, height = 5.5, size = Vector3.new(0.24, 0.75, 0.24), speed = 0.5 }
	)
	kit.rise(
		{ colors = hex("ff8df5", "c84dff"), glow = true },
		{ count = 14, near = 1.5, far = 3.8, height = 5, size = Vector3.one * 0.15, speed = 0.7 }
	)
end

-- Légendaire : tas d'or, colonne de lumière, anneau à hauteur de taille
local function legendary(kit: Kit)
	local gold, light = hex("e8920c", "f7ab1e", "d97f08", "ffc23d"), hex("ffb21f", "ffd65a")
	for layer = 0, 3, kit.few(1, 2) do
		local radius = 2.95 - layer * 0.62
		local count = math.round(TAU * radius / kit.few(0.5, 0.85))
		for i = 1, count do
			local angle = (i + layer * 0.5) / count * TAU
			local r, size = radius + kit.rng:NextNumber(-0.2, 0.2), kit.rng:NextNumber(0.42, 0.62) * kit.few(1, 1.6)
			local top = 0.2 + layer * 0.26 + kit.rng:NextNumber(0, 0.18)
			local delay = layer * 0.05 + kit.rng:NextNumber(0, 0.12)
			local look: Look = if kit.rng:NextNumber() < 0.12 + layer * 0.08
				then { colors = light, glow = true }
				else { colors = gold, glow = false }
			kit.add(look, function(f)
				local grow = math.clamp((f.age - delay) * 7, 0, 1) * f.g
				local at = Vector3.new(math.cos(angle) * r, top - size / 2, math.sin(angle) * r)
				return CFrame.new(at), Vector3.one * size * grow
			end)
		end
	end
	kit.ring({ colors = light, glow = true }, {
		count = 46,
		radius = 3.1,
		y = 2.9,
		width = 0.2,
		height = 0.18,
		spin = 1.6,
		tilt = CFrame.Angles(0.1, 0, 0.13),
	})
	kit.ribbon(
		{ colors = light, glow = true },
		{ count = 24, radius = 2.8, from = 1.5, to = 2.1, turns = 0.45, start = 1, spin = 2.2, size = 0.2 }
	)
	local cubes = kit.few(16, 6)
	for i = 1, cubes do
		local angle, y, size = i / cubes * TAU, kit.rng:NextNumber(-0.6, 0.7), kit.rng:NextNumber(0.2, 0.38)
		local r = kit.rng:NextNumber(3.1, 3.8)
		kit.add({ colors = gold, glow = false }, function(f)
			local turn = CFrame.Angles(0.1, 0, 0.13) * CFrame.Angles(0, angle + f.age * 1.6, 0)
			local at = CFrame.new(0, 2.9, 0) * turn * CFrame.new(r * f.open, y, 0)
			return at * CFrame.Angles(f.age * 3, i, 0), Vector3.one * size * f.g
		end)
	end
	for i = 1, 14, kit.few(1, 4) do
		local x, z = (i - 7.5) / 14 * 4.4, kit.rng:NextNumber(-1.9, -1) -- derrière le joueur seulement
		local height, wide = kit.rng:NextNumber(6, 13), kit.rng:NextNumber(0.25, 0.6)
		kit.add({ colors = hex("ff9d1a", "ffc060"), glow = true, clear = 0.72 }, function(f)
			local tall = height * f.open * (0.9 + 0.1 * math.sin(f.age * 5 + i))
			return f.yaw * CFrame.new(x, 0.4 + tall / 2, z), Vector3.new(wide * f.g, tall, 0.05)
		end)
	end
	kit.stars({ colors = hex("fff6d0"), glow = true }, 11, 2.4, 3.8, 0.7)
	kit.rise(
		{ colors = light, glow = true },
		{ count = 18, near = 1.4, far = 3.6, height = 6, size = Vector3.one * 0.13, speed = 0.6 }
	)
end

-- Mythique : grand tourbillon de feu derrière le joueur (vu de la caméra), qui se découpe devant son cœur clair ;
-- disque de braise au sol, gerbes de pointes et deux comètes qui l'enlacent. Tout ce qui est du côté du monstre
-- s'amincit : il reste visible, et le câble passe par le trou.
-- Du plus chaud au plus froid, assombri d'avance pour le Neon : chaque bloc prend la couleur de sa place, pas une couleur au hasard
local MYTHIC_HEAT = hex("cfa766", "b87822", "b25210", "ad3010", "94121f", "7a0c2a", "5e0a2c")
local MYTHIC_ROSE = hex("a3164e", "861042")

local function mythic(kit: Kit)
	local rng = kit.rng
	-- heat : 0 = cœur clair, 1 = bord sombre
	local function look(heat: number, rose: boolean): Look
		if rose then
			return { colors = MYTHIC_ROSE, glow = true, exact = true }
		end
		local index = math.clamp(math.floor(heat * #MYTHIC_HEAT) + 1, 1, #MYTHIC_HEAT)
		return { colors = { MYTHIC_HEAT[index] }, glow = true, exact = true }
	end
	-- 1 partout, 0 en plein dans la direction du monstre (angle vu de la caméra)
	local function clearing(f: Frame, angle: number): number
		if math.abs(f.side) < 0.08 then
			return 1
		end
		local toward = if f.side > 0 then 0.6 else math.pi - 0.6
		return math.clamp((0.72 - math.cos(angle - toward)) * 2.2, 0, 1)
	end

	-- Tourbillon : des couloirs de blocs allongés ; trois bras clairs les traversent en spirale
	local lanes = kit.few(7, 4)
	for lane = 1, lanes do
		local s = (lane - 1) / (lanes - 1)
		local radius = 2.35 + 2.2 * s
		local count = math.round(TAU * radius / kit.few(0.9, 1.35))
		for j = 1, count do
			local angle = (j + rng:NextNumber(-0.3, 0.3)) / count * TAU
			local arm = math.cos(3 * angle + 5.2 * s) -- 1 = sur un bras clair
			local heat = 0.12 + 0.8 * s ^ 0.8 - 0.42 * math.max(0, arm) + 0.2 * math.max(0, -arm)
			-- Bord extérieur déchiqueté, entre les bras
			if s > 0.7 and arm < -0.2 and rng:NextNumber() < 0.55 then
				continue
			end
			local r = radius + rng:NextNumber(-0.07, 0.07)
			local length = TAU * radius / count * rng:NextNumber(0.95, 1.5)
			local wide = kit.few(0.35, 0.56) * rng:NextNumber(0.8, 1.25)
			local depth = -1.9 + 1.1 * s + rng:NextNumber(-0.12, 0.12) -- en entonnoir : le cœur est au fond
			kit.add(look(heat, s > 0.4 and arm < 0.4 and rng:NextNumber() < 0.6), function(f)
				local now = angle - f.age * 2.7 - (1 - f.open) * 2.5
				local keep = if s < 0.2 then 1 else clearing(f, now)
				local beat = 1 + 0.18 * math.sin(f.age * 11 + 3 * angle + 5 * s)
				local out = r * (1 + 0.7 * (1 - f.open))
				local place = Vector3.new(math.cos(now) * out, 3.7 + math.sin(now) * out, depth)
				local at = f.yaw * (CFrame.Angles(0, 0, now) + place)
				return at, Vector3.new(wide * beat, length, 0.3) * f.g * f.open * keep
			end)
		end
	end

	-- Disque au sol : sombre au centre, liseré clair, bord de pavés irréguliers
	local floor: { { number } } =
		{ { 1.5, 0.85 }, { 2.3, 0.62 }, { 3.05, 0.42 }, { 3.7, 0.08 }, { 4.25, 0.55 }, { 4.75, 0.8 } }
	for i, ring in floor do
		if kit.light and i % 2 == 1 then
			continue
		end
		local radius, heat = ring[1], ring[2]
		local count = math.round(TAU * radius / kit.few(1.15, 1.6))
		for j = 1, count do
			if rng:NextNumber() < (if i == #floor then 0.3 else 0.08) then
				continue
			end
			local angle, length = j / count * TAU, TAU * radius / count * rng:NextNumber(0.85, 1.15)
			local r = radius + (if i >= 5 then rng:NextNumber(-0.18, 0.18) else 0)
			local wide = if i == 4 then 0.24 else rng:NextNumber(0.42, 0.62)
			local tall = if i >= 5 then rng:NextNumber(0.14, 0.42) else 0.1
			local phase = rng:NextNumber(0, TAU)
			kit.add(look(heat + rng:NextNumber(-0.1, 0.1), i >= 2 and i ~= 4 and rng:NextNumber() < 0.3), function(f)
				local turn = CFrame.Angles(0, angle + f.age * (1.1 - i * 0.16), 0)
				local height = tall * (1 + 0.25 * math.sin(f.age * 8 + phase))
				return turn * CFrame.new(r * f.open, height / 2, 0), Vector3.new(wide, height, length * f.open) * f.g
			end)
		end
	end

	-- Gerbes de pointes à gauche et à droite : hautes et couchées vers l'extérieur, braise au pied
	for _, side in { -1, 1 } do
		for i = 1, kit.few(11, 6) do
			local spread = rng:NextNumber(-1, 1)
			local r = rng:NextNumber(3.9, 4.9)
			local tall = (4.6 - 2.4 * math.abs(spread)) * rng:NextNumber(0.65, 1.1)
			local lean, phase = 0.18 + 0.12 * (r - 3.9) + rng:NextNumber(0, 0.2), rng:NextNumber(0, TAU)
			local wide, delay = rng:NextNumber(0.2, 0.34) * kit.few(1, 1.4), 0.1 + rng:NextNumber(0, 0.2)
			local function base(f: Frame): (CFrame, number)
				local grow = 1 - (1 - math.clamp((f.age - delay) * 4, 0, 1)) ^ 3
				local low = if side * f.side > 0.08 then 0.5 else 1 -- côté monstre : deux fois plus basses
				local height = tall * low * grow * (0.9 + 0.1 * math.sin(f.age * 10 + phase)) * f.g
				local turn = f.yaw * CFrame.Angles(0, spread * 0.75, 0) * CFrame.new(side * r, 0, spread * 0.5)
				return turn * CFrame.Angles(0, 0, -side * lean), height
			end
			kit.add(look(rng:NextNumber(0.55, 0.9), i % 3 == 0), function(f)
				local at, height = base(f)
				return at * CFrame.new(0, height / 2, 0), Vector3.new(wide, height, wide)
			end)
			if not kit.light then
				kit.add(look(rng:NextNumber(0.1, 0.4), false), function(f)
					local at, height = base(f)
					local short = height * 0.42
					return at * CFrame.new(-side * wide * 0.6, short / 2, 0.08), Vector3.new(wide, short, wide)
				end)
			end
		end
	end

	-- Comètes : elles naissent devant les jambes, passent sur le côté et remontent en s'effilant
	for _, side in { -1, 1 } do
		-- écart au centre du ruban, chaleur, grosseur
		local strands: { { number } } = { { 0, 0.05, 0.2 }, { 0.2, 0.36, 0.24 }, { -0.2, 0.6, 0.24 } }
		for n, strand in strands do
			if kit.light and n == 3 then
				continue
			end
			local count = kit.few(20, 12)
			-- low : côté monstre, elle reste au ras du sol
			local function point(s: number, low: number): Vector3
				local a, r = -0.1 + 2.5 * s, 5 - 0.7 * s
				local y = 0.7 + 5.6 * s ^ 1.4 * low + strand[1]
				return Vector3.new(side * math.sin(a) * r, y, math.cos(a) * r * 0.75)
			end
			for i = 1, count do
				local s = (i - 0.5) / count
				local thick = strand[3] * (0.2 + 1.1 * math.sin(math.pi * s ^ 0.8)) * rng:NextNumber(0.8, 1.25)
				local shake = Vector3.new(0, rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)) * 0.07
				local function segment(low: number): (CFrame, number)
					local a, b = point(math.max(0, s - 0.5 / count), low), point(s + 0.5 / count, low)
					return CFrame.lookAt((a + b) / 2 + shake, b + shake), (b - a).Magnitude * 1.15
				end
				local lowAt, lowLength = segment(0.3)
				local highAt, highLength = segment(1)
				kit.add(look(strand[2] + 0.3 * s * s + rng:NextNumber(-0.08, 0.08), n == 3 and i % 3 == 0), function(f)
					local shown = math.clamp((f.age * 2.4 - s) * 6, 0, 1) * f.g
					local pulse = 0.75 + 0.45 * math.max(0, math.sin(TAU * (s * 1.5 - f.age * 2.2))) -- la lumière file
					local near = side * f.side > 0.08
					local at, length = if near then lowAt else highAt, if near then lowLength else highLength
					return f.yaw * at, Vector3.new(thick * pulse, thick * pulse, length) * shown
				end)
			end
		end
	end

	-- Braises aspirées vers le haut, étoiles
	kit.rise(
		{ colors = { MYTHIC_HEAT[2], MYTHIC_HEAT[3], MYTHIC_HEAT[4] }, glow = true, exact = true },
		{ count = 20, near = 2.6, far = 4.8, height = 6.5, size = Vector3.one * 0.19, speed = 0.75, tumble = true }
	)
	kit.stars({ colors = hex("fff6e0"), glow = true }, 8, 4, 5.4, 0.42)
end

-- Secret : trou noir sous les pieds, bord irisé, blocs d'obsidienne en suspension
local function secret(kit: Kit)
	local prism = hex("7a5cff", "35d0e8", "ff9ad8", "ffe9a0", "f4f6ff", "4a6bff")
	local void, dark = hex("000000"), hex("16121f", "1f1a2c", "0e0c15")
	local STEP, REACH = 0.5, 3.1
	-- Le trou : une bande noire par rangée ; le bord suit un losange arrondi
	local function reach(z: number): number
		local s = math.min(1, math.abs(z) / REACH)
		return math.round(REACH * (1 - s ^ 1.6) / STEP) * STEP + STEP / 2
	end
	for row = -6, 6 do
		local z = row * STEP
		local half = reach(z)
		kit.add({ colors = void, glow = false }, function(f)
			return f.yaw * CFrame.new(0, 0.05, z * f.open), Vector3.new(half * 2 * f.open, 0.08, STEP + 0.02) * f.g
		end)
		-- Bord irisé : bas devant, de plus en plus haut vers l'arrière
		local nextHalf = if row == 6 or row == -6 then 0 else reach((math.abs(row) + 1) * STEP)
		for _, side in { -1, 1 } do
			for x = nextHalf, half, STEP do
				local tall = 0.22 + math.max(0, (REACH - z) / REACH) * kit.rng:NextNumber(0.2, 0.7)
				local phase = kit.rng:NextNumber(0, TAU)
				for level, look in
					{ { colors = prism, glow = true }, { colors = hex("2b2a7a", "1c2f8a"), glow = false } } :: { Look }
				do
					if kit.light and level == 2 then
						continue
					end
					kit.add(look, function(f)
						local height = tall * (0.8 + 0.2 * math.sin(f.age * 6 + phase)) * f.g
						local at = Vector3.new(side * x, height / 2, z) * Vector3.new(f.open, 1, f.open)
						if level == 2 then
							at = at * Vector3.new(0.86, 0.6, 0.86) -- paroi intérieure, plus sombre
						end
						return f.yaw * CFrame.new(at), Vector3.new(STEP * 0.8, height, STEP * 0.8) * f.open
					end)
				end
			end
		end
	end
	-- Filets de lumière qui montent du bord, par marches
	for strand, start in { -2.9, -2.3, 2.3, 2.9 } do
		if kit.light and strand % 2 == 0 then
			continue
		end
		for i = 1, 12 do
			local x = start + math.round(kit.rng:NextNumber(-1, 1)) * 0.2
			local z = -1.2 + (strand % 2) * 1.4
			kit.add({ colors = prism, glow = true }, function(f)
				local shown = math.clamp((f.age * 3 - i / 12) * 5, 0, 1) * f.g
				local flicker = if math.noise(i * 0.7 + 0.3, math.floor(f.age * 10) * 0.37 + strand) > -0.25
					then 1
					else 0.3
				return f.yaw * CFrame.new(x, i * 0.42, z), Vector3.new(0.15, 0.44, 0.15) * shown * flicker
			end)
		end
	end
	-- Obsidienne : trois blocs décalés par rocher, une arête irisée
	local rocks = kit.few(11, 5)
	for i = 1, rocks do
		local angle, r = i / rocks * TAU + kit.rng:NextNumber(-0.2, 0.2), kit.rng:NextNumber(3.7, 4.8)
		local y, size = kit.rng:NextNumber(0.8, 6), kit.rng:NextNumber(0.4, 0.85)
		for piece = kit.few(1, 3), 4 do
			local offset = Vector3.new(kit.rng:NextNumber(-1, 1), kit.rng:NextNumber(-1, 1), kit.rng:NextNumber(-1, 1))
			local look: Look = if piece == 4 then { colors = prism, glow = true } else { colors = dark, glow = false }
			local scale = if piece == 4 then Vector3.new(0.12, 0.7, 1.02) else Vector3.new(1, 0.8, 0.9)
			kit.add(look, function(f)
				local lift = y * f.open + 0.25 * math.sin(f.age * 2.5 + i)
				local at = CFrame.Angles(0, angle + f.age * 0.4, 0) * CFrame.new(r * f.open, lift, 0)
				local turn = CFrame.Angles(f.age * 0.9 + i, f.age * 0.7 + i * 2, 0)
				return at * turn * CFrame.new(offset * size * 0.17), scale * size * f.g
			end)
		end
	end
	kit.rise(
		{ colors = dark, glow = false },
		{ count = 28, near = 2.6, far = 4.6, height = 5, size = Vector3.one * 0.25, speed = 0.35, tumble = true }
	)
end

local BUILDERS: { [RarityConfig.RarityId]: Builder } = {
	Common = common,
	Uncommon = uncommon,
	Rare = rare,
	Epic = epic,
	Legendary = legendary,
	Mythic = mythic,
	Secret = secret,
}

-- ===================================================================== cycle de vie

function CaptureAura.new(parent: Instance, rarity: RarityConfig.RarityId, light: boolean): Aura
	local pieces: { Piece } = {}
	local build = BUILDERS[rarity] or common
	build(makeKit(pieces, 41, light))

	local parts: { BasePart } = {}
	local meshes: { SpecialMesh } = {}
	local frames: { CFrame } = {}
	local hiddenFrames: { CFrame } = table.create(#pieces, HIDDEN)
	for i, piece in pieces do
		local part = Instance.new("Part")
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Size = Vector3.one
		part.Color = piece.color
		part.Material = if piece.glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Transparency = piece.clear
		part.CFrame = HIDDEN
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Brick
		mesh.Parent = part
		part.Parent = parent
		parts[i], meshes[i], frames[i] = part, mesh, HIDDEN
	end

	local visible = false
	local self = {} :: Aura

	function self.update(_self: Aura, feet: Vector3, target: Vector3, camera: CFrame, g: number, age: number)
		local look = camera.LookVector * Vector3.new(1, 0, 1)
		local ahead = (target - feet) * Vector3.new(1, 0, 1)
		local yaw = if look.Magnitude > 0.05 then CFrame.lookAlong(Vector3.zero, look) else CFrame.identity
		local frame: Frame = {
			age = age,
			open = 1 - (1 - math.clamp(age / OPEN_TIME, 0.05, 1)) ^ 3,
			g = math.max(g, 0.001),
			face = camera.Rotation,
			yaw = yaw,
			side = if ahead.Magnitude > 0.05 then yaw:VectorToObjectSpace(ahead.Unit).X else 0,
		}
		local origin = CFrame.new(feet)
		for i, piece in pieces do
			local place, size = piece.motion(frame)
			frames[i] = origin * (place.Rotation + place.Position * SCALE)
			meshes[i].Scale = size * SCALE
		end
		visible = true
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end

	function self.hide(_self: Aura)
		if visible then
			visible = false
			workspace:BulkMoveTo(parts, hiddenFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end

	function self.destroy(_self: Aura)
		for _, part in parts do
			part:Destroy()
		end
		table.clear(parts)
		table.clear(pieces)
	end

	return self
end

return table.freeze(CaptureAura)
