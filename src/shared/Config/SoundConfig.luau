--!strict
-- Effets sonores (ReplicatedStorage.Shared.Config.SoundConfig).
-- Deux origines : Creator Store de Roblox, gratuits et sous licence (comptes officiels Roblox, ProSoundEffects et
-- APMOfficial seulement : les autres comptes republient parfois des sons d'autres jeux), titre en commentaire ; et
-- fichiers du porteur du projet dans assets/sounds/ (champ "file"), publiés sur son compte Roblox.
-- Id vide = son muet. Un volume au-dessus de 1 compense un enregistrement faible (niveau mesuré dans Studio).

export type SoundName =
	"GrappleLaunch"
	| "GrappleHit"
	| "CaptureClick"
	| "QtePrompt"
	| "QteSuccess"
	| "QteFail"
	| "QtePerfect"
	| "QteFinal"
	| "CoinGain"
	| "Upgrade"
	| "GachaRoll"
	| "GachaReveal"
	| "UiClick"
	| "CaptureSuccess"
	| "CaptureEscape"
	| "CaptureEscapeGrand"
	| "DragonRoar"
	| "TitanPurr"
	| "MonsterSlam"
	| "MonsterCast"
	| "GeyserRumble"
	| "BossAnnounce"
	| "WaveStart"
	| "MonsterPlace"
	| "BaseUpgrade"
	| "BaseDamage"
	| "BaseDestroyed"
	| "SlimeDeath"
	| "AttackImpact"
	| "Laser"
	| "LaserLong"
	| "NexusCharge"
	| "NexusCannon"
	| "NexusBlast"
	| "NexusCrystal"
	| "NexusBeam"
	| "NexusStrike"
	| "NexusDome"
	| "NexusRing"
	| "NexusMeteor"
	| "KrakenWind"
	| "KrakenTick"
	| "KrakenBell"
	| "KrakenGate"
	| "KrakenBeam"
	| "KrakenShatter"
	| "KrakenBlast"
	| "KrakenDome"
	| "KrakenSwing"
	| "KrakenBurst"
	| "KrakenSlam"
	| "EnemyDeath"
	| "GoblinDeath"
	| "FrozenDeath"
	| "BossDeath"
	| "Explosion"
	| "ShieldBreak"
	| "IceBreak"
	| "WaveCleared"
	| "GrappleMiss"
	| "MonsterTeleport"
	| "MonsterLeap"
	| "MonsterBurrow"
	| "RareSpawn"
	| "MushroomBounce"
	| "TileCrumble"
	| "GeyserErupt"
	| "LavaBurn"
	| "WindGust"
	| "Checkpoint"
	| "ParkourDone"
	| "PortalTravel"
	| "Purchase"
	| "Unlock"
	| "Denied"
	| "QuestDone"
	| "MountUp"
	| "MountDown"
	| "CaptureStruggle"
	| "Discovery"
	| "Defeat"
	| "PetCallSprig"
	| "PetCallDroplet"
	| "PetCallAmbermoon"
	| "PetCallCrystalou"
	| "PetCallNightwisp"
	| "PetCallSunling"
	| "RopeEmber"
	| "RopeLagoon"
	| "RopeAurora"
	| "RopeAmethyst"
	| "RopeRoyalGold"
	| "RopeNebula"
	| "RopeBlossom"
	| "RopeSandstorm"
	| "RopeIcebound"
	| "RopeMagma"
	| "RopeThunder"
	| "RopeRift"
	| "RopeChaos"
	| "OpeningCharge"
	| "OpeningFizzle"
	| "OpeningSurge"
	| "OpeningImpact"
	| "OpeningCrack"
	| "OpeningLatch"
	| "OpeningCard"
	| "OpeningChimeSmall"
	| "OpeningChimeRare"
	| "OpeningChimeEpic"
	| "OpeningChimeLegendary"
	| "OpeningChimeMythic"
	| "OpeningChimeDivine"

export type SoundDef = {
	id: string, -- "rbxassetid://..." ou "" (muet)
	volume: number,
	file: string?, -- fichier source dans assets/sounds/ (nil = son du Creator Store)
	stop: number?, -- secondes : coupe la fin (enregistrement qui contient plusieurs prises)
	cooldown: number?, -- secondes minimum entre deux lectures (sons très répétés)
	pitch: number?, -- variation aléatoire de hauteur (0.08 = ±8 %)
	start: number?, -- secondes sautées au début (enregistrement qui commence par un silence)
}

local SOUNDS: { [SoundName]: SoundDef } = {
	-- Séquence d'ouverture (ChestOpening) : moments et carillons choisis dans OpeningConfig
	OpeningCharge = { id = "rbxassetid://9113731775", volume = 3.5, start = 0.6 }, -- Cave Presence Eerie Musical Hum 1
	OpeningFizzle = { id = "rbxassetid://9114237736", volume = 0.7, start = 1.5, stop = 2 }, -- Electric Arcing 7
	OpeningSurge = { id = "rbxassetid://9120985853", volume = 1.4, stop = 1.2 }, -- Zaps Sharp Attack 1
	OpeningImpact = { id = "rbxassetid://9113552058", volume = 1.8, start = 0.4 }, -- Boom Thump Rumble 2
	OpeningCrack = { id = "rbxassetid://9113959332", volume = 1.4, start = 0.15, pitch = 0.06 }, -- Crack Egg Crunchy 9
	OpeningLatch = { id = "rbxassetid://9117449635", volume = 2.5, stop = 0.4 }, -- Plastic Case 3
	OpeningCard = { id = "rbxassetid://9119690473", volume = 0.6, start = 2.2, cooldown = 0.05, pitch = 0.1 }, -- Swish 2
	OpeningChimeSmall = { id = "rbxassetid://9125557365", volume = 0.8 }, -- Finger Cymbal Single Hits
	OpeningChimeRare = { id = "rbxassetid://9125635426", volume = 1.2 }, -- Magical Exit Sparkling
	OpeningChimeEpic = { id = "rbxassetid://9119448154", volume = 4, start = 1.4 }, -- Sparkle Bell Tree Wind Chimes 2
	OpeningChimeLegendary = { id = "rbxassetid://1841887348", volume = 0.6 }, -- Things Are Looking Up (sting), APM
	OpeningChimeMythic = { id = "rbxassetid://1841485600", volume = 0.65 }, -- The Magician Sting b, APM
	OpeningChimeDivine = { id = "rbxassetid://1836860398", volume = 0.5 }, -- Winning Spirit, APM
	GrappleLaunch = { id = "rbxassetid://15675012262", volume = 1.6, pitch = 0.05 }, -- Roblox_UI_Whoosh_04
	GrappleHit = { id = "rbxassetid://9116711303", volume = 1 }, -- Metal Impacts Hard Clanking Hits 12
	CaptureClick = { id = "rbxassetid://9125822328", volume = 0.5, pitch = 0.06 }, -- Robot Ratchet Metal Movement
	QtePrompt = { id = "rbxassetid://9125540237", volume = 0.85 }, -- Electronic Tinkles
	QteSuccess = { id = "rbxassetid://9119834248", volume = 1.4, pitch = 0.06 }, -- Synth Sparkle Tone Burst 4
	QteFail = { id = "rbxassetid://15675075163", volume = 1.15 }, -- Roblox_UI_Delete
	QtePerfect = { id = "rbxassetid://9126073318", volume = 1.4 }, -- Synth Sparkle Bell Tone Ding
	QteFinal = { id = "rbxassetid://9117297453", volume = 0.75 }, -- Phasey Synth Power Up 2
	CoinGain = { id = "rbxassetid://9113849651", volume = 1.6, cooldown = 0.1 }, -- Coin Throws 3
	Upgrade = { id = "rbxassetid://9117886786", volume = 1.1 }, -- Power Up Sweeteners 17
	GachaRoll = { id = "rbxassetid://9119034605", volume = 1.3 }, -- Shaker Pod 6
	GachaReveal = { id = "rbxassetid://9125635426", volume = 1.1 }, -- Magical Exit Sparkling
	UiClick = { id = "rbxassetid://15675059323", volume = 0.9 }, -- Roblox_UI_Bright_Click
	CaptureSuccess = { id = "rbxassetid://1839997938", volume = 0.55, start = 0.25 }, -- Correct Answer 3, APM
	CaptureEscape = { id = "rbxassetid://9119198150", volume = 1.75 }, -- Slide Whistle 6
	CaptureEscapeGrand = { id = "rbxassetid://1837829657", volume = 0.45 }, -- HIT-Tonal Impact 05, APM (Légendaire et mieux)
	-- Attaques des monstres (MonsterAttackFx) : sons placés dans le monde, sur la tête ou le Root du monstre
	-- Monstres Secret pendant la capture ; le délai évite deux rugissements presque collés
	DragonRoar = { id = "rbxassetid://9120031442", volume = 1.9, start = 0.25, cooldown = 2.5, pitch = 0.06 }, -- Thunder With Lion Roar Searing Blast Growl 3
	-- Tortue géante du hub : un joueur monte sur sa tête (TitanEye)
	TitanPurr = { id = "rbxassetid://9125467833", volume = 1.2, pitch = 0.05 }, -- Creature Growls Lion Deep Guttural Rumbling
	MonsterSlam = { id = "rbxassetid://9118617342", volume = 0.6, pitch = 0.08 }, -- Rock Impact Large Hit 1
	MonsterCast = { id = "rbxassetid://9125640290", volume = 2, pitch = 0.08 }, -- Magic Poofs
	-- Parcours du volcan (ParkourHazards) : pendant les 0,9 s qui précèdent une éruption
	GeyserRumble = { id = "rbxassetid://9113552058", volume = 1.6 }, -- Boom Thump Rumble 2
	-- Champ de bataille : sons fournis par le porteur du projet (23/12/2026)
	BossAnnounce = { id = "rbxassetid://116896296164267", volume = 0.7, file = "boss_announce.mp3" },
	WaveStart = { id = "rbxassetid://129971218372047", volume = 0.5, file = "wave_start.mp3", start = 1.2 },
	MonsterPlace = { id = "rbxassetid://71372483502081", volume = 0.6, file = "monster_place.mp3" },
	BaseUpgrade = { id = "rbxassetid://71822981186372", volume = 0.7, file = "base_upgrade.mp3" },
	BaseDamage = { id = "rbxassetid://123740714179123", volume = 0.6, file = "base_damage.mp3", cooldown = 0.5 },
	BaseDestroyed = { id = "rbxassetid://111236147044829", volume = 0.9, file = "base_destroyed.mp3" },
	SlimeDeath = {
		id = "rbxassetid://86103285110319",
		volume = 0.45,
		file = "slime_death.mp3",
		cooldown = 0.12,
		pitch = 0.1,
	},
	AttackImpact = {
		id = "rbxassetid://85374711091871",
		volume = 0.35,
		file = "attack_impact.mp3",
		cooldown = 0.15,
		pitch = 0.1,
	},
	Laser = { id = "rbxassetid://135663849105089", volume = 0.35, file = "laser.mp3", cooldown = 0.3, pitch = 0.06 },
	LaserLong = { id = "rbxassetid://94346278072243", volume = 0.45, file = "laser_long.mp3", cooldown = 1.5 },
	-- Attaques d'Astral-Nexus (Creator Store, Pro Sound Effects). Volumes réglés d'après le niveau mesuré dans Studio
	NexusCharge = { id = "rbxassetid://9125805579", volume = 1.3, start = 0.16, cooldown = 0.3, pitch = 0.06 }, -- Rising Whoosh Hissing Build Up
	NexusCannon = { id = "rbxassetid://9116384485", volume = 0.5, start = 0.1, cooldown = 0.2, pitch = 0.08 }, -- Magic Burst 1
	NexusBlast = {
		id = "rbxassetid://9125403415",
		volume = 1.1,
		start = 0.04,
		stop = 1.8,
		cooldown = 0.3,
		pitch = 0.06,
	}, -- Boom Impact Deep Distant
	NexusCrystal = {
		id = "rbxassetid://9114615010",
		volume = 0.55,
		start = 0.27,
		stop = 1,
		cooldown = 0.12,
		pitch = 0.12,
	}, -- Glass Smashes 7
	NexusBeam = { id = "rbxassetid://9114340693", volume = 1, start = 0.6, stop = 2, cooldown = 1, pitch = 0.05 }, -- Energy Pass By Sci Fi Tonal Whooshes 1
	NexusStrike = { id = "rbxassetid://9126082854", volume = 1.2, start = 0.04, stop = 2.6, cooldown = 0.5 }, -- Synth Thunder Cracks
	NexusDome = { id = "rbxassetid://9126087850", volume = 1.2, cooldown = 0.3, pitch = 0.05 }, -- Synth Whomp Boomy Pulsing 1
	NexusRing = { id = "rbxassetid://9117406326", volume = 0.55, cooldown = 0.2, pitch = 0.12 }, -- Plasma Swish 5
	NexusMeteor = { id = "rbxassetid://9114428740", volume = 1, start = 0.9, stop = 2.4, cooldown = 0.5 }, -- Fireball Pass By 1
	-- Attaques du Chrono-Kraken (Creator Store, Pro Sound Effects)
	KrakenWind = { id = "rbxassetid://9118047781", volume = 0.6, cooldown = 0.3, pitch = 0.08 }, -- Ratchet Wrench Gear Winding 3
	KrakenTick = { id = "rbxassetid://9113816524", volume = 1, cooldown = 0.05, pitch = 0.1 }, -- Clock Mechanism 4
	KrakenBell = { id = "rbxassetid://9114630421", volume = 0.9, stop = 3.2, cooldown = 0.6, pitch = 0.04 }, -- Gong Hit Resonant Trail 2
	KrakenGate = { id = "rbxassetid://9116493803", volume = 1.1, start = 0.25, cooldown = 0.2, pitch = 0.06 }, -- Mechanical Sweeteners Gear Grinds 4
	KrakenBeam = { id = "rbxassetid://9114342132", volume = 1.2, start = 1.6, stop = 3, cooldown = 0.4, pitch = 0.08 }, -- Energy Pass By Sci Fi Tonal Whooshes 2
	KrakenShatter = {
		id = "rbxassetid://9114591515",
		volume = 0.3,
		start = 1.09,
		stop = 2,
		cooldown = 0.12,
		pitch = 0.12,
	}, -- Glass Breaks 2
	KrakenBlast = {
		id = "rbxassetid://9125403415",
		volume = 1.1,
		start = 0.04,
		stop = 1.8,
		cooldown = 0.3,
		pitch = 0.06,
	}, -- Boom Impact Deep Distant
	KrakenDome = { id = "rbxassetid://9126087850", volume = 1.2, cooldown = 0.3, pitch = 0.05 }, -- Synth Whomp Boomy Pulsing 1
	KrakenSwing = { id = "rbxassetid://9120740884", volume = 0.45, start = 0.05, cooldown = 0.2, pitch = 0.08 }, -- Whoosh Sweep Low End Thumping 18
	KrakenBurst = {
		id = "rbxassetid://9114221264",
		volume = 1.2,
		start = 0.17,
		stop = 1.8,
		cooldown = 0.3,
		pitch = 0.08,
	}, -- Earthquake Debris 2
	KrakenSlam = { id = "rbxassetid://9113470180", volume = 0.45, start = 0.12, cooldown = 0.15, pitch = 0.08 }, -- Body Fall Heavy 2
	-- Bruitages ajoutés le 24/12/2026 (Creator Store). Volumes réglés d'après le niveau mesuré dans Studio
	EnemyDeath = { id = "rbxassetid://9113537810", volume = 0.45, cooldown = 0.12, pitch = 0.1 }, -- Boink Wet Suction Pop 2
	GoblinDeath = { id = "rbxassetid://9114623727", volume = 0.6, cooldown = 0.12, pitch = 0.12 }, -- Goblin Croak 1
	FrozenDeath = { id = "rbxassetid://9114856304", volume = 0.6, start = 0.36, cooldown = 0.12, pitch = 0.1 }, -- Ice Block Drop To Concrete Shatter 3
	BossDeath = { id = "rbxassetid://9113988430", volume = 0.43 }, -- Creature Vocal Pterodactyl Death Shriek 1
	Explosion = { id = "rbxassetid://9119236749", volume = 1.2, cooldown = 0.15, pitch = 0.08 }, -- Small Explosion 1
	ShieldBreak = { id = "rbxassetid://9120801590", volume = 0.5, cooldown = 0.15, pitch = 0.06 }, -- Wood Break 1
	IceBreak = { id = "rbxassetid://9114856215", volume = 0.8, start = 0.32, cooldown = 0.15, pitch = 0.08 }, -- Ice Block Drop To Concrete Shatter 2
	WaveCleared = { id = "rbxassetid://9047103106", volume = 0.5 }, -- All It Takes Sting 2, APM
	GrappleMiss = { id = "rbxassetid://9120718279", volume = 0.3, start = 0.38, pitch = 0.06 }, -- Whoosh Fast Swish By 1
	MonsterTeleport = { id = "rbxassetid://9125648149", volume = 1.3, cooldown = 0.2, pitch = 0.06 }, -- Magic Zoom Up
	MonsterLeap = { id = "rbxassetid://9120696702", volume = 0.5, start = 0.65, cooldown = 0.3, pitch = 0.08 }, -- Whoosh By Airy Whomping 12
	MonsterBurrow = { id = "rbxassetid://9114083746", volume = 0.8, start = 0.28, cooldown = 0.3, pitch = 0.08 }, -- Dirt Throws From Shovel 12
	RareSpawn = { id = "rbxassetid://17208327798", volume = 1, cooldown = 8 }, -- Roblox GUI - Aura
	MushroomBounce = { id = "rbxassetid://12222124", volume = 0.8, start = 0.1, pitch = 0.08 }, -- Short spring sound
	TileCrumble = { id = "rbxassetid://9118770617", volume = 0.7, start = 0.3, cooldown = 0.2, pitch = 0.08 }, -- Sand Silt 2
	GeyserErupt = { id = "rbxassetid://9114446277", volume = 0.68, start = 0.22, cooldown = 0.2, pitch = 0.06 }, -- Fire Whoosh 6
	LavaBurn = { id = "rbxassetid://9119166424", volume = 0.6, start = 0.18 }, -- Sizzle Short And Explosive Sear 11
	WindGust = { id = "rbxassetid://9119705717", volume = 0.9, start = 0.3, cooldown = 0.5, pitch = 0.06 }, -- Swish Spin 3
	Checkpoint = { id = "rbxassetid://17208361335", volume = 0.6 }, -- Roblox GUI - Notification High
	ParkourDone = { id = "rbxassetid://9045129322", volume = 0.5 }, -- It's All A Big Joke - Tag2, APM
	PortalTravel = { id = "rbxassetid://9116394876", volume = 2.5 }, -- Magic Glows Soft Clusters Of Chiming Hits 2
	Purchase = { id = "rbxassetid://9113728756", volume = 1.1 }, -- Cash Register 5
	Unlock = { id = "rbxassetid://9117185722", volume = 0.6, start = 0.15 }, -- Padlock Open Lock Pick Up
	Denied = { id = "rbxassetid://17208353912", volume = 0.6, cooldown = 0.3 }, -- Roblox GUI - Negative
	QuestDone = { id = "rbxassetid://15675043410", volume = 0.8, cooldown = 0.3 }, -- Roblox_UI_Tonal_Stinger
	MountUp = { id = "rbxassetid://17208323435", volume = 1 }, -- Roblox GUI - Equip
	MountDown = { id = "rbxassetid://17208204604", volume = 1.2 }, -- Roblox GUI - Bubble
	CaptureStruggle = { id = "rbxassetid://9113985445", volume = 0.9, start = 0.3, pitch = 0.06 }, -- Creature Roar Deep Throaty Growls 2
	Discovery = { id = "rbxassetid://9119447936", volume = 2.5, start = 0.25 }, -- Sparkle Bell Tree Wind Chimes 1
	-- Un cri par familier (PetConfig.call)
	PetCallSprig = { id = "rbxassetid://9120222027", volume = 0.6, pitch = 0.1 }, -- Toy Squeak 1
	PetCallDroplet = { id = "rbxassetid://9112751536", volume = 1.4, pitch = 0.1 }, -- Bubble Bloop High Pitched Cute 1
	PetCallAmbermoon = { id = "rbxassetid://9117010372", volume = 1.2, pitch = 0.1 }, -- Mouse Vocal 3
	PetCallCrystalou = { id = "rbxassetid://9114619221", volume = 1.7, start = 0.1, stop = 1.4, pitch = 0.08 }, -- Glass Tinks 3
	PetCallNightwisp = { id = "rbxassetid://9117181540", volume = 0.9, start = 0.15, stop = 1.3, pitch = 0.05 }, -- Owl Hooting Reverberant Several 1
	PetCallSunling = { id = "rbxassetid://9116290233", volume = 0.3, start = 0.3, pitch = 0.08 }, -- Lion Cub Short Growls 10
	-- Cordes stylées : ajouté par-dessus GrappleLaunch au tir, volontairement plus discret que lui
	RopeEmber = { id = "rbxassetid://9119165650", volume = 0.7, start = 0.18, pitch = 0.06 }, -- Sizzle Short And Explosive Sear 4
	RopeLagoon = { id = "rbxassetid://9119293555", volume = 2.8, stop = 1.2, pitch = 0.06 }, -- Small Splash Shallow Water 1
	RopeAurora = { id = "rbxassetid://9120752412", volume = 6, start = 0.45, stop = 2.9, pitch = 0.04 }, -- Wind Chimes 6
	RopeAmethyst = { id = "rbxassetid://9114619050", volume = 2, start = 0.08, pitch = 0.06 }, -- Glass Tinks 2
	RopeRoyalGold = { id = "rbxassetid://9113849445", volume = 5.5, pitch = 0.05 }, -- Coins Or Keys Jingle 5
	RopeNebula = { id = "rbxassetid://9114340693", volume = 1.1, start = 0.35, stop = 2.2, pitch = 0.05 }, -- Energy Pass By Sci Fi 1
	RopeBlossom = { id = "rbxassetid://9114193441", volume = 4.5, start = 0.42, stop = 1.1, pitch = 0.08 }, -- Dry Brush Impacts 2
	RopeSandstorm = { id = "rbxassetid://9114374625", volume = 1.5, start = 0.18, pitch = 0.06 }, -- Fast Pass By Airy Whooshes Windy 18
	RopeIcebound = { id = "rbxassetid://9125610927", volume = 0.8, start = 0.18, pitch = 0.06 }, -- Ice Cubes Drop Falling To Floor
	RopeMagma = { id = "rbxassetid://9114446802", volume = 1.1, start = 0.1, pitch = 0.06 }, -- Fire Whoosh 13
	RopeThunder = { id = "rbxassetid://9114277402", volume = 0.8, start = 0.08, pitch = 0.06 }, -- Electric Zaps 6
	RopeRift = { id = "rbxassetid://9125998684", volume = 1.3, start = 0.08, stop = 0.75, pitch = 0.08 }, -- Static Bursts Of Interference
	RopeChaos = { id = "rbxassetid://9116384485", volume = 0.35, start = 0.1, pitch = 0.1 }, -- Magic Burst 1
	Defeat = { id = "rbxassetid://9045918379", volume = 1.6 }, -- Seconds Til Defeat (sting), APM
}

export type MusicDef = { id: string, volume: number }

-- Une musique par zone (compte APMOfficial). Clés : "Hub" (hub et bases), puis le dossier de chaque monde dans
-- Workspace.Map.Worlds (mêmes clés que SkyConfig.WORLDS). Id vide = silence.
-- Volumes réglés d'après le niveau mesuré de chaque enregistrement, pour s'entendre autant que celle du hub.
local THEMES: { [string]: MusicDef } = {
	Hub = { id = "rbxassetid://9039607235", volume = 0.8 }, -- Tiny Ripples In The River (harpe, choix du porteur)
	EnchantedForest = { id = "rbxassetid://1837211641", volume = 0.5 }, -- The Enchanted Forest
	AncientDesert = { id = "rbxassetid://1837186979", volume = 0.75 }, -- Sahara (Desert Theme Part 3)
	FrozenMountains = { id = "rbxassetid://1847611417", volume = 0.7 }, -- The Frozen Landscape
	CursedVolcano = { id = "rbxassetid://1836031777", volume = 0.7 }, -- Volcano
	SkyIslands = { id = "rbxassetid://1837176588", volume = 0.75 }, -- Above the Clouds
	ForgottenDimension = { id = "rbxassetid://9046853303", volume = 0.4 }, -- Otherworldly Visions
}

-- Musiques de combat (compte APMOfficial), en boucle sans silence. Clés : BattleLogic.musicFor.
-- Un peu plus présentes que celle du hub (niveau mesuré × volume).
local BATTLE: { [string]: MusicDef } = {
	Wave = { id = "rbxassetid://1843011412", volume = 0.45 }, -- War Drums Of The North (Loop)
	Boss = { id = "rbxassetid://1838617255", volume = 0.4 }, -- Final Destruction
}

-- Le volume est multiplié par celui des Options.
local MUSIC = table.freeze({
	THEMES = table.freeze(THEMES),
	BATTLE = table.freeze(BATTLE),
	battleDistance = 220, -- studs autour de sa base : plus loin, la musique de la zone revient
	captureVolume = 0.4, -- part du volume gardée pendant une capture
	captureFade = 0.6, -- secondes pour baisser au début d'une capture
	pause = 25, -- secondes de silence entre deux passages
	fade = 2.5, -- secondes de fondu d'une zone à l'autre
})

-- Ambiance d'un monde (AmbiencePlayer), sous la musique et réglée par le volume des effets : un fond en boucle et / ou
-- des bruits isolés (oiseaux, bulles, rafales) placés au hasard autour du joueur. Clés : dossiers des mondes.
-- Volumes d'après le niveau mesuré dans Studio : le fond reste environ trois fois plus bas que la musique.
export type AmbienceCall = { id: string, volume: number, start: number? }
export type AmbienceDef = {
	loop: MusicDef?,
	calls: { AmbienceCall }?,
	interval: { min: number, max: number }?, -- secondes entre deux bruits isolés
}

local AMBIENCES: { [string]: AmbienceDef } = {
	EnchantedForest = {
		calls = {
			{ id = "rbxassetid://9117236763", volume = 1.4 }, -- Parakeet Chirps 3
			{ id = "rbxassetid://9117236946", volume = 2, start = 0.2 }, -- Parakeet Chirps 6
			{ id = "rbxassetid://9114891909", volume = 3, start = 0.3 }, -- Jungle Bird 3
			{ id = "rbxassetid://9117181540", volume = 1, start = 0.15 }, -- Owl Hooting Reverberant Several 1
		},
		interval = { min = 3, max = 8 },
	},
	AncientDesert = { loop = { id = "rbxassetid://9125515918", volume = 0.6 } }, -- Eastern Wind Constant Resonant Humming
	FrozenMountains = {
		loop = { id = "rbxassetid://9120125204", volume = 0.45 }, -- Tonal Wind Fluctuating Hollow 2
		calls = {
			{ id = "rbxassetid://9125629971", volume = 3, start = 1.2 }, -- Lung Wind Whoosh Arctic Chill
			{ id = "rbxassetid://9125629689", volume = 3, start = 1 }, -- Lung Wind Whoosh Arctic Chill
		},
		interval = { min = 9, max = 18 },
	},
	CursedVolcano = {
		loop = { id = "rbxassetid://9112863181", volume = 0.18 }, -- Rumble Breath Growl 1
		calls = {
			{ id = "rbxassetid://9119223810", volume = 2.5, start = 0.3 }, -- Slowed Bubbles Thick Liquid Constant 2
			{ id = "rbxassetid://9125959246", volume = 2.5 }, -- Slowed Bubbles Bursts Of Thick Liquid
		},
		interval = { min = 8, max = 14 },
	},
	SkyIslands = {
		loop = { id = "rbxassetid://9120125188", volume = 0.35 }, -- Tonal Wind Fluctuating Hollow 1
		calls = {
			{ id = "rbxassetid://9120750794", volume = 4 }, -- Wind Chimes 1
			{ id = "rbxassetid://9120750577", volume = 4 }, -- Wind Chimes 1
		},
		interval = { min = 14, max = 26 },
	},
	ForgottenDimension = { loop = { id = "rbxassetid://9114228027", volume = 0.6 } }, -- Eerie Tone Metallic Swirling 1
}

-- Bruits de métier des boutiques du hub (ShopAmbience), joués au comptoir proche. Clés : attribut ShopId des ShopCounter.
-- Tous de Pro Sound Effects ; volumes d'après la crête mesurée dans Studio.
export type ShopCallsDef = { calls: { AmbienceCall }, interval: { min: number, max: number } }

local SHOP_CALLS: { [string]: ShopCallsDef } = {
	GrappleStore = {
		calls = {
			{ id = "rbxassetid://9118719795", volume = 0.5, start = 0.3 }, -- Rope Stretch 1
			{ id = "rbxassetid://9118714213", volume = 4, start = 1.4 }, -- Rope Creaks Handling Various Creaks 2
		},
		interval = { min = 8, max = 15 },
	},
	Upgrades = {
		calls = {
			{ id = "rbxassetid://9113447467", volume = 0.9 }, -- Blacksmith Anvil Hammer Hits 16
			{ id = "rbxassetid://9113447191", volume = 1.1 }, -- Blacksmith Anvil Hammer Hits 13
			{ id = "rbxassetid://9113445829", volume = 1.7 }, -- Blacksmith Anvil Hammer Hits 12
		},
		interval = { min = 3, max = 8 },
	},
	Summoning = {
		calls = {
			{ id = "rbxassetid://9116420641", volume = 0.7, start = 1.1 }, -- Magic Tone Tonal Shimmer Shaking Rattle 2
			{ id = "rbxassetid://9116418035", volume = 1.8, start = 0.7 }, -- Magic Tone Falling Shimmer Flanged 3
			{ id = "rbxassetid://9116420454", volume = 2, start = 0.7 }, -- Magic Tone Tonal Shimmer Shaking Rattle 3
		},
		interval = { min = 9, max = 16 },
	},
	Cosmetics = {
		calls = {
			{ id = "rbxassetid://9118831072", volume = 0.5 }, -- Scissors Various Cuts Squeaky Snips 17
			{ id = "rbxassetid://9118830476", volume = 0.5 }, -- Scissors Various Cuts Squeaky Snips 10
			{ id = "rbxassetid://9113824230", volume = 1.8, start = 0.2 }, -- Cloth Movement 24
		},
		interval = { min = 4, max = 9 },
	},
	Missions = {
		calls = {
			{ id = "rbxassetid://9125654187", volume = 0.9, start = 0.1 }, -- Map Movement Opening Closing Rustling Paper
			{ id = "rbxassetid://9125723307", volume = 2.2, start = 0.1 }, -- Paper Movement Cu Handling Grabs Flips
			{ id = "rbxassetid://9125722939", volume = 0.5, start = 0.7 }, -- Paper Movement Cu Handling Grabs Flips
		},
		interval = { min = 5, max = 11 },
	},
	Bestiary = {
		calls = {
			{ id = "rbxassetid://9113550159", volume = 10, start = 2.1 }, -- Book Turning Book Pages Paper Movements 4
			{ id = "rbxassetid://9113550272", volume = 10, start = 1.5 }, -- Book Turning Book Pages Paper Movements 6
		},
		interval = { min = 5, max = 11 },
	},
	Shop = {
		calls = {
			{ id = "rbxassetid://9117040377", volume = 2.2, start = 0.1 }, -- Music Box Swan Lake Single Notes 1
			{ id = "rbxassetid://9117043866", volume = 0.8, start = 0.5 }, -- Music Box Swan Lake Single Notes 20
			{ id = "rbxassetid://9117043643", volume = 1, start = 0.7 }, -- Music Box Swan Lake Single Notes 18
		},
		interval = { min = 6, max = 11 },
	},
}

return table.freeze({
	AMBIENCES = table.freeze(AMBIENCES),
	SHOP_CALLS = table.freeze(SHOP_CALLS),
	SOUNDS = table.freeze(SOUNDS),
	MUSIC = MUSIC,
})
