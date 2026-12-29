--!strict
-- MonsterLevelLogic : règles du niveau des espèces sur le champ de bataille (pur, testé par la CI).
-- Le serveur décide (BaseService.grantXp) ; la carte des gains et le Bestiaire affichent les mêmes calculs.

local EconomyConfig = require(script.Parent.Parent.Config.EconomyConfig)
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
-- bonus : part en plus (capture parfaite, EconomyConfig.getPerfectBonus) ; extraBonus : familier et amis. 0 par défaut,
-- additionnés (EconomyConfig.withBonuses).
function MonsterLevelLogic.captureXp(rarity: string, multiplier: unknown, bonus: number?, extraBonus: number?): number
	local base = MonsterLevelConfig.CAPTURE_XP[rarity] or MonsterLevelConfig.CAPTURE_XP.Common
	local factor = if typeof(multiplier) == "number" and multiplier > 0 then multiplier else 1
	return EconomyConfig.withBonuses(base * factor, bonus or 0, extraBonus or 0)
end

-- EXP du niveau suivant (nil au niveau maximal)
function MonsterLevelLogic.nextXp(rarity: string, level: number): number?
	if level >= MonsterLevelConfig.LEVEL_MAX then
		return nil
	end
	local base = MonsterLevelConfig.BASE_XP[rarity] or MonsterLevelConfig.BASE_XP.Common
	return math.floor(base * MonsterLevelConfig.XP_GROWTH ^ (level - 1) + 0.5)
end

-- EXP déjà gagnée dans le niveau en cours, à partir d'une valeur sauvegardée (absente ou corrompue -> 0)
function MonsterLevelLogic.clampProgress(progress: unknown): number
	if typeof(progress) ~= "number" or progress ~= progress or progress == math.huge then
		return 0
	end
	return math.max(0, math.floor(progress))
end

-- Ajoute de l'EXP à une espèce : passe autant de niveaux que possible. Renvoie (niveau, EXP dans ce niveau) ;
-- au niveau maximal, l'EXP en trop est perdue.
function MonsterLevelLogic.addXp(rarity: string, level: number, progress: number, amount: number): (number, number)
	progress += math.max(0, amount)
	local needed = MonsterLevelLogic.nextXp(rarity, level)
	while needed and progress >= needed do
		progress -= needed
		level += 1
		needed = MonsterLevelLogic.nextXp(rarity, level)
	end
	return level, if needed then progress else 0
end

-- Part d'EXP de chacun des `count` monstres posés (au moins 1 si l'EXP n'est pas nulle)
function MonsterLevelLogic.teamShare(xp: number, count: number): number
	if xp <= 0 or count <= 0 then
		return 0
	end
	return math.max(1, math.floor(xp / count + 0.5))
end

return table.freeze(MonsterLevelLogic)
