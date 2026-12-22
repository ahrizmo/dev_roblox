--!strict
-- MonsterLevelLogic : règles du niveau des espèces sur le champ de bataille (pur, testé par la CI).
-- Le serveur décide (BaseService, au mécanicien) ; la fenêtre du mécanicien affiche les mêmes calculs.

local MonsterLevelConfig = require(script.Parent.Parent.Config.MonsterLevelConfig)

local MonsterLevelLogic = {}

-- Niveau valide à partir d'une valeur sauvegardée (absente ou corrompue -> 1)
function MonsterLevelLogic.clampLevel(level: unknown): number
	if typeof(level) ~= "number" or level ~= level then
		return 1
	end
	return math.clamp(math.floor(level), 1, MonsterLevelConfig.LEVEL_MAX)
end

local function capturesTable(rarity: string): { number }
	return MonsterLevelConfig.CAPTURES[rarity] or MonsterLevelConfig.CAPTURES.Common
end

-- Captures cumulées nécessaires pour le niveau suivant (nil au niveau maximal)
function MonsterLevelLogic.nextCaptures(rarity: string, level: number): number?
	if level >= MonsterLevelConfig.LEVEL_MAX then
		return nil
	end
	return capturesTable(rarity)[level + 1]
end

-- Prix en pièces du niveau suivant (nil au niveau maximal)
function MonsterLevelLogic.nextCost(rarity: string, level: number): number?
	if level >= MonsterLevelConfig.LEVEL_MAX then
		return nil
	end
	local base = MonsterLevelConfig.BASE_COST[rarity] or MonsterLevelConfig.BASE_COST.Common
	return math.floor(base * MonsterLevelConfig.COST_GROWTH ^ (level - 1) + 0.5)
end

export type UpgradeCheck = "ok" | "max" | "captures" | "coins"

-- Peut-on passer au niveau suivant ? (captures = compteur du bestiaire de l'espèce)
function MonsterLevelLogic.canUpgrade(rarity: string, level: number, captures: number, coins: number): UpgradeCheck
	local needed = MonsterLevelLogic.nextCaptures(rarity, level)
	local cost = MonsterLevelLogic.nextCost(rarity, level)
	if needed == nil or cost == nil then
		return "max"
	end
	if captures < needed then
		return "captures"
	end
	if coins < cost then
		return "coins"
	end
	return "ok"
end

return table.freeze(MonsterLevelLogic)
