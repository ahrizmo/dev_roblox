--!strict
-- KrakenAttackFx : les cinq attaques longues du Chrono-Kraken (AttackConfig.COMBOS), d'après les planches du porteur. Local et
-- décoratif : cible, instant des dégâts et choix de l'attaque viennent du serveur (BattleShot).
-- - TimeStop : rayon à travers les rouages, la cible est figée dans une bulle dont les aiguilles filent, puis tout éclate.
-- - Gates : trois cadrans-portails s'ouvrent autour de lui (gauche, droite, dessus), chacun tire un rayon au ruban denté.
-- - Midnight : un cadran géant au sol, colonne du ciel, dôme, puis les douze coups explosent.
-- - Pendulum : un balancier géant traverse la cible, un coup à chaque passage.
-- - Tentacles : des tentacules sortent du sol autour de la cible et s'abattent, un, puis deux, puis quatre.
-- Chaque coup dessine sa part et déborde un peu sur le suivant ; une attaque interrompue s'éteint seule.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CameraShake = require(script.Parent.CameraShake)
local KrakenFxData = require(ReplicatedStorage.Shared.Config.KrakenFxData)
local NexusAttackFx = require(script.Parent.NexusAttackFx)
local PiecePool = require(script.Parent.PiecePool)
local QualityManager = require(script.Parent.QualityManager)
local SoundPlayer = require(script.Parent.SoundPlayer)

type Cast = NexusAttackFx.Cast

local TAU = 2 * math.pi
local FLAT = CFrame.Angles(math.pi / 2, 0, 0) -- anneau couché au sol
local ALONG = CFrame.Angles(0, math.pi / 2, 0) -- cylindre (axe X) dans l'axe de visée
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- cylindre debout
local WARM_TIME = 20 -- s
local OVERLAP = 0.14 -- s : un coup déborde sur le suivant, jamais de trou

-- Neon éclaircit beaucoup : teintes assombries d'avance
local PALE = Color3.fromRGB(196, 246, 240)
local CYAN = Color3.fromRGB(16, 176, 196)
local AQUA = Color3.fromRGB(8, 118, 142)
local GOLD = Color3.fromRGB(224, 140, 20)
local TEAL = Color3.fromRGB(24, 98, 88)
local DEEP = Color3.fromRGB(12, 46, 46)
local BRASS = Color3.fromRGB(190, 128, 44)

local NUMBERS = { "NumXII", "NumI", "NumIII", "NumV", "NumVII", "NumX" }

local pool = PiecePool.new("KrakenAttackFx", KrakenFxData, { full = 420, low = 170, minimal = 80 })
local draw, amount = pool.draw, pool.amount

-- L'importeur a tourné les maillages d'un demi-tour : cadran et chiffres se lisent depuis -Z, le dard pointe vers +Z.
local HALF_TURN = CFrame.Angles(0, math.pi, 0)
local TURNED: { [string]: boolean } = { Dial = true, Tip = true }
for _, kind in NUMBERS do
	TURNED[kind] = true
end

local function put(part: BasePart, kind: string, frame: CFrame, scale: number | Vector3, clear: number?)
	pool.put(part, kind, if TURNED[kind] then frame * HALF_TURN else frame, scale, clear)
end

local KrakenAttackFx = {}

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

-- Pleine taille, puis rétrécit jusqu'à disparaître
local function vanish(a: number, from: number): number
	return if a < from then 1 else math.max(0, 1 - ((a - from) / (1 - from)) ^ 2)
end

-- Avance par crans, comme une trotteuse : chaque cran part vite puis se cale
local function ticking(value: number): number
	local whole = math.floor(value)
	return whole + outBack(clamp01((value - whole) * 2.2))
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
	local up = if math.abs(direction.Unit.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	return CFrame.lookAlong(position, direction.Unit, up)
end

-- Repère dont l'arrière (+Z, face lisible des chiffres) regarde la caméra
local function toCamera(position: Vector3): CFrame
	local camera = Workspace.CurrentCamera
	local offset = if camera then position - camera.CFrame.Position else Vector3.zAxis
	return if offset.Magnitude > 0.1 then lookAlong(position, offset) else CFrame.new(position)
end

-- Repère en `from` tourné vers `to`, et distance
local function aim(from: Vector3, to: Vector3): (CFrame, number)
	local path = to - from
	if path.Magnitude < 1 then
		path = Vector3.zAxis
	end
	return lookAlong(from, path), path.Magnitude
end

-- Centre du cadran. `core` = maillage de la tête : contrairement aux aiguilles, il ne tourne pas sur lui-même
local function dial(core: BasePart): CFrame
	return core.CFrame * CFrame.new(0, -0.03 * core.Size.Y, -0.48 * core.Size.Z)
end

-- `action` au moment des dégâts, sur la dernière position de la cible
local function onHit(cast: Cast, action: () -> ())
	task.delay(math.max(0, cast.hit), action)
end

-- ---------------------------------------------------------------- Briques communes

local function light(at: () -> Vector3, color: Color3, range: number, brightness: number, life: number, delay: number)
	if not isFull() then
		return
	end
	draw("Light", {}, life, delay, function(part, a)
		local point = part:FindFirstChildOfClass("PointLight") :: PointLight
		point.Enabled = true
		point.Color = color
		point.Range = range
		point.Brightness = brightness * (1 - a) ^ 1.5
		part.Size = Vector3.one * 0.05
		part.CFrame = CFrame.new(at())
		part.Transparency = 1
	end)
end

-- Étoile face à la caméra, qui éclate puis se referme
local function star(at: () -> Vector3, size: number, color: Color3, life: number, delay: number)
	local spin = random(-0.3, 0.3)
	draw("Star", { color = color }, life, delay, function(part, a)
		local s = size * (if a < 0.3 then outBack(a / 0.3) else vanish(a, 0.3))
		put(part, "Star", toCamera(at()) * CFrame.Angles(0, 0, spin), Vector3.new(s, s, 0.5 * s))
		part.Color = PALE:Lerp(color, clamp01(a * 1.6))
	end)
end

-- Onde : cercle fin qui s'ouvre
local function wave(frame: CFrame, from: number, to: number, color: Color3, life: number, delay: number)
	draw("Halo", { color = color }, life, delay, function(part, a)
		local r = from + (to - from) * outCubic(a)
		put(part, "Halo", frame, Vector3.new(r, r, 6 * (1 - a) + 0.5), 0.1 + 0.9 * a * a)
		part.Color = PALE:Lerp(color, clamp01(a * 3))
	end)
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
			y = math.max(0, rise * 0.4 * after - 35 * after * after)
		end
		local slide = math.min(t, landing + (t - landing) * 0.4)
		return Vector3.new(center.X, floor + y, center.Z) + flat * slide
	end
end

-- Cristaux, cubes sarcelle et petits rouages projetés
local function debris(center: Vector3, floor: number, count: number, out: number, size: number, delay: number)
	for i = 1, amount(count) do
		local kind = if i % 4 == 0 then "Gear" elseif i % 2 == 0 then "Block" else "Shard"
		local flat = flatAt(i / count * TAU + random(-0.4, 0.4)) * out * random(0.6, 1.4)
		local at = tossed(center, floor + size * 0.3, flat, random(13, 27))
		local spin, s = anywhere() * 10, size * random(0.6, 1.2)
		local gold = i % 6 == 0
		draw(
			kind,
			{ color = if gold then BRASS elseif i % 3 == 0 then DEEP else TEAL, dark = true },
			random(0.55, 0.9),
			delay,
			function(part, a, t)
				local turn = math.min(t, 0.6)
				put(
					part,
					kind,
					CFrame.new(at(t)) * CFrame.Angles(spin.X * turn, spin.Y * turn, spin.Z * turn),
					s * (if kind == "Block" then 1.1 else 0.75) * vanish(a, 0.62)
				)
			end
		)
	end
end

-- Étincelles : traits qui filent et raccourcissent
local function streaks(center: Vector3, count: number, reach: number, delay: number)
	for i = 1, amount(count) do
		local direction, far = anywhere(), reach * random(0.7, 1.3)
		local color = if i % 3 == 0 then GOLD else CYAN
		draw("Block", { color = color }, random(0.22, 0.4), delay, function(part, a)
			local thick = 0.2 * (1 - a) + 0.03
			put(
				part,
				"Block",
				lookAlong(center + direction * far * outCubic(a), direction),
				Vector3.new(thick, thick, far * 0.4 * (1 - a) + 0.05)
			)
		end)
	end
end

-- Chiffres romains qui jaillissent, face au joueur, puis retombent en rapetissant
local function numerals(center: Vector3, count: number, reach: number, size: number, delay: number)
	local total = amount(count)
	local turn = random(0, TAU)
	for i = 1, total do
		local kind = NUMBERS[(i - 1) % #NUMBERS + 1]
		local angle = turn + i / total * TAU
		local lean, s = random(-0.5, 0.5), size * random(0.8, 1.15)
		local far = reach * random(0.8, 1.2)
		draw(kind, {}, random(0.6, 0.85), delay, function(part, a)
			local view = toCamera(center)
			local go = outCubic(a)
			local place = view
				* CFrame.new(math.cos(angle) * far * go, math.sin(angle) * far * go - 2.5 * a * a, far * 0.3 * go)
			put(part, kind, place * CFrame.Angles(0, 0, lean * a * 2), s * outBack(clamp01(a * 5)) * vanish(a, 0.55))
		end)
	end
end

-- Éclatement : éclair blanc, fleur de cristal qui se rétracte, rouage qui tournoie, onde, débris
local function blast(center: Vector3, floor: number, radius: number, facing: Vector3)
	local fixed = function()
		return center
	end
	draw("Ball", { color = PALE }, 0.15, 0, function(part, a)
		put(part, "Ball", CFrame.new(center), radius * (0.7 + 0.9 * a) * vanish(a, 0.5), 0.1)
	end)
	star(fixed, radius * 1.8, CYAN, 0.32, 0)
	local turn = CFrame.Angles(random(0, TAU), random(0, TAU), 0)
	draw("Burst", {}, 0.55, 0, function(part, a)
		put(part, "Burst", CFrame.new(center) * turn, radius * outBack(clamp01(a / 0.25)) * vanish(a, 0.45))
	end)
	local front = lookAlong(center, facing)
	draw("Gear", {}, 0.5, 0, function(part, a)
		local r = radius * (0.5 + 0.75 * outCubic(a)) * vanish(a, 0.55)
		put(part, "Gear", front * CFrame.Angles(0, 0, 7 * outCubic(a)), Vector3.new(r, r, r * 0.8))
	end)
	wave(front, radius * 0.4, radius * 1.7, CYAN, 0.36, 0.02)
	debris(center, floor, radius * 2.6, radius * 2.2, 0.35 + radius * 0.12, 0)
	streaks(center, 5 + radius * 2, radius * 2, 0)
	light(fixed, CYAN, 10 + radius * 3, 3, 0.4, 0)
	SoundPlayer.play("KrakenShatter", center)
end

-- Rayon entre deux points mobiles : cœur pâle, gaine, lueur
local function beam(
	from: () -> Vector3,
	to: () -> Vector3,
	wide: number,
	life: number,
	delay: number,
	grow: number -- s avant d'atteindre la cible
)
	local layers: { { any } } = { { 0.5, PALE, 0 }, { 1, CYAN, 0.45 }, { 1.6, AQUA, 0.75 } }
	for i, layer in layers do
		if i < 3 or isFull() then
			draw("Rod", { color = layer[2] :: Color3 }, life, delay, function(part, a, t)
				local frame, distance = aim(from(), to())
				local reach = distance * clamp01(t / math.max(0.03, grow))
				local w = wide * (layer[1] :: number) * vanish(a, 0.75) * (1 + 0.12 * math.sin(os.clock() * 40 + i))
				put(
					part,
					"Rod",
					frame * CFrame.new(0, 0, -reach / 2) * ALONG,
					Vector3.new(reach, w, w),
					layer[3] :: number
				)
			end)
		end
	end
end

-- Cadran dont les aiguilles tournent. frame() : repère du cadran ; hours() : heure affichée ; radius(a, t)
local function clock(
	frame: () -> CFrame,
	radius: (number, number) -> number,
	hours: (number) -> number,
	life: number,
	delay: number
)
	draw("Dial", {}, life, delay, function(part, a, t)
		local r = radius(a, t)
		put(part, "Dial", frame(), Vector3.new(r, r, math.min(r, 4)))
	end)
	for i = 1, 2 do
		draw("Hand", {}, life, delay, function(part, a, t)
			local r = radius(a, t) * (if i == 1 then 0.9 else 0.6)
			local turn = hours(t) * TAU * (if i == 1 then 1 else 1 / 12)
			put(
				part,
				"Hand",
				frame() * CFrame.new(0, 0, 0.05 * i * r) * CFrame.Angles(0, 0, -turn),
				Vector3.new(r * (if i == 1 then 1 else 1.4), r, math.min(r, 4))
			)
		end)
	end
end

-- Énergie et petits rouages aspirés par le cadran avant de tirer
local function charge(cast: Cast, life: number, power: number)
	local at = function()
		return dial(cast.core).Position + cast.core.CFrame.LookVector * 0.6
	end
	for i = 1, amount(9) do
		local direction, far = anywhere(), random(3.5, 6) * power
		local kind = if i % 3 == 0 then "Gear" elseif i % 3 == 1 then "Shard" else "Block"
		draw(kind, { color = CYAN }, life * random(0.7, 1), 0, function(part, a)
			local position = at() + CFrame.Angles(0, 0, a * 3) * (direction * far * (1 - a * a))
			local s = math.sin(math.pi * math.min(1, a * 1.1)) * power * 0.5
			put(part, kind, CFrame.new(position) * CFrame.Angles(a * 6, i, a * 4), s)
		end)
	end
	draw("Halo", { color = CYAN }, life, 0, function(part, a)
		local r = (4 * (1 - a) ^ 1.4 + 0.3) * power
		put(part, "Halo", dial(cast.core) * CFrame.new(0, 0, -0.4), Vector3.new(r, r, 3), 0.75 - 0.6 * a)
	end)
	star(at, 2 * power, CYAN, life * 1.15, life * 0.3)
	SoundPlayer.play("KrakenWind", cast.core)
end

-- Anneau au sol qui s'arrête sur le bord exact de la zone touchée
local function areaRing(cast: Cast)
	if cast.area <= 0 then
		return
	end
	onHit(cast, function()
		local frame = CFrame.new(cast.ground + Vector3.new(0, 0.3, 0)) * FLAT
		draw("Halo", { color = GOLD }, 0.5, 0, function(part, a)
			local r = cast.area * outCubic(math.min(1, a * 1.8))
			put(part, "Halo", frame, Vector3.new(r, r, 4), clamp01((a - 0.55) / 0.45))
		end)
	end)
end

-- ---------------------------------------------------------------- 1. TimeStop

local BUBBLE = 3.4 -- rayon de la bulle (studs)

-- Bulle où le temps s'arrête ; tension(t) 0..1 : elle se resserre et se fissure
local function bubble(cast: Cast, life: number, delay: number, hours: (number) -> number, tension: (number) -> number)
	local function radius(t: number): number
		return BUBBLE * outBack(clamp01(t / 0.16)) * (1 - 0.18 * tension(t))
	end
	draw("Ball", { color = AQUA }, life, delay, function(part, _a, t)
		put(part, "Ball", CFrame.new(cast.to), 2 * radius(t), 0.72 - 0.2 * tension(t))
	end)
	draw("Cracks", { color = CYAN }, life, delay, function(part, _a, t)
		local k = tension(t)
		put(part, "Cracks", CFrame.new(cast.to) * CFrame.Angles(0.4, 0.8, 0), radius(t) * 1.02, 1 - k)
		part.Color = CYAN:Lerp(PALE, k)
	end)
	clock(function()
		return toCamera(cast.to) * CFrame.new(0, 0, radius(1) * 0.75)
	end, function(_a, t)
		return radius(t) * 0.92
	end, hours, life, delay)
	for i = 1, 2 do
		draw("Toothed", {}, life, delay, function(part, _a, t)
			local r = radius(t) * (1.12 + 0.16 * i)
			local lean = CFrame.Angles(1.2 - 0.5 * i, 0.7 * i, 0)
			put(
				part,
				"Toothed",
				CFrame.new(cast.to) * lean * CFrame.Angles(0, 0, os.clock() * (3 * i - 4.5)),
				Vector3.new(r, r, r)
			)
		end)
	end
end

local function stopFreeze(cast: Cast)
	local fire = cast.hit * 0.55
	charge(cast, fire, 1)
	local rings = { { "Dial", 0.16, 2.2, 1.4 }, { "Gear", 0.4, 1.7, -5 }, { "Toothed", 0.62, 2.3, 3.5 } }
	for i, ring in rings do -- rouages alignés sur le trajet du rayon
		local kind = ring[1] :: string
		draw(kind, {}, cast.length, 0.03 * i, function(part, a, t)
			local frame, distance = aim(dial(cast.core).Position, cast.to)
			local r = (ring[3] :: number) * outBack(clamp01(t / 0.18)) * vanish(a, 0.7)
			put(
				part,
				kind,
				frame
					* CFrame.new(0, 0, -distance * (ring[2] :: number))
					* CFrame.Angles(0, 0, os.clock() * (ring[4] :: number)),
				Vector3.new(r, r, r * 0.9)
			)
		end)
	end
	beam(function()
		return dial(cast.core).Position
	end, function()
		return cast.to
	end, 0.9, cast.hit - fire + 0.2, fire, cast.hit - fire)
	task.delay(fire, function()
		SoundPlayer.play("KrakenBeam", cast.core)
	end)
	bubble(cast, cast.length - cast.hit + OVERLAP, cast.hit, function(t)
		return 3 + 0.5 * outCubic(clamp01(t * 3)) -- les aiguilles ralentissent et se figent
	end, function()
		return 0
	end)
	onHit(cast, function()
		star(function()
			return cast.to
		end, 4.5, CYAN, 0.35, 0)
		wave(toCamera(cast.to), 1, 6, CYAN, 0.4, 0)
		streaks(cast.to, 9, 5, 0)
		SoundPlayer.play("KrakenGate", cast.to)
	end)
end

local function stopShatter(cast: Cast)
	local hit = cast.hit
	local function rush(t: number): number
		return clamp01(t / hit) ^ 2
	end
	bubble(cast, hit, -0.16, function(t) -- déjà ouverte
		return 3.5 + 8.5 * rush(t - 0.16) -- elles s'emballent jusqu'à midi
	end, function(t)
		return rush(t - 0.16)
	end)
	for i = 1, 4 do
		task.delay(hit * (1 - 0.8 ^ (i - 1) * 0.9), function()
			SoundPlayer.play("KrakenTick", cast.to)
		end)
	end
	onHit(cast, function()
		local ground = cast.ground
		blast(cast.to, ground.Y, 4.6, dial(cast.core).Position - cast.to)
		numerals(cast.to, 10, 7, 0.85, 0.02)
		wave(CFrame.new(ground + Vector3.new(0, 0.4, 0)) * FLAT, 2, 10, CYAN, 0.5, 0)
		CameraShake.impulse(cast.to, 0.35, 45, 0.35)
		SoundPlayer.play("KrakenBell", cast.to)
	end)
end

-- ---------------------------------------------------------------- 2. Gates

local GATES = { Vector3.new(-6.2, 2.4, -1), Vector3.new(6.2, 2.4, -1), Vector3.new(0, 7.6, 0) }

local function gate(cast: Cast)
	local final = cast.beat == cast.beats
	local size = if final then 3.3 else 2.5
	local place = GATES[cast.beat] or GATES[3]
	local fire = cast.hit * 0.55
	local life = cast.length + OVERLAP
	local function at(): Vector3
		return (cast.core.CFrame * CFrame.new(place)).Position
	end
	local function open(a: number, t: number): number
		local kick = 0.18 * math.max(0, 1 - math.abs(t - fire - 0.04) / 0.1)
		return size * (outBack(clamp01(t / (fire * 0.8))) + kick) * vanish(a, 0.75)
	end
	local function facing(): CFrame
		return (aim(at(), cast.to))
	end
	clock(facing, open, function(t)
		return 1 + 5 * outCubic(clamp01(t / fire)) + t
	end, life, 0)
	draw("Toothed", {}, life, 0, function(part, a, t)
		local r = open(a, t) * 1.24
		put(part, "Toothed", facing() * CFrame.new(0, 0, 0.35) * CFrame.Angles(0, 0, t * 5), Vector3.new(r, r, r))
	end)
	draw("Ball", { color = CYAN }, life, 0, function(part, a, t) -- passage lumineux, aplati dans le cadran
		local r = open(a, t) * 1.05
		put(part, "Ball", facing(), Vector3.new(r, r, 0.25), 0.35)
	end)
	for i = 1, amount(6) do -- cristaux en couronne
		draw("Shard", {}, life, 0, function(part, a, t)
			local angle = i / amount(6) * TAU - t * 1.6
			local r = open(a, t)
			put(
				part,
				"Shard",
				facing() * CFrame.Angles(0, 0, angle) * CFrame.new(r * 1.45, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0),
				0.24 * r
			)
		end)
	end
	SoundPlayer.play("KrakenGate", cast.core)

	local hold = cast.length * 0.92 - fire
	beam(at, function()
		return cast.to
	end, if final then 1.5 else 1.05, hold, fire, cast.hit - fire)
	-- Ruban d'or cranté et filet de lumière qui avancent en vissant
	local tiles = if isFull() then 9 else 5
	local wide = if final then 1.5 else 1.1
	for i = 1, tiles do
		for _, kind in { "Ribbon", "Energy" } do
			draw(kind, { color = CYAN }, hold, fire, function(part, a, t)
				local frame, distance = aim(at(), cast.to)
				local long = distance / tiles
				local reach = clamp01(t / math.max(0.03, cast.hit - fire))
				local shown = clamp01(reach * tiles - (i - 1))
				local r = wide * outBack(shown) * vanish(a, 0.7)
				put(
					part,
					kind,
					frame
						* CFrame.new(0, 0, -(i - 0.5) * long)
						* CFrame.Angles(0, 0, os.clock() * (if kind == "Ribbon" then 9 else 13)),
					Vector3.new(r, r, long / 2)
				)
			end)
		end
	end
	for i = 1, amount(7) do -- chiffres et rouages emportés par le rayon
		local kind = if i % 3 == 0 then "Gear" else NUMBERS[i % #NUMBERS + 1]
		local angle, lag = i * 2.4, i / 8
		draw(kind, {}, hold * 0.8, fire + lag * hold * 0.3, function(part, a, t)
			local frame, distance = aim(at(), cast.to)
			local turn = angle + t * 4
			local r = wide * 1.7
			put(
				part,
				kind,
				toCamera((frame * CFrame.new(math.cos(turn) * r, math.sin(turn) * r, -distance * a)).Position),
				0.45 * math.sin(math.pi * a)
			)
		end)
	end
	task.delay(fire, function()
		SoundPlayer.play("KrakenBeam", cast.core)
	end)
	onHit(cast, function()
		blast(cast.to, cast.ground.Y, if final then 4.4 else 2.6, at() - cast.to)
		numerals(cast.to, if final then 9 else 4, if final then 6.5 else 4.5, if final then 0.8 else 0.55, 0)
		if final then
			CameraShake.impulse(cast.to, 0.32, 45, 0.35)
			SoundPlayer.play("KrakenBlast", cast.to)
		end
	end)
end

-- ---------------------------------------------------------------- 3. Midnight

local FACE = 6.4 -- rayon du cadran au sol

-- Cadran couché sous la cible, lisible par la caméra
local function floorClock(cast: Cast, life: number, opens: boolean, hours: (number) -> number)
	clock(function()
		local camera = Workspace.CurrentCamera
		local look = if camera then camera.CFrame.LookVector * Vector3.new(1, 0, 1) else Vector3.zAxis
		if look.Magnitude < 0.05 then
			look = Vector3.zAxis
		end
		-- +Z de la pièce vers le ciel, XII au loin
		return CFrame.fromMatrix(cast.ground + Vector3.new(0, 0.25, 0), look.Unit:Cross(Vector3.yAxis), look.Unit)
	end, function(_a, t)
		return FACE * (if opens then outBack(clamp01(t / 0.2)) else 1)
	end, hours, life, 0)
end

local function midnightColumn(cast: Cast)
	local hit = cast.hit
	floorClock(cast, cast.length + OVERLAP, true, function(t)
		return 9 + ticking(clamp01(t / hit))
	end)
	for i, layer in { { 0.7, PALE, 0 }, { 1.5, CYAN, 0.45 }, { 2.6, AQUA, 0.78 } } :: { { any } } do
		draw("Rod", { color = layer[2] :: Color3 }, cast.length * 0.95 - hit * 0.45, hit * 0.45, function(part, a, t)
			local fall = clamp01(t / (hit * 0.55)) ^ 2
			local tall = 42 * fall
			local w = (layer[1] :: number) * vanish(a, 0.7) * (1 + 0.1 * math.sin(os.clock() * 36 + i))
			put(
				part,
				"Rod",
				CFrame.new(cast.ground + Vector3.new(0, 42 - tall / 2, 0)) * UPRIGHT,
				Vector3.new(tall, w, w),
				layer[3] :: number
			)
		end)
	end
	for i = 1, 3 do -- rouages qui descendent la colonne
		local kind = if i == 2 then "Toothed" else "Gear"
		draw(kind, {}, cast.length, 0.04 * i, function(part, a, t)
			local high = 3.5 * i + 12 * (1 - outCubic(clamp01(t / hit)))
			local r = (2.9 - 0.45 * i) * outBack(clamp01(t / 0.2)) * vanish(a, 0.8)
			put(
				part,
				kind,
				CFrame.new(cast.ground + Vector3.new(0, high, 0))
					* FLAT
					* CFrame.Angles(0, 0, t * (if i == 2 then -6 else 6)),
				Vector3.new(r, r, r)
			)
		end)
	end
	SoundPlayer.play("KrakenWind", cast.ground)
	onHit(cast, function()
		local ground = cast.ground
		draw("Cluster", {}, 0.7, 0, function(part, a, t)
			local grow = outBack(clamp01(t / 0.16)) * vanish(a, 0.65)
			put(part, "Cluster", CFrame.new(ground + Vector3.new(0, 1.3 * grow, 0)), Vector3.new(2.4, 2.4 * grow, 2.4))
		end)
		star(function()
			return ground + Vector3.new(0, 1.5, 0)
		end, 5, CYAN, 0.4, 0)
		wave(CFrame.new(ground + Vector3.new(0, 0.4, 0)) * FLAT, 1, FACE * 1.15, CYAN, 0.45, 0)
		streaks(ground + Vector3.new(0, 1, 0), 10, 5, 0)
		light(function()
			return ground + Vector3.new(0, 3, 0)
		end, CYAN, 18, 3, 0.5, 0)
		SoundPlayer.play("KrakenBeam", ground)
	end)
end

local function midnightDome(cast: Cast)
	local hit = cast.hit
	floorClock(cast, cast.length + OVERLAP, false, function(t)
		return 10 + ticking(clamp01(t / hit))
	end)
	local function radius(t: number): number
		return 4.7 * outBack(clamp01(t / hit)) + 0.1 * math.sin(t * 40)
	end
	local life = cast.length + OVERLAP
	draw("Ball", { color = AQUA }, life, 0, function(part, _a, t)
		put(part, "Ball", CFrame.new(cast.ground), 2 * radius(t), 0.6)
	end)
	draw("DomeCracks", { color = CYAN }, life, 0, function(part, _a, t)
		local r = radius(t)
		put(part, "DomeCracks", CFrame.new(cast.ground + Vector3.new(0, 0.5 * r, 0)) * CFrame.Angles(0, t, 0), r)
		part.Color = CYAN:Lerp(PALE, 0.5 + 0.5 * math.sin(t * 22))
	end)
	for i = 1, 2 do -- anneaux crantés penchés autour du dôme
		draw("Toothed", {}, life, 0, function(part, _a, t)
			local r = radius(t) * (1.2 + 0.12 * i)
			put(
				part,
				"Toothed",
				CFrame.new(cast.ground + Vector3.new(0, 1.7, 0))
					* CFrame.Angles(0.32 * (i * 2 - 3), os.clock() * 0.8, 0)
					* FLAT
					* CFrame.Angles(0, 0, os.clock() * (i * 4 - 6)),
				Vector3.new(r, r, r)
			)
		end)
	end
	onHit(cast, function()
		local ground = cast.ground
		wave(CFrame.new(ground + Vector3.new(0, 0.4, 0)) * FLAT, 4, 9, GOLD, 0.45, 0)
		debris(ground + Vector3.new(0, 1, 0), ground.Y, 9, 8, 0.7, 0)
		SoundPlayer.play("KrakenDome", ground)
		SoundPlayer.play("KrakenTick", ground)
	end)
end

local function midnightStrike(cast: Cast)
	local hit = cast.hit
	floorClock(cast, hit, false, function(t)
		return 11 + clamp01(t / hit) ^ 3 -- minuit
	end)
	draw("Dome", {}, hit, 0, function(part, _a, t)
		local k = clamp01(t / hit)
		local r = 4.7 * (1 - 0.3 * k * k) * (1 + 0.03 * math.sin(t * 70))
		put(part, "Dome", CFrame.new(cast.ground + Vector3.new(0, 0.5 * r, 0)), r)
	end)
	draw("DomeCracks", { color = PALE }, hit, 0, function(part, _a, t)
		local r = 4.75 * (1 - 0.3 * clamp01(t / hit) ^ 2)
		put(part, "DomeCracks", CFrame.new(cast.ground + Vector3.new(0, 0.5 * r, 0)), r)
	end)
	onHit(cast, function()
		local ground = cast.ground
		local center = ground + Vector3.new(0, 1.8, 0)
		blast(center, ground.Y, 5.6, Vector3.yAxis)
		draw("Cluster", {}, 0.85, 0, function(part, a, t)
			local grow = outBack(clamp01(t / 0.15)) * vanish(a, 0.6)
			put(part, "Cluster", CFrame.new(ground + Vector3.new(0, 2.4 * grow, 0)), Vector3.new(4.6, 4.2 * grow, 4.6))
		end)
		for i = 1, amount(12) do -- chaque chiffre part de sa place sur le cadran
			local kind = NUMBERS[(i - 1) % #NUMBERS + 1]
			local direction = flatAt(i / amount(12) * TAU)
			local at = tossed(ground + Vector3.new(0, 0.6, 0), ground.Y + 0.8, direction * random(5, 9), random(20, 28))
			draw(kind, {}, 1, 0.02, function(part, a, t)
				put(part, kind, toCamera(at(t) + direction * FACE * 0.7), 0.95 * vanish(a, 0.6))
			end)
		end
		for i = 1, 4 do -- l'anneau cranté se brise, ses morceaux s'écartent et s'éteignent
			local angle = i / 4 * TAU
			draw("Broken", {}, 0.95, 0, function(part, a)
				local r = 5.6 + 2.4 * outCubic(a)
				local spread = flatAt(angle + 0.8) * 1.5 * outCubic(a)
				put(
					part,
					"Broken",
					CFrame.new(ground + spread + Vector3.new(0, 1 + 1.6 * math.sin(math.pi * a), 0))
						* CFrame.Angles(0.3 * a, 0, 0.3 * a * (i % 2 * 2 - 1))
						* FLAT
						* CFrame.Angles(0, 0, angle + a * 0.7),
					Vector3.new(r, r, r * vanish(a, 0.6)),
					clamp01((a - 0.7) / 0.3)
				)
			end)
		end
		for i = 1, 3 do -- rides au sol
			wave(
				CFrame.new(ground + Vector3.new(0, 0.3 + 0.05 * i, 0)) * FLAT,
				2,
				6 + 2.4 * i,
				if i == 2 then GOLD else CYAN,
				0.6,
				0.09 * i
			)
		end
		CameraShake.impulse(center, 0.45, 50, 0.45)
		SoundPlayer.play("KrakenBell", center)
		SoundPlayer.play("KrakenBlast", center)
	end)
end

-- ---------------------------------------------------------------- 4. Pendulum

local ROD = 13 -- longueur du balancier
local SWING = 1.05 -- demi-angle (rad)

local function pendulum(cast: Cast)
	local first, final = cast.beat == 1, cast.beat == cast.beats
	local side = if cast.beat % 2 == 1 then 1 else -1
	local length, hit = cast.length, cast.hit
	local life = if final then length * 0.98 else length
	-- Toujours vertical au moment des dégâts, à l'arrêt au changement de coup
	local function swing(t: number): number
		local u = if t < hit then 0.5 * t / hit else 0.5 + 0.5 * (t - hit) / math.max(0.05, length - hit)
		return -side * SWING * math.cos(math.pi * clamp01(u))
	end
	local function hang(t: number): CFrame -- repère du pivot, tourné ; le balancier pend vers -Y
		local flat = (cast.to - dial(cast.core).Position) * Vector3.new(1, 0, 1)
		local forward = if flat.Magnitude > 0.5 then flat.Unit else Vector3.zAxis
		return CFrame.lookAlong(cast.to + Vector3.new(0, ROD - 0.6, 0), forward) * CFrame.Angles(0, 0, swing(t))
	end
	local function scale(a: number, t: number): number
		return (if first then outBack(clamp01(t / (hit * 0.5))) else 1) * (if final then vanish(a, 0.72) else 1)
	end
	draw("Pendulum", {}, life, 0, function(part, a, t)
		put(part, "Pendulum", hang(t) * CFrame.new(0, -ROD, 0), 2.5 * scale(a, t))
	end)
	draw("Block", { color = BRASS, dark = true }, life, 0, function(part, a, t)
		local s = scale(a, t)
		put(part, "Block", hang(t) * CFrame.new(0, -ROD / 2 + 1, 0), Vector3.new(0.3 * s, (ROD - 2.6) * s, 0.3 * s))
	end)
	draw("Block", { color = CYAN }, life, 0, function(part, a, t) -- âme lumineuse de la tige
		local s = scale(a, t)
		put(part, "Block", hang(t) * CFrame.new(0, -ROD / 2 + 1, 0), Vector3.new(0.12 * s, (ROD - 3) * s, 0.42 * s))
	end)
	clock(function()
		return hang(hit) * CFrame.new(0, 0, 0.5) -- cadran du pivot, immobile
	end, function(a, t)
		return 2.2 * scale(a, t)
	end, function(t)
		return cast.beat + ticking(clamp01(t / hit))
	end, life, 0)
	draw("Gear", {}, life, 0, function(part, a, t)
		local r = 1.5 * scale(a, t)
		put(part, "Gear", hang(hit) * CFrame.Angles(0, 0, swing(t) * 4), Vector3.new(r, r, r * 1.4))
	end)
	-- Sillage : croissant de lumière qui suit la masse
	local count = amount(15)
	for i = 1, count do
		local at = hit * 0.35 + (length - hit * 0.35) * 0.72 * i / count
		draw("Block", { color = if i % 4 == 0 then GOLD else CYAN }, 0.26, at, function(part, a)
			local speed = math.sin(math.pi * clamp01(0.5 * at / hit))
			put(
				part,
				"Block",
				hang(at) * CFrame.new(0, -ROD - 0.4, 0),
				Vector3.new(1.5, 2.6 * speed * (1 - a), 0.3 * (1 - a) + 0.03),
				0.25 + 0.75 * a
			)
		end)
	end
	task.delay(hit * 0.55, function()
		SoundPlayer.play("KrakenSwing", cast.to)
	end)
	onHit(cast, function()
		blast(cast.to, cast.ground.Y, if final then 4.2 else 2.5, dial(cast.core).Position - cast.to)
		numerals(cast.to, if final then 8 else 3, if final then 6 else 4, 0.6, 0)
		wave(CFrame.new(cast.ground + Vector3.new(0, 0.4, 0)) * FLAT, 1, if final then 9 else 5, CYAN, 0.4, 0)
		SoundPlayer.play("KrakenTick", cast.to)
		CameraShake.impulse(cast.to, if final then 0.35 else 0.14, 40, 0.3)
		if final then
			SoundPlayer.play("KrakenBell", cast.to)
		end
	end)
end

-- ---------------------------------------------------------------- 5. Tentacles

-- Un tentacule : sort du sol en `angle`, se dresse, s'abat sur la cible au moment des dégâts, puis rentre
local function tentacle(cast: Cast, angle: number, far: number, tall: number, thick: number)
	local hit = cast.hit
	local life = cast.length + OVERLAP
	local out = flatAt(angle)
	local base = cast.ground + out * far -- fixe : la cible avance, lui se tend vers elle
	local rise = hit * 0.62
	local count = if isFull() then 10 else 6
	local reach = far + tall * 0.6
	local function tipAt(t: number): Vector3
		local up = outBack(clamp01(t / rise))
		local high = base + Vector3.new(0, tall * 1.15 * up, 0) + out * 2.2 * up
		local strike = clamp01((t - rise) / (hit - rise)) ^ 2.4
		return high:Lerp(cast.to, strike)
	end
	local function bend(t: number): Vector3
		local up = outBack(clamp01(t / rise))
		return base + Vector3.new(0, tall * 0.95 * up, 0) - out * 0.8 * up
	end
	local function point(s: number, t: number): Vector3
		local mid, tip = bend(t), tipAt(t)
		local curve = base:Lerp(mid, s):Lerp(mid:Lerp(tip, s), s)
		local sink = clamp01((t - hit - 0.12) / math.max(0.05, life - hit - 0.12))
		local side = out:Cross(Vector3.yAxis) * math.sin(t * 9 + s * 5) * 0.5 * s * (1 - clamp01(t / hit))
		return curve + side - Vector3.new(0, tall * 1.3 * sink * sink, 0)
	end
	local hint = (out + Vector3.yAxis).Unit
	for i = 1, count + 1 do
		local kind = if i > count then "Tip" else "Segment"
		draw(kind, {}, life, 0, function(part, _a, t)
			local s0, s1 = (i - 1) / (count + 1), i / (count + 1)
			local p, q = point(s0, t), point(s1, t)
			local path = q - p
			if path.Magnitude < 0.05 or math.abs(path.Unit:Dot(hint)) > 0.995 then
				part.Transparency = 1
				return
			end
			local w = thick * (1 - 0.6 * s0) * clamp01(t / 0.1)
			local long = path.Magnitude * (if kind == "Tip" then 0.8 else 1.06)
			put(part, kind, CFrame.lookAlong((p + q) / 2, path.Unit, hint), Vector3.new(w, w, long))
		end)
	end
	-- Brèche : petit cadran au sol et gerbe
	local floor = CFrame.new(base + Vector3.new(0, 0.2, 0)) * CFrame.Angles(-math.pi / 2, 0, 0)
	draw("Toothed", {}, life, 0, function(part, a, t)
		local r = thick * 1.7 * outBack(clamp01(t / 0.14)) * vanish(a, 0.7)
		put(part, "Toothed", floor * CFrame.Angles(0, 0, t * 4), Vector3.new(r, r, r))
	end)
	draw("Ball", { color = CYAN }, life, 0, function(part, a, t)
		local r = thick * 2.6 * clamp01(t / 0.12) * vanish(a, 0.7)
		put(part, "Ball", CFrame.new(base), Vector3.new(r, 0.3, r), 0.25)
	end)
	debris(base + Vector3.new(0, 0.5, 0), base.Y, 5, math.min(6, reach * 0.4), 0.55, 0.03)
end

local function tentacles(cast: Cast)
	local toKraken = dial(cast.core).Position - cast.to
	local facing = math.atan2(toKraken.Z, toKraken.X)
	if cast.beat == 1 then
		tentacle(cast, facing + 1.9, 5.2, 9, 1.7)
	elseif cast.beat == 2 then
		tentacle(cast, facing - 1.9, 5.2, 9, 1.7)
		tentacle(cast, facing - 0.9, 5.8, 8, 1.5)
	else
		for i = 1, 4 do
			tentacle(cast, facing + (i - 0.5) / 4 * TAU, 6.2, 10.5, 1.9)
		end
		draw("Dial", {}, cast.length, 0, function(part, a, t)
			local r = FACE * outBack(clamp01(t / 0.2)) * vanish(a, 0.75)
			put(
				part,
				"Dial",
				CFrame.new(cast.ground + Vector3.new(0, 0.25, 0))
					* CFrame.Angles(-math.pi / 2, 0, 0)
					* CFrame.Angles(0, 0, t * 2),
				Vector3.new(r, r, 3)
			)
		end)
	end
	SoundPlayer.play("KrakenBurst", cast.ground)
	onHit(cast, function()
		local final = cast.beat == cast.beats
		local ground = cast.ground
		blast(cast.to, ground.Y, if final then 4.8 else 2.6, Vector3.yAxis)
		wave(CFrame.new(ground + Vector3.new(0, 0.4, 0)) * FLAT, 1.5, if final then 11 else 6.5, CYAN, 0.45, 0)
		if final then
			numerals(cast.to, 8, 6.5, 0.75, 0)
			SoundPlayer.play("KrakenBlast", cast.to)
		end
		SoundPlayer.play("KrakenSlam", cast.to)
		CameraShake.impulse(cast.to, if final then 0.45 else 0.2, 45, 0.35)
	end)
end

-- ---------------------------------------------------------------- Entrée

local BEATS: { [string]: { (Cast) -> () } } = {
	TimeStop = { stopFreeze, stopShatter },
	Gates = { gate, gate, gate },
	Midnight = { midnightColumn, midnightDome, midnightStrike },
	Pendulum = { pendulum, pendulum, pendulum, pendulum },
	Tentacles = { tentacles, tentacles, tentacles },
}

function KrakenAttackFx.play(cast: Cast)
	local beats = BEATS[cast.combo]
	local beat = if beats then beats[cast.beat] else nil
	if beat == nil then
		return
	end
	table.insert(casts, cast)
	areaRing(cast)
	beat(cast)
end

-- Au repos (IdleMotion). Chime : le cadran sonne, des chiffres s'en échappent. Unwind : il se détend, des rouages filent.
function KrakenAttackFx.flourish(gesture: string, core: BasePart, floor: number)
	if QualityManager.getLevel() == "minimal" then
		return
	end
	local function at(): Vector3
		return dial(core).Position
	end
	star(at, 3, CYAN, 0.5, 0)
	light(at, CYAN, 10, 1, 0.7, 0)
	if gesture == "Chime" then
		wave(dial(core) * CFrame.new(0, 0, -0.4), 1, 3.6, CYAN, 0.6, 0)
		numerals(at(), 6, 3.6, 0.42, 0)
	else
		wave(CFrame.new(core.Position.X, floor + 0.3, core.Position.Z) * FLAT, 1.5, 6, GOLD, 0.6, 0)
		debris(at(), floor, 8, 5, 0.4, 0)
	end
end

-- Éclat de temps qui se détache d'un tentacule et monte en s'éteignant
function KrakenAttackFx.ember(limb: BasePart)
	if not isFull() then
		return
	end
	local size = limb.Size
	local from = limb.CFrame
		* Vector3.new(random(-0.4, 0.4) * size.X, random(-0.3, 0.3) * size.Y, random(-0.3, 0.3) * size.Z)
	local drift, edge = flatAt(random(0, TAU)) * random(0.2, 0.7), random(0.14, 0.3)
	local color = if math.random() < 0.3 then GOLD else CYAN
	draw("Block", { color = color }, random(1.3, 2.2), 0, function(part, a, t)
		put(
			part,
			"Block",
			CFrame.new(from + drift * t + Vector3.new(0, 1.3 * t, 0)) * CFrame.Angles(t * 2, t * 3, 0),
			edge * math.min(1, a * 8) * vanish(a, 0.35)
		)
	end)
end

-- À la pose du monstre : un petit cristal caché dans son corps. Roblox ne charge la texture d'une pièce que lorsqu'elle est
-- affichée ; sans lui, les pièces du premier tir sont grises.
function KrakenAttackFx.warm(root: BasePart)
	local part = pool.loose("Shard")
	part.Size = Vector3.one * 0.5
	part.CFrame = root.CFrame
	task.delay(WARM_TIME, function()
		part:Destroy()
	end)
end

return KrakenAttackFx
