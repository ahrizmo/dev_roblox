--!strict
-- AttackMotion : mouvements d'attaque des monstres posés (AttackConfig.move). Module PUR (aucune API Roblox), utilisé par
-- MonsterVisualsController et testé par tests/run.luau.
-- `p` = avancée de l'attaque (0..1). Chaque canal est une suite plate { instant, valeur, instant, valeur... }.
-- travel : part du trajet vers la cible ; lift : hauteur en part de la taille du monstre ; angles en radians.
-- Avant = -Z : pitch < 0 penche le corps vers l'avant, pitch > 0 lève la tête ou envoie vers l'avant un membre qui pend.
-- Tout canal commence et finit au repos (un tour complet compte comme le repos).

type Channel = { number }
export type MoveDef = {
	melee: boolean, -- va au contact (sinon il reste sur son socle)
	release: number, -- instant (0..1) où part la frappe
	origin: "head" | "tail" | "arm" | "ground", -- d'où elle part
	travel: Channel?,
	lift: Channel?,
	pitch: Channel?,
	yaw: Channel?,
	roll: Channel?,
	head: Channel?,
	front: Channel?, -- pattes avant
	back: Channel?, -- pattes arrière
	arm: Channel?, -- bras, faux et poings détachés, vers l'avant
	armL: Channel?, -- bras gauche seul (absent : il suit `arm`)
	armOut: Channel?, -- bras écartés
	wing: Channel?, -- ouverture des ailes
	tailYaw: Channel?,
	tailPitch: Channel?,
}

local TAU = 2 * math.pi

local MOVES: { [string]: MoveDef } = {
	Dash = {
		melee = true,
		release = 0.4,
		origin = "head",
		travel = { 0, 0, 0.16, -0.05, 0.4, 1, 0.52, 0.93, 0.92, 0, 1, 0 },
		lift = { 0, 0, 0.52, 0, 0.72, 0.18, 0.92, 0, 1, 0 },
		pitch = { 0, 0, 0.16, 0.18, 0.38, -0.32, 0.5, 0.1, 0.9, 0, 1, 0 },
		head = { 0, 0, 0.16, 0.25, 0.36, -0.45, 0.46, 0.5, 0.8, 0, 1, 0 },
		front = { 0, 0, 0.16, -0.3, 0.3, 0.8, 0.42, -0.6, 0.72, 0.5, 0.95, 0, 1, 0 },
		back = { 0, 0, 0.16, 0.3, 0.3, -0.8, 0.42, 0.6, 0.72, -0.5, 0.95, 0, 1, 0 },
		arm = { 0, 0, 0.2, -0.7, 0.4, 1.3, 0.75, 0, 1, 0 },
		wing = { 0, 0, 0.3, 0.6, 0.6, 0.8, 0.95, 0, 1, 0 },
		tailPitch = { 0, 0, 0.2, 0.3, 0.42, -0.25, 0.9, 0, 1, 0 },
	},
	Pounce = {
		melee = true,
		release = 0.44,
		origin = "head",
		travel = { 0, 0, 0.16, -0.03, 0.44, 1, 0.56, 1, 0.92, 0, 1, 0 },
		lift = { 0, 0, 0.16, -0.08, 0.31, 0.75, 0.45, 0, 0.56, 0, 0.74, 0.6, 0.92, 0, 1, 0 },
		pitch = { 0, 0, 0.16, -0.1, 0.26, 0.4, 0.42, -0.35, 0.56, 0, 0.72, 0.25, 0.92, 0, 1, 0 },
		head = { 0, 0, 0.26, 0.3, 0.42, -0.45, 0.55, 0.2, 0.9, 0, 1, 0 },
		front = { 0, 0, 0.16, -0.25, 0.3, 1.2, 0.42, 1, 0.52, -0.6, 0.74, 0.7, 0.92, 0, 1, 0 },
		back = { 0, 0, 0.16, 0.35, 0.3, -1, 0.46, 0.4, 0.74, -0.7, 0.92, 0, 1, 0 },
		tailPitch = { 0, 0, 0.3, 0.35, 0.46, -0.3, 0.9, 0, 1, 0 },
	},
	Slam = {
		melee = true,
		release = 0.48,
		origin = "ground",
		travel = { 0, 0, 0.14, 0, 0.4, 0.97, 0.48, 1, 0.6, 1, 0.93, 0, 1, 0 },
		lift = { 0, 0, 0.14, -0.1, 0.34, 1.25, 0.48, 0, 0.6, 0, 0.77, 0.7, 0.93, 0, 1, 0 },
		pitch = { 0, 0, 0.3, 0.3, 0.46, -0.3, 0.58, 0, 1, 0 },
		head = { 0, 0, 0.3, 0.35, 0.48, -0.4, 0.7, 0, 1, 0 },
		front = { 0, 0, 0.3, 1.1, 0.48, -0.2, 0.6, 0, 1, 0 },
		back = { 0, 0, 0.3, -0.6, 0.48, 0.2, 0.6, 0, 1, 0 },
		arm = { 0, 0, 0.32, 2.5, 0.48, 0.4, 0.75, 0, 1, 0 },
		armOut = { 0, 0, 0.32, 0.3, 0.5, 0, 1, 0 },
	},
	Roll = {
		melee = true,
		release = 0.42,
		origin = "ground",
		travel = { 0, 0, 0.14, -0.05, 0.42, 1, 0.52, 0.9, 0.92, 0, 1, 0 },
		lift = { 0, 0, 0.12, 0.15, 0.42, 0, 0.55, 0.35, 0.7, 0.1, 0.92, 0, 1, 0 },
		pitch = { 0, 0, 0.1, 0, 0.42, -2 * TAU, 0.52, -2 * TAU, 0.9, -TAU, 1, -TAU },
		front = { 0, 0, 0.12, 0.9, 0.85, 0.9, 1, 0 },
		back = { 0, 0, 0.12, -0.9, 0.85, -0.9, 1, 0 },
		arm = { 0, 0, 0.12, 1, 0.85, 1, 1, 0 },
		head = { 0, 0, 0.12, -0.4, 0.85, -0.4, 1, 0 },
		tailPitch = { 0, 0, 0.12, 0.4, 0.85, 0.4, 1, 0 },
	},
	Spin = {
		melee = true,
		release = 0.42,
		origin = "ground",
		travel = { 0, 0, 0.16, 0, 0.42, 1, 0.58, 1, 0.92, 0, 1, 0 },
		lift = { 0, 0, 0.16, -0.12, 0.58, -0.08, 0.92, 0, 1, 0 },
		yaw = { 0, 0, 0.08, 0, 0.95, 4 * TAU, 1, 4 * TAU },
		roll = { 0, 0, 0.3, 0.14, 0.6, -0.14, 0.92, 0, 1, 0 },
		front = { 0, 0, 0.14, 0.9, 0.86, 0.9, 1, 0 },
		back = { 0, 0, 0.14, -0.9, 0.86, -0.9, 1, 0 },
		armOut = { 0, 0, 0.14, 0.9, 0.86, 0.9, 1, 0 },
	},
	Dive = {
		melee = true,
		release = 0.46,
		origin = "head",
		travel = { 0, 0, 0.2, 0.05, 0.46, 1, 0.54, 1, 0.93, 0, 1, 0 },
		lift = { 0, 0, 0.24, 1.6, 0.46, 0.05, 0.54, 0.15, 0.74, 1.1, 0.95, 0, 1, 0 },
		pitch = { 0, 0, 0.16, 0.4, 0.34, -0.75, 0.46, -0.3, 0.6, 0.35, 0.95, 0, 1, 0 },
		roll = { 0, 0, 0.6, 0, 0.76, 0.35, 0.95, 0, 1, 0 },
		head = { 0, 0, 0.24, 0.3, 0.44, -0.3, 0.7, 0, 1, 0 },
		front = { 0, 0, 0.3, -0.4, 0.46, 1.1, 0.7, 0, 1, 0 },
		back = { 0, 0, 0.3, -0.6, 0.46, 0.6, 0.7, 0, 1, 0 },
		wing = { 0, 0, 0.1, 1.4, 0.18, 0.4, 0.26, 1.4, 0.36, 0.25, 0.48, 1.5, 0.62, 0.4, 0.74, 1.4, 0.95, 0, 1, 0 },
	},
	Burrow = {
		melee = true,
		release = 0.44,
		origin = "ground",
		travel = { 0, 0, 0.17, 0, 0.34, 1, 0.62, 1, 0.76, 0, 1, 0 },
		lift = { 0, 0, 0.17, -1.2, 0.34, -1.2, 0.46, 0.4, 0.52, 0.35, 0.62, -1.2, 0.76, -1.2, 0.92, 0, 1, 0 },
		pitch = { 0, 0, 0.12, -0.6, 0.3, 0.7, 0.46, 0.35, 0.6, -0.6, 0.76, 0.4, 0.92, 0, 1, 0 },
		head = { 0, 0, 0.36, 0.5, 0.47, -0.4, 0.6, 0, 1, 0 },
		front = { 0, 0, 0.12, 0.9, 0.44, 1.1, 0.6, 0.4, 0.9, 0, 1, 0 },
		arm = { 0, 0, 0.12, 1.4, 0.44, 2, 0.6, 0.4, 0.9, 0, 1, 0 },
	},
	Blink = {
		melee = true,
		release = 0.34,
		origin = "arm",
		travel = { 0, 0, 0.2, 0, 0.21, 1, 0.68, 1, 0.69, 0, 1, 0 },
		lift = { 0, 0, 0.18, -0.08, 0.22, 0.2, 0.36, 0, 0.66, 0.05, 0.7, 0.18, 0.88, 0, 1, 0 },
		pitch = { 0, 0, 0.18, -0.2, 0.24, 0.3, 0.38, -0.4, 0.62, 0, 1, 0 },
		yaw = { 0, 0, 0.2, 0, 0.24, 0.7, 0.4, -0.7, 0.64, 0, 1, 0 },
		head = { 0, 0, 0.24, 0.3, 0.38, -0.3, 0.6, 0, 1, 0 },
		front = { 0, 0, 0.24, 1.1, 0.38, -0.5, 0.6, 0, 1, 0 },
		arm = { 0, 0, 0.24, 2.3, 0.38, 0.2, 0.64, 0, 1, 0 },
		armOut = { 0, 0, 0.24, 0.6, 0.38, 0, 1, 0 },
		tailYaw = { 0, 0, 0.24, 0.3, 0.4, -0.3, 0.7, 0, 1, 0 },
	},
	Spit = {
		melee = false,
		release = 0.32,
		origin = "head",
		travel = { 0, 0, 0.24, -0.04, 0.34, 0.06, 0.7, 0, 1, 0 },
		lift = { 0, 0, 0.24, -0.06, 0.34, 0.14, 0.55, 0, 1, 0 },
		pitch = { 0, 0, 0.24, 0.3, 0.34, -0.28, 0.7, 0, 1, 0 },
		head = { 0, 0, 0.24, 0.55, 0.34, -0.4, 0.7, 0, 1, 0 },
		front = { 0, 0, 0.24, -0.25, 0.34, 0.35, 0.7, 0, 1, 0 },
		arm = { 0, 0, 0.24, -0.6, 0.34, 0.9, 0.7, 0, 1, 0 },
		wing = { 0, 0, 0.24, 0.7, 0.4, 0.2, 0.8, 0, 1, 0 },
		tailPitch = { 0, 0, 0.24, -0.2, 0.36, 0.3, 0.75, 0, 1, 0 },
	},
	Cast = {
		melee = false,
		release = 0.36,
		origin = "arm",
		lift = { 0, 0, 0.28, 0.35, 0.5, 0.3, 0.88, 0, 1, 0 },
		pitch = { 0, 0, 0.28, 0.2, 0.38, -0.22, 0.7, 0, 1, 0 },
		yaw = { 0, 0, 0.36, 0, 0.88, TAU, 1, TAU },
		head = { 0, 0, 0.28, 0.4, 0.4, -0.2, 0.7, 0, 1, 0 },
		front = { 0, 0, 0.28, 0.6, 0.4, 0.2, 0.8, 0, 1, 0 },
		arm = { 0, 0, 0.28, 2.2, 0.4, 1.3, 0.8, 0, 1, 0 },
		armOut = { 0, 0, 0.28, 0.8, 0.4, 0.1, 0.8, 0, 1, 0 },
		wing = { 0, 0, 0.28, 1.4, 0.5, 0.8, 0.9, 0, 1, 0 },
		tailPitch = { 0, 0, 0.3, -0.25, 0.9, 0, 1, 0 },
	},
	Stomp = {
		melee = false,
		release = 0.4,
		origin = "ground",
		travel = { 0, 0, 0.26, -0.02, 0.4, 0.06, 0.8, 0, 1, 0 },
		lift = { 0, 0, 0.26, 0.3, 0.4, -0.05, 0.55, 0.05, 0.75, 0, 1, 0 },
		pitch = { 0, 0, 0.26, 0.75, 0.4, -0.22, 0.6, 0.05, 0.85, 0, 1, 0 },
		head = { 0, 0, 0.26, 0.35, 0.42, -0.45, 0.75, 0, 1, 0 },
		front = { 0, 0, 0.26, 1.1, 0.4, -0.15, 0.65, 0, 1, 0 },
		back = { 0, 0, 0.26, -0.7, 0.4, 0.15, 0.65, 0, 1, 0 },
		wing = { 0, 0, 0.26, 1.4, 0.42, 0.3, 0.8, 0, 1, 0 },
		tailPitch = { 0, 0, 0.26, -0.2, 0.42, 0.35, 0.8, 0, 1, 0 },
	},
	Whip = {
		melee = false,
		release = 0.42,
		origin = "tail",
		travel = { 0, 0, 0.42, 0.1, 0.85, 0, 1, 0 },
		lift = { 0, 0, 0.14, -0.05, 0.36, 0.3, 0.6, 0, 1, 0 },
		yaw = { 0, 0, 0.12, -0.35, 0.62, TAU, 1, TAU },
		roll = { 0, 0, 0.35, 0.22, 0.62, 0, 1, 0 },
		front = { 0, 0, 0.35, 0.6, 0.62, 0, 1, 0 },
		back = { 0, 0, 0.35, -0.5, 0.62, 0, 1, 0 },
		arm = { 0, 0, 0.35, 0.8, 0.7, 0, 1, 0 },
		armOut = { 0, 0, 0.35, 0.8, 0.7, 0, 1, 0 },
		wing = { 0, 0, 0.35, 1.1, 0.75, 0, 1, 0 },
		tailYaw = { 0, 0, 0.18, 0.3, 0.42, -0.35, 0.75, 0, 1, 0 },
		tailPitch = { 0, 0, 0.35, 0.18, 0.75, 0, 1, 0 },
	},
	Flap = {
		melee = false,
		release = 0.36,
		origin = "head",
		travel = { 0, 0, 0.26, -0.03, 0.4, 0.04, 0.8, 0, 1, 0 },
		lift = { 0, 0, 0.26, 0.7, 0.4, 0.5, 0.6, 0.65, 0.92, 0, 1, 0 },
		pitch = { 0, 0, 0.26, 0.45, 0.4, -0.35, 0.65, 0, 1, 0 },
		head = { 0, 0, 0.26, 0.25, 0.4, -0.3, 0.7, 0, 1, 0 },
		front = { 0, 0, 0.26, 0.5, 0.4, -0.3, 0.7, 0, 1, 0 },
		wing = { 0, 0, 0.12, 0.5, 0.27, 1.6, 0.38, -0.1, 0.55, 1.2, 0.7, 0.2, 0.8, 0.7, 0.95, 0, 1, 0 },
		tailPitch = { 0, 0, 0.26, -0.25, 0.4, 0.25, 0.8, 0, 1, 0 },
	},
	Throw = {
		melee = false,
		release = 0.36,
		origin = "arm",
		travel = { 0, 0, 0.26, -0.04, 0.38, 0.08, 0.8, 0, 1, 0 },
		lift = { 0, 0, 0.26, 0.12, 0.36, 0.2, 0.55, 0, 1, 0 },
		pitch = { 0, 0, 0.26, 0.3, 0.38, -0.35, 0.7, 0, 1, 0 },
		yaw = { 0, 0, 0.26, -0.6, 0.4, 0.5, 0.75, 0, 1, 0 },
		head = { 0, 0, 0.26, 0.2, 0.4, -0.2, 0.7, 0, 1, 0 },
		front = { 0, 0, 0.26, -0.3, 0.4, 0.4, 0.7, 0, 1, 0 },
		back = { 0, 0, 0.26, 0.3, 0.4, -0.4, 0.7, 0, 1, 0 },
		arm = { 0, 0, 0.26, 2.8, 0.4, 0.6, 0.75, 0, 1, 0 },
		wing = { 0, 0, 0.26, 1.5, 0.4, 0, 1, 0 },
	},
	Roar = {
		melee = false,
		release = 0.36,
		origin = "head",
		travel = { 0, 0, 0.26, -0.05, 0.4, 0.12, 0.85, 0, 1, 0 },
		lift = { 0, 0, 0.26, 0.2, 0.4, 0.08, 0.6, 0.12, 0.9, 0, 1, 0 },
		pitch = { 0, 0, 0.26, 0.32, 0.4, -0.2, 0.65, -0.12, 0.92, 0, 1, 0 },
		head = { 0, 0, 0.26, 0.4, 0.38, -0.3, 0.65, -0.2, 0.92, 0, 1, 0 },
		front = { 0, 0, 0.26, 0.6, 0.4, -0.1, 0.7, 0, 1, 0 },
		arm = { 0, 0, 0.26, -0.5, 0.4, 0.9, 0.8, 0, 1, 0 },
		armOut = { 0, 0, 0.26, 0.6, 0.45, 0.2, 0.9, 0, 1, 0 },
		wing = { 0, 0, 0.26, 1.5, 0.4, 0.5, 0.6, 1.1, 0.92, 0, 1, 0 },
		tailYaw = { 0, 0, 0.26, 0.12, 0.5, -0.12, 0.9, 0, 1, 0 },
		tailPitch = { 0, 0, 0.26, -0.1, 0.42, 0.12, 0.9, 0, 1, 0 },
	},
	-- Chrono-Kraken : une courbe par attaque (AttackConfig.COMBOS). Ses bras sont les deux grands tentacules à pendule :
	-- arm les envoie vers l'avant, armOut les lève. Recul puis rayon ; il referme les bras sur la bulle et les ouvre d'un coup
	KrakenStop = {
		melee = false,
		release = 0.14,
		origin = "head",
		travel = { 0, 0, 0.13, -0.03, 0.2, 0.03, 0.5, 0, 0.72, -0.03, 0.82, 0.03, 1, 0 },
		lift = { 0, 0, 0.13, 0.08, 0.2, 0.02, 0.5, 0.06, 0.74, 0.14, 0.82, 0.02, 1, 0 },
		pitch = { 0, 0, 0.13, 0.22, 0.19, -0.16, 0.45, -0.05, 0.74, 0.12, 0.82, -0.2, 1, 0 },
		head = { 0, 0, 0.13, 0.18, 0.19, -0.14, 0.5, 0, 0.74, 0.16, 0.82, -0.2, 1, 0 },
		arm = { 0, 0, 0.13, -0.3, 0.2, 0.5, 0.5, 0.35, 0.74, 0.9, 0.82, 0.1, 1, 0 },
		armOut = { 0, 0, 0.13, 0.35, 0.2, 0.1, 0.5, -0.05, 0.74, -0.2, 0.82, 0.65, 1, 0 },
		front = { 0, 0, 0.13, -0.15, 0.2, 0.2, 0.6, 0, 0.82, 0.3, 1, 0 },
		back = { 0, 0, 0.13, 0.15, 0.2, -0.2, 0.6, 0, 0.82, -0.25, 1, 0 },
	},
	-- Appelle un cadran de chaque côté puis au-dessus : le corps se tourne vers celui qui tire
	KrakenGates = {
		melee = false,
		release = 0.1,
		origin = "head",
		lift = { 0, 0, 0.1, 0.06, 0.35, 0.03, 0.5, 0.08, 0.68, 0.04, 0.84, 0.18, 0.92, 0.05, 1, 0 },
		pitch = { 0, 0, 0.1, 0.06, 0.18, -0.08, 0.66, 0.04, 0.78, 0.2, 0.86, -0.18, 1, 0 },
		yaw = { 0, 0, 0.1, 0.3, 0.26, 0.24, 0.44, -0.3, 0.6, -0.24, 0.74, 0, 1, 0 },
		roll = { 0, 0, 0.1, 0.1, 0.26, 0.06, 0.44, -0.1, 0.6, -0.06, 0.74, 0, 1, 0 },
		head = { 0, 0, 0.1, 0.1, 0.18, -0.1, 0.66, 0, 0.78, 0.25, 0.86, -0.2, 1, 0 },
		arm = { 0, 0, 0.3, 0.1, 0.46, 0.55, 0.64, 0.1, 0.8, 0.5, 1, 0 },
		armL = { 0, 0, 0.12, 0.55, 0.3, 0.1, 0.64, 0.05, 0.8, 0.5, 1, 0 },
		armOut = { 0, 0, 0.12, 0.3, 0.3, 0.1, 0.46, 0.3, 0.64, 0.1, 0.78, 0.6, 0.86, 0.15, 1, 0 },
		back = { 0, 0, 0.12, 0.2, 0.3, -0.1, 0.46, 0.2, 0.64, -0.1, 0.8, 0.3, 1, 0 },
	},
	-- Lève les pendules au ciel, les tient, puis les abat aux douze coups
	KrakenMidnight = {
		melee = false,
		release = 0.18,
		origin = "arm",
		lift = { 0, 0, 0.12, 0.12, 0.19, 0.02, 0.5, 0.1, 0.8, 0.2, 0.87, -0.02, 1, 0 },
		pitch = { 0, 0, 0.12, 0.16, 0.19, -0.12, 0.5, 0.05, 0.8, 0.16, 0.87, -0.2, 1, 0 },
		head = { 0, 0, 0.12, 0.3, 0.19, -0.2, 0.5, 0.05, 0.8, 0.3, 0.87, -0.25, 1, 0 },
		arm = { 0, 0, 0.12, 0.2, 0.19, 0.6, 0.5, 0.2, 0.8, 0.1, 0.87, 0.8, 1, 0 },
		armOut = { 0, 0, 0.12, 0.6, 0.19, -0.1, 0.5, 0.45, 0.8, 0.8, 0.87, -0.2, 1, 0 },
		front = { 0, 0, 0.5, 0, 0.8, -0.2, 0.87, 0.35, 1, 0 },
		back = { 0, 0, 0.5, 0, 0.8, 0.2, 0.87, -0.35, 1, 0 },
	},
	-- Se balance d'un bord à l'autre avec le balancier : à l'arrêt au changement de coup, au milieu aux dégâts
	KrakenPendulum = {
		melee = false,
		release = 0.12,
		origin = "arm",
		lift = { 0, 0, 0.06, 0.05, 0.125, 0, 0.25, 0.05, 0.375, 0, 0.5, 0.05, 0.625, 0, 0.75, 0.07, 0.875, 0, 1, 0 },
		yaw = { 0, 0, 0.06, 0.14, 0.25, -0.14, 0.5, 0.14, 0.75, -0.14, 0.93, 0.06, 1, 0 },
		roll = { 0, 0, 0.06, 0.2, 0.25, -0.2, 0.5, 0.2, 0.75, -0.24, 0.92, 0.14, 1, 0 },
		head = { 0, 0, 0.125, -0.12, 0.25, 0.08, 0.375, -0.12, 0.5, 0.08, 0.625, -0.12, 0.75, 0.12, 0.875, -0.2, 1, 0 },
		arm = { 0, 0, 0.125, 0.45, 0.25, -0.2, 0.375, 0.45, 0.5, -0.2, 0.625, 0.45, 0.75, -0.3, 0.875, 0.7, 1, 0 },
		armOut = { 0, 0, 0.06, 0.25, 0.8, 0.25, 0.9, 0.05, 1, 0 },
		back = { 0, 0, 0.06, 0.4, 0.25, -0.4, 0.5, 0.4, 0.75, -0.4, 0.93, 0.2, 1, 0 },
	},
	-- Dresse ses tentacules et les plante dans le sol à chaque coup
	KrakenTentacles = {
		melee = false,
		release = 0.18,
		origin = "ground",
		lift = { 0, 0, 0.1, 0.1, 0.18, -0.03, 0.34, 0, 0.44, 0.1, 0.52, -0.03, 0.66, 0, 0.8, 0.22, 0.88, -0.04, 1, 0 },
		pitch = { 0, 0, 0.1, 0.14, 0.18, -0.12, 0.34, 0, 0.44, 0.14, 0.52, -0.12, 0.66, 0, 0.8, 0.26, 0.88, -0.2, 1, 0 },
		head = { 0, 0, 0.1, 0.15, 0.18, -0.15, 0.44, 0.15, 0.52, -0.15, 0.8, 0.25, 0.88, -0.25, 1, 0 },
		arm = { 0, 0, 0.34, 0, 0.44, -0.3, 0.52, 0.7, 0.66, 0.1, 0.8, -0.4, 0.88, 0.8, 1, 0 },
		armL = { 0, 0, 0.1, -0.3, 0.18, 0.7, 0.34, 0.1, 0.66, 0.1, 0.8, -0.4, 0.88, 0.8, 1, 0 },
		armOut = { 0, 0, 0.1, 0.3, 0.18, -0.1, 0.44, 0.3, 0.52, -0.1, 0.8, 0.6, 0.88, -0.15, 1, 0 },
		front = { 0, 0, 0.1, 0.6, 0.18, -0.1, 0.34, 0, 0.44, 0.6, 0.52, -0.1, 0.66, 0, 0.8, 0.8, 0.88, -0.15, 1, 0 },
		back = { 0, 0, 0.1, -0.2, 0.18, 0.1, 0.44, -0.2, 0.52, 0.1, 0.8, -0.35, 0.88, 0.15, 1, 0 },
	},
	-- Astral-Nexus : une seule courbe pour toute l'attaque (2 ou 3 coups, AttackConfig.COMBOS)
	-- Deux tirs : il se cambre, le cœur tire, recul ; puis il charge plus longtemps et tire l'orbe
	NexusCannon = {
		melee = false,
		release = 0.2,
		origin = "head",
		travel = { 0, 0, 0.14, -0.02, 0.24, 0.03, 0.4, 0, 0.62, -0.04, 0.7, -0.02, 0.76, -0.07, 1, 0 },
		lift = { 0, 0, 0.14, 0.12, 0.26, 0.08, 0.62, 0.34, 0.72, 0.26, 0.86, 0.2, 1, 0 },
		pitch = { 0, 0, 0.14, 0.2, 0.22, -0.12, 0.4, 0.04, 0.62, 0.3, 0.7, -0.2, 0.78, 0.16, 1, 0 },
		head = { 0, 0, 0.14, 0.25, 0.22, -0.2, 0.62, 0.3, 0.7, -0.25, 1, 0 },
		arm = { 0, 0, 0.14, -0.5, 0.22, 0.9, 0.42, 0.5, 0.62, -0.7, 0.7, 1.3, 0.84, 0.9, 1, 0 },
		armOut = { 0, 0, 0.14, 0.6, 0.22, 0.25, 0.62, 0.95, 0.7, 0.35, 1, 0 },
		wing = { 0, 0, 0.14, 0.9, 0.22, 0.3, 0.62, 1.25, 0.7, 0.2, 0.84, 0.6, 1, 0 },
		tailPitch = { 0, 0, 0.22, -0.2, 0.62, 0.25, 0.72, -0.35, 1, 0 },
	},
	-- Rayon tenu : bras tendus, penché dans le souffle, ailes grandes ouvertes
	NexusHelix = {
		melee = false,
		release = 0.14,
		origin = "head",
		travel = { 0, 0, 0.1, -0.03, 0.18, 0.02, 0.5, -0.03, 0.85, -0.05, 1, 0 },
		lift = { 0, 0, 0.1, 0.2, 0.3, 0.28, 0.5, 0.22, 0.7, 0.3, 0.88, 0.24, 1, 0 },
		pitch = { 0, 0, 0.1, 0.26, 0.17, -0.14, 0.86, -0.18, 0.93, 0.12, 1, 0 },
		roll = { 0, 0, 0.18, 0, 0.4, 0.06, 0.65, -0.06, 0.88, 0, 1, 0 },
		head = { 0, 0, 0.1, 0.35, 0.17, -0.15, 0.88, -0.1, 1, 0 },
		arm = { 0, 0, 0.1, -0.6, 0.17, 1.35, 0.88, 1.45, 1, 0 },
		armOut = { 0, 0, 0.1, 0.9, 0.17, 0.15, 0.88, 0.2, 1, 0 },
		wing = { 0, 0, 0.1, 0.4, 0.18, 1.2, 0.36, 0.9, 0.54, 1.25, 0.72, 0.9, 0.88, 1.3, 1, 0 },
		tailPitch = { 0, 0, 0.1, 0.2, 0.18, -0.3, 0.88, -0.35, 1, 0 },
	},
	-- S'élève, bras au ciel ; les abat (colonne), resserre les mains (dôme), les écarte d'un coup (explosion)
	NexusJudgment = {
		melee = false,
		release = 0.15,
		origin = "arm",
		lift = { 0, 0, 0.13, 0.5, 0.2, 0.36, 0.45, 0.45, 0.72, 0.6, 0.84, 0.42, 0.92, 0.2, 1, 0 },
		pitch = { 0, 0, 0.12, 0.24, 0.18, -0.24, 0.3, 0, 0.72, 0.1, 0.83, -0.12, 1, 0 },
		head = { 0, 0, 0.12, 0.45, 0.18, -0.35, 0.34, -0.1, 0.72, -0.2, 0.83, 0.3, 1, 0 },
		arm = { 0, 0, 0.12, 2.9, 0.18, 0.7, 0.34, 1.2, 0.72, 1.35, 0.83, 0.5, 1, 0 },
		armOut = { 0, 0, 0.12, 0.3, 0.2, 0.7, 0.45, 0.15, 0.74, -0.1, 0.83, 1.4, 1, 0 },
		wing = { 0, 0, 0.12, 1.35, 0.18, 0.1, 0.45, 0.7, 0.74, 0.1, 0.83, 1.5, 1, 0 },
		tailPitch = { 0, 0, 0.12, -0.3, 0.2, 0.25, 0.74, 0.1, 0.83, -0.35, 1, 0 },
	},
	-- Bras droit, bras gauche, puis les deux après un tour complet
	NexusRings = {
		melee = false,
		release = 0.1,
		origin = "arm",
		travel = { 0, 0, 0.07, -0.02, 0.13, 0.03, 0.33, 0, 0.46, 0.03, 0.66, -0.03, 0.8, 0.05, 1, 0 },
		lift = { 0, 0, 0.1, 0.1, 0.34, 0.12, 0.44, 0.16, 0.7, 0.45, 0.8, 0.2, 1, 0 },
		pitch = { 0, 0, 0.07, 0.14, 0.13, -0.16, 0.36, 0.1, 0.46, -0.16, 0.7, 0.24, 0.78, -0.28, 1, 0 },
		yaw = { 0, 0, 0.07, -0.5, 0.13, 0.4, 0.38, 0.6, 0.46, -0.4, 0.58, 0, 0.78, TAU, 1, TAU },
		head = { 0, 0, 0.13, -0.15, 0.46, -0.15, 0.7, 0.25, 0.79, -0.25, 1, 0 },
		arm = { 0, 0, 0.07, 2.7, 0.14, 0.4, 0.3, 0, 0.6, 0, 0.7, 2.8, 0.79, 0.6, 1, 0 },
		armL = { 0, 0, 0.3, 0, 0.39, 2.7, 0.47, 0.4, 0.6, 0, 0.7, 2.8, 0.79, 0.6, 1, 0 },
		armOut = { 0, 0, 0.13, 0.4, 0.3, 0.1, 0.46, 0.4, 0.68, 0.9, 0.8, 0.1, 1, 0 },
		wing = { 0, 0, 0.07, 0.8, 0.14, 0.1, 0.38, 0.9, 0.47, 0.1, 0.7, 1.4, 0.8, 0, 1, 0 },
	},
	-- Monte très haut, fait tourner ses cubes au-dessus de lui, puis abat les deux bras
	NexusMeteor = {
		melee = false,
		release = 0.28,
		origin = "arm",
		travel = { 0, 0, 0.6, -0.04, 0.82, 0.04, 1, 0 },
		lift = { 0, 0, 0.2, 0.45, 0.5, 0.6, 0.7, 0.75, 0.82, 0.1, 0.9, 0.05, 1, 0 },
		pitch = { 0, 0, 0.2, 0.18, 0.3, -0.05, 0.68, 0.34, 0.81, -0.34, 0.9, -0.1, 1, 0 },
		head = { 0, 0, 0.2, 0.4, 0.68, 0.5, 0.81, -0.35, 1, 0 },
		arm = { 0, 0, 0.18, 2.6, 0.3, 1.9, 0.5, 2.8, 0.7, 3, 0.81, 0.3, 1, 0 },
		armOut = { 0, 0, 0.18, 0.6, 0.5, 0.35, 0.7, 0.7, 0.82, 0.1, 1, 0 },
		wing = { 0, 0, 0.18, 1.3, 0.3, 0.5, 0.5, 1.1, 0.7, 1.5, 0.82, 0, 1, 0 },
		tailPitch = { 0, 0, 0.7, -0.35, 0.82, 0.3, 1, 0 },
	},
}

export type BodyPose = { travel: number, lift: number, pitch: number, yaw: number, roll: number }
export type RolePose = { pitch: number, yaw: number, roll: number, reach: number }

local AttackMotion = {}

AttackMotion.MOVES = MOVES

-- Valeur d'un canal à l'instant p (transitions douces entre deux clés).
local function sample(channel: Channel?, p: number): number
	if channel == nil then
		return 0
	end
	local count = #channel
	if p <= channel[1] then
		return channel[2]
	end
	for i = 3, count, 2 do
		if p <= channel[i] then
			local from, to = channel[i - 1], channel[i + 1]
			local a = (p - channel[i - 2]) / (channel[i] - channel[i - 2])
			return from + (to - from) * a * a * (3 - 2 * a)
		end
	end
	return channel[count]
end

AttackMotion.sample = sample

function AttackMotion.body(move: string, p: number): BodyPose
	local def = MOVES[move]
	return {
		travel = sample(def.travel, p),
		lift = sample(def.lift, p),
		pitch = sample(def.pitch, p),
		yaw = sample(def.yaw, p),
		roll = sample(def.roll, p),
	}
end

-- Mouvement d'un membre en plus de son animation habituelle ; nil = rien. reach : avancée vers l'avant (part de la
-- hauteur du monstre), pour les morceaux détachés du corps.
function AttackMotion.role(move: string, role: string, p: number): RolePose?
	local def = MOVES[move]
	local pitch, roll, reach = 0, 0, 0
	if role == "head" or role == "headTurn" then
		pitch = sample(def.head, p)
	elseif role == "legFL" or role == "legFR" then
		pitch = sample(def.front, p)
	elseif role == "legBL" or role == "legBR" then
		pitch = sample(def.back, p)
	elseif role == "legA" then
		pitch = 0.7 * sample(def.front, p)
	elseif role == "legB" then
		pitch = 0.7 * sample(def.back, p)
	elseif role == "swing" then
		pitch = 0.4 * sample(def.back, p)
	elseif role == "wingFoldL" then
		roll = -sample(def.wing, p)
	elseif role == "wingFoldR" then
		roll = sample(def.wing, p)
	elseif role == "armL" or role == "scytheL" then
		-- le bras gauche suit un peu moins que le droit
		pitch = if def.armL then sample(def.armL, p) else 0.75 * sample(def.arm, p)
		roll = -sample(def.armOut, p)
	elseif role == "armR" or role == "scytheR" then
		pitch = sample(def.arm, p)
		roll = sample(def.armOut, p)
	elseif role == "hoverL" or role == "hoverR" then
		reach = (if role == "hoverR" then 0.3 else 0.2) * sample(def.arm, p)
	else
		return nil
	end
	return { pitch = pitch, yaw = 0, roll = roll, reach = reach }
end

-- Lacet et tangage d'un segment de queue (rang i sur `count`) : l'angle total est partagé entre les segments.
function AttackMotion.tail(move: string, count: number, p: number): (number, number)
	local def = MOVES[move]
	local share = 3 / math.max(3, count)
	return sample(def.tailYaw, p) * share, sample(def.tailPitch, p) * share
end

return table.freeze(AttackMotion)
