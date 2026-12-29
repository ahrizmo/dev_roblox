--!strict
-- AegisAttackFx : les cinq attaques longues d'Aegis-Core (AttackConfig.COMBOS), d'après les planches du porteur. Local et
-- décoratif : cible, instant des dégâts et choix de l'attaque viennent du serveur (BattleShot).
-- - CubeSalvo : trois anneaux s'alignent devant son bras, les cubes les traversent, puis s'assemblent sur la cible et explosent.
-- - DiscForge : un lanceur annulaire s'ouvre, tire des disques, puis s'abat sur la cible autour d'une sphère de foudre.
-- - SiegeCannon : un canon se monte pièce par pièce, tire, lâche ses missiles, puis un bouclier alvéolé enferme la cible.
-- - OrbitalStrike : une mire se verrouille au sol, un dôme se ferme, une frappe tombe du ciel et laisse un cratère.
-- - CoreOverload : son réacteur s'ouvre et tient un rayon entouré d'éclairs, qui finit en croix.
-- Chaque coup dessine sa part et déborde un peu sur le suivant ; une attaque interrompue s'éteint seule.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AegisFxData = require(ReplicatedStorage.Shared.Config.AegisFxData)
local CameraShake = require(script.Parent.CameraShake)
local NexusAttackFx = require(script.Parent.NexusAttackFx)
local PiecePool = require(script.Parent.PiecePool)
local QualityManager = require(script.Parent.QualityManager)
local SoundPlayer = require(script.Parent.SoundPlayer)

type Cast = NexusAttackFx.Cast

local TAU = 2 * math.pi
local UP = Vector3.yAxis
local FLAT = CFrame.Angles(math.pi / 2, 0, 0) -- cercle couché au sol, ou pièce à plat dressée face au tir
local HALF_TURN = CFrame.Angles(0, math.pi, 0) -- l'importeur a tourné les maillages d'un demi-tour
local TURNED: { [string]: boolean } = { Barrel = true, Missile = true, Plate = true, Sweep = true } -- pièces qui ont un avant
local WARM_TIME = 20 -- s
local OVERLAP = 0.14 -- s : un coup déborde sur le suivant, jamais de trou

-- Neon éclaircit beaucoup : teintes assombries d'avance
local PALE = Color3.fromRGB(150, 222, 240)
local CYAN = Color3.fromRGB(10, 128, 196)
local DEEP = Color3.fromRGB(8, 62, 140)
local ORANGE = Color3.fromRGB(214, 96, 14)
local FLASH = Color3.fromRGB(240, 206, 130)
local EMBER = Color3.fromRGB(170, 44, 8)

local pool = PiecePool.new("AegisAttackFx", AegisFxData, { full = 420, low = 170, minimal = 80 })
local draw, amount = pool.draw, pool.amount

local function put(part: BasePart, kind: string, frame: CFrame, scale: number | Vector3, clear: number?)
	pool.put(part, kind, if TURNED[kind] then frame * HALF_TURN else frame, scale, clear)
end

local AegisAttackFx = {}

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

-- Bouche de l'avant-bras droit, réacteur devant le torse
local function muzzle(cast: Cast): Vector3
	return cast.core.CFrame * Vector3.new(2.4, 0.4, -4.2)
end

local function reactor(cast: Cast): Vector3
	return cast.core.CFrame * Vector3.new(0, 0.2, -4)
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

-- Anneau fin qui s'ouvre dans le plan de `frame`
local function hoop(frame: CFrame, from: number, to: number, color: Color3, life: number, delay: number)
	draw("Halo", { color = color }, life, delay, function(part, a)
		local r = from + (to - from) * outCubic(a)
		put(part, "Halo", frame, Vector3.new(r, r, 6 * (1 - a) + 0.5), 0.1 + 0.9 * a * a)
		part.Color = PALE:Lerp(color, clamp01(a * 3))
	end)
end

local function wave(ground: Vector3, from: number, to: number, color: Color3, life: number, delay: number)
	hoop(CFrame.new(ground + UP * 0.35) * FLAT, from, to, color, life, delay)
end

-- Trait de lumière entre deux points mobiles
local function rod(
	life: number,
	delay: number,
	color: Color3,
	ends: (number, number) -> (Vector3, Vector3),
	wide: (number, number) -> number
)
	draw("Rod", { color = color }, life, delay, function(part, a, t)
		local from, to = ends(a, t)
		local path = to - from
		local w = wide(a, t)
		if path.Magnitude < 0.05 or w <= 0.01 then
			part.Transparency = 1
			return
		end
		put(
			part,
			"Rod",
			lookAlong((from + to) / 2, path) * CFrame.Angles(0, math.pi / 2, 0),
			Vector3.new(path.Magnitude, w, w)
		)
	end)
end

-- Éclair tendu entre deux points ; change de forme vingt fois par seconde
local function bolt(life: number, delay: number, ends: (number) -> (Vector3, Vector3), wide: number)
	local seed = random(0, 100)
	draw("Bolt", { color = CYAN }, life, delay, function(part, a, t)
		local from, to = ends(t)
		local path = to - from
		if path.Magnitude < 0.1 then
			part.Transparency = 1
			return
		end
		local beat = math.floor(t * 20) + seed
		local w = wide * (0.7 + 0.5 * math.noise(beat * 0.7, seed)) * vanish(a, 0.6)
		put(
			part,
			"Bolt",
			lookAlong((from + to) / 2, path) * CFrame.Angles(0, 0, beat * 2.4),
			Vector3.new(w, w, path.Magnitude / 2)
		)
		part.Color = if beat % 2 < 1 then PALE else CYAN
	end)
end

-- Arcs qui claquent autour d'un point
local function crackle(center: Vector3, reach: number, count: number, time: number)
	for i = 1, amount(count) do
		local a, b = anywhere() * reach * random(0.2, 0.5), anywhere() * reach * random(0.8, 1.2)
		bolt(random(0.12, 0.24), time * (i - 1) / count, function()
			return center + a, center + b
		end, reach * 0.35)
	end
end

-- Petits blocs lumineux projetés
local function sparks(center: Vector3, count: number, reach: number, hot: boolean)
	for i = 1, amount(count) do
		local direction, far, edge = anywhere(), reach * random(0.5, 1.2), random(0.14, 0.34)
		local color = if hot and i % 3 ~= 0 then ORANGE else CYAN
		draw("Block", { color = color }, random(0.35, 0.75), 0, function(part, a, t)
			local at = center + direction * far * outCubic(a) - UP * 5 * a * a
			put(part, "Block", CFrame.new(at) * CFrame.Angles(t * 9, t * 7, i), edge * vanish(a, 0.3))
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

-- Morceaux de blindage et cubes projetés
local function scraps(kinds: { string }, center: Vector3, floor: number, count: number, out: number, size: number)
	local total = amount(count)
	for i = 1, total do
		local kind = kinds[(i - 1) % #kinds + 1]
		local flat = flatAt(i / total * TAU + random(-0.4, 0.4)) * out * random(0.6, 1.4)
		local at = tossed(center, floor + size * 0.4, flat, random(15, 30))
		local spin, s = anywhere() * 11, size * random(0.6, 1.3)
		draw(kind, {}, random(0.7, 1.1), 0, function(part, a, t)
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

-- Boule de feu en blocs : blanche, orange, puis braise
local function fire(center: Vector3, size: number, life: number, delay: number)
	local turn = CFrame.Angles(random(0, TAU), random(0, TAU), 0)
	draw("Fire", { color = ORANGE }, life, delay, function(part, a, t)
		part.Color = if a < 0.25 then FLASH:Lerp(ORANGE, a * 4) else ORANGE:Lerp(EMBER, (a - 0.25) / 0.75)
		local s = size * (0.45 + 0.75 * outCubic(clamp01(a * 2))) * vanish(a, 0.35)
		put(part, "Fire", CFrame.new(center + UP * a * size * 0.5) * turn * CFrame.Angles(0, t * 2, 0), s)
	end)
end

-- Impact d'énergie : éclair, étoile, étincelles, arcs
local function pulse(center: Vector3, radius: number)
	draw("Ball", { color = PALE }, 0.12, 0, function(part, a)
		put(part, "Ball", CFrame.new(center), radius * (0.8 + 0.9 * a), 0.1 + 0.3 * a)
	end)
	star(center, radius * 1.4, CYAN, 0.26)
	hoop(toCamera(center), radius * 0.4, radius * 1.5, CYAN, 0.28, 0)
	sparks(center, 5 + radius * 2, radius * 1.8, false)
	crackle(center, radius * 1.2, 2 + radius, 0.2)
	light(center, CYAN, 9 + radius * 3, 1.6, 0.35)
	SoundPlayer.play("AegisZap", center)
end

-- Explosion : boules de feu, débris de blindage, étincelles
local function blast(center: Vector3, floor: number, radius: number)
	draw("Ball", { color = FLASH }, 0.12, 0, function(part, a)
		put(part, "Ball", CFrame.new(center), radius * (0.9 + 1.1 * a), 0.05 + 0.3 * a)
	end)
	fire(center, radius * 0.85, 0.5, 0)
	for i = 1, amount(2 + radius) do
		local out = Vector3.new(random(-1, 1), random(-0.2, 0.9), random(-1, 1)) * radius * 0.7
		fire(center + out, radius * random(0.35, 0.6), random(0.4, 0.65), 0.03 * i)
	end
	sparks(center, 6 + radius * 3, radius * 2, true)
	scraps({ "Chunk", "Plate", "Chunk" }, center, floor, 3 + radius * 2, 2.8 * radius, 0.2 + radius * 0.1)
	light(center, ORANGE, 10 + radius * 3, 1.8, 0.4)
	SoundPlayer.play("AegisBlast", center)
end

-- Cercle au sol qui s'arrête sur le bord exact de la zone touchée
local function areaRing(cast: Cast)
	if cast.area <= 0 then
		return
	end
	onHit(cast, function()
		local frame = CFrame.new(cast.ground + UP * 0.3) * FLAT
		draw("Halo", { color = CYAN }, 0.5, 0, function(part, a)
			local r = cast.area * outCubic(math.min(1, a * 1.8))
			put(part, "Halo", frame, Vector3.new(r, r, 4), clamp01((a - 0.55) / 0.45))
		end)
	end)
end

-- Projectile de `from()` à la cible : pièce, traînée ; `curve` l'écarte de la ligne droite
local function shoot(
	cast: Cast,
	kind: string,
	size: number,
	from: () -> Vector3,
	start: number,
	finish: number,
	curve: Vector3,
	color: Color3,
	goal: Vector3
)
	local origin: Vector3? = nil
	local function at(k: number): Vector3
		local base = origin or from()
		origin = base
		return base:Lerp(cast.to + goal, k) + curve * math.sin(math.pi * k)
	end
	local life = math.max(0.06, finish - start)
	draw(kind, {}, life, start, function(part, a, t)
		local k = a ^ 1.3
		local here = at(k)
		local ahead = at(math.min(1, k + 0.03)) - at(math.max(0, k - 0.03))
		if ahead.Magnitude < 0.01 then
			ahead = Vector3.zAxis
		end
		local frame = lookAlong(here, ahead)
		if kind == "Cube" then
			frame *= CFrame.Angles(t * 11, 0, t * 8)
		elseif kind == "Disc" then
			frame *= CFrame.Angles(0, t * 22, 0.25 * math.sin(t * 9))
		else
			frame *= CFrame.Angles(0, 0, t * 7)
		end
		put(part, kind, frame, size * grow(t, 0.08))
	end)
	rod(life + 0.12, start, color, function(_a, t)
		local head = math.min(1, t / life) ^ 1.3
		local tail = clamp01((t - 0.12) / life) ^ 1.3
		return at(tail), at(head)
	end, function(a)
		return size * 0.62 * vanish(a, 0.6)
	end)
end

-- ---------------------------------------------------------------- 1. CubeSalvo

-- Trois anneaux alignés devant le bras ; `open` : secondes pour s'ouvrir (0 = déjà là)
local function rings(cast: Cast, life: number, open: number, close: boolean)
	for i = 1, 3 do
		draw("Halo", { color = CYAN }, life, 0, function(part, a, t)
			local frame = aim(muzzle(cast), cast.to)
			local r = (1.1 + 0.55 * i) * (if open > 0 then grow(t - 0.05 * i, open) else 1)
			r *= 1 + 0.16 * math.max(0, math.sin((t - cast.hit * 0.3) * 14 - i))
			if close then
				r *= vanish(a, 0.7)
			end
			put(part, "Halo", frame * CFrame.new(0, 0, -1.9 * i), Vector3.new(math.max(r, 0.02), math.max(r, 0.02), 5))
			part.Color = CYAN:Lerp(PALE, 0.5 + 0.5 * math.sin(t * 20 - i * 1.4))
		end)
	end
end

local function salvo(cast: Cast)
	local hit = cast.hit
	local first = cast.beat == 1
	rings(cast, cast.length + OVERLAP, if first then hit * 0.45 else 0, not first)
	SoundPlayer.play(if first then "AegisCharge" else "AegisServo", cast.core)
	local count = amount(if first then 5 else 8)
	local from = if first then hit * 0.5 else hit * 0.12
	if first then -- les cubes tournent autour du poing avant de partir
		for i = 1, count do
			draw("Cube", {}, from + 0.03 * i, 0, function(part, a, t)
				local frame = aim(muzzle(cast), cast.to)
				local angle = i / count * TAU + t * 9
				local r = 2.6 * (1 - 0.75 * a * a)
				local place = frame * Vector3.new(math.cos(angle) * r, math.sin(angle) * r, 1)
				put(part, "Cube", CFrame.new(place) * CFrame.Angles(t * 5, t * 6, 0), 0.55 * grow(t, 0.12))
			end)
		end
	end
	for i = 1, count do
		local start = from + (hit * 0.8 - from) * (i - 1) / count
		local flight = hit * 0.2 + (hit - from) * 0.25
		local side = flatAt(i * 2.4) * (if first then 0.8 else 2.2) + UP * random(0, if first then 0.6 else 2)
		local goal = anywhere() * 0.8
		shoot(cast, "Cube", 0.62, function()
			return muzzle(cast)
		end, start, math.min(hit, start + flight), side, CYAN, goal)
		task.delay(start, function()
			SoundPlayer.play("AegisPulse", cast.core)
		end)
	end
	onHit(cast, function()
		pulse(cast.to, if first then 2 else 2.5)
		scraps({ "Cube", "Chunk" }, cast.to, cast.ground.Y, 4, 7, 0.4)
	end)
end

-- Huit coins : les cubes emboîtent la cible, serrent, puis tout éclate
local function salvoCage(cast: Cast)
	local hit = cast.hit
	local corners: { Vector3 } = {}
	for x = -1, 1, 2 do
		for y = -1, 1, 2 do
			for z = -1, 1, 2 do
				table.insert(corners, Vector3.new(x, y, z))
			end
		end
	end
	local spin = random(0, TAU)
	for i, corner in corners do
		draw("Cube", {}, hit, 0, function(part, _a, t)
			local close = outCubic(clamp01((t - 0.02 * i) / (hit * 0.5)))
			local squeeze = clamp01((t - hit * 0.7) / (hit * 0.3)) ^ 3
			local gap = 8 - 6.1 * close - 0.8 * squeeze
			local frame = CFrame.new(cast.to) * CFrame.Angles(0, spin + (1 - close) * 3 + squeeze * 0.8, 0)
			local shake = squeeze * 0.1 * math.sin(t * 90 + i)
			put(part, "Cube", frame * CFrame.new(corner * (gap + shake)), 1.45 * grow(t, 0.1))
		end)
		if i % 2 == 0 then -- arcs entre les coins
			bolt(hit * 0.6, hit * 0.4, function()
				local frame = CFrame.new(cast.to) * CFrame.Angles(0, spin, 0)
				return frame * (corner * 1.9), frame * (corners[i - 1] * 1.9)
			end, 1.4)
		end
	end
	draw("Ball", { color = CYAN }, hit, 0, function(part, a)
		put(part, "Ball", CFrame.new(cast.to), 3.6 * a * a, 0.25)
		part.Color = CYAN:Lerp(PALE, a)
	end)
	SoundPlayer.play("AegisTransform", cast.to)
	onHit(cast, function()
		local center, floor = cast.to, cast.ground.Y
		pulse(center, 4)
		blast(center, floor, 3.4)
		for i, corner in corners do -- chaque cube part de son côté
			local at = tossed(center, floor + 0.7, corner * Vector3.new(9, 0, 9), 16 + 7 * corner.Y)
			draw("Cube", {}, random(0.8, 1.1), 0, function(part, a, t)
				local turn = math.min(t, 0.8) * 8
				put(part, "Cube", CFrame.new(at(t)) * CFrame.Angles(turn, i, turn * 0.7), 1.2 * vanish(a, 0.55))
			end)
		end
		wave(cast.ground, 1.5, 9.5, CYAN, 0.5, 0)
		SoundPlayer.play("AegisBoom", center)
		SoundPlayer.play("AegisWreck", center)
		CameraShake.impulse(center, 0.36, 45, 0.35)
	end)
end

-- ---------------------------------------------------------------- 2. DiscForge

local FORGE = 2.7

-- Lanceur dressé devant lui, axe vers la cible
local function forgeFrame(cast: Cast): CFrame
	local frame = aim(reactor(cast) + UP * 0.6, cast.to)
	return frame
end

local function forge(cast: Cast)
	local hit = cast.hit
	local first = cast.beat == 1
	draw("Launcher", {}, cast.length + OVERLAP, 0, function(part, _a, t)
		local kick = 0.7 * math.max(0, 1 - math.abs(t - hit * 0.45) / 0.12)
		local s = FORGE * (if first then grow(t, hit * 0.4) else 1)
		put(part, "Launcher", forgeFrame(cast) * CFrame.new(0, 0, kick) * FLAT * CFrame.Angles(0, os.clock() * 5, 0), s)
	end)
	draw("Disc", {}, hit * 0.45, 0, function(part, a, t) -- le disque se forme au centre de l'anneau
		put(part, "Disc", forgeFrame(cast) * FLAT * CFrame.Angles(0, t * 18, 0), 1.7 * a)
	end)
	for i = 1, amount(3) do
		bolt(hit * 0.45, 0, function(t)
			local frame = forgeFrame(cast)
			local angle = i / 3 * TAU + t * 7
			return frame.Position, frame * Vector3.new(math.cos(angle) * FORGE * 0.8, math.sin(angle) * FORGE * 0.8, 0)
		end, 1.1)
	end
	local shots = if first then 1 else 2
	for i = 1, shots do
		local side = if shots == 1 then 0 else (if i == 1 then -1 else 1)
		local right = forgeFrame(cast).RightVector * side * 4.5
		shoot(cast, "Disc", 1.5, function()
			return forgeFrame(cast).Position
		end, hit * 0.45, hit, right + UP * 0.6, CYAN, Vector3.zero)
	end
	SoundPlayer.play(if first then "AegisTransform" else "AegisServo", cast.core)
	task.delay(hit * 0.45, function()
		SoundPlayer.play("AegisPulse", cast.core)
		hoop(forgeFrame(cast), 1, 3.6, CYAN, 0.25, 0)
	end)
	onHit(cast, function()
		pulse(cast.to, 2.3)
		local yaw = random(0, TAU)
		for i = 1, 2 do -- entaille en croix
			draw("Sweep", { color = CYAN }, 0.3, 0.05 * (i - 1), function(part, a, t)
				local lean = if i == 1 then 0.6 else -0.6
				put(
					part,
					"Sweep",
					CFrame.new(cast.to) * CFrame.Angles(0, yaw, lean) * CFrame.Angles(0, t * 12, 0),
					Vector3.new(3.6, 5 * (1 - a) + 0.1, 3.6) * (0.7 + 0.4 * outCubic(a)),
					a * a
				)
			end)
		end
		scraps({ "Chunk" }, cast.to, cast.ground.Y, 4, 6, 0.3)
	end)
end

-- Le lanceur quitte ses mains, se pose au-dessus de la cible, enferme une sphère de foudre et s'abat
local function forgeDrop(cast: Cast)
	local hit = cast.hit
	local origin = forgeFrame(cast).Position
	local function place(t: number): (Vector3, number)
		local go = outCubic(clamp01(t / (hit * 0.45)))
		local fall = clamp01((t - hit * 0.72) / (hit * 0.28)) ^ 3
		local top = cast.ground + UP * (7.5 - 6.6 * fall)
		return origin:Lerp(top, go) + UP * 2.5 * math.sin(math.pi * go), go
	end
	draw("Launcher", {}, hit, 0, function(part, _a, t)
		local at, go = place(t)
		local frame = forgeFrame(cast).Rotation * FLAT
		put(
			part,
			"Launcher",
			CFrame.new(at) * frame:Lerp(CFrame.identity, go) * CFrame.Angles(0, t * 9, 0),
			FORGE + 2.2 * go
		)
	end)
	draw("Net", { color = CYAN }, hit * 0.75, hit * 0.25, function(part, a, t)
		local at = place(t + hit * 0.25)
		put(part, "Net", CFrame.new(at) * CFrame.Angles(t * 3, t * 4, 0), 3 * grow(t, 0.15))
		part.Color = CYAN:Lerp(PALE, a)
	end)
	draw("Ball", { color = PALE }, hit * 0.75, hit * 0.25, function(part, a, t)
		put(part, "Ball", CFrame.new((place(t + hit * 0.25))), 3.8 * a, 0.15)
	end)
	for i = 1, amount(6) do
		bolt(hit * 0.55, hit * 0.4, function(t)
			local at = place(t + hit * 0.4)
			local angle = i / 6 * TAU + t * 4
			return at, at + flatAt(angle) * 4.4
		end, 2)
	end
	SoundPlayer.play("AegisCharge", cast.to)
	onHit(cast, function()
		local center, ground = cast.to, cast.ground
		pulse(center, 4.6)
		blast(center, ground.Y, 3)
		scraps({ "Disc", "Chunk", "Plate" }, center, ground.Y, 10, 12, 0.6)
		draw("Launcher", {}, 0.8, 0, function(part, a, t) -- l'anneau rebondit et s'efface
			local s = (FORGE + 2.2) * vanish(a, 0.45)
			local high = 0.9 + 2.2 * math.sin(math.pi * math.min(1, t / 0.5))
			put(part, "Launcher", CFrame.new(ground + UP * high) * CFrame.Angles(0.2 * t, t * 8, 0.3 * t), s)
		end)
		wave(ground, 2, 10, CYAN, 0.5, 0)
		wave(ground, 1, 7, DEEP, 0.6, 0.1)
		SoundPlayer.play("AegisShield", center)
		SoundPlayer.play("AegisBoom", center)
		CameraShake.impulse(center, 0.4, 48, 0.38)
	end)
end

-- ---------------------------------------------------------------- 3. SiegeCannon

local CANNON = 2.9

-- Canon au-dessus de l'épaule droite, pointé sur la cible
local function cannonFrame(cast: Cast): CFrame
	local frame = aim(cast.core.CFrame * Vector3.new(3.4, 4.2, -1.6), cast.to)
	return frame
end

-- Canon et ses six plaques. gap(i, t) : écart des plaques ; back(t) : recul
local function cannon(
	cast: Cast,
	life: number,
	gap: (number, number) -> number,
	back: (number) -> number,
	size: (number) -> number
)
	draw("Barrel", {}, life, 0, function(part, _a, t)
		put(part, "Barrel", cannonFrame(cast) * CFrame.new(0, 0, back(t)), CANNON * size(t))
	end)
	for i = 1, 6 do
		draw("Plate", {}, life, 0, function(part, _a, t)
			local away = gap(i, t)
			local frame = cannonFrame(cast) * CFrame.Angles(0, 0, (i - 0.5) / 6 * TAU)
			put(
				part,
				"Plate",
				frame * CFrame.new(0, 1.75 + away, back(t) + 0.5 + away * 0.4) * CFrame.Angles(away * 0.5, 0, 0),
				2 * size(t)
			)
		end)
	end
end

local function siegeBuild(cast: Cast)
	local hit = cast.hit
	local fired = hit * 0.72
	cannon(cast, cast.length + OVERLAP, function(i, t)
		return 9 * (1 - outCubic(clamp01((t - 0.03 * i) / (hit * 0.4))))
	end, function(t)
		return if t < fired then 0 else 1.8 * math.max(0, 1 - (t - fired) / 0.3)
	end, function(t)
		return grow(t, hit * 0.3)
	end)
	local function mouth(): Vector3
		return cannonFrame(cast) * Vector3.new(0, 0, -CANNON * 1.1)
	end
	draw("Ball", { color = CYAN }, fired - hit * 0.35, hit * 0.35, function(part, a, t) -- charge à la bouche
		put(part, "Ball", CFrame.new(mouth()), 2.2 * a * (1 + 0.1 * math.sin(t * 60)), 0.1)
		part.Color = CYAN:Lerp(PALE, a)
	end)
	draw("Net", { color = CYAN }, hit - fired, fired, function(part, a, t) -- boulet
		put(part, "Net", CFrame.new(mouth():Lerp(cast.to, a)) * CFrame.Angles(t * 12, t * 15, 0), 1.3)
	end)
	draw("Ball", { color = PALE }, hit - fired, fired, function(part, a)
		put(part, "Ball", CFrame.new(mouth():Lerp(cast.to, a)), 1.9)
	end)
	rod(hit - fired + 0.2, fired, CYAN, function(_a, t)
		local flight = math.max(0.04, hit - fired)
		return mouth():Lerp(cast.to, clamp01((t - 0.14) / flight)), mouth():Lerp(cast.to, clamp01(t / flight))
	end, function(a)
		return 1.1 * vanish(a, 0.5)
	end)
	SoundPlayer.play("AegisTransform", cast.core)
	task.delay(fired, function()
		SoundPlayer.play("AegisRail", cast.core)
		star(mouth(), 3, CYAN, 0.2)
		hoop(cannonFrame(cast) * CFrame.new(0, 0, -CANNON), 0.8, 3.2, CYAN, 0.28, 0)
	end)
	onHit(cast, function()
		pulse(cast.to, 2.4)
		blast(cast.to, cast.ground.Y, 2)
	end)
end

local function siegeMissiles(cast: Cast)
	local hit = cast.hit
	cannon(cast, cast.length + OVERLAP, function(_i, t) -- les plaques s'écartent : lance-missiles, puis se replient
		return 1.1 * grow(t, 0.12) * vanish(clamp01(t / cast.length), 0.6)
	end, function(t)
		return 0.35 * math.abs(math.sin(t * 24)) * (1 - clamp01(t / (hit * 0.6)))
	end, function(t)
		return vanish(clamp01(t / (cast.length + OVERLAP)), 0.75)
	end)
	local count = amount(8)
	for i = 1, count do
		local angle = i / count * TAU
		local frame = cannonFrame(cast)
		local out = frame.RightVector * math.cos(angle) + frame.UpVector * math.abs(math.sin(angle))
		local start = hit * 0.45 * (i - 1) / count
		local goal = Vector3.new(random(-1.4, 1.4), random(-0.8, 1), random(-1.4, 1.4))
		shoot(cast, "Missile", 0.85, function()
			return cannonFrame(cast) * Vector3.new(math.cos(angle) * 1.8, math.sin(angle) * 1.8, -1.5)
		end, start, hit * (0.82 + 0.18 * i / count), out * random(3.5, 6), ORANGE, goal)
		task.delay(start, function()
			SoundPlayer.play("AegisMissile", cast.core)
		end)
		task.delay(hit * (0.82 + 0.18 * i / count), function()
			fire(cast.to + goal, random(1, 1.7), 0.45, 0)
		end)
	end
	onHit(cast, function()
		blast(cast.to, cast.ground.Y, 3)
		wave(cast.ground, 1, 7, ORANGE, 0.45, 0)
		SoundPlayer.play("AegisWreck", cast.to)
	end)
end

-- Douze alvéoles autour de la cible (sommets d'un icosaèdre)
local CELLS: { Vector3 } = {}
do
	local golden = (1 + math.sqrt(5)) / 2
	for _, a in { -1, 1 } do
		for _, b in { -golden, golden } do
			table.insert(CELLS, Vector3.new(0, a, b).Unit)
			table.insert(CELLS, Vector3.new(a, b, 0).Unit)
			table.insert(CELLS, Vector3.new(b, 0, a).Unit)
		end
	end
end

local function facing(center: Vector3, out: Vector3): CFrame
	return lookAlong(center, out) * CFrame.Angles(-math.pi / 2, 0, 0) -- UpVector vers l'extérieur
end

local SHIELD = 3.6

local function siegeShield(cast: Cast)
	local hit = cast.hit
	for i, out in CELLS do
		draw("Hex", {}, hit, 0, function(part, _a, t)
			local close = outCubic(clamp01((t - 0.015 * i) / (hit * 0.45)))
			local crush = clamp01((t - hit * 0.7) / (hit * 0.3)) ^ 2
			local r = 11 - (11 - SHIELD) * close - 0.9 * crush
			local turned = (CFrame.Angles(0, (1 - close) * 2 + crush, 0) * out)
			put(part, "Hex", facing(cast.to + turned * r, turned), Vector3.new(1.75, 1.6, 1.75) * grow(t, 0.12))
		end)
	end
	draw("Net", { color = CYAN }, hit * 0.6, hit * 0.4, function(part, a, t)
		put(part, "Net", CFrame.new(cast.to) * CFrame.Angles(0, t * 3, 0), SHIELD * (1.06 - 0.2 * a * a))
		part.Color = CYAN:Lerp(PALE, a)
	end)
	draw("Ball", { color = ORANGE }, hit * 0.45, hit * 0.55, function(part, a) -- l'explosion enfle, retenue dedans
		put(part, "Ball", CFrame.new(cast.to), 5 * a, 0.2)
		part.Color = ORANGE:Lerp(FLASH, a)
	end)
	SoundPlayer.play("AegisShield", cast.to)
	task.delay(hit * 0.45, function()
		SoundPlayer.play("AegisServo", cast.to)
	end)
	onHit(cast, function()
		local center, floor = cast.to, cast.ground.Y
		blast(center, floor, 4.8)
		pulse(center, 3.4)
		for i, out in CELLS do
			local at =
				tossed(center + out * 2, floor + 0.4, Vector3.new(out.X, 0, out.Z) * random(9, 15), 13 + 9 * out.Y)
			local spin = anywhere() * 8
			draw("Hex", {}, random(0.7, 1.05), 0, function(part, a, t)
				local turn = math.min(t, 0.8)
				put(
					part,
					"Hex",
					CFrame.new(at(t)) * CFrame.Angles(spin.X * turn, spin.Y * turn + i, spin.Z * turn),
					1.5 * vanish(a, 0.5)
				)
			end)
		end
		wave(cast.ground, 1.5, 10, ORANGE, 0.5, 0)
		wave(cast.ground, 1, 7.5, CYAN, 0.55, 0.08)
		SoundPlayer.play("AegisBoom", center)
		SoundPlayer.play("AegisWreck", center)
		CameraShake.impulse(center, 0.42, 50, 0.4)
	end)
end

-- ---------------------------------------------------------------- 4. OrbitalStrike

local SITE = 6

-- Mire au sol : cercles cyan dans un sens, repères orange dans l'autre
local function target(cast: Cast, life: number, size: (number) -> number, spin: number)
	draw("Reticle", { color = CYAN }, life, 0, function(part, _a, t)
		local r = math.max(0.02, size(t))
		put(
			part,
			"Reticle",
			CFrame.new(cast.ground + UP * 0.24) * CFrame.Angles(0, os.clock() * spin, 0),
			Vector3.new(r, 2.5, r)
		)
	end)
	draw("Marks", { color = ORANGE }, life, 0, function(part, _a, t)
		local r = math.max(0.02, size(t) * 1.04)
		put(
			part,
			"Marks",
			CFrame.new(cast.ground + UP * 0.3) * CFrame.Angles(0, -os.clock() * spin * 1.4, 0),
			Vector3.new(r, 2.5, r)
		)
	end)
end

local function orbitalMark(cast: Cast)
	local hit = cast.hit
	target(cast, cast.length + OVERLAP, function(t)
		return SITE * (1 + 0.9 * (1 - outCubic(clamp01(t / (hit * 0.6))))) * math.min(1, t / 0.08)
	end, 1.2)
	rod(hit, 0, ORANGE, function() -- pointeur laser
		return muzzle(cast), cast.to
	end, function(_a, t)
		return 0.1 + 0.05 * math.sin(t * 50)
	end)
	for i = 1, 4 do -- quatre balises tombent aux coins de la mire
		local out = flatAt(i / 4 * TAU + math.pi / 4)
		draw("Cube", {}, cast.length + OVERLAP - hit * 0.3, hit * 0.3, function(part, _a, t)
			local fall = clamp01(t / (hit * 0.5)) ^ 2
			local at = cast.ground + out * SITE * 0.9 + UP * (0.9 + 16 * (1 - fall))
			put(part, "Cube", CFrame.new(at) * CFrame.Angles((1 - fall) * 4, i, 0), 0.9)
		end)
	end
	SoundPlayer.play("AegisLock", cast.to)
	onHit(cast, function()
		for i = 1, 4 do
			local at = cast.ground + flatAt(i / 4 * TAU + math.pi / 4) * SITE * 0.9
			sparks(at + UP * 0.5, 4, 2.5, true)
			bolt(0.3, 0, function()
				return at + UP, cast.to
			end, 1.6)
		end
		pulse(cast.to, 1.9)
		SoundPlayer.play("AegisServo", cast.ground)
	end)
end

-- Balises de la mire, déjà posées ; lift : hauteur
local function beacons(cast: Cast, life: number, reach: (number) -> number, lift: (number) -> number)
	for i = 1, 4 do
		draw("Cube", {}, life, 0, function(part, _a, t)
			local angle = i / 4 * TAU + math.pi / 4
			local at = cast.ground + flatAt(angle) * reach(t) + UP * (0.9 + lift(t))
			put(part, "Cube", CFrame.new(at) * CFrame.Angles(0, i + t * 4, 0), 0.9)
		end)
	end
end

-- Dôme alvéolé : le centre du maillage est à mi-hauteur
local function dome(part: BasePart, ground: Vector3, radius: number, clear: number?)
	put(part, "DomeNet", CFrame.new(ground + UP * radius * 0.5), radius, clear)
end

local function orbitalDome(cast: Cast)
	local hit = cast.hit
	target(cast, cast.length + OVERLAP, function()
		return SITE
	end, 2)
	beacons(cast, cast.length + OVERLAP, function()
		return SITE * 0.9
	end, function(t)
		return 2.2 * outCubic(clamp01(t / hit))
	end)
	draw("DomeNet", { color = CYAN }, cast.length + OVERLAP, 0, function(part, _a, t)
		dome(part, cast.ground, SITE * 0.86 * math.max(0.02, grow(t, hit * 0.6)))
		part.Color = CYAN:Lerp(PALE, 0.3 + 0.3 * math.sin(t * 22))
	end)
	draw("Ball", { color = DEEP }, cast.length + OVERLAP, 0, function(part, _a, t)
		put(part, "Ball", CFrame.new(cast.ground), 2 * SITE * 0.84 * math.max(0.02, grow(t, hit * 0.6)), 0.82)
	end)
	for i = 1, 4 do -- les balises alimentent le dôme
		bolt(cast.length, hit * 0.2, function()
			local out = flatAt(i / 4 * TAU + math.pi / 4)
			return cast.ground + out * SITE * 0.9 + UP * 2.4, cast.ground + UP * SITE * 0.86
		end, 1.3)
	end
	SoundPlayer.play("AegisShield", cast.ground)
	onHit(cast, function()
		pulse(cast.to, 2.8)
		crackle(cast.ground + UP * 2.5, 4.5, 7, 0.35)
		wave(cast.ground, 1, SITE, CYAN, 0.4, 0)
	end)
end

local function orbitalStrike(cast: Cast)
	local hit = cast.hit
	target(cast, hit, function(t)
		return SITE * (1 - 0.45 * clamp01(t / hit) ^ 2)
	end, 5)
	beacons(cast, hit, function(t)
		return SITE * (0.9 - 0.4 * clamp01(t / hit) ^ 2)
	end, function(t)
		return 2.2 + 2.5 * clamp01(t / hit)
	end)
	draw("DomeNet", { color = CYAN }, hit, 0, function(part, a)
		dome(part, cast.ground, SITE * 0.86 * (1 - 0.3 * a * a))
		part.Color = CYAN:Lerp(ORANGE, a)
	end)
	local fall = hit * 0.55 -- un cube géant tombe du ciel, enflammé
	draw("Cube", {}, hit - fall, fall, function(part, a, t)
		local at = cast.ground + UP * (2.5 + 42 * (1 - a * a)) + Vector3.new(6, 0, 4) * (1 - a)
		put(part, "Cube", CFrame.new(at) * CFrame.Angles(t * 7, t * 5, 0), 2.6)
	end)
	rod(hit - fall + 0.15, fall, ORANGE, function(_a, t)
		local k = clamp01(t / (hit - fall))
		local late = clamp01((t - 0.15) / (hit - fall))
		local function at(a: number): Vector3
			return cast.ground + UP * (2.5 + 42 * (1 - a * a)) + Vector3.new(6, 0, 4) * (1 - a)
		end
		return at(late), at(k)
	end, function(a)
		return 3 * vanish(a, 0.7)
	end)
	SoundPlayer.play("AegisCharge", cast.ground)
	task.delay(fall, function()
		SoundPlayer.play("AegisMissile", cast.to)
	end)
	onHit(cast, function()
		local center, ground = cast.to, cast.ground
		blast(center, ground.Y, 5.4)
		local count = amount(9) -- couronne de feu
		for i = 1, count do
			local out = flatAt(i / count * TAU + random(-0.2, 0.2))
			fire(ground + out * random(3, 5) + UP, random(1.3, 2.1), random(0.5, 0.8), 0.04 + 0.01 * i)
		end
		for i = 1, amount(7) do -- colonne
			fire(ground + UP * (1 + 1.5 * i), 2.6 - 0.2 * i, 0.7, 0.035 * i)
		end
		draw("Crater", {}, 1.7, 0, function(part, a, t) -- le cratère reste un instant
			local s = SITE * 1.05 * grow(t, 0.16)
			local out = vanish(a, 0.75)
			put(part, "Crater", CFrame.new(ground + UP * (0.1 - 0.7 * (1 - out))), Vector3.new(s, 4.5, s))
		end)
		scraps({ "Cube", "Chunk", "Plate", "Hex" }, center, ground.Y, 16, 14, 0.8)
		crackle(ground + UP * 1.5, 6, 10, 0.7)
		wave(ground, 2, 10, ORANGE, 0.5, 0)
		wave(ground, 1, 8, CYAN, 0.6, 0.1)
		SoundPlayer.play("AegisBoom", center)
		SoundPlayer.play("AegisWreck", center)
		CameraShake.impulse(center, 0.48, 52, 0.45)
	end)
end

-- ---------------------------------------------------------------- 5. CoreOverload

-- Réacteur ouvert devant le torse, entouré de deux anneaux
local function openCore(cast: Cast, life: number, size: (number) -> number)
	draw("Core", {}, life, 0, function(part, _a, t)
		local now = os.clock()
		put(
			part,
			"Core",
			CFrame.new(reactor(cast)) * CFrame.Angles(now * 2.4, now * 3.6, 0),
			1.35 * math.max(0.02, size(t))
		)
	end)
	for i = 1, 2 do
		draw("Launcher", {}, life, 0, function(part, _a, t)
			local now = os.clock()
			local frame = aim(reactor(cast), cast.to)
			local s = (1.8 + 0.7 * i) * math.max(0.02, size(t))
			put(
				part,
				"Launcher",
				frame * FLAT * CFrame.Angles(0.5 * math.sin(now * 3 + i * 2), now * (if i == 1 then 5 else -4), 0),
				s
			)
		end)
	end
end

-- Rayon : cœur clair, gaine bleue, éclairs enroulés. reach(t), wide(t)
local function ray(cast: Cast, life: number, delay: number, reach: (number) -> number, wide: (number) -> number)
	local function ends(t: number): (Vector3, Vector3)
		local from = reactor(cast)
		return from, from:Lerp(cast.to, reach(t))
	end
	rod(life, delay, PALE, function(_a, t)
		return ends(t)
	end, function(_a, t)
		return 0.75 * wide(t) * (1 + 0.14 * math.sin(t * 70))
	end)
	draw("Rod", { color = CYAN }, life, delay, function(part, _a, t)
		local from, to = ends(t)
		local path = to - from
		local w = 1.7 * wide(t) * (1 + 0.1 * math.sin(t * 46))
		if path.Magnitude < 0.05 or w < 0.02 then
			part.Transparency = 1
			return
		end
		put(
			part,
			"Rod",
			lookAlong((from + to) / 2, path) * CFrame.Angles(0, math.pi / 2, 0),
			Vector3.new(path.Magnitude, w, w),
			0.55
		)
	end)
	local steps = if isFull() then 5 else 3
	for i = 1, steps do -- éclairs le long du rayon
		for side = -1, 1, 2 do
			bolt(life, delay, function(t)
				local from, to = ends(t)
				local frame = aim(from, to)
				local function on(k: number): Vector3
					local angle = k * 11 - t * 13 + (if side == 1 then math.pi else 0)
					return from:Lerp(to, k)
						+ (frame.RightVector * math.cos(angle) + frame.UpVector * math.sin(angle)) * 1.15 * wide(t)
				end
				return on((i - 1) / steps), on(i / steps)
			end, 1.5)
		end
	end
end

local function overloadOpen(cast: Cast)
	local hit = cast.hit
	local fired = hit * 0.72
	openCore(cast, cast.length + OVERLAP, function(t)
		return grow(t, hit * 0.45)
	end)
	for i = 1, amount(12) do -- lumière aspirée
		local out, far = anywhere(), random(4, 7)
		draw("Block", { color = CYAN }, random(0.25, 0.4), fired * random(0, 0.7), function(part, a, t)
			local at = reactor(cast) + out * far * (1 - a * a)
			put(part, "Block", CFrame.new(at) * CFrame.Angles(t * 8, i, t * 6), 0.3 * math.sin(math.pi * a) + 0.02)
		end)
	end
	ray(cast, cast.length + OVERLAP - fired, fired, function(t)
		return clamp01(t / math.max(0.04, hit - fired))
	end, function(t)
		return 0.8 * grow(t, 0.1)
	end)
	SoundPlayer.play("AegisTransform", cast.core)
	SoundPlayer.play("AegisCharge", cast.core)
	task.delay(fired, function()
		SoundPlayer.play("AegisRail", cast.core)
	end)
	onHit(cast, function()
		pulse(cast.to, 2.4)
		scraps({ "Chunk" }, cast.to, cast.ground.Y, 5, 7, 0.35)
	end)
end

local function overloadHold(cast: Cast)
	local hit = cast.hit
	openCore(cast, cast.length + OVERLAP, function()
		return 1
	end)
	ray(cast, cast.length + OVERLAP, 0, function()
		return 1
	end, function(t)
		return 0.8 + 0.5 * clamp01(t / hit)
	end)
	for i = 1, 3 do -- anneaux de pression qui courent le long du rayon
		draw("Halo", { color = CYAN }, hit, 0.09 * i, function(part, a)
			local frame, far = aim(reactor(cast), cast.to)
			local r = 1.3 + 1.6 * a
			put(part, "Halo", frame * CFrame.new(0, 0, -far * a), Vector3.new(r, r, 5), 0.2 * a)
		end)
	end
	for i = 1, amount(5) do -- la cible grésille
		task.delay(cast.length * i / 5, function()
			sparks(cast.to, 4, 3.5, i % 2 == 0)
		end)
	end
	SoundPlayer.play("AegisZap", cast.core)
	onHit(cast, function()
		pulse(cast.to, 3)
		blast(cast.to, cast.ground.Y, 1.8)
	end)
end

local function overloadCross(cast: Cast)
	local hit = cast.hit
	local cut = hit * 0.62
	openCore(cast, cast.length, function(t)
		return (1 + 0.5 * clamp01(t / cut)) * vanish(clamp01(t / cast.length), 0.7)
	end)
	ray(cast, cut, 0, function()
		return 1
	end, function(t)
		return 1.3 + 1.1 * (t / cut) ^ 2 - 2.2 * clamp01((t / cut - 0.85) / 0.15)
	end)
	draw("Ball", { color = CYAN }, hit, 0, function(part, a)
		put(part, "Ball", CFrame.new(cast.to), 1 + 4 * a * a, 0.3)
		part.Color = CYAN:Lerp(PALE, a)
	end)
	for i = 1, 3 do -- trois croissants se referment en étoile
		draw("Sweep", { color = CYAN }, 0.36, cut + (hit - cut) * 0.3 * (i - 1), function(part, a, t)
			local frame = CFrame.new(cast.to) * CFrame.Angles(0, i * 2.1, 0) * CFrame.Angles(0, 0, 0.5 * (i - 2))
			local s = 5.2 * (0.6 + 0.5 * outCubic(a))
			put(part, "Sweep", frame * CFrame.Angles(0, -t * 11, 0), Vector3.new(s, 7 * (1 - a) + 0.1, s), a * a)
			part.Color = PALE:Lerp(CYAN, clamp01(a * 2))
		end)
	end
	SoundPlayer.play("AegisCharge", cast.to)
	onHit(cast, function()
		local center, ground = cast.to, cast.ground
		for i = 1, 4 do -- croix de lumière
			local out = if i <= 2 then flatAt(i * math.pi + 0.6) else flatAt(i * math.pi + 0.6 + math.pi / 2)
			rod(0.45, 0, if i <= 2 then PALE else CYAN, function(a)
				return center, center + (out + UP * 0.12) * 11 * outCubic(a)
			end, function(a)
				return 1.3 * (1 - a) ^ 1.5
			end)
		end
		rod(0.5, 0, PALE, function(a)
			return ground, ground + UP * 18 * outCubic(a)
		end, function(a)
			return 2.4 * (1 - a) ^ 1.5
		end)
		pulse(center, 5)
		blast(center, ground.Y, 4)
		draw("Net", { color = CYAN }, 0.45, 0, function(part, a, t)
			put(part, "Net", CFrame.new(center) * CFrame.Angles(0, t * 4, 0), 2 + 5 * outCubic(a), a * a)
		end)
		scraps({ "Plate", "Chunk", "Cube" }, center, ground.Y, 12, 13, 0.7)
		wave(ground, 2, 10, CYAN, 0.5, 0)
		wave(ground, 1, 7, ORANGE, 0.55, 0.08)
		SoundPlayer.play("AegisBoom", center)
		SoundPlayer.play("AegisWreck", center)
		CameraShake.impulse(center, 0.44, 50, 0.42)
	end)
end

-- ---------------------------------------------------------------- Entrée

local BEATS: { [string]: { (Cast) -> () } } = {
	CubeSalvo = { salvo, salvo, salvoCage },
	DiscForge = { forge, forge, forge, forgeDrop },
	SiegeCannon = { siegeBuild, siegeMissiles, siegeShield },
	OrbitalStrike = { orbitalMark, orbitalDome, orbitalStrike },
	CoreOverload = { overloadOpen, overloadHold, overloadCross },
}

function AegisAttackFx.play(cast: Cast)
	local beats = BEATS[cast.combo]
	local beat = if beats then beats[cast.beat] else nil
	if beat == nil then
		return
	end
	table.insert(casts, cast)
	areaRing(cast)
	beat(cast)
end

-- Au repos (IdleMotion). Scan : un balayage au sol. Deploy : arcs autour de lui. Guard : un bouclier alvéolé.
function AegisAttackFx.flourish(gesture: string, core: BasePart, floor: number)
	if QualityManager.getLevel() == "minimal" then
		return
	end
	local center = core.Position
	local ground = Vector3.new(center.X, floor, center.Z)
	light(center, CYAN, 10, 0.8, 0.7)
	if gesture == "Scan" then
		draw("Reticle", { color = CYAN }, 1.6, 0, function(part, a, t)
			local r = 5.6 * outCubic(clamp01(a * 2)) * vanish(a, 0.65)
			put(part, "Reticle", CFrame.new(ground + UP * 0.25) * CFrame.Angles(0, t, 0), Vector3.new(r, 2, r))
		end)
	elseif gesture == "Guard" then
		draw("Net", { color = CYAN }, 1.9, 0, function(part, a, t)
			local r = 6.4 * grow(t, 0.3)
			put(
				part,
				"Net",
				CFrame.new(ground + UP * 4.8) * CFrame.Angles(0, t * 0.6, 0),
				r,
				0.35 + 0.65 * clamp01((a - 0.7) / 0.3)
			)
		end)
	else
		crackle(center, 5, 7, 0.5)
		wave(ground, 1, 5.5, CYAN, 0.7, 0)
		sparks(center - core.CFrame.LookVector * 3, 8, 5, false)
	end
end

-- Étincelle qui s'échappe d'une lame
function AegisAttackFx.ember(limb: BasePart)
	if not isFull() then
		return
	end
	local size = limb.Size
	local from = limb.CFrame
		* Vector3.new(random(-0.4, 0.4) * size.X, random(-0.3, 0.4) * size.Y, random(-0.2, 0.4) * size.Z)
	local phase, edge = random(0, TAU), random(0.12, 0.24)
	local color = if math.random() < 0.2 then ORANGE else CYAN
	draw("Block", { color = color }, random(0.8, 1.5), 0, function(part, a, t)
		local sway = Vector3.new(0.3 * math.sin(3 * t + phase), 1.4 * t, 0.3 * math.cos(2.4 * t + phase))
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
function AegisAttackFx.warm(root: BasePart)
	local part = pool.loose("Chunk")
	part.Size = Vector3.one * 0.5
	part.CFrame = root.CFrame
	task.delay(WARM_TIME, function()
		part:Destroy()
	end)
end

return table.freeze(AegisAttackFx)
