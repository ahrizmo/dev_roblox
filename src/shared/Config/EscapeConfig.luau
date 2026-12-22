--!strict
-- EscapeConfig : méthode de fuite propre à chaque monstre (module pur, testé). Le serveur (MonsterService) décide quand
-- et vers où ; le client (MonsterVisualsController, Effects/EscapeFx) ne fait que l'animer selon `pose`.
-- Utilisée quand un joueur approche (behavior Flee / Blink) et par tous les monstres après une capture ratée (panique).

-- Run : course spéciale (accélérations, pauses, zigzags) ; Arc : trajet jusqu'à un point libre, par-dessus ou sous le
-- décor (vol, bond, tunnel) ; Blink : téléportation qui laisse des leurres.
export type Mode = "Run" | "Arc" | "Blink"
export type Pose = "Drift" | "Roll" | "Burrow" | "Zigzag" | "Shell" | "Soar" | "Charge" | "Leap" | "Decoy" | "Takeoff"

export type EscapeDef = {
	displayName: string,
	mode: Mode,
	pose: Pose,
	colors: { string }, -- hexadécimal : cubes et particules
	cooldown: number, -- Arc / Blink : s entre deux utilisations
	panicDelay: number, -- Arc / Blink : s après une capture ratée (laisse jouer la réaction du monstre)
	-- Arc / Blink
	distance: { min: number, max: number },
	height: number, -- Arc : hauteur maximale (studs)
	duration: number, -- Arc : s
	decoys: number, -- Blink : leurres laissés derrière
	-- Run
	speed: number, -- × fleeSpeed pendant l'effort
	burst: number, -- durée de l'effort (s)
	rest: number, -- pause ensuite (s) : le moment pour viser. 0 = effort continu
	restSpeed: number, -- × fleeSpeed pendant la pause
	zigzagAngle: number, -- degrés de part et d'autre de la direction de fuite
	zigzagPeriod: number, -- s pour un aller-retour
	straight: boolean, -- garde la même direction pendant tout l'effort
}

local function arc(
	displayName: string,
	pose: Pose,
	colors: { string },
	min: number,
	max: number,
	height: number,
	duration: number,
	cooldown: number,
	panicDelay: number
): EscapeDef
	return {
		displayName = displayName,
		mode = "Arc",
		pose = pose,
		colors = colors,
		cooldown = cooldown,
		panicDelay = panicDelay,
		distance = { min = min, max = max },
		height = height,
		duration = duration,
		decoys = 0,
		speed = 1,
		burst = 1,
		rest = 0,
		restSpeed = 1,
		zigzagAngle = 0,
		zigzagPeriod = 1,
		straight = false,
	}
end

local function decoy(
	displayName: string,
	colors: { string },
	min: number,
	max: number,
	decoys: number,
	cooldown: number,
	panicDelay: number
): EscapeDef
	local def = arc(displayName, "Decoy", colors, min, max, 0, 1, cooldown, panicDelay)
	def.mode = "Blink"
	def.decoys = decoys
	return def
end

local function run(
	displayName: string,
	pose: Pose,
	colors: { string },
	speed: number,
	burst: number,
	rest: number,
	restSpeed: number,
	zigzag: { angle: number, period: number }?,
	straight: boolean?
): EscapeDef
	local def = arc(displayName, pose, colors, 0, 0, 0, 1, 0, 0)
	def.mode = "Run"
	def.speed = speed
	def.burst = burst
	def.rest = rest
	def.restSpeed = restSpeed
	if zigzag then
		def.zigzagAngle = zigzag.angle
		def.zigzagPeriod = zigzag.period
	end
	def.straight = straight == true
	return def
end

local ESCAPES: { [string]: EscapeDef } = {
	-- Forêt enchantée
	Falotin = arc("Envol de spores", "Drift", { "ffd76a", "b58cff" }, 10, 16, 7, 1.9, 6, 0),
	BrambleBunny = arc("Terrier éclair", "Burrow", { "6a4a30", "6ab84a" }, 14, 20, 0, 1.6, 6, 0),
	SporeFox = run("Zigzag de spores", "Zigzag", { "6f7bff", "ff9a4a" }, 1.35, 1, 0, 1, { angle = 50, period = 0.9 }),
	SaplingTurtle = run("Toupie-carapace", "Shell", { "6ab84a", "c8a860" }, 2.2, 0.9, 0.9, 0),
	RuneOwl = arc("Grand vol runique", "Soar", { "60ffc0", "4aa8ff" }, 24, 34, 11, 2.2, 5, 0.6),
	-- Petits bonds enchaînés : plus courts et plus fréquents que le grand bond de l'Elderwood-Stag.
	SylvaStag = arc("Bonds fleuris", "Leap", { "f4b0ec", "7fe6d0" }, 9, 14, 4.5, 0.7, 1, 0.8),
	BrierBoar = run("Charge de ronces", "Charge", { "6a4a30", "7ae05a" }, 1.9, 1.1, 0.9, 0.2, nil, true),
	ElderwoodStag = arc("Bond du grand cerf", "Leap", { "c8ff6a", "f8b4d2" }, 20, 30, 9, 1.1, 4, 1.2),
	Grimopaille = decoy("Épouvantail leurre", { "c8a860", "b040ff" }, 18, 30, 1, 3, 0.8),
	PrimordialWyrm = arc("Envol primordial", "Takeoff", { "9aff6a", "6ab84a" }, 24, 36, 16, 2.6, 4, 1.2),
	-- Désert mystérieux
	DuneScarab = run("Boule des dunes", "Roll", { "d9a65c", "f6dc7a" }, 1.35, 1.4, 0.4, 0.3),
	SandPuff = arc("Plongée dans le sable", "Burrow", { "e2c27a", "c89a50" }, 14, 20, 0, 1.6, 6, 0),
	CactusPug = run("Zigzag piquant", "Zigzag", { "5aa84a", "f07898" }, 1.35, 1, 0, 1, { angle = 45, period = 1 }),
	SunScarab = arc("Vol solaire", "Soar", { "ffb03a", "3fc0b4" }, 16, 24, 7, 1.7, 5, 0.4),
	DuneSphinx = arc("Envol du sphinx", "Soar", { "5cf5e0", "ffd86a" }, 24, 34, 11, 2.2, 5, 0.6),
	MirageCobra = decoy("Mirages", { "ffe0a0", "4fe8c0" }, 16, 26, 2, 4, 0.6),
	SarcophagusCobra = arc("Retour au tombeau", "Burrow", { "8a6a4a", "35e6bc" }, 16, 24, 0, 1.5, 4, 0.8),
	-- Pattes repliées, il tourne sur lui-même au cœur de sa tempête, puis s'arrête : le moment pour viser.
	SandstormScorpion = run("Tornade de sable", "Shell", { "e2c48a", "ffa21e" }, 2.2, 1.1, 0.8, 0.1),
	EclipseJackal = decoy("Ombre d'éclipse", { "2a2530", "ffb63e" }, 20, 32, 1, 3, 0.8),
	PyramidWyrm = arc("Engloutissement", "Burrow", { "e0b676", "35e6bc" }, 24, 36, 0, 2.6, 4, 1.2),
}

local EscapeConfig = {}

EscapeConfig.ESCAPES = ESCAPES

function EscapeConfig.get(monsterId: string): EscapeDef?
	return ESCAPES[monsterId]
end

return table.freeze(EscapeConfig)
