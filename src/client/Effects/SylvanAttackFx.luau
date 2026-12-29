--!strict
-- SylvanAttackFx : les cinq attaques longues de Sylvan-Sovereign (AttackConfig.COMBOS), d'après les planches du porteur. Local et
-- décoratif : cible, instant des dégâts et choix de l'attaque viennent du serveur (BattleShot).
-- - WildBraid : d'un nid de flammes menthe part une tresse de racines fleurie, en courbe, qui éclate sur la cible.
-- - PetalGalaxy : une galaxie de pétales s'ouvre sous la cible, bascule, accélère, puis s'effondre sur elle.
-- - LanternSwing : ses lanternes arrivent en balancier au bout de leur liane, puis quatre se referment ensemble.
-- - FlowerCrowns : couronnes de fleurs lancées autour de la cible comme des anneaux, qui se resserrent et éclosent.
-- - SacredTree : une pousse sort du sol, un dôme de lumière se ferme sur l'arbre qui grandit, puis le cerisier explose.
-- Chaque coup dessine sa part et déborde un peu sur le suivant ; une attaque interrompue s'éteint seule.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CameraShake = require(script.Parent.CameraShake)
local NexusAttackFx = require(script.Parent.NexusAttackFx)
local PiecePool = require(script.Parent.PiecePool)
local QualityManager = require(script.Parent.QualityManager)
local SoundPlayer = require(script.Parent.SoundPlayer)
local SylvanFxData = require(ReplicatedStorage.Shared.Config.SylvanFxData)

type Cast = NexusAttackFx.Cast

local TAU = 2 * math.pi
local UP = Vector3.yAxis
local FLAT = CFrame.Angles(math.pi / 2, 0, 0) -- cercle couché au sol
local WARM_TIME = 20 -- s
local OVERLAP = 0.14 -- s : un coup déborde sur le suivant, jamais de trou

-- Neon éclaircit beaucoup : teintes assombries d'avance
local PALE = Color3.fromRGB(214, 236, 200)
local SUN = Color3.fromRGB(214, 142, 34)
local MINT = Color3.fromRGB(26, 158, 112)
local ROSE = Color3.fromRGB(206, 78, 98)

local pool = PiecePool.new("SylvanAttackFx", SylvanFxData, { full = 420, low = 170, minimal = 80 })
local draw, amount, put = pool.draw, pool.amount, pool.put

local SylvanAttackFx = {}

local casts: { Cast } = {}

local function isFull(): boolean
	return QualityManager.getLevel() == "full"
end

local function random(min: number, max: number): number
	return min + math.random() * (max - min)
end

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	for index = #casts, 1, -1 do
		local cast = casts[index]
		if now - cast.start > cast.length + OVERLAP then
			table.remove(casts, index)
		else
			local target = cast.target
			if target and target.Parent then
				local position = target.Position
				cast.to = position
				cast.ground = Vector3.new(position.X, cast.ground.Y, position.Z)
			end
		end
	end
end)

-- ---------------------------------------------------------------- Courbes et repères

local function clamp01(value: number): number
	return math.clamp(value, 0, 1)
end

local function outCubic(a: number): number
	return 1 - (1 - a) ^ 3
end

-- Dépasse un peu puis revient
local function outBack(a: number): number
	local back = a - 1
	return 1 + 2.7 * back ^ 3 + 1.7 * back ^ 2
end

-- Pousse : jaillit en `time` secondes, avec un petit rebond
local function grow(t: number, time: number): number
	return math.max(0, outBack(clamp01(t / math.max(0.02, time))))
end

-- Pleine taille, puis rétrécit jusqu'à disparaître
local function vanish(a: number, from: number): number
	return if a < from then 1 else math.max(0, 1 - ((a - from) / (1 - from)) ^ 2)
end

local function anywhere(): Vector3
	local y, angle = random(-1, 1), random(0, TAU)
	local flat = math.sqrt(1 - y * y)
	return Vector3.new(math.cos(angle) * flat, y, math.sin(angle) * flat)
end

local function flatAt(angle: number): Vector3
	return Vector3.new(math.cos(angle), 0, math.sin(angle))
end

local function lookAlong(position: Vector3, direction: Vector3): CFrame
	local up = if math.abs(direction.Unit.Y) > 0.98 then Vector3.xAxis else UP
	return CFrame.lookAlong(position, direction.Unit, up)
end

local function toCamera(position: Vector3): CFrame
	local camera = Workspace.CurrentCamera
	local offset = if camera then position - camera.CFrame.Position else Vector3.zAxis
	return if offset.Magnitude > 0.1 then lookAlong(position, offset) else CFrame.new(position)
end

-- Devant la gemme du poitrail
local function heart(core: BasePart): Vector3
	return core.Position + core.CFrame.LookVector * 1.4
end

-- `action` au moment des dégâts, sur la dernière position de la cible
local function onHit(cast: Cast, action: () -> ())
	task.delay(math.max(0, cast.hit), action)
end

-- ---------------------------------------------------------------- Briques communes

local function light(at: Vector3, color: Color3, range: number, brightness: number, life: number)
	if not isFull() then
		return
	end
	draw("Light", {}, life, 0, function(part, a)
		local point = part:FindFirstChildOfClass("PointLight") :: PointLight
		point.Enabled = true
		point.Color = color
		point.Range = range
		point.Brightness = brightness * (1 - a) ^ 1.5
		part.Size = Vector3.one * 0.05
		part.CFrame = CFrame.new(at)
		part.Transparency = 1
	end)
end

local function star(at: Vector3, size: number, color: Color3, life: number)
	local spin = random(-0.3, 0.3)
	draw("Star", { color = color }, life, 0, function(part, a)
		local s = size * (if a < 0.3 then outBack(a / 0.3) else vanish(a, 0.3))
		put(part, "Star", toCamera(at) * CFrame.Angles(0, 0, spin), Vector3.new(s, s, 0.5 * s))
		part.Color = PALE:Lerp(color, clamp01(a * 1.6))
	end)
end

local function wave(ground: Vector3, from: number, to: number, color: Color3, life: number, delay: number)
	local frame = CFrame.new(ground + UP * 0.35) * FLAT
	draw("Halo", { color = color }, life, delay, function(part, a)
		local r = from + (to - from) * outCubic(a)
		put(part, "Halo", frame, Vector3.new(r, r, 6 * (1 - a) + 0.5), 0.1 + 0.9 * a * a)
		part.Color = PALE:Lerp(color, clamp01(a * 3))
	end)
end

-- Couronne de pétales couchée qui s'ouvre en tournant
local function petalRing(ground: Vector3, to: number, life: number, delay: number)
	for i = 1, 2 do
		local start, way = i * 2.6, if i == 1 then 1 else -1
		draw("Crescent", {}, life, delay + 0.05 * (i - 1), function(part, a, t)
			local r = to * (0.25 + 0.75 * outCubic(a)) * (1 - 0.16 * (i - 1))
			put(
				part,
				"Crescent",
				CFrame.new(ground + UP * 0.5) * CFrame.Angles(0, start + way * t * 4, 0) * FLAT,
				Vector3.new(r, r, 2.4 * vanish(a, 0.35) + 0.02),
				clamp01((a - 0.6) / 0.4)
			)
		end)
	end
end

-- Touffe de mousse et de fleurs : gonfle vite, roule, puis se dégonfle
local function tuft(from: Vector3, drift: Vector3, size: number, life: number, delay: number)
	local turn = CFrame.Angles(random(0, TAU), random(0, TAU), 0)
	local spin = random(-1.5, 1.5)
	draw("Moss", {}, life, delay, function(part, a)
		local s = size * outCubic(clamp01(a / 0.3)) * vanish(a, 0.35)
		put(part, "Moss", CFrame.new(from + drift * outCubic(a)) * CFrame.Angles(0, spin * a, 0) * turn, s)
	end)
end

local function cloud(center: Vector3, radius: number, count: number, rise: number, delay: number)
	local total = amount(count)
	for i = 1, total do
		local out = flatAt(i / total * TAU + random(-0.3, 0.3))
		tuft(
			center + out * radius * 0.35,
			out * radius * random(0.5, 0.9) + UP * rise * random(0.4, 1),
			radius * random(0.13, 0.23),
			random(0.5, 0.8),
			delay
		)
	end
end

-- Lucioles menthe, rose et or qui montent
local function sparks(center: Vector3, count: number, reach: number, delay: number)
	for i = 1, amount(count) do
		local direction, far, edge = anywhere(), reach * random(0.4, 1.1), random(0.1, 0.26)
		local color = if i % 3 == 0 then SUN elseif i % 4 == 0 then ROSE else MINT
		local sway = random(0, TAU)
		draw("Block", { color = color }, random(0.6, 1.1), delay, function(part, a, t)
			local at = center
				+ direction * far * outCubic(clamp01(a * 1.4))
				+ Vector3.new(0.4 * math.sin(4 * t + sway), 2 * a, 0.4 * math.cos(4 * t + sway))
			put(part, "Block", CFrame.new(at) * CFrame.Angles(t * 4, t * 3, sway), edge * vanish(a, 0.4))
		end)
	end
end

-- Pétales et feuilles : montent en vrille, puis retombent en se balançant
local function petals(center: Vector3, count: number, reach: number, floor: number, delay: number)
	local total = amount(count)
	for i = 1, total do
		local kind = if i % 4 == 0 then "Leaf" elseif i % 7 == 0 then "Blossom" else "Petal"
		local start = i / math.max(1, total) * TAU + random(-0.3, 0.3)
		local far, rise, s = reach * random(0.45, 1), random(3, 6.5), random(0.36, 0.62)
		draw(kind, {}, random(1, 1.6), delay, function(part, a, t)
			local angle = start + 2.2 * outCubic(a)
			local y =
				math.max(floor + 0.15, center.Y + rise * math.sin(math.min(1, a * 1.25) * math.pi * 0.62) - 4.4 * a * a)
			local at = Vector3.new(center.X, y, center.Z) + flatAt(angle) * far * outCubic(a)
			put(
				part,
				kind,
				CFrame.new(at) * CFrame.Angles(0.8 * math.sin(4 * t + start), t * 3 + start, 0.8 * math.cos(3.4 * t)),
				s * vanish(a, 0.65)
			)
		end)
	end
end

-- Trajectoire d'un débris : vol, retombée, un rebond, puis il glisse
local function tossed(center: Vector3, floor: number, flat: Vector3, rise: number): (number) -> Vector3
	local drop = math.max(0.1, center.Y - floor)
	local landing = (rise + math.sqrt(rise * rise + 140 * drop)) / 70
	return function(t: number): Vector3
		local y
		if t < landing then
			y = drop + rise * t - 35 * t * t
		else
			local after = t - landing
			y = math.max(0, rise * 0.35 * after - 35 * after * after)
		end
		local slide = math.min(t, landing + (t - landing) * 0.4)
		return Vector3.new(center.X, floor + y, center.Z) + flat * slide
	end
end

-- Bûches, mottes et fleurs projetées
local function scraps(kinds: { string }, center: Vector3, floor: number, count: number, out: number, size: number)
	local total = amount(count)
	for i = 1, total do
		local kind = kinds[(i - 1) % #kinds + 1]
		local flat = flatAt(i / total * TAU + random(-0.4, 0.4)) * out * random(0.6, 1.4)
		local at = tossed(center, floor + size * 0.2, flat, random(15, 29))
		local spin, s = anywhere() * 11, size * random(0.6, 1.3)
		draw(kind, {}, random(0.65, 1), 0, function(part, a, t)
			local turn = math.min(t, 0.7)
			put(
				part,
				kind,
				CFrame.new(at(t)) * CFrame.Angles(spin.X * turn, spin.Y * turn, spin.Z * turn),
				s * vanish(a, 0.65)
			)
		end)
	end
end

-- Boule de cerisier et de branches : s'ouvre d'un coup, tourne un peu, puis se rétracte
local function burst(center: Vector3, size: number, life: number, delay: number)
	local turn = CFrame.Angles(random(0, TAU), random(0, TAU), random(0, TAU))
	draw("Burst", {}, life, delay, function(part, a, t)
		put(
			part,
			"Burst",
			CFrame.new(center) * CFrame.Angles(0, 0.7 * outCubic(a), 0) * turn,
			size * grow(t, 0.14) * vanish(a, 0.45)
		)
	end)
end

-- Gerbe de racines qui perce le sol, penchée vers `ahead`
local function roots(base: Vector3, ahead: Vector3, lean: number, size: number, life: number, delay: number)
	local yaw = random(0, TAU)
	draw("Roots", {}, life, delay, function(part, a, t)
		local tall = size * grow(t, 0.16) * vanish(a, 0.74)
		put(
			part,
			"Roots",
			lookAlong(base - UP * 0.2, ahead)
				* CFrame.Angles(-lean, 0, 0)
				* CFrame.new(0, tall, 0)
				* CFrame.Angles(0, yaw + 0.5 * (1 - math.min(1, t * 5)), 0),
			Vector3.new(size * 0.85, tall, size * 0.85)
		)
	end)
end

-- Grande fleur tournée vers le ciel (ou `up`), qui s'ouvre
local function flower(at: Vector3, up: Vector3, size: number, life: number, delay: number)
	local spin = random(0, TAU)
	draw("Blossom", {}, life, delay, function(part, a, t)
		local s = size * grow(t, 0.16) * vanish(a, 0.65)
		-- +Z de la fleur = son cœur
		put(part, "Blossom", lookAlong(at, -up) * CFrame.Angles(0, 0, spin + 0.8 * t), Vector3.new(s, s, s * 1.2))
	end)
end

-- Lanterne et sa flamme. place(a, t) -> repère, taille
local function lantern(life: number, delay: number, place: (number, number) -> (CFrame, number))
	draw("Lantern", {}, life, delay, function(part, a, t)
		local frame, s = place(a, t)
		put(part, "Lantern", frame, math.max(0.02, s))
	end)
	draw("Block", { color = SUN }, life, delay, function(part, a, t)
		local frame, s = place(a, t)
		local w = math.max(0.02, s * 0.8)
		put(part, "Block", frame * CFrame.new(0, -0.12 * s, 0), Vector3.new(w, w * 1.15, w))
		part.Color = SUN:Lerp(PALE, 0.25 + 0.2 * math.sin(t * 17))
	end)
end

-- Liane tendue de `from` à `to`, garnie de feuilles. ends(a, t) -> les deux bouts
local function vine(life: number, delay: number, ends: (number, number) -> (Vector3, Vector3), thick: number)
	draw("Rod", { color = Color3.fromRGB(84, 138, 60), dark = true }, life, delay, function(part, a, t)
		local from, to = ends(a, t)
		local path = to - from
		if path.Magnitude < 0.1 then
			part.Transparency = 1
			return
		end
		put(
			part,
			"Rod",
			lookAlong((from + to) / 2, path) * CFrame.Angles(0, math.pi / 2, 0),
			Vector3.new(path.Magnitude, thick, thick)
		)
	end)
	local leaves = if isFull() then 3 else 0
	for i = 1, leaves do
		draw(if i == 2 then "Blossom" else "Leaf", {}, life, delay, function(part, a, t)
			local from, to = ends(a, t)
			local kind = if i == 2 then "Blossom" else "Leaf"
			put(
				part,
				kind,
				CFrame.new(from:Lerp(to, i / 4)) * CFrame.Angles(0.6, i * 2.2, 0.4),
				(if i == 2 then 0.42 else 0.5) * vanish(a, 0.8)
			)
		end)
	end
end

-- Éclatement fleuri : éclair, boule de cerisier, mousse, pétales
local function bloomBurst(center: Vector3, floor: number, radius: number)
	draw("Ball", { color = PALE }, 0.1, 0, function(part, a)
		put(part, "Ball", CFrame.new(center), radius * (0.7 + 0.7 * a), 0.15)
	end)
	star(center, radius * 1.4, MINT, 0.26)
	burst(center, radius * 1.05, 0.42, 0)
	cloud(Vector3.new(center.X, floor + 0.6, center.Z), radius * 1.4, 2 + radius * 1.1, radius * 0.4, 0.03)
	scraps({ "Blossom", "Log", "Leaf", "Petal" }, center, floor, 3 + radius * 2, 2.8 * radius, 0.28 + radius * 0.07)
	sparks(center, 4 + radius * 2, radius * 1.6, 0)
	light(center, MINT, 9 + radius * 3, 1.4, 0.4)
	SoundPlayer.play("SylvanBloom", center)
end

-- Grand final, commun aux dernières frappes : cerisier géant, racines, couronnes et vague de pétales
local function grandBurst(cast: Cast, center: Vector3, radius: number)
	local ground = cast.ground
	bloomBurst(center, ground.Y, radius)
	draw("Ball", { color = PALE }, 0.24, 0, function(part, a)
		put(part, "Ball", CFrame.new(center), radius * (0.8 + 1.1 * outCubic(a)) * vanish(a, 0.45), 0.1 + 0.4 * a)
		part.Color = PALE:Lerp(MINT, clamp01(a * 1.6))
	end)
	local count = if isFull() then 6 else 3
	for i = 1, count do
		local out = flatAt(i / count * TAU + 0.4)
		roots(ground + out * radius * 0.9, out, 0.55, random(1.2, 1.8), 0.8, 0.02 * i)
		flower(ground + out * radius * 1.35 + UP * 0.5, UP + out * 0.5, random(0.9, 1.4), 0.9, 0.05 + 0.03 * i)
	end
	petalRing(ground, radius * 2, 0.8, 0.04)
	wave(ground, 2, 10, MINT, 0.5, 0)
	wave(ground, 1, 7, ROSE, 0.6, 0.1)
	petals(center, 16, 7.5, ground.Y, 0.04)
	scraps({ "Log", "Moss" }, center, ground.Y, 4 + radius, 12, 0.6)
	SoundPlayer.play("SylvanBurst", center)
	SoundPlayer.play("SylvanBoom", center)
	CameraShake.impulse(center, 0.4, 48, 0.4)
end

-- Cercle au sol qui s'arrête sur le bord exact de la zone touchée
local function areaRing(cast: Cast)
	if cast.area <= 0 then
		return
	end
	onHit(cast, function()
		local frame = CFrame.new(cast.ground + UP * 0.3) * FLAT
		draw("Halo", { color = SUN }, 0.5, 0, function(part, a)
			local r = cast.area * outCubic(math.min(1, a * 1.8))
			put(part, "Halo", frame, Vector3.new(r, r, 4), clamp01((a - 0.55) / 0.45))
		end)
	end)
end

-- Cercle de fées dessiné sous la cible
local function fairyRing(cast: Cast, life: number, size: (number, number) -> number, speed: number)
	draw("Sigil", { color = MINT }, life, 0, function(part, a, t)
		local r = math.max(0.02, size(a, t))
		put(
			part,
			"Sigil",
			CFrame.new(cast.ground + UP * 0.2) * CFrame.Angles(0, os.clock() * speed, 0),
			Vector3.new(r, 1, r)
		)
	end)
end

-- ---------------------------------------------------------------- 1. WildBraid

-- Courbe de la tresse : part du nid, serpente, plonge sur la cible. k : 0..1
local function braidPoint(cast: Cast, k: number): Vector3
	local from = heart(cast.core) - UP * 1.6
	local path = cast.to - from
	local across = path:Cross(UP)
	local side = if across.Magnitude > 0.1 then across.Unit else Vector3.xAxis
	local arch = math.sin(math.pi * k)
	return from + path * k + UP * 2.6 * arch + side * 1.9 * math.sin(TAU * k + 1.4 * os.clock()) * arch
end

local function braid(
	cast: Cast,
	life: number,
	wide: (number, number) -> number,
	from: (number) -> number,
	reach: (number) -> number
)
	local tiles = if isFull() then 15 else 9
	for i = 1, tiles do
		draw("Braid", {}, life, 0, function(part, _a, t)
			local k0, k1 = math.max((i - 1) / tiles, from(t)), math.min(i / tiles, reach(t))
			if k1 - k0 < 0.004 then
				part.Transparency = 1
				return
			end
			local start, stop = braidPoint(cast, k0), braidPoint(cast, k1)
			local path = stop - start
			local w = math.max(0.02, wide((k0 + k1) / 2, t))
			put(
				part,
				"Braid",
				lookAlong((start + stop) / 2, path) * CFrame.Angles(0, 0, -os.clock() * 3.4),
				Vector3.new(w, w, path.Magnitude * 0.53)
			)
		end)
	end
	for i = 1, if isFull() then 5 else 2 do -- fleurs et lanternes qui voyagent le long de la tresse
		local kind = if i % 2 == 0 then "Lantern" else "Blossom"
		draw(kind, {}, life, 0, function(part, _a, t)
			local k = (i / 5 + os.clock() * 0.55) % 1
			local shown = clamp01((reach(t) - k) * 8) * clamp01((k - from(t)) * 8) * math.sin(math.pi * k) ^ 0.5
			local w = wide(k, t)
			local at = braidPoint(cast, k)
			local angle = i * 2.3 + os.clock() * 2
			local out =
				Vector3.new(math.cos(angle), if kind == "Lantern" then -1.3 else math.sin(angle), math.sin(angle))
			put(
				part,
				kind,
				lookAlong(at + out * w * 1.15, if kind == "Lantern" then flatAt(i) else -out),
				math.max(0.02, (if kind == "Lantern" then 0.55 else 0.8) * shown)
			)
		end)
	end
	if isFull() then
		for i = 1, 8 do -- feu follet qui court le long des racines
			draw("Block", { color = MINT }, life, 0, function(part, _a, t)
				local k = (i / 8 + os.clock() * 1.1) % 1
				local shown = clamp01((reach(t) - k) * 8) * clamp01((k - from(t)) * 8)
				local angle = i * 1.7 + os.clock() * 6
				local at = braidPoint(cast, k)
					+ Vector3.new(math.cos(angle), math.sin(angle), math.sin(angle)) * wide(k, t) * 1.1
				put(part, "Block", CFrame.new(at) * CFrame.Angles(angle, angle, 0), math.max(0.02, 0.24 * shown))
			end)
		end
	end
end

-- Nid de racines et de flammes menthe, devant ses sabots
local function nest(cast: Cast, life: number, size: (number, number) -> number)
	local function spot(): Vector3
		local at = heart(cast.core)
		return Vector3.new(at.X, cast.ground.Y, at.Z) + cast.core.CFrame.LookVector * 0.6
	end
	draw("Roots", {}, life, 0, function(part, a, t)
		local s = math.max(0.02, size(a, t))
		put(part, "Roots", CFrame.new(spot() + UP * (0.72 * s - 0.2)), Vector3.new(s * 1.35, s * 0.8, s * 1.35))
	end)
	for i = 1, 3 do
		draw("Wisp", { color = MINT }, life, 0, function(part, a, t)
			local s = math.max(0.02, size(a, t) * (0.95 - 0.16 * i) * (1 + 0.12 * math.sin(t * 19 + i * 2)))
			local at = spot() + flatAt(i * TAU / 3) * 0.4 * s
			put(
				part,
				"Wisp",
				CFrame.new(at + UP * s) * CFrame.Angles(0, t * 3 + i, 0),
				Vector3.new(0.8 * s, s, 0.8 * s)
			)
			part.Color = if i == 1 then PALE else MINT:Lerp(ROSE, 0.35 * (i - 2))
		end)
	end
end

local function braidGrow(cast: Cast)
	local open = cast.hit * 0.45
	nest(cast, cast.length + OVERLAP, function(_a, t)
		return 2 * grow(t, open)
	end)
	braid(cast, cast.length + OVERLAP, function(k)
		return 0.62 + 0.2 * k
	end, function()
		return 0
	end, function(t)
		return clamp01((t - open) / (cast.hit - open)) ^ 1.2
	end)
	SoundPlayer.play("SylvanFlame", cast.core)
	SoundPlayer.play("SylvanRoots", cast.core)
	onHit(cast, function()
		bloomBurst(cast.to, cast.ground.Y, 1.9)
		roots(cast.ground, Vector3.zAxis, 0, 1.7, cast.length - cast.hit + OVERLAP, 0)
	end)
end

local function braidSwell(cast: Cast)
	local hit = cast.hit
	nest(cast, cast.length + OVERLAP, function()
		return 2.1
	end)
	braid(cast, cast.length + OVERLAP, function(k, t)
		local pulse = math.exp(-((k - clamp01(t / hit)) * 5) ^ 2) -- la sève monte jusqu'à la cible
		return 0.62 + 0.2 * k + 0.3 * clamp01(t / hit) + 0.55 * pulse
	end, function()
		return 0
	end, function()
		return 1
	end)
	for i = 1, if isFull() then 5 else 3 do -- racines qui jaillissent autour de la cible
		local out = flatAt(i * 2.4)
		roots(cast.ground + out * 3.6, -out, 0.4, random(1.3, 1.8), cast.length + OVERLAP - 0.05 * i, 0.05 * i)
	end
	SoundPlayer.play("SylvanRoots", cast.to)
	onHit(cast, function()
		bloomBurst(cast.to, cast.ground.Y, 2.6)
		petalRing(cast.ground, 5, 0.6, 0)
		SoundPlayer.play("SylvanCrack", cast.to)
	end)
end

local function braidBurst(cast: Cast)
	local hit = cast.hit
	nest(cast, hit + 0.2, function(a)
		return 2.1 * vanish(a, 0.6)
	end)
	braid(cast, hit, function(k, t)
		return 0.95 + 0.5 * clamp01(t / hit) + 0.08 * math.sin(k * 20 - t * 26)
	end, function(t) -- toute la tresse s'engouffre dans la cible
		return clamp01((t - hit * 0.3) / (hit * 0.7)) ^ 1.7
	end, function()
		return 1
	end)
	draw("Burst", {}, hit, 0, function(part, a, t) -- bouton qui enfle sur la cible
		put(part, "Burst", CFrame.new(cast.to) * CFrame.Angles(t, t * 3, 0), 0.6 + 2 * a * a)
	end)
	SoundPlayer.play("SylvanGrow", cast.to)
	onHit(cast, function()
		grandBurst(cast, cast.to, 4.5)
	end)
end

-- ---------------------------------------------------------------- 2. PetalGalaxy

-- Disque en spirale autour de la cible : bras de pétales, fleurs et lucioles. tilt : bascule du disque
local function galaxy(
	cast: Cast,
	life: number,
	size: (number, number) -> number,
	tilt: (number) -> number,
	speed: number,
	high: (number) -> number
)
	local function plane(t: number): CFrame
		return CFrame.new(cast.ground + UP * high(t)) * CFrame.Angles(tilt(t), 0, 0.6 * tilt(t))
	end
	local rings = if isFull() then 9 else 5
	for i = 1, rings do -- croissants emboîtés : les grands tournent moins vite
		local k = i / rings
		draw("Crescent", {}, life, 0, function(part, a, t)
			local r = math.max(0.02, size(a, t) * (0.16 + 0.84 * k))
			put(
				part,
				"Crescent",
				plane(t) * CFrame.Angles(0, -os.clock() * speed * (1.7 - k) + i * 2.1, 0) * FLAT,
				Vector3.new(r, r, 1.6 + 1.6 * (1 - k))
			)
		end)
	end
	local count = if isFull() then 34 else 14
	for i = 1, count do -- deux bras en spirale
		local kind = if i % 5 == 0
			then "Blossom"
			elseif i % 4 == 0 then "Leaf"
			elseif i % 7 == 0 then "Block"
			else "Petal"
		local k = (i / count) ^ 0.8
		local arm = if i % 2 == 0 then 0 else math.pi
		draw(kind, { color = MINT }, life, 0, function(part, a, t)
			local r = size(a, t) * (0.2 + 0.9 * k)
			local angle = arm + 3.6 * k - os.clock() * speed * (1.5 - 0.7 * k)
			local bob = 0.45 * math.sin(3 * t + i)
			local at = plane(t) * Vector3.new(math.cos(angle) * r, bob, math.sin(angle) * r)
			local s = (if kind == "Block" then 0.24 elseif kind == "Blossom" then 0.62 else 0.6) * clamp01(r / 1.5)
			put(part, kind, CFrame.new(at) * CFrame.Angles(t * 2 + i, angle, 0.5), math.max(0.02, s))
		end)
	end
	draw("Ball", { color = PALE }, life, 0, function(part, a, t) -- cœur
		local s = math.max(0.02, size(a, t) * 0.13 * (1 + 0.1 * math.sin(t * 14)))
		put(part, "Ball", plane(t), Vector3.new(s, s * 0.7, s) * 2, 0.15)
		part.Color = PALE:Lerp(ROSE, 0.3)
	end)
end

local GALAXY = 6.4

local function galaxyOpen(cast: Cast)
	local hit = cast.hit
	galaxy(
		cast,
		cast.length + OVERLAP,
		function(_a, t)
			return GALAXY * outCubic(clamp01(t / hit))
		end,
		function(t)
			return 0.12 * clamp01(t / hit)
		end,
		3,
		function(t)
			return 0.7 + 0.5 * clamp01(t / hit)
		end
	)
	for _ = 1, amount(12) do -- pétales soufflés de sa ramure
		local start, bend = random(0, hit * 0.5), anywhere() * 3
		draw("Petal", {}, hit * 0.5, start, function(part, a, t)
			local from = heart(cast.core) + UP * 3
			local at = from:Lerp(cast.to, a * a * 0.5 + a * 0.5) + (bend + UP * 2) * math.sin(math.pi * a)
			put(part, "Petal", lookAlong(at, cast.to - from) * CFrame.Angles(t * 5, 0, t * 7), 0.6)
		end)
	end
	SoundPlayer.play("SylvanWind", cast.to)
	SoundPlayer.play("SylvanChime", cast.core)
	onHit(cast, function()
		bloomBurst(cast.to, cast.ground.Y, 1.8)
	end)
end

local function galaxyTurn(cast: Cast)
	local hit = cast.hit
	galaxy(
		cast,
		cast.length + OVERLAP,
		function(_a, t)
			return GALAXY * (1 + 0.14 * math.sin(clamp01(t / cast.length) * math.pi))
		end,
		function(t)
			return 0.12 + 0.34 * clamp01(t / cast.length)
		end,
		5,
		function(t)
			return 1.2 + 1.6 * clamp01(t / cast.length)
		end
	)
	local count = if isFull() then 9 else 5
	for i = 1, count do -- fleurs qui quittent les bras et piquent vers le centre
		local start = hit * 0.55 * i / count
		draw("Blossom", {}, hit - start, start, function(part, a, t)
			local out = flatAt(i * 2.4 - os.clock() * 3)
			local at = cast.to + out * GALAXY * (1 - a * a) + UP * 3.4 * math.sin(math.pi * a)
			put(part, "Blossom", lookAlong(at, cast.to - at + out * 0.1) * CFrame.Angles(0, 0, t * 14), 0.85)
		end)
	end
	SoundPlayer.play("SylvanWind", cast.to)
	onHit(cast, function()
		bloomBurst(cast.to, cast.ground.Y, 2.5)
		star(cast.to, 3.4, ROSE, 0.3)
	end)
end

local function galaxyCollapse(cast: Cast)
	local hit = cast.hit
	galaxy(
		cast,
		hit,
		function(a)
			return GALAXY * (1 + 0.2 * math.sin(math.pi * math.min(1, a * 2))) * (1 - 0.86 * a ^ 3)
		end,
		function(t)
			return 0.46 * (1 - clamp01(t / hit) ^ 2)
		end,
		9,
		function(t)
			return 2.8 + 0.2 * clamp01(t / hit)
		end
	)
	SoundPlayer.play("SylvanChime", cast.to)
	SoundPlayer.play("SylvanGrow", cast.to)
	onHit(cast, function()
		local center = cast.ground + UP * 2.8
		grandBurst(cast, center, 4.3)
		for i = 1, 2 do -- deux croissants géants s'échappent, croisés
			draw("Crescent", {}, 0.6, 0.03 * i, function(part, a, t)
				local r = 4 + 6 * outCubic(a)
				put(
					part,
					"Crescent",
					CFrame.new(center) * CFrame.Angles(0.7 * (i * 2 - 3), t * 7, 0) * FLAT,
					Vector3.new(r, r, 5 * vanish(a, 0.2) + 0.02),
					a * a
				)
			end)
		end
	end)
end

-- ---------------------------------------------------------------- 3. LanternSwing

local ROPE = 8.5 -- longueur de la liane

-- Lanterne pendue à une fleur : balancier qui traverse la cible à `hit`
local function pendulum(cast: Cast, yaw: number, delay: number, size: number)
	local hit, life = cast.hit, cast.length + OVERLAP
	local across = flatAt(yaw)
	local function anchor(): Vector3
		return cast.to + UP * (ROPE + 0.6)
	end
	local function swing(t: number): number -- angle : lâché de haut, vertical à l'impact, remonte moins loin
		if t < hit then
			return -1.35 * math.cos(clamp01(t / hit) * math.pi / 2)
		end
		return 0.8 * math.sin(clamp01((t - hit) / math.max(0.1, life - hit)) * math.pi / 2)
	end
	local function bob(t: number): Vector3
		local angle = swing(t)
		return anchor() + (across * math.sin(angle) - UP * math.cos(angle)) * ROPE
	end
	local rest = life - delay
	flower(anchor(), -UP, 1.7, rest, delay)
	lantern(rest, delay, function(a, t)
		local clock = t + delay
		local at = bob(clock)
		local up = anchor() - at
		return CFrame.lookAlong(at - up.Unit * size, across:Cross(up).Unit, up.Unit),
			size * grow(t, 0.12) * vanish(a, 0.85)
	end)
	vine(rest, delay, function(_a, t)
		return anchor(), bob(t + delay)
	end, 0.24)
	draw("Crescent", {}, 0.4, math.max(0, hit - 0.16), function(part, a, t) -- sillage
		local r = ROPE * 1.02
		put(
			part,
			"Crescent",
			CFrame.lookAlong(anchor(), across:Cross(UP).Unit, UP) * CFrame.Angles(0, 0, -2.4 + t * 2),
			Vector3.new(r, r, 3 * vanish(a, 0.2) + 0.02),
			0.2 + 0.8 * a
		)
	end)
end

local function lanternSwing(cast: Cast)
	local away = cast.to - cast.core.Position
	local base = math.atan2(away.Z, away.X) + math.pi / 2
	local side = if cast.beat % 2 == 0 then math.pi else 0
	pendulum(cast, base + side + 0.35 * (cast.beat - 2), 0, 1.15 + 0.1 * cast.beat)
	for i = 1, amount(5) do -- flammèches qui partent de la ramure vers le balancier
		draw("Block", { color = SUN }, cast.hit * 0.7, 0.02 * i, function(part, a, t)
			local from = heart(cast.core) + UP * 3
			local at = from:Lerp(cast.to + UP * ROPE, a) + anywhere() * 0.05 + UP * math.sin(math.pi * a)
			put(part, "Block", CFrame.new(at) * CFrame.Angles(t * 8, t * 6, i), 0.3 * (1 - a) + 0.02)
		end)
	end
	SoundPlayer.play("SylvanCreak", cast.to)
	SoundPlayer.play("SylvanSwing", cast.to)
	onHit(cast, function()
		bloomBurst(cast.to, cast.ground.Y, 1.8 + 0.25 * cast.beat)
		star(cast.to, 3, SUN, 0.24)
		draw("Wisp", { color = MINT }, 0.45, 0, function(part, a, t) -- la flamme se renverse sur la cible
			local s = 2.4 * grow(t, 0.08) * vanish(a, 0.35)
			put(
				part,
				"Wisp",
				CFrame.new(cast.ground + UP * math.max(0.02, s)) * CFrame.Angles(0, t * 6, 0),
				math.max(0.02, s)
			)
		end)
		SoundPlayer.play("SylvanLantern", cast.to)
	end)
end

local function lanternClose(cast: Cast)
	local hit = cast.hit
	for i = 1, 4 do -- les quatre lanternes tournent en ronde, montent, puis se jettent ensemble
		local function place(t: number): Vector3
			local k = clamp01(t / hit)
			local dive = clamp01((k - 0.66) / 0.34) ^ 2.2
			local out = flatAt(i / 4 * TAU + 3.4 * k)
			return cast.to + out * (6 * outCubic(clamp01(k * 2.4)) * (1 - dive) + 0.4) + UP * (4.6 * (1 - dive) + 0.2)
		end
		lantern(hit, 0, function(_a, t)
			return CFrame.new(place(t)) * CFrame.Angles(0.2 * math.sin(t * 6 + i), t * 3, 0), 1.35 * grow(t, hit * 0.3)
		end)
		vine(hit, 0, function(_a, t)
			return cast.to + UP * 9, place(t) + UP * 1.4
		end, 0.2)
	end
	draw("Wreath", {}, hit, 0, function(part, _a, t) -- couronne qui tient les lianes
		local s = 2.4 * grow(t, hit * 0.3)
		put(part, "Wreath", CFrame.new(cast.to + UP * 9) * CFrame.Angles(0, t * 4, 0) * FLAT, math.max(0.02, s))
	end)
	fairyRing(cast, cast.length + 0.2, function(a, t)
		return 6 * grow(t, hit * 0.4) * vanish(a, 0.75)
	end, 2)
	SoundPlayer.play("SylvanChime", cast.to)
	task.delay(hit * 0.62, function()
		SoundPlayer.play("SylvanSwing", cast.to)
	end)
	onHit(cast, function()
		grandBurst(cast, cast.to, 4.2)
		for i = 1, amount(6) do
			local out = flatAt(i / 6 * TAU)
			draw("Wisp", { color = if i % 2 == 0 then MINT else SUN }, 0.7, 0.03 * i, function(part, a, t)
				local s = math.max(0.02, 1.7 * grow(t, 0.1) * vanish(a, 0.4))
				put(part, "Wisp", CFrame.new(cast.ground + out * 4.6 * outCubic(clamp01(a * 2)) + UP * s), s)
			end)
		end
		SoundPlayer.play("SylvanLantern", cast.to)
	end)
end

-- ---------------------------------------------------------------- 4. FlowerCrowns

-- Couronne lancée de la ramure : vole à plat, tombe autour de la cible, puis y reste en se resserrant
local function crown(cast: Cast, life: number, delay: number, slot: number, size: number, lean: number)
	local hit = cast.hit - delay
	draw("Wreath", {}, life - delay, delay, function(part, a, t)
		local k = clamp01(t / hit)
		local from = heart(cast.core) + UP * 3.4
		local rest = cast.ground + UP * (0.9 + 1.35 * slot)
		local at = from:Lerp(rest, k) + UP * 5.5 * math.sin(math.pi * k)
		local tight = clamp01((t - hit) / 0.16)
		local s = size * (0.5 + 0.5 * k) * grow(t, 0.12) * (1 - 0.3 * tight) * vanish(a, 0.88)
		put(
			part,
			"Wreath",
			CFrame.new(at) * CFrame.Angles(lean * (1 - 0.4 * k), 0, lean) * CFrame.Angles(0, os.clock() * 7, 0) * FLAT,
			Vector3.new(s, s, s * 1.25)
		)
		if t < hit and isFull() and math.random() < 0.4 then
			sparks(at, 1, 0.8, 0)
		end
	end)
end

-- Croissant de pétales qui fauche la cible. way : sens
local function slash(cast: Cast, start: number, way: number, lean: number, size: number)
	draw("Crescent", {}, 0.42, start, function(part, a, t)
		local s = size * (0.8 + 0.4 * outCubic(a)) * grow(t, 0.06)
		put(
			part,
			"Crescent",
			CFrame.new(cast.to)
				* CFrame.Angles(0, 0, lean)
				* CFrame.Angles(0, way * (-1.6 + 5 * outCubic(clamp01(a * 1.4))), 0)
				* FLAT,
			Vector3.new(s, s, 5 * vanish(a, 0.3) + 0.02),
			clamp01((a - 0.55) / 0.45)
		)
	end)
	draw("Halo", { color = ROSE }, 0.3, start + 0.05, function(part, a)
		local r = size * (0.8 + 0.4 * outCubic(a))
		put(
			part,
			"Halo",
			CFrame.new(cast.to) * CFrame.Angles(0, 0, lean) * FLAT,
			Vector3.new(r, r, 4 * (1 - a) + 0.1),
			a * a
		)
	end)
	task.delay(start, function()
		SoundPlayer.play("SylvanSwing", cast.to)
	end)
end

local function crownToss(cast: Cast)
	local life = cast.length + OVERLAP
	crown(cast, life, 0, 0, 4.2, 0.1)
	fairyRing(cast, life, function(_a, t)
		return 5 * grow(t, cast.hit)
	end, 1.2)
	SoundPlayer.play("SylvanSwing", cast.core)
	SoundPlayer.play("SylvanChime", cast.core)
	onHit(cast, function()
		bloomBurst(cast.to, cast.ground.Y, 1.8)
		petalRing(cast.ground, 4.6, 0.55, 0)
	end)
end

local function crownStack(cast: Cast)
	local hit, life = cast.hit, cast.length + OVERLAP
	draw("Wreath", {}, life, 0, function(part) -- la première est restée au sol
		put(
			part,
			"Wreath",
			CFrame.new(cast.ground + UP * 0.9) * CFrame.Angles(0, os.clock() * 7, 0) * FLAT,
			Vector3.new(2.95, 2.95, 3.7)
		)
	end)
	fairyRing(cast, life, function()
		return 5
	end, 2)
	crown(cast, life, 0, 1, 3.9, 0.28)
	crown(cast, life, hit * 0.16, 2, 3.5, -0.3)
	slash(cast, math.max(0, hit - 0.2), 1, 0.5, 4.2)
	slash(cast, math.max(0, hit - 0.08), -1, -0.5, 4.2)
	SoundPlayer.play("SylvanSwing", cast.core)
	onHit(cast, function()
		bloomBurst(cast.to, cast.ground.Y, 2.4)
	end)
end

local function crownBloom(cast: Cast)
	local hit = cast.hit
	for i = 0, 2 do -- les trois couronnes se croisent en sphère et se referment
		draw("Wreath", {}, hit, 0, function(part, a, t)
			local open = math.sin(math.pi * math.min(1, a * 1.25) * 0.5)
			local s = (2.7 + 2.6 * open) * (1 - 0.6 * clamp01((a - 0.6) / 0.4) ^ 2)
			local lift = (0.9 + 1.35 * i) + (2.6 - 0.9 - 1.35 * i) * open
			put(
				part,
				"Wreath",
				CFrame.new(cast.ground + UP * lift)
					* CFrame.Angles(open * (1.05 * i + t * 2), open * (2.1 * i + t * 3), 0)
					* CFrame.Angles(0, os.clock() * 7, 0)
					* FLAT,
				Vector3.new(s, s, s * 1.2)
			)
		end)
	end
	draw("Blossom", {}, cast.length + 0.4, 0, function(part, a, t) -- la fleur géante s'ouvre dessous
		local s = (1 + 6 * clamp01(t / hit) ^ 2) * vanish(a, 0.7)
		put(
			part,
			"Blossom",
			CFrame.new(cast.ground + UP * 0.35) * CFrame.Angles(0, t * 1.6, 0) * CFrame.Angles(-math.pi / 2, 0, 0),
			Vector3.new(s, s, 1 + s * 0.5)
		)
	end)
	fairyRing(cast, cast.length + 0.3, function(a)
		return 6.4 * vanish(a, 0.7)
	end, 3)
	SoundPlayer.play("SylvanChime", cast.to)
	SoundPlayer.play("SylvanGrow", cast.to)
	onHit(cast, function()
		grandBurst(cast, cast.to, 4)
		draw("Rod", { color = PALE }, 0.55, 0, function(part, a) -- colonne de lumière qui sort de la corolle
			local w = 3.8 * grow(a * 0.6, 0.08) * vanish(a, 0.3)
			put(
				part,
				"Rod",
				CFrame.new(cast.ground + UP * 9) * CFrame.Angles(0, 0, math.pi / 2),
				Vector3.new(18, math.max(0.02, w), math.max(0.02, w)),
				0.3 + 0.6 * a
			)
			part.Color = PALE:Lerp(MINT, a)
		end)
		for i = 1, 3 do -- couronnes qui montent le long de la colonne
			draw("Wreath", {}, 0.75, 0.05 * i, function(part, a, t)
				local s = (1.6 + 2.6 * outCubic(a)) * vanish(a, 0.6)
				put(
					part,
					"Wreath",
					CFrame.new(cast.ground + UP * (1 + (3 + 2.6 * i) * outCubic(a))) * CFrame.Angles(0, t * 8, 0) * FLAT,
					math.max(0.02, s)
				)
			end)
		end
	end)
end

-- ---------------------------------------------------------------- 5. SacredTree

local DOME = 5.4

-- L'arbre, pied au sol. size(t) : demi-hauteur
local function sacredTree(cast: Cast, life: number, size: (number, number) -> number)
	draw("Tree", {}, life, 0, function(part, a, t)
		local s = math.max(0.02, size(a, t))
		put(
			part,
			"Tree",
			CFrame.new(cast.ground + UP * (s - 0.1))
				* CFrame.Angles(0.03 * math.sin(t * 5), 0.4, 0.03 * math.cos(t * 4)),
			s
		)
	end)
end

local function treeSprout(cast: Cast)
	local hit = cast.hit
	local count = if isFull() then 7 else 4
	for i = 1, count do -- racines qui courent du cerf à la cible
		local start = hit * 0.75 * (i - 1) / count
		task.delay(start, function()
			local from = heart(cast.core)
			local k = i / (count + 1)
			local path = cast.ground - Vector3.new(from.X, cast.ground.Y, from.Z)
			local side = flatAt(i * 2.4) * 1.1
			local base = cast.ground - path * (1 - k) + side
			roots(base, if path.Magnitude > 0.1 then path else Vector3.zAxis, 0.35, random(0.9, 1.3), 0.6, 0)
			tuft(base + UP * 0.4, UP * 0.8, 0.7, 0.45, 0)
			SoundPlayer.play("SylvanCrack", base)
		end)
	end
	fairyRing(cast, cast.length + OVERLAP, function(_a, t)
		return 6.4 * grow(t, hit)
	end, 0.8)
	SoundPlayer.play("SylvanRoots", cast.to)
	onHit(cast, function()
		bloomBurst(cast.to, cast.ground.Y, 1.9)
		roots(cast.ground, Vector3.zAxis, 0, 2, cast.length - hit + OVERLAP, 0)
	end)
	draw("Tree", {}, cast.length - hit + OVERLAP, hit, function(part, _a, t)
		local s = 1.3 * grow(t, 0.2)
		put(part, "Tree", CFrame.new(cast.ground + UP * (s - 0.1)) * CFrame.Angles(0, 0.4, 0), math.max(0.02, s))
	end)
end

-- Dôme de lumière et ses lianes
local function shell(
	cast: Cast,
	life: number,
	radius: (number) -> number,
	shake: (number) -> number,
	heat: (number) -> number
)
	draw("Dome", {}, life, 0, function(part, _a, t)
		local r = math.max(0.02, radius(t))
		put(
			part,
			"Dome",
			CFrame.new(cast.ground + UP * (0.5 * r) + anywhere() * shake(t)) * CFrame.Angles(0, 0.4, 0),
			r,
			0.62 - 0.3 * heat(t)
		)
	end)
	draw("Vines", {}, life, 0, function(part, _a, t)
		local r = math.max(0.02, radius(t))
		put(part, "Vines", CFrame.new(cast.ground + UP * (0.53 * r)) * CFrame.Angles(0, 0.4 + 0.5 * t, 0), r)
	end)
	for i = 1, 4 do -- lanternes en ronde autour du dôme
		lantern(life, 0, function(_a, t)
			local r = radius(t)
			local at = cast.ground
				+ flatAt(i / 4 * TAU + os.clock() * 1.5) * r * 1.2
				+ UP * (2.6 + 0.6 * math.sin(t * 5 + i))
			return CFrame.new(at) * CFrame.Angles(0, os.clock() * 2, 0.15 * math.sin(t * 6 + i)), 0.8 * clamp01(r / 3)
		end)
	end
end

local function treeDome(cast: Cast)
	local hit = cast.hit
	fairyRing(cast, cast.length + OVERLAP, function()
		return 6.4
	end, 1.4)
	shell(cast, cast.length + OVERLAP, function(t)
		return DOME * grow(t, hit * 0.75)
	end, function()
		return 0
	end, function(t)
		return 0.4 * clamp01(t / cast.length)
	end)
	sacredTree(cast, cast.length + OVERLAP, function(_a, t)
		return 1.3 + 0.9 * outCubic(clamp01(t / hit))
	end)
	for i = 1, amount(9) do -- pétales aspirés vers le dôme
		local out, far = flatAt(i * 2.4), random(8, 12)
		draw("Petal", {}, hit * random(0.5, 0.9), 0, function(part, a, t)
			local at = cast.ground + out * (DOME + (far - DOME) * (1 - a * a)) + UP * (1 + 3 * (1 - a))
			put(part, "Petal", CFrame.new(at) * CFrame.Angles(t * 8, i, t * 6), 0.7 * math.sin(math.pi * a) + 0.02)
		end)
	end
	SoundPlayer.play("SylvanChime", cast.ground)
	SoundPlayer.play("SylvanGrow", cast.ground)
	onHit(cast, function()
		star(cast.to, 4, PALE, 0.3)
		bloomBurst(cast.to, cast.ground.Y, 2.3)
		CameraShake.impulse(cast.to, 0.14, 40, 0.22)
	end)
end

local function treeBurst(cast: Cast)
	local hit = cast.hit
	shell(cast, hit, function(t)
		return DOME * (1 - 0.12 * clamp01(t / hit) ^ 2)
	end, function(t)
		return 0.2 * clamp01(t / hit) ^ 2
	end, function(t)
		return 0.4 + 0.6 * clamp01(t / hit)
	end)
	sacredTree(cast, cast.length + 0.45, function(a, t) -- crève le dôme, puis s'efface
		local late = clamp01((t - hit) / 0.16)
		return (2.2 + 0.5 * clamp01(t / hit) ^ 2 + 2.1 * outBack(late) * late) * vanish(a, 0.75)
	end)
	fairyRing(cast, cast.length + 0.3, function(a, t)
		return 6.4 * (1 + 0.35 * outCubic(clamp01((t - hit) / 0.3))) * vanish(a, 0.7)
	end, 3)
	SoundPlayer.play("SylvanCrack", cast.ground)
	onHit(cast, function()
		local ground = cast.ground
		grandBurst(cast, ground + UP * 3, 4.2)
		burst(ground + UP * 6.6, 5, 0.7, 0.04) -- le houppier géant de la planche
		scraps({ "Log", "Log", "Moss" }, ground + UP * 3, ground.Y, 9, 13, 0.9)
		local count = amount(16) -- anneau de mousse et de pétales qui se dissipe au sol
		for i = 1, count do
			local out = flatAt(i / count * TAU)
			tuft(ground + out * 4 + UP * 0.4, out * 4.5, random(0.7, 1.1), random(0.8, 1.1), 0.12)
		end
	end)
end

-- ---------------------------------------------------------------- Entrée

local BEATS: { [string]: { (Cast) -> () } } = {
	WildBraid = { braidGrow, braidSwell, braidBurst },
	PetalGalaxy = { galaxyOpen, galaxyTurn, galaxyCollapse },
	LanternSwing = { lanternSwing, lanternSwing, lanternSwing, lanternClose },
	FlowerCrowns = { crownToss, crownStack, crownBloom },
	SacredTree = { treeSprout, treeDome, treeBurst },
}

function SylvanAttackFx.play(cast: Cast)
	local beats = BEATS[cast.combo]
	local beat = if beats then beats[cast.beat] else nil
	if beat == nil then
		return
	end
	table.insert(casts, cast)
	areaRing(cast)
	beat(cast)
end

-- Au repos (IdleMotion). Blossoming : pluie de pétales de sa ramure. Glade : des fleurs poussent en rond à ses sabots.
function SylvanAttackFx.flourish(gesture: string, core: BasePart, floor: number)
	if QualityManager.getLevel() == "minimal" then
		return
	end
	local center = core.Position
	light(center, MINT, 10, 0.7, 0.7)
	if gesture == "Blossoming" then
		local crownAt = center - core.CFrame.LookVector * 1.5 + UP * 5
		petals(crownAt, 14, 6, floor, 0)
		sparks(crownAt, 12, 5, 0)
	else
		local middle = Vector3.new(center.X, floor, center.Z) - core.CFrame.LookVector * 4
		local count = amount(9)
		for i = 1, count do
			local out = flatAt(i / count * TAU)
			flower(middle + out * random(4.4, 5.2) + UP * 0.4, UP + out * 0.4, random(0.5, 0.8), 2.2, 0.06 * i)
		end
		sparks(middle + UP, 10, 5, 0.1)
	end
end

-- Au repos : un pétale tombe de sa ramure, une luciole s'échappe de sa queue
function SylvanAttackFx.ember(limb: BasePart)
	if not isFull() then
		return
	end
	local size = limb.Size
	local from = limb.CFrame
		* Vector3.new(random(-0.45, 0.45) * size.X, random(-0.1, 0.4) * size.Y, random(-0.3, 0.3) * size.Z)
	local phase = random(0, TAU)
	if math.random() < 0.45 then
		local kind = if math.random() < 0.25 then "Leaf" else "Petal"
		draw(kind, {}, 2.4, 0, function(part, a, t)
			local at = from + Vector3.new(0.8 * math.sin(2 * t + phase), -1.7 * t, 0.8 * math.cos(2 * t + phase))
			put(
				part,
				kind,
				CFrame.new(at) * CFrame.Angles(0.7 * math.sin(3 * t), phase + t * 1.5, 0.7 * math.cos(3 * t)),
				0.3 * math.min(1, a * 6) * vanish(a, 0.6)
			)
		end)
		return
	end
	local edge = random(0.1, 0.2)
	draw("Block", { color = if math.random() < 0.3 then SUN else MINT }, random(1.2, 2), 0, function(part, a, t)
		local sway = Vector3.new(0.4 * math.sin(3 * t + phase), 1.1 * t, 0.4 * math.cos(2.4 * t + phase))
		put(
			part,
			"Block",
			CFrame.new(from + sway) * CFrame.Angles(t * 3, t * 2, 0),
			edge * math.min(1, a * 8) * vanish(a, 0.4)
		)
	end)
end

-- À la pose du monstre : une petite pièce cachée dans son corps. Roblox ne charge la texture d'une pièce que lorsqu'elle est
-- affichée ; sans elle, les pièces du premier tir sont grises.
function SylvanAttackFx.warm(root: BasePart)
	local part = pool.loose("Petal")
	part.Size = Vector3.one * 0.5
	part.CFrame = root.CFrame
	task.delay(WARM_TIME, function()
		part:Destroy()
	end)
end

return table.freeze(SylvanAttackFx)
