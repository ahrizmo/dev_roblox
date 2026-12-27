--!strict
-- Récompenses du champ de bataille (ReplicatedStorage.Shared.Config.BattleRewardConfig), distinctes par mode :
-- - Campagne : récompense la progression (chaque boss vaincu, et surtout une prime unique à chaque palier de vagues
--   jamais atteint).
-- - Infini : récompense le temps passé (chaque élimination, les élites, les boss), plafonné par élimination.
-- Ressources, sans hasard : pièces (CurrencyService) ; Étoiles aux paliers de niveau de l'Infini (PremiumGachaService.grantStars).
-- Module PUR (aucune API Roblox) : chargé par les tests Lune.

local BattleRewardConfig = {
	CAMPAIGN = table.freeze({
		-- Vague de force f (CampaignConfig.DIFFICULTY) : COINS_BASE + COINS_PER_WAVE_SQ × f² pièces, plafonné (en f² : les captures restent la
		-- première source de pièces au début, et la Campagne compte encore dans les derniers mondes)
		COINS_BASE = 20,
		COINS_PER_WAVE_SQ = 0.6,
		COINS_MAX = 10_000,
		-- Prime de palier (une seule fois par palier, sauvegardée) : vague multiple de MILESTONE_EVERY jamais validée
		MILESTONE_EVERY = 10,
		MILESTONE_COINS = 500, -- × (force de la vague / 10) au carré
		MILESTONE_COINS_MAX = 50_000,
	}),

	INFINITE = table.freeze({
		-- Pièces par élimination au rang R : KILL_COINS + KILL_COINS_PER_LEVEL_SQ × R², plafonné, × multiplicateur du type
		-- (en R² : une équipe débutante gagne moins qu'en capturant, une équipe avancée garde un revenu utile).
		-- R suit la force du niveau (BattleRewards.infiniteRank), puis monte de CHAOS_RANK par niveau du Chaos.
		CHAOS_RANK = 0.5,
		KILL_COINS = 1,
		KILL_COINS_PER_LEVEL_SQ = 0.004,
		KILL_COINS_MAX = 60,
		KIND_MULT = table.freeze({
			Treasure = 25,
			-- Morceaux et sujets d'un autre ennemi
			RedMini = 0.25,
			ShardHalf = 0.25,
			Courtier = 0.25,
		} :: { [string]: number }), -- type absent : 1
		CHAMPION_MULT = 5,
		-- Boss n° r au rang R : BOSS_COINS + BOSS_COINS_PER_RANK × r + BOSS_COINS_PER_LEVEL_SQ × R², plafonné
		BOSS_COINS = 40,
		BOSS_COINS_PER_RANK = 20,
		BOSS_COINS_PER_LEVEL_SQ = 0.25,
		BOSS_COINS_MAX = 10_000,
		-- Anti-farm passif : sans aucune action ni déplacement pendant IDLE_AFTER secondes, gains × IDLE_MULT
		-- jusqu'au prochain signe de vie.
		IDLE_AFTER = 1_800,
		IDLE_MULT = 0.25,
		-- Étoiles : une seule fois par palier de STAR_EVERY niveaux, en battant un boss à ce niveau ou plus haut (le niveau
		-- de départ suit l'équipe : sans boss à battre, lancer une partie suffirait). Palier n° k : STAR_BASE +
		-- STAR_STEP × (k - 1), plafonné : 135 Étoiles en tout jusqu'au niveau 120.
		STAR_EVERY = 20,
		STAR_BASE = 10,
		STAR_STEP = 5,
		STAR_MAX = 50,
		CREDIT_INTERVAL = 3, -- les pièces des éliminations sont versées par paquets toutes les … secondes
	}),
}

return table.freeze(BattleRewardConfig)
