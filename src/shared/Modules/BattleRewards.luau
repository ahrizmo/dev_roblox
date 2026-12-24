--!strict
-- BattleRewards : règles PURES des récompenses du champ de bataille, distinctes par mode (BattleRewardConfig).
-- Le serveur les applique (pièces : CurrencyService, fragments : InventoryService) ; l'interface affiche les mêmes
-- chances de butin rare. Aucune API Roblox : testé automatiquement (Lune, CI). Hasard injecté (rng() dans [0, 1[).

local BattleDifficulty = require(script.Parent.BattleDifficulty)
local BattleRewardConfig = require(script.Parent.Parent.Config.BattleRewardConfig)
local BossConfig = require(script.Parent.Parent.Config.BossConfig)

export type Reward = {
	coins: number,
	fragments: number,
	rare: boolean, -- butin rare tombé
	milestone: number, -- numéro du palier payé (0 = aucun)
}

local CAMPAIGN = BattleRewardConfig.CAMPAIGN
local INFINITE = BattleRewardConfig.INFINITE

local BattleRewards = {}

local function familyOf(id: string): BossConfig.BossFamily?
	return BossConfig.get(id)
end

-- ===== Campagne =====

function BattleRewards.campaignRareChance(wave: number): number
	return math.min(CAMPAIGN.RARE_CHANCE_MAX, CAMPAIGN.RARE_CHANCE + CAMPAIGN.RARE_CHANCE_PER_WAVE * wave)
end

-- Palier de la vague (vague multiple de MILESTONE_EVERY), ou 0
function BattleRewards.campaignMilestone(wave: number): number
	return if wave >= 1 and wave % CAMPAIGN.MILESTONE_EVERY == 0 then wave // CAMPAIGN.MILESTONE_EVERY else 0
end

-- Vague où reprend la campagne après une défaite à la vague `wave` : juste après le dernier palier franchi
-- (défaite aux vagues 1 à 10 -> 1, 11 à 20 -> 11…)
function BattleRewards.checkpointWave(wave: number): number
	local every = CAMPAIGN.MILESTONE_EVERY
	return math.max(0, math.floor(wave) - 1) // every * every + 1
end

-- Récompense du boss de la vague `wave`. milestonesPaid : plus haut palier déjà payé (sauvegardé).
function BattleRewards.campaignBoss(wave: number, family: string, milestonesPaid: number, rng: () -> number): Reward
	local strength = BattleDifficulty.campaignStrength(wave)
	local coins =
		math.min(CAMPAIGN.COINS_MAX, math.floor(CAMPAIGN.COINS_BASE + CAMPAIGN.COINS_PER_WAVE_SQ * strength ^ 2 + 0.5))
	local fragments = 0
	if wave % CAMPAIGN.FRAGMENTS_EVERY == 0 then
		fragments += CAMPAIGN.FRAGMENTS_BASE + wave // 10
	end
	local def = familyOf(family)
	if def then
		coins = math.floor(coins * def.coinMult + 0.5)
		fragments += def.bonusFragments
	end
	local rare = rng() < BattleRewards.campaignRareChance(wave)
	if rare then
		fragments += CAMPAIGN.RARE_FRAGMENTS + 2 * (wave // 10)
	end
	local milestone = BattleRewards.campaignMilestone(wave)
	if milestone > milestonesPaid then
		-- Arrondie à 50 pièces ; selon la force, comme les pièces des vagues
		local prime = math.floor(CAMPAIGN.MILESTONE_COINS * (strength / 10) ^ 2 / 50 + 0.5) * 50
		coins += math.min(CAMPAIGN.MILESTONE_COINS_MAX, prime)
		fragments += math.min(CAMPAIGN.MILESTONE_FRAGMENTS_MAX, CAMPAIGN.MILESTONE_FRAGMENTS * milestone)
	else
		milestone = 0
	end
	return { coins = coins, fragments = fragments, rare = rare, milestone = milestone }
end

-- ===== Infini =====

-- Multiplicateur des gains selon le temps sans action ni déplacement (anti-farm passif)
function BattleRewards.idleMultiplier(idleSeconds: number): number
	return if idleSeconds >= INFINITE.IDLE_AFTER then INFINITE.IDLE_MULT else 1
end

function BattleRewards.infiniteKillCoins(kind: string, level: number): number
	local per = math.min(INFINITE.KILL_COINS_MAX, INFINITE.KILL_COINS + INFINITE.KILL_COINS_PER_LEVEL_SQ * level ^ 2)
	return math.floor(per * (INFINITE.KIND_MULT[kind] or 1) + 0.5)
end

-- Récompense d'une élimination (hors boss) au niveau `level`
function BattleRewards.infiniteKill(kind: string, level: number, idle: boolean, rng: () -> number): Reward
	local coins = BattleRewards.infiniteKillCoins(kind, level)
	local fragments = 0
	if not idle then
		if kind == "Treasure" then
			fragments = INFINITE.TREASURE_FRAGMENTS
		else
			local chance = if kind == "Elite" then INFINITE.ELITE_FRAGMENT_CHANCE else INFINITE.KILL_FRAGMENT_CHANCE
			if rng() < chance then
				fragments = 1
			end
		end
	else
		coins = math.floor(coins * INFINITE.IDLE_MULT)
	end
	return { coins = coins, fragments = fragments, rare = false, milestone = 0 }
end

-- Récompense du boss n° rank vaincu au niveau `level`
function BattleRewards.infiniteBoss(
	rank: number,
	level: number,
	family: string,
	idle: boolean,
	rng: () -> number
): Reward
	local coins = math.min(
		INFINITE.BOSS_COINS_MAX,
		INFINITE.BOSS_COINS
			+ INFINITE.BOSS_COINS_PER_RANK * rank
			+ math.floor(INFINITE.BOSS_COINS_PER_LEVEL_SQ * level ^ 2)
	)
	local fragments = INFINITE.BOSS_FRAGMENTS
	local def = familyOf(family)
	if def then
		coins = math.floor(coins * def.coinMult + 0.5)
		fragments += def.bonusFragments
	end
	local rare = rng() < INFINITE.BOSS_RARE_CHANCE
	if rare then
		fragments += INFINITE.BOSS_RARE_FRAGMENTS
	end
	if idle then
		return { coins = math.floor(coins * INFINITE.IDLE_MULT), fragments = 0, rare = false, milestone = 0 }
	end
	return { coins = coins, fragments = fragments, rare = rare, milestone = 0 }
end

return table.freeze(BattleRewards)
