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
}

local BattleConfig = {
	MODES = table.freeze({ "Campaign", "Infinite" }),
	MODE_NAMES = table.freeze({ Campaign = "Campagne", Infinite = "Mode infini" } :: { [string]: string }),

	SLOTS_PER_LANE = 8,
	BASE_HP = 20, -- PV de la base au début d'une partie (et à chaque vague en campagne)
	MAX_ENEMIES_PER_LANE = 25, -- ennemis vivants au plus sur une voie (les apparitions attendent)
	ARMOR_MAX = 0.75, -- résistance plafonnée : un coup fait toujours au moins 25 % de ses dégâts
	REBUILD_TIME = 4, -- secondes entre la destruction de la base et sa reconstruction

	-- Stats de base d'un ennemi « normal » à la vague / au niveau effectif w (BattleDifficulty.baseStats) :
	-- PV = ENEMY_HP × (1 + HP_LINEAR × (w - 1)) × HP_GROWTH^(w - 1), plafonné à HP_MAX
	-- (réglé avec le simulateur tools/sim/battle_sim : objectifs de progression testés par la CI)
	ENEMY_HP = 30,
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
			displayName = "Rôdeur",
			hpMult = 1,
			speedMult = 1,
			damageMult = 1,
			armorBonus = 0,
			size = 3,
			color = { 200, 60, 60 },
			neon = false,
		}),
		Fast = table.freeze({
			displayName = "Filou",
			hpMult = 0.6,
			speedMult = 1.6,
			damageMult = 1,
			armorBonus = 0,
			size = 2.4,
			color = { 240, 200, 60 },
			neon = false,
		}),
		Tank = table.freeze({
			displayName = "Carapace",
			hpMult = 2.2,
			speedMult = 0.7,
			damageMult = 1,
			armorBonus = 0.25,
			size = 3.8,
			color = { 110, 120, 140 },
			neon = false,
		}),
		Brute = table.freeze({
			displayName = "Cogneur",
			hpMult = 1.5,
			speedMult = 0.9,
			damageMult = 3,
			armorBonus = 0.05,
			size = 3.6,
			color = { 150, 60, 40 },
			neon = false,
		}),
		Elite = table.freeze({
			displayName = "Élite",
			hpMult = 4,
			speedMult = 1.05,
			damageMult = 3,
			armorBonus = 0.15,
			size = 4.4,
			color = { 230, 90, 255 },
			neon = true,
		}),
		Treasure = table.freeze({
			displayName = "Chapardeur doré",
			hpMult = 1.2,
			speedMult = 1.9,
			damageMult = 0, -- ne fait rien à la base : il s'enfuit avec son butin
			armorBonus = 0,
			size = 2.6,
			color = { 255, 210, 60 },
			neon = true,
		}),
	} :: { [string]: EnemyKind }),

	-- Force d'un monstre posé au niveau 1, selon sa rareté. Les monstres posés ne prennent jamais de dégâts.
	DEFENDERS = table.freeze({
		Common = table.freeze({ damage = 8, range = 42, cooldown = 1.0 }),
		Uncommon = table.freeze({ damage = 12, range = 46, cooldown = 0.95 }),
		Rare = table.freeze({ damage = 17, range = 50, cooldown = 0.9 }),
		Epic = table.freeze({ damage = 22, range = 55, cooldown = 0.85 }),
		Legendary = table.freeze({ damage = 35, range = 60, cooldown = 0.8 }),
		Mythic = table.freeze({ damage = 55, range = 65, cooldown = 0.75 }),
		Secret = table.freeze({ damage = 90, range = 70, cooldown = 0.7 }),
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
	LEAVE_DISTANCE = 220, -- au-delà de cette distance à sa base (studs), le joueur quitte sa voie…
	LEAVE_GRACE = 5, -- … après ce délai (secondes)
	PROMPT_DISTANCE = 12,
	ENTRANCE_DISTANCE = 14, -- portée de l'invite d'une entrée du hub
}

return table.freeze(BattleConfig)
