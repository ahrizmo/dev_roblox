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

-- EXP gagnée par une capture (entier). multiplier : palier de l'île ; valeur absente ou invalide -> 1.
-- bonus : part en plus (capture parfaite, EconomyConfig.getPerfectBonus), 0 par défaut.
function MonsterLevelLogic.captureXp(rarity: string, multiplier: unknown, bonus: number?): number
	local base = MonsterLevelConfig.CAPTURE_XP[rarity] or MonsterLevelConfig.CAPTURE_XP.Common
	local factor = if typeof(multiplier) == "number" and multiplier > 0 then multiplier else 1
	return math.floor(base * factor * (1 + (bonus or 0)) + 0.5)
end

-- EXP du niveau suivant (nil au niveau maximal)
function MonsterLevelLogic.nextXp(rarity: string, level: number): number?
	if level >= MonsterLevelConfig.LEVEL_MAX then
		return nil
	end
	local base = MonsterLevelConfig.BASE_XP[rarity] or MonsterLevelConfig.BASE_XP.Common
	return math.floor(base * MonsterLevelConfig.XP_GROWTH ^ (level - 1) + 0.5)
end

-- Prix en pièces du niveau suivant (nil au niveau maximal)
function MonsterLevelLogic.nextCost(rarity: string, level: number): number?
	if level >= MonsterLevelConfig.LEVEL_MAX then
		return nil
	end
	local base = MonsterLevelConfig.BASE_COST[rarity] or MonsterLevelConfig.BASE_COST.Common
	return math.floor(base * MonsterLevelConfig.COST_GROWTH ^ (level - 1) + 0.5)
end

export type UpgradeCheck = "ok" | "max" | "xp" | "coins"

-- Peut-on passer au niveau suivant ? (xp = réserve d'EXP de monstre du joueur)
function MonsterLevelLogic.canUpgrade(rarity: string, level: number, xp: number, coins: number): UpgradeCheck
	local needed = MonsterLevelLogic.nextXp(rarity, level)
	local cost = MonsterLevelLogic.nextCost(rarity, level)
	if needed == nil or cost == nil then
		return "max"
	end
	if xp < needed then
		return "xp"
	end
	if coins < cost then
		return "coins"
	end
	return "ok"
end

return table.freeze(MonsterLevelLogic)
