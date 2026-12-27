--!strict
-- CaptureSceneConfig : scène de capture manga (affichage seulement, voir CaptureSceneController). Module pur.

local CaptureSceneConfig = {}

-- Monstres qui ont droit à la scène (tous ceux du jeu aujourd'hui). Une forme non prévue par les clips (voir
-- CaptureMotion.rig) garde l'affichage habituel : un nouveau monstre a besoin de ses clips.
CaptureSceneConfig.MONSTERS = table.freeze({
	SporeFox = true,
	BrambleBunny = true,
	SaplingTurtle = true,
	BrierBoar = true,
	SylvaStag = true,
	ElderwoodStag = true,
	CactusPug = true,
	EclipseJackal = true,
	RuneOwl = true, -- volant
	PrimordialWyrm = true, -- Secret : clips à lui
	PyramidWyrm = true, -- Secret : clips à lui
	-- Formes particulières : clips à chacun
	Falotin = true,
	SandPuff = true,
	Grimopaille = true,
	DuneScarab = true,
	SunScarab = true,
	SandstormScorpion = true,
	MirageCobra = true,
	SarcophagusCobra = true,
	DuneSphinx = true,
	-- Montagnes glacées
	FrostFox = true, -- quadrupède
	GlacierMammoth = true, -- quadrupède
	SnowballPenguin = true,
	FrostCorsair = true,
	AuroraPhoenix = true, -- Secret : clips à lui
	FrostPangolin = true, -- quadrupède
	GlacierRam = true, -- quadrupède
	StalagmiteBear = true, -- quadrupède
	SnowSeal = true,
	FrostYeti = true,
	-- Volcan maudit
	EmberSalamander = true, -- quadrupède
	MagmaToad = true, -- quadrupède
	BrimstoneHound = true, -- quadrupède
	MagmaHound = true, -- quadrupède
	MeteorHydra = true, -- quadrupède
	ObsidianImp = true,
	CinderPuff = true,
	CraterGolem = true,
	BasaltCrab = true,
	FrostfireLich = true, -- Secret : clips à lui
	-- Îles célestes
	CloudLamb = true, -- quadrupède
	SunbeamDove = true, -- volant
	TempestPegasus = true, -- quadrupède
	MarbleLion = true, -- quadrupède
	ConstellationSeraph = true, -- volant
	GalaxyDragon = true, -- Secret : clips à lui
	NimbusChirp = true, -- volant
	AetherOwl = true, -- volant
	GaleGryph = true, -- quadrupède
	SkyWyrm = true, -- quadrupède
	-- Dimension mystérieuse
	WarpAxolotl = true, -- quadrupède
	HourglassStag = true, -- quadrupède
	EchoJelly = true,
	ShardChameleon = true, -- quadrupède
	VoidLarva = true,
	VoidSentinel = true,
	RiftMantis = true,
	CipherLeviathan = true,
	VoidSovereign = true,
	ParadoxWyrm = true, -- Secret : clips à lui
}) :: { [string]: boolean }

-- Monstres Secret : mise en scène à part (CaptureEpic, effets géants de CaptureFx). Le noir de leur rareté ne ferait pas une
-- énergie lisible : chacun a ses couleurs (hexadécimal). radius et attach (studs) : cercle des chaînes au sol, hauteur où elles s'accrochent
-- au-dessus du torse.
export type SecretDef = { glow: string, edge: string, debris: { string }, radius: number, attach: number }
CaptureSceneConfig.SECRETS = table.freeze({
	PrimordialWyrm = {
		glow = "60ffc0",
		edge = "1f9d6a",
		debris = { "6a4a30", "4f8f3a", "6ab84a" },
		radius = 14,
		attach = 9,
	},
	PyramidWyrm = {
		glow = "ffd45a",
		edge = "e8b838",
		debris = { "e0b676", "c8a06c", "8a6a4a" },
		radius = 11,
		attach = 6,
	},
	FrostfireLich = {
		glow = "5ac8ff",
		edge = "ff5a3a",
		debris = { "3a4a7a", "c8d4e8", "ff7a3a" },
		radius = 15,
		attach = 8.75,
	},
	AuroraPhoenix = {
		glow = "5cf0a4",
		edge = "a26cf0",
		debris = { "c3dbe8", "46c486", "7b56c8" },
		radius = 12,
		attach = 7,
	},
	GalaxyDragon = {
		glow = "a070ff",
		edge = "5ad0ff",
		debris = { "241c50", "5a3a90", "ffd8f8" },
		radius = 13,
		attach = 7,
	},
	ParadoxWyrm = {
		glow = "ec78f4",
		edge = "ffc65a",
		debris = { "2a2438", "d8a848", "7440bc" },
		radius = 16,
		attach = 7.5,
	},
}) :: { [string]: SecretDef }
-- Un Secret garde si possible sa vraie place : écart toléré autour de la distance idéale (studs), puis en dernier recours
CaptureSceneConfig.SECRET_NEAR, CaptureSceneConfig.SECRET_FAR = 1, 10
CaptureSceneConfig.SECRET_LAST_NEAR, CaptureSceneConfig.SECRET_LAST_FAR = 6, 25

-- Ids des animations du joueur, publiées depuis assets/capture_anim/roblox/CapturePlayerAnimations.rbxmx
-- (23/12/2026, compte du porteur). Une seule manquante : pas de scène du tout. Clips retouchés = republier et changer l'id.
CaptureSceneConfig.ANIMATIONS = table.freeze({
	Player_Launch = "rbxassetid://81313751901788",
	Player_Pull_1 = "rbxassetid://122116758774958",
	Player_Pull_2 = "rbxassetid://78434267216077",
	Player_Pull_3 = "rbxassetid://139576420409100",
	Player_OffBalance = "rbxassetid://125213922545035",
	Player_Hold = "rbxassetid://113504758262935",
	Player_PowerPull = "rbxassetid://120552401105993",
	Player_Finish = "rbxassetid://114973808184621",
}) :: { [string]: string }

-- Le vrai tir a déjà touché quand la capture commence : le lancer reprend juste avant l'impact (secondes).
CaptureSceneConfig.LAUNCH_START = 0.7

-- Force de tirage selon la jauge : plus elle est pleine, plus le monstre fatigue.
CaptureSceneConfig.PULLS = table.freeze({
	{ clip = "Pull_3", upTo = 0.3 },
	{ clip = "Pull_2", upTo = 0.6 },
	{ clip = "Pull_1", upTo = 0.85 },
	{ clip = "Exhausted", upTo = math.huge },
})
CaptureSceneConfig.GAUGE_MARGIN = 0.04 -- dépassement demandé avant de changer de tirage (évite les allers-retours)
CaptureSceneConfig.MIN_PULL_TIME = 0.6 -- durée minimale d'un tirage (secondes)

CaptureSceneConfig.CAMERA_IN = 0.35 -- durée d'arrivée de la caméra (secondes)
CaptureSceneConfig.CAMERA_OUT = 0.3
-- Au-delà de cette hauteur de monstre (studs), la caméra recule de CAMERA_TALL_BACK studs par stud de plus
CaptureSceneConfig.CAMERA_TALL_FROM = 9
CaptureSceneConfig.CAMERA_TALL_BACK = 3.5
CaptureSceneConfig.CAMERA_MAX_BACK = 9

return table.freeze(CaptureSceneConfig)
