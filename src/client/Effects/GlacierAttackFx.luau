--!strict
-- GlacierAttackFx : les cinq attaques longues de Glacier-Wyrm (AttackConfig.COMBOS), d'après les planches du porteur. Local et
-- décoratif : cible, instant des dégâts et choix de l'attaque viennent du serveur (BattleShot).
-- - FrostTornado : un souffle en cône couché, qui se dresse en tornade autour de la cible, la gèle, puis éclate.
-- - AuroraBraid : un portail de lames lance une tresse de ronces d'obsidienne et d'aurore qui perce la cible en tournant.
-- - GlacierTomb : la glace court au sol, un dôme alvéolé se ferme, des éclairs violets, puis un pic géant jaillit.
-- - CrescentStorm : croissants de glace lancés, croisés, en ronde, puis plongés en étoile.
-- - FrozenStar : la couronne du dragon coiffe la cible, huit cubes d'obsidienne l'enferment, un flocon géant les disperse.
-- Chaque coup dessine sa part et déborde un peu sur le suivant ; une attaque interrompue s'éteint seule.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CameraShake = require(script.Parent.CameraShake)
local GlacierFxData = require(ReplicatedStorage.Shared.Config.GlacierFxData)
local NexusAttackFx = require(script.Parent.NexusAttackFx)
local PiecePool = require(script.Parent.PiecePool)
local QualityManager = require(script.Parent.QualityManager)
local SoundPlayer = require(script.Parent.SoundPlayer)

type Cast = NexusAttackFx.Cast

local TAU = 2 * math.pi
local UP = Vector3.yAxis
local FLAT = CFrame.Angles(math.pi / 2, 0, 0) -- cercle couché au sol, axe -Z dressé vers le ciel
local HALF_TURN = CFrame.Angles(0, math.pi, 0) -- l'importeur a tourné les maillages d'un demi-tour
local TURNED: { [string]: boolean } = { Shard = true, Vortex = true, Braid = true, Crescent = true } -- pièces qui ont un avant
local WARM_TIME = 20 -- s
local OVERLAP = 0.14 -- s : un coup déborde sur le suivant, jamais de trou

-- Neon éclaircit beaucoup : teintes assombries d'avance
local PALE = Color3.fromRGB(168, 222, 236)
local CYAN = Color3.fromRGB(24, 122, 176)
local BLUE = Color3.fromRGB(14, 62, 160)
local VIOLET = Color3.fromRGB(86, 46, 190)
local DEEP = Color3.fromRGB(40, 70, 150)

local pool = PiecePool.new("GlacierAttackFx", GlacierFxData, { full = 420, low = 170, minimal = 80 })
local draw, amount = pool.draw, pool.amount

local function put(part: BasePart, kind: string, frame: CFrame, scale: number | Vector3, clear: number?)
	pool.put(part, kind, if TURNED[kind] then frame * HALF_TURN else frame, scale, clear)
end

local GlacierAttackFx = {}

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

-- Gueule du dragon, d'où part l'énergie
local function mouth(core: BasePart): Vector3
	return core.Position + core.CFrame.LookVector * 1.9 - UP * 0.3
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

-- Couronne de brume givrée qui s'ouvre au ras du sol
local function mist(center: Vector3, radius: number, count: number, rise: number, delay: number)
	local total = amount(count)
	for i = 1, total do
		local out = flatAt(i / total * TAU + random(-0.3, 0.3))
		local drift = out * radius * random(0.5, 0.9) + UP * rise * random(0.3, 1)
		local size, yaw = radius * random(0.12, 0.2), random(0, TAU)
		draw("Mist", {}, random(0.5, 0.85), delay, function(part, a)
			local s = size * outCubic(clamp01(a / 0.3)) * vanish(a, 0.35)
			put(
				part,
				"Mist",
				CFrame.new(center + out * radius * 0.3 + drift * outCubic(a)) * CFrame.Angles(0, yaw + a, 0),
				Vector3.new(s * 1.4, s * 0.7, s * 1.4),
				0.3 + 0.5 * a
			)
		end)
	end
end

-- Neige : cristaux de lumière et petits flocons qui retombent en se balançant
local function snow(center: Vector3, count: number, reach: number, delay: number)
	for i = 1, amount(count) do
		local direction, far, sway = anywhere(), reach * random(0.4, 1.1), random(0, TAU)
		local kind = if i % 3 == 0 then "Flake" else "Block"
		local color = if i % 5 == 0 then VIOLET elseif i % 2 == 0 then CYAN else PALE
		local edge = if kind == "Flake" then random(0.22, 0.4) else random(0.1, 0.24)
		draw(kind, if kind == "Block" then { color = color } else {}, random(0.7, 1.2), delay, function(part, a, t)
			local at = center
				+ direction * far * outCubic(clamp01(a * 1.5))
				+ Vector3.new(0.4 * math.sin(3 * t + sway), 0.8 * a - 2.6 * a * a, 0.4 * math.cos(3 * t + sway))
			put(part, kind, CFrame.new(at) * CFrame.Angles(t * 3, t * 2, sway), edge * vanish(a, 0.4))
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

-- Éclats de glace et blocs d'obsidienne projetés
local function scraps(center: Vector3, floor: number, count: number, out: number, size: number)
	local total = amount(count)
	for i = 1, total do
		local kind = if i % 3 == 0 then "Cube" else "Shard"
		local flat = flatAt(i / total * TAU + random(-0.4, 0.4)) * out * random(0.6, 1.4)
		local at = tossed(center, floor + size * 0.3, flat, random(15, 29))
		local spin, s = anywhere() * 10, size * random(0.6, 1.3) * (if kind == "Cube" then 0.55 else 1)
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

-- Éclair blanc, gerbe de cristaux, brume, éclats : l'impact de toutes ses attaques, à la taille voulue
local function iceBurst(center: Vector3, floor: number, radius: number)
	draw("Ball", { color = PALE }, 0.1, 0, function(part, a)
		put(part, "Ball", CFrame.new(center), radius * (0.7 + 0.7 * a), 0.15)
	end)
	star(center, radius * 1.4, CYAN, 0.24)
	local turn = CFrame.Angles(random(0, TAU), random(0, TAU), 0)
	draw("Burst", {}, 0.36 + radius * 0.03, 0, function(part, a, t)
		put(part, "Burst", CFrame.new(center) * turn, radius * grow(t, 0.08) * vanish(a, 0.4))
	end)
	mist(center, radius * 1.4, 3 + radius * 1.3, radius * 0.4, 0.03)
	scraps(center, floor, 3 + radius * 2, 2.6 * radius, 0.25 + radius * 0.08)
	snow(center, 4 + radius * 2.4, radius * 1.7, 0)
	light(center, CYAN, 9 + radius * 3, 1.6, 0.4)
	SoundPlayer.play("GlacierShatter", center)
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

-- Anneaux d'aurore empilés autour de la cible
local function aurora(
	cast: Cast,
	count: number,
	life: number,
	radius: (number, number) -> number,
	height: (number, number) -> number
)
	for i = 1, count do
		draw("Gust", {}, life, 0, function(part, _a, t)
			local r = radius(i, t)
			local way = if i % 2 == 0 then -1 else 1
			put(
				part,
				"Gust",
				CFrame.new(cast.ground + UP * height(i, t)) * CFrame.Angles(0.1 * way, way * t * 8 + i, 0.08),
				Vector3.new(r, 1.2 + r * 0.4, r)
			)
		end)
	end
end

-- ---------------------------------------------------------------- 1. FrostTornado

local EYE = 3.4 -- rayon de la tornade debout

-- Souffle couché : cône de vent de la gueule à la cible, éclats emportés en spirale
local function tornadoBreath(cast: Cast)
	local open = cast.hit * 0.35
	local life = cast.length + OVERLAP
	local function reach(t: number): number
		return clamp01((t - open) / (cast.hit - open)) ^ 1.4
	end
	local function left(t: number): number -- la queue du souffle rejoint la cible après l'impact
		return clamp01((t - cast.hit) / (life - cast.hit)) ^ 1.6
	end
	draw("Dial", {}, life, 0, function(part, a, t) -- anneau de givre devant la gueule
		local frame = aim(mouth(cast.core), cast.to)
		put(part, "Dial", frame * CFrame.Angles(0, 0, t * 5), 2.1 * grow(t, open) * vanish(a, 0.7))
	end)
	for i = 1, 2 do
		draw("Vortex", {}, life - open, open, function(part, _a, t)
			local now = t + open
			local frame, distance = aim(mouth(cast.core), cast.to)
			local k0, k1 = left(now), reach(now)
			local long = (k1 - k0) * (distance + 1)
			if long < 0.3 then
				part.Transparency = 1
				return
			end
			local wide = (if i == 1 then 2.9 else 1.8) * (0.3 + 0.7 * k1) * (1 - 0.3 * k0)
			put(
				part,
				"Vortex",
				frame
					* CFrame.new(0, 0, -(k0 * distance + long / 2))
					* CFrame.Angles(0, 0, (if i == 1 then 16 else -11) * t),
				Vector3.new(wide, wide, long / 2)
			)
		end)
	end
	for i = 1, amount(12) do
		local start = open + random(0, cast.hit * 0.75)
		draw("Shard", {}, 0.34, start, function(part, a)
			local frame, distance = aim(mouth(cast.core), cast.to)
			local angle, r = i * 2.4 + a * 7, 0.4 + 2.3 * a
			local at = frame * Vector3.new(math.cos(angle) * r, math.sin(angle) * r, -distance * a)
			put(
				part,
				"Shard",
				lookAlong(at, frame.LookVector + frame.RightVector * -math.sin(angle) * 0.5),
				0.6 * vanish(a, 0.75)
			)
		end)
	end
	SoundPlayer.play("GlacierGale", cast.core)
	onHit(cast, function()
		iceBurst(cast.to, cast.ground.Y, 2.2)
	end)
end

-- Tornade debout. radius(t), height(t) en studs
local function funnel(cast: Cast, life: number, radius: (number) -> number, height: (number) -> number, spin: number)
	for i = 1, 2 do
		draw("Vortex", {}, life, 0, function(part, _a, t)
			local r, h = radius(t) * (if i == 1 then 1 else 0.62), height(t) * (if i == 1 then 1 else 0.86)
			local lean = CFrame.Angles(0.06 * math.sin(t * 7), 0, 0.06 * math.cos(t * 6))
			put(
				part,
				"Vortex",
				CFrame.new(cast.ground + UP * h / 2)
					* lean
					* FLAT
					* CFrame.Angles(0, 0, os.clock() * (if i == 1 then spin else -spin * 0.7)),
				Vector3.new(math.max(0.02, r), math.max(0.02, r), math.max(0.02, h / 2))
			)
		end)
	end
end

local function swirling(cast: Cast, life: number, count: number, radius: (number) -> number, height: (number) -> number)
	local total = amount(count)
	for i = 1, total do
		local kind = if i % 4 == 0 then "Cube" else "Shard"
		local size, speed = (if kind == "Cube" then 0.32 else 0.7) * random(0.8, 1.2), random(7, 9)
		draw(kind, {}, life, 0, function(part, a, t)
			local k = (i / total + t * 0.5) % 1
			local out = flatAt(i * 2.4 + t * speed)
			local at = cast.ground + out * radius(t) * (0.5 + 0.7 * k) + UP * height(t) * k
			local along = Vector3.new(-out.Z, 0.35, out.X)
			put(
				part,
				kind,
				lookAlong(at, along) * CFrame.Angles(0, 0, t * 6),
				size * math.min(1, k * 6, (1 - k) * 6) * vanish(a, 0.85)
			)
		end)
	end
end

local function tornadoStand(cast: Cast)
	local life, hit = cast.length + OVERLAP, cast.hit
	local function radius(t: number): number
		return EYE * grow(t, hit * 0.7)
	end
	local function height(t: number): number
		return 8.5 * grow(t, hit * 0.85)
	end
	funnel(cast, life, radius, height, 15)
	swirling(cast, life, 14, radius, height)
	aurora(cast, 2, life, function(i, t)
		return (EYE + i) * grow(t, hit * 0.6)
	end, function(i, t)
		return 0.5 + 0.9 * i + 0.2 * math.sin(t * 9 + i)
	end)
	mist(cast.ground + UP * 0.5, 5, 7, 0.5, 0)
	SoundPlayer.play("GlacierGale", cast.ground)
	SoundPlayer.play("GlacierGrow", cast.ground)
	onHit(cast, function()
		iceBurst(cast.to, cast.ground.Y, 2.6)
		SoundPlayer.play("GlacierGust", cast.to)
	end)
end

local function tornadoFreeze(cast: Cast)
	local hit = cast.hit
	local function squeeze(t: number): number
		return clamp01(t / hit) ^ 2
	end
	local function radius(t: number): number
		return EYE * (1 - 0.5 * squeeze(t))
	end
	local function height(t: number): number
		return 8.5 + 3 * squeeze(t)
	end
	funnel(cast, hit, radius, height, 22)
	swirling(cast, hit, 12, radius, height)
	draw("Orb", {}, hit, 0, function(part, _a, t) -- la cible gèle dans une sphère
		put(part, "Orb", CFrame.new(cast.to) * CFrame.Angles(0, t * 9, 0), 2.7 * grow(t, hit * 0.8), 0.25)
	end)
	draw("Crown", {}, hit, 0, function(part, _a, t)
		put(part, "Crown", CFrame.new(cast.to) * CFrame.Angles(0.35, -t * 6, 0.2), 5.4 - 2 * squeeze(t))
	end)
	SoundPlayer.play("GlacierCrack", cast.to)
	onHit(cast, function()
		local ground = cast.ground
		iceBurst(cast.to, ground.Y, 5)
		draw("Flake", {}, 0.5, 0, function(part, a, t)
			put(part, "Flake", toCamera(cast.to) * CFrame.Angles(0, 0, t * 1.5), 7 * grow(t, 0.12) * vanish(a, 0.35))
		end)
		for i = 1, 3 do -- le vent se défait en anneaux
			draw("Gust", {}, 0.7, 0.05 * i, function(part, a, t)
				local r = (2 + 2.6 * i) * outCubic(a) * vanish(a, 0.55)
				put(
					part,
					"Gust",
					CFrame.new(ground + UP * (0.6 + 2.4 * (i - 1))) * CFrame.Angles(0, t * 9, 0),
					Vector3.new(r, r * 0.6, r)
				)
			end)
		end
		wave(ground, 1.5, 10, CYAN, 0.5, 0)
		SoundPlayer.play("GlacierTinkle", cast.to)
		SoundPlayer.play("GlacierBoom", cast.to)
		CameraShake.impulse(cast.to, 0.38, 45, 0.36)
	end)
end

-- ---------------------------------------------------------------- 2. AuroraBraid

local PITCH = 2.6 -- longueur d'un pas de la tresse

-- Tresse de ronces du portail à la cible, qui perce en tournant. from(t), reach(t) : parts visibles ; wide(k, t)
local function cable(
	cast: Cast,
	life: number,
	from: (number) -> number,
	reach: (number) -> number,
	wide: (number, number) -> number,
	spin: number
)
	local _, span = aim(mouth(cast.core), cast.to)
	local tiles = math.clamp(math.ceil(span / PITCH), 3, if isFull() then 12 else 6)
	for i = 1, tiles do
		draw("Braid", {}, life, 0, function(part, _a, t)
			local frame, distance = aim(mouth(cast.core), cast.to)
			local k0, k1 = math.max((i - 1) / tiles, from(t)), math.min(i / tiles, reach(t))
			if k1 - k0 < 0.004 then
				part.Transparency = 1
				return
			end
			local middle = (k0 + k1) / 2
			local w = wide(middle, t)
			put(
				part,
				"Braid",
				frame * CFrame.new(0, 0, -distance * middle) * CFrame.Angles(0, 0, -os.clock() * spin),
				Vector3.new(w, w, distance * (k1 - k0) / 2 * 1.01)
			)
		end)
	end
end

-- Portail : cadran de pointes et moulinet qui tournent en sens contraires
local function portal(cast: Cast, life: number, size: (number) -> number)
	for i, kind in { "Dial", "Whirl", "Dial" } do
		draw(kind, {}, life, 0.03 * (i - 1), function(part, _a, t)
			local frame = aim(mouth(cast.core), cast.to)
			local s = math.max(0.02, size(t) * (1 - 0.28 * (i - 1)))
			put(
				part,
				kind,
				frame * CFrame.new(0, 0, -0.5 * i) * CFrame.Angles(0, 0, (if i % 2 == 0 then 9 else -4) * t),
				Vector3.new(s, s, s * 1.4)
			)
		end)
	end
end

-- Moulinets qui filent le long de la tresse
local function runners(cast: Cast, count: number, start: number)
	for i = 1, count do
		draw("Whirl", {}, 0.36, start + 0.1 * i, function(part, a, t)
			local frame, distance = aim(mouth(cast.core), cast.to)
			put(
				part,
				"Whirl",
				frame * CFrame.new(0, 0, -distance * a) * CFrame.Angles(0, 0, t * 24),
				(1.5 + 0.9 * a) * vanish(a, 0.85)
			)
		end)
	end
end

local function braidPierce(cast: Cast)
	local open = cast.hit * 0.45
	local life = cast.length + OVERLAP
	portal(cast, life, function(t)
		return 3.1 * grow(t, open)
	end)
	cable(cast, life, function()
		return 0
	end, function(t)
		return clamp01((t - open) / (cast.hit - open)) ^ 1.5
	end, function(k, t)
		return 0.85 + 0.1 * math.sin(k * 14 - t * 18)
	end, 7)
	snow(mouth(cast.core), 8, 3, 0)
	SoundPlayer.play("GlacierGrow", cast.core)
	task.delay(open, function()
		SoundPlayer.play("GlacierGust", cast.core)
	end)
	onHit(cast, function()
		iceBurst(cast.to, cast.ground.Y, 2.2)
		SoundPlayer.play("GlacierStone", cast.to)
	end)
end

local function braidDrill(cast: Cast)
	local life = cast.length + OVERLAP
	portal(cast, life, function(t)
		return 3.1 + 0.25 * math.sin(t * 16)
	end)
	cable(cast, life, function()
		return 0
	end, function()
		return 1
	end, function(k, t) -- une bosse d'énergie court jusqu'à la cible
		return 0.9 + 0.75 * math.exp(-((k - t / cast.hit) * 5) ^ 2)
	end, 13)
	runners(cast, if isFull() then 3 else 1, -0.08)
	draw("Dial", {}, life, 0, function(part, _a, t) -- la tresse ressort derrière la cible
		local frame = aim(mouth(cast.core), cast.to)
		put(
			part,
			"Dial",
			frame * CFrame.new(0, 0, -0.5) * CFrame.new(0, 0, 0) * CFrame.Angles(0, 0, t * 12),
			2.7 * grow(t, cast.hit * 0.6)
		)
	end)
	SoundPlayer.play("GlacierCrack", cast.to)
	onHit(cast, function()
		iceBurst(cast.to, cast.ground.Y, 2.8)
		wave(cast.ground, 1, 6, VIOLET, 0.4, 0)
		SoundPlayer.play("GlacierChunk", cast.to)
	end)
end

local function braidBurst(cast: Cast)
	local hit = cast.hit
	portal(cast, hit, function(t)
		return 3.1 * (1 - clamp01(t / hit) ^ 3)
	end)
	cable(cast, hit, function(t) -- la queue de la tresse file dans la cible
		return clamp01(t / hit) ^ 2.2
	end, function()
		return 1
	end, function(_k, t)
		return 0.95 + 0.7 * clamp01(t / hit) ^ 2
	end, 18)
	for i = 1, 3 do -- cages de lames qui se referment
		draw("Whirl", {}, hit, 0, function(part, _a, t)
			local turn = CFrame.Angles(i * 1.05, t * 9 * (if i == 2 then -1 else 1), i * 0.7)
			put(part, "Whirl", CFrame.new(cast.to) * turn, 5.6 - 2.6 * clamp01(t / hit) ^ 2)
		end)
	end
	SoundPlayer.play("GlacierSlash", cast.to)
	onHit(cast, function()
		local ground = cast.ground
		iceBurst(cast.to, ground.Y, 5.4)
		local count = amount(8)
		for i = 1, count do -- lances d'aurore vers l'extérieur
			local direction = (flatAt(i / count * TAU) + UP * random(0.1, 0.9)).Unit
			draw("Braid", {}, 0.42, 0, function(part, a, t)
				local long = 5.5 * outCubic(a)
				local w = 0.55 * (1 - a)
				put(
					part,
					"Braid",
					lookAlong(cast.to + direction * (1 + long * 0.6), direction) * CFrame.Angles(0, 0, t * 14),
					Vector3.new(w, w, long / 2)
				)
			end)
		end
		wave(ground, 2, 10, VIOLET, 0.5, 0)
		wave(ground, 1, 7, CYAN, 0.6, 0.1)
		SoundPlayer.play("GlacierStone", cast.to)
		SoundPlayer.play("GlacierBoom", cast.to)
		CameraShake.impulse(cast.to, 0.42, 50, 0.4)
	end)
end

-- ---------------------------------------------------------------- 3. GlacierTomb

local TOMB, SPIRES = 5.2, 7

-- Pointes sorties du sol ; out = part hors de terre
local function spire(part: BasePart, at: Vector3, yaw: number, size: number, tall: number, out: number)
	local h = math.max(0.02, tall)
	put(part, "Glacier", CFrame.new(at + UP * h * (2 * out - 1)) * CFrame.Angles(0, yaw, 0), Vector3.new(size, h, size))
end

local function spires(cast: Cast, life: number, out: (number, number) -> number)
	for i = 1, SPIRES do
		draw("Glacier", {}, life, 0, function(part, _a, t)
			local o = out(i, t)
			if o < 0.02 then
				part.Transparency = 1
				return
			end
			local place = cast.ground + flatAt(i / SPIRES * TAU + 0.4) * TOMB
			spire(part, place, i * 1.7, 1.25, 1.5 + 0.5 * (i % 3), o)
		end)
	end
end

local function tombRise(cast: Cast)
	local hit = cast.hit
	for i = 1, 4 do -- la glace court du dragon à la cible
		local start = hit * 0.12 * (i - 1)
		draw("Glacier", {}, cast.length + OVERLAP - start, start, function(part, a, t)
			local from = Vector3.new(cast.core.Position.X, cast.ground.Y, cast.core.Position.Z)
			local place = from:Lerp(cast.ground, 0.3 + 0.15 * i) + flatAt(i * 2.7) * 0.7
			spire(part, place, i, 0.8, 0.8 + 0.25 * i, grow(t, 0.12) * vanish(a, 0.55))
		end)
	end
	local first = hit * 0.4
	spires(cast, cast.length + OVERLAP, function(i, t)
		return grow(t - first - (hit - first) * 0.6 * i / SPIRES, 0.12)
	end)
	for i = 1, 3 do
		task.delay(first + (hit - first) * 0.3 * (i - 1), function()
			SoundPlayer.play("GlacierChunk", cast.ground)
		end)
	end
	SoundPlayer.play("GlacierGrow", cast.ground)
	onHit(cast, function()
		iceBurst(cast.to, cast.ground.Y, 2.3)
		mist(cast.ground + UP * 0.4, TOMB, 8, 0.6, 0)
		CameraShake.impulse(cast.to, 0.14, 40, 0.22)
	end)
end

-- Dôme alvéolé ; le maillage est centré à mi-hauteur
local function dome(cast: Cast, life: number, radius: (number) -> number, color: (number) -> Color3)
	draw("Cells", { color = CYAN }, life, 0, function(part, _a, t)
		local r = math.max(0.02, radius(t))
		put(part, "Cells", CFrame.new(cast.ground + UP * (0.1 + r / 2)) * CFrame.Angles(0, os.clock() * 0.5, 0), r)
		part.Color = color(t)
	end)
	draw("Ball", { color = DEEP, dark = true }, life, 0, function(part, _a, t)
		put(part, "Ball", CFrame.new(cast.ground), 2 * 0.97 * math.max(0.02, radius(t)), 0.72)
	end)
end

-- Éclair violet d'une alvéole à la cible
local function zap(cast: Cast, delay: number, reach: number)
	local out = (flatAt(random(0, TAU)) + UP * random(0.2, 1.1)).Unit
	draw("Bolt", { color = VIOLET }, 0.15, delay, function(part, a)
		local from, to = cast.ground + out * reach, cast.to
		local path = to - from
		put(
			part,
			"Bolt",
			lookAlong((from + to) / 2, path) * CFrame.Angles(0, 0, math.floor(a * 4) * 1.9),
			Vector3.new(1.7, 1.7, path.Magnitude / 2)
		)
		part.Color = VIOLET:Lerp(PALE, 0.5 * (1 - a))
	end)
end

local function tombSeal(cast: Cast)
	local hit = cast.hit
	local life = cast.length + OVERLAP
	spires(cast, life, function()
		return 1
	end)
	dome(cast, life, function(t)
		return TOMB * grow(t, hit * 0.7)
	end, function(t)
		return CYAN:Lerp(VIOLET, 0.5 + 0.5 * math.sin(t * 20))
	end)
	for i = 1, amount(9) do
		zap(cast, hit * (0.3 + 0.075 * i), TOMB)
	end
	SoundPlayer.play("GlacierCrack", cast.ground)
	task.delay(hit * 0.45, function()
		SoundPlayer.play("GlacierZap", cast.to)
	end)
	onHit(cast, function()
		star(cast.to, 4.5, VIOLET, 0.3)
		iceBurst(cast.to, cast.ground.Y, 2.4)
		SoundPlayer.play("GlacierZap", cast.to)
	end)
end

local function tombErupt(cast: Cast)
	local hit = cast.hit
	spires(cast, cast.length + 0.4, function(i, t)
		return if t < hit
			then 1
			else math.max(0, 1 - ((t - hit - 0.03 * i) / 0.45) ^ 2 * (if t > hit + 0.03 * i then 1 else 0))
	end)
	dome(cast, hit, function(t)
		return TOMB * (1 - 0.35 * clamp01(t / hit) ^ 3)
	end, function(t)
		return VIOLET:Lerp(CYAN, clamp01(t / hit) ^ 2)
	end)
	for i = 1, amount(7) do
		zap(cast, hit * 0.12 * (i - 1), TOMB * 0.85)
	end
	SoundPlayer.play("GlacierGrow", cast.ground)
	onHit(cast, function()
		local ground = cast.ground
		draw("Glacier", {}, 0.85, 0, function(part, a, t) -- un pic traverse la cible
			spire(part, ground, 0.6, 3.6, 5.2, grow(t, 0.11) * vanish(a, 0.6))
		end)
		draw("Cells", { color = CYAN }, 0.4, 0, function(part, a)
			local r = TOMB * (0.8 + 1 * outCubic(a))
			put(part, "Cells", CFrame.new(ground + UP * r / 2), r, a * a)
			part.Color = CYAN:Lerp(VIOLET, a)
		end)
		for i = 1, 3 do -- couronnes d'aurore qui montent le long du pic
			draw("Gust", {}, 0.8, 0.06 * i, function(part, a, t)
				local r = (6.5 - 1.2 * i) * outCubic(clamp01(a * 2)) * vanish(a, 0.55)
				put(
					part,
					"Gust",
					CFrame.new(ground + UP * (0.8 + 2.4 * i * outCubic(a))) * CFrame.Angles(0.1, t * 7, 0),
					Vector3.new(r, r * 0.8, r)
				)
			end)
		end
		iceBurst(cast.to + UP * 1.5, ground.Y, 4.2)
		mist(ground + UP * 0.6, 8, 10, 1, 0.05)
		wave(ground, 2, 10, VIOLET, 0.5, 0)
		SoundPlayer.play("GlacierStone", ground)
		SoundPlayer.play("GlacierBoom", ground)
		CameraShake.impulse(ground, 0.44, 50, 0.42)
	end)
end

-- ---------------------------------------------------------------- 4. CrescentStorm

-- Croissant tranchant vers `ahead`, plan incliné de `roll`
local function blade(part: BasePart, at: Vector3, ahead: Vector3, roll: number, size: number, clear: number?)
	put(
		part,
		"Crescent",
		lookAlong(at, ahead) * CFrame.Angles(0, 0, roll) * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new(size, size, size * 1.2),
		clear
	)
end

-- Croissant lancé de from() à la cible, suivi de ses reflets
local function throwBlade(cast: Cast, start: number, from: () -> Vector3, roll: number, size: number)
	local flight = cast.hit - start
	for echo = 0, if isFull() then 2 else 0 do
		draw("Crescent", {}, flight + 0.1, start + 0.035 * echo, function(part, _a, t)
			local k = t / flight
			if k > 1 then -- les reflets s'arrêtent sur la cible
				part.Transparency = 1
				return
			end
			local origin = from()
			local path = cast.to - origin
			blade(
				part,
				origin + path * k ^ 1.5,
				path,
				roll,
				size * (0.4 + 0.6 * clamp01(k * 2)) * (1 - 0.14 * echo),
				0.3 * echo
			)
		end)
	end
	task.delay(start, function()
		SoundPlayer.play("GlacierSlash", cast.core)
	end)
end

-- Entaille de lumière au point d'impact
local function cut(cast: Cast, roll: number, size: number)
	local at = cast.to
	draw("Star", { color = CYAN }, 0.24, 0, function(part, a)
		local w = size * 0.22 * (1 - a)
		put(part, "Star", toCamera(at) * CFrame.Angles(0, 0, roll), Vector3.new(size * outCubic(clamp01(a * 3)), w, w))
		part.Color = PALE:Lerp(CYAN, a)
	end)
end

local function crescentOne(cast: Cast)
	throwBlade(cast, cast.hit * 0.3, function()
		return mouth(cast.core)
	end, 1.15, 3)
	draw("Whirl", {}, cast.hit, 0, function(part, a, t) -- la lame se forge devant la gueule
		local frame = aim(mouth(cast.core), cast.to)
		put(part, "Whirl", frame * CFrame.Angles(0, 0, -t * 20), 2.6 * grow(t, cast.hit * 0.3) * vanish(a, 0.4))
	end)
	onHit(cast, function()
		cut(cast, 0.4, 5)
		iceBurst(cast.to, cast.ground.Y, 2.1)
	end)
end

local function crescentCross(cast: Cast)
	for _, side in { -1, 1 } do
		throwBlade(cast, if side < 0 then 0 else cast.hit * 0.14, function()
			local frame = aim(mouth(cast.core), cast.to)
			return frame.Position + frame.RightVector * side * 7 + UP * 3
		end, side * 0.75, 2.9)
	end
	onHit(cast, function()
		cut(cast, 0.75, 6)
		cut(cast, -0.75, 6)
		iceBurst(cast.to, cast.ground.Y, 2.5)
		wave(cast.ground, 1, 6, CYAN, 0.4, 0)
		SoundPlayer.play("GlacierChunk", cast.to)
	end)
end

local function crescentWheel(cast: Cast)
	local hit = cast.hit
	local count = if isFull() then 7 else 4
	for i = 1, count do -- ronde de lames qui se resserre
		draw("Crescent", {}, cast.length, 0, function(part, a, t)
			local out = flatAt(i / count * TAU + 11 * t)
			local r = 6.2 - 3.8 * clamp01(t / hit) ^ 2
			local at = cast.ground + out * r + UP * (1.2 + 3 * i / count)
			blade(part, at, Vector3.new(-out.Z, 0, out.X), 1.25, 2 * grow(t, 0.15) * vanish(a, 0.75))
		end)
	end
	aurora(cast, 2, cast.length, function(i, t)
		return (6.6 - 0.8 * i - 3 * clamp01(t / hit) ^ 2) * grow(t, 0.15) * clamp01((cast.length - t) / 0.15)
	end, function(i)
		return 2 * i - 0.6
	end)
	SoundPlayer.play("GlacierGust", cast.to)
	SoundPlayer.play("GlacierSlash", cast.to)
	onHit(cast, function()
		for i = 1, 3 do
			cut(cast, i * 1.05, 5)
		end
		iceBurst(cast.to, cast.ground.Y, 2.6)
	end)
end

local function crescentStar(cast: Cast)
	local hit = cast.hit
	local count = if isFull() then 6 else 4
	for i = 1, count do -- six lames montent en étoile, puis plongent ensemble
		draw("Crescent", {}, hit, 0, function(part, _a, t)
			local k = clamp01(t / hit)
			local out = flatAt(i / count * TAU + 2.2 * k)
			local fall = clamp01((k - 0.5) / 0.5) ^ 2.5
			local high = cast.ground + out * (4.5 + 1.5 * k) + UP * 9.5 * outCubic(clamp01(k * 2))
			blade(part, high:Lerp(cast.to, fall), -out - UP * 1.3, 0, 2.5 * grow(t, 0.12))
		end)
	end
	draw("Flake", {}, hit, 0, function(part, a, t) -- le flocon se dessine au sol
		put(
			part,
			"Flake",
			CFrame.new(cast.ground + UP * 0.25) * CFrame.Angles(0, t * 2, 0) * FLAT,
			Vector3.new(6.5 * outCubic(a), 6.5 * outCubic(a), 0.8)
		)
	end)
	SoundPlayer.play("GlacierGrow", cast.to)
	onHit(cast, function()
		local ground = cast.ground
		iceBurst(cast.to, ground.Y, 4.8)
		draw("Flake", {}, 0.7, 0, function(part, a, t)
			local s = 8 * grow(t, 0.13) * vanish(a, 0.5)
			put(
				part,
				"Flake",
				CFrame.new(ground + UP * 0.3) * CFrame.Angles(0, 1 + t, 0) * FLAT,
				Vector3.new(s, s, 1.2)
			)
		end)
		for i = 1, count do -- les lames repartent en éventail
			local out = flatAt(i / count * TAU)
			draw("Crescent", {}, 0.45, 0, function(part, a)
				blade(part, cast.to + out * 9 * outCubic(a), out, 1.4, 2.2 * vanish(a, 0.4))
			end)
		end
		for i = 1, 3 do
			cut(cast, i * 1.05, 9)
		end
		wave(ground, 2, 10, CYAN, 0.5, 0)
		SoundPlayer.play("GlacierTinkle", cast.to)
		SoundPlayer.play("GlacierBoom", cast.to)
		CameraShake.impulse(cast.to, 0.4, 48, 0.38)
	end)
end

-- ---------------------------------------------------------------- 5. FrozenStar

local CASE = 1.75 -- demi-côté d'un des huit cubes, ramenés autour de la cible

-- Couronnes en gyroscope autour de la cible
local function gyroscope(cast: Cast, life: number, size: (number, number) -> number, speed: number)
	for i = 1, 3 do
		draw("Crown", {}, life, 0, function(part, _a, t)
			local s = size(i, t)
			if s < 0.05 then
				part.Transparency = 1
				return
			end
			local now = os.clock() * speed
			put(
				part,
				"Crown",
				CFrame.new(cast.to) * CFrame.Angles(i * 1.05 + now * 0.6, now * (if i == 2 then -1 else 1), i * 0.6),
				Vector3.new(s, s * 0.8, s)
			)
		end)
	end
end

local function starCrown(cast: Cast)
	local hit = cast.hit
	draw("Crown", {}, hit, 0, function(part, a, t) -- sa couronne s'envole et coiffe la cible
		local k = a * a * (3 - 2 * a)
		local top = cast.core.Position + UP * 1.5
		local at = top:Lerp(cast.to, k) + UP * 4 * math.sin(math.pi * k)
		put(part, "Crown", CFrame.new(at) * CFrame.Angles(0.5 * math.sin(t * 5), t * 12, 0), 1 + 3.4 * k)
	end)
	gyroscope(cast, cast.length + OVERLAP, function(i, t)
		return (4.5 + 0.35 * i) * grow(t - hit, 0.12)
	end, 4)
	for i = 1, amount(8) do -- neige d'obsidienne dans son sillage
		draw("Cube", {}, 0.5, hit * 0.1 * i, function(part, a, t)
			local at = (cast.core.Position + UP * 2):Lerp(cast.to, i / 9)
				+ UP * 3.4 * math.sin(math.pi * i / 9)
				+ flatAt(i * 2.4) * a
			put(part, "Cube", CFrame.new(at - UP * 2 * a * a) * CFrame.Angles(t * 5, i, t * 4), 0.26 * vanish(a, 0.3))
		end)
	end
	SoundPlayer.play("GlacierGust", cast.core)
	onHit(cast, function()
		iceBurst(cast.to, cast.ground.Y, 2)
		wave(cast.ground, 1, 6, VIOLET, 0.4, 0)
		SoundPlayer.play("GlacierStone", cast.to)
	end)
end

-- Huit cubes d'obsidienne autour de la cible, cœur de glace lumineux dans les fentes. gap(i, t) : écart
local function case(
	cast: Cast,
	life: number,
	gap: (number, number) -> number,
	spin: (number) -> number,
	glow: (number) -> number
)
	for i = 0, 7 do
		local corner = Vector3.new(if i % 2 == 0 then 1 else -1, if i % 4 < 2 then 1 else -1, if i < 4 then 1 else -1)
		draw("Cube", {}, life, 0, function(part, _a, t)
			local g = gap(i, t)
			if g > 30 then
				part.Transparency = 1
				return
			end
			local tumble = math.min(g, 6) * 0.35
			put(
				part,
				"Cube",
				CFrame.new(cast.to)
					* CFrame.Angles(0, spin(t), 0)
					* CFrame.new(corner * (CASE + g))
					* CFrame.Angles(tumble, tumble * corner.X, tumble * corner.Z),
				CASE * 0.93
			)
		end)
	end
	draw("Block", { color = CYAN }, life, 0, function(part, _a, t)
		put(part, "Block", CFrame.new(cast.to) * CFrame.Angles(0, spin(t), 0), 2 * CASE * 1.62 * glow(t))
		part.Color = BLUE:Lerp(CYAN, clamp01(glow(t)))
	end)
end

local function starCase(cast: Cast)
	local hit = cast.hit
	local life = cast.length + OVERLAP
	gyroscope(cast, life, function(i, t)
		return (4.5 + 0.35 * i) * (1 + 0.12 * clamp01(t / hit))
	end, 6)
	case(cast, life, function(i, t)
		local start = hit * 0.05 * i
		if t < start then
			return 99
		end
		return 9 * (1 - clamp01((t - start) / (hit - hit * 0.35)) ^ 2)
	end, function(t)
		return 1.6 * (1 - clamp01(t / hit)) ^ 2
	end, function(t)
		return 0.02 + 0.98 * clamp01((t - hit * 0.7) / (hit * 0.3))
	end)
	for i = 1, 3 do
		task.delay(hit * (0.6 + 0.13 * i), function()
			SoundPlayer.play("GlacierChunk", cast.to)
		end)
	end
	SoundPlayer.play("GlacierGrow", cast.to)
	onHit(cast, function()
		star(cast.to, 5, CYAN, 0.3)
		scraps(cast.to, cast.ground.Y, 8, 9, 0.4)
		snow(cast.to, 12, 5, 0)
		wave(cast.ground, 1, 7, CYAN, 0.4, 0)
		SoundPlayer.play("GlacierStone", cast.to)
		CameraShake.impulse(cast.to, 0.18, 40, 0.25)
	end)
end

local function starNova(cast: Cast)
	local hit = cast.hit
	gyroscope(cast, hit, function(i, t)
		return (5 + 0.35 * i) * (1 - 0.3 * clamp01(t / hit) ^ 3)
	end, 13)
	case(cast, hit, function(i, t)
		local push = clamp01(t / hit) ^ 2
		return 0.5 * push + 0.09 * push * math.sin(t * 70 + i)
	end, function()
		return 0
	end, function(t)
		return 1 + 0.45 * clamp01(t / hit) ^ 2
	end)
	for i = 1, amount(6) do
		zap(cast, hit * 0.14 * (i - 1), 6)
	end
	SoundPlayer.play("GlacierCrack", cast.to)
	onHit(cast, function()
		local center, ground = cast.to, cast.ground
		for i = 0, 7 do -- chaque cube part de son coin
			local corner =
				Vector3.new(if i % 2 == 0 then 1 else -1, if i % 4 < 2 then 1 else -1, if i < 4 then 1 else -1)
			local at = tossed(
				center + corner * CASE * 0.6,
				ground.Y + CASE * 0.4,
				Vector3.new(corner.X, 0, corner.Z) * random(7, 11),
				14 + 7 * corner.Y
			)
			local spin = anywhere() * 7
			draw("Cube", {}, random(0.8, 1.1), 0, function(part, a, t)
				local turn = math.min(t, 0.8)
				put(
					part,
					"Cube",
					CFrame.new(at(t)) * CFrame.Angles(spin.X * turn, spin.Y * turn, spin.Z * turn),
					CASE * 0.75 * vanish(a, 0.5)
				)
			end)
		end
		for i = 1, 2 do -- l'étoile de givre, debout puis couchée
			draw("Flake", {}, 0.6, 0.05 * (i - 1), function(part, a, t)
				local s = (if i == 1 then 8.5 else 6.5) * grow(t, 0.12) * vanish(a, 0.4)
				local frame = toCamera(center) * CFrame.Angles(0, 0, (if i == 1 then 1.2 else -1.6) * t)
				put(
					part,
					"Flake",
					if i == 1 then frame else CFrame.new(center) * CFrame.Angles(0, t * 3, 0) * FLAT,
					Vector3.new(s, s, s * 0.3)
				)
			end)
		end
		star(center, 8, VIOLET, 0.34)
		iceBurst(center, ground.Y, 4.6)
		wave(ground, 2, 10, VIOLET, 0.5, 0)
		wave(ground, 1, 7, CYAN, 0.6, 0.1)
		SoundPlayer.play("GlacierTinkle", center)
		SoundPlayer.play("GlacierBoom", center)
		CameraShake.impulse(center, 0.42, 50, 0.42)
	end)
end

-- ---------------------------------------------------------------- Entrée

local BEATS: { [string]: { (Cast) -> () } } = {
	FrostTornado = { tornadoBreath, tornadoStand, tornadoFreeze },
	AuroraBraid = { braidPierce, braidDrill, braidBurst },
	GlacierTomb = { tombRise, tombSeal, tombErupt },
	CrescentStorm = { crescentOne, crescentCross, crescentWheel, crescentStar },
	FrozenStar = { starCrown, starCase, starNova },
}

function GlacierAttackFx.play(cast: Cast)
	local beats = BEATS[cast.combo]
	local beat = if beats then beats[cast.beat] else nil
	if beat == nil then
		return
	end
	table.insert(casts, cast)
	areaRing(cast)
	beat(cast)
end

-- Au repos (IdleMotion). Rear : souffle de givre vers le ciel. Frost : un flocon se dessine au sol, sous ses anneaux.
function GlacierAttackFx.flourish(gesture: string, core: BasePart, floor: number)
	if QualityManager.getLevel() == "minimal" then
		return
	end
	local center = core.Position
	light(center, CYAN, 10, 0.7, 0.7)
	if gesture == "Rear" then
		local from = mouth(core)
		local direction = (core.CFrame.LookVector + UP * 0.9).Unit
		for i = 1, amount(7) do
			local size, off = random(0.35, 0.75), anywhere() * 0.8
			draw("Mist", {}, random(0.7, 1.1), 0.05 * i, function(part, a)
				put(
					part,
					"Mist",
					CFrame.new(from + direction * 6 * outCubic(a) + off * a),
					size * (0.4 + a) * vanish(a, 0.4)
				)
			end)
		end
		snow(from + direction * 3, 14, 4, 0.1)
	else
		local ground = Vector3.new(center.X, floor, center.Z) + core.CFrame.LookVector * 3
		draw("Flake", {}, 1.6, 0, function(part, a, t)
			local s = 5 * outCubic(clamp01(a * 2)) * vanish(a, 0.6)
			put(
				part,
				"Flake",
				CFrame.new(ground + UP * 0.2) * CFrame.Angles(0, t * 0.8, 0) * FLAT,
				Vector3.new(s, s, 0.6)
			)
		end)
		wave(ground, 1, 5.5, CYAN, 0.7, 0)
		snow(ground + UP, 10, 4, 0.05)
	end
end

-- Cristal de neige qui s'échappe d'une écharpe de vent
function GlacierAttackFx.ember(limb: BasePart)
	if not isFull() then
		return
	end
	local size = limb.Size
	local from = limb.CFrame
		* Vector3.new(random(-0.4, 0.4) * size.X, random(-0.3, 0.3) * size.Y, random(-0.3, 0.3) * size.Z)
	local phase, flake = random(0, TAU), math.random() < 0.3
	local kind, edge = if flake then "Flake" else "Block", if flake then random(0.18, 0.3) else random(0.08, 0.18)
	local color = if math.random() < 0.25 then VIOLET else CYAN
	draw(kind, if flake then {} else { color = color }, random(1.3, 2.1), 0, function(part, a, t)
		local sway = Vector3.new(0.5 * math.sin(2.4 * t + phase), -1.1 * t, 0.5 * math.cos(2 * t + phase))
		put(
			part,
			kind,
			CFrame.new(from + sway) * CFrame.Angles(t * 2, t * 1.6, 0),
			edge * math.min(1, a * 8) * vanish(a, 0.5)
		)
	end)
end

-- À la pose du monstre : une petite pièce cachée dans son corps. Roblox ne charge la texture d'une pièce que lorsqu'elle est
-- affichée ; sans elle, les pièces du premier tir sont grises.
function GlacierAttackFx.warm(root: BasePart)
	local part = pool.loose("Cube")
	part.Size = Vector3.one * 0.5
	part.CFrame = root.CFrame
	task.delay(WARM_TIME, function()
		part:Destroy()
	end)
end

return table.freeze(GlacierAttackFx)
