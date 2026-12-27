--!strict
-- Règles des missions du jour et de la semaine (pur, sans API Roblox : testé par Lune).
-- Le serveur appelle ensureCurrent / apply / claim ; le client n'affiche que l'état reçu.

local MissionConfig = require(script.Parent.Parent.Config.MissionConfig)

export type MissionEntry = { id: string, progress: number, claimed: boolean }
type PeriodId = MissionConfig.PeriodId

-- `day` : numéro de la période en cours (jour, ou semaine pour Weekly) ; nom gardé pour les profils sauvegardés
export type MissionState = { day: number, list: { MissionEntry }, bonusClaimed: boolean }

-- Événement de jeu qui peut faire avancer une mission
export type GameEvent = {
	kind: "Capture" | "Pull" | "Wave" | "Upgrade" | "LevelUp",
	rarity: string?, -- Capture
	streak: number?, -- Capture : série atteinte avec cette capture
	perfect: boolean?, -- Capture : aucune erreur sur les touches
	perfectStreak: number?, -- Capture : captures parfaites d'affilée, celle-ci comprise
	mutated: boolean?, -- Capture : monstre muté
	amount: number?, -- Pull : nombre de tirages
}

export type ClaimStatus = "ok" | "badIndex" | "notDone" | "claimed"

-- Ce qu'il reste à faire au joueur pour un type de mission (améliorations avant le niveau maximal…). Absent = sans limite.
export type Limits = { [string]: number }

type Rng = { NextNumber: (self: any) -> number }

local MissionLogic = {}

function MissionLogic.periodIndex(periodId: PeriodId, now: number): number
	local period = MissionConfig.PERIODS[periodId]
	return math.floor((now - period.epoch) / period.length)
end

-- Secondes avant le prochain changement de missions (minuit UTC, ou lundi 00:00 UTC).
function MissionLogic.secondsUntilReset(periodId: PeriodId, now: number): number
	local period = MissionConfig.PERIODS[periodId]
	return period.epoch + (MissionLogic.periodIndex(periodId, now) + 1) * period.length - now
end

-- Aucune mission d'invocation : un œuf demande une quinzaine de captures ou des Robux, et une mission ne doit jamais
-- pousser à payer. (Une mission déjà tirée aujourd'hui reste valable.) Ni mission devenue impossible (grappins au maximum…).
local function isAvailable(def: MissionConfig.MissionDef, limits: Limits?): boolean
	return def.kind ~= "Pull" and def.target <= (if limits then limits[def.kind] or math.huge else math.huge)
end

-- Tire `count` missions d'une période (défaut : toutes) : distinctes, réalisables, au plus une par groupe.
-- `previous` : missions de la période d'avant, écartées tant qu'il en reste d'autres (rotation).
-- `kept` : missions déjà en cours, dont les groupes sont pris.
function MissionLogic.pick(
	periodId: PeriodId,
	rng: Rng,
	previous: { MissionEntry }?,
	limits: Limits?,
	kept: { MissionEntry }?
): { string }
	local period = MissionConfig.PERIODS[periodId]
	local picked: { string } = {}
	local usedGroups: { [string]: boolean } = {}
	local avoided: { [string]: boolean } = {}
	for _, entry in previous or {} do
		avoided[entry.id] = true
	end
	for _, entry in kept or {} do
		local def = MissionConfig.BY_ID[entry.id]
		if def then
			usedGroups[def.group] = true
		end
	end
	for _ = 1, period.count - #(kept or {}) do
		local candidates: { MissionConfig.MissionDef } = {}
		local repeats: { MissionConfig.MissionDef } = {}
		for _, def in period.missions do
			if not usedGroups[def.group] and isAvailable(def, limits) then
				table.insert(if avoided[def.id] then repeats else candidates, def)
			end
		end
		if #candidates == 0 then
			candidates = repeats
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

function MissionLogic.newState(
	periodId: PeriodId,
	index: number,
	rng: Rng,
	previous: { MissionEntry }?,
	limits: Limits?
): MissionState
	local list: { MissionEntry } = {}
	for _, id in MissionLogic.pick(periodId, rng, previous, limits) do
		table.insert(list, { id = id, progress = 0, claimed = false })
	end
	return { day = index, list = list, bonusClaimed = false }
end

-- État valide pour la période en cours ? Sinon (nouveau jour ou nouvelle semaine, liste vide ou mission retirée de la config) : nouvel état.
-- Liste trop courte (le nombre de missions a augmenté depuis le tirage) : complétée, sans toucher à ce qui est fait.
-- Renvoie l'état à garder et vrai s'il a changé.
function MissionLogic.ensureCurrent(
	periodId: PeriodId,
	state: MissionState,
	now: number,
	rng: Rng,
	limits: Limits?
): (MissionState, boolean)
	local index = MissionLogic.periodIndex(periodId, now)
	local valid = state.day == index and #state.list > 0
	if valid then
		for _, entry in state.list do
			if MissionConfig.BY_ID[entry.id] == nil then
				valid = false
				break
			end
		end
	end
	if not valid then
		return MissionLogic.newState(periodId, index, rng, state.list, limits), true
	end
	-- Coffre déjà ouvert : la période est finie, rien à ajouter
	if state.bonusClaimed or #state.list >= MissionConfig.PERIODS[periodId].count then
		return state, false
	end
	local added = MissionLogic.pick(periodId, rng, nil, limits, state.list)
	for _, id in added do
		table.insert(state.list, { id = id, progress = 0, claimed = false })
	end
	return state, #added > 0
end

-- Nouvelle progression d'une mission après un événement (bornée à la cible).
local function progressAfter(def: MissionConfig.MissionDef, current: number, event: GameEvent): number
	local kind = def.kind
	local value = current
	if kind == "Streak" then
		if event.kind == "Capture" then
			value = math.max(value, math.floor(event.streak or 0))
		end
	elseif kind == "PerfectStreak" then
		if event.kind == "Capture" then
			value = math.max(value, math.floor(event.perfectStreak or 0))
		end
	elseif kind == "Pull" then
		if event.kind == "Pull" then
			value += math.max(0, math.floor(event.amount or 1))
		end
	elseif event.kind == "Capture" then
		local need = MissionConfig.RARITY_ORDER[def.minRarity or "Common"] or 1
		local got = MissionConfig.RARITY_ORDER[event.rarity or ""] or 0
		local counts = kind == "Capture"
			or (kind == "CaptureRarity" and got >= need)
			or (kind == "Perfect" and event.perfect == true)
			or (kind == "Mutation" and event.mutated == true)
		value += if counts then 1 else 0
	elseif kind == event.kind then -- Wave, Upgrade, LevelUp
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
	if #state.list == 0 then
		return "notDone"
	end
	for _, entry in state.list do
		if not entry.claimed then
			return "notDone"
		end
	end
	return "ok"
end

-- « Tout réclamer » : missions accomplies, puis le coffre s'il s'ouvre. Note tout comme reçu, renvoie les Étoiles à verser.
function MissionLogic.claimAll(periodId: PeriodId, state: MissionState): number
	local stars = 0
	for index, entry in state.list do
		if MissionLogic.canClaim(state, index) == "ok" then
			entry.claimed = true
			stars += MissionConfig.BY_ID[entry.id].stars
		end
	end
	if MissionLogic.canClaimBonus(state) == "ok" then
		state.bonusClaimed = true
		stars += MissionConfig.PERIODS[periodId].bonusStars
	end
	return stars
end

-- Récompenses à réclamer, coffre compris (pastille du bouton Quêtes)
function MissionLogic.countClaimable(state: MissionState): number
	local count = if MissionLogic.canClaimBonus(state) == "ok" then 1 else 0
	for index in state.list do
		if MissionLogic.canClaim(state, index) == "ok" then
			count += 1
		end
	end
	return count
end

return table.freeze(MissionLogic)
