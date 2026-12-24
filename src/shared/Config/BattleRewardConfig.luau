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
		-- Vague de force f (CampaignConfig.DIFFICULTY) : COINS_BASE + COINS_PER_WAVE_SQ × f² pièces, plafonné (en f² : les captures restent la
		-- première source de pièces au début, et la Campagne compte encore dans les derniers mondes)
		COINS_BASE = 20,
		COINS_PER_WAVE_SQ = 0.6,
		COINS_MAX = 10_000,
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
		MILESTONE_COINS = 500, -- × (force de la vague / 10) au carré
		MILESTONE_COINS_MAX = 50_000,
		MILESTONE_FRAGMENTS = 5, -- × numéro du palier
		MILESTONE_FRAGMENTS_MAX = 50,
	}),

	INFINITE = table.freeze({
		-- Pièces par élimination au niveau L : KILL_COINS + KILL_COINS_PER_LEVEL_SQ × L², plafonné, × multiplicateur du type
		-- (en L² : une équipe débutante gagne moins qu'en capturant, une équipe avancée garde un revenu utile)
		KILL_COINS = 1,
		KILL_COINS_PER_LEVEL_SQ = 0.01,
		KILL_COINS_MAX = 60,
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
		-- Boss n° r au niveau L : BOSS_COINS + BOSS_COINS_PER_RANK × r + BOSS_COINS_PER_LEVEL_SQ × L², plafonné
		BOSS_COINS = 40,
		BOSS_COINS_PER_RANK = 20,
		BOSS_COINS_PER_LEVEL_SQ = 0.8,
		BOSS_COINS_MAX = 10_000,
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
