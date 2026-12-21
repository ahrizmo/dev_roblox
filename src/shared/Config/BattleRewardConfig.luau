--!strict
-- Récompenses du champ de bataille (ReplicatedStorage.Shared.Config.BattleRewardConfig), distinctes par mode :
-- - Campagne : récompense la progression (chaque boss vaincu, et surtout une prime unique à chaque palier de vagues
--   jamais atteint).
-- - Infini : récompense le temps passé (chaque élimination, les élites, les boss), plafonné par élimination.
-- Ressources : pièces (CurrencyService) et fragments (InventoryService). Les butins rares ne sont jamais garantis ;
-- leurs chances sont affichées dans l'interface (même fonction que le serveur : Modules/BattleRewards).
-- Module PUR (aucune API Roblox) : chargé par les tests Lune.

local BattleRewardConfig = {
	CAMPAIGN = table.freeze({
		-- Boss de la vague w : COINS_BASE + COINS_PER_WAVE × w pièces, plafonné
		COINS_BASE = 40,
		COINS_PER_WAVE = 20,
		COINS_MAX = 5_000,
		-- Fragments toutes les FRAGMENTS_EVERY vagues : FRAGMENTS_BASE + 1 par tranche de 10 vagues
		FRAGMENTS_EVERY = 5,
		FRAGMENTS_BASE = 1,
		-- Butin rare : chance RARE_CHANCE + RARE_CHANCE_PER_WAVE × w (plafonnée), RARE_FRAGMENTS + 2 par tranche de 10
		RARE_CHANCE = 0.05,
		RARE_CHANCE_PER_WAVE = 0.001,
		RARE_CHANCE_MAX = 0.15,
		RARE_FRAGMENTS = 10,
		-- Prime de palier (une seule fois par palier, sauvegardée) : vague multiple de MILESTONE_EVERY jamais validée
		MILESTONE_EVERY = 10,
		MILESTONE_COINS = 500, -- × numéro du palier
		MILESTONE_COINS_MAX = 20_000,
		MILESTONE_FRAGMENTS = 5, -- × numéro du palier
		MILESTONE_FRAGMENTS_MAX = 50,
	}),

	INFINITE = table.freeze({
		-- Pièces par élimination : KILL_COINS + 1 tous les KILL_COINS_LEVELS niveaux, plafonné, × multiplicateur du type
		KILL_COINS = 2,
		KILL_COINS_LEVELS = 8,
		KILL_COINS_MAX = 15,
		KIND_MULT = table.freeze({
			Normal = 1,
			Fast = 1,
			Tank = 1.5,
			Brute = 1.5,
			Elite = 5,
			Treasure = 25,
		} :: { [string]: number }),
		-- Fragment occasionnel sur une élimination (chance par type)
		KILL_FRAGMENT_CHANCE = 0.003,
		ELITE_FRAGMENT_CHANCE = 0.03,
		TREASURE_FRAGMENTS = 3, -- toujours, sur un Chapardeur doré
		-- Boss n° r au niveau L : BOSS_COINS + BOSS_COINS_PER_RANK × r + BOSS_COINS_PER_LEVEL × L, plafonné
		BOSS_COINS = 100,
		BOSS_COINS_PER_RANK = 50,
		BOSS_COINS_PER_LEVEL = 5,
		BOSS_COINS_MAX = 2_500,
		BOSS_FRAGMENTS = 2,
		BOSS_RARE_CHANCE = 0.15,
		BOSS_RARE_FRAGMENTS = 10,
		-- Anti-farm passif : sans aucune action ni déplacement pendant IDLE_AFTER secondes, gains × IDLE_MULT
		-- (et plus de fragments) jusqu'au prochain signe de vie.
		IDLE_AFTER = 1_800,
		IDLE_MULT = 0.25,
		CREDIT_INTERVAL = 3, -- les pièces des éliminations sont versées par paquets toutes les … secondes
	}),
}

return table.freeze(BattleRewardConfig)
