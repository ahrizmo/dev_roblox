--!strict
-- Économie (ReplicatedStorage.Shared.Config.EconomyConfig) : monnaie et récompenses de capture.
-- Toutes les valeurs sont ici ; le serveur seul les applique (CurrencyService, RewardService).

local EconomyConfig = {
	CURRENCY_NAME = "Coins",
	CURRENCY_ICON = ":coin:",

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

	-- Capture parfaite (aucune erreur sur tous les QTE, final compris) : +25 % de pièces et d'EXP de monstre, puis
	-- +5 % par capture parfaite d'affilée, plafonné à +50 %. S'ajoute au bonus de série (pas de multiplication).
	PERFECT_BONUS_BASE = 0.25,
	PERFECT_BONUS_PER_LEVEL = 0.05,
	PERFECT_BONUS_MAX = 0.5,

	-- Première capture d'une espèce, ou d'une mutation sur cette espèce : gain de base (pièces et EXP) versé en plus
	-- autant de fois. Les deux s'additionnent (espèce jamais vue ET mutée).
	FIRST_SPECIES_BONUS = 1,
	FIRST_MUTATION_BONUS = 1,

	-- Amis Roblox présents sur le même serveur : +5 % de pièces et d'EXP de capture par ami, plafonné à +15 % (3 amis)
	FRIEND_BONUS_PER_FRIEND = 0.05,
	FRIEND_BONUS_MAX = 0.15,

	-- Étoiles des captures (Modules/StarFarm) : 1 par capture réussie, au plus PER_HOUR par heure. BURST = Étoiles
	-- d'avance au plus, pour ne pas pénaliser deux captures rapprochées.
	CAPTURE_STARS = table.freeze({ PER_HOUR = 50, BURST = 3 }),

	-- Plafond de sécurité : aucun gain unique ne peut dépasser ce montant (protège contre un bug de config)
	MAX_SINGLE_GAIN = 5_000_000,
}

-- Bonus d'une capture parfaite. perfectStreak = captures parfaites d'affilée, celle-ci comprise (0 = pas parfaite).
function EconomyConfig.getPerfectBonus(perfectStreak: number): number
	if perfectStreak < 1 then
		return 0
	end
	return math.min(
		EconomyConfig.PERFECT_BONUS_MAX,
		EconomyConfig.PERFECT_BONUS_BASE + (perfectStreak - 1) * EconomyConfig.PERFECT_BONUS_PER_LEVEL
	)
end

-- Bonus de capture pour `count` amis présents sur le serveur
function EconomyConfig.getFriendBonus(count: number): number
	return math.min(EconomyConfig.FRIEND_BONUS_MAX, math.max(0, count) * EconomyConfig.FRIEND_BONUS_PER_FRIEND)
end

-- Part du gain de base versée en plus pour une première capture (0 = rien de nouveau)
function EconomyConfig.getFirstCaptureBonus(newSpecies: boolean, newMutation: boolean): number
	return (if newSpecies then EconomyConfig.FIRST_SPECIES_BONUS else 0)
		+ (if newMutation then EconomyConfig.FIRST_MUTATION_BONUS else 0)
end

-- Gain entier après bonus : tous s'ADDITIONNENT (+25 % et +15 % = +40 %), jamais multipliés entre eux.
-- captureBonus : série et capture parfaite. extraBonus : familier et amis ; il rapporte toujours au moins +1, sinon
-- +3 % ne se verrait jamais sur un petit gain.
function EconomyConfig.withBonuses(base: number, captureBonus: number, extraBonus: number): number
	local without = math.floor(base * (1 + captureBonus) + 0.5)
	if extraBonus <= 0 or base <= 0 then
		return without
	end
	return math.max(without + 1, math.floor(base * (1 + captureBonus + extraBonus) + 0.5))
end

-- Récompense d'une capture (entier). streak = série APRÈS cette capture (1 = première capture d'affilée).
-- zoneMultiplier : multiplicateur de pièces de la zone et de la mutation (1 par défaut). perfectStreak : voir getPerfectBonus.
-- extraBonus : familier et amis (0 par défaut).
function EconomyConfig.getCaptureReward(
	rarity: string,
	streak: number,
	zoneMultiplier: number?,
	perfectStreak: number?,
	extraBonus: number?
): number
	local base = EconomyConfig.CAPTURE_REWARDS[rarity] or EconomyConfig.CAPTURE_REWARDS.Common
	local bonus =
		math.min(EconomyConfig.STREAK_BONUS_MAX, math.max(0, streak - 1) * EconomyConfig.STREAK_BONUS_PER_LEVEL)
	bonus += EconomyConfig.getPerfectBonus(perfectStreak or 0)
	return EconomyConfig.withBonuses(base * (zoneMultiplier or 1), bonus, extraBonus or 0)
end

return table.freeze(EconomyConfig)
