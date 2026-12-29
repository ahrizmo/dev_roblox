--!strict
-- KintsuAttackFx : les cinq attaques longues de Kintsu-Revenant (AttackConfig.COMBOS), d'après les planches du porteur. Local et
-- décoratif : cible, instant des dégâts et choix de l'attaque viennent du serveur (BattleShot).
-- - InkStroke : un tourbillon s'ouvre, un pinceau géant peint une coulée d'encre, l'enroule autour de la cible, puis frappe.
-- - SpiritSeal : un talisman se plante, un sceau se peint au sol, un dôme d'encre se ferme et implose en cercles de signes d'or.
-- - Procession : des lanternes tournent au-dessus de la cible et tombent une à une, puis une lanterne géante.
-- - Kintsugi : douze plaques de porcelaine enferment la cible, l'or coule dans les joints, puis tout vole en éclats.
-- - NineTails : des queues d'encre sortent du sol, transpercent, fouettent, puis se referment toutes ensemble.
-- Chaque coup dessine sa part et déborde un peu sur le suivant ; une attaque interrompue s'éteint seule.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CameraShake = require(script.Parent.CameraShake)
local KintsuFxData = require(ReplicatedStorage.Shared.Config.KintsuFxData)
local NexusAttackFx = require(script.Parent.NexusAttackFx)
local PiecePool = require(script.Parent.PiecePool)
local QualityManager = require(script.Parent.QualityManager)
local SoundPlayer = require(script.Parent.SoundPlayer)

type Cast = NexusAttackFx.Cast

local TAU = 2 * math.pi
local UP = Vector3.yAxis
local FLAT = CFrame.Angles(math.pi / 2, 0, 0) -- cercle couché au sol
local HALF_TURN = CFrame.Angles(0, math.pi, 0) -- l'importeur a tourné les maillages d'un demi-tour
local TURNED: { [string]: boolean } = { Brush = true, Tail = true, Plate = true } -- pièces qui ont un avant
local WARM_TIME = 20 -- s
local OVERLAP = 0.14 -- s : un coup déborde sur le suivant, jamais de trou

-- Neon éclaircit beaucoup : teintes assombries d'avance
local PALE = Color3.fromRGB(240, 206, 130)
local GOLD = Color3.fromRGB(196, 118, 18)
local EMBER = Color3.fromRGB(196, 50, 8)
local RED = Color3.fromRGB(150, 10, 18)
local INK = Color3.fromRGB(24, 19, 28)

local pool = PiecePool.new("KintsuAttackFx", KintsuFxData, { full = 420, low = 170, minimal = 80 })
local draw, amount = pool.draw, pool.amount

local function put(part: BasePart, kind: string, frame: CFrame, scale: number | Vector3, clear: number?)
	pool.put(part, kind, if TURNED[kind] then frame * HALF_TURN else frame, scale, clear)
end

local KintsuAttackFx = {}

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

-- Repère en `from` tourné vers `to`, et distance
local function aim(from: Vector3, to: Vector3): (CFrame, number)
	local path = to - from
	if path.Magnitude < 1 then
		path = Vector3.zAxis
	end
	return lookAlong(from, path), path.Magnitude
end

-- Cœur de braise, devant le torse
local function heart(core: BasePart): Vector3
	return core.Position + core.CFrame.LookVector * 2.6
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

-- Bouffée d'encre : gonfle vite, monte en roulant, puis se dégonfle
local function smoke(from: Vector3, drift: Vector3, size: number, life: number, delay: number)
	local turn = CFrame.Angles(random(0, TAU), random(0, TAU), 0)
	local spin = random(-1.5, 1.5)
	draw("Smoke", {}, life, delay, function(part, a)
		local s = size * outCubic(clamp01(a / 0.3)) * vanish(a, 0.35)
		put(part, "Smoke", CFrame.new(from + drift * outCubic(a)) * CFrame.Angles(0, spin * a, 0) * turn, s)
	end)
end

-- Couronne de fumée qui s'ouvre
local function cloud(center: Vector3, radius: number, count: number, rise: number, delay: number)
	local total = amount(count)
	for i = 1, total do
		local out = flatAt(i / total * TAU + random(-0.3, 0.3))
		smoke(
			center + out * radius * 0.3,
			out * radius * random(0.5, 0.9) + UP * rise * random(0.4, 1),
			radius * random(0.22, 0.36),
			random(0.45, 0.75),
			delay
		)
	end
end

-- Braises qui montent en tournoyant
local function embers(center: Vector3, count: number, reach: number, delay: number)
	for i = 1, amount(count) do
		local direction, far, edge = anywhere(), reach * random(0.4, 1.1), random(0.12, 0.3)
		local color = if i % 3 == 0 then GOLD elseif i % 5 == 0 then RED else EMBER
		local sway = random(0, TAU)
		draw("Block", { color = color }, random(0.6, 1.1), delay, function(part, a, t)
			local at = center
				+ direction * far * outCubic(clamp01(a * 1.4))
				+ Vector3.new(0.4 * math.sin(4 * t + sway), 2.2 * a, 0.4 * math.cos(4 * t + sway))
			put(part, "Block", CFrame.new(at) * CFrame.Angles(t * 4, t * 3, sway), edge * vanish(a, 0.4))
		end)
	end
end

-- Feuilles d'érable et papiers brûlés qui tombent en se balançant
local function leaves(center: Vector3, count: number, reach: number, floor: number, delay: number)
	for i = 1, amount(count) do
		local kind = if i % 4 == 0 then "Ash" else "Leaf"
		local out = flatAt(random(0, TAU)) * reach * random(0.3, 1)
		local rise, s, sway = random(1, 3.5), random(0.26, 0.5), random(0, TAU)
		draw(kind, {}, random(0.9, 1.5), delay, function(part, a, t)
			local y = center.Y + rise * outCubic(clamp01(a * 2.5)) - 4 * a * a
			local at = Vector3.new(center.X, math.max(floor + 0.15, y), center.Z)
				+ out * outCubic(a)
				+ Vector3.new(0.5 * math.sin(3 * t + sway), 0, 0.5 * math.cos(3 * t + sway))
			put(
				part,
				kind,
				CFrame.new(at) * CFrame.Angles(0.8 * math.sin(4 * t + sway), t * 3 + sway, 0.7 * math.cos(3 * t)),
				s * vanish(a, 0.7)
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

-- Tessons, lanternes et papiers projetés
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

-- Éclaboussure d'encre : jaillit d'un coup, puis se rétracte
local function splat(center: Vector3, size: number, life: number, delay: number)
	local turn = CFrame.Angles(random(0, TAU), random(0, TAU), random(0, TAU))
	draw("Splat", {}, life, delay, function(part, a, t)
		put(part, "Splat", CFrame.new(center) * turn, size * grow(t, 0.09) * vanish(a, 0.3))
	end)
end

-- Flamme posée au sol
local function flame(base: Vector3, size: number, life: number, delay: number)
	local yaw = random(0, TAU)
	local color = if math.random() < 0.35 then GOLD else EMBER
	draw("Flame", { color = color }, life, delay, function(part, a, t)
		part.Color = color:Lerp(RED, clamp01(a * 1.3 - 0.3)) -- refroidit
		local s = size * grow(t, 0.14) * vanish(a, 0.45)
		local tall = s * (1 + 0.16 * math.sin(t * 26 + yaw))
		put(
			part,
			"Flame",
			CFrame.new(base + UP * tall) * CFrame.Angles(0, yaw + t * 5, 0),
			Vector3.new(s * 0.9, tall, s * 0.9)
		)
	end)
end

-- Encre et porcelaine : éclair, éclaboussures, fumée noire, tessons à tranche d'or
local function inkBurst(center: Vector3, floor: number, radius: number)
	draw("Ball", { color = PALE }, 0.1, 0, function(part, a)
		put(part, "Ball", CFrame.new(center), radius * (0.7 + 0.7 * a), 0.15)
	end)
	star(center, radius * 1.3, EMBER, 0.24)
	splat(center, radius * 1.15, 0.42, 0)
	if radius > 2.5 then
		splat(center + UP * 0.5, radius * 0.8, 0.5, 0.08)
	end
	cloud(center, radius * 1.3, 3 + radius * 1.4, radius * 0.6, 0.03)
	scraps({ "Chip", "Chip", "Ash" }, center, floor, 3 + radius * 2, 2.6 * radius, 0.2 + radius * 0.09)
	embers(center, 4 + radius * 2, radius * 1.6, 0)
	light(center, EMBER, 9 + radius * 3, 1.8, 0.4)
	SoundPlayer.play("KintsuDrum", center)
end

-- Feu : boule qui s'ouvre, langues de flammes en couronne, braises
local function fireBurst(center: Vector3, ground: Vector3, radius: number)
	draw("Ball", { color = PALE }, 0.24, 0, function(part, a)
		put(part, "Ball", CFrame.new(center), radius * (0.6 + 1.1 * outCubic(a)) * vanish(a, 0.4), 0.1 + 0.4 * a)
		part.Color = PALE:Lerp(EMBER, clamp01(a * 1.8))
	end)
	star(center, radius * 1.3, EMBER, 0.26)
	local count = amount(3 + radius * 1.6)
	for i = 1, count do
		local out = flatAt(i / count * TAU + random(-0.3, 0.3)) * radius * random(0.35, 0.8)
		flame(ground + out, radius * random(0.32, 0.55), random(0.5, 0.85), 0.02 * i)
	end
	embers(center, 6 + radius * 3, radius * 1.6, 0)
	scraps({ "Ash", "Chip" }, center, ground.Y, 2 + radius, 2.2 * radius, 0.3)
	light(center, EMBER, 10 + radius * 3, 2, 0.45)
	SoundPlayer.play("KintsuFire", center)
end

-- Cercle au sol qui s'arrête sur le bord exact de la zone touchée
local function areaRing(cast: Cast)
	if cast.area <= 0 then
		return
	end
	onHit(cast, function()
		local frame = CFrame.new(cast.ground + UP * 0.3) * FLAT
		draw("Halo", { color = GOLD }, 0.5, 0, function(part, a)
			local r = cast.area * outCubic(math.min(1, a * 1.8))
			put(part, "Halo", frame, Vector3.new(r, r, 4), clamp01((a - 0.55) / 0.45))
		end)
	end)
end

-- Coulée d'encre le long d'une courbe. path(k, t) : point à la part k (0..1) ; from(t), reach(t) : parts visibles ;
-- wide(k, t) : grosseur
local function stream(
	tiles: number,
	life: number,
	path: (number, number) -> Vector3,
	from: (number) -> number,
	reach: (number) -> number,
	wide: (number, number) -> number
)
	for i = 1, tiles do
		draw("Ink", {}, life, 0, function(part, _a, t)
			local k0, k1 = math.max((i - 1) / tiles, from(t)), math.min(i / tiles, reach(t))
			if k1 - k0 < 0.004 then
				part.Transparency = 1
				return
			end
			local a, b = path(k0, t), path(k1, t)
			local step = b - a
			if step.Magnitude < 0.05 then
				part.Transparency = 1
				return
			end
			local w = wide((k0 + k1) / 2, t)
			put(
				part,
				"Ink",
				lookAlong((a + b) / 2, step) * CFrame.Angles(0, 0, i * 1.3 - os.clock() * 5),
				Vector3.new(w, w, step.Magnitude * 0.56)
			)
		end)
	end
end

-- ---------------------------------------------------------------- 1. InkStroke

local COIL, COIL_TURNS = 3.6, 2.25

-- Pinceau, pointe sur `tip`, manche levé en arrière de `heading`
local function brush(tip: Vector3, heading: Vector3, size: number, part: BasePart)
	local flat = Vector3.new(heading.X, 0, heading.Z)
	local ahead = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
	local down = (ahead * 0.55 - UP).Unit
	put(part, "Brush", lookAlong(tip - down * size, down), size)
end

-- Trait du tourbillon à la cible, en S
local function strokePath(cast: Cast): (number, number) -> Vector3
	return function(k: number, t: number): Vector3
		local frame, distance = aim(heart(cast.core), cast.to)
		local swing = math.sin(k * TAU) * 2 * (1 - k * 0.6)
		return frame.Position
			+ frame.LookVector * distance * k
			+ frame.RightVector * swing
			+ UP * (math.sin(k * math.pi) * 1.6 + 0.25 * math.sin(k * 9 - t * 12) * math.sin(k * math.pi))
	end
end

-- Spirale montante autour de la cible
local function coilPath(cast: Cast, squeeze: (number) -> number): (number, number) -> Vector3
	return function(k: number, t: number): Vector3
		local r = COIL * (1 - 0.35 * k) * squeeze(t)
		return cast.ground + flatAt(k * COIL_TURNS * TAU + os.clock() * 1.6) * r + UP * (0.6 + 6.4 * k)
	end
end

local function inkDraw(cast: Cast)
	local open = cast.hit * 0.4
	draw("Swirl", {}, cast.length + OVERLAP, 0, function(part, a, t) -- la porte d'encre
		local s = 2.7 * grow(t, open) * vanish(a, 0.75)
		local frame = aim(heart(cast.core), cast.to)
		put(part, "Swirl", frame * CFrame.Angles(0, 0, -t * 9), Vector3.new(s, s, 1.6 * s))
	end)
	for i = 1, 4 do -- quatre lanternes autour
		draw("Lantern", {}, cast.length + OVERLAP, 0.03 * i, function(part, a, t)
			local frame = aim(heart(cast.core), cast.to)
			local angle = i / 4 * TAU + math.pi / 4 + t * 0.8
			local s = 0.62 * grow(t, open) * vanish(a, 0.75)
			local at = frame * Vector3.new(math.cos(angle) * 3.5, math.sin(angle) * 3.1, 0)
			put(part, "Lantern", CFrame.new(at) * CFrame.Angles(0.2 * math.sin(t * 9 + i), t * 2, 0), s)
		end)
	end
	local path = strokePath(cast)
	local function reach(t: number): number
		return clamp01((t - open) / (cast.hit - open)) ^ 1.3
	end
	stream(
		9,
		cast.length + OVERLAP,
		path,
		function(t)
			return clamp01((t - cast.hit) / math.max(0.1, cast.length - cast.hit)) ^ 1.5
		end,
		reach,
		function(k, t)
			return 0.95
				* (0.55 + 0.45 * math.sin(math.pi * math.min(1, k * 1.4 + 0.1)))
				* (1 + 0.1 * math.sin(k * 30 - t * 20))
		end
	)
	draw("Brush", {}, cast.length + OVERLAP, open, function(part, _a, t)
		local k = reach(t + open)
		brush(path(k, t), path(math.min(1, k + 0.02), t) - path(math.max(0, k - 0.02), t), 2.8 * grow(t, 0.12), part)
	end)
	SoundPlayer.play("KintsuBell", cast.core)
	task.delay(open, function()
		SoundPlayer.play("KintsuStroke", cast.core)
	end)
	onHit(cast, function()
		inkBurst(cast.to, cast.ground.Y, 2.1)
	end)
end

local function inkCoil(cast: Cast)
	local path = coilPath(cast, function()
		return 1
	end)
	local function reach(t: number): number
		return clamp01(t / cast.hit)
	end
	stream(
		if isFull() then 18 else 11,
		cast.length + OVERLAP,
		path,
		function()
			return 0
		end,
		reach,
		function(k, t)
			return 0.72 * math.min(1, 0.25 + (reach(t) - k) * 7) * (1 - 0.3 * k)
		end
	)
	draw("Brush", {}, cast.length + OVERLAP, 0, function(part, _a, t)
		local k = reach(t)
		-- une fois le trait fini, le pinceau s'élève au-dessus de la cible
		local after = clamp01((t - cast.hit) / math.max(0.1, cast.length - cast.hit))
		local tip = path(k, t):Lerp(cast.ground + UP * 9, outCubic(after))
		brush(tip, path(math.min(1, k + 0.01), t) - path(math.max(0, k - 0.01), t), 2.8, part)
	end)
	for i = 1, amount(5) do -- talismans emportés par le trait
		draw("Talisman", {}, cast.length, 0.05 * i, function(part, a, t)
			local at = path(clamp01(reach(t) - 0.12 * i), t)
			local out = Vector3.new(at.X - cast.ground.X, 0, at.Z - cast.ground.Z)
			local place = at + (if out.Magnitude > 0.1 then out.Unit else Vector3.xAxis) * 1.2
			put(part, "Talisman", toCamera(place) * CFrame.Angles(0, t * 4, 0.3), 0.6 * grow(t, 0.2) * vanish(a, 0.7))
		end)
	end
	SoundPlayer.play("KintsuStroke", cast.to)
	onHit(cast, function()
		inkBurst(cast.to, cast.ground.Y, 2.5)
		leaves(cast.to, 6, 4, cast.ground.Y, 0)
	end)
end

local function inkFinish(cast: Cast)
	local hit = cast.hit
	local path = coilPath(cast, function(t)
		return 1 + 0.12 * math.sin(math.min(1, t / hit) * math.pi) - 0.72 * clamp01(t / hit) ^ 3
	end)
	stream(if isFull() then 18 else 11, hit, path, function()
		return 0
	end, function()
		return 1
	end, function(k, t)
		return 0.72 * (1 - 0.3 * k) * (1 + 0.5 * clamp01(t / hit) ^ 2)
	end)
	draw("Brush", {}, cast.length + OVERLAP, 0, function(part, a, t) -- point final : le pinceau s'abat
		local k = clamp01(t / hit) ^ 4
		local size = 3.4 + 1.4 * clamp01(t / hit)
		local height = 9 * (1 - k) + 1.5 * math.sin(math.min(1, t / hit) * math.pi)
		local s = size * vanish(a, 0.7)
		local down = Vector3.new(0.18, -1, 0.1).Unit
		put(part, "Brush", lookAlong(cast.ground + UP * height - down * size, down), s)
	end)
	SoundPlayer.play("KintsuStroke", cast.to)
	onHit(cast, function()
		local ground = cast.ground
		inkBurst(cast.to, ground.Y, 4.6)
		draw("Swirl", {}, 0.9, 0, function(part, a, t) -- l'encre s'étale au sol
			local s = 7 * outCubic(clamp01(a * 2)) * vanish(a, 0.55)
			put(
				part,
				"Swirl",
				CFrame.new(ground + UP * 0.25) * CFrame.Angles(0, t * 3, 0) * FLAT,
				Vector3.new(s, s, 0.5)
			)
		end)
		wave(ground, 1.5, 9, EMBER, 0.5, 0)
		scraps({ "Lantern", "Talisman", "Lantern" }, cast.to, ground.Y, 6, 11, 0.7)
		leaves(cast.to + UP, 12, 7, ground.Y, 0.05)
		SoundPlayer.play("KintsuShatter", cast.to)
		SoundPlayer.play("KintsuBoom", cast.to)
		CameraShake.impulse(cast.to, 0.36, 45, 0.35)
	end)
end

-- ---------------------------------------------------------------- 2. SpiritSeal

local SEAL = 5.6

local function seal(cast: Cast, life: number, radius: (number) -> number, spin: number)
	draw("Seal", {}, life, 0, function(part, _a, t)
		local r = math.max(0.02, radius(t))
		put(
			part,
			"Seal",
			CFrame.new(cast.ground + UP * 0.16) * CFrame.Angles(0, os.clock() * spin, 0),
			Vector3.new(r, 1.4, r)
		)
	end)
end

-- Guirlande de lanternes et de talismans autour de la cible
local function garland(
	cast: Cast,
	life: number,
	radius: (number) -> number,
	height: (number) -> number,
	size: (number) -> number
)
	local count = if isFull() then 12 else 6
	for i = 1, count do
		local kind = if i % 3 == 0 then "Lantern" else "Talisman"
		draw(kind, {}, life, 0, function(part, _a, t)
			local angle = i / count * TAU + os.clock() * 1.5
			local out = flatAt(angle)
			local at = cast.ground + out * radius(t) + UP * (height(t) + 0.3 * math.sin(angle * 3))
			put(part, kind, lookAlong(at, out) * CFrame.Angles(0.15, 0, 0.12 * math.sin(t * 8 + i)), 0.62 * size(t))
		end)
	end
end

local function sealPlant(cast: Cast)
	local hit = cast.hit
	draw("Talisman", {}, cast.length + OVERLAP, 0, function(part, _a, t)
		-- part de la patte, grandit en vol, puis se plante debout
		local k = clamp01(t / hit)
		local base = cast.ground + UP * 2.1
		local at = heart(cast.core):Lerp(base, k * k) + UP * 3.4 * math.sin(math.pi * k)
		local spin = if k < 1 then t * 16 else 0
		local s = 0.7 + 1.5 * k
		put(part, "Talisman", toCamera(at) * CFrame.Angles(0, spin, 0), s)
	end)
	seal(cast, cast.length + OVERLAP, function(t)
		return SEAL * grow(t - hit * 0.55, hit * 0.45)
	end, 0.5)
	SoundPlayer.play("KintsuPaper", cast.core)
	task.delay(hit * 0.55, function()
		SoundPlayer.play("KintsuBell", cast.ground)
	end)
	onHit(cast, function()
		inkBurst(cast.to, cast.ground.Y, 1.8)
		wave(cast.ground, 0.6, SEAL, RED, 0.4, 0)
		local count = amount(9)
		for i = 1, count do -- feux follets sur le bord du sceau
			flame(cast.ground + flatAt(i / count * TAU) * SEAL * 0.95, random(0.7, 1.05), random(0.7, 1), 0.02 * i)
		end
		SoundPlayer.play("KintsuIgnite", cast.ground)
	end)
end

local function sealDome(cast: Cast)
	local hit = cast.hit
	seal(cast, cast.length + OVERLAP, function()
		return SEAL
	end, 0.5)
	draw("Talisman", {}, cast.length + OVERLAP, 0, function(part)
		put(part, "Talisman", toCamera(cast.ground + UP * 2.1), 2.2)
	end)
	draw("Ball", { color = INK, dark = true }, cast.length + OVERLAP, 0, function(part, _a, t) -- dôme d'encre
		local s = 2 * SEAL * 0.8 * grow(t, hit * 0.8)
		put(part, "Ball", CFrame.new(cast.ground), s, 0.2)
	end)
	draw("Seams", { color = GOLD }, cast.length + OVERLAP, 0, function(part, _a, t)
		local s = SEAL * 0.81 * grow(t, hit * 0.8)
		put(part, "Seams", CFrame.new(cast.ground), s)
		part.Color = GOLD:Lerp(PALE, 0.35 + 0.35 * math.sin(t * 22))
	end)
	garland(cast, cast.length + OVERLAP, function(t)
		return SEAL * (1.25 - 0.2 * clamp01(t / hit))
	end, function()
		return 1.6
	end, function(t)
		return grow(t, hit * 0.5)
	end)
	for i = 1, amount(7) do
		local out = flatAt(i * 2.4)
		smoke(
			cast.ground + out * SEAL * 0.8,
			out * 1.5 + UP * random(0.5, 2),
			random(0.7, 1.1),
			cast.length,
			hit * random(0, 0.4)
		)
	end
	SoundPlayer.play("KintsuStroke", cast.ground)
	onHit(cast, function()
		star(cast.to, 4, GOLD, 0.3)
		inkBurst(cast.to, cast.ground.Y, 2.2)
		SoundPlayer.play("KintsuCrack", cast.to)
	end)
end

local function sealBreak(cast: Cast)
	local hit = cast.hit
	local function crush(t: number): number
		return 1 - 0.7 * clamp01(t / hit) ^ 3
	end
	seal(cast, cast.length + 0.4, function(t)
		return SEAL * (if t < hit then 1 else math.max(0, 1 - ((t - hit) / 0.5) ^ 2))
	end, 2)
	draw("Ball", { color = INK, dark = true }, hit, 0, function(part, _a, t)
		put(part, "Ball", CFrame.new(cast.ground + UP * 2 * (1 - crush(t))), 2 * SEAL * 0.8 * crush(t), 0.3)
	end)
	draw("Seams", { color = GOLD }, hit, 0, function(part, _a, t)
		put(
			part,
			"Seams",
			CFrame.new(cast.ground + UP * 2 * (1 - crush(t))) * CFrame.Angles(0, t * 3, 0),
			SEAL * 0.82 * crush(t)
		)
		part.Color = GOLD:Lerp(PALE, clamp01(t / hit))
	end)
	garland(cast, hit, function(t)
		return SEAL * 1.05 * crush(t)
	end, function(t)
		return 1.6 + 1.5 * clamp01(t / hit)
	end, function()
		return 1
	end)
	SoundPlayer.play("KintsuPaper", cast.to)
	onHit(cast, function()
		local ground = cast.ground
		inkBurst(ground + UP * 2, ground.Y, 4.6)
		for i = 1, 3 do -- anneaux de signes d'or, l'un au-dessus de l'autre
			draw("Runes", {}, 0.75, 0.06 * i, function(part, a, t)
				local r = (3 + 2 * i) * outCubic(a) * vanish(a, 0.6)
				put(
					part,
					"Runes",
					CFrame.new(ground + UP * (0.6 + 1.6 * i)) * CFrame.Angles(0.12 * (2 - i), t * (3 - i) * 2, 0),
					Vector3.new(r, r * 0.9, r)
				)
			end)
		end
		for i = 1, amount(9) do -- rayons rouges
			local direction = (flatAt(i / amount(9) * TAU + 0.3) + UP * random(0.15, 1.1)).Unit
			draw("Rod", { color = RED }, 0.36, 0, function(part, a)
				local long = 9 * outCubic(a)
				local w = 0.5 * (1 - a)
				local at = ground + UP * 2 + direction * (1 + long * 0.55)
				put(part, "Rod", lookAlong(at, direction) * CFrame.Angles(0, math.pi / 2, 0), Vector3.new(long, w, w))
			end)
		end
		wave(ground, 2, 10, GOLD, 0.5, 0)
		wave(ground, 1, 7, RED, 0.6, 0.1)
		scraps({ "Talisman", "Ash", "Lantern", "Ash" }, ground + UP * 2, ground.Y, 10, 12, 0.6)
		SoundPlayer.play("KintsuGong", ground)
		SoundPlayer.play("KintsuBoom", ground)
		CameraShake.impulse(ground, 0.42, 50, 0.42)
	end)
end

-- ---------------------------------------------------------------- 3. Procession

local PARADE = 6 -- lanternes au départ
local PAPER = 1.3 -- taille d'une lanterne

-- Place d'une lanterne dans la ronde
local function paradeSpot(cast: Cast, i: number): Vector3
	local angle = i / PARADE * TAU + os.clock() * 1.7
	return cast.ground + flatAt(angle) * 4.2 + UP * (7.4 + 0.5 * math.sin(os.clock() * 4 + i))
end

local function lantern(part: BasePart, at: Vector3, size: number, i: number)
	local t = os.clock()
	put(
		part,
		"Lantern",
		CFrame.new(at) * CFrame.Angles(0.16 * math.sin(t * 5 + i), t * 1.5 + i, 0.16 * math.cos(t * 4 + i)),
		size
	)
end

local function drop(cast: Cast, i: number, start: number, size: number)
	draw("Lantern", {}, cast.hit - start, start, function(part, a)
		local from = paradeSpot(cast, i)
		local at = from:Lerp(cast.to, a * a) + UP * 1.2 * math.sin(math.pi * a) * (1 - a)
		lantern(part, at, size * (1 + 0.5 * a), i)
		if math.random() < 0.3 then -- traînée de feu
			flame(at - UP * 0.4, 0.55, 0.35, 0)
		end
	end)
end

local function parade(cast: Cast)
	local hit = cast.hit
	local first, last = cast.beat == 1, cast.beat == cast.beats
	-- 6 lanternes, puis 5, puis 3, puis la dernière : une tombe au 1er temps, deux aux suivants
	local staying = if first then PARADE - 1 elseif cast.beat == 2 then PARADE - 3 else PARADE - 5
	if not last then
		for i = 1, staying do
			draw("Lantern", {}, cast.length + OVERLAP, 0, function(part, _a, t)
				local spot = paradeSpot(cast, i)
				if first then -- sortent du cœur en file
					local k = clamp01((t - 0.05 * i) / (hit * 0.7))
					local at = heart(cast.core):Lerp(spot, outCubic(k)) + UP * 3 * math.sin(math.pi * k)
					lantern(part, at, PAPER * math.max(0.02, k), i)
				else
					lantern(part, spot, PAPER, i)
				end
			end)
		end
		drop(cast, staying + 1, if first then hit * 0.45 else 0, PAPER)
		if not first then
			drop(cast, staying + 2, hit * 0.12, PAPER)
		end
	else
		draw("Lantern", {}, hit, 0, function(part, a) -- la dernière enfle, monte, puis tombe
			local from = paradeSpot(cast, 1):Lerp(cast.ground + UP * 11, outCubic(clamp01(a * 2)))
			local fall = clamp01((a - 0.45) / 0.55) ^ 2.4
			lantern(part, from:Lerp(cast.ground + UP * 2.4, fall), PAPER + 2.6 * outCubic(clamp01(a * 1.8)), 1)
		end)
		draw("Halo", { color = RED }, hit, 0, function(part, a) -- ombre rouge qui se resserre
			local r = 7 - 4 * a
			put(part, "Halo", CFrame.new(cast.ground + UP * 0.25) * FLAT, Vector3.new(r, r, 3 * a), 0.7 - 0.6 * a)
		end)
	end
	SoundPlayer.play(if first then "KintsuBell" else "KintsuIgnite", if first then cast.core else cast.to)
	onHit(cast, function()
		local ground = cast.ground
		if last then
			fireBurst(cast.to, ground, 4.8)
			inkBurst(cast.to, ground.Y, 2.6)
			local count = amount(12)
			for i = 1, count do -- colonne de feu qui tourne
				local angle, high = i / count * TAU * 2, i / count
				draw("Flame", { color = GOLD }, 0.85, 0.015 * i, function(part, a, t)
					part.Color = GOLD:Lerp(EMBER, clamp01(a * 2))
					local s = (2.1 - high) * grow(t, 0.12) * vanish(a, 0.4)
					local at = ground + flatAt(angle + t * 6) * (2.1 - 1.2 * high) + UP * (s + 7.5 * high * outCubic(a))
					put(part, "Flame", CFrame.new(at) * CFrame.Angles(0, t * 8, 0), s)
				end)
			end
			wave(ground, 1.5, 10, EMBER, 0.5, 0)
			scraps({ "Chip", "Ash", "Talisman" }, cast.to, ground.Y, 10, 12, 0.5)
			leaves(cast.to + UP, 10, 6, ground.Y, 0.05)
			SoundPlayer.play("KintsuGong", cast.to)
			SoundPlayer.play("KintsuBoom", cast.to)
			CameraShake.impulse(cast.to, 0.4, 45, 0.38)
		else
			fireBurst(cast.to, ground, 2.8)
			for i = 1, amount(3) do -- le feu reste au sol
				flame(ground + flatAt(random(0, TAU)) * random(1.5, 4), random(0.6, 1), 1.3, 0.05 * i)
			end
			SoundPlayer.play("KintsuDrum", cast.to)
		end
	end)
end

-- ---------------------------------------------------------------- 4. Kintsugi

local SHELL = 3.4 -- rayon de la sphère de porcelaine

-- Douze faces d'un dodécaèdre : axe Y vers l'extérieur, axe X vers une face voisine (Plate est dessinée ainsi)
local FACES: { CFrame } = {}
do
	local golden = (1 + math.sqrt(5)) / 2
	local normals: { Vector3 } = {}
	for _, a in { -1, 1 } do
		for _, b in { -golden, golden } do
			table.insert(normals, Vector3.new(0, a, b).Unit)
			table.insert(normals, Vector3.new(a, b, 0).Unit)
			table.insert(normals, Vector3.new(b, 0, a).Unit)
		end
	end
	for _, normal in normals do
		for _, other in normals do
			local along = normal:Dot(other)
			if along > 0.3 and along < 0.9 then
				table.insert(FACES, CFrame.fromMatrix(Vector3.zero, (other - normal * along).Unit, normal))
				break
			end
		end
	end
end

-- Plaques posées sur la sphère. away(i, t) : écart vers l'extérieur ; radius(t) ; turn(t)
local function shell(
	cast: Cast,
	life: number,
	away: (number, number) -> number,
	radius: (number) -> number,
	turn: (number) -> number
)
	for i, face in FACES do
		draw("Plate", {}, life, 0, function(part, _a, t)
			local gap = away(i, t)
			if gap > 30 then
				part.Transparency = 1
				return
			end
			local frame = CFrame.new(cast.to) * CFrame.Angles(0, turn(t), 0) * face * CFrame.new(0, gap, 0)
			put(part, "Plate", frame * CFrame.Angles(gap * 0.5, gap * 0.4, 0), radius(t))
		end)
	end
end

local function seams(cast: Cast, life: number, radius: (number) -> number, color: (number) -> Color3)
	draw("Seams", { color = GOLD }, life, 0, function(part, _a, t)
		put(part, "Seams", CFrame.new(cast.to) * CFrame.Angles(0, os.clock() * 0.4, 0), radius(t))
		part.Color = color(t)
	end)
end

local function shellGather(cast: Cast)
	local hit = cast.hit
	shell(cast, cast.length + OVERLAP, function(i, t)
		local start = hit * 0.55 * (i - 1) / #FACES
		if t < start then
			return 99
		end
		return 12 * (1 - outCubic(clamp01((t - start) / (hit * 0.45))))
	end, function()
		return SHELL
	end, function()
		return 0
	end)
	for i = 1, amount(10) do -- tessons aspirés
		local direction, far = anywhere(), random(7, 11)
		draw("Chip", {}, hit * random(0.6, 0.95), 0, function(part, a, t)
			local at = cast.to
				+ Vector3.new(direction.X, math.abs(direction.Y) * 0.7, direction.Z)
					* (SHELL + (far - SHELL) * (1 - a * a))
			put(part, "Chip", CFrame.new(at) * CFrame.Angles(t * 9, i, t * 7), 0.55 * math.sin(math.pi * a) + 0.02)
		end)
	end
	SoundPlayer.play("KintsuStroke", cast.to)
	for i = 1, 3 do
		task.delay(hit * (0.45 + 0.17 * (i - 1)), function()
			SoundPlayer.play("KintsuCrack", cast.to)
		end)
	end
	onHit(cast, function()
		star(cast.to, 4.4, GOLD, 0.3)
		wave(cast.ground, 1, 6, GOLD, 0.4, 0)
		embers(cast.to, 12, 5, 0)
		SoundPlayer.play("KintsuDrum", cast.to)
		CameraShake.impulse(cast.to, 0.14, 40, 0.22)
	end)
end

local function shellMend(cast: Cast)
	local hit = cast.hit
	shell(cast, cast.length + OVERLAP, function(i, t)
		return if t > hit then 0.12 + 0.05 * math.sin(t * 50 + i) else 0
	end, function(t)
		return SHELL * (1 - 0.06 * math.sin(math.min(1, t / hit) * math.pi))
	end, function(t)
		return 0.6 * clamp01(t / hit) ^ 2
	end)
	seams(cast, cast.length + OVERLAP, function(t)
		return SHELL * (0.9 + 0.13 * clamp01(t / hit))
	end, function(t)
		return RED:Lerp(GOLD, clamp01(t / hit))
	end)
	for i = 1, 3 do -- fils d'or qui tournent et se posent dans les joints
		draw("Runes", {}, hit * 1.2, 0.05 * i, function(part, a, t)
			local r = SHELL * (2 - 0.75 * outCubic(a)) * vanish(a, 0.8)
			put(part, "Runes", CFrame.new(cast.to) * CFrame.Angles(i * 1.05, t * 7, i * 0.6), r)
		end)
	end
	light(cast.to, GOLD, 16, 1.4, cast.length)
	SoundPlayer.play("KintsuBell", cast.to)
	onHit(cast, function()
		star(cast.to, 5, PALE, 0.3)
		scraps({ "Chip" }, cast.to, cast.ground.Y, 8, 9, 0.4)
		embers(cast.to, 10, 5, 0)
		wave(cast.ground, 1, 6.5, RED, 0.4, 0)
		SoundPlayer.play("KintsuCrack", cast.to)
		SoundPlayer.play("KintsuDrum", cast.to)
	end)
end

local function shellShatter(cast: Cast)
	local hit = cast.hit
	shell(cast, hit, function(i, t)
		local push = clamp01(t / hit) ^ 2
		return 0.12 + 0.7 * push + 0.08 * push * math.sin(t * 70 + i)
	end, function()
		return SHELL
	end, function()
		return 0.6
	end)
	seams(cast, hit, function(t)
		return SHELL * (1.03 + 0.25 * clamp01(t / hit) ^ 2)
	end, function(t)
		return GOLD:Lerp(PALE, clamp01(t / hit))
	end)
	draw("Ball", { color = PALE }, hit, 0, function(part, a) -- l'or déborde de l'intérieur
		put(part, "Ball", CFrame.new(cast.to), 2 * SHELL * (0.4 + 0.55 * a * a), 0.2)
	end)
	SoundPlayer.play("KintsuCrack", cast.to)
	onHit(cast, function()
		local center, ground = cast.to, cast.ground
		for i, face in FACES do -- chaque plaque part de son côté
			local out = (CFrame.Angles(0, 0.6, 0) * face).UpVector
			local at = tossed(
				center + out * 0.5,
				ground.Y - SHELL * 0.4,
				Vector3.new(out.X, 0, out.Z) * random(9, 15),
				12 + 9 * out.Y
			)
			local spin = anywhere() * 7
			draw("Plate", {}, random(0.8, 1.1), 0, function(part, a, t)
				local turn = math.min(t, 0.8)
				put(
					part,
					"Plate",
					CFrame.new(at(t)) * CFrame.Angles(0, 0.6, 0) * CFrame.Angles(spin.X * turn, spin.Y * turn, i) * face,
					SHELL * 0.8 * vanish(a, 0.5)
				)
			end)
		end
		draw("Seams", { color = PALE }, 0.4, 0, function(part, a, t)
			put(
				part,
				"Seams",
				CFrame.new(center) * CFrame.Angles(0, t * 4, 0),
				SHELL * (1.2 + 1.3 * outCubic(a)),
				a * a
			)
			part.Color = PALE:Lerp(GOLD, a)
		end)
		draw("Ball", { color = PALE }, 0.26, 0, function(part, a)
			put(part, "Ball", CFrame.new(center), SHELL * (1.6 + 1.6 * a) * vanish(a, 0.5), 0.1)
			part.Color = PALE:Lerp(GOLD, a)
		end)
		star(center, 7, GOLD, 0.34)
		scraps({ "Chip" }, center, ground.Y, 20, 13, 0.55)
		embers(center, 22, 8, 0)
		cloud(ground + UP * 0.6, 5, 8, 1, 0.05)
		wave(ground, 2, 10, GOLD, 0.5, 0)
		light(center, GOLD, 24, 2.4, 0.5)
		SoundPlayer.play("KintsuShatter", center)
		SoundPlayer.play("KintsuGong", center)
		CameraShake.impulse(center, 0.4, 48, 0.4)
	end)
end

-- ---------------------------------------------------------------- 5. NineTails

-- Queue d'encre sortie du sol en `base`, tournée vers `ahead`. tilt : penchée vers l'avant
local function tail(part: BasePart, base: Vector3, ahead: Vector3, tilt: number, size: number, out: number)
	local s = math.max(0.02, size)
	put(
		part,
		"Tail",
		lookAlong(base, ahead) * CFrame.Angles(-tilt, 0, 0) * CFrame.new(0, s * (2 * out - 1), 0),
		Vector3.new(s * 0.85, s, s * 0.85)
	)
end

local function hole(at: Vector3, size: number, life: number, delay: number)
	draw("Swirl", {}, life, delay, function(part, a, t)
		local s = size * grow(t, 0.14) * vanish(a, 0.7)
		put(part, "Swirl", CFrame.new(at + UP * 0.2) * CFrame.Angles(0, t * 5, 0) * FLAT, Vector3.new(s, s, 0.4))
	end)
end

-- Trois queues jaillissent l'une après l'autre et transpercent la cible
local function tailsPierce(cast: Cast)
	local hit = cast.hit
	for i = 1, 3 do
		local out = flatAt(i / 3 * TAU + 0.5)
		local start = hit * (0.15 + 0.22 * (i - 1))
		local life = cast.length + OVERLAP - start
		hole(cast.ground + out * 4.4, 1.9, life, start * 0.4)
		draw("Tail", {}, life, start, function(part, a, t)
			local rise = grow(t, hit * 0.34)
			local lean = 0.75 * clamp01((t - hit * 0.12) / (hit * 0.25))
			tail(part, cast.ground + out * 4.4, -out, lean, 3.5, rise * vanish(a, 0.75))
		end)
		task.delay(start, function()
			local at = cast.ground + out * 4.4
			SoundPlayer.play("KintsuLash", at)
			scraps({ "Chip" }, at + UP * 0.4, cast.ground.Y, 4, 4, 0.3)
			splat(at + UP * 0.4, 1.3, 0.35, 0)
		end)
	end
	onHit(cast, function()
		inkBurst(cast.to, cast.ground.Y, 2.2)
	end)
end

-- Croissant d'encre et de feu autour de la cible ; lean : inclinaison du plan
local function slash(cast: Cast, start: number, way: number, lean: number, size: number)
	local count = if isFull() then 9 else 5
	for i = 1, count do
		local k = (i - 1) / (count - 1)
		draw("Ink", {}, 0.34, start + 0.09 * k, function(part, a)
			local angle = way * (-1.35 + 2.7 * k)
			local frame = CFrame.new(cast.to)
				* CFrame.Angles(0, math.atan2(cast.core.Position.X - cast.to.X, cast.core.Position.Z - cast.to.Z), 0)
				* CFrame.Angles(0, 0, lean)
				* CFrame.Angles(0, angle, 0)
			local w = size * 0.2 * math.sin(math.pi * (0.1 + 0.8 * k)) * vanish(a, 0.25)
			put(
				part,
				"Ink",
				frame * CFrame.new(0, 0, size) * CFrame.Angles(0, math.pi / 2, i),
				Vector3.new(w, w * 0.6, size * 0.19)
			)
		end)
	end
	draw("Halo", { color = EMBER }, 0.3, start + 0.06, function(part, a)
		local r = size * (0.8 + 0.35 * outCubic(a))
		put(part, "Halo", CFrame.new(cast.to) * CFrame.Angles(0, 0, lean) * FLAT, Vector3.new(r, r, 5 * (1 - a)), a * a)
	end)
	task.delay(start, function()
		SoundPlayer.play("KintsuLash", cast.to)
	end)
end

local function tailsSlash(cast: Cast)
	local hit = cast.hit
	for i = 1, 4 do -- quatre queues qui fouettent en croix
		local side = if i % 2 == 0 then 1 else -1
		local out = flatAt((i - 0.5) / 4 * TAU)
		hole(cast.ground + out * 5, 1.7, cast.length + OVERLAP, 0)
		draw("Tail", {}, cast.length + OVERLAP, 0, function(part, a, t)
			local swing = side * (0.9 - 1.8 * outCubic(clamp01((t - hit * 0.55) / (hit * 0.45))))
			local ahead = CFrame.Angles(0, swing, 0) * -out
			tail(part, cast.ground + out * 5, ahead, 0.55, 3.7, grow(t, hit * 0.5) * vanish(a, 0.8))
		end)
	end
	slash(cast, hit * 0.55, 1, 0.5, 4.6)
	slash(cast, hit * 0.78, -1, -0.5, 4.6)
	SoundPlayer.play("KintsuStroke", cast.to)
	onHit(cast, function()
		inkBurst(cast.to, cast.ground.Y, 2.7)
		leaves(cast.to, 8, 5, cast.ground.Y, 0)
		SoundPlayer.play("KintsuPaper", cast.to)
	end)
end

local function tailsClose(cast: Cast)
	local hit = cast.hit
	local count = if isFull() then 9 else 6
	draw("Swirl", {}, cast.length + 0.5, 0, function(part, a, t) -- une mare d'encre s'ouvre sous la cible
		local s = 7 * grow(t, hit * 0.5) * vanish(a, 0.7)
		put(
			part,
			"Swirl",
			CFrame.new(cast.ground + UP * 0.22) * CFrame.Angles(0, -t * 5, 0) * FLAT,
			Vector3.new(s, s, 0.4)
		)
	end)
	for i = 1, count do
		draw("Tail", {}, cast.length + 0.55, 0.02 * i, function(part, a, t)
			-- s'ouvrent en corolle, puis se referment d'un coup en tournant
			local close = clamp01((t - hit * 0.55) / (hit * 0.45)) ^ 3
			local angle = i / count * TAU + 1.2 * close + 0.3 * t
			local out = flatAt(angle)
			tail(
				part,
				cast.ground + out * (5.2 - 1.6 * close),
				-out,
				-0.35 + 0.95 * close,
				4.4 * (1 + 0.06 * math.sin(t * 14 + i)),
				grow(t, hit * 0.45) * vanish(a, 0.62)
			)
		end)
	end
	draw("Ball", { color = EMBER }, hit, 0, function(part, a) -- braise au centre
		put(part, "Ball", CFrame.new(cast.to), 3.4 * a * a, 0.3)
	end)
	SoundPlayer.play("KintsuStroke", cast.ground)
	onHit(cast, function()
		local ground = cast.ground
		fireBurst(cast.to, ground, 3.8)
		inkBurst(cast.to, ground.Y, 4.2)
		leaves(cast.to + UP * 2, 22, 9, ground.Y, 0.02)
		wave(ground, 2, 10, RED, 0.5, 0)
		wave(ground, 1, 7, GOLD, 0.6, 0.1)
		SoundPlayer.play("KintsuGong", ground)
		SoundPlayer.play("KintsuBoom", ground)
		CameraShake.impulse(ground, 0.42, 50, 0.42)
	end)
end

-- ---------------------------------------------------------------- Entrée

local BEATS: { [string]: { (Cast) -> () } } = {
	InkStroke = { inkDraw, inkCoil, inkFinish },
	SpiritSeal = { sealPlant, sealDome, sealBreak },
	Procession = { parade, parade, parade, parade },
	Kintsugi = { shellGather, shellMend, shellShatter },
	NineTails = { tailsPierce, tailsSlash, tailsClose },
}

function KintsuAttackFx.play(cast: Cast)
	local beats = BEATS[cast.combo]
	local beat = if beats then beats[cast.beat] else nil
	if beat == nil then
		return
	end
	table.insert(casts, cast)
	areaRing(cast)
	beat(cast)
end

-- Au repos (IdleMotion). Fan : pluie de feuilles et de braises derrière lui. Mend : un cercle de signes d'or s'ouvre au sol.
function KintsuAttackFx.flourish(gesture: string, core: BasePart, floor: number)
	if QualityManager.getLevel() == "minimal" then
		return
	end
	local center = core.Position
	local ground = Vector3.new(center.X, floor, center.Z)
	light(center, GOLD, 10, 0.8, 0.7)
	if gesture == "Fan" then
		local behind = center - core.CFrame.LookVector * 4 + UP * 2
		leaves(behind, 12, 6.5, floor, 0)
		embers(behind, 14, 6, 0)
	else
		draw("Runes", {}, 1.5, 0, function(part, a, t)
			local r = 5.4 * outCubic(clamp01(a * 2)) * vanish(a, 0.6)
			put(part, "Runes", CFrame.new(ground + UP * (0.4 + 1.6 * a)) * CFrame.Angles(0, t * 1.4, 0), r)
		end)
		wave(ground, 1, 5.5, GOLD, 0.7, 0)
		embers(center, 8, 4, 0.05)
	end
end

-- Braise qui s'échappe d'une queue, parfois une feuille
function KintsuAttackFx.ember(limb: BasePart)
	if not isFull() then
		return
	end
	local size = limb.Size
	local from = limb.CFrame
		* Vector3.new(random(-0.35, 0.35) * size.X, random(-0.1, 0.35) * size.Y, random(-0.2, 0.4) * size.Z)
	if math.random() < 0.2 then
		leaves(from, 1, 1.5, from.Y - 5, 0)
		return
	end
	local phase, edge = random(0, TAU), random(0.12, 0.26)
	local color = if math.random() < 0.3 then GOLD else EMBER
	draw("Block", { color = color }, random(1.2, 2), 0, function(part, a, t)
		local sway = Vector3.new(0.4 * math.sin(3 * t + phase), 1.5 * t, 0.4 * math.cos(2.4 * t + phase))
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
function KintsuAttackFx.warm(root: BasePart)
	local part = pool.loose("Chip")
	part.Size = Vector3.one * 0.5
	part.CFrame = root.CFrame
	task.delay(WARM_TIME, function()
		part:Destroy()
	end)
end

return table.freeze(KintsuAttackFx)
