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
	-- Montagnes glacées
	-- Il se met en boule et dévale la pente, puis s'arrête pour reprendre ses esprits.
	SnowballPenguin = run("Boule de neige", "Roll", { "ffffff", "b3dff0" }, 1.4, 1.3, 0.5, 0.3),
	FrostFox = run("Zigzag de givre", "Zigzag", { "8ad2f0", "f0f2f9" }, 1.35, 1, 0, 1, { angle = 50, period = 0.8 }),
	GlacierMammoth = run("Avalanche", "Charge", { "e8eef5", "35e6ee" }, 1.9, 1.2, 0.9, 0.2, nil, true),
	FrostCorsair = decoy("Équipage fantôme", { "8ff0f2", "343251" }, 18, 30, 2, 3, 0.8),
	AuroraPhoenix = arc("Envol d'aurore", "Takeoff", { "5cf0a4", "a26cf0" }, 24, 36, 16, 2.6, 4, 1.2),
	SnowSeal = run("Glissade sur le ventre", "Charge", { "ffffff", "bfe6f4" }, 1.6, 1.1, 0.7, 0.3, nil, true),
	FrostPangolin = run("Boule d'écailles", "Roll", { "a8dcf0", "e8f6ff" }, 1.5, 1.4, 0.6, 0.2),
	GlacierRam = run("Coup de cornes", "Charge", { "f0f2f6", "8fd8ee" }, 1.8, 0.9, 0.8, 0.3, nil, true),
	FrostYeti = arc("Bond des cimes", "Leap", { "eef2fa", "7fd8e6" }, 18, 26, 9, 1.1, 5, 0.8),
	StalagmiteBear = run("Ruée du glacier", "Charge", { "e8eef5", "6cc4e4" }, 1.9, 1.2, 1, 0.2, nil, true),
	-- Volcan maudit
	EmberSalamander = run(
		"Zigzag de braises",
		"Zigzag",
		{ "ff7a2a", "ffc24a" },
		1.35,
		1,
		0,
		1,
		{ angle = 50, period = 0.8 }
	),
	-- En boule, il dévale en semant des braises, puis s'arrête pour souffler.
	CinderPuff = run("Boule de cendre", "Roll", { "f0502a", "3a2d35" }, 1.35, 1.3, 0.5, 0.3),
	MagmaToad = arc("Saut de lave", "Leap", { "ff5a1e", "4a3634" }, 12, 18, 7, 1.1, 5, 0),
	ObsidianImp = decoy("Farce d'obsidienne", { "2a2430", "ff8a3a" }, 12, 20, 1, 6, 0),
	BasaltCrab = arc("Plongée dans la lave", "Burrow", { "ff6a1e", "4c4650" }, 16, 24, 0, 1.5, 5, 0.6),
	BrimstoneHound = run("Course de soufre", "Charge", { "ffb03a", "3a2e30" }, 1.9, 1.1, 0.9, 0.2, nil, true),
	MagmaHound = arc("Bond du molosse", "Leap", { "ff5a1e", "33282c" }, 18, 28, 8, 1.1, 4, 1),
	-- Trop lourd pour courir : il saute et retombe plus loin comme un rocher.
	CraterGolem = arc("Bond du volcan", "Leap", { "ff8a22", "2f2a30" }, 20, 30, 10, 1.3, 4, 1.2),
	MeteorHydra = arc("Chute de météore", "Takeoff", { "ff7a2a", "8a5cff" }, 20, 32, 14, 2.2, 4, 1),
	FrostfireLich = decoy("Spectres de givre et de feu", { "5ac8ff", "ff5a3a" }, 22, 34, 2, 4, 1.2),
	-- Îles célestes
	CloudLamb = arc("Petit nuage", "Drift", { "ffffff", "ffd8ec" }, 10, 16, 7, 1.9, 6, 0),
	-- Elle file d'un rayon à l'autre, plus bas et plus court que les grands oiseaux.
	SunbeamDove = arc("Rayon de soleil", "Soar", { "ffe48a", "fffdfa" }, 14, 22, 8, 1.6, 5, 0),
	TempestPegasus = arc("Envol d'orage", "Soar", { "ffd84a", "7c8cb0" }, 24, 34, 12, 2.1, 5, 0.6),
	MarbleLion = arc("Bond du gardien", "Leap", { "efe8dc", "f0c45a" }, 20, 30, 9, 1.1, 4, 1.2),
	ConstellationSeraph = decoy("Étoiles jumelles", { "ffe8a0", "4a5cc0" }, 18, 30, 2, 3, 0.8),
	GalaxyDragon = arc("Envol galactique", "Takeoff", { "a070ff", "5ad0ff" }, 24, 36, 16, 2.6, 4, 1.2),
	NimbusChirp = arc("Bouffée de vent", "Drift", { "ffffff", "bfe0f6" }, 10, 16, 6, 1.6, 6, 0),
	GaleGryph = arc("Rafale dorée", "Soar", { "f6dc96", "6cc0de" }, 16, 24, 9, 1.6, 5, 0.3),
	AetherOwl = arc("Vol de la lanterne", "Soar", { "ffe9a0", "4c57ae" }, 16, 24, 8, 1.9, 5, 0.3),
	SkyWyrm = arc("Danse des nuages", "Soar", { "83d8da", "f6d07c" }, 20, 30, 11, 2, 5, 0.6),
	-- Dimension mystérieuse
	EchoJelly = decoy("Écho dédoublé", { "9dfbe6", "a491d6" }, 10, 18, 1, 6, 0),
	WarpAxolotl = arc("Plongée dans le pli", "Burrow", { "ff9cf0", "a5f4ff" }, 12, 20, 0, 1.4, 5, 0.2),
	HourglassStag = decoy("Pas dans le sablier", { "ffd98a", "6b4fa0" }, 18, 28, 1, 5, 0.6),
	VoidLarva = arc("Dérive du vide", "Drift", { "e07cff", "3a2c5c" }, 10, 16, 6, 1.7, 6, 0),
	ShardChameleon = decoy("Camouflage prismatique", { "8fb4dc", "c078d2" }, 12, 20, 1, 6, 0),
	VoidSentinel = run("Percée du bloc", "Charge", { "2a2438", "e07cff" }, 1.9, 1.1, 0.9, 0.2, nil, true),
	-- Elle ouvre une faille sous elle et ressort plus loin.
	RiftMantis = arc("Plongeon dans la faille", "Burrow", { "d050e8", "4a2c8a" }, 18, 26, 0, 1.6, 4, 0.6),
	CipherLeviathan = arc("Envol des glyphes", "Soar", { "ec78f4", "6656a0" }, 24, 34, 12, 2, 4, 1.2),
	VoidSovereign = decoy("Reflets du néant", { "a468d8", "151220" }, 20, 32, 2, 3, 0.8),
	-- Il s'arrache à l'instant présent et laisse deux échos de lui-même dans le passé.
	ParadoxWyrm = decoy("Saut dans le temps", { "d8a848", "ec78f4" }, 24, 36, 2, 4, 1.2),
}

local EscapeConfig = {}

EscapeConfig.ESCAPES = ESCAPES

function EscapeConfig.get(monsterId: string): EscapeDef?
	return ESCAPES[monsterId]
end

return table.freeze(EscapeConfig)
