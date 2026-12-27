--!strict
-- BaseLogic : règles des bases individuelles (niveaux, socles débloqués, coût, monstres posés sauvegardés).
-- Pur (aucune API Roblox) : utilisé par BaseService et BattleService côté serveur, par l'interface côté client,
-- et testé par la CI (tests/run.luau).

local BaseConfig = require(script.Parent.Parent.Config.BaseConfig)

local BaseLogic = {}

-- "wave" : ce niveau ne s'achète pas, la Campagne le donne (BaseConfig.FREE_WAVE)
export type UpgradeCheck = "ok" | "max" | "funds" | "wave"

-- Niveau entier borné (donnée corrompue -> niveau de départ)
function BaseLogic.clampLevel(level: unknown): number
	if typeof(level) ~= "number" or level ~= level then
		return BaseConfig.START_LEVEL
	end
	return math.clamp(math.floor(level), 1, BaseConfig.MAX_LEVEL)
end

function BaseLogic.slotsFor(level: unknown): number
	return BaseLogic.clampLevel(level)
end

function BaseLogic.isSlotUnlocked(level: unknown, slot: unknown): boolean
	return typeof(slot) == "number" and slot % 1 == 0 and slot >= 1 and slot <= BaseLogic.slotsFor(level)
end

-- Niveau de la base avec le socle offert par la Campagne (jamais en baisse)
function BaseLogic.withFreeLevel(level: unknown, bestWave: number): number
	local current = BaseLogic.clampLevel(level)
	return if bestWave >= BaseConfig.FREE_WAVE then math.max(current, BaseConfig.FREE_LEVEL) else current
end

-- Prix du niveau suivant, nil au niveau maximal ou si la Campagne l'offre
function BaseLogic.nextCost(level: unknown): number?
	local current = BaseLogic.clampLevel(level)
	if current >= BaseConfig.MAX_LEVEL then
		return nil
	end
	return BaseConfig.UPGRADE_COST[current + 1]
end

function BaseLogic.canUpgrade(level: unknown, coins: number): UpgradeCheck
	local cost = BaseLogic.nextCost(level)
	if cost == nil then
		return if BaseLogic.clampLevel(level) >= BaseConfig.MAX_LEVEL then "max" else "wave"
	end
	return if coins >= cost then "ok" else "funds"
end

-- Monstres posés sauvegardés (clé = numéro du socle en texte) : ne garde que les socles débloqués, les espèces
-- possédées et une seule fois chaque espèce (même règle que la pose).
function BaseLogic.sanitizePlacements(
	placements: { [string]: string },
	level: unknown,
	owned: { [string]: boolean }
): { [number]: string }
	local out: { [number]: string } = {}
	local used: { [string]: boolean } = {}
	for slot = 1, BaseLogic.slotsFor(level) do
		local id = placements[tostring(slot)]
		if typeof(id) == "string" and owned[id] and not used[id] then
			out[slot] = id
			used[id] = true
		end
	end
	return out
end

return table.freeze(BaseLogic)
