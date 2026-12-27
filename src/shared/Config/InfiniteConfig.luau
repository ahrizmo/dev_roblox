--!strict
-- Mode Infini (ReplicatedStorage.Shared.Config.InfiniteConfig) : ennemis en continu, sans vagues ni fin prévue.
-- - Un NIVEAU vaut une vague de Campagne : mêmes familles d'ennemis (CampaignConfig.ERAS), mêmes stats. Après la dernière
--   vague (120) commence le CHAOS : toutes les familles mélangées, les boss finaux à la suite, et des PV multipliés par
--   CHAOS_HP_GROWTH à chaque niveau, SANS plafond. Aucune équipe n'est donc invincible.
-- - Le niveau de DÉPART dépend de la puissance de l'équipe posée (BattleDifficulty.infiniteStartLevel) : une équipe très
--   forte commence là où elle doit se battre, sans attendre. Les pièces suivent le niveau.
-- - Un boss qui atteint la base (ou une base à 0 PV) termine la partie ; tout ce qui a été gagné est gardé.
-- Changer une valeur = relancer tools/sim/infinite_sim (durées de survie vérifiées par la CI).
-- Module PUR (aucune API Roblox) : chargé par les tests Lune.

local InfiniteConfig = {
	-- Meilleure vague de Campagne validée qui ouvre le mode Infini (vérifiée par le serveur : BattleService.join)
	REQUIRED_WAVE = 10,

	-- Niveau = départ + minutes × LEVEL_PER_MINUTE + boss vaincus × LEVEL_PER_BOSS
	LEVEL_PER_MINUTE = 0.75,
	LEVEL_PER_BOSS = 1,
	LEVEL_MAX = 999, -- garde-fou des nombres, jamais atteint (PV × 1,08 par niveau)
	-- Départ : plus haut niveau dont le boss tomberait en START_SECONDS secondes de tir de toute l'équipe. De
	-- START_SECONDS_LOW (niveau 1) à START_SECONDS (dès START_RAMP) : un débutant a droit à plus de marge.
	START_SECONDS_LOW = 1,
	START_SECONDS = 3,
	START_RAMP = 40,

	-- Chaos (au-delà de CampaignConfig.LAST_WAVE)
	CHAOS_NAME = "Chaos",
	CHAOS_HP_GROWTH = 1.08,

	-- Intervalle entre deux apparitions : de SPAWN_INTERVAL (niveau 1) à SPAWN_INTERVAL_MIN (niveau SPAWN_RAMP)
	SPAWN_INTERVAL = 2.0,
	SPAWN_INTERVAL_MIN = 0.45,
	SPAWN_RAMP = 120,

	-- Voleur doré, en plus des ennemis de la famille en cours : part des apparitions
	TREASURE_CHANCE = 0.02,

	-- Champions : n'importe quel ennemi, en plus grand et plus fort. Chance de CHAMPION_CHANCE (dès CHAMPION_FROM) à
	-- CHAMPION_CHANCE_CHAOS (Chaos).
	CHAMPION_FROM = 10,
	CHAMPION_CHANCE = 0.05,
	CHAMPION_CHANCE_CHAOS = 0.14,
	CHAMPION_HP = 4,
	CHAMPION_DAMAGE = 3,
	CHAMPION_SPEED = 0.9,
	CHAMPION_SIZE = 1.4,

	-- Boss : le premier après BOSS_FIRST secondes, puis toutes les BOSS_INTERVAL secondes ; annoncé BOSS_WARNING s avant.
	BOSS_FIRST = 60,
	BOSS_INTERVAL = 90,
	BOSS_WARNING = 10,
	-- PV des boss, × ceux de la Campagne à la même force : au moins autant qu'en Campagne, puis jusqu'à BOSS_HP_LATE
	-- entre BOSS_LATE_FROM et la dernière vague (les équipes qui arrivent là ont déjà battu tous les boss de Campagne)
	BOSS_HP = 1.15, -- comme CampaignConfig.TOUGHNESS
	BOSS_HP_LATE = 2,
	BOSS_LATE_FROM = 100,
	BOSS_FINAL_EVERY = 4, -- un boss sur … est le boss final de la famille en cours (toujours, dans le Chaos)
	BOSS_DUO_EVERY = 3, -- Chaos : un boss sur … arrive à deux
	BOSS_DUO_HP = 0.6, -- PV de chacun des deux
	BOSS_KILL_HEAL = 5, -- PV rendus à la base quand un boss est vaincu (sans dépasser le maximum)
}

function InfiniteConfig.isUnlocked(bestWave: number): boolean
	return bestWave >= InfiniteConfig.REQUIRED_WAVE
end

return table.freeze(InfiniteConfig)
