--!strict
-- SporeAttackFx : les cinq attaques longues de Spore-Sovereign (AttackConfig.COMBOS), d'après les planches du porteur. Local et
-- décoratif : cible, instant des dégâts et choix de l'attaque viennent du serveur (BattleShot).
-- - Braid : une tresse de racines jaillit de son cœur, des poches de spores la remontent, puis elle éclate de bout en bout.
-- - FairyRing : le sol se fissure, un rond de sorcière pousse autour de la cible, puis un nuage-champignon en jaillit.
-- - SporeBomb : une spore géante lancée en cloche se colle à la cible, enfle, éclate et sème de petites bombes.
-- - Swarm : des champignons volants tournent au-dessus de la cible, font pleuvoir des spores, piquent, puis fondent tous sur elle.
-- - Bloom : des racines se referment en bourgeon sur la cible, l'étouffent, puis un champignon géant fait tout voler en éclats.
-- Chaque coup dessine sa part et déborde un peu sur le suivant ; une attaque interrompue s'éteint seule.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CameraShake = require(script.Parent.CameraShake)
local NexusAttackFx = require(script.Parent.NexusAttackFx)
local PiecePool = require(script.Parent.PiecePool)
local QualityManager = require(script.Parent.QualityManager)
local SoundPlayer = require(script.Parent.SoundPlayer)
local SporeFxData = require(ReplicatedStorage.Shared.Config.SporeFxData)

type Cast = NexusAttackFx.Cast

local TAU = 2 * math.pi
local UP = Vector3.yAxis
local FLAT = CFrame.Angles(math.pi / 2, 0, 0) -- cercle couché au sol
local HALF_TURN = CFrame.Angles(0, math.pi, 0) -- l'importeur a tourné les maillages : pointe des racines vers -Z
local WARM_TIME = 20 -- s
local OVERLAP = 0.14 -- s : un coup déborde sur le suivant, jamais de trou

-- Neon éclaircit beaucoup : teintes assombries d'avance
local PALE = Color3.fromRGB(214, 244, 130)
local LIME = Color3.fromRGB(98, 178, 10)
local MINT = Color3.fromRGB(28, 168, 128)
local VIOLET = Color3.fromRGB(92, 44, 190)
local BARK = Color3.fromRGB(48, 38, 52)

local pool = PiecePool.new("SporeAttackFx", SporeFxData, { full = 420, low = 170, minimal = 80 })
local draw, amount = pool.draw, pool.amount

local function put(part: BasePart, kind: string, frame: CFrame, scale: number | Vector3, clear: number?)
	pool.put(part, kind, if kind == "Root" then frame * HALF_TURN else frame, scale, clear)
end

local SporeAttackFx = {}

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

-- Cœur de spores, devant le torse
local function heart(core: BasePart): Vector3
	return core.Position + core.CFrame.LookVector * 0.8
end

-- Dessus du chapeau
local function crown(cast: Cast): Vector3
	return cast.core.Position + cast.core.CFrame.UpVector * 6.5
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

-- Bouffée : gonfle vite, monte en roulant, puis se dégonfle
local function puff(kind: string, from: Vector3, drift: Vector3, size: number, life: number, delay: number)
	local turn = CFrame.Angles(random(0, TAU), random(0, TAU), 0)
	local spin = random(-1.5, 1.5)
	draw(kind, {}, life, delay, function(part, a)
		local s = size * outCubic(clamp01(a / 0.3)) * vanish(a, 0.4)
		put(part, kind, CFrame.new(from + drift * outCubic(a)) * CFrame.Angles(0, spin * a, 0) * turn, s)
	end)
end

-- Couronne de bouffées qui s'ouvre au ras du sol ou en l'air
local function cloud(center: Vector3, radius: number, count: number, rise: number, delay: number)
	local total = amount(count)
	for i = 1, total do
		local out = flatAt(i / total * TAU + random(-0.3, 0.3))
		puff(
			if i % 3 == 0 then "Haze" else "Puff",
			center + out * radius * 0.3,
			out * radius * random(0.5, 0.9) + UP * rise * random(0.4, 1),
			radius * random(0.32, 0.5),
			random(0.55, 0.85),
			delay
		)
	end
end

-- Spores qui s'échappent, ralentissent et flottent
local function spores(center: Vector3, count: number, reach: number, delay: number)
	for i = 1, amount(count) do
		local direction, far, edge = anywhere(), reach * random(0.4, 1.1), random(0.14, 0.34)
		local color = if i % 4 == 0 then VIOLET elseif i % 5 == 0 then MINT else LIME
		local sway = random(0, TAU)
		draw("Block", { color = color }, random(0.7, 1.25), delay, function(part, a, t)
			local at = center
				+ direction * far * outCubic(clamp01(a * 1.4))
				+ Vector3.new(0.4 * math.sin(3 * t + sway), 1.1 * a, 0.4 * math.cos(3 * t + sway))
			put(part, "Block", CFrame.new(at) * CFrame.Angles(t * 3, t * 2, sway), edge * vanish(a, 0.45))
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

-- Chapeaux, morceaux de bois et champignons projetés
local function scraps(kinds: { string }, center: Vector3, floor: number, count: number, out: number, size: number)
	local total = amount(count)
	for i = 1, total do
		local kind = kinds[(i - 1) % #kinds + 1]
		local flat = flatAt(i / total * TAU + random(-0.4, 0.4)) * out * random(0.6, 1.4)
		local at = tossed(center, floor + size * 0.3, flat, random(15, 29))
		local spin, s = anywhere() * 9, size * random(0.7, 1.25)
		draw(kind, { color = BARK, dark = true }, random(0.65, 1), 0, function(part, a, t)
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

-- Champignon qui pousse au sol, pied en `base`
local function sprout(base: Vector3, size: number, lean: CFrame, life: number, delay: number)
	local yaw = CFrame.Angles(0, random(0, TAU), 0)
	draw("Mushroom", {}, life, delay, function(part, a, t)
		local s = size * grow(t, 0.16) * vanish(a, 0.7)
		put(part, "Mushroom", CFrame.new(base) * lean * yaw * CFrame.new(0, s, 0), s)
	end)
end

-- Racines lumineuses au ras du sol
local function crackle(at: () -> Vector3, radius: number, open: number, life: number)
	local yaw = CFrame.Angles(0, random(0, TAU), 0)
	draw("Crackle", {}, life, 0, function(part, a, t)
		local r = radius * outCubic(clamp01(t / math.max(0.02, open))) * vanish(a, 0.75)
		put(part, "Crackle", CFrame.new(at() + UP * 0.12) * yaw, Vector3.new(r, 2, r))
	end)
end

-- Éclatement : éclair, nuage qui se déroule, chapeaux qui volent, spores qui restent en l'air
local function burst(center: Vector3, floor: number, radius: number)
	draw("Ball", { color = PALE }, 0.14, 0, function(part, a)
		put(part, "Ball", CFrame.new(center), radius * (0.8 + 0.9 * a) * vanish(a, 0.5), 0.1)
	end)
	star(center, radius * 1.5, LIME, 0.28)
	puff("Puff", center, UP * radius * 0.4, radius * 0.75, 0.6, 0)
	cloud(center, radius * 1.3, 3 + radius * 1.6, radius * 0.7, 0.02)
	scraps({ "Cap", "Seed", "Log" }, center, floor, 2 + radius * 2, 2.4 * radius, 0.22 + radius * 0.09)
	spores(center, 6 + radius * 3, radius * 1.7, 0)
	light(center, LIME, 10 + radius * 3, 2.4, 0.45)
	SoundPlayer.play("SporeSplat", center)
end

-- Cercle au sol qui s'arrête sur le bord exact de la zone touchée
local function areaRing(cast: Cast)
	if cast.area <= 0 then
		return
	end
	onHit(cast, function()
		local frame = CFrame.new(cast.ground + UP * 0.3) * FLAT
		draw("Halo", { color = LIME }, 0.5, 0, function(part, a)
			local r = cast.area * outCubic(math.min(1, a * 1.8))
			put(part, "Halo", frame, Vector3.new(r, r, 4), clamp01((a - 0.55) / 0.45))
		end)
	end)
end

-- ---------------------------------------------------------------- 1. Braid

local BRAID_WIDE = 1.7

-- Tresse entre le cœur et la cible. reach(t) : part du trajet couverte ; size(k, t) : grosseur à la hauteur k (0..1)
local function braid(cast: Cast, life: number, reach: (number) -> number, size: (number, number) -> number)
	local tiles = 5 -- torsades longues : plus serrées, la tresse ressemble à un ressort
	for i = 1, tiles do
		local middle = (i - 0.5) / tiles
		draw("Braid", {}, life, 0, function(part, _a, t)
			local frame, distance = aim(heart(cast.core), cast.to)
			local shown = clamp01(reach(t) * tiles - (i - 1))
			if shown <= 0 then
				part.Transparency = 1
				return
			end
			local long = distance / tiles
			local r = BRAID_WIDE * size(middle, t) * (0.35 + 0.65 * shown)
			put(
				part,
				"Braid",
				frame * CFrame.new(0, 0, -(i - 1 + 0.5 * shown) * long) * CFrame.Angles(0, 0, os.clock() * 2.5),
				Vector3.new(r, r, long / 2 * shown)
			)
		end)
	end
	-- Sève lumineuse au milieu des racines
	draw("Rod", { color = LIME }, life, 0, function(part, _a, t)
		local frame, distance = aim(heart(cast.core), cast.to)
		local long = distance * clamp01(reach(t))
		local w = BRAID_WIDE * 0.6 * size(1, t) -- disparaît dès que la tresse éclate
		put(
			part,
			"Rod",
			frame * CFrame.new(0, 0, -long / 2) * CFrame.Angles(0, math.pi / 2, 0),
			Vector3.new(long, w, w)
		)
	end)
end

-- Poche de spores qui file le long de la tresse et arrive avec les dégâts
local function sap(cast: Cast, size: number, delay: number)
	local travel = cast.hit - delay
	draw("Pod", {}, travel, delay, function(part, a, t)
		local frame, distance = aim(heart(cast.core), cast.to)
		local s = size * (1 + 0.15 * math.sin(t * 40))
		put(part, "Pod", frame * CFrame.new(0, 0, -distance * a * a) * CFrame.Angles(t * 6, 0, t * 9), s)
	end)
end

local function braidGrow(cast: Cast)
	local fire = cast.hit * 0.45
	draw("Pod", {}, cast.length, 0, function(part, a, t) -- la gousse d'où elle sort
		local s = 1.7 * grow(t, fire) * vanish(a, 0.7)
		put(part, "Pod", CFrame.new(heart(cast.core)) * CFrame.Angles(t * 2, t * 5, 0), s)
	end)
	for i = 1, amount(9) do -- spores aspirées
		local direction, far = anywhere(), random(3, 6)
		draw("Seed", {}, fire * random(0.7, 1.1), 0, function(part, a)
			put(
				part,
				"Seed",
				CFrame.new(heart(cast.core) + direction * far * (1 - a * a)) * CFrame.Angles(a * 6, i, 0),
				0.35 * math.sin(math.pi * a)
			)
		end)
	end
	braid(cast, cast.length + OVERLAP, function(t)
		return clamp01((t - fire) / (cast.hit - fire))
	end, function()
		return 1
	end)
	SoundPlayer.play("SporeGurgle", cast.core)
	task.delay(fire, function()
		SoundPlayer.play("SporeRoots", cast.core)
	end)
	onHit(cast, function()
		burst(cast.to, cast.ground.Y, 2.2)
		crackle(function()
			return cast.ground
		end, 4, 0.12, 0.8)
	end)
end

local function braidFeed(cast: Cast)
	sap(cast, 1.35, 0)
	sap(cast, 0.95, cast.hit * 0.3)
	braid(cast, cast.length + OVERLAP, function()
		return 1
	end, function(k, t)
		-- un renflement suit la poche
		local at = clamp01(t / cast.hit) ^ 2
		return 1.05 + 0.75 * math.max(0, 1 - math.abs(k - at) * 5)
	end)
	for i = 1, amount(6) do -- champignons qui poussent sur la tresse
		local k, angle = i / (amount(6) + 1), i * 2.4
		draw("Mushroom", {}, cast.length + OVERLAP, 0.03 * i, function(part, _a, t)
			local frame, distance = aim(heart(cast.core), cast.to)
			local s = 0.62 * grow(t, 0.16)
			put(
				part,
				"Mushroom",
				frame
					* CFrame.new(0, 0, -distance * k)
					* CFrame.Angles(0, 0, angle)
					* CFrame.new(0, BRAID_WIDE * 0.85 + s, 0),
				s
			)
		end)
	end
	SoundPlayer.play("SporeGurgle", cast.core)
	onHit(cast, function()
		burst(cast.to, cast.ground.Y, 2.8)
	end)
end

local function braidBurst(cast: Cast)
	sap(cast, 2, 0)
	local after = math.max(0.12, cast.length - cast.hit)
	braid(cast, cast.length + OVERLAP, function()
		return 1
	end, function(k, t)
		-- enfle, puis éclate depuis la cible vers le monstre
		local swell = 1.1 + 0.6 * clamp01(t / cast.hit) ^ 2
		return if t > cast.hit + (1 - k) * after * 0.8 then 0 else swell
	end)
	onHit(cast, function()
		burst(cast.to, cast.ground.Y, 4.6)
		wave(cast.ground, 1.5, 9, LIME, 0.5, 0)
		SoundPlayer.play("SporeBoom", cast.to)
		CameraShake.impulse(cast.to, 0.34, 45, 0.35)
		local from, to = heart(cast.core), cast.to
		local pops = if isFull() then 6 else 3
		for i = 1, pops do -- le reste de la tresse se défait en nuages
			local k = 1 - i / (pops + 1)
			local at = from:Lerp(to, k)
			task.delay((1 - k) * after * 0.8, function()
				cloud(at, 1.9, 3, 0.8, 0)
				scraps({ "Log", "Cap" }, at, cast.ground.Y, 3, 5, 0.42)
				spores(at, 4, 2.4, 0)
				SoundPlayer.play("SporePop", at)
			end)
		end
	end)
end

-- ---------------------------------------------------------------- 2. FairyRing

local RING, RING_COUNT = 5.4, 11

-- Place, taille et inclinaison du champignon i du rond, vers le centre si lean > 0
local function ringSpot(cast: Cast, i: number, count: number): (Vector3, number, Vector3)
	local out = flatAt(i / count * TAU + 0.2)
	local wobble = math.noise(i * 1.7, 0.3)
	return cast.ground + out * RING * (1 + 0.12 * wobble), 0.95 + 0.5 * wobble, out
end

local function ringMushrooms(
	cast: Cast,
	life: number,
	size: (number, number, number) -> number,
	lean: (number) -> number
)
	local count = if isFull() then RING_COUNT else 6
	for i = 1, count do
		draw("Mushroom", {}, life, 0, function(part, _a, t)
			local base, big, out = ringSpot(cast, i, count)
			local s = 1.35 * big * size(i / count, t, i)
			local tilt = CFrame.fromAxisAngle(UP:Cross(out), -lean(t))
			put(part, "Mushroom", CFrame.new(base) * tilt * CFrame.Angles(0, i * 2, 0) * CFrame.new(0, s, 0), s)
		end)
	end
end

local function ringSprout(cast: Cast)
	local hit = cast.hit
	local function ground(): Vector3
		return cast.ground
	end
	crackle(ground, RING * 1.15, hit * 0.6, cast.length * 2.2)
	crackle(ground, RING * 0.7, hit * 0.4, cast.length * 1.6)
	ringMushrooms(cast, cast.length + OVERLAP, function(order, t)
		return grow(t - hit * (0.25 + 0.6 * order), 0.15) -- l'un après l'autre
	end, function()
		return 0
	end)
	SoundPlayer.play("SporeRoots", cast.ground)
	for i = 0, 2 do
		task.delay(hit * (0.35 + 0.25 * i), function()
			SoundPlayer.play("SporePop", cast.ground)
		end)
	end
	onHit(cast, function()
		wave(cast.ground, 0.6, RING, MINT, 0.4, 0)
		burst(cast.to, cast.ground.Y, 1.9)
	end)
end

local function ringBreathe(cast: Cast)
	local hit = cast.hit
	ringMushrooms(cast, cast.length + OVERLAP, function(_order, t, i)
		-- gonflent ensemble, puis se vident d'un coup vers la cible
		local breath = clamp01(t / hit)
		local out = clamp01((t - hit) / 0.12)
		return 1 + 0.3 * breath * breath * (1 - out) + 0.04 * math.sin(t * 30 + i)
	end, function(t)
		return 0.45 * clamp01(t / hit)
	end)
	local count = amount(RING_COUNT)
	for i = 1, count do -- souffle violet du rond vers le centre
		draw("Haze", {}, hit * 1.15, hit * 0.2, function(part, a, t)
			local base = ringSpot(cast, i, count)
			local at = (base + UP * 2.2):Lerp(cast.to, a * a)
			put(part, "Haze", CFrame.new(at) * CFrame.Angles(t * 4, i, 0), 0.25 + 0.75 * math.sin(math.pi * a))
		end)
	end
	crackle(function()
		return cast.ground
	end, RING, 0.02, cast.length + OVERLAP)
	SoundPlayer.play("SporeHiss", cast.ground)
	onHit(cast, function()
		burst(cast.to, cast.ground.Y, 2.9)
	end)
end

local function ringErupt(cast: Cast)
	local hit = cast.hit
	ringMushrooms(cast, hit, function(_order, t, i)
		return 1 + 0.45 * clamp01(t / hit) ^ 2 + 0.08 * math.sin(t * 55 + i)
	end, function(t)
		return 0.45 - 0.75 * clamp01(t / hit)
	end)
	crackle(function()
		return cast.ground
	end, RING * 1.3, hit, cast.length * 2.4)
	draw("Ball", { color = LIME }, hit, 0, function(part, a) -- la lumière monte du sol
		local r = RING * 1.5 * a * a
		put(part, "Ball", CFrame.new(cast.ground), Vector3.new(r, 1.4 * a, r), 0.25)
	end)
	SoundPlayer.play("SporeRumble", cast.ground)
	onHit(cast, function()
		local ground = cast.ground
		burst(ground + UP * 1.6, ground.Y, 4.4)
		-- Nuage-champignon : une colonne, puis un chapeau de bouffées qui s'enroule
		for i = 1, amount(9) do
			puff(
				"Puff",
				ground + UP * 0.8 * i,
				UP * (3 + 0.6 * i) + flatAt(i * 2.4) * 0.5,
				1.35 + 0.05 * i,
				0.9,
				0.02 * i
			)
		end
		local top = amount(12)
		for i = 1, top do
			local out = flatAt(i / top * TAU)
			local kind = if i % 3 == 0 then "Haze" else "Puff"
			draw(kind, {}, 1.15, 0.12, function(part, a, t)
				local open = outCubic(clamp01(a * 1.5))
				local at = ground + UP * (6.5 + 3.5 * open - 1.2 * a) + out * (0.8 + 3.6 * open)
				put(
					part,
					kind,
					lookAlong(at, out) * CFrame.Angles(4 * t, 0, 0),
					1.9 * outCubic(clamp01(a / 0.25)) * vanish(a, 0.5)
				)
			end)
		end
		draw("Cap", {}, 1.05, 0.06, function(part, a, t)
			local rise = outCubic(clamp01(a * 1.4))
			local s = 3.7 * grow(t, 0.2) * vanish(a, 0.55)
			put(part, "Cap", CFrame.new(ground + UP * (4 + 7.5 * rise)) * CFrame.Angles(0, 2 * t, 0), s)
		end)
		-- Le rond s'envole, une couronne de mousse reste au sol
		local count = amount(RING_COUNT)
		for i = 1, count do
			local base, big, out = ringSpot(cast, i, count)
			local at = tossed(base + UP, ground.Y + 0.4, out * random(4, 9), random(20, 32))
			local spin = anywhere() * 7
			draw(if i % 2 == 0 then "Cap" else "Mushroom", {}, random(0.8, 1.1), 0, function(part, a, t)
				local turn = math.min(t, 0.8)
				put(
					part,
					if i % 2 == 0 then "Cap" else "Mushroom",
					CFrame.new(at(t)) * CFrame.Angles(spin.X * turn, spin.Y * turn, spin.Z * turn),
					1.2 * big * vanish(a, 0.65)
				)
			end)
			sprout(base, 0.34 * big, CFrame.identity, 1.3, 0.2 + 0.03 * i)
		end
		wave(ground, 2, RING * 1.9, LIME, 0.55, 0)
		wave(ground, 1, RING * 1.3, VIOLET, 0.6, 0.12)
		SoundPlayer.play("SporeBoom", ground)
		CameraShake.impulse(ground, 0.45, 50, 0.45)
	end)
end

-- ---------------------------------------------------------------- 3. SporeBomb

local BOMB = 1.9

local function bombLand(cast: Cast)
	local throw = cast.hit * 0.3
	draw("Bomb", {}, cast.length + OVERLAP, 0, function(part, _a, t)
		local at, s
		if t < throw then -- pousse au-dessus du chapeau
			at, s = crown(cast), BOMB * grow(t, throw)
		elseif t < cast.hit then
			local a = (t - throw) / (cast.hit - throw)
			at = crown(cast):Lerp(cast.to, a) + UP * 7 * 4 * a * (1 - a) * 0.6
			s = BOMB
		else -- collée à la cible : elle s'écrase et tremble
			local after = t - cast.hit
			local squash = 0.3 * math.exp(-9 * after) * math.cos(30 * after)
			put(
				part,
				"Bomb",
				CFrame.new(cast.to) * CFrame.Angles(0, 0.8, 0),
				Vector3.new(BOMB * (1 + squash), BOMB * (1 - squash), BOMB * (1 + squash))
			)
			return
		end
		put(part, "Bomb", CFrame.new(at) * CFrame.Angles(-9 * t, 0.8, 0), s)
	end)
	for i = 1, amount(8) do -- traînée de bouffées
		local a = i / amount(8)
		task.delay(throw + a * (cast.hit - throw) * 0.9, function()
			local at = crown(cast):Lerp(cast.to, a * 0.9) + UP * 7 * 4 * a * (1 - a) * 0.6
			puff(if i % 2 == 0 then "Haze" else "Puff", at, UP * 0.6, 0.75, 0.45, 0)
		end)
	end
	SoundPlayer.play("SporeGurgle", cast.core)
	task.delay(throw, function()
		SoundPlayer.play("SporeWhoosh", cast.core)
	end)
	onHit(cast, function()
		wave(cast.ground, 1, 5, LIME, 0.35, 0)
		crackle(function()
			return cast.ground
		end, 4.4, 0.1, cast.length * 1.4)
		spores(cast.to, 9, 4, 0)
		SoundPlayer.play("SporeSplat", cast.to)
		for i = 1, amount(5) do -- elle prend racine
			local angle = i / amount(5) * TAU
			draw("Root", {}, cast.length, 0, function(part, a, t)
				local s = 1.3 * grow(t, 0.14) * vanish(a, 0.75)
				local base = cast.ground + flatAt(angle) * 2.6
				put(part, "Root", lookAlong(base, -flatAt(angle)) * CFrame.Angles(-0.7, 0, 0) * CFrame.new(0, s, 0), s)
			end)
		end
	end)
end

local function bombBurst(cast: Cast)
	local hit = cast.hit
	local function radius(t: number): number
		local k = clamp01(t / hit)
		return BOMB * (1 + 0.75 * k * k) * (1 + 0.07 * k * math.sin(t * (30 + 50 * k)))
	end
	draw("Bomb", {}, hit, 0, function(part, _a, t)
		put(part, "Bomb", CFrame.new(cast.to) * CFrame.Angles(0, 0.8, 0.1 * math.sin(t * 40)), radius(t))
	end)
	draw("Veins", { color = LIME }, hit, 0, function(part, a, t)
		put(part, "Veins", CFrame.new(cast.to) * CFrame.Angles(0.4, 0.8, 0), radius(t) * 1.03, 1 - a)
		part.Color = LIME:Lerp(PALE, a * a)
	end)
	for i = 1, amount(7) do -- jets de spores par les fissures
		local direction = anywhere()
		task.delay(hit * i / 8, function()
			puff("Puff", cast.to + direction * BOMB, direction * 2, 0.6, 0.35, 0)
		end)
	end
	SoundPlayer.play("SporeHiss", cast.to)
	onHit(cast, function()
		local center, floor = cast.to, cast.ground.Y
		burst(center, floor, 5)
		wave(cast.ground, 2, 10, LIME, 0.5, 0)
		SoundPlayer.play("SporeBoom", center)
		CameraShake.impulse(center, 0.42, 48, 0.4)
		local count = if isFull() then 7 else 3
		for i = 1, count do -- petites bombes semées tout autour
			local flat = flatAt(i / count * TAU + random(-0.2, 0.2)) * random(8, 13)
			local rise = random(18, 24)
			local at = tossed(center, floor + 0.6, flat, rise)
			local life = 2 * rise / 70 + 0.12 + 0.03 * i
			draw("Bomb", {}, life, 0, function(part, a, t)
				put(part, "Bomb", CFrame.new(at(t)) * CFrame.Angles(8 * t, 5 * t, 0), 0.62 * (1 + 0.4 * a * a))
			end)
			task.delay(life, function()
				local spot = at(life)
				cloud(spot, 1.7, 3, 0.8, 0)
				spores(spot, 4, 2, 0)
				sprout(Vector3.new(spot.X, floor, spot.Z), random(0.5, 0.8), CFrame.identity, 1, 0)
				SoundPlayer.play("SporePop", spot)
			end)
		end
	end)
end

-- ---------------------------------------------------------------- 4. Swarm

local SWARM_HEIGHT, SWARM_RADIUS = 6.5, 4

local function swarm(cast: Cast)
	local first, last = cast.beat == 1, cast.beat == cast.beats
	local count = if isFull() then 7 else 4
	local hit = cast.hit
	for i = 1, count do
		local dives = not first and not last and i % 3 == cast.beat % 3
		local life = if last then hit else cast.length + OVERLAP
		draw("Jelly", {}, life, 0, function(part, _a, t)
			local now = os.clock()
			local angle = i / count * TAU + now * 2.2
			local place = cast.to
				+ flatAt(angle) * SWARM_RADIUS
				+ UP * (SWARM_HEIGHT + 0.7 * math.sin(now * 5 + i * 1.9))
			if first then -- sortent de sous le chapeau
				local go = clamp01((t - 0.02 * i) / (hit * 0.75))
				place = (crown(cast) - UP * 2.5):Lerp(place, go * go * (3 - 2 * go)) + UP * 3 * math.sin(math.pi * go)
			elseif last then
				place = place:Lerp(cast.to, clamp01(t / hit) ^ 3)
			elseif dives then
				local swoop = if t < hit then clamp01(t / hit) ^ 3 else 1 - outCubic(clamp01((t - hit) / 0.22))
				place = place:Lerp(cast.to + UP * 0.8, swoop)
			end
			-- nage par contractions, penchés dans le virage
			local swim = math.sin(now * 11 + i)
			local s = 0.95 * (if first then grow(t - 0.02 * i, 0.15) else 1)
			put(
				part,
				"Jelly",
				CFrame.new(place) * CFrame.Angles(0, -angle, 0) * CFrame.Angles(0, 0, 0.35),
				Vector3.new(s * (1 + 0.12 * swim), s * (1 - 0.16 * swim), s * (1 + 0.12 * swim))
			)
		end)
		if not last then -- pluie de spores, touche le sol avec les dégâts
			for _ = 1, amount(3) do
				local fall = random(0.18, 0.26)
				local side = flatAt(random(0, TAU)) * random(0, 2.2)
				draw("Seed", {}, fall, math.max(0, hit - fall + random(-0.05, 0.1)), function(part, a, t)
					local from = cast.to + flatAt(i / count * TAU + os.clock() * 2.2) * SWARM_RADIUS + UP * SWARM_HEIGHT
					put(
						part,
						"Seed",
						CFrame.new(from:Lerp(cast.ground + side, a * a)) * CFrame.Angles(t * 9, t * 7, 0),
						0.38
					)
				end)
			end
		end
	end
	SoundPlayer.play(if first then "SporeWhoosh" else "SporeSwarm", cast.to)
	onHit(cast, function()
		local ground = cast.ground
		if last then
			burst(cast.to, ground.Y, 4.6)
			wave(ground, 1.5, 9, VIOLET, 0.5, 0)
			for i = 1, amount(count) do -- les chapeaux retombent, des pousses naissent
				sprout(ground + flatAt(i * 2.4) * random(1.5, 4.5), random(0.5, 0.9), CFrame.identity, 1.1, 0.03 * i)
			end
			SoundPlayer.play("SporeBoom", cast.to)
			CameraShake.impulse(cast.to, 0.36, 45, 0.35)
		else
			burst(cast.to, ground.Y, 1.9)
			for i = 1, amount(5) do
				local at = ground + flatAt(random(0, TAU)) * random(0.5, 3)
				puff(if i % 2 == 0 then "Haze" else "Puff", at, UP * 0.8, 0.7, 0.45, 0.02 * i)
			end
		end
	end)
end

-- ---------------------------------------------------------------- 5. Bloom

local BUD = 3.3 -- rayon du bourgeon

-- Racines autour de la cible. tilt(t) > 0 : refermées vers le centre ; radius(t), twist(t), tall(t)
local function bud(
	cast: Cast,
	life: number,
	tilt: (number, number) -> number,
	radius: (number) -> number,
	twist: (number) -> number,
	tall: (number, number) -> number
)
	local count = if isFull() then 9 else 6
	for i = 1, count do
		draw("Root", {}, life, 0, function(part, _a, t)
			local out = flatAt(i / count * TAU + twist(t))
			local base = cast.ground + out * radius(t) - UP * 0.3
			local s = 3.7 * tall(t, i / count) * (1 + 0.1 * math.noise(i * 2.3, 0.5))
			put(
				part,
				"Root",
				lookAlong(base, -out) * CFrame.Angles(-tilt(t, i), 0, 0) * CFrame.new(0, s, 0),
				Vector3.new(s * 0.62, s, s * 0.62)
			)
		end)
	end
end

local function bloomClose(cast: Cast)
	local hit = cast.hit
	bud(cast, cast.length + OVERLAP, function(t)
		-- s'ouvrent en gerbe, puis se referment d'un coup
		return -0.55 + 1.02 * clamp01((t - hit * 0.5) / (hit * 0.5)) ^ 2.5
	end, function()
		return BUD
	end, function()
		return 0
	end, function(t, order)
		return grow(t - 0.1 * hit * order, hit * 0.45)
	end)
	crackle(function()
		return cast.ground
	end, 5.2, hit * 0.4, cast.length * 1.8)
	scraps({ "Log", "Block" }, cast.ground + UP * 0.4, cast.ground.Y, 8, 7, 0.4)
	SoundPlayer.play("SporeRumble", cast.ground)
	onHit(cast, function()
		star(cast.to, 3.4, LIME, 0.3)
		spores(cast.to, 9, 4, 0)
		cloud(cast.ground + UP * 0.6, 4.2, 7, 0.5, 0)
		SoundPlayer.play("SporeRoots", cast.to)
		CameraShake.impulse(cast.to, 0.16, 40, 0.25)
	end)
end

local function bloomChoke(cast: Cast)
	local hit = cast.hit
	local function squeeze(t: number): number
		return clamp01(t / hit) ^ 2
	end
	bud(cast, cast.length + OVERLAP, function(_t, i)
		return 0.47 + 0.02 * math.sin(os.clock() * 25 + i)
	end, function(t)
		return BUD - 0.7 * squeeze(t)
	end, function(t)
		return 1.1 * squeeze(t)
	end, function()
		return 1
	end)
	for i = 1, amount(9) do -- le poison s'échappe entre les racines
		local out = flatAt(i * 2.4)
		puff(
			"Haze",
			cast.to + out * 1.6,
			out * 2.4 + UP * random(0.5, 3),
			random(0.7, 1.1),
			cast.length * 0.95,
			hit * random(0, 0.5)
		)
	end
	draw("Ball", { color = VIOLET }, cast.length + OVERLAP, 0, function(part, _a, t)
		put(part, "Ball", CFrame.new(cast.to), 3.6 + 0.3 * math.sin(t * 24), 0.55)
	end)
	SoundPlayer.play("SporeHiss", cast.to)
	onHit(cast, function()
		burst(cast.to, cast.ground.Y, 2.4)
		SoundPlayer.play("SporeSplinter", cast.to)
	end)
end

local function bloomErupt(cast: Cast)
	local hit = cast.hit
	local function push(t: number): number
		return clamp01(t / hit) ^ 3
	end
	bud(cast, hit, function(t, i)
		return 0.47 - 0.5 * push(t) + 0.04 * math.sin(t * 60 + i)
	end, function(t)
		return BUD - 0.7 + 0.9 * push(t)
	end, function()
		return 1.1
	end, function()
		return 1
	end)
	draw("Ball", { color = LIME }, hit, 0, function(part, a)
		put(part, "Ball", CFrame.new(cast.ground + UP), Vector3.new(5 * a, 4 * a * a, 5 * a), 0.3)
	end)
	draw("Mushroom", {}, 1.15, hit * 0.75, function(part, a, t) -- champignon géant
		local s = 4.3 * grow(t, 0.2) * vanish(a, 0.62)
		put(part, "Mushroom", CFrame.new(cast.ground) * CFrame.Angles(0, 1.5 * outCubic(a), 0) * CFrame.new(0, s, 0), s)
	end)
	SoundPlayer.play("SporeRumble", cast.ground)
	onHit(cast, function()
		local ground = cast.ground
		burst(ground + UP * 2, ground.Y, 4.6)
		scraps({ "Log", "Root", "Log" }, ground + UP * 3, ground.Y, 14, 13, 0.85) -- les racines volent en éclats
		for i = 1, amount(8) do -- pousses en couronne
			sprout(
				ground + flatAt(i / amount(8) * TAU) * random(3.5, 5.5),
				random(0.5, 1),
				CFrame.identity,
				1.1,
				0.1 + 0.03 * i
			)
		end
		for i = 1, amount(12) do -- spores qui tombent du grand chapeau
			local at = ground + flatAt(i * 2.4) * random(1.5, 4) + UP * random(6, 7.5)
			draw("Seed", {}, random(0.6, 0.95), 0.2 + 0.03 * i, function(part, a, t)
				put(
					part,
					"Seed",
					CFrame.new(at - UP * 6 * a + flatAt(3 * t + i) * 0.4) * CFrame.Angles(t * 3, t * 2, 0),
					0.32 * vanish(a, 0.7)
				)
			end)
		end
		wave(ground, 2, 10, LIME, 0.5, 0)
		wave(ground, 1, 7, MINT, 0.6, 0.1)
		SoundPlayer.play("SporeSplinter", ground)
		SoundPlayer.play("SporeBoom", ground)
		CameraShake.impulse(ground, 0.45, 50, 0.45)
	end)
end

-- ---------------------------------------------------------------- Entrée

local BEATS: { [string]: { (Cast) -> () } } = {
	Braid = { braidGrow, braidFeed, braidBurst },
	FairyRing = { ringSprout, ringBreathe, ringErupt },
	SporeBomb = { bombLand, bombBurst },
	Swarm = { swarm, swarm, swarm, swarm },
	Bloom = { bloomClose, bloomChoke, bloomErupt },
}

function SporeAttackFx.play(cast: Cast)
	local beats = BEATS[cast.combo]
	local beat = if beats then beats[cast.beat] else nil
	if beat == nil then
		return
	end
	table.insert(casts, cast)
	areaRing(cast)
	beat(cast)
end

-- Au repos (IdleMotion). Exhale : le chapeau souffle une couronne de spores. Rooting : des champignons poussent à ses pieds.
function SporeAttackFx.flourish(gesture: string, core: BasePart, floor: number)
	if QualityManager.getLevel() == "minimal" then
		return
	end
	local center = core.Position
	local ground = Vector3.new(center.X, floor, center.Z)
	light(center, LIME, 10, 0.8, 0.7)
	if gesture == "Exhale" then
		local rim = center + UP * 2.6
		local count = amount(9)
		for i = 1, count do
			local out = flatAt(i / count * TAU)
			puff(if i % 3 == 0 then "Haze" else "Puff", rim + out * 4, out * 2.2 - UP * 0.8, 0.6, 0.9, 0.02 * i)
		end
		spores(rim, 12, 5.5, 0.05)
	else
		local count = amount(8)
		for i = 1, count do
			sprout(
				ground + flatAt(i / count * TAU) * random(3.2, 4.6),
				random(0.3, 0.6),
				CFrame.identity,
				1.7,
				0.07 * i
			)
		end
		wave(ground, 1, 5.5, MINT, 0.7, 0)
	end
end

-- Spore qui tombe du chapeau en se balançant
function SporeAttackFx.ember(limb: BasePart)
	if not isFull() then
		return
	end
	local size = limb.Size
	local from = limb.CFrame * Vector3.new(random(-0.42, 0.42) * size.X, -0.2 * size.Y, random(-0.42, 0.42) * size.Z)
	local phase, edge = random(0, TAU), random(0.12, 0.26)
	local color = if math.random() < 0.25 then MINT else LIME
	draw("Block", { color = color }, random(1.8, 2.8), 0, function(part, a, t)
		local sway = Vector3.new(0.45 * math.sin(2 * t + phase), -1.1 * t, 0.45 * math.cos(1.7 * t + phase))
		put(
			part,
			"Block",
			CFrame.new(from + sway) * CFrame.Angles(t * 2, t * 1.5, 0),
			edge * math.min(1, a * 8) * vanish(a, 0.45)
		)
	end)
end

-- À la pose du monstre : une petite pièce cachée dans son corps. Roblox ne charge la texture d'une pièce que lorsqu'elle est
-- affichée ; sans elle, les pièces du premier tir sont grises.
function SporeAttackFx.warm(root: BasePart)
	local part = pool.loose("Seed")
	part.Size = Vector3.one * 0.5
	part.CFrame = root.CFrame
	task.delay(WARM_TIME, function()
		part:Destroy()
	end)
end

return table.freeze(SporeAttackFx)
