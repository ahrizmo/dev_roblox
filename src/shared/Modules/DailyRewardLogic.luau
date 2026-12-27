--!strict
-- Règles des récompenses de connexion (pur, sans API Roblox : testé par Lune). Le serveur appelle claim ; le client
-- n'affiche que l'état reçu.

local DailyRewardConfig = require(script.Parent.Parent.Config.DailyRewardConfig)
local MissionLogic = require(script.Parent.MissionLogic)

-- `claimed` : récompenses reçues depuis toujours ; `day` : dernier jour réclamé (numéro du jour UTC)
export type State = { claimed: number, day: number }

local DailyRewardLogic = {}

local DAYS = DailyRewardConfig.DAYS

local function count(state: State): number
	local value = state.claimed
	return if value == value and value > 0 then math.floor(value) else 0
end

-- Une réclamation par jour UTC. (`>` : une horloge qui recule ne redonne rien.)
function DailyRewardLogic.canClaim(state: State, now: number): boolean
	return MissionLogic.periodIndex("Daily", now) > state.day
end

-- Place dans le calendrier (1 à #DAYS) de la prochaine récompense
function DailyRewardLogic.nextIndex(state: State): number
	return count(state) % #DAYS + 1
end

-- Récompenses déjà reçues dans le tour affiché. Le tour fini reste affiché en entier jusqu'au jour suivant.
function DailyRewardLogic.doneInCycle(state: State, now: number): number
	local done = count(state) % #DAYS
	return if done == 0 and count(state) > 0 and not DailyRewardLogic.canClaim(state, now) then #DAYS else done
end

-- Récompense d'une place du calendrier : le monstre déjà possédé devient des Étoiles.
function DailyRewardLogic.rewardAt(index: number, ownsMonster: boolean): DailyRewardConfig.DailyReward
	local reward = DAYS[index]
	if reward.monster and ownsMonster then
		return { stars = reward.stars + DailyRewardConfig.FINAL_REPEAT_STARS, eggs = reward.eggs, monster = false }
	end
	return reward
end

-- Note la réclamation du jour dans `state` et renvoie la récompense à verser ; nil = déjà réclamée.
function DailyRewardLogic.claim(state: State, now: number, ownsMonster: boolean): DailyRewardConfig.DailyReward?
	if not DailyRewardLogic.canClaim(state, now) then
		return nil
	end
	local reward = DailyRewardLogic.rewardAt(DailyRewardLogic.nextIndex(state), ownsMonster)
	state.claimed = count(state) + 1
	state.day = MissionLogic.periodIndex("Daily", now)
	return reward
end

return table.freeze(DailyRewardLogic)
