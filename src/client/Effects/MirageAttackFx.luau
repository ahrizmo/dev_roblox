--!strict
-- MirageAttackFx : les cinq attaques longues de Mirage-Seraph (AttackConfig.COMBOS), d'après les planches du porteur. Local et
-- décoratif : cible, instant des dégâts et choix de l'attaque viennent du serveur (BattleShot).
-- - SandSpiral : une spirale de sable s'enroule jusqu'à la cible, des prismes la traversent, puis elle se referme en tornade.
-- - PrismGate : une roue d'or s'ouvre et tire une tresse de cristal et de sable, qui enfle puis éclate.
-- - CrystalDome : des cristaux jaillissent du sol, un dôme de verre se ferme, puis une fleur de cristal le fait éclater.
-- - HaloBlades : auréoles à pointes lancées et lames de cristal, puis tout converge sur la cible.
-- - Monoliths : des blocs de pierre sortent du sable, frappent ensemble, puis un cube géant tombe et libère sa lumière.
-- Chaque coup dessine sa part et déborde un peu sur le suivant ; une attaque interrompue s'éteint seule.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CameraShake = require(script.Parent.CameraShake)
local MirageFxData = require(ReplicatedStorage.Shared.Config.MirageFxData)
local NexusAttackFx = require(script.Parent.NexusAttackFx)
local PiecePool = require(script.Parent.PiecePool)
local QualityManager = require(script.Parent.QualityManager)
local SoundPlayer = require(script.Parent.SoundPlayer)

type Cast = NexusAttackFx.Cast

local TAU = 2 * math.pi
local UP = Vector3.yAxis
local FLAT = CFrame.Angles(math.pi / 2, 0, 0) -- cercle couché au sol
local HALF_TURN = CFrame.Angles(0, math.pi, 0) -- l'importeur a tourné les maillages d'un demi-tour
local TURNED: { [string]: boolean } = { Blade = true, Feather = true } -- pièces qui ont un avant
local WARM_TIME = 20 -- s
local OVERLAP = 0.14 -- s : un coup déborde sur le suivant, jamais de trou

-- Neon éclaircit beaucoup : teintes assombries d'avance
local PALE = Color3.fromRGB(240, 214, 150)
local SUN = Color3.fromRGB(206, 138, 26)
local AQUA = Color3.fromRGB(22, 150, 164)

local pool = PiecePool.new("MirageAttackFx", MirageFxData, { full = 420, low = 170, minimal = 80 })
local draw, amount = pool.draw, pool.amount

local function put(part: BasePart, kind: string, frame: CFrame, scale: number | Vector3, clear: number?)
	pool.put(part, kind, if TURNED[kind] then frame * HALF_TURN else frame, scale, clear)
end

local MirageAttackFx = {}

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

-- Devant l'étoile du torse
local function heart(core: BasePart): Vector3
	return core.Position + core.CFrame.LookVector * 3
end

-- Repère au cœur, tourné vers la cible, et distance
local function aim(cast: Cast): (CFrame, number)
	local from = heart(cast.core)
	local path = cast.to - from
	if path.Magnitude < 1 then
		path = Vector3.zAxis
	end
	return lookAlong(from, path), path.Magnitude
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

-- Anneau de sable couché qui s'ouvre en tournant
local function sandRing(ground: Vector3, to: number, life: number, delay: number)
	for i = 1, 2 do
		local start, way = i * 2.6, if i == 1 then 1 else -1
		draw("Sand", {}, life, delay + 0.05 * (i - 1), function(part, a, t)
			local r = to * (0.25 + 0.75 * outCubic(a)) * (1 - 0.16 * (i - 1))
			local thick = 2.2 * vanish(a, 0.35) + 0.02
			put(
				part,
				"Sand",
				CFrame.new(ground + UP * 0.5) * CFrame.Angles(0, start + way * t * 5, 0) * FLAT,
				Vector3.new(r, r, thick),
				clamp01((a - 0.6) / 0.4)
			)
		end)
	end
end

-- Bouffée de sable : gonfle vite, monte en roulant, puis se dégonfle
local function dust(from: Vector3, drift: Vector3, size: number, life: number, delay: number)
	local turn = CFrame.Angles(random(0, TAU), random(0, TAU), 0)
	local spin = random(-1.5, 1.5)
	draw("Dust", {}, life, delay, function(part, a)
		local s = size * outCubic(clamp01(a / 0.3)) * vanish(a, 0.35)
		put(part, "Dust", CFrame.new(from + drift * outCubic(a)) * CFrame.Angles(0, spin * a, 0) * turn, s)
	end)
end

local function cloud(center: Vector3, radius: number, count: number, rise: number, delay: number)
	local total = amount(count)
	for i = 1, total do
		local out = flatAt(i / total * TAU + random(-0.3, 0.3))
		dust(
			center + out * radius * 0.35,
			out * radius * random(0.5, 0.9) + UP * rise * random(0.4, 1),
			radius * random(0.16, 0.28),
			random(0.45, 0.75),
			delay
		)
	end
end

-- Étincelles d'or et d'eau qui montent
local function sparks(center: Vector3, count: number, reach: number, delay: number)
	for i = 1, amount(count) do
		local direction, far, edge = anywhere(), reach * random(0.4, 1.1), random(0.1, 0.26)
		local color = if i % 3 == 0 then AQUA elseif i % 4 == 0 then PALE else SUN
		local sway = random(0, TAU)
		draw("Block", { color = color }, random(0.6, 1.1), delay, function(part, a, t)
			local at = center
				+ direction * far * outCubic(clamp01(a * 1.4))
				+ Vector3.new(0.4 * math.sin(4 * t + sway), 2 * a, 0.4 * math.cos(4 * t + sway))
			put(part, "Block", CFrame.new(at) * CFrame.Angles(t * 4, t * 3, sway), edge * vanish(a, 0.4))
		end)
	end
end

-- Plumes de cristal qui montent en vrille puis retombent
local function plumes(center: Vector3, count: number, reach: number, floor: number, delay: number)
	local total = amount(count)
	for i = 1, total do
		local start = i / math.max(1, total) * TAU + random(-0.3, 0.3)
		local far, rise, s = reach * random(0.5, 1), random(3, 6), random(0.5, 0.85)
		draw("Feather", {}, random(0.95, 1.5), delay, function(part, a, t)
			local angle = start + 2.4 * outCubic(a)
			local out = flatAt(angle)
			local y =
				math.max(floor + 0.15, center.Y + rise * math.sin(math.min(1, a * 1.25) * math.pi * 0.62) - 4 * a * a)
			local at = Vector3.new(center.X, y, center.Z) + out * far * outCubic(a)
			local ahead = out:Cross(UP) + UP * (0.9 - 2.2 * a)
			put(part, "Feather", lookAlong(at, ahead) * CFrame.Angles(0, 0, t * 5 + start), s * vanish(a, 0.6))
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

-- Éclats, cubes et anneaux projetés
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

-- Fleur de cristal : s'ouvre d'un coup, tremble, puis se rétracte
local function bloom(center: Vector3, size: number, life: number, delay: number)
	local turn = CFrame.Angles(random(0, TAU), random(0, TAU), random(0, TAU))
	draw("Bloom", {}, life, delay, function(part, a, t)
		put(
			part,
			"Bloom",
			CFrame.new(center) * CFrame.Angles(0, 0.7 * outCubic(a), 0) * turn,
			size * grow(t, 0.13) * vanish(a, 0.45)
		)
	end)
end

-- Gerbe de cristaux qui perce le sol. lean : penchée vers `ahead`
local function spire(base: Vector3, ahead: Vector3, lean: number, size: number, life: number, delay: number)
	local yaw = random(0, TAU)
	draw("Spire", {}, life, delay, function(part, a, t)
		local tall = size * grow(t, 0.14) * vanish(a, 0.72)
		put(
			part,
			"Spire",
			lookAlong(base - UP * 0.2, ahead)
				* CFrame.Angles(-lean, 0, 0)
				* CFrame.new(0, tall, 0)
				* CFrame.Angles(0, yaw, 0),
			Vector3.new(size * 0.8, tall, size * 0.8)
		)
	end)
end

-- Éclatement de cristal : éclair, fleur, éclats, sable
local function crystalBurst(center: Vector3, floor: number, radius: number)
	draw("Ball", { color = PALE }, 0.1, 0, function(part, a)
		put(part, "Ball", CFrame.new(center), radius * (0.7 + 0.7 * a), 0.15)
	end)
	star(center, radius * 1.4, AQUA, 0.26)
	bloom(center, radius * 1.1, 0.4, 0)
	cloud(Vector3.new(center.X, floor + 0.6, center.Z), radius * 1.4, 2 + radius * 1.2, radius * 0.4, 0.03)
	scraps({ "Bit", "Shard", "Bit" }, center, floor, 4 + radius * 2.4, 2.8 * radius, 0.24 + radius * 0.07)
	sparks(center, 4 + radius * 2, radius * 1.6, 0)
	light(center, AQUA, 9 + radius * 3, 1.6, 0.4)
	SoundPlayer.play("MirageShards", center)
end

-- Grand final, commun aux dernières frappes : la fleur géante de la planche, anneaux d'or brisés, vagues de sable
local function grandBurst(cast: Cast, center: Vector3, radius: number)
	local ground = cast.ground
	crystalBurst(center, ground.Y, radius)
	draw("Ball", { color = PALE }, 0.26, 0, function(part, a)
		put(part, "Ball", CFrame.new(center), radius * (0.8 + 1.1 * outCubic(a)) * vanish(a, 0.45), 0.1 + 0.4 * a)
		part.Color = PALE:Lerp(AQUA, clamp01(a * 1.6))
	end)
	for i = 1, 3 do -- anneaux à pointes qui s'ouvrent de travers
		local lean = CFrame.Angles(0.5 * (i - 2), 0, 0.42 * (i - 2))
		draw("Ring", {}, 0.7, 0.04 * i, function(part, a, t)
			local r = radius * (0.7 + 0.38 * i) * outCubic(clamp01(a * 1.5)) * vanish(a, 0.55)
			put(
				part,
				"Ring",
				CFrame.new(center + UP * 0.4 * i) * lean * CFrame.Angles(0, t * (4 - i), 0) * FLAT,
				Vector3.new(r, r, r * 0.3)
			)
		end)
	end
	sandRing(ground, radius * 2, 0.75, 0.04)
	wave(ground, 2, 10, SUN, 0.5, 0)
	wave(ground, 1, 7, AQUA, 0.6, 0.1)
	scraps({ "Cube", "Bit", "Shard" }, center, ground.Y, 6 + radius * 1.6, 12, 0.5)
	SoundPlayer.play("MirageShatter", center)
	SoundPlayer.play("MirageBoom", center)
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

-- ---------------------------------------------------------------- 1. SandSpiral

-- Croissants de sable qui tournent, du cœur à la cible, de plus en plus larges
local function spiral(cast: Cast, life: number, reach: (number) -> number, from: (number) -> number)
	local count = if isFull() then 13 else 7
	for i = 1, count do
		local k = (i - 0.5) / count
		draw("Sand", {}, life, 0, function(part, _a, t)
			local shown = clamp01((reach(t) - k) * 6) * clamp01((k - from(t)) * 6 + (if from(t) <= 0 then 1 else 0))
			if shown < 0.02 then
				part.Transparency = 1
				return
			end
			local frame, distance = aim(cast)
			local r = (0.9 + 2.3 * math.sin(math.pi * (0.12 + 0.62 * k))) * shown
			put(
				part,
				"Sand",
				frame * CFrame.new(0, 0, -distance * k) * CFrame.Angles(0.2, 0.2, i * 1.9 - os.clock() * 9),
				Vector3.new(r, r, distance / count * 2.2)
			)
		end)
	end
	for i = 1, 2 do -- deux auréoles à la source
		draw("Ring", {}, life, 0, function(part, a, t)
			local frame = aim(cast)
			local s = (if i == 1 then 2.6 else 1.6) * grow(t, 0.16) * vanish(a, 0.85)
			put(
				part,
				"Ring",
				frame * CFrame.new(0, 0, -0.9 * (i - 1)) * CFrame.Angles(0, 0, (if i == 1 then 4 else -6) * os.clock()),
				s
			)
		end)
	end
end

local function spiralOpen(cast: Cast)
	spiral(cast, cast.length + OVERLAP, function(t)
		return 1.2 * clamp01(t / cast.hit) ^ 1.3
	end, function()
		return 0
	end)
	SoundPlayer.play("MirageCast", cast.core)
	SoundPlayer.play("MirageSand", cast.core)
	onHit(cast, function()
		crystalBurst(cast.to, cast.ground.Y, 1.9)
		sandRing(cast.ground, 4.5, 0.6, 0)
	end)
end

local function spiralShoot(cast: Cast)
	local hit = cast.hit
	spiral(cast, cast.length + OVERLAP, function()
		return 1.2
	end, function(t)
		return clamp01((t - hit) / math.max(0.1, cast.length - hit)) ^ 1.4
	end)
	local count = math.max(3, amount(7))
	for i = 1, count do -- prismes tirés dans l'axe de la spirale
		local start = hit * 0.62 * (i - 1) / count
		local flight = hit - start - 0.03 * (count - i)
		local side = i * 2.4
		draw("Shard", {}, flight, start, function(part, a, t)
			local frame, distance = aim(cast)
			local k = a * a * 0.6 + a * 0.4
			local r = 1.5 * math.sin(math.pi * k)
			local angle = side + 5 * a
			put(
				part,
				"Shard",
				frame
					* CFrame.new(math.cos(angle) * r, math.sin(angle) * r, -distance * k)
					* CFrame.Angles(0, 0, t * 12),
				Vector3.new(1.9, 1.9, 1.7) * grow(t, 0.08)
			)
		end)
		task.delay(start + flight, function()
			star(cast.to + anywhere() * 0.8, 1.7, AQUA, 0.2)
			SoundPlayer.play("MirageTink", cast.to)
		end)
	end
	SoundPlayer.play("MirageCast", cast.core)
	onHit(cast, function()
		crystalBurst(cast.to, cast.ground.Y, 2.6)
	end)
end

local function spiralClose(cast: Cast)
	local hit = cast.hit
	local count = if isFull() then 9 else 5
	for i = 1, count do -- tornade autour de la cible, qui se resserre
		local high = (i - 1) / (count - 1)
		draw("Sand", {}, hit, 0, function(part, a, t)
			local squeeze = 1 - 0.62 * a ^ 3
			local r = (1.9 + 3 * high) * squeeze * grow(t - 0.02 * i, hit * 0.4)
			put(
				part,
				"Sand",
				CFrame.new(cast.ground + UP * (0.5 + 7.4 * high * (1 - 0.35 * a ^ 3)))
					* CFrame.Angles(0.1 * math.sin(i), i * 2.1 - t * (9 + 10 * a), 0)
					* FLAT,
				Vector3.new(math.max(0.02, r), math.max(0.02, r), 3.4)
			)
		end)
	end
	local ringed = if isFull() then 8 else 5
	for i = 1, ringed do -- prismes en couronne, pointés vers la cible, qui plongent
		draw("Shard", {}, hit, 0, function(part, a, t)
			local angle = i / ringed * TAU + t * 2.6
			local dive = clamp01((a - 0.6) / 0.4) ^ 2
			local out = flatAt(angle)
			local at = cast.to + out * (6 * (1 - dive) + 0.7) + UP * (3.6 * (1 - dive))
			put(part, "Shard", lookAlong(at, cast.to - at) * CFrame.Angles(0, 0, t * 6), 1.25 * grow(t, hit * 0.35))
		end)
	end
	SoundPlayer.play("MirageSand", cast.to)
	SoundPlayer.play("MirageGate", cast.to)
	onHit(cast, function()
		grandBurst(cast, cast.to, 4.4)
	end)
end

-- ---------------------------------------------------------------- 2. PrismGate

-- La roue d'or, devant le séraphin
local function gate(cast: Cast, life: number, size: (number, number) -> number, speed: number)
	draw("Gate", {}, life, 0, function(part, a, t)
		local frame = aim(cast)
		local s = math.max(0.02, size(a, t))
		put(
			part,
			"Gate",
			frame * CFrame.new(0, 0, -2.6) * CFrame.Angles(0, 0, os.clock() * speed),
			Vector3.new(s, s, s * 1.4)
		)
	end)
	draw("Ring", {}, life, 0, function(part, a, t)
		local frame = aim(cast)
		local s = math.max(0.02, size(a, t) * 0.46)
		put(part, "Ring", frame * CFrame.new(0, 0, -4) * CFrame.Angles(0, 0, -os.clock() * speed * 2), s)
	end)
	local count = if isFull() then 8 else 4
	for i = 1, count do -- cristaux en orbite sur le bord
		draw("Bit", {}, life, 0, function(part, a, t)
			local frame = aim(cast)
			local s = size(a, t)
			local angle = i / count * TAU - os.clock() * speed * 0.7
			local at = frame
				* Vector3.new(math.cos(angle) * s * 1.22, math.sin(angle) * s * 1.22, 0.6 * math.sin(t * 5 + i) - 2.6)
			put(part, "Bit", CFrame.new(at) * CFrame.Angles(0, t * 4 + i, 0), math.max(0.02, 0.1 * s))
		end)
	end
end

-- Tresse de cristal et de sable, de la roue à la cible
local function braid(
	cast: Cast,
	life: number,
	wide: (number, number) -> number,
	from: (number) -> number,
	reach: (number) -> number
)
	local tiles = if isFull() then 9 else 6
	for i = 1, tiles do
		draw("Braid", {}, life, 0, function(part, _a, t)
			local k0, k1 = math.max((i - 1) / tiles, from(t)), math.min(i / tiles, reach(t))
			if k1 - k0 < 0.004 then
				part.Transparency = 1
				return
			end
			local frame, distance = aim(cast)
			local w = math.max(0.02, wide((k0 + k1) / 2, t))
			put(
				part,
				"Braid",
				frame * CFrame.new(0, 0, -distance * (k0 + k1) / 2) * CFrame.Angles(0, 0, -os.clock() * 7),
				Vector3.new(w, w, distance * (k1 - k0) / 2)
			)
		end)
	end
	draw("Rod", { color = PALE }, life, 0, function(part, _a, t) -- fil de lumière au centre
		local k0, k1 = from(t), reach(t)
		local frame, distance = aim(cast)
		local long = distance * math.max(0, k1 - k0)
		if long < 0.1 then
			part.Transparency = 1
			return
		end
		local w = 0.75 * wide(0.5, t)
		put(
			part,
			"Rod",
			frame * CFrame.new(0, 0, -distance * (k0 + k1) / 2) * CFrame.Angles(0, math.pi / 2, 0),
			Vector3.new(long, w, w)
		)
	end)
	for i = 1, 3 do -- petites auréoles qui glissent le long du tir
		draw("Ring", {}, life, 0, function(part, _a, t)
			local k = (i / 3 + os.clock() * 0.9) % 1
			local shown = clamp01((reach(t) - k) * 8) * clamp01((k - from(t)) * 8) * math.sin(math.pi * k) ^ 0.5
			local frame, distance = aim(cast)
			put(
				part,
				"Ring",
				frame * CFrame.new(0, 0, -distance * k) * CFrame.Angles(0.25, 0, os.clock() * 5),
				math.max(0.02, 2.1 * wide(k, t) * shown)
			)
		end)
	end
end

-- Gerbe continue là où la tresse frappe
local function grind(cast: Cast, from: number, to: number)
	local count = amount(12)
	for i = 1, count do
		local start = from + (to - from) * (i - 1) / math.max(1, count)
		task.delay(start, function()
			scraps({ if i % 2 == 0 then "Bit" else "Shard" }, cast.to, cast.ground.Y, 1, 8, 0.3)
			if i % 4 == 0 then
				star(cast.to + anywhere() * 0.7, 1.9, AQUA, 0.2)
			end
		end)
	end
end

local GATE = 4.8

local function gateOpen(cast: Cast)
	local open = cast.hit * 0.62
	gate(cast, cast.length + OVERLAP, function(_a, t)
		return GATE * grow(t, open)
	end, 1.6)
	for i = 1, amount(12) do -- lumière aspirée par la roue
		local direction, far = anywhere(), random(4, 7)
		draw("Block", { color = if i % 2 == 0 then AQUA else SUN }, open, random(0, open * 0.4), function(part, a, t)
			local at = heart(cast.core) + direction * far * (1 - a * a)
			put(part, "Block", CFrame.new(at) * CFrame.Angles(t * 6, t * 5, i), 0.24 * math.sin(math.pi * a) + 0.01)
		end)
	end
	braid(cast, cast.length + OVERLAP, function(k)
		return 0.9 * (0.7 + 0.3 * k)
	end, function()
		return 0
	end, function(t)
		return clamp01((t - open) / (cast.hit - open)) ^ 1.2
	end)
	SoundPlayer.play("MirageGate", cast.core)
	task.delay(open, function()
		SoundPlayer.play("MirageCast", cast.core)
	end)
	onHit(cast, function()
		crystalBurst(cast.to, cast.ground.Y, 1.9)
		grind(cast, 0.08, cast.length - cast.hit)
	end)
end

local function gateHold(cast: Cast)
	local hit = cast.hit
	gate(cast, cast.length + OVERLAP, function(_a, t)
		return GATE * (1 + 0.1 * math.sin(clamp01(t / hit) * math.pi))
	end, 3)
	braid(cast, cast.length + OVERLAP, function(k, t)
		local pulse = math.exp(-((k - clamp01(t / hit)) * 5) ^ 2) -- un renflement court jusqu'à la cible
		return 0.9 * (0.7 + 0.3 * k) + 0.4 * clamp01(t / hit) + 0.5 * pulse
	end, function()
		return 0
	end, function()
		return 1
	end)
	grind(cast, 0, cast.length)
	SoundPlayer.play("MirageCast", cast.core)
	onHit(cast, function()
		crystalBurst(cast.to, cast.ground.Y, 2.6)
		sandRing(cast.ground, 5, 0.6, 0)
		SoundPlayer.play("MirageCrack", cast.to)
	end)
end

local function gateBurst(cast: Cast)
	local hit = cast.hit
	gate(cast, cast.length + 0.3, function(a, t)
		return GATE * (1 + 0.28 * clamp01(t / hit) ^ 2) * vanish(a, 0.72)
	end, 6)
	braid(cast, hit + 0.3, function(k, t)
		return 1.02 + 0.75 * clamp01(t / hit) ^ 2 + 0.1 * math.sin(k * 20 - t * 26)
	end, function(t)
		return clamp01((t - hit) / 0.28) ^ 1.3
	end, function()
		return 1
	end)
	grind(cast, 0, hit * 0.9)
	SoundPlayer.play("MirageGate", cast.core)
	onHit(cast, function()
		grandBurst(cast, cast.to, 4.6)
	end)
end

-- ---------------------------------------------------------------- 3. CrystalDome

local DOME = 5.2

local function domeSpikes(cast: Cast)
	local hit = cast.hit
	local count = if isFull() then 7 else 5
	for i = 1, count do -- l'un après l'autre, en se rapprochant
		local start = hit * 0.8 * (i - 1) / count
		local out = flatAt(i * 2.4)
		local far = 5 - 2.4 * i / count
		task.delay(start, function()
			local base = cast.ground + out * far
			spire(base, -out, 0.32, random(1.5, 2.1), cast.length + OVERLAP - start, 0)
			scraps({ "Bit", "Cube" }, base + UP * 0.4, cast.ground.Y, 3, 4, 0.24)
			dust(base + UP * 0.4, UP * 0.8, 0.8, 0.45, 0)
			SoundPlayer.play("MirageGrow", base)
		end)
	end
	SoundPlayer.play("MirageCast", cast.core)
	onHit(cast, function()
		spire(cast.ground, Vector3.zAxis, 0, 3.1, cast.length - hit + OVERLAP, 0)
		crystalBurst(cast.to, cast.ground.Y, 2)
	end)
end

-- Dôme de verre et ses joints de lumière
local function glass(
	cast: Cast,
	life: number,
	radius: (number) -> number,
	shake: (number) -> number,
	heat: (number) -> number
)
	draw("Dome", {}, life, 0, function(part, _a, t)
		local r = math.max(0.02, radius(t))
		local jolt = shake(t)
		put(
			part,
			"Dome",
			CFrame.new(cast.ground + UP * (0.5 * r) + anywhere() * jolt) * CFrame.Angles(0, 0.4, 0),
			r,
			0.35 - 0.2 * heat(t)
		)
	end)
	draw("Web", { color = SUN }, life, 0, function(part, _a, t)
		local r = math.max(0.02, radius(t))
		put(part, "Web", CFrame.new(cast.ground + UP * (0.5 * r)) * CFrame.Angles(0, 0.4, 0), r)
		part.Color = AQUA:Lerp(PALE, clamp01(heat(t) + 0.2 * math.sin(t * 20)))
	end)
	for i = 1, 3 do -- anneaux d'or en orbite autour du dôme
		draw("Ring", {}, life, 0, function(part, _a, t)
			local r = math.max(0.02, radius(t) * (1.12 + 0.12 * i))
			put(
				part,
				"Ring",
				CFrame.new(cast.ground + UP * (0.6 + 1.1 * i))
					* CFrame.Angles(
						0.3 * math.sin(os.clock() * 2 + i * 2),
						os.clock() * (2.4 - i * 0.7),
						0.28 * (i - 2)
					)
					* FLAT,
				Vector3.new(r, r, r * 0.3)
			)
		end)
	end
end

local function domeClose(cast: Cast)
	local hit = cast.hit
	glass(cast, cast.length + OVERLAP, function(t)
		return DOME * grow(t, hit * 0.75)
	end, function()
		return 0
	end, function(t)
		return 0.4 * clamp01(t / cast.length)
	end)
	draw("Sigil", { color = SUN }, cast.length + OVERLAP, 0, function(part, _a, t)
		local r = 7 * grow(t, hit * 0.6)
		put(
			part,
			"Sigil",
			CFrame.new(cast.ground + UP * 0.2) * CFrame.Angles(0, os.clock() * 0.8, 0),
			Vector3.new(r, 1, r)
		)
	end)
	for i = 1, amount(8) do -- éclats aspirés vers le verre
		local direction, far = anywhere(), random(8, 12)
		draw("Bit", {}, hit * random(0.5, 0.9), 0, function(part, a, t)
			local out = Vector3.new(direction.X, math.abs(direction.Y) * 0.8, direction.Z)
			local at = cast.ground + out * (DOME + (far - DOME) * (1 - a * a))
			put(part, "Bit", CFrame.new(at) * CFrame.Angles(t * 8, i, t * 6), 0.5 * math.sin(math.pi * a) + 0.02)
		end)
	end
	SoundPlayer.play("MirageGate", cast.ground)
	SoundPlayer.play("MirageGrow", cast.ground)
	onHit(cast, function()
		star(cast.to, 4.2, PALE, 0.3)
		crystalBurst(cast.to, cast.ground.Y, 2.4)
		SoundPlayer.play("MirageCrack", cast.to)
		CameraShake.impulse(cast.to, 0.14, 40, 0.22)
	end)
end

local function domeBloom(cast: Cast)
	local hit = cast.hit
	glass(cast, hit, function(t)
		return DOME * (1 - 0.16 * clamp01(t / hit) ^ 2)
	end, function(t)
		return 0.22 * clamp01(t / hit) ^ 2
	end, function(t)
		return 0.4 + 0.6 * clamp01(t / hit)
	end)
	draw("Bloom", {}, hit, 0, function(part, a, t) -- la fleur pousse à l'intérieur
		put(part, "Bloom", CFrame.new(cast.ground + UP * 2) * CFrame.Angles(0, t * 2, 0), 0.6 + 2.6 * a * a)
	end)
	draw("Sigil", { color = SUN }, cast.length + 0.3, 0, function(part, a, t)
		local r = 7 * (1 + 0.35 * outCubic(clamp01((t - hit) / 0.3))) * vanish(a, 0.7)
		put(
			part,
			"Sigil",
			CFrame.new(cast.ground + UP * 0.2) * CFrame.Angles(0, os.clock() * 2.4, 0),
			Vector3.new(r, 1, r)
		)
		part.Color = SUN:Lerp(PALE, clamp01(t / hit))
	end)
	SoundPlayer.play("MirageCrack", cast.ground)
	onHit(cast, function()
		local center = cast.ground + UP * 2.4
		grandBurst(cast, center, 4.6)
		bloom(center, 6.4, 0.75, 0) -- la fleur géante de la planche
		local count = if isFull() then 6 else 3
		for i = 1, count do
			local out = flatAt(i / count * TAU + 0.5)
			spire(cast.ground + out * 5.4, out, 0.5, random(1.3, 1.9), 0.75, 0.05)
		end
	end)
end

-- ---------------------------------------------------------------- 4. HaloBlades

-- Lame qui balaie autour de la cible, suivie d'un croissant de sable. way : sens
local function slash(cast: Cast, start: number, way: number, lean: number, size: number)
	local yaw = random(-0.4, 0.4)
	local function plane(): CFrame
		local away = cast.core.Position - cast.to
		return CFrame.new(cast.to) * CFrame.Angles(0, math.atan2(away.X, away.Z) + yaw, 0) * CFrame.Angles(0, 0, lean)
	end
	draw("Blade", {}, 0.4, start, function(part, a, t)
		local angle = way * (-1.9 + 3.8 * outCubic(clamp01(a * 1.5)))
		local s = size * 0.72 * grow(t, 0.07) * vanish(a, 0.6)
		put(
			part,
			"Blade",
			plane()
				* CFrame.Angles(0, angle, 0)
				* CFrame.new(0, 0, size)
				* CFrame.Angles(0, way * 1.2, way * math.pi / 2),
			s
		)
	end)
	draw("Sand", {}, 0.34, start + 0.05, function(part, a, t)
		local r = size * (0.95 + 0.25 * outCubic(a))
		put(
			part,
			"Sand",
			plane() * CFrame.Angles(0, way * (0.4 + t * 5), 0) * FLAT,
			Vector3.new(r, r, 2.2 * vanish(a, 0.2) + 0.02),
			a * a
		)
	end)
	draw("Halo", { color = AQUA }, 0.3, start + 0.05, function(part, a)
		local r = size * (0.75 + 0.35 * outCubic(a))
		put(part, "Halo", plane() * FLAT, Vector3.new(r, r, 4 * (1 - a) + 0.1), a * a)
	end)
	task.delay(start, function()
		SoundPlayer.play("MirageSwing", cast.to)
	end)
end

local function haloThrow(cast: Cast)
	local hit = cast.hit
	local side = if cast.beat % 2 == 0 then -1 else 1
	draw("Ring", {}, cast.length + OVERLAP, 0, function(part, a, t)
		-- part de la main, vole en courbe, traverse la cible et s'éloigne en rétrécissant
		local k = clamp01(t / hit)
		local hand = (if side > 0 then cast.handR else cast.handL).Position
		local path = cast.to - hand
		local across = path:Cross(UP)
		local bend = (if across.Magnitude > 0.1 then across.Unit else Vector3.xAxis) * side * 5 * math.sin(math.pi * k)
		local at = hand + path * (k ^ 1.4) + bend + UP * 1.6 * math.sin(math.pi * k)
		if t > hit then
			at = cast.to + (if path.Magnitude > 0.1 then path.Unit else Vector3.zAxis) * 9 * (t - hit)
		end
		local s = 3.1 * grow(t, hit * 0.4) * vanish(a, 0.7)
		put(part, "Ring", CFrame.new(at) * CFrame.Angles(0.35 * side, os.clock() * 16, 0) * FLAT, s)
		if t < hit and math.random() < 0.35 then
			sparks(at, 1, 0.8, 0)
		end
	end)
	slash(cast, math.max(0, hit - 0.14), side, 0.42 * side, 3.8)
	SoundPlayer.play("MirageSwing", cast.core)
	onHit(cast, function()
		crystalBurst(cast.to, cast.ground.Y, 1.8 + 0.25 * cast.beat)
		SoundPlayer.play("MirageRing", cast.to)
	end)
end

local function haloCross(cast: Cast)
	local hit = cast.hit
	for i = 1, 3 do -- trois auréoles croisées qui se referment
		draw("Ring", {}, hit, 0, function(part, a, t)
			local r = (6.4 - 3.4 * a ^ 2) * grow(t, hit * 0.3)
			put(
				part,
				"Ring",
				CFrame.new(cast.to)
					* CFrame.Angles(i * 1.05 + t * 2.4, i * 2.1 + t * 3.2, 0)
					* CFrame.Angles(0, 0, t * 6),
				Vector3.new(r, r, r * 0.6)
			)
		end)
	end
	local count = if isFull() then 8 else 5
	for i = 1, count do -- lames suspendues en couronne, puis plongeon
		draw("Blade", {}, cast.length + OVERLAP, 0.015 * i, function(part, a, t)
			local dive = clamp01((t - hit * 0.62) / (hit * 0.36)) ^ 2
			local out = flatAt(i / count * TAU + 1.6 * clamp01(t / hit))
			local at = cast.to + out * (5.8 - 4 * dive) + UP * (5.4 * (1 - dive) + 0.4)
			local shown = 2.5 * grow(t, hit * 0.35) * vanish(a, 0.7)
			put(part, "Blade", lookAlong(at, cast.to - at) * CFrame.Angles(0, 0, (1 - dive) * t * 5), shown)
		end)
	end
	draw("Sigil", { color = SUN }, cast.length + 0.2, 0, function(part, a, t)
		local r = 6.2 * grow(t, hit * 0.4) * vanish(a, 0.75)
		put(part, "Sigil", CFrame.new(cast.ground + UP * 0.2) * CFrame.Angles(0, -t * 2, 0), Vector3.new(r, 1, r))
	end)
	SoundPlayer.play("MirageGate", cast.to)
	task.delay(hit * 0.62, function()
		SoundPlayer.play("MirageSwing", cast.to)
	end)
	onHit(cast, function()
		grandBurst(cast, cast.to, 4.2)
		plumes(cast.to, 8, 6, cast.ground.Y, 0.05)
		SoundPlayer.play("MirageRing", cast.to)
	end)
end

-- ---------------------------------------------------------------- 5. Monoliths

local STONES = 6

-- Cube de pierre au cœur lumineux. heat : lueur dans les fentes (0 à 1)
local function monolith(life: number, delay: number, place: (number, number) -> (CFrame, number), heat: number)
	draw("Cube", {}, life, delay, function(part, a, t)
		local frame, s = place(a, t)
		put(part, "Cube", frame, math.max(0.02, s))
	end)
	draw("Block", { color = SUN }, life, delay, function(part, a, t)
		local frame, s = place(a, t)
		put(part, "Block", frame, math.max(0.02, s * 1.72))
		part.Color = SUN:Lerp(PALE, heat * (0.5 + 0.5 * math.sin(t * 12)))
	end)
end

-- Place d'un bloc dans la ronde
local function stoneSpot(cast: Cast, i: number): CFrame
	local t = os.clock()
	local angle = i / STONES * TAU + t * 1.1
	return CFrame.new(cast.ground + flatAt(angle) * 5.6 + UP * (3.4 + 1.1 * math.sin(i * 2 + t * 2)))
		* CFrame.Angles(t * 0.9 + i, t * 1.2, 0)
end

local function stonesRise(cast: Cast)
	local hit = cast.hit
	for i = 1, STONES do
		local start = hit * 0.3 * (i - 1) / STONES
		monolith(cast.length + OVERLAP - start, start, function(_a, t)
			local spot = stoneSpot(cast, i)
			local k = outCubic(clamp01(t / (hit * 0.5)))
			local low = Vector3.new(spot.Position.X, cast.ground.Y - 1.2, spot.Position.Z)
			return CFrame.new(low:Lerp(spot.Position, k)) * spot.Rotation, 0.95
		end, 0.2)
		task.delay(start, function()
			local at = stoneSpot(cast, i).Position
			local base = Vector3.new(at.X, cast.ground.Y + 0.4, at.Z)
			cloud(base, 1.8, 3, 1, 0)
			SoundPlayer.play("MirageStone", base)
		end)
	end
	draw("Cube", {}, hit * 0.5, hit * 0.5, function(part, a, t) -- un premier bloc frappe
		local from = heart(cast.core)
		put(
			part,
			"Cube",
			CFrame.new(from:Lerp(cast.to, a * a) + UP * 2 * math.sin(math.pi * a)) * CFrame.Angles(t * 9, t * 7, 0),
			1.1
		)
	end)
	onHit(cast, function()
		crystalBurst(cast.to, cast.ground.Y, 1.8)
		scraps({ "Cube" }, cast.to, cast.ground.Y, 7, 8, 0.34)
		SoundPlayer.play("MirageRock", cast.to)
	end)
end

local function stonesCrush(cast: Cast)
	local hit = cast.hit
	for i = 1, STONES do -- tous les blocs se jettent sur la cible, puis remontent s'assembler
		monolith(cast.length + OVERLAP, 0, function(_a, t)
			local spot = stoneSpot(cast, i)
			local back = clamp01(t / (hit * 0.55))
			local slam = clamp01((t - hit * 0.55) / (hit * 0.45)) ^ 2.4
			local out = spot.Position - cast.to
			local near = cast.to + (if out.Magnitude > 0.1 then out.Unit else Vector3.xAxis) * 1.5
			local at = (spot.Position + out * 0.22 * math.sin(back * math.pi * 0.5)):Lerp(near, slam)
			if t > hit then
				local rise = outCubic(clamp01((t - hit) / math.max(0.1, cast.length - hit)))
				local slot =
					Vector3.new(if i % 2 == 0 then 0.8 else -0.8, if i > 3 then 0.8 else -0.8, (i % 3 - 1) * 0.9)
				at = near:Lerp(cast.ground + UP * 10 + slot, rise)
			end
			return CFrame.new(at) * spot.Rotation, 0.95
		end, 0.6)
	end
	draw("Sigil", { color = SUN }, cast.length + OVERLAP, 0, function(part, _a, t)
		local r = 6 * grow(t, hit)
		put(part, "Sigil", CFrame.new(cast.ground + UP * 0.2) * CFrame.Angles(0, os.clock(), 0), Vector3.new(r, 1, r))
	end)
	SoundPlayer.play("MirageStone", cast.to)
	onHit(cast, function()
		crystalBurst(cast.to, cast.ground.Y, 2.4)
		scraps({ "Cube", "Bit" }, cast.to, cast.ground.Y, 10, 10, 0.4)
		sandRing(cast.ground, 5.5, 0.6, 0)
		SoundPlayer.play("MirageRock", cast.to)
		CameraShake.impulse(cast.to, 0.16, 40, 0.24)
	end)
end

local function stoneFall(cast: Cast)
	local hit = cast.hit
	monolith(hit, 0, function(a, t)
		local fall = clamp01((a - 0.6) / 0.4) ^ 2.2
		local s = 1.5 + 1.6 * outBack(clamp01(a / 0.4))
		local at = (cast.ground + UP * (10 + 1.4 * math.sin(clamp01(a / 0.6) * math.pi))):Lerp(
			cast.ground + UP * 3,
			fall
		)
		return CFrame.new(at) * CFrame.Angles(0.5 * (1 - fall), t * (3 - 2 * fall), 0.4 * (1 - fall)), s
	end, 1)
	draw("Sigil", { color = SUN }, cast.length + 0.4, 0, function(part, a, t)
		local r = (6 + 2 * clamp01(t / hit)) * vanish(a, 0.75)
		put(
			part,
			"Sigil",
			CFrame.new(cast.ground + UP * 0.2) * CFrame.Angles(0, os.clock() * 2, 0),
			Vector3.new(r, 1, r)
		)
	end)
	SoundPlayer.play("MirageGate", cast.to)
	onHit(cast, function()
		local ground = cast.ground
		local center = ground + UP * 2.6
		grandBurst(cast, center, 4.4)
		draw("Rod", { color = PALE }, 0.6, 0, function(part, a) -- colonne de lumière
			local w = 4.6 * grow(a * 0.6, 0.08) * vanish(a, 0.3)
			put(
				part,
				"Rod",
				CFrame.new(ground + UP * 11) * CFrame.Angles(0, 0, math.pi / 2),
				Vector3.new(22, w, w),
				0.25 + 0.6 * a
			)
			part.Color = PALE:Lerp(SUN, a)
		end)
		star(ground + UP * 6, 5.4, PALE, 0.5)
		scraps({ "Cube" }, center, ground.Y, 14, 13, 0.6)
		plumes(center, 16, 7.5, ground.Y, 0.04)
		SoundPlayer.play("MirageRock", ground)
	end)
end

-- ---------------------------------------------------------------- Entrée

local BEATS: { [string]: { (Cast) -> () } } = {
	SandSpiral = { spiralOpen, spiralShoot, spiralClose },
	PrismGate = { gateOpen, gateHold, gateBurst },
	CrystalDome = { domeSpikes, domeClose, domeBloom },
	HaloBlades = { haloThrow, haloThrow, haloThrow, haloCross },
	Monoliths = { stonesRise, stonesCrush, stoneFall },
}

function MirageAttackFx.play(cast: Cast)
	local beats = BEATS[cast.combo]
	local beat = if beats then beats[cast.beat] else nil
	if beat == nil then
		return
	end
	table.insert(casts, cast)
	areaRing(cast)
	beat(cast)
end

-- Au repos (IdleMotion). Radiance : plumes et étincelles derrière ses ailes. Sandglass : un tourbillon de sable à ses pieds.
function MirageAttackFx.flourish(gesture: string, core: BasePart, floor: number)
	if QualityManager.getLevel() == "minimal" then
		return
	end
	local center = core.Position
	local ground = Vector3.new(center.X, floor, center.Z)
	light(center, SUN, 10, 0.8, 0.7)
	if gesture == "Radiance" then
		local behind = center - core.CFrame.LookVector * 3 + UP
		plumes(behind, 9, 7, floor, 0)
		sparks(behind, 14, 6, 0)
	else
		for i = 1, 3 do
			draw("Sand", {}, 1.7, 0.1 * i, function(part, a, t)
				local r = (4.6 - 0.9 * i) * outCubic(clamp01(a * 2)) * vanish(a, 0.6)
				put(
					part,
					"Sand",
					CFrame.new(ground + UP * (0.3 + 0.9 * i * a))
						* CFrame.Angles(0, i * 2 + t * (2.4 + i * 0.6), 0)
						* FLAT,
					Vector3.new(math.max(0.02, r), math.max(0.02, r), 2)
				)
			end)
		end
		sparks(center - UP * 2, 8, 4, 0.05)
	end
end

-- Étincelle qui s'échappe d'une aile, parfois une plume de cristal
function MirageAttackFx.ember(limb: BasePart)
	if not isFull() then
		return
	end
	local size = limb.Size
	local from = limb.CFrame
		* Vector3.new(random(-0.4, 0.4) * size.X, random(-0.3, 0.4) * size.Y, random(-0.2, 0.3) * size.Z)
	local phase = random(0, TAU)
	if math.random() < 0.14 then
		draw("Feather", {}, 2, 0, function(part, a, t)
			local at = from + Vector3.new(0.8 * math.sin(2 * t + phase), -1.7 * t, 0.8 * math.cos(2 * t + phase))
			put(
				part,
				"Feather",
				CFrame.new(at) * CFrame.Angles(0.5 * math.sin(3 * t), phase + t * 1.5, 0.6 * math.cos(3 * t)),
				0.5 * math.min(1, a * 6) * vanish(a, 0.6)
			)
		end)
		return
	end
	local edge = random(0.1, 0.22)
	local color = if math.random() < 0.4 then AQUA else SUN
	draw("Block", { color = color }, random(1.2, 2), 0, function(part, a, t)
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
function MirageAttackFx.warm(root: BasePart)
	local part = pool.loose("Bit")
	part.Size = Vector3.one * 0.5
	part.CFrame = root.CFrame
	task.delay(WARM_TIME, function()
		part:Destroy()
	end)
end

return table.freeze(MirageAttackFx)
