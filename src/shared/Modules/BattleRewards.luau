--!strict
-- BattleRewards : règles PURES des récompenses du champ de bataille, distinctes par mode (BattleRewardConfig).
-- Le serveur les applique (CurrencyService). Sans hasard. Aucune API Roblox : testé automatiquement (Lune, CI).

local BattleDifficulty = require(script.Parent.BattleDifficulty)
local BattleRewardConfig = require(script.Parent.Parent.Config.BattleRewardConfig)
local BossConfig = require(script.Parent.Parent.Config.BossConfig)
local CampaignConfig = require(script.Parent.Parent.Config.CampaignConfig)

export type Reward = {
	coins: number,
	milestone: number, -- numéro du palier payé (0 = aucun)
}

local CAMPAIGN = BattleRewardConfig.CAMPAIGN
local INFINITE = BattleRewardConfig.INFINITE

local BattleRewards = {}

local function familyOf(id: string): BossConfig.BossFamily?
	return BossConfig.get(id)
end

-- ===== Campagne =====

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

-- Dernière vague accessible avec `openZones` mondes débloqués à la suite (ZoneConfig.countOpen) : chaque monde ouvre les siennes
function BattleRewards.lastOpenWave(openZones: number): number
	return math.min(CampaignConfig.LAST_WAVE, math.max(1, openZones) * CampaignConfig.WAVES_PER_ZONE)
end

-- Vague à jouer d'après la sauvegarde. Au-delà de la dernière vague accessible (Campagne terminée, ou monde suivant
-- pas encore débloqué) : les dernières vagues accessibles se rejouent.
function BattleRewards.playableWave(saved: number, openZones: number): number
	local wave, last = math.max(1, math.floor(saved)), BattleRewards.lastOpenWave(openZones)
	return if wave > last then BattleRewards.checkpointWave(last) else wave
end

-- Récompense du boss de la vague `wave`. milestonesPaid : plus haut palier déjà payé (sauvegardé).
function BattleRewards.campaignBoss(wave: number, family: string, milestonesPaid: number): Reward
	local strength = BattleDifficulty.campaignStrength(wave)
	local coins =
		math.min(CAMPAIGN.COINS_MAX, math.floor(CAMPAIGN.COINS_BASE + CAMPAIGN.COINS_PER_WAVE_SQ * strength ^ 2 + 0.5))
	local def = familyOf(family)
	if def then
		coins = math.floor(coins * def.coinMult + 0.5)
	end
	local milestone = BattleRewards.campaignMilestone(wave)
	if milestone > milestonesPaid then
		-- Arrondie à 50 pièces ; selon la force, comme les pièces des vagues
		local prime = math.floor(CAMPAIGN.MILESTONE_COINS * (strength / 10) ^ 2 / 50 + 0.5) * 50
		coins += math.min(CAMPAIGN.MILESTONE_COINS_MAX, prime)
	else
		milestone = 0
	end
	return { coins = coins, milestone = milestone }
end

-- ===== Infini =====

-- Multiplicateur des gains selon le temps sans action ni déplacement (anti-farm passif)
function BattleRewards.idleMultiplier(idleSeconds: number): number
	return if idleSeconds >= INFINITE.IDLE_AFTER then INFINITE.IDLE_MULT else 1
end

-- Rang des gains au niveau `level` : 0 au niveau 1, environ 67 à la fin de la Campagne, puis CHAOS_RANK par niveau
function BattleRewards.infiniteRank(level: number): number
	return (BattleDifficulty.infiniteStrength(level) - 1) / 0.8
		+ math.max(0, level - CampaignConfig.LAST_WAVE) * INFINITE.CHAOS_RANK
end

function BattleRewards.infiniteKillCoins(kind: string, level: number, champion: boolean?): number
	local rank = BattleRewards.infiniteRank(level)
	local per = math.min(INFINITE.KILL_COINS_MAX, INFINITE.KILL_COINS + INFINITE.KILL_COINS_PER_LEVEL_SQ * rank ^ 2)
	local mult = (INFINITE.KIND_MULT[kind] or 1) * (if champion then INFINITE.CHAMPION_MULT else 1)
	return math.floor(per * mult + 0.5)
end

-- Récompense d'une élimination (hors boss) au niveau `level`
function BattleRewards.infiniteKill(kind: string, level: number, idle: boolean, champion: boolean?): Reward
	local coins = BattleRewards.infiniteKillCoins(kind, level, champion)
	if idle then
		coins = math.floor(coins * INFINITE.IDLE_MULT)
	end
	return { coins = coins, milestone = 0 }
end

-- Récompense du boss n° rank vaincu au niveau `level`
function BattleRewards.infiniteBoss(rank: number, level: number, family: string, idle: boolean): Reward
	local coins = math.min(
		INFINITE.BOSS_COINS_MAX,
		INFINITE.BOSS_COINS
			+ INFINITE.BOSS_COINS_PER_RANK * rank
			+ math.floor(INFINITE.BOSS_COINS_PER_LEVEL_SQ * BattleRewards.infiniteRank(level) ^ 2)
	)
	local def = familyOf(family)
	if def then
		coins = math.floor(coins * def.coinMult + 0.5)
	end
	if idle then
		coins = math.floor(coins * INFINITE.IDLE_MULT)
	end
	return { coins = coins, milestone = 0 }
end

-- Étoiles du palier n° k (k = 1 : niveau STAR_EVERY)
local function starsOf(milestone: number): number
	return math.min(INFINITE.STAR_MAX, INFINITE.STAR_BASE + INFINITE.STAR_STEP * (milestone - 1))
end

-- Boss vaincu au niveau `level` : Étoiles des paliers franchis et jamais payés, et nouveau nombre de paliers payés
function BattleRewards.infiniteStars(level: number, paid: number): (number, number)
	local reached = math.max(paid, math.floor(level) // INFINITE.STAR_EVERY)
	local stars = 0
	for milestone = paid + 1, reached do
		stars += starsOf(milestone)
	end
	return stars, reached
end

-- Prochain palier : niveau à atteindre et Étoiles (affichage)
function BattleRewards.nextInfiniteStars(paid: number): (number, number)
	return (paid + 1) * INFINITE.STAR_EVERY, starsOf(paid + 1)
end

return table.freeze(BattleRewards)
