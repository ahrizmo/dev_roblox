--!strict
-- MonsterLevelConfig : niveau de chaque espèce capturée sur le champ de bataille (1 à LEVEL_MAX). Un niveau s'achète
-- au mécanicien de sa base, en pièces ET en EXP de monstre. L'EXP est une réserve commune à toutes les espèces, gagnée
-- à chaque capture : plus le monstre est rare et l'île avancée (SpawnConfig), plus elle est grande. Bonus par niveau : BattleConfig.DEFENDER_LEVEL. Module pur (aucune API Roblox), testé par la CI.
-- Réglage : le simulateur (tools/sim/battle_sim) montre jusqu'où tient une composition à chaque niveau.

local BattleConfig = require(script.Parent.BattleConfig)

local MonsterLevelConfig = {}

MonsterLevelConfig.LEVEL_MAX = BattleConfig.DEFENDER_LEVEL.LEVEL_MAX

-- EXP de monstre gagnée par capture, selon la rareté (× SpawnConfig.xpMultiplier de l'île)
MonsterLevelConfig.CAPTURE_XP = table.freeze({
	Common = 10,
	Uncommon = 20,
	Rare = 40,
	Epic = 80,
	Legendary = 160,
	Mythic = 400,
	Secret = 1500,
} :: { [string]: number })

-- EXP du passage au niveau L + 1 = BASE_XP[rareté] × XP_GROWTH^(L - 1), arrondi
MonsterLevelConfig.BASE_XP = table.freeze({
	Common = 40,
	Uncommon = 60,
	Rare = 100,
	Epic = 160,
	Legendary = 250,
	Mythic = 400,
	Secret = 700,
} :: { [string]: number })
MonsterLevelConfig.XP_GROWTH = 1.5

-- Prix en pièces du passage au niveau L + 1 = BASE_COST[rareté] × COST_GROWTH^(L - 1), arrondi
MonsterLevelConfig.BASE_COST = table.freeze({
	Common = 40,
	Uncommon = 80,
	Rare = 150,
	Epic = 300,
	Legendary = 600,
	Mythic = 1200,
	Secret = 2500,
} :: { [string]: number })
MonsterLevelConfig.COST_GROWTH = 2.1

return table.freeze(MonsterLevelConfig)
