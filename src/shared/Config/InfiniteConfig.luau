--!strict
-- Mode Infini (ReplicatedStorage.Shared.Config.InfiniteConfig) : farming sans vagues ni fin. Les ennemis arrivent en
-- continu, les boss à intervalle régulier (annoncés). La difficulté monte avec le temps, les éliminations et les
-- boss vaincus, jusqu'à un plafond. Un boss qui atteint la base (ou une base à 0 PV) termine la partie : écran de
-- résultat ; tout ce qui a été gagné est gardé. Stats des ennemis : formules de BattleConfig au niveau effectif.
-- Module PUR (aucune API Roblox) : chargé par les tests Lune.

local InfiniteConfig = {
	-- Niveau de difficulté = minutes × LEVEL_PER_MINUTE + éliminations × LEVEL_PER_KILL + boss × LEVEL_PER_BOSS,
	-- plafonné à LEVEL_MAX. Les ennemis ont les stats de la vague de campagne 1 + niveau × WAVE_PER_LEVEL.
	LEVEL_PER_MINUTE = 2,
	LEVEL_PER_KILL = 0.01,
	LEVEL_PER_BOSS = 1,
	LEVEL_MAX = 100,
	WAVE_PER_LEVEL = 0.8,

	-- Intervalle entre deux apparitions : SPAWN_INTERVAL - SPAWN_STEP × niveau, jamais sous SPAWN_INTERVAL_MIN
	SPAWN_INTERVAL = 2.0,
	SPAWN_STEP = 0.015,
	SPAWN_INTERVAL_MIN = 0.6,

	-- Types d'ennemis : poids, à partir du niveau `from`
	KIND_WEIGHTS = table.freeze({
		table.freeze({ kind = "Normal", weight = 55, from = 0 }),
		table.freeze({ kind = "Fast", weight = 15, from = 1 }),
		table.freeze({ kind = "Tank", weight = 12, from = 3 }),
		table.freeze({ kind = "Brute", weight = 10, from = 6 }),
		table.freeze({ kind = "Elite", weight = 4, from = 5 }),
		table.freeze({ kind = "Treasure", weight = 1.5, from = 2 }),
	}),

	-- Boss : le premier après BOSS_FIRST secondes, puis toutes les BOSS_INTERVAL secondes ; annoncé BOSS_WARNING s avant.
	BOSS_FIRST = 120,
	BOSS_INTERVAL = 180,
	BOSS_WARNING = 10,
	-- Boss n° r au niveau L : stats d'un ennemi normal de la vague 1 + (L + r × BOSS_RANK_LEVELS) × WAVE_PER_LEVEL
	BOSS_RANK_LEVELS = 2,
	BOSS_HP_MULT_START = 1, -- même montée que la campagne, sur la vague effective du boss
	BOSS_HP_MULT = 40,
	BOSS_HP_RAMP = 30,
	BOSS_HP_RAMP_POWER = 2,
	BOSS_SPEED_MULT = 0.8,
	BOSS_DAMAGE = 999,
	BOSS_KILL_HEAL = 5, -- PV rendus à la base quand un boss est vaincu (sans dépasser le maximum)
}

return table.freeze(InfiniteConfig)
