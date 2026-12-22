--!strict
-- Règles des missions quotidiennes (pur, sans API Roblox : testé par Lune).
-- Le serveur appelle ensureCurrent / apply / claim ; le client n'affiche que l'état reçu.

local FeatureConfig = require(script.Parent.Parent.Config.FeatureConfig)
local MissionConfig = require(script.Parent.Parent.Config.MissionConfig)

export type MissionEntry = { id: string, progress: number, claimed: boolean }
export type MissionState = { day: number, list: { MissionEntry }, bonusClaimed: boolean }

-- Événement de jeu qui peut faire avancer une mission
export type GameEvent = {
	kind: "Capture" | "Pull" | "Wave" | "Upgrade",
	rarity: string?, -- Capture
	streak: number?, -- Capture : série atteinte avec cette capture
	amount: number?, -- Pull : nombre de tirages
}

export type ClaimStatus = "ok" | "badIndex" | "notDone" | "claimed"

type Rng = { NextNumber: (self: any) -> number }

local MissionLogic = {}

function MissionLogic.dayIndex(now: number): number
	return math.floor(now / MissionConfig.RESET_PERIOD)
end

-- Secondes avant le prochain changement de missions (minuit UTC).
function MissionLogic.secondsUntilReset(now: number): number
	return (MissionLogic.dayIndex(now) + 1) * MissionConfig.RESET_PERIOD - now
end

-- Une mission d'invocation est impossible tant que l'Invocation est en travaux.
local function isAvailable(def: MissionConfig.MissionDef): boolean
	return not (def.kind == "Pull" and FeatureConfig.isWip("gacha"))
end

-- Tire DAILY_COUNT missions distinctes et réalisables, au plus une par groupe.
function MissionLogic.pickDaily(rng: Rng): { string }
	local picked: { string } = {}
	local usedGroups: { [string]: boolean } = {}
	for _ = 1, MissionConfig.DAILY_COUNT do
		local candidates: { MissionConfig.MissionDef } = {}
		for _, def in MissionConfig.MISSIONS do
			if not usedGroups[def.group] and isAvailable(def) then
				table.insert(candidates, def)
			end
		end
		if #candidates == 0 then
			break
		end
		local index = math.clamp(math.floor(rng:NextNumber() * #candidates) + 1, 1, #candidates)
		local def = candidates[index]
		usedGroups[def.group] = true
		table.insert(picked, def.id)
	end
	return picked
end

function MissionLogic.newState(day: number, rng: Rng): MissionState
	local list: { MissionEntry } = {}
	for _, id in MissionLogic.pickDaily(rng) do
		table.insert(list, { id = id, progress = 0, claimed = false })
	end
	return { day = day, list = list, bonusClaimed = false }
end

-- État valide pour aujourd'hui ? Sinon (nouveau jour, liste vide ou mission retirée de la config) : nouvel état.
-- Renvoie l'état à garder et vrai s'il a été remplacé.
function MissionLogic.ensureCurrent(state: MissionState, now: number, rng: Rng): (MissionState, boolean)
	local day = MissionLogic.dayIndex(now)
	local valid = state.day == day and #state.list == MissionConfig.DAILY_COUNT
	if valid then
		for _, entry in state.list do
			if MissionConfig.BY_ID[entry.id] == nil then
				valid = false
				break
			end
		end
	end
	if valid then
		return state, false
	end
	return MissionLogic.newState(day, rng), true
end

-- Nouvelle progression d'une mission après un événement (bornée à la cible).
local function progressAfter(def: MissionConfig.MissionDef, current: number, event: GameEvent): number
	local kind = def.kind
	local value = current
	if event.kind == "Capture" then
		if kind == "Capture" then
			value += 1
		elseif kind == "CaptureRarity" then
			local need = MissionConfig.RARITY_ORDER[def.minRarity or "Common"] or 1
			local got = MissionConfig.RARITY_ORDER[event.rarity or ""] or 0
			if got >= need then
				value += 1
			end
		elseif kind == "Streak" then
			value = math.max(value, math.floor(event.streak or 0))
		end
	elseif event.kind == "Pull" and kind == "Pull" then
		value += math.max(0, math.floor(event.amount or 1))
	elseif (event.kind == "Wave" or event.kind == "Upgrade") and kind == event.kind then
		value += 1
	end
	return math.min(value, def.target)
end

-- Applique un événement. Renvoie les identifiants des missions qui viennent d'être accomplies.
function MissionLogic.apply(state: MissionState, event: GameEvent): ({ string }, boolean)
	local completed: { string } = {}
	local changed = false
	for _, entry in state.list do
		local def = MissionConfig.BY_ID[entry.id]
		if def and not entry.claimed and entry.progress < def.target then
			local value = progressAfter(def, entry.progress, event)
			if value ~= entry.progress then
				changed = true
				entry.progress = value
				if value >= def.target then
					table.insert(completed, def.id)
				end
			end
		end
	end
	return completed, changed
end

function MissionLogic.canClaim(state: MissionState, index: unknown): ClaimStatus
	if typeof(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > #state.list then
		return "badIndex"
	end
	local entry = state.list[index]
	local def = MissionConfig.BY_ID[entry.id]
	if def == nil then
		return "badIndex"
	end
	if entry.claimed then
		return "claimed"
	end
	if entry.progress < def.target then
		return "notDone"
	end
	return "ok"
end

function MissionLogic.canClaimBonus(state: MissionState): ClaimStatus
	if state.bonusClaimed then
		return "claimed"
	end
	if #state.list < MissionConfig.DAILY_COUNT then
		return "notDone"
	end
	for _, entry in state.list do
		if not entry.claimed then
			return "notDone"
		end
	end
	return "ok"
end

return table.freeze(MissionLogic)
