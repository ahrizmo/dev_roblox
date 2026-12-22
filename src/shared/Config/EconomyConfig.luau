--!strict
-- Économie (ReplicatedStorage.Shared.Config.EconomyConfig) : monnaie et récompenses de capture.
-- Toutes les valeurs sont ici ; le serveur seul les applique (CurrencyService, RewardService).

local EconomyConfig = {
	CURRENCY_NAME = "Pièces",
	CURRENCY_ICON = "💰",

	-- Pièces gagnées par capture, selon la rareté du monstre (× ZoneConfig.coinMultiplier de sa zone)
	CAPTURE_REWARDS = table.freeze({
		Common = 10,
		Uncommon = 25,
		Rare = 60,
		Epic = 150,
		Legendary = 250,
		Mythic = 400,
		Secret = 1500,
	} :: { [string]: number }),

	-- Bonus de série : +5 % par capture d'affilée (à partir de la 2e), plafonné à +50 %
	STREAK_BONUS_PER_LEVEL = 0.05,
	STREAK_BONUS_MAX = 0.5,

	-- Plafond de sécurité : aucun gain unique ne peut dépasser ce montant (protège contre un bug de config)
	MAX_SINGLE_GAIN = 1_000_000,
}

-- Récompense d'une capture (entier). streak = série APRÈS cette capture (1 = première capture d'affilée).
-- zoneMultiplier : multiplicateur de pièces de la zone du monstre (1 par défaut).
function EconomyConfig.getCaptureReward(rarity: string, streak: number, zoneMultiplier: number?): number
	local base = EconomyConfig.CAPTURE_REWARDS[rarity] or EconomyConfig.CAPTURE_REWARDS.Common
	local bonus =
		math.min(EconomyConfig.STREAK_BONUS_MAX, math.max(0, streak - 1) * EconomyConfig.STREAK_BONUS_PER_LEVEL)
	return math.floor(base * (1 + bonus) * (zoneMultiplier or 1) + 0.5)
end

return table.freeze(EconomyConfig)
