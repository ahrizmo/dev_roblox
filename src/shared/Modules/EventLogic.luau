--!strict
-- Règles des événements hebdomadaires (pur, sans API Roblox : testé par Lune).

local EventConfig = require(script.Parent.Parent.Config.EventConfig)
local MissionConfig = require(script.Parent.Parent.Config.MissionConfig)

export type EventState = {
	key: string, -- "<id>_<semaine>" : progression de cette édition de l'événement
	progress: number,
	claimedTiers: number, -- paliers réclamés (dans l'ordre)
}

local EventLogic = {}

-- Événement en cours, numéro de la semaine et os.time() de fin.
function EventLogic.current(now: number): (EventConfig.EventDef, number, number)
	local week = math.floor((now - EventConfig.EPOCH) / EventConfig.PERIOD)
	local event = EventConfig.EVENTS[week % #EventConfig.EVENTS + 1]
	local endsAt = EventConfig.EPOCH + (week + 1) * EventConfig.PERIOD
	return event, week, endsAt
end

function EventLogic.keyFor(event: EventConfig.EventDef, week: number): string
	return `{event.id}_{week}`
end

-- Remet la progression à zéro si elle appartient à une autre édition. Renvoie vrai si l'état a changé.
function EventLogic.ensureCurrent(state: EventState, now: number): boolean
	local event, week = EventLogic.current(now)
	local key = EventLogic.keyFor(event, week)
	if state.key == key then
		return false
	end
	state.key = key
	state.progress = 0
	state.claimedTiers = 0
	return true
end

-- La capture compte-t-elle pour l'événement ?
function EventLogic.matches(event: EventConfig.EventDef, rarity: string, streak: number): boolean
	if event.minRarity then
		local need = MissionConfig.RARITY_ORDER[event.minRarity] or 1
		if (MissionConfig.RARITY_ORDER[rarity] or 0) < need then
			return false
		end
	end
	if event.minStreak and streak < event.minStreak then
		return false
	end
	return true
end

-- Pièces en plus pour une capture comptée, à partir de la récompense normale.
function EventLogic.bonusCoins(event: EventConfig.EventDef, baseReward: number): number
	return math.max(0, math.floor(baseReward * event.coinBonus + 0.5))
end

-- Prochain palier réclamable (index), ou nil.
function EventLogic.claimableTier(event: EventConfig.EventDef, state: EventState): number?
	local index = state.claimedTiers + 1
	local tier = event.tiers[index]
	if tier and state.progress >= tier.goal then
		return index
	end
	return nil
end

return table.freeze(EventLogic)
