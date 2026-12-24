--!strict
-- AttackFx : effets visuels des attaques des monstres posés (AttackConfig : frappe + impact). Local et décoratif.
-- Les attaques sont très fréquentes (8 monstres par voie, plus d'une par seconde chacun) : les pièces viennent d'une
-- réserve, une seule boucle les anime toutes, et leur nombre est plafonné selon la qualité visuelle.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AttackConfig = require(ReplicatedStorage.Shared.Config.AttackConfig)
local QualityConfig = require(ReplicatedStorage.Shared.Config.QualityConfig)
local QualityManager = require(script.Parent.QualityManager)
local SoundPlayer = require(script.Parent.SoundPlayer)

-- Une attaque en cours, vue par les effets
export type Strike = {
	def: AttackConfig.AttackDef,
	colors: { Color3 },
	from: Vector3, -- départ (tête, bras, queue...)
	to: Vector3, -- centre de la cible
	ground: Vector3, -- sol sous la cible
	power: number, -- taille des effets (rareté)
	target: BasePart?, -- ennemi visé : `to` et `ground` le suivent jusqu'à l'impact
	time: number, -- secondes avant l'impact (dégâts du serveur)
	area: number, -- rayon des dégâts de zone (studs), 0 = cible seule
}

-- step(pièce, avancée 0..1) place la pièce
type Step = (Part, number) -> ()
type Piece = { part: Part, start: number, life: number, step: Step }

local MAX_PIECES: { [QualityConfig.Level]: number } = { full = 260, low = 110, minimal = 60 }
local COUNT_FACTOR: { [QualityConfig.Level]: number } = { full = 1, low = 0.5, minimal = 0.35 }
local MIN_TIME = 0.03 -- s : frappe partie en retard (image longue)
local HIDDEN = CFrame.new(0, -5000, 0) -- pièces de la réserve, hors de vue
local EMITTERS = 10
local SHAPES: { [AttackConfig.Shape]: Enum.PartType } = {
	Block = Enum.PartType.Block,
	Ball = Enum.PartType.Ball,
	Wedge = Enum.PartType.Wedge,
}
local TAU = 2 * math.pi

local AttackFx = {}

local folder: Folder? = nil
local free: { Part } = {}
local pieces: { Piece } = {}
local homing: { [Strike]: boolean } = {} -- frappes en route, qui suivent leur cible
local emitters: { { at: Attachment, emitter: ParticleEmitter } } = {}
local nextEmitter = 0

local function getFolder(): Folder
	local existing = folder
	if existing and existing.Parent then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = "AttackFx"
	created.Parent = Workspace
	folder = created
	return created
end

local function amount(count: number): number
	return math.max(1, math.round(count * COUNT_FACTOR[QualityManager.getLevel()]))
end

local function random(min: number, max: number): number
	return min + math.random() * (max - min)
end

local function release(part: Part)
	part.CFrame = HIDDEN
	part.Transparency = 1
	table.insert(free, part)
end

-- La cible avance : le point d'impact avance avec elle (une cible éliminée laisse le sien où elle est tombée)
local function follow(strike: Strike)
	local target = strike.target
	if target and target.Parent then
		local position = target.Position
		strike.to = position
		strike.ground = Vector3.new(position.X, strike.ground.Y, position.Z)
	end
end

local function onRender()
	local now = os.clock()
	for strike in homing do
		follow(strike)
	end
	local index = 1
	while index <= #pieces do
		local piece = pieces[index]
		local alpha = (now - piece.start) / piece.life
		if alpha >= 1 then
			release(piece.part)
			pieces[index] = pieces[#pieces]
			pieces[#pieces] = nil
		else
			if alpha >= 0 then
				piece.step(piece.part, alpha)
			end
			index += 1
		end
	end
end

-- Une pièce animée pendant `life` s, après `delay` s. Au plafond, elle est simplement oubliée.
-- matter : matière éclairée par le monde (roche, poussière, pétale) au lieu d'une lueur.
local function emit(
	shape: AttackConfig.Shape,
	size: Vector3,
	color: Color3,
	life: number,
	delay: number,
	step: Step,
	matter: boolean?
)
	if #pieces >= MAX_PIECES[QualityManager.getLevel()] then
		return
	end
	local part = table.remove(free)
	if part == nil then
		local created = Instance.new("Part")
		created.Anchored = true
		created.CanCollide = false
		created.CanQuery = false -- ne gêne ni la visée du grappin ni la fiche au survol
		created.CanTouch = false
		created.CastShadow = false
		created.Parent = getFolder()
		part = created
	end
	local piece = part :: Part
	piece.Material = if matter then Enum.Material.SmoothPlastic else Enum.Material.Neon
	piece.Shape = SHAPES[shape]
	piece.Size = size
	piece.Color = color
	piece.Transparency = 1
	piece.CFrame = HIDDEN
	table.insert(pieces, { part = piece, start = os.clock() + delay, life = life, step = step })
end

-- Éclat de particules : quelques émetteurs qui servent à tour de rôle.
local function sparks(position: Vector3, color: Color3, count: number, power: number)
	nextEmitter = nextEmitter % EMITTERS + 1
	local entry = emitters[nextEmitter]
	if entry == nil then
		local at = Instance.new("Attachment")
		at.Name = "AttackSparks"
		at.Parent = Workspace.Terrain
		local emitter = Instance.new("ParticleEmitter")
		emitter.Enabled = false -- n'émet que par Emit()
		emitter.LightEmission = 1
		emitter.Transparency = NumberSequence.new(0.1, 1)
		emitter.Lifetime = NumberRange.new(0.25, 0.5)
		emitter.Drag = 4
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Parent = at
		entry = { at = at, emitter = emitter }
		emitters[nextEmitter] = entry
	end
	entry.at.WorldPosition = position
	entry.emitter.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	entry.emitter.Size = NumberSequence.new(0.55 * power, 0)
	entry.emitter.Speed = NumberRange.new(7 * power, 16 * power)
	entry.emitter:Emit(QualityManager.burstCount(count))
end

local function color(strike: Strike, index: number): Color3
	return strike.colors[(index - 1) % #strike.colors + 1]
end

-- Direction à plat de l'attaque
local function flatLook(strike: Strike): Vector3
	local flat = (strike.to - strike.from) * Vector3.new(1, 0, 1)
	return if flat.Magnitude > 0.1 then flat.Unit else Vector3.new(0, 0, -1)
end

-- Taille selon la forme : pointes allongées (vers -Z), blocs et boules réguliers
local function pieceSize(strike: Strike, size: number): Vector3
	local s = size * strike.power
	return if strike.def.shape == "Wedge" then Vector3.new(s * 0.45, s * 0.6, s * 1.7) else Vector3.one * s
end

local function fade(alpha: number): number
	return math.clamp((alpha - 0.55) / 0.45, 0, 1)
end

-- Morceaux projetés depuis `center`, qui retombent (gravity > 0) ou s'envolent.
local function scatter(
	strike: Strike,
	center: Vector3,
	count: number,
	size: number,
	life: number,
	gravity: number,
	velocity: (number) -> Vector3
)
	for i = 1, amount(count) do
		local v = velocity(i) * strike.power
		local spin = Vector3.new(random(-9, 9), random(-9, 9), random(-9, 9))
		local sharp = strike.def.shape == "Wedge"
		emit(
			strike.def.shape,
			pieceSize(strike, size * random(0.7, 1.2)),
			color(strike, i),
			life * random(0.8, 1.1),
			0,
			function(part, alpha)
				local t = alpha * life
				local position = center + v * t - Vector3.new(0, 0.5 * gravity * t * t, 0)
				local heading = v - Vector3.new(0, gravity * t, 0)
				if sharp and heading.Magnitude > 0.1 then
					part.CFrame = CFrame.lookAlong(position, heading.Unit, Vector3.xAxis)
				else
					part.CFrame = CFrame.new(position) * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
				end
				part.Transparency = fade(alpha)
			end
		)
	end
end

local function around(index: number, count: number): Vector3
	local angle = index / count * TAU + random(-0.3, 0.3)
	return Vector3.new(math.cos(angle), 0, math.sin(angle))
end

-- Impacts : mise en scène inspirée de pixelfx (https://github.com/patch-gg/pixelfx, MIT), refaite en blocs.
-- Éclair blanc très bref, onde qui part vite et freine, débris qui rebondissent, couleurs qui refroidissent par
-- paliers. La matière rétrécit au lieu de devenir transparente : net, dans le style voxel, et moins cher à dessiner.
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local GRAVITY = 70

local function outCubic(alpha: number): number
	return 1 - (1 - alpha) ^ 3
end

-- Dépasse un peu sa cible puis y revient
local function outBack(alpha: number): number
	local back = alpha - 1
	return 1 + 2.7 * back ^ 3 + 1.7 * back ^ 2
end

-- Taille en fin de vie : pleine, puis rétrécit jusqu'à disparaître
local function vanish(alpha: number, from: number): number
	return if alpha < from then 1 else math.max(0.01, 1 - ((alpha - from) / (1 - from)) ^ 2)
end

-- Refroidit par paliers, comme une palette de pixel art : blanc, clair, couleur, sombre
local function cooled(tint: Color3, alpha: number): Color3
	if alpha < 0.1 then
		return WHITE
	elseif alpha < 0.28 then
		return tint:Lerp(WHITE, 0.55)
	elseif alpha < 0.65 then
		return tint
	end
	return tint:Lerp(BLACK, 0.35)
end

-- Éclair de contact : un noyau et trois rayons croisés, 0,1 s
local function flash(center: Vector3, size: number)
	local turn = CFrame.new(center) * CFrame.Angles(random(0, 1), random(0, TAU), random(0, 1))
	emit("Block", Vector3.one, WHITE, 0.1, 0, function(part, alpha)
		part.Size = Vector3.one * size * (1 - 0.7 * alpha)
		part.CFrame = turn
		part.Transparency = 0
	end)
	for axis = 1, 3 do
		local frame = turn
			* (
				if axis == 1
					then CFrame.new()
					elseif axis == 2 then CFrame.Angles(math.pi / 2, 0, 0)
					else CFrame.Angles(0, math.pi / 2, 0)
			)
		emit("Block", Vector3.one, WHITE, 0.12, 0, function(part, alpha)
			local thick = size * 0.22 * (1 - alpha) + 0.02
			part.Size = Vector3.new(thick, thick, size * (1.6 + 1.6 * outCubic(alpha)))
			part.CFrame = frame
			part.Transparency = 0
		end)
	end
end

-- Onde au sol : une crête de blocs qui s'abaisse en s'éloignant
local function wave(strike: Strike, radius: number, height: number, tint: Color3, delay: number)
	local count = amount(14)
	for i = 1, count do
		local angle = i / count * TAU
		local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local tall = height * random(0.75, 1.25) * strike.power
		emit("Block", Vector3.one, tint, 0.5, delay, function(part, alpha)
			local r = radius * strike.power * (0.15 + 0.85 * outCubic(alpha))
			local h = math.max(0.06, tall * (1 - alpha * alpha))
			part.Size = Vector3.new(r * TAU / count * 0.8, h, 0.6 * strike.power * vanish(alpha, 0.4))
			part.CFrame = CFrame.lookAlong(strike.ground + direction * r + Vector3.new(0, h / 2, 0), direction)
			part.Color = cooled(tint, alpha)
			part.Transparency = 0
		end, true)
	end
end

-- Débris de matière : retombent, rebondissent une fois, puis rétrécissent sur place
local function debris(strike: Strike, center: Vector3, count: number, size: number, out: number, up: number)
	local drop = math.max(0.1, center.Y - strike.ground.Y)
	for i = 1, amount(count) do
		local edge = size * random(0.6, 1.3) * strike.power
		local flat = around(i, count) * random(0.5, 1) * out * strike.power
		local rise = up * random(0.6, 1.1) * strike.power ^ 0.5
		local landing = (rise + math.sqrt(rise * rise + 2 * GRAVITY * drop)) / GRAVITY
		local hop = rise * 0.35
		local spin = Vector3.new(random(-12, 12), random(-12, 12), random(-12, 12))
		local tint = color(strike, i):Lerp(BLACK, random(0, 0.35))
		local life = random(0.5, 0.7)
		emit(strike.def.shape, Vector3.one, tint, life, 0, function(part, alpha)
			local t = alpha * life
			local y, travelled, turn
			if t < landing then
				y, travelled, turn = drop + rise * t - GRAVITY * t * t / 2, t, t
			else
				local after = t - landing
				y = math.max(0, hop * after - GRAVITY * after * after / 2)
				travelled = landing + after * 0.4 -- le sol le freine
				turn = landing + after * 0.4
			end
			local s = edge * vanish(alpha, 0.65)
			part.Size = if strike.def.shape == "Wedge" then Vector3.new(s * 0.6, s * 0.8, s * 1.5) else Vector3.one * s
			part.CFrame = CFrame.new(strike.ground + flat * travelled + Vector3.new(0, y + s / 2, 0))
				* CFrame.Angles(spin.X * turn, spin.Y * turn, spin.Z * turn)
			part.Color = if alpha < 0.12 then tint:Lerp(WHITE, 0.6) else tint
			part.Transparency = 0
		end, true)
	end
end

-- Bouffées : jaillissent, freinent, gonflent, puis disparaissent une par une
local function puffs(strike: Strike, center: Vector3, count: number, size: number, reach: number, lift: number)
	for i = 1, amount(count) do
		local direction = around(i, count)
		local far = reach * random(0.6, 1.1) * strike.power
		local fat = size * random(0.7, 1.2) * strike.power
		local rise = lift * random(0.4, 1.2) * strike.power
		local turn = CFrame.Angles(0, random(0, TAU), 0)
		-- éclairées par le dessus : les plus hautes sont les plus claires
		local tint = color(strike, i):Lerp(WHITE, 0.25 + 0.3 * math.clamp(rise / (lift * strike.power + 0.1), 0, 1))
		emit(
			if strike.def.shape == "Ball" then "Ball" else "Block",
			Vector3.one,
			tint,
			random(0.45, 0.7),
			0,
			function(part, alpha)
				local go = outCubic(alpha)
				local s = fat * outBack(math.min(1, alpha * 3.5)) * vanish(alpha, 0.5)
				part.Size = Vector3.one * math.max(0.01, s)
				part.CFrame = CFrame.new(center + direction * far * go + Vector3.new(0, rise * go + s * 0.3, 0)) * turn
				part.Color = if alpha < 0.08 then WHITE else tint
				part.Transparency = 0
			end,
			true
		)
	end
end

-- Étincelles : traits fins qui filent dans l'axe de leur course et raccourcissent
local function streaks(strike: Strike, center: Vector3, count: number, reach: number, upward: number)
	for i = 1, amount(count) do
		local direction = (around(i, count) + Vector3.new(0, random(-0.3, 1) * upward, 0)).Unit
		local far = reach * random(0.6, 1.2) * strike.power
		local tint = color(strike, i)
		emit("Block", Vector3.one, tint, random(0.2, 0.34), 0, function(part, alpha)
			local thick = 0.22 * strike.power * (1 - alpha) + 0.02
			part.Size = Vector3.new(thick, thick, far * 0.45 * (1 - alpha) + 0.05)
			part.CFrame = CFrame.lookAlong(center + direction * far * outCubic(alpha), direction, Vector3.xAxis)
			part.Color = cooled(tint, alpha)
			part.Transparency = 0
		end)
	end
end

-- Pointe qui jaillit d'un coup, dépasse, tient, puis rentre dans le sol
local function spike(base: Vector3, up: Vector3, height: number, width: number, tint: Color3, delay: number)
	local side = if math.abs(up.Y) > 0.99 then Vector3.xAxis else up:Cross(Vector3.yAxis).Unit
	-- trois étages de plus en plus fins : une aiguille en blocs
	for level = 1, 3 do
		local long = height * (0.2 + 0.27 * level)
		local wide = width * (1.35 - 0.35 * level)
		emit("Block", Vector3.new(wide, wide, long), tint, 0.55, delay, function(part, alpha)
			local grow = if alpha < 0.18
				then outBack(alpha / 0.18)
				elseif alpha > 0.7 then 1 - ((alpha - 0.7) / 0.3) ^ 2
				else 1
			part.CFrame = CFrame.lookAlong(base + up * long * (grow - 0.5), up, side)
				* CFrame.Angles(0, 0, math.pi / 4 * level)
			part.Color = if alpha < 0.1 then WHITE else tint:Lerp(BLACK, 0.45 - 0.15 * level)
			part.Transparency = 0
		end, true)
	end
end

-- Dégâts de zone : anneau au sol qui s'arrête au bord exact de la zone touchée
local function areaRing(strike: Strike)
	local count = math.max(8, amount(22))
	local tint = color(strike, 1)
	for i = 1, count do
		local angle = i / count * TAU
		local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
		emit("Block", Vector3.one, tint, 0.45, 0, function(part, alpha)
			local r = strike.area * outCubic(math.min(1, alpha * 1.8))
			local shrink = vanish(alpha, 0.55)
			part.Size = Vector3.new(r * TAU / count * 0.7 + 0.05, 0.25 * shrink, 0.45 * shrink)
			part.CFrame = CFrame.lookAlong(strike.ground + direction * r + Vector3.new(0, 0.2, 0), direction)
			part.Color = cooled(tint, alpha)
			part.Transparency = 0
		end)
	end
end

local IMPACTS: { [AttackConfig.Impact]: (Strike) -> () } = {
	-- Boule d'énergie : coquille de blocs qui gonfle, anneau penché
	Burst = function(strike)
		flash(strike.to, 1.6 * strike.power)
		local count = amount(14)
		for i = 1, count do
			local y = 1 - 2 * (i - 0.5) / count
			local angle = i * 2.4
			local flat = math.sqrt(1 - y * y)
			local direction = Vector3.new(math.cos(angle) * flat, y, math.sin(angle) * flat)
			local tint = color(strike, i)
			emit(strike.def.shape, Vector3.one, tint, 0.4, 0, function(part, alpha)
				local s = 1.1 * strike.power * vanish(alpha, 0.25)
				part.Size = Vector3.one * s
				part.CFrame = CFrame.lookAlong(
					strike.to + direction * 3.6 * strike.power * outCubic(alpha),
					direction,
					Vector3.xAxis
				)
				part.Color = cooled(tint, alpha)
				part.Transparency = 0
			end, true)
		end
		streaks(strike, strike.to, 8, 6, 0.8)
	end,
	-- Coup au sol : onde, roches, poussière
	Shock = function(strike)
		flash(strike.ground + Vector3.new(0, 0.5, 0), 1.3 * strike.power)
		wave(strike, 6.5, 1.5, color(strike, 1), 0)
		debris(strike, strike.ground, 8, 0.95, 8, 21)
		puffs(strike, strike.ground, 7, 1.3, 3.5, 1)
	end,
	-- Grande pointe entourée d'éclats décalés
	Spikes = function(strike)
		local p = strike.power
		spike(strike.ground, Vector3.yAxis, 6.5 * p, 1.7 * p, color(strike, 1), 0)
		local count = amount(5)
		for i = 1, count do
			local direction = around(i, count)
			local up = (Vector3.yAxis * 1.7 + direction).Unit
			spike(
				strike.ground + direction * 1.1 * p,
				up,
				random(2.6, 4) * p,
				p,
				color(strike, i % 2 + 1),
				0.03 + i * 0.015
			)
		end
		debris(strike, strike.ground, 6, 0.5, 6, 20)
		puffs(strike, strike.ground, 5, 0.9, 2.8, 0.4)
	end,
	-- Onde de magie, puis runes qui flottent et éclatent l'une après l'autre
	Nova = function(strike)
		flash(strike.to, 1.5 * strike.power)
		wave(strike, 5.5, 0.7, color(strike, 2), 0)
		local count = amount(8)
		for i = 1, count do
			local direction = around(i, count)
			local lift = random(-0.5, 2) * strike.power
			local tint = color(strike, i)
			local place = strike.to + direction * 3.4 * strike.power + Vector3.new(0, lift, 0)
			local life = 0.3 + i / count * 0.3
			emit("Block", Vector3.one, tint, life, 0, function(part, alpha)
				local go = outCubic(math.min(1, alpha * 1.6))
				-- éclate : gonfle en blanc puis disparaît
				local pop = if alpha > 0.82 then 1.7 * (1 - (alpha - 0.82) / 0.18) + 0.01 else 1
				part.Size = Vector3.one * 0.65 * strike.power * pop
				part.CFrame = CFrame.new(strike.to:Lerp(place, go))
					* CFrame.Angles(math.pi / 4, alpha * 5 + i, math.pi / 4)
				part.Color = if alpha > 0.82 or alpha < 0.1 then WHITE else tint
				part.Transparency = 0
			end)
		end
	end,
	-- Marteau de lumière : tombe du ciel, s'écrase, braises qui montent
	Pillar = function(strike)
		local height = 15 * strike.power
		for i = 1, 2 do
			local tint = color(strike, i)
			local wide = (if i == 1 then 1.5 else 0.8) * strike.power
			emit("Block", Vector3.one, tint, 0.36, 0, function(part, alpha)
				local fall = math.min(1, alpha / 0.16) ^ 2
				local w = wide * (if alpha < 0.3 then 1 else (1 - (alpha - 0.3) / 0.7) ^ 2) + 0.03
				local long = height * (if i == 1 then 0.4 + 0.6 * fall else fall) + 0.05
				local top = strike.ground.Y + height
				local bottom = top - height * fall
				part.Size = Vector3.new(w, math.min(long, top - bottom + 0.05), w)
				part.CFrame = CFrame.new(strike.ground.X, bottom + part.Size.Y / 2, strike.ground.Z)
					* CFrame.Angles(0, i * math.pi / 4, 0)
				part.Color = if i == 2 then WHITE else cooled(tint, alpha)
				part.Transparency = 0
			end)
		end
		wave(strike, 5.5, 1.1, color(strike, 1), 0.06)
		for i = 1, amount(9) do
			local direction = around(i, 9) * random(0.6, 2.6) * strike.power
			local rise, tint = random(3, 7) * strike.power, color(strike, i)
			emit("Block", Vector3.one, tint, random(0.4, 0.65), 0.08, function(part, alpha)
				part.Size = Vector3.one * 0.42 * strike.power * vanish(alpha, 0.3)
				part.CFrame = CFrame.new(strike.ground + direction + Vector3.new(0, rise * outCubic(alpha), 0))
					* CFrame.Angles(0, alpha * 6, 0)
				part.Color = cooled(tint, alpha)
				part.Transparency = 0
			end)
		end
	end,
	-- Jetés d'un coup, freinés net, puis descendent en se balançant
	Petals = function(strike)
		flash(strike.to, 1.1 * strike.power)
		for i = 1, amount(13) do
			local direction = (around(i, 13) + Vector3.new(0, random(-0.1, 0.9), 0)).Unit
			local reach, phase = random(2, 4.6) * strike.power, random(0, TAU)
			local s, tint = random(0.9, 1.4) * strike.power, color(strike, i)
			local ball = strike.def.shape == "Ball"
			emit(if ball then "Ball" else "Block", Vector3.one, tint, random(0.6, 0.85), 0, function(part, alpha)
				local rock = math.sin(alpha * 9 + phase)
				local small = s * vanish(alpha, 0.7)
				part.Size = if ball then Vector3.one * small * 0.8 else Vector3.new(small, small * 0.22, small * 0.7)
				local sink = Vector3.new(rock * 0.5 * alpha, -2.6 * alpha * alpha, 0) * strike.power
				part.CFrame = CFrame.new(strike.to + direction * reach * (1 - (1 - alpha) ^ 5) + sink)
					* CFrame.Angles(rock * 0.7, phase, rock * 0.5)
				part.Color = if alpha < 0.08 then WHITE else tint
				part.Transparency = 0
			end, true)
		end
	end,
	-- Couronne qui s'ouvre et retombe en gouttes
	Splash = function(strike)
		local count = amount(11)
		for i = 1, count do
			local direction, tall = around(i, count), random(1.6, 2.8) * strike.power
			local tint = color(strike, i)
			local up = (Vector3.yAxis * 2.4 + direction).Unit
			emit("Block", Vector3.one, tint, 0.36, 0, function(part, alpha)
				local h = tall * math.sin(math.pi * math.min(1, 0.15 + alpha * 0.85)) + 0.02
				local r = (0.8 + 1.7 * outCubic(alpha)) * strike.power
				part.Size = Vector3.new(0.75 * strike.power * (1 - 0.6 * alpha), 0.35 * strike.power, h)
				part.CFrame = CFrame.lookAlong(strike.ground + direction * r + up * h / 2, up, direction)
				part.Color = cooled(tint, alpha)
				part.Transparency = 0
			end, true)
		end
		debris(strike, strike.ground + Vector3.new(0, 0.6, 0), 9, 0.45, 6, 24)
		wave(strike, 5, 0.35, color(strike, 1), 0.08)
	end,
	-- Vole en éclats : givre blanc, tessons rapides
	Shatter = function(strike)
		flash(strike.to, 1.7 * strike.power)
		debris(strike, strike.to, 13, 0.75, 12, 9)
		streaks(strike, strike.to, 7, 5.5, 0.6)
	end,
	-- Nuage de dessin animé : couronne de bouffées, traits de vitesse
	Smoke = function(strike)
		local center = strike.ground + Vector3.new(0, 1.2 * strike.power, 0)
		flash(center, 1.2 * strike.power)
		puffs(strike, center, 9, 1.9, 3, 1.4)
		puffs(strike, center, 4, 2.3, 0.9, 2.6)
		streaks(strike, center, 7, 6, 0.5)
	end,
}

-- Position sur la trajectoire d'un projectile (cloche de hauteur `arc`)
local function flight(strike: Strike, alpha: number, arc: number): Vector3
	return strike.from:Lerp(strike.to, alpha) + Vector3.new(0, 4 * arc * alpha * (1 - alpha), 0)
end

-- Projectile suivi d'une traînée de morceaux plus petits
local function shoot(strike: Strike, size: number, arc: number, time: number, side: Vector3, delay: number)
	for i = 1, 1 + amount(4) do
		local lag = (i - 1) * 0.07
		local shrink = 1 - (i - 1) * 0.17
		emit(
			strike.def.shape,
			pieceSize(strike, size * shrink),
			color(strike, i),
			time * (1 + lag),
			delay,
			function(part, alpha)
				local a = math.clamp(alpha * (1 + lag) - lag, 0, 1)
				local bow = side * 4 * a * (1 - a)
				local position = flight(strike, a, arc) + bow
				local ahead = flight(strike, a + 0.02, arc) + side * 4 * (a + 0.02) * (0.98 - a)
				local heading = ahead - position
				part.CFrame = if heading.Magnitude > 1e-3
					then CFrame.lookAlong(position, heading.Unit) * CFrame.Angles(0, 0, alpha * 12)
					else CFrame.new(position)
				part.Transparency = if i == 1 then 0 else 0.15 * i
			end
		)
	end
end

-- Arc de lames minces : t = place sur l'arc (-1..1)
local function crescent(strike: Strike, life: number, delay: number, radius: number, frameAt: (number) -> CFrame)
	local count = 7
	for i = 1, count do
		local t = (i - 4) / 3
		local angle = t * 1.25
		local thick = (1.05 - 0.8 * math.abs(t)) * 0.7 * strike.power
		local size = Vector3.new(radius * 0.48, thick, 0.16 * strike.power)
		emit("Block", size, color(strike, if math.abs(t) < 0.5 then 1 else 2), life, delay, function(part, alpha)
			local place = CFrame.new(math.sin(angle) * radius, math.cos(angle) * radius - radius * 0.7, 0)
			part.CFrame = frameAt(alpha) * place * CFrame.Angles(0, 0, -angle)
			part.Transparency = fade(alpha)
		end)
	end
end

-- Chaque frappe est réglée pour toucher après `time` s (AttackConfig.strikeTime). `drift` : chemin fait par la cible
-- depuis le départ de la frappe, à ajouter aux effets placés d'avance.
local STRIKES: { [AttackConfig.Strike]: (Strike, number, () -> Vector3) -> () } = {
	Orb = function(strike, time)
		shoot(strike, 1.5, 0.4, time, Vector3.zero, 0)
	end,
	Volley = function(strike, time)
		local side = flatLook(strike):Cross(Vector3.yAxis)
		for i = -2, 2 do
			if i % 2 == 0 or not QualityManager.isLow() then
				-- départs décalés, arrivées groupées sur la cible
				local late = math.min((i + 2) * 0.02, time * 0.5)
				shoot(strike, 0.75, 1 + math.abs(i) * 0.5, time - late, side * i * 1.6, late)
			end
		end
	end,
	Lob = function(strike, time)
		shoot(strike, 1.7, 7, time, Vector3.zero, 0)
	end,
	Beam = function(strike)
		if (strike.to - strike.from).Magnitude < 0.5 then
			return
		end
		local function aim(): (CFrame, number)
			local path = strike.to - strike.from
			return CFrame.lookAlong(strike.from, path.Unit), path.Magnitude
		end
		for i = 1, 2 do
			local width = (if i == 1 then 0.6 else 1.25) * strike.power
			emit("Block", Vector3.one, color(strike, i), 0.34, 0, function(part, alpha)
				local frame, length = aim()
				local reach = length * math.min(1, alpha * 4)
				local pulse = width * (1 - alpha) * (1 + 0.25 * math.sin(alpha * 40))
				part.Size = Vector3.new(pulse + 0.05, pulse + 0.05, reach)
				part.CFrame = frame * CFrame.new(0, 0, -reach / 2) * CFrame.Angles(0, 0, alpha * 5)
				part.Transparency = if i == 1 then 0.05 + 0.5 * alpha else 0.55 + 0.4 * alpha
			end)
		end
		-- morceaux qui tournent autour du rayon
		for i = 1, amount(8) do
			local phase = i / 8 * TAU
			emit(strike.def.shape, pieceSize(strike, 0.4), color(strike, i + 1), 0.34, 0, function(part, alpha)
				local frame, length = aim()
				local along = length * math.min(1, alpha * 1.3) * (i / 8)
				local angle = phase + alpha * 9
				local r = 1.1 * strike.power
				part.CFrame = frame * CFrame.new(math.cos(angle) * r, math.sin(angle) * r, -along)
				part.Transparency = fade(alpha)
			end)
		end
	end,
	Wave = function(strike, time, drift)
		local start = Vector3.new(strike.from.X, strike.ground.Y, strike.from.Z)
		local path = strike.ground - start
		local side = flatLook(strike):Cross(Vector3.yAxis)
		local count = amount(11)
		for i = 1, count do
			local t = i / count
			local height = (1.4 + 2 * t) * strike.power
			local base = start + path * t + side * (if i % 2 == 0 then 0.7 else -0.7) * strike.power
			local tilt = (Vector3.yAxis * 2 + flatLook(strike)).Unit
			local size = Vector3.new(0.9 * strike.power, 0.7 * strike.power, height)
			if strike.def.shape == "Ball" then
				size = Vector3.one * height * 0.7
			end
			emit(strike.def.shape, size, color(strike, i), 0.34, time * t, function(part, alpha)
				local grow = math.sin(math.pi * alpha)
				part.CFrame = CFrame.lookAlong(base + drift() * t + tilt * height * (grow - 0.5), tilt, side)
				part.Transparency = fade(alpha)
			end)
		end
	end,
	Bolt = function(strike, _time, drift)
		for bolt = 1, 2 do
			local segments = 6
			local top = strike.ground + Vector3.new(random(-4, 4), 24 * strike.power ^ 0.5, random(-4, 4))
			local previous = top
			for i = 1, segments do
				local point = top:Lerp(strike.ground, i / segments)
				if i < segments then
					point += Vector3.new(random(-1.8, 1.8), 0, random(-1.8, 1.8))
				end
				local path = point - previous
				local middle = CFrame.lookAlong(previous + path / 2, path.Unit, Vector3.xAxis)
				local width = (if bolt == 1 then 0.5 else 0.25) * strike.power
				local size = Vector3.new(width, width, path.Magnitude + width)
				emit("Block", size, color(strike, bolt + 1), 0.24, 0.05 + bolt * 0.03, function(part, alpha)
					part.CFrame = middle + drift()
					part.Transparency = alpha -- un seul fondu, pas de clignotement
				end)
				previous = point
			end
		end
	end,
	Blade = function(strike, time)
		local look = flatLook(strike)
		crescent(strike, time, 0, 2 * strike.power, function(alpha)
			return CFrame.lookAlong(flight(strike, alpha, 0.5), look)
				* CFrame.Angles(-math.pi / 2, 0, 0)
				* CFrame.Angles(0, 0, alpha * 14)
		end)
	end,
	Rain = function(strike, _time, drift)
		local count = amount(9)
		for i = 1, count do
			local offset = around(i, count) * random(0, 3.2) * strike.power
			local landing = strike.ground + offset
			local sky = landing + Vector3.new(random(-3, 3), 20, random(-3, 3)) - flatLook(strike) * 5
			local heading = (landing - sky).Unit
			local delay = (i - 1) / count * 0.16
			local s = pieceSize(strike, 0.8)
			local size = if strike.def.shape == "Block" then Vector3.new(s.X * 0.6, s.Y * 0.6, s.Z * 2) else s
			emit(strike.def.shape, size, color(strike, i), 0.24, delay, function(part, alpha)
				part.CFrame = CFrame.lookAlong(sky:Lerp(landing, alpha) + drift(), heading, Vector3.xAxis)
				part.Transparency = 0.1
			end)
		end
	end,
	Vortex = function(strike)
		local count = amount(18)
		for i = 1, count do
			local t = i / count
			emit(strike.def.shape, pieceSize(strike, 0.55), color(strike, i), 0.6, t * 0.08, function(part, alpha)
				local rise = (t + alpha * 0.6) % 1
				local angle = i * 2.4 + alpha * 13
				local r = (0.8 + 2.4 * rise) * strike.power * math.min(1, alpha * 5)
				local offset = Vector3.new(math.cos(angle) * r, rise * 7 * strike.power, math.sin(angle) * r)
				local tangent = Vector3.new(-math.sin(angle), 0.2, math.cos(angle)).Unit
				part.CFrame = CFrame.lookAlong(strike.ground + offset, tangent)
				part.Transparency = fade(alpha)
			end)
		end
	end,
	Rift = function(strike, _time, drift)
		local look = flatLook(strike)
		local center = strike.to + Vector3.new(0, 3.5 * strike.power, 0) - look * 2.5 * strike.power
		local frame = CFrame.lookAt(center, strike.to)
		local count = amount(10)
		for i = 1, count do
			local angle = i / count * TAU
			local size = Vector3.new(1.2, 0.3, 0.3) * strike.power
			emit("Block", size, color(strike, i), 0.42, 0, function(part, alpha)
				local r = 1.9 * strike.power * math.sin(math.pi * math.min(1, alpha * 1.15))
				local turn = angle + alpha * 6
				part.CFrame = (frame + drift())
					* CFrame.new(math.cos(turn) * r, math.sin(turn) * r, 0)
					* CFrame.Angles(0, 0, turn + math.pi / 2)
				part.Transparency = fade(alpha)
			end)
		end
		for i = 1, amount(5) do
			local start = frame * CFrame.new(random(-1, 1), random(-1, 1), 0)
			emit(
				strike.def.shape,
				pieceSize(strike, 0.7),
				color(strike, i + 1),
				0.13,
				0.1 + i * 0.015,
				function(part, alpha)
					part.CFrame = start.Rotation + start.Position:Lerp(strike.to, alpha)
					part.Transparency = 0
				end
			)
		end
	end,
	Claw = function(strike, _time, drift)
		local frame = CFrame.lookAlong(strike.to - flatLook(strike) * 0.8, flatLook(strike)) * CFrame.Angles(0, 0, 0.6)
		for i = -1, 1 do
			local length = (4.6 - math.abs(i)) * strike.power
			emit("Block", Vector3.one, color(strike, i + 2), 0.26, (i + 1) * 0.02, function(part, alpha)
				local cut = math.min(1, alpha * 3)
				local width = 0.4 * strike.power * (1 - alpha) + 0.04
				part.Size = Vector3.new(width, length * cut, width)
				part.CFrame = (frame + drift()) * CFrame.new(i * 1.1 * strike.power, length * (0.5 - cut / 2), 0)
				part.Transparency = fade(alpha)
			end)
		end
	end,
	Bite = function(strike, _time, drift)
		local frame = CFrame.lookAlong(strike.to, flatLook(strike))
		for jaw = -1, 1, 2 do
			for i = -2, 2 do
				local length = (2 - math.abs(i) * 0.35) * strike.power
				local size = Vector3.new(0.45 * strike.power, 0.5 * strike.power, length)
				local x, z = i * 0.75 * strike.power, -(2 - math.abs(i)) * 0.45 * strike.power
				emit("Wedge", size, color(strike, if i % 2 == 0 then 1 else 2), 0.3, 0, function(part, alpha)
					-- grand ouvert, se referme à un tiers, puis s'efface
					local open = (1 - math.min(1, alpha * 3) ^ 2) * 3 * strike.power + length * 0.45
					part.CFrame = (frame + drift())
						* CFrame.new(x, jaw * open, z)
						* CFrame.Angles(jaw * -math.pi / 2, 0, 0)
					part.Transparency = fade(alpha)
				end)
			end
		end
	end,
	Slash = function(strike, _time, drift)
		local frame = CFrame.lookAlong(strike.to, flatLook(strike)) * CFrame.Angles(0, 0, -0.7)
		crescent(strike, 0.28, 0, 2.8 * strike.power, function(alpha)
			return (frame + drift()) * CFrame.Angles(0, 0, 1.4 - 2.8 * (1 - (1 - alpha) ^ 3))
		end)
	end,
	Crush = function(strike)
		scatter(strike, strike.ground + Vector3.new(0, 0.4, 0), 8, 0.6, 0.35, 8, function(i)
			return around(i, 8) * random(14, 20) + Vector3.new(0, 2, 0)
		end)
	end,
	Gore = function(strike)
		local look = flatLook(strike)
		scatter(strike, strike.to - look, 9, 0.6, 0.35, 12, function(i)
			return look * random(12, 24) + around(i, 9) * 5 + Vector3.new(0, random(2, 8), 0)
		end)
	end,
	Quill = function(strike)
		scatter(strike, strike.to, 12, 0.6, 0.32, 0, function(i)
			return (around(i, 12) + Vector3.new(0, random(-0.1, 0.9), 0)).Unit * 24
		end)
	end,
	Whirl = function(strike)
		local count = amount(8)
		for i = 1, count do
			local start = i / count * TAU
			local size = Vector3.new(0.3, 0.3, 1.7) * strike.power
			emit("Block", size, color(strike, i), 0.36, 0, function(part, alpha)
				local angle = start + alpha * 11
				local r = (1.6 + 2 * alpha) * strike.power
				local offset = Vector3.new(math.cos(angle) * r, (i % 3 - 1) * 0.8, math.sin(angle) * r)
				local tangent = Vector3.new(-math.sin(angle), 0, math.cos(angle))
				part.CFrame = CFrame.lookAlong(strike.to + offset, tangent)
				part.Transparency = fade(alpha)
			end)
		end
	end,
}

-- Charge avant une attaque à distance : morceaux aspirés vers le point de départ.
function AttackFx.charge(origin: BasePart, colors: { Color3 }, power: number, life: number)
	for i = 1, amount(5) do
		local direction = (around(i, 5) + Vector3.new(0, random(-0.4, 0.9), 0)).Unit * random(2, 3.2) * power
		emit("Block", Vector3.one * 0.3 * power, colors[(i - 1) % #colors + 1], life, 0, function(part, alpha)
			part.CFrame = CFrame.new(origin.Position + direction * (1 - alpha)) * CFrame.Angles(alpha * 6, i, 0)
			part.Transparency = 1 - alpha
		end)
	end
end

-- Traînée d'un monstre qui fonce : un morceau laissé sur place.
function AttackFx.trail(position: Vector3, colors: { Color3 }, size: number)
	local spread = Vector3.new(random(-1, 1), random(-1, 1), random(-1, 1)) * size * 0.3
	local edge = size * random(0.12, 0.26)
	emit("Block", Vector3.one * edge, colors[math.random(#colors)], 0.32, 0, function(part, alpha)
		part.CFrame = CFrame.new(position + spread + Vector3.new(0, alpha, 0)) * CFrame.Angles(alpha * 3, size, 0)
		part.Transparency = 0.2 + 0.8 * alpha
	end)
end

-- Départ ou arrivée d'une attaque « Blink », entrée et sortie de terre
function AttackFx.puff(position: Vector3, colors: { Color3 }, power: number)
	sparks(position, colors[1], 14, power)
	flash(position, 0.9 * power)
end

function AttackFx.strike(strike: Strike)
	local time = math.max(MIN_TIME, strike.time)
	local start = strike.ground
	homing[strike] = true
	if strike.def.strike == "Beam" and strike.def.move == "Roar" then
		SoundPlayer.play("LaserLong", strike.from) -- souffle des très grands monstres
	elseif strike.def.strike == "Beam" or strike.def.strike == "Orb" then
		SoundPlayer.play("Laser", strike.from)
	end
	STRIKES[strike.def.strike](strike, time, function()
		return strike.ground - start
	end)
	task.delay(time, function()
		follow(strike)
		homing[strike] = nil -- l'impact reste où il a eu lieu
		IMPACTS[strike.def.impact](strike)
		SoundPlayer.play("AttackImpact", strike.to)
		if strike.area > 0 then
			areaRing(strike)
		end
		sparks(strike.to, strike.colors[1], 12, strike.power)
	end)
end

RunService.RenderStepped:Connect(onRender)

return AttackFx
