--!strict
-- Champ de bataille (ReplicatedStorage.Shared.Config.BattleConfig) : défense de voie.
-- Un joueur prend une voie (Workspace.Map.BattleArena.LaneN), pose ses monstres capturés sur les 6 emplacements,
-- puis lance des vagues d'ennemis qui descendent la route vers la ligne de défense. Toutes les valeurs sont ici ;
-- les règles sont dans Modules/BattleLogic (pur, testé) ; seul BattleService (serveur) les applique.
-- Module PUR (aucune API Roblox) : chargé par les tests Lune.

export type DefenderStats = {
	damage: number, -- dégâts par coup
	range: number, -- portée au sol (studs, distance horizontale)
	cooldown: number, -- secondes entre deux coups
}

local BattleConfig = {
	SLOTS_PER_LANE = 6,
	BASE_HP = 20, -- PV de la base au début d'une partie

	-- Vagues : la vague n (1, 2, 3…) contient COUNT_BASE + COUNT_PER_WAVE × (n - 1) ennemis, plafonné.
	COUNT_BASE = 5,
	COUNT_PER_WAVE = 2,
	COUNT_MAX = 30,
	SPAWN_INTERVAL = 1.0, -- secondes entre deux apparitions d'une même vague

	-- Ennemi de base : PV × HP_GROWTH^(n - 1) ; vitesse + SPEED_GROWTH par vague, plafonnée.
	ENEMY_HP = 30,
	HP_GROWTH = 1.2,
	ENEMY_SPEED = 8, -- studs/s
	SPEED_GROWTH = 0.25,
	SPEED_MAX = 16,
	ENEMY_DAMAGE = 1, -- PV retirés à la base quand un ennemi passe la ligne de défense
	ENEMY_SIZE = 3,

	-- Gros ennemi : le dernier de chaque vague multiple de BOSS_EVERY
	BOSS_EVERY = 5,
	BOSS_HP_MULT = 8,
	BOSS_SPEED_MULT = 0.6,
	BOSS_DAMAGE = 5,
	BOSS_SIZE = 6,

	-- Pièces à la fin d'une vague réussie : REWARD_BASE + REWARD_PER_WAVE × n, plafonné
	REWARD_BASE = 20,
	REWARD_PER_WAVE = 10,
	REWARD_MAX = 2_000,

	-- Force d'un monstre posé, selon sa rareté
	DEFENDERS = table.freeze({
		Common = table.freeze({ damage = 6, range = 40, cooldown = 1.0 }),
		Uncommon = table.freeze({ damage = 9, range = 45, cooldown = 0.95 }),
		Rare = table.freeze({ damage = 14, range = 50, cooldown = 0.9 }),
		Epic = table.freeze({ damage = 22, range = 55, cooldown = 0.85 }),
		Legendary = table.freeze({ damage = 35, range = 60, cooldown = 0.8 }),
		Mythic = table.freeze({ damage = 55, range = 65, cooldown = 0.75 }),
		Secret = table.freeze({ damage = 90, range = 70, cooldown = 0.7 }),
	} :: { [string]: DefenderStats }),

	-- Serveur
	STATE_THROTTLE = 0.25, -- envoi de l'état au joueur au plus tous les … secondes
	LEAVE_DISTANCE = 220, -- au-delà de cette distance à sa base (studs), le joueur quitte sa voie…
	LEAVE_GRACE = 5, -- … après ce délai (secondes)
	PROMPT_DISTANCE = 12,
}

return table.freeze(BattleConfig)
