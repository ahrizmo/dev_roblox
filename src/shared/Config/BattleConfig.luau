--!strict
-- Champ de bataille (ReplicatedStorage.Shared.Config.BattleConfig) : valeurs COMMUNES aux deux modes.
-- Un joueur rejoint un mode (Campagne ou Infini) depuis une entrée du hub ; le serveur lui donne une voie libre
-- (Workspace.Map.BattleArena.LaneN), il y pose ses monstres capturés, puis les ennemis descendent la route vers sa base.
-- Valeurs propres à chaque mode : CampaignConfig, InfiniteConfig ; boss : BossConfig ; récompenses : BattleRewardConfig.
-- Règles : Modules/BattleLogic (pose, ciblage), Modules/BattleDifficulty, Modules/BattleRewards (purs, testés).
-- Module PUR (aucune API Roblox) : chargé par les tests Lune.

export type DefenderStats = {
	damage: number, -- dégâts par coup
	range: number, -- portée au sol (studs, distance horizontale)
	cooldown: number, -- secondes entre deux coups
}

-- Capacité d'un ennemi ou d'un boss (règles : Modules/EnemyAbilities ; appliquée par Battle/EnemyRuntime).
-- N'agit que sur le camp ennemi ou sur la base : les monstres posés ne sont JAMAIS touchés.
--   Armor  : toutes les `every` s, résistance + `amount` pendant `duration` s
--   Summon : toutes les `every` s, `count` sbires `minion` ("Normal" par défaut) à `amount` × leurs PV, devant lui
--   Phase  : toutes les `every` s, intouchable (non ciblable) pendant `duration` s
--   Regen  : rend `amount` × ses PV max par seconde
--   Rush   : toutes les `every` s, vitesse × `amount` pendant `duration` s
--   Split  : à sa mort, se divise en `count` ennemis `minion` à `amount` × ses PV max
--   Guard  : résistance + `amount` pour les autres ennemis à moins de `radius` studs (ne se cumule pas)
--   Poison : s'il atteint la base, elle perd `amount` PV/s pendant `duration` s (un nouveau poison prolonge)
--   Heal   : toutes les `every` s, rend `amount` × leurs PV max aux ennemis (hors boss) à moins de `radius` studs
--   Court  : toutes les `every` s, appelle `count` `minion` devant lui (`amount` × ses PV max chacun) ; ceux encore en
--            vie `duration` s plus tard sont absorbés et lui rendent chacun `heal` × ses PV max
--   Frenzy : vitesse × `amount` dès qu'il a moins de `threshold` × ses PV max
--   Block  : un bouclier réduit de `amount` les dégâts des `count` premiers coups, puis casse
--   Explode: à sa mort, inflige `amount` × ses PV max aux ennemis (hors boss) à moins de `radius` studs ; en chaîne possible
--   Haste  : vitesse + `haste` (part) pour les autres ennemis (hors boss) à moins de `radius` studs (ne se cumule pas)
--   Rally  : toutes les `every` s, comme Summon, puis comme Haste pendant `duration` s
--   Shell  : résistance + `amount` tant qu'il a au moins `threshold` × ses PV max ; en dessous, sa coque éclate et sa
--            vitesse augmente de `haste` (part)
--   Revive : une seule fois, au lieu de mourir, reste à terre `duration` s (intouchable, immobile), puis repart avec
--            `amount` × ses PV max
--   Leap   : une seule fois, au premier coup reçu, vitesse × `amount` pendant `duration` s
--   Rewind : une seule fois, blessé sous `threshold` × ses PV max, recule de `amount` studs, regagne `heal` × ses PV max
--            et reste figé `duration` s
-- Toute capacité avec `every`, `count` et `minion` appelle aussi des sbires à ce rythme (comme Summon). `share` = leur part
-- de PV quand `amount` a déjà un autre sens.
export type EnemyAbility = {
	kind: string,
	every: number,
	duration: number,
	amount: number,
	count: number,
	text: string, -- description affichée
	minion: string?,
	share: number?,
	radius: number?,
	heal: number?,
	threshold: number?,
	haste: number?,
}

-- Type d'ennemi : multiplicateurs appliqués aux stats de base de la vague / du niveau
export type EnemyKind = {
	displayName: string,
	hpMult: number,
	speedMult: number,
	damageMult: number, -- dégâts contre la base
	armorBonus: number, -- ajouté à la résistance de base (part des dégâts ignorée)
	size: number,
	color: { number }, -- RGB
	neon: boolean, -- halo lumineux (élite, trésor)
	model: string?, -- modèle voxel de EnemyModelConfig (sinon : simple cube de couleur)
	ability: EnemyAbility?,
}

local BattleConfig = {
	MODES = table.freeze({ "Campaign", "Infinite" }),
	MODE_NAMES = table.freeze({ Campaign = "Campaign", Infinite = "Endless Mode" } :: { [string]: string }),

	SLOTS_PER_LANE = 8,
	BASE_HP = 20, -- PV de la base au début d'une partie (et à chaque vague en campagne)
	MAX_ENEMIES_PER_LANE = 25, -- ennemis vivants au plus sur une voie (les apparitions attendent)
	ARMOR_MAX = 0.75, -- résistance plafonnée : un coup fait toujours au moins 25 % de ses dégâts
	REBUILD_TIME = 4, -- secondes entre la destruction de la base et sa reconstruction

	-- Stats de base d'un ennemi « normal » à la vague / au niveau effectif w (BattleDifficulty.baseStats) :
	-- PV = ENEMY_HP × (1 + HP_LINEAR × (w - 1)) × HP_GROWTH^(w - 1), plafonné à HP_MAX
	-- (réglé avec le simulateur tools/sim/battle_sim : objectifs de progression testés par la CI)
	ENEMY_HP = 188,
	HP_LINEAR = 0.03,
	HP_GROWTH = 1.03,
	HP_MAX = 2_000_000,
	-- vitesse = ENEMY_SPEED + SPEED_GROWTH × (w - 1), plafonnée à SPEED_MAX (studs/s)
	ENEMY_SPEED = 8,
	SPEED_GROWTH = 0.04,
	SPEED_MAX = 16,
	-- dégâts contre la base = ENEMY_DAMAGE + 1 toutes les DAMAGE_STEP vagues, plafonnés
	ENEMY_DAMAGE = 1,
	DAMAGE_STEP = 15,
	DAMAGE_MAX = 6,
	-- résistance de base = ARMOR_GROWTH × (w - 1), plafonnée à ARMOR_BASE_MAX
	ARMOR_GROWTH = 0.004,
	ARMOR_BASE_MAX = 0.4,

	ENEMY_KINDS = table.freeze({
		Normal = table.freeze({
			displayName = "Prowler",
			hpMult = 1,
			speedMult = 1,
			damageMult = 1,
			armorBonus = 0,
			size = 3,
			color = { 200, 60, 60 },
			neon = false,
		}),
		Fast = table.freeze({
			displayName = "Trickster",
			hpMult = 0.6,
			speedMult = 1.6,
			damageMult = 1,
			armorBonus = 0,
			size = 2.4,
			color = { 240, 200, 60 },
			neon = false,
		}),
		Tank = table.freeze({
			displayName = "Shellback",
			hpMult = 2.2,
			speedMult = 0.7,
			damageMult = 1,
			armorBonus = 0.25,
			size = 3.8,
			color = { 110, 120, 140 },
			neon = false,
		}),
		Brute = table.freeze({
			displayName = "Bruiser",
			hpMult = 1.5,
			speedMult = 0.9,
			damageMult = 3,
			armorBonus = 0.05,
			size = 3.6,
			color = { 150, 60, 40 },
			neon = false,
		}),
		Elite = table.freeze({
			displayName = "Elite",
			hpMult = 4,
			speedMult = 1.05,
			damageMult = 3,
			armorBonus = 0.15,
			size = 4.4,
			color = { 230, 90, 255 },
			neon = true,
		}),
		Treasure = table.freeze({
			displayName = "Golden Thief",
			hpMult = 1.2,
			speedMult = 1.9,
			damageMult = 0, -- ne fait rien à la base : il s'enfuit avec son butin
			armorBonus = 0,
			size = 4,
			color = { 255, 210, 60 },
			neon = true,
			model = "GoblinThief",
		}),

		-- ===== Slimes : ennemis des vagues 1 à 20 de la Campagne (CampaignConfig.ERAS) =====
		RedSlime = table.freeze({
			displayName = "Red Slime",
			hpMult = 0.75,
			speedMult = 1,
			damageMult = 1,
			armorBonus = 0,
			size = 3.2,
			color = { 214, 48, 58 },
			neon = false,
			model = "RedSlime",
			ability = table.freeze({
				kind = "Split",
				every = 0,
				duration = 0,
				amount = 0.2,
				count = 2,
				minion = "RedMini",
				text = "Split: when popped, it splits into two mini slimes",
			}),
		}),
		RedMini = table.freeze({
			displayName = "Red Mini Slime",
			hpMult = 0.2,
			speedMult = 1.15,
			damageMult = 1,
			armorBonus = 0,
			size = 1.7,
			color = { 232, 84, 90 },
			neon = false,
			model = "RedMini",
		}),
		YellowSlime = table.freeze({
			displayName = "Lightning Slime",
			hpMult = 0.55,
			speedMult = 1.25,
			damageMult = 1,
			armorBonus = 0,
			size = 2.6,
			color = { 236, 208, 40 },
			neon = false,
			model = "YellowSlime",
			ability = table.freeze({
				kind = "Rush",
				every = 3,
				duration = 1,
				amount = 2.2,
				count = 0,
				text = "Dash: rushes forward now and then",
			}),
		}),
		BlueSlime = table.freeze({
			displayName = "Armored Slime",
			hpMult = 1.9,
			speedMult = 0.75,
			damageMult = 2,
			armorBonus = 0.15,
			size = 4,
			color = { 34, 62, 160 },
			neon = false,
			model = "BlueSlime",
			ability = table.freeze({
				kind = "Guard",
				every = 0,
				duration = 0,
				amount = 0.25,
				count = 0,
				radius = 12,
				text = "Rampart: slimes near it take less damage",
			}),
		}),
		GreenSlime = table.freeze({
			displayName = "Toxic Slime",
			hpMult = 1.1,
			speedMult = 0.95,
			damageMult = 1,
			armorBonus = 0.05,
			size = 3.2,
			color = { 70, 168, 50 },
			neon = false,
			model = "GreenSlime",
			ability = table.freeze({
				kind = "Poison",
				every = 0,
				duration = 3,
				amount = 1,
				count = 0,
				text = "Venom: if it reaches the base, it poisons it for a few seconds",
			}),
		}),
		PurpleSlime = table.freeze({
			displayName = "Healing Slime",
			hpMult = 1.2,
			speedMult = 0.85,
			damageMult = 1,
			armorBonus = 0,
			size = 2.9,
			color = { 98, 44, 178 },
			neon = false,
			model = "PurpleSlime",
			ability = table.freeze({
				kind = "Heal",
				every = 2.5,
				duration = 0,
				amount = 0.12,
				count = 0,
				radius = 14,
				text = "Life wave: regularly heals the slimes around it",
			}),
		}),
		Courtier = table.freeze({
			displayName = "Court Slime",
			hpMult = 0.6,
			speedMult = 1,
			damageMult = 1,
			armorBonus = 0,
			size = 2.2,
			color = { 50, 190, 170 },
			neon = false,
			model = "Courtier",
		}),

		-- ===== Gobelins : ennemis des vagues 21 à 40 de la Campagne (CampaignConfig.ERAS) =====
		GoblinScout = table.freeze({
			displayName = "Goblin Scout",
			hpMult = 0.95,
			speedMult = 1,
			damageMult = 1,
			armorBonus = 0,
			size = 4.4,
			color = { 92, 150, 54 },
			neon = false,
			model = "GoblinScout",
		}),
		GoblinRunner = table.freeze({
			displayName = "Goblin Runner",
			hpMult = 0.65,
			speedMult = 1.35,
			damageMult = 1,
			armorBonus = 0,
			size = 4.2,
			color = { 181, 48, 50 },
			neon = false,
			model = "GoblinRunner",
			ability = table.freeze({
				kind = "Frenzy",
				every = 0,
				duration = 0,
				amount = 1.5,
				count = 0,
				threshold = 0.5,
				text = "Run for it: runs even faster when wounded",
			}),
		}),
		GoblinBrute = table.freeze({
			displayName = "Goblin Brute",
			hpMult = 2,
			speedMult = 0.7,
			damageMult = 2,
			armorBonus = 0.1,
			size = 5.6,
			color = { 116, 116, 124 },
			neon = false,
			model = "GoblinBrute",
			ability = table.freeze({
				kind = "Block",
				every = 0,
				duration = 0,
				amount = 0.7,
				count = 5,
				text = "Shield: absorbs the first 5 hits, then breaks",
			}),
		}),
		GoblinBomber = table.freeze({
			displayName = "Goblin Bomber",
			hpMult = 1.1,
			speedMult = 0.95,
			damageMult = 3,
			armorBonus = 0,
			size = 5,
			color = { 255, 154, 40 },
			neon = false,
			model = "GoblinBomber",
			ability = table.freeze({
				kind = "Explode",
				every = 0,
				duration = 0,
				amount = 0.6,
				count = 0,
				radius = 11,
				text = "Bomb: explodes on death and hurts nearby goblins; heavy damage if it reaches the base",
			}),
		}),
		GoblinShaman = table.freeze({
			displayName = "Goblin Shaman",
			hpMult = 1.25,
			speedMult = 0.85,
			damageMult = 1,
			armorBonus = 0.05,
			size = 5,
			color = { 180, 92, 255 },
			neon = false,
			model = "GoblinShaman",
			ability = table.freeze({
				kind = "Haste",
				every = 0,
				duration = 0,
				amount = 0,
				count = 0,
				radius = 14,
				haste = 0.3,
				text = "Trance: goblins around it move faster",
			}),
		}),

		-- ===== Gelés : ennemis des vagues 41 à 60 de la Campagne (CampaignConfig.ERAS) =====
		Shiverling = table.freeze({
			displayName = "Shiverling",
			hpMult = 0.95,
			speedMult = 1,
			damageMult = 1,
			armorBonus = 0,
			size = 3.6,
			color = { 225, 236, 246 },
			neon = false,
			model = "Shiverling",
		}),
		IceSkater = table.freeze({
			displayName = "Skater",
			hpMult = 0.65,
			speedMult = 1.25,
			damageMult = 1,
			armorBonus = 0,
			size = 4.4,
			color = { 108, 195, 212 },
			neon = false,
			model = "IceSkater",
			ability = table.freeze({
				kind = "Rush",
				every = 3.2,
				duration = 1.2,
				amount = 2,
				count = 0,
				text = "Dash: races off on its skates now and then",
			}),
		}),
		GlacierBearer = table.freeze({
			displayName = "Glacier Bearer",
			hpMult = 1.9,
			speedMult = 0.7,
			damageMult = 2,
			armorBonus = 0.1,
			size = 5.6,
			color = { 58, 76, 116 },
			neon = false,
			model = "GlacierBearer",
			ability = table.freeze({
				kind = "Guard",
				every = 0,
				duration = 0,
				amount = 0.25,
				count = 0,
				radius = 12,
				text = "Rampart: the Frozen near it take less damage",
			}),
		}),
		FrostHusk = table.freeze({
			displayName = "Frost Husk",
			hpMult = 1.15,
			speedMult = 0.75,
			damageMult = 2,
			armorBonus = 0,
			size = 4.8,
			color = { 127, 214, 226 },
			neon = false,
			model = "FrostHusk",
			ability = table.freeze({
				kind = "Shell",
				every = 0,
				duration = 0,
				amount = 0.4,
				count = 0,
				threshold = 0.5,
				haste = 0.8,
				text = "Shell: very tough inside its ice; at half health it shatters and it starts running",
			}),
		}),
		GaleShaman = table.freeze({
			displayName = "Gale Shaman",
			hpMult = 1.2,
			speedMult = 0.85,
			damageMult = 1,
			armorBonus = 0.05,
			size = 5.2,
			color = { 195, 176, 226 },
			neon = false,
			model = "GaleShaman",
			ability = table.freeze({
				kind = "Haste",
				every = 0,
				duration = 0,
				amount = 0,
				count = 0,
				radius = 14,
				haste = 0.3,
				text = "Tailwind: the Frozen around it move faster",
			}),
		}),

		-- ===== Cendreux : ennemis des vagues 61 à 80 de la Campagne =====
		Emberling = table.freeze({
			displayName = "Emberling",
			hpMult = 0.95,
			speedMult = 1,
			damageMult = 1,
			armorBonus = 0,
			size = 3.5,
			color = { 255, 154, 42 },
			neon = false,
			model = "Emberling",
		}),
		Flamelet = table.freeze({
			displayName = "Flamelet",
			hpMult = 0.7,
			speedMult = 1.25,
			damageMult = 1,
			armorBonus = 0,
			size = 4,
			color = { 255, 106, 28 },
			neon = false,
			model = "Flamelet",
			ability = table.freeze({
				kind = "Frenzy",
				every = 0,
				duration = 0,
				amount = 1.6,
				count = 0,
				threshold = 0.5,
				text = "Flare-up: at half health, it ignites and charges",
			}),
		}),
		SlagGuard = table.freeze({
			displayName = "Slag Guard",
			hpMult = 1.8,
			speedMult = 0.7,
			damageMult = 2,
			armorBonus = 0.1,
			size = 5.5,
			color = { 116, 116, 126 },
			neon = false,
			model = "SlagGuard",
			ability = table.freeze({
				kind = "Block",
				every = 0,
				duration = 0,
				amount = 0.7,
				count = 6,
				text = "Furnace door: absorbs the first 6 hits, then breaks",
			}),
		}),
		DeadEmber = table.freeze({
			displayName = "Dead Ember",
			hpMult = 0.95,
			speedMult = 0.85,
			damageMult = 2,
			armorBonus = 0,
			size = 4.5,
			color = { 141, 136, 132 },
			neon = false,
			model = "DeadEmber",
			ability = table.freeze({
				kind = "Revive",
				every = 0,
				duration = 1.5,
				amount = 0.35,
				count = 0,
				text = "Last ember: when defeated, it gets back up once with part of its health",
			}),
		}),
		Cauldroner = table.freeze({
			displayName = "Cauldroner",
			hpMult = 1.25,
			speedMult = 0.8,
			damageMult = 2,
			armorBonus = 0.05,
			size = 5,
			color = { 168, 44, 28 },
			neon = false,
			model = "Cauldroner",
			ability = table.freeze({
				kind = "Explode",
				every = 0,
				duration = 0,
				amount = 0.6,
				count = 0,
				radius = 11,
				text = "Cauldron: bursts on death and hurts the enemies around it",
			}),
		}),

		-- ===== Garde des nuées : ennemis des vagues 81 à 100 de la Campagne =====
		Puffguard = table.freeze({
			displayName = "Puffguard",
			hpMult = 0.95,
			speedMult = 1,
			damageMult = 1,
			armorBonus = 0,
			size = 3.5,
			color = { 247, 249, 253 },
			neon = false,
			model = "Puffguard",
		}),
		WindScout = table.freeze({
			displayName = "Wind Scout",
			hpMult = 0.7,
			speedMult = 1.25,
			damageMult = 1,
			armorBonus = 0,
			size = 4,
			color = { 95, 180, 236 },
			neon = false,
			model = "WindScout",
			ability = table.freeze({
				kind = "Leap",
				every = 0,
				duration = 0.5,
				amount = 4,
				count = 0,
				text = "Leap: jumps far ahead on the first hit",
			}),
		}),
		GoldShield = table.freeze({
			displayName = "Golden Shield",
			hpMult = 1.9,
			speedMult = 0.7,
			damageMult = 2,
			armorBonus = 0.1,
			size = 6,
			color = { 224, 169, 46 },
			neon = false,
			model = "GoldShield",
			ability = table.freeze({
				kind = "Block",
				every = 0,
				duration = 0,
				amount = 0.7,
				count = 6,
				text = "Sun shield: absorbs the first 6 hits, then breaks",
			}),
		}),
		Mistling = table.freeze({
			displayName = "Mistling",
			hpMult = 1.05,
			speedMult = 0.85,
			damageMult = 2,
			armorBonus = 0,
			size = 4.5,
			color = { 169, 178, 196 },
			neon = false,
			model = "Mistling",
			ability = table.freeze({
				kind = "Phase",
				every = 4.5,
				duration = 1.5,
				amount = 0,
				count = 0,
				text = "Mist: untouchable now and then",
			}),
		}),
		Chimer = table.freeze({
			displayName = "Chimer",
			hpMult = 1.2,
			speedMult = 0.85,
			damageMult = 1,
			armorBonus = 0.05,
			size = 5,
			color = { 216, 132, 154 },
			neon = false,
			model = "Chimer",
			ability = table.freeze({
				kind = "Heal",
				every = 2.5,
				duration = 0,
				amount = 0.12,
				count = 0,
				radius = 14,
				text = "Chime: heals the Guard around it now and then",
			}),
		}),

		-- ===== Échos : ennemis des vagues 101 à 120 de la Campagne =====
		Reflection = table.freeze({
			displayName = "Reflection",
			hpMult = 0.95,
			speedMult = 1,
			damageMult = 1,
			armorBonus = 0,
			size = 4,
			color = { 68, 53, 106 },
			neon = false,
			model = "Reflection",
		}),
		Shardling = table.freeze({
			displayName = "Shardling",
			hpMult = 0.75,
			speedMult = 1.1,
			damageMult = 1,
			armorBonus = 0,
			size = 4.5,
			color = { 208, 42, 154 },
			neon = false,
			model = "Shardling",
			ability = table.freeze({
				kind = "Split",
				every = 0,
				duration = 0,
				amount = 0.3,
				count = 2,
				minion = "ShardHalf",
				text = "Fracture: when shattered, its two halves carry on alone",
			}),
		}),
		ShardHalf = table.freeze({
			displayName = "Shard Half",
			hpMult = 0.25,
			speedMult = 1.25,
			damageMult = 1,
			armorBonus = 0,
			size = 3.4,
			color = { 208, 42, 154 },
			neon = false,
			model = "ShardHalf",
		}),
		Monolith = table.freeze({
			displayName = "Monolith",
			hpMult = 2,
			speedMult = 0.7,
			damageMult = 2,
			armorBonus = 0.1,
			size = 6,
			color = { 59, 58, 72 },
			neon = false,
			model = "Monolith",
			ability = table.freeze({
				kind = "Guard",
				every = 0,
				duration = 0,
				amount = 0.25,
				count = 0,
				radius = 12,
				text = "Rampart: the Echoes near it take less damage",
			}),
		}),
		Backstep = table.freeze({
			displayName = "Backstep",
			hpMult = 1.05,
			speedMult = 0.95,
			damageMult = 2,
			armorBonus = 0,
			size = 4.5,
			color = { 42, 78, 196 },
			neon = false,
			model = "Backstep",
			ability = table.freeze({
				kind = "Rewind",
				every = 0,
				duration = 0.6,
				amount = 30,
				count = 0,
				heal = 0.4,
				threshold = 0.3,
				text = "Rewind: when nearly defeated, it steps back in time and recovers part of its health",
			}),
		}),
		Metronome = table.freeze({
			displayName = "Metronome",
			hpMult = 1.2,
			speedMult = 0.85,
			damageMult = 1,
			armorBonus = 0.05,
			size = 5,
			color = { 124, 70, 176 },
			neon = false,
			model = "Metronome",
			ability = table.freeze({
				kind = "Haste",
				every = 0,
				duration = 0,
				amount = 0,
				count = 0,
				radius = 14,
				haste = 0.3,
				text = "Tempo: the Echoes around it move faster",
			}),
		}),
	} :: { [string]: EnemyKind }),

	-- Puissance par zone : les monstres d'une zone frappent ZONE_POWER fois plus fort que ceux de la précédente
	-- (Modules/ZonePower), et les PV des ennemis sont multipliés d'autant (BattleDifficulty.zoneFactor).
	ZONE_POWER = 3,
	ZONE_POWER_RANKS = 6, -- une par zone de ZoneConfig (vérifié par un test)

	-- Force d'un monstre de la 1re zone posé au niveau 1, selon sa rareté. Les monstres posés ne prennent jamais de dégâts.
	DEFENDERS = table.freeze({
		Common = table.freeze({ damage = 50, range = 42, cooldown = 1.0 }),
		Uncommon = table.freeze({ damage = 75, range = 46, cooldown = 0.95 }),
		Rare = table.freeze({ damage = 105, range = 50, cooldown = 0.9 }),
		Epic = table.freeze({ damage = 140, range = 55, cooldown = 0.85 }),
		Legendary = table.freeze({ damage = 220, range = 60, cooldown = 0.8 }),
		Mythic = table.freeze({ damage = 345, range = 65, cooldown = 0.75 }),
		Secret = table.freeze({ damage = 565, range = 70, cooldown = 0.7 }),
	} :: { [string]: DefenderStats }),

	-- Niveau d'une espèce (1 à LEVEL_MAX, amélioré au mécanicien de sa base) : au niveau L, avec s = L - 1, dégâts
	-- × (1 + DAMAGE_PER_LEVEL × s + DAMAGE_PER_LEVEL_SQ × s²) (les derniers niveaux rapportent plus), délai entre deux
	-- coups × (1 - COOLDOWN_PER_LEVEL × s),
	-- portée + RANGE_PER_LEVEL × (L - 1). Conditions et prix : MonsterLevelConfig.
	DEFENDER_LEVEL = table.freeze({
		LEVEL_MAX = 10,
		DAMAGE_PER_LEVEL = 0.1,
		DAMAGE_PER_LEVEL_SQ = 0.07,
		COOLDOWN_PER_LEVEL = 0.03,
		RANGE_PER_LEVEL = 1,
	}),

	-- Serveur
	STATE_THROTTLE = 0.25, -- envoi de l'état au joueur au plus tous les … secondes
	PROMPT_DISTANCE = 12,
	RETURN_DISTANCE = 220, -- « Quitter » ne ramène au point de départ que si le joueur est à moins de N studs de sa base
}

return table.freeze(BattleConfig)
