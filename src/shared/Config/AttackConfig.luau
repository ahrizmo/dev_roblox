--!strict
-- AttackConfig : attaque de chaque monstre POSÉ au champ de bataille (module pur, testé). Cibles, dégâts et cadence restent
-- décidés par le serveur (BattleService, BattleLogic), qui lit ici le temps de vol (strikeTime) et la zone (areaOf).
-- Une attaque = un mouvement (Modules/AttackMotion) + une frappe + un impact (Effects/AttackFx). La combinaison des trois
-- est unique par monstre (test Lune). Couleurs : celles de la fuite du monstre (EscapeConfig), sauf `colors`.

export type Move =
	"Dash" -- fonce sur la cible, tête baissée
	| "Pounce" -- bondit sur la cible, pattes avant tendues
	| "Slam" -- saute très haut et l'écrase
	| "Roll" -- roule en boule jusqu'à elle
	| "Spin" -- toupie
	| "Dive" -- s'envole puis plonge
	| "Burrow" -- s'enfonce dans le sol et ressort sous elle
	| "Blink" -- disparaît et frappe au contact
	| "Spit" -- sur place : arme la tête puis crache
	| "Cast" -- sur place : lévite et lance un sort
	| "Stomp" -- sur place : se cabre et abat les pattes avant
	| "Whip" -- sur place : tour complet, coup de queue
	| "Flap" -- sur place : grand battement d'ailes
	| "Throw" -- sur place : lance avec les bras
	| "Roar" -- sur place : rugissement des très grands monstres

export type Strike =
	"Orb" -- boule qui file droit
	| "Volley" -- salve de projectiles en éventail
	| "Lob" -- projectile en cloche
	| "Beam" -- rayon continu
	| "Wave" -- éruption qui court au sol jusqu'à la cible
	| "Bolt" -- éclair qui tombe du ciel
	| "Blade" -- croissant tournoyant
	| "Rain" -- pluie de projectiles sur la cible
	| "Vortex" -- tornade autour de la cible
	| "Rift" -- anneau qui s'ouvre et crache des éclats
	| "Claw" -- trois griffures
	| "Bite" -- mâchoires qui se referment
	| "Slash" -- grand coup de lame
	| "Crush" -- choc qui aplatit : débris au ras du sol
	| "Gore" -- pointes projetées vers l'avant
	| "Quill" -- piquants dans toutes les directions
	| "Whirl" -- lames qui tournent autour du monstre

export type Impact =
	"Burst" -- éclats dans toutes les directions
	| "Shock" -- anneau au sol
	| "Spikes" -- pointes qui sortent du sol
	| "Nova" -- sphère qui gonfle
	| "Pillar" -- colonne de lumière
	| "Petals" -- morceaux légers qui montent en flottant
	| "Splash" -- gerbe qui retombe
	| "Shatter" -- éclats tranchants
	| "Smoke" -- bouffées qui gonflent

export type Shape = "Block" | "Ball" | "Wedge"

export type AttackDef = {
	move: Move,
	strike: Strike,
	impact: Impact,
	shape: Shape, -- forme des morceaux
	colors: { string }?, -- hexadécimal ; nil = couleurs d'EscapeConfig
}

local function attack(move: Move, strike: Strike, impact: Impact, shape: Shape, colors: { string }?): AttackDef
	return { move = move, strike = strike, impact = impact, shape = shape, colors = colors }
end

local ATTACKS: { [string]: AttackDef } = {
	-- Forêt enchantée
	Falotin = attack("Spit", "Lob", "Petals", "Ball"), -- bombe de spores
	BrambleBunny = attack("Burrow", "Quill", "Spikes", "Wedge", { "6ab84a", "f07ab0", "6a4a30" }), -- ronces du terrier
	SporeFox = attack("Pounce", "Claw", "Petals", "Block"),
	SaplingTurtle = attack("Spin", "Whirl", "Splash", "Wedge"),
	RuneOwl = attack("Flap", "Volley", "Nova", "Block"), -- plumes runiques
	SylvaStag = attack("Stomp", "Rain", "Petals", "Block"), -- pluie de pétales
	BrierBoar = attack("Dash", "Gore", "Spikes", "Wedge", { "7ae05a", "6a4a30", "ff5a1e" }),
	ElderwoodStag = attack("Stomp", "Wave", "Spikes", "Block", { "c8ff6a", "ffd24a", "f8b4d2" }), -- racines
	Grimopaille = attack("Cast", "Vortex", "Burst", "Wedge", { "1e1a22", "b040ff", "c8a860" }), -- nuée de corbeaux
	PrimordialWyrm = attack("Roar", "Beam", "Spikes", "Block", { "9aff6a", "60ffc0", "6ab84a" }), -- souffle de sève
	-- Désert mystérieux
	DuneScarab = attack("Roll", "Crush", "Splash", "Ball"),
	SandPuff = attack("Burrow", "Crush", "Splash", "Ball"),
	CactusPug = attack("Spit", "Volley", "Shatter", "Wedge"), -- salve d'épines
	SunScarab = attack("Cast", "Orb", "Pillar", "Ball"), -- petit soleil
	DuneSphinx = attack("Flap", "Beam", "Nova", "Block"),
	MirageCobra = attack("Whip", "Rift", "Burst", "Wedge"),
	SarcophagusCobra = attack("Dash", "Bite", "Smoke", "Wedge"),
	SandstormScorpion = attack("Whip", "Vortex", "Splash", "Block"), -- tornade de sable
	EclipseJackal = attack("Blink", "Slash", "Nova", "Block"),
	PyramidWyrm = attack("Burrow", "Bite", "Pillar", "Wedge", { "ffc23a", "e0b676", "35e6bc" }),
	-- Montagnes glacées
	SnowSeal = attack("Dash", "Whirl", "Splash", "Ball"), -- glissade sur le ventre
	FrostPangolin = attack("Roll", "Whirl", "Shatter", "Wedge"),
	GlacierRam = attack("Dash", "Crush", "Shatter", "Wedge"),
	FrostYeti = attack("Throw", "Lob", "Shatter", "Ball"), -- rocher de neige
	StalagmiteBear = attack("Stomp", "Wave", "Shatter", "Wedge"), -- stalagmites
	SnowballPenguin = attack("Throw", "Orb", "Splash", "Ball"),
	FrostFox = attack("Pounce", "Slash", "Shatter", "Wedge"),
	GlacierMammoth = attack("Slam", "Crush", "Spikes", "Wedge"),
	FrostCorsair = attack("Blink", "Slash", "Smoke", "Block"), -- coup de sabre fantôme
	AuroraPhoenix = attack("Flap", "Rain", "Pillar", "Block", { "5cf0a4", "a26cf0", "48f4f0" }),
	-- Volcan maudit
	EmberSalamander = attack("Spit", "Orb", "Burst", "Ball"),
	CinderPuff = attack("Roll", "Crush", "Smoke", "Ball"),
	MagmaToad = attack("Slam", "Crush", "Splash", "Ball"),
	ObsidianImp = attack("Throw", "Volley", "Burst", "Wedge", { "ff8a3a", "2a2430", "ff5a1e" }),
	BasaltCrab = attack("Dash", "Claw", "Shock", "Block"),
	BrimstoneHound = attack("Pounce", "Bite", "Smoke", "Wedge"),
	MagmaHound = attack("Spit", "Beam", "Smoke", "Ball"), -- souffle de feu
	CraterGolem = attack("Slam", "Crush", "Shock", "Block"),
	MeteorHydra = attack("Roar", "Rain", "Shock", "Ball"), -- pluie de météores
	FrostfireLich = attack("Cast", "Vortex", "Pillar", "Ball"), -- givre et feu mêlés
	-- Îles célestes
	CloudLamb = attack("Stomp", "Bolt", "Petals", "Ball", { "ffffff", "ffe48a", "ffd8ec" }),
	NimbusChirp = attack("Flap", "Orb", "Petals", "Ball"), -- bouffée de vent
	SunbeamDove = attack("Dive", "Crush", "Pillar", "Block"),
	GaleGryph = attack("Dive", "Claw", "Burst", "Block"),
	AetherOwl = attack("Cast", "Lob", "Nova", "Ball"), -- lanterne lancée
	SkyWyrm = attack("Whip", "Wave", "Petals", "Ball"), -- vague de nuages
	TempestPegasus = attack("Stomp", "Bolt", "Shock", "Block"),
	MarbleLion = attack("Pounce", "Claw", "Shock", "Block"),
	ConstellationSeraph = attack("Cast", "Volley", "Pillar", "Block"), -- étoiles filantes
	GalaxyDragon = attack("Roar", "Vortex", "Nova", "Ball"), -- galaxie en spirale
	-- Dimension mystérieuse
	EchoJelly = attack("Cast", "Bolt", "Nova", "Ball"),
	VoidLarva = attack("Spit", "Orb", "Splash", "Ball"),
	WarpAxolotl = attack("Burrow", "Whirl", "Burst", "Ball"),
	ShardChameleon = attack("Blink", "Quill", "Shatter", "Wedge"),
	HourglassStag = attack("Stomp", "Rift", "Shock", "Block"),
	VoidSentinel = attack("Dash", "Crush", "Shock", "Block", { "e07cff", "2a2438", "7440bc" }), -- coups de poing
	RiftMantis = attack("Throw", "Blade", "Shatter", "Wedge"), -- faux lancée
	CipherLeviathan = attack("Whip", "Beam", "Shatter", "Block"),
	VoidSovereign = attack("Cast", "Rift", "Nova", "Ball"),
	ParadoxWyrm = attack("Roar", "Blade", "Nova", "Block", { "d8a848", "ec78f4", "7440bc" }), -- aiguilles d'horloge
	-- Monstres payants : attaque de secours (leurs vraies attaques sont dans COMBOS).
	AstralNexus = attack("Throw", "Blade", "Nova", "Block", { "ffc24a", "ff5ab0", "ff7a2a" }),
	SporeSovereign = attack("Spit", "Rift", "Petals", "Ball", { "9cf028", "5a30c8", "5ff0c0" }),
	KintsuRevenant = attack("Pounce", "Blade", "Shatter", "Block", { "ffb03a", "c01a22", "f4ebe0" }),
	AegisCore = attack("Throw", "Beam", "Shatter", "Block", { "18b8f0", "ff9430", "d8dbe4" }),
	MirageSeraph = attack("Cast", "Blade", "Petals", "Wedge", { "2fc4cc", "e0a030", "f4e4c8" }),
	GlacierWyrm = attack("Whip", "Wave", "Shatter", "Wedge", { "8fe6fb", "1456c4", "6a4cc8" }),
	SylvanSovereign = attack("Stomp", "Vortex", "Petals", "Block", { "4fe0ae", "f28d98", "e0a030" }),
	-- Calendrier de connexion (Chrono-Kraken) : attaque de secours, dont vient sa zone
	DailyChampion = attack("Slam", "Vortex", "Nova", "Block", { "f0b848", "35e0ea", "1f7a6e" }),
}

-- Attaques longues : plusieurs par monstre, tirées au hasard, chacune jouée sur `beats` coups d'affilée (AttackCombo).
-- La cadence et les dégâts ne changent pas : seul l'instant des dégâts dans chaque coup est écrit ici.
export type ComboDef = {
	id: string, -- effets : Effects/NexusAttackFx, KrakenAttackFx, SporeAttackFx, KintsuAttackFx, GlacierAttackFx, MirageAttackFx,
	-- SylvanAttackFx
	move: string, -- mouvement du corps (AttackMotion), étalé sur toute l'attaque
	beats: number,
	impact: { number }, -- par coup : part de la cadence écoulée quand les dégâts tombent
}

local COMBOS: { [string]: { ComboDef } } = {
	AstralNexus = {
		{ id = "Cannon", move = "NexusCannon", beats = 2, impact = { 0.55, 0.62 } }, -- orbe de cristal à travers les anneaux
		{ id = "Helix", move = "NexusHelix", beats = 3, impact = { 0.55, 0.35, 0.4 } }, -- rayon en double hélice
		{ id = "Judgment", move = "NexusJudgment", beats = 3, impact = { 0.5, 0.45, 0.5 } }, -- colonne du ciel, puis dôme
		{ id = "Rings", move = "NexusRings", beats = 3, impact = { 0.6, 0.6, 0.62 } }, -- anneaux de feu lancés
		{ id = "Meteor", move = "NexusMeteor", beats = 2, impact = { 0.6, 0.65 } }, -- météore d'obsidienne
	},
	GlacierWyrm = {
		{ id = "FrostTornado", move = "GlacierTornado", beats = 3, impact = { 0.6, 0.55, 0.55 } }, -- souffle qui se dresse en tornade
		{ id = "AuroraBraid", move = "GlacierBraid", beats = 3, impact = { 0.6, 0.55, 0.5 } }, -- ronces d'obsidienne et d'aurore
		{ id = "GlacierTomb", move = "GlacierTomb", beats = 3, impact = { 0.6, 0.6, 0.5 } }, -- dôme alvéolé, puis pic géant
		{ id = "CrescentStorm", move = "GlacierCrescent", beats = 4, impact = { 0.55, 0.55, 0.6, 0.6 } }, -- croissants de glace
		{ id = "FrozenStar", move = "GlacierStar", beats = 3, impact = { 0.6, 0.65, 0.5 } }, -- couronne, cubes, flocon géant
	},
	KintsuRevenant = {
		{ id = "InkStroke", move = "KintsuInk", beats = 3, impact = { 0.55, 0.6, 0.55 } }, -- pinceau géant, spirale d'encre
		{ id = "SpiritSeal", move = "KintsuSeal", beats = 3, impact = { 0.6, 0.5, 0.5 } }, -- talisman, sceau, dôme d'encre
		{ id = "Procession", move = "KintsuLantern", beats = 4, impact = { 0.65, 0.5, 0.5, 0.6 } }, -- lanternes qui tombent
		{ id = "Kintsugi", move = "KintsuShell", beats = 3, impact = { 0.65, 0.5, 0.45 } }, -- cible prise dans la porcelaine
		{ id = "NineTails", move = "KintsuTails", beats = 3, impact = { 0.5, 0.5, 0.6 } }, -- queues d'encre sorties du sol
	},
	AegisCore = {
		{ id = "CubeSalvo", move = "AegisSalvo", beats = 3, impact = { 0.6, 0.5, 0.55 } }, -- cubes tirés à travers trois anneaux
		{ id = "DiscForge", move = "AegisForge", beats = 4, impact = { 0.6, 0.5, 0.5, 0.6 } }, -- lanceur annulaire et disques
		{ id = "SiegeCannon", move = "AegisSiege", beats = 3, impact = { 0.65, 0.55, 0.55 } }, -- canon assemblé, missiles, bouclier
		{ id = "OrbitalStrike", move = "AegisOrbital", beats = 3, impact = { 0.6, 0.5, 0.6 } }, -- mire, dôme, détonation
		{ id = "CoreOverload", move = "AegisOverload", beats = 3, impact = { 0.55, 0.4, 0.5 } }, -- rayon du réacteur ouvert
	},
	SporeSovereign = {
		{ id = "Braid", move = "SporeBraid", beats = 3, impact = { 0.55, 0.55, 0.45 } }, -- tresse de racines qui éclate
		{ id = "FairyRing", move = "SporeRing", beats = 3, impact = { 0.6, 0.55, 0.5 } }, -- rond de sorcière, nuage-champignon
		{ id = "SporeBomb", move = "SporeBomb", beats = 2, impact = { 0.6, 0.6 } }, -- spore géante lancée, bombes semées
		{ id = "Swarm", move = "SporeSwarm", beats = 4, impact = { 0.6, 0.5, 0.5, 0.6 } }, -- champignons volants
		{ id = "Bloom", move = "SporeBloom", beats = 3, impact = { 0.6, 0.55, 0.5 } }, -- bourgeon de racines, champignon géant
	},
	MirageSeraph = {
		{ id = "SandSpiral", move = "MirageSpiral", beats = 3, impact = { 0.55, 0.6, 0.6 } }, -- spirale de sable, prismes, tornade
		{ id = "PrismGate", move = "MirageGate", beats = 3, impact = { 0.6, 0.5, 0.5 } }, -- roue d'or, tresse de cristal
		{ id = "CrystalDome", move = "MirageDome", beats = 3, impact = { 0.6, 0.55, 0.5 } }, -- cristaux, dôme, fleur géante
		{ id = "HaloBlades", move = "MirageHalo", beats = 4, impact = { 0.55, 0.5, 0.5, 0.6 } }, -- auréoles et lames
		{ id = "Monoliths", move = "MirageStone", beats = 3, impact = { 0.65, 0.55, 0.6 } }, -- blocs de pierre, cube géant
	},
	SylvanSovereign = {
		{ id = "WildBraid", move = "SylvanBraid", beats = 3, impact = { 0.6, 0.55, 0.5 } }, -- tresse de racines fleurie
		{ id = "PetalGalaxy", move = "SylvanGalaxy", beats = 3, impact = { 0.6, 0.6, 0.55 } }, -- galaxie de pétales qui s'effondre
		{ id = "LanternSwing", move = "SylvanLantern", beats = 4, impact = { 0.6, 0.55, 0.55, 0.65 } }, -- lanternes en balancier
		{ id = "FlowerCrowns", move = "SylvanCrown", beats = 3, impact = { 0.6, 0.6, 0.55 } }, -- couronnes lancées, fleur géante
		{ id = "SacredTree", move = "SylvanTree", beats = 3, impact = { 0.6, 0.55, 0.5 } }, -- pousse, dôme, cerisier géant
	},
	DailyChampion = {
		{ id = "TimeStop", move = "KrakenStop", beats = 2, impact = { 0.5, 0.62 } }, -- cible figée dans une bulle, qui éclate
		{ id = "Gates", move = "KrakenGates", beats = 3, impact = { 0.5, 0.5, 0.55 } }, -- trois cadrans-portails
		{ id = "Midnight", move = "KrakenMidnight", beats = 3, impact = { 0.55, 0.45, 0.55 } }, -- les douze coups de minuit
		{ id = "Pendulum", move = "KrakenPendulum", beats = 4, impact = { 0.5, 0.5, 0.5, 0.5 } }, -- balancier géant
		{ id = "Tentacles", move = "KrakenTentacles", beats = 3, impact = { 0.55, 0.55, 0.62 } }, -- tentacules sortis du sol
	},
}

local AttackConfig = {}

AttackConfig.ATTACKS = ATTACKS
AttackConfig.COMBOS = COMBOS

-- Durée : une attaque doit être finie avant la suivante (la cadence vient de BattleLogic.defenderStats)
AttackConfig.COOLDOWN_SHARE = 0.86
AttackConfig.MAX_DURATION = 0.85 -- s
-- Taille des effets selon la rareté
AttackConfig.POWER = table.freeze({
	Common = 0.8,
	Uncommon = 0.9,
	Rare = 1,
	Epic = 1.15,
	Legendary = 1.3,
	Mythic = 1.5,
	Secret = 1.9,
	Transcendent = 1.9,
} :: { [string]: number })

-- Temps (s) entre le départ de la frappe et l'impact. FLIGHT : projectile, selon la distance, plus un supplément.
local FLIGHT: { [string]: number } = { Orb = 0, Volley = 0.04, Lob = 0.12, Wave = 0, Blade = 0 }
local FIXED: { [string]: number } = {
	Beam = 0.08,
	Bolt = 0.1,
	Rain = 0.26,
	Vortex = 0.16,
	Rift = 0.2,
	Claw = 0.05,
	Bite = 0.1,
	Slash = 0.05,
	Crush = 0,
	Gore = 0.03,
	Quill = 0,
	Whirl = 0.08,
}
local FLIGHT_SPEED = 130 -- studs / s
local FLIGHT_MIN, FLIGHT_MAX = 0.1, 0.34 -- s

function AttackConfig.strikeTime(strike: string, distance: number): number
	local extra = FLIGHT[strike]
	if extra then
		return math.clamp(distance / FLIGHT_SPEED, FLIGHT_MIN, FLIGHT_MAX) + extra
	end
	return FIXED[strike]
end

-- Dégâts de zone : rayon (studs) autour du point d'impact, selon la frappe, sinon le mouvement (absent = cible seule).
-- La cible reçoit le coup entier, les autres ennemis de la zone AREA_SHARE de ce coup.
AttackConfig.AREA_SHARE = 0.5
AttackConfig.AREA_STRIKES = table.freeze({
	Quill = 5,
	Whirl = 5,
	Lob = 6,
	Rift = 6,
	Wave = 7,
	Vortex = 7,
	Rain = 8,
} :: { [string]: number })
AttackConfig.AREA_MOVES = table.freeze({ Slam = 7 } :: { [string]: number })
-- Zone propre à un monstre, sur chacun de ses coups (attaques longues comprises)
AttackConfig.AREA_MONSTERS = table.freeze({
	AstralNexus = 8,
	SporeSovereign = 8,
	KintsuRevenant = 8,
	GlacierWyrm = 8,
	AegisCore = 8,
	MirageSeraph = 8,
	SylvanSovereign = 8,
} :: { [string]: number })

function AttackConfig.areaOf(monsterId: string): number
	local def = ATTACKS[monsterId]
	if def == nil then
		return 0
	end
	return AttackConfig.AREA_MONSTERS[monsterId]
		or math.max(AttackConfig.AREA_STRIKES[def.strike] or 0, AttackConfig.AREA_MOVES[def.move] or 0)
end

function AttackConfig.get(monsterId: string): AttackDef?
	return ATTACKS[monsterId]
end

function AttackConfig.duration(cooldown: number): number
	return math.min(AttackConfig.MAX_DURATION, cooldown * AttackConfig.COOLDOWN_SHARE)
end

return table.freeze(AttackConfig)
