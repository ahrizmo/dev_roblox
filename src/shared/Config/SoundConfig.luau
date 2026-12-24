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
	| "MonsterRoar"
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
	| "EnemyDeath"
	| "GoblinDeath"
	| "BossDeath"
	| "Explosion"
	| "ShieldBreak"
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
	| "Exhausted"

export type SoundDef = {
	id: string, -- "rbxassetid://..." ou "" (muet)
	volume: number,
	file: string?, -- fichier source dans assets/sounds/ (nil = son du Creator Store)
	cooldown: number?, -- secondes minimum entre deux lectures (sons très répétés)
	pitch: number?, -- variation aléatoire de hauteur (0.08 = ±8 %)
	start: number?, -- secondes sautées au début (enregistrement qui commence par un silence)
}

local SOUNDS: { [SoundName]: SoundDef } = {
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
	CaptureSuccess = { id = "rbxassetid://1848281810", volume = 0.45 }, -- Everything Works Out - Tag2, APM
	CaptureEscape = { id = "rbxassetid://9119198150", volume = 1.75 }, -- Slide Whistle 6
	-- Attaques des monstres (MonsterAttackFx) : sons placés dans le monde, sur la tête ou le Root du monstre
	MonsterRoar = { id = "rbxassetid://9113980319", volume = 2.2, pitch = 0.08 }, -- Creature Mix Giant Crab Roar 1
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
	-- Bruitages ajoutés le 24/12/2026 (Creator Store). Volumes réglés d'après le niveau mesuré dans Studio
	EnemyDeath = { id = "rbxassetid://9113537810", volume = 0.45, cooldown = 0.12, pitch = 0.1 }, -- Boink Wet Suction Pop 2
	GoblinDeath = { id = "rbxassetid://9114623727", volume = 0.6, cooldown = 0.12, pitch = 0.12 }, -- Goblin Croak 1
	BossDeath = { id = "rbxassetid://9113988430", volume = 0.43 }, -- Creature Vocal Pterodactyl Death Shriek 1
	Explosion = { id = "rbxassetid://9119236749", volume = 1.2, cooldown = 0.15, pitch = 0.08 }, -- Small Explosion 1
	ShieldBreak = { id = "rbxassetid://9120801590", volume = 0.5, cooldown = 0.15, pitch = 0.06 }, -- Wood Break 1
	WaveCleared = { id = "rbxassetid://9047103106", volume = 0.5 }, -- All It Takes Sting 2, APM
	GrappleMiss = { id = "rbxassetid://9120718279", volume = 0.7, start = 0.38, pitch = 0.06 }, -- Whoosh Fast Swish By 1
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
	PortalTravel = { id = "rbxassetid://9120056092", volume = 1.4, start = 0.7 }, -- Time Travel Whooshes 2
	Purchase = { id = "rbxassetid://9113728756", volume = 1.1 }, -- Cash Register 5
	Unlock = { id = "rbxassetid://9117185722", volume = 0.6, start = 0.15 }, -- Padlock Open Lock Pick Up
	Denied = { id = "rbxassetid://17208353912", volume = 0.6, cooldown = 0.3 }, -- Roblox GUI - Negative
	QuestDone = { id = "rbxassetid://15675043410", volume = 0.8, cooldown = 0.3 }, -- Roblox_UI_Tonal_Stinger
	MountUp = { id = "rbxassetid://17208323435", volume = 1 }, -- Roblox GUI - Equip
	MountDown = { id = "rbxassetid://17208204604", volume = 1.2 }, -- Roblox GUI - Bubble
	Exhausted = { id = "rbxassetid://9125572450", volume = 0.6, cooldown = 3 }, -- Gasps Deep Breaths Fast Pants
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

return table.freeze({
	SOUNDS = table.freeze(SOUNDS),
	MUSIC = MUSIC,
})
