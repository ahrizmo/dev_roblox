--!strict
-- IdleMotion : attente propre à certains monstres (MonsterDef.anim.idle), jouée à l'arrêt, hors attaque et hors capture.
-- Module PUR (aucune API Roblox), utilisé par MonsterVisualsController et testé par tests/run.luau.
-- Deux couches : une respiration sans fin (`t`, horloge du monstre), où chaque membre suit le corps avec un peu de retard,
-- et des gestes joués à tour de rôle (`rest`, secondes de repos d'affilée). `weight` = 0 (occupé) .. 1 (au repos).
-- Déplacements en part de la hauteur du monstre, angles en radians, mêmes sens que MonsterGait et AttackMotion.

local AttackMotion = require(script.Parent.AttackMotion)

export type Offset = { x: number, y: number, z: number, pitch: number, yaw: number, roll: number }
type Channel = { number }
type Gesture = {
	name: string,
	length: number, -- s
	flash: number?, -- instant (0..1) de ses effets
	lift: Channel?,
	pitch: Channel?,
	yaw: Channel?,
	head: Channel?,
	headYaw: Channel?,
	arm: Channel?,
	armOut: Channel?,
	wing: Channel?, -- ailes levées
	spread: Channel?, -- ailes ramenées en arrière (< 0) ou étalées de face (> 0)
	tail: Channel?,
	legs: Channel?, -- tentacules au sol ramassés (> 0) ou étalés (< 0)
	swing: Channel?, -- pendules, d'un côté puis de l'autre
	rush: Channel?, -- cubes en orbite et halo : tours en plus (rad / s)
}

local IdleMotion = {}

-- Secondes de calme avant chaque geste
IdleMotion.PAUSE = 4

IdleMotion.GESTURES = {
	Nexus = {
		-- Se ramasse sous ses ailes, puis les déploie d'un coup et les garde ouvertes, tête haute
		{
			name = "Unfurl",
			length = 4.4,
			flash = 0.36,
			lift = { 0, 0, 0.26, -0.05, 0.38, 0.11, 0.7, 0.09, 1, 0 },
			pitch = { 0, 0, 0.26, -0.16, 0.38, 0.16, 0.7, 0.1, 1, 0 },
			head = { 0, 0, 0.26, -0.3, 0.4, 0.34, 0.7, 0.24, 1, 0 },
			armOut = { 0, 0, 0.26, -0.05, 0.38, 0.14, 0.7, 0.1, 1, 0 },
			wing = { 0, 0, 0.26, 0.22, 0.37, 0.12, 0.44, -0.02, 0.52, 0.1, 0.7, 0.04, 1, 0 },
			spread = { 0, 0, 0.26, -0.6, 0.37, 0.5, 0.44, 0.38, 0.52, 0.46, 0.7, 0.4, 1, 0 },
			tail = { 0, 0, 0.26, 0.3, 0.4, -0.35, 0.7, -0.2, 1, 0 },
			rush = { 0, 0, 0.3, 0.5, 0.38, 3.5, 0.75, 0.6, 1, 0 },
		},
		-- Surveille la route : la tête part la première, le corps suit
		{
			name = "Watch",
			length = 4.8,
			pitch = { 0, 0, 0.2, -0.08, 0.8, -0.08, 1, 0 },
			yaw = { 0, 0, 0.08, 0, 0.26, 0.2, 0.42, 0.2, 0.64, -0.2, 0.82, -0.2, 1, 0 },
			head = { 0, 0, 0.2, -0.12, 0.48, 0.06, 0.62, -0.12, 0.82, -0.1, 1, 0 },
			headYaw = { 0, 0, 0.16, 0.5, 0.4, 0.5, 0.56, -0.5, 0.8, -0.5, 1, 0 },
			wing = { 0, 0, 0.2, -0.1, 0.42, -0.1, 0.5, 0.18, 0.62, -0.1, 0.82, -0.1, 1, 0 },
			tail = { 0, 0, 0.3, 0.12, 0.6, -0.12, 1, 0 },
		},
		-- Lâche son anneau, resserre les griffes devant son cœur qui se charge, puis ouvre les bras
		{
			name = "Gather",
			length = 5,
			flash = 0.6,
			lift = { 0, 0, 0.5, 0.08, 0.57, 0.03, 0.68, 0.13, 1, 0 },
			pitch = { 0, 0, 0.3, -0.1, 0.56, -0.16, 0.64, 0.18, 1, 0 },
			head = { 0, 0, 0.3, -0.24, 0.56, -0.3, 0.65, 0.36, 0.8, 0.2, 1, 0 },
			arm = { 0, 0, 0.26, 0.75, 0.56, 0.95, 0.64, 0.7, 0.78, 0.45, 1, 0 },
			armOut = { 0, 0, 0.14, 0.25, 0.32, -0.2, 0.56, -0.28, 0.64, 0.8, 0.78, 0.6, 1, 0 },
			wing = { 0, 0, 0.32, 0.1, 0.56, 0.16, 0.64, 0.3, 0.76, 0.15, 1, 0 },
			spread = { 0, 0, 0.32, -0.4, 0.56, -0.5, 0.64, 0.42, 0.76, 0.3, 1, 0 },
			tail = { 0, 0, 0.5, 0.28, 0.64, -0.35, 1, 0 },
			rush = { 0, 0, 0.3, 2, 0.58, 7, 0.75, 1.5, 1, 0 },
		},
	} :: { Gesture },
	Kraken = {
		-- L'heure sonne : il se redresse, le cadran résonne trois fois, les pendules battent
		{
			name = "Chime",
			length = 4.6,
			flash = 0.34,
			lift = { 0, 0, 0.22, -0.03, 0.34, 0.08, 0.48, 0.03, 0.56, 0.07, 0.7, 0.03, 0.78, 0.06, 1, 0 },
			pitch = { 0, 0, 0.22, -0.08, 0.34, 0.12, 0.48, 0.02, 0.56, 0.1, 0.7, 0.02, 0.78, 0.08, 1, 0 },
			head = { 0, 0, 0.22, -0.16, 0.34, 0.2, 0.48, 0.04, 0.56, 0.16, 0.7, 0.04, 0.78, 0.12, 1, 0 },
			armOut = { 0, 0, 0.22, -0.06, 0.36, 0.22, 0.8, 0.16, 1, 0 },
			legs = { 0, 0, 0.22, 0.08, 0.36, -0.1, 0.8, -0.05, 1, 0 },
			swing = { 0, 0, 0.24, 0.3, 0.4, -0.45, 0.56, 0.45, 0.72, -0.35, 0.88, 0.2, 1, 0 },
			rush = { 0, 0, 0.3, 0.6, 0.38, 3, 0.75, 1, 1, 0 },
		},
		-- Guette la route d'un côté puis de l'autre
		{
			name = "Peer",
			length = 5,
			yaw = { 0, 0, 0.1, 0, 0.28, 0.22, 0.44, 0.22, 0.66, -0.22, 0.82, -0.22, 1, 0 },
			head = { 0, 0, 0.2, -0.1, 0.5, 0.06, 0.64, -0.1, 0.84, -0.06, 1, 0 },
			headYaw = { 0, 0, 0.18, 0.35, 0.42, 0.35, 0.58, -0.35, 0.82, -0.35, 1, 0 },
			arm = { 0, 0, 0.28, 0.15, 0.55, -0.1, 0.8, 0.15, 1, 0 },
			legs = { 0, 0, 0.3, 0.06, 0.6, -0.06, 1, 0 },
		},
		-- Remonte son ressort par crans, tentacules ramassés, puis tout se détend
		{
			name = "Unwind",
			length = 5,
			flash = 0.62,
			lift = { 0, 0, 0.2, -0.03, 0.34, -0.045, 0.48, -0.06, 0.58, -0.07, 0.65, 0.12, 0.8, 0.04, 1, 0 },
			pitch = { 0, 0, 0.58, -0.1, 0.66, 0.14, 0.8, 0.04, 1, 0 },
			yaw = {
				0,
				0,
				0.18,
				0.1,
				0.24,
				0.08,
				0.34,
				0.2,
				0.4,
				0.18,
				0.52,
				0.32,
				0.58,
				0.32,
				0.68,
				-0.2,
				0.8,
				0.06,
				1,
				0,
			},
			head = { 0, 0, 0.58, -0.2, 0.66, 0.24, 0.8, 0.08, 1, 0 },
			arm = { 0, 0, 0.58, 0.4, 0.66, -0.2, 0.8, 0.05, 1, 0 },
			armOut = { 0, 0, 0.58, -0.16, 0.67, 0.4, 0.82, 0.12, 1, 0 },
			legs = { 0, 0, 0.58, 0.16, 0.66, -0.2, 0.8, -0.04, 1, 0 },
			swing = { 0, 0, 0.58, 0.1, 0.7, -0.5, 0.82, 0.35, 0.92, -0.15, 1, 0 },
			rush = { 0, 0, 0.5, 1, 0.6, 2, 0.66, 8, 0.8, 2, 1, 0 },
		},
	} :: { Gesture },
} :: { [string]: { Gesture } }

-- Tentacules au sol : sens du tangage (l'arrière recule quand l'avant avance) et retard
local LEGS: { [string]: { front: number, late: number } } = {
	LegFL = { front = 1, late = 0 },
	LegFR = { front = 1, late = 1.1 },
	LegBL = { front = -1, late = 2 },
	LegBR = { front = -1, late = 3.1 },
}
local BREATH = 1.25 -- rad / s : une respiration toutes les 5 s

local function offset(x: number, y: number, z: number, pitch: number, yaw: number, roll: number, w: number): Offset
	return { x = x * w, y = y * w, z = z * w, pitch = pitch * w, yaw = yaw * w, roll = roll * w }
end

-- Geste en cours après `rest` secondes de repos : le geste, son avancée (0..1) et son rang depuis le début du repos.
function IdleMotion.gesture(idle: string, rest: number): (Gesture?, number, number)
	local list = IdleMotion.GESTURES[idle]
	local cycle = 0
	for _, item in list do
		cycle += IdleMotion.PAUSE + item.length
	end
	local turns = math.floor(rest / cycle)
	local left = rest - turns * cycle
	for index, item in list do
		left -= IdleMotion.PAUSE
		if left < 0 then
			return nil, 0, 0
		elseif left < item.length then
			return item, left / item.length, turns * #list + index
		end
		left -= item.length
	end
	return nil, 0, 0
end

-- Corps entier, autour du centre du monstre.
function IdleMotion.body(idle: string, t: number, rest: number, weight: number): Offset
	local gesture, p = IdleMotion.gesture(idle, rest)
	local lift, pitch, yaw = 0, 0, 0
	if gesture then
		lift = AttackMotion.sample(gesture.lift, p)
		pitch = AttackMotion.sample(gesture.pitch, p)
		yaw = AttackMotion.sample(gesture.yaw, p)
	end
	return offset(
		0.016 * math.sin(0.6 * t),
		0.04 * math.sin(BREATH * t) + lift,
		0.012 * math.sin(0.83 * t + 1),
		0.035 * math.sin(BREATH * t - 0.9) + pitch,
		0.06 * math.sin(0.37 * t) + yaw,
		0.035 * math.sin(0.6 * t + 0.5),
		weight
	)
end

-- Membre (groupe Blender : Head, Halo, WingL, LowR, ArmL, Tail...) autour de son articulation ; nil = rien de plus.
function IdleMotion.group(idle: string, group: string, t: number, rest: number, weight: number): Offset?
	local gesture, p = IdleMotion.gesture(idle, rest)
	local function add(channel: Channel?): number
		return if gesture then AttackMotion.sample(channel, p) else 0
	end
	local g = gesture or ({} :: any)
	local side = if string.sub(group, -1) == "L" then -1 else 1
	if group == "Head" then
		local pitch = 0.07 * math.sin(BREATH * t - 1.4) + add(g.head)
		return offset(0, 0, 0, pitch, 0.12 * math.sin(0.41 * t) + add(g.headYaw), 0, weight)
	elseif group == "Halo" then -- balance comme une pièce qui tourne sur elle-même
		return offset(
			0,
			0.008 * math.sin(BREATH * t - 2),
			0,
			0.08 * math.sin(0.9 * t),
			0,
			0.08 * math.cos(0.9 * t),
			weight
		)
	elseif group == "WingL" or group == "WingR" then
		return offset(
			0,
			0,
			0,
			0,
			side * add(g.spread),
			side * (0.1 + 0.2 * math.sin(BREATH * t - 1.2) + add(g.wing)),
			weight
		)
	elseif group == "LowL" or group == "LowR" then
		-- les petites ailes suivent les grandes, plus tard et moins loin
		return offset(
			0,
			0,
			0,
			0,
			0.7 * side * add(g.spread),
			side * (0.06 + 0.16 * math.sin(BREATH * t - 2) + 0.55 * add(g.wing)),
			weight
		)
	elseif group == "ArmL" or group == "ArmR" then
		local pitch = 0.05 * math.sin(BREATH * t - 0.7) + add(g.arm)
		return offset(0, 0, 0, pitch, 0, side * (0.03 * math.sin(BREATH * t - 0.7) + add(g.armOut)), weight)
	elseif group == "Tail" then
		local pitch = 0.16 * math.sin(BREATH * t - 2.3) + add(g.tail)
		return offset(0, 0, 0, pitch, 0, 0.12 * math.sin(0.7 * t), weight)
	elseif LEGS[group] then
		-- tentacule posé au sol : ondule sans quitter sa place, chacun à son tour
		local leg = LEGS[group]
		local pitch = leg.front * (0.045 * math.sin(BREATH * t - leg.late) + add(g.legs))
		return offset(0, 0, 0, pitch, 0.07 * math.sin(0.8 * t + leg.late), 0, weight)
	elseif group == "PendL" or group == "PendR" then
		-- bat la seconde ; les deux pendules ensemble, comme une même horloge
		return offset(0, 0, 0, 0.05 * math.sin(1.1 * t), 0, 0.17 * math.sin(math.pi * t) + add(g.swing), weight)
	elseif group == "HangF" or group == "HangB" then
		return offset(
			0,
			0,
			0,
			0.08 * math.sin(BREATH * t - 1.8),
			0,
			0.07 * math.sin(0.9 * t) + 0.3 * add(g.swing),
			weight
		)
	end
	return nil
end

-- Vitesse ajoutée aux cubes en orbite et au halo (rad / s).
function IdleMotion.rush(idle: string, rest: number): number
	local gesture, p = IdleMotion.gesture(idle, rest)
	return if gesture then AttackMotion.sample(gesture.rush, p) else 0
end

return table.freeze(IdleMotion)
