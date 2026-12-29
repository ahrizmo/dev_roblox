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
	Aegis = {
		-- Contrôle des systèmes : visière à gauche puis à droite, par crans, les lames se recalent
		{
			name = "Scan",
			length = 5,
			flash = 0.3,
			pitch = { 0, 0, 0.16, -0.05, 0.84, -0.05, 1, 0 },
			yaw = { 0, 0, 0.2, 0, 0.26, 0.14, 0.46, 0.14, 0.54, -0.14, 0.8, -0.14, 1, 0 },
			head = { 0, 0, 0.14, -0.08, 0.84, -0.08, 1, 0 },
			headYaw = {
				0,
				0,
				0.12,
				0,
				0.17,
				0.3,
				0.26,
				0.3,
				0.3,
				0.55,
				0.44,
				0.55,
				0.54,
				-0.3,
				0.64,
				-0.3,
				0.68,
				-0.55,
				0.82,
				-0.55,
				1,
				0,
			},
			arm = { 0, 0, 0.2, 0.12, 0.8, 0.12, 1, 0 },
			wing = { 0, 0, 0.26, 0, 0.3, 0.1, 0.44, 0.1, 0.68, 0, 0.72, 0.1, 0.84, 0.1, 1, 0 },
		},
		-- Rechargement : serre les bras, puis verrouille ses lames grandes ouvertes ; les cubes accélèrent
		{
			name = "Deploy",
			length = 4.8,
			flash = 0.42,
			lift = { 0, 0, 0.32, -0.04, 0.42, 0.06, 0.74, 0.04, 1, 0 },
			pitch = { 0, 0, 0.32, -0.12, 0.42, 0.1, 0.74, 0.06, 1, 0 },
			head = { 0, 0, 0.32, -0.22, 0.42, 0.16, 0.74, 0.1, 1, 0 },
			arm = { 0, 0, 0.32, 0.6, 0.42, 0.05, 1, 0 },
			armOut = { 0, 0, 0.32, -0.16, 0.42, 0.34, 0.74, 0.26, 1, 0 },
			wing = { 0, 0, 0.32, -0.22, 0.4, 0.3, 0.45, 0.2, 0.74, 0.2, 1, 0 },
			spread = { 0, 0, 0.32, -0.34, 0.4, 0.34, 0.45, 0.26, 0.74, 0.26, 1, 0 },
			rush = { 0, 0, 0.34, 0.4, 0.44, 4, 0.8, 0.8, 1, 0 },
		},
		-- Garde : lève l'avant-bras gauche ; un bouclier alvéolé s'allume autour de lui
		{
			name = "Guard",
			length = 5,
			flash = 0.34,
			lift = { 0, 0, 0.32, -0.05, 0.74, -0.04, 1, 0 },
			pitch = { 0, 0, 0.32, -0.1, 0.74, -0.08, 1, 0 },
			head = { 0, 0, 0.32, -0.1, 0.74, 0.04, 1, 0 },
			arm = { 0, 0, 0.32, 1.15, 0.74, 1.05, 1, 0 },
			armOut = { 0, 0, 0.32, -0.2, 0.74, -0.16, 1, 0 },
			wing = { 0, 0, 0.32, -0.14, 0.74, -0.1, 1, 0 },
			spread = { 0, 0, 0.32, -0.24, 0.74, -0.18, 1, 0 },
			rush = { 0, 0, 0.32, 1.6, 0.74, 1.2, 1, 0 },
		},
	} :: { Gesture },
	Glacier = {
		-- Se tasse sur ses anneaux, puis dresse le cou et souffle du givre vers le ciel
		{
			name = "Rear",
			length = 4.8,
			flash = 0.4,
			lift = { 0, 0, 0.3, -0.03, 0.42, 0.05, 0.72, 0.03, 1, 0 },
			pitch = { 0, 0, 0.3, -0.1, 0.42, 0.12, 0.72, 0.08, 1, 0 },
			head = { 0, 0, 0.3, -0.24, 0.43, 0.32, 0.72, 0.24, 1, 0 },
			wing = { 0, 0, 0.3, -0.2, 0.42, 0.5, 0.52, 0.25, 0.62, 0.42, 0.76, 0.2, 1, 0 },
			spread = { 0, 0, 0.3, -0.3, 0.42, 0.3, 0.74, 0.18, 1, 0 },
			rush = { 0, 0, 0.32, 0.4, 0.44, 3, 0.8, 0.6, 1, 0 },
		},
		-- Cobra aux aguets : le cou se balance, le regard reste sur la route
		{
			name = "Sway",
			length = 5.2,
			yaw = { 0, 0, 0.2, 0.12, 0.45, -0.12, 0.7, 0.12, 0.88, -0.04, 1, 0 },
			head = { 0, 0, 0.2, -0.1, 0.45, 0.08, 0.7, -0.12, 1, 0 },
			headYaw = { 0, 0, 0.18, -0.35, 0.43, 0.35, 0.68, -0.35, 0.88, 0.1, 1, 0 },
			wing = { 0, 0, 0.25, 0.2, 0.5, -0.1, 0.75, 0.2, 1, 0 },
		},
		-- Baisse la tête et souffle sur le sol : un flocon géant s'y dessine
		{
			name = "Frost",
			length = 5,
			flash = 0.42,
			lift = { 0, 0, 0.24, 0.03, 0.42, -0.02, 0.72, -0.02, 1, 0 },
			pitch = { 0, 0, 0.24, 0.06, 0.42, -0.12, 0.72, -0.08, 1, 0 },
			head = { 0, 0, 0.24, 0.16, 0.42, -0.32, 0.72, -0.24, 0.86, 0.06, 1, 0 },
			headYaw = { 0, 0, 0.42, 0, 0.52, 0.16, 0.64, -0.16, 0.74, 0, 1, 0 },
			wing = { 0, 0, 0.24, 0.3, 0.42, -0.15, 0.72, 0, 1, 0 },
			spread = { 0, 0, 0.24, 0.2, 0.42, -0.35, 0.72, -0.2, 1, 0 },
			rush = { 0, 0, 0.4, 0.4, 0.5, 2, 0.85, 0.4, 1, 0 },
		},
	} :: { Gesture },
	Kintsu = {
		-- Se ramasse, puis ouvre ses neuf queues d'un coup dans une pluie de feuilles
		{
			name = "Fan",
			length = 4.8,
			flash = 0.4,
			lift = { 0, 0, 0.3, -0.04, 0.42, 0.05, 0.7, 0.03, 1, 0 },
			pitch = { 0, 0, 0.3, -0.12, 0.42, 0.12, 0.72, 0.06, 1, 0 },
			head = { 0, 0, 0.3, -0.2, 0.43, 0.24, 0.72, 0.14, 1, 0 },
			arm = { 0, 0, 0.3, 0.1, 0.42, 0.3, 0.72, 0.18, 1, 0 },
			armOut = { 0, 0, 0.42, 0.22, 0.72, 0.16, 1, 0 },
			wing = { 0, 0, 0.3, -0.24, 0.42, 0.26, 0.5, 0.14, 0.58, 0.22, 0.74, 0.14, 1, 0 },
			spread = { 0, 0, 0.3, -0.3, 0.42, 0.26, 0.74, 0.18, 1, 0 },
			tail = { 0, 0, 0.3, -0.16, 0.42, 0.3, 0.74, 0.14, 1, 0 },
			rush = { 0, 0, 0.32, 0.4, 0.44, 2.6, 0.8, 0.6, 1, 0 },
		},
		-- Renard aux aguets : museau bas, tête qui penche à gauche, à droite, une queue qui bat
		{
			name = "Listen",
			length = 5,
			pitch = { 0, 0, 0.18, -0.08, 0.8, -0.08, 1, 0 },
			yaw = { 0, 0, 0.14, 0, 0.3, 0.16, 0.44, 0.16, 0.64, -0.16, 0.82, -0.16, 1, 0 },
			head = { 0, 0, 0.18, -0.16, 0.46, -0.04, 0.6, -0.18, 0.82, -0.08, 1, 0 },
			headYaw = { 0, 0, 0.16, 0.42, 0.42, 0.42, 0.58, -0.42, 0.82, -0.42, 1, 0 },
			wing = { 0, 0, 0.3, 0.1, 0.5, -0.06, 0.7, 0.1, 1, 0 },
			tail = { 0, 0, 0.2, 0.16, 0.36, -0.12, 0.52, 0.16, 0.68, -0.12, 0.84, 0.1, 1, 0 },
			swing = { 0, 0, 0.3, 0.3, 0.5, -0.3, 0.7, 0.3, 1, 0 },
		},
		-- Lève une patte et salue : ses fêlures s'allument, un cercle d'or s'ouvre au sol
		{
			name = "Mend",
			length = 5,
			flash = 0.5,
			lift = { 0, 0, 0.34, 0.03, 0.5, -0.05, 0.7, -0.03, 1, 0 },
			pitch = { 0, 0, 0.34, 0.06, 0.5, -0.16, 0.7, -0.12, 1, 0 },
			head = { 0, 0, 0.34, 0.18, 0.5, -0.26, 0.7, -0.18, 1, 0 },
			arm = { 0, 0, 0.34, 0.8, 0.5, 0.45, 0.7, 0.4, 1, 0 },
			armOut = { 0, 0, 0.34, -0.12, 0.7, -0.16, 1, 0 },
			wing = { 0, 0, 0.34, 0.16, 0.5, -0.12, 0.7, -0.06, 1, 0 },
			tail = { 0, 0, 0.34, 0.18, 0.5, -0.12, 1, 0 },
			swing = { 0, 0, 0.34, -0.2, 0.5, 0.4, 0.66, -0.3, 0.82, 0.15, 1, 0 },
			rush = { 0, 0, 0.4, 0.5, 0.54, 1.8, 0.85, 0.4, 1, 0 },
		},
	} :: { Gesture },
	Mirage = {
		-- Replie ses ailes, puis les déploie en grand : plumes et étincelles s'envolent derrière lui
		{
			name = "Radiance",
			length = 5,
			flash = 0.44,
			lift = { 0, 0, 0.3, -0.05, 0.46, 0.09, 0.74, 0.05, 1, 0 },
			pitch = { 0, 0, 0.3, -0.1, 0.46, 0.1, 0.74, 0.06, 1, 0 },
			head = { 0, 0, 0.3, -0.2, 0.46, 0.2, 0.74, 0.12, 1, 0 },
			arm = { 0, 0, 0.3, 0.35, 0.46, 0.2, 0.74, 0.12, 1, 0 },
			armOut = { 0, 0, 0.3, -0.15, 0.46, 0.4, 0.74, 0.28, 1, 0 },
			wing = { 0, 0, 0.3, -0.3, 0.44, 0.34, 0.54, 0.22, 0.64, 0.3, 0.78, 0.2, 1, 0 },
			spread = { 0, 0, 0.3, -0.25, 0.46, 0.3, 0.78, 0.2, 1, 0 },
			tail = { 0, 0, 0.3, -0.12, 0.46, 0.24, 0.74, 0.1, 1, 0 },
			rush = { 0, 0, 0.32, 0.4, 0.46, 2.6, 0.8, 0.6, 1, 0 },
		},
		-- Veille : le regard glisse d'un côté puis de l'autre, une main s'avance
		{
			name = "Vigil",
			length = 5.2,
			lift = { 0, 0, 0.3, 0.04, 0.6, 0, 0.8, 0.04, 1, 0 },
			yaw = { 0, 0, 0.12, 0, 0.3, 0.2, 0.46, 0.2, 0.66, -0.2, 0.82, -0.2, 1, 0 },
			head = { 0, 0, 0.2, -0.1, 0.5, 0.05, 0.64, -0.1, 0.84, -0.04, 1, 0 },
			headYaw = { 0, 0, 0.18, 0.4, 0.42, 0.4, 0.6, -0.4, 0.82, -0.4, 1, 0 },
			arm = { 0, 0, 0.3, 0.3, 0.5, 0.05, 0.7, 0.3, 1, 0 },
			wing = { 0, 0, 0.3, 0.12, 0.5, -0.06, 0.7, 0.12, 1, 0 },
			swing = { 0, 0, 0.3, 0.3, 0.5, -0.3, 0.7, 0.3, 1, 0 },
		},
		-- Joint les mains devant son étoile, puis les ouvre : un tourbillon de sable monte à ses pieds
		{
			name = "Sandglass",
			length = 5,
			flash = 0.5,
			lift = { 0, 0, 0.36, 0.05, 0.52, 0.1, 0.72, 0.07, 1, 0 },
			pitch = { 0, 0, 0.36, -0.08, 0.52, 0.06, 1, 0 },
			head = { 0, 0, 0.36, -0.24, 0.52, 0.14, 0.72, 0.06, 1, 0 },
			arm = { 0, 0, 0.36, 0.9, 0.52, 0.65, 0.72, 0.45, 1, 0 },
			armOut = { 0, 0, 0.36, -0.25, 0.52, 0.45, 0.72, 0.35, 1, 0 },
			wing = { 0, 0, 0.36, -0.12, 0.52, 0.2, 0.72, 0.12, 1, 0 },
			tail = { 0, 0, 0.36, 0.14, 0.52, -0.14, 1, 0 },
			swing = { 0, 0, 0.36, -0.2, 0.52, 0.4, 0.68, -0.3, 0.84, 0.15, 1, 0 },
			rush = { 0, 0, 0.36, 0.8, 0.52, 3, 0.8, 0.8, 1, 0 },
		},
	} :: { Gesture },
	Sylvan = {
		-- Baisse la ramure, puis la relève et la secoue : une pluie de pétales, les lanternes se balancent
		{
			name = "Blossoming",
			length = 5,
			flash = 0.42,
			pitch = { 0, 0, 0.28, -0.05, 0.44, 0.05, 0.74, 0.03, 1, 0 },
			yaw = { 0, 0, 0.42, 0, 0.5, 0.05, 0.6, -0.05, 0.7, 0.03, 0.8, 0, 1, 0 },
			head = { 0, 0, 0.28, -0.32, 0.43, 0.2, 0.74, 0.12, 1, 0 },
			headYaw = { 0, 0, 0.42, 0, 0.5, 0.2, 0.6, -0.2, 0.7, 0.12, 0.8, 0, 1, 0 },
			swing = { 0, 0, 0.28, -0.3, 0.42, 0.5, 0.54, -0.45, 0.66, 0.35, 0.8, -0.2, 1, 0 },
			rush = { 0, 0, 0.32, 0.4, 0.46, 2.6, 0.8, 0.6, 1, 0 },
		},
		-- Aux aguets : la tête se tourne vers un bruit, puis vers l'autre
		{
			name = "Listen",
			length = 5.2,
			yaw = { 0, 0, 0.14, 0, 0.3, 0.06, 0.46, 0.06, 0.66, -0.06, 0.82, -0.06, 1, 0 },
			head = { 0, 0, 0.2, 0.12, 0.48, 0.04, 0.62, 0.12, 0.82, 0.06, 1, 0 },
			headYaw = { 0, 0, 0.16, 0.42, 0.42, 0.42, 0.58, -0.42, 0.82, -0.42, 1, 0 },
			swing = { 0, 0, 0.2, 0.25, 0.42, -0.1, 0.58, -0.3, 0.76, 0.15, 1, 0 },
		},
		-- Révérence : s'incline jusqu'au sol, un cercle de fleurs s'ouvre autour de lui
		{
			name = "Glade",
			length = 5,
			flash = 0.42,
			pitch = { 0, 0, 0.2, 0.03, 0.42, -0.08, 0.7, -0.07, 1, 0 },
			head = { 0, 0, 0.2, 0.1, 0.42, -0.42, 0.7, -0.36, 1, 0 },
			legs = { 0, 0, 0.42, 0.06, 0.7, 0.05, 1, 0 },
			swing = { 0, 0, 0.42, 0.35, 0.56, -0.25, 0.7, 0.15, 1, 0 },
			rush = { 0, 0, 0.36, 0.5, 0.5, 1.8, 0.85, 0.4, 1, 0 },
		},
	} :: { Gesture },
	Spore = {
		-- Se ramasse en aspirant l'air, puis son chapeau souffle une couronne de spores
		{
			name = "Exhale",
			length = 4.6,
			flash = 0.46,
			lift = { 0, 0, 0.36, -0.07, 0.48, 0.1, 0.7, 0.05, 1, 0 },
			pitch = { 0, 0, 0.36, -0.06, 0.48, 0.08, 0.75, 0.02, 1, 0 },
			head = { 0, 0, 0.36, 0.2, 0.47, -0.16, 0.6, 0.06, 0.75, -0.03, 1, 0 },
			arm = { 0, 0, 0.36, 0.2, 0.48, -0.1, 1, 0 },
			armOut = { 0, 0, 0.36, -0.12, 0.48, 0.34, 0.75, 0.16, 1, 0 },
			legs = { 0, 0, 0.36, 0.14, 0.48, -0.16, 0.75, -0.06, 1, 0 },
			rush = { 0, 0, 0.36, 0.3, 0.5, 2.4, 0.8, 0.8, 1, 0 },
		},
		-- Dérive comme une méduse, chapeau incliné vers la route puis de l'autre côté
		{
			name = "Drift",
			length = 5.2,
			lift = { 0, 0, 0.25, 0.06, 0.5, 0, 0.75, 0.06, 1, 0 },
			yaw = { 0, 0, 0.28, 0.24, 0.42, 0.24, 0.7, -0.24, 0.82, -0.24, 1, 0 },
			head = { 0, 0, 0.25, -0.1, 0.5, 0.06, 0.75, -0.1, 1, 0 },
			headYaw = { 0, 0, 0.2, 0.3, 0.42, 0.3, 0.62, -0.3, 0.82, -0.3, 1, 0 },
			arm = { 0, 0, 0.25, 0.24, 0.5, -0.12, 0.75, 0.24, 1, 0 },
			legs = { 0, 0, 0.25, 0.1, 0.5, -0.08, 0.75, 0.1, 1, 0 },
		},
		-- Plante ses tentacules : des champignons poussent en rond à ses pieds
		{
			name = "Rooting",
			length = 5,
			flash = 0.34,
			lift = { 0, 0, 0.2, 0.06, 0.34, -0.07, 0.7, -0.05, 0.86, 0.04, 1, 0 },
			pitch = { 0, 0, 0.2, 0.06, 0.34, -0.12, 0.7, -0.08, 1, 0 },
			head = { 0, 0, 0.2, 0.14, 0.34, -0.18, 0.7, -0.08, 0.86, 0.12, 1, 0 },
			arm = { 0, 0, 0.2, 0.5, 0.34, 0.12, 0.7, 0.16, 1, 0 },
			armOut = { 0, 0, 0.2, 0.1, 0.34, 0.3, 0.7, 0.26, 1, 0 },
			legs = { 0, 0, 0.2, 0.12, 0.34, -0.18, 0.7, -0.14, 1, 0 },
			rush = { 0, 0, 0.3, 0.4, 0.4, 1.8, 0.8, 0.5, 1, 0 },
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
-- Part du mouvement du corps gardée par un monstre posé sur ses pattes : au-delà, ses sabots quitteraient le sol
local CALM: { [string]: number } = { Sylvan = 0.25 }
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
	local calm = CALM[idle] or 1
	return offset(
		calm * 0.016 * math.sin(0.6 * t),
		calm * 0.04 * math.sin(BREATH * t) + lift,
		calm * 0.012 * math.sin(0.83 * t + 1),
		calm * 0.035 * math.sin(BREATH * t - 0.9) + pitch,
		calm * 0.06 * math.sin(0.37 * t) + yaw,
		calm * 0.035 * math.sin(0.6 * t + 0.5),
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
	elseif group == "Neck" then -- long cou : ouvre le mouvement, la tête le finit
		local pitch = 0.05 * math.sin(BREATH * t - 0.6) + 0.45 * add(g.head)
		return offset(0, 0, 0, pitch, 0.5 * add(g.headYaw), 0.05 * math.sin(0.55 * t), weight)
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
	elseif string.sub(group, 1, 4) == "Lamp" then
		-- lanterne au bout de sa chaîne : chacune à son rythme (LampAL, LampBR...)
		local late = side + (if string.sub(group, 5, 5) == "A" then 0 else 0.9)
		local pitch = 0.09 * math.sin(1.7 * t + late) + 0.4 * add(g.swing)
		return offset(0, 0, 0, pitch, 0, 0.1 * math.sin(1.4 * t + 1.3 * late) + 0.6 * add(g.swing), weight)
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
