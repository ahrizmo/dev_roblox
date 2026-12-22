--!strict
-- MonsterLevelConfig : niveau de chaque espèce capturée sur le champ de bataille (1 à LEVEL_MAX). Un niveau s'achète
-- au mécanicien de sa base, en pièces, à condition d'avoir capturé assez d'exemplaires de l'espèce (compteur du
-- bestiaire). Bonus par niveau : BattleConfig.DEFENDER_LEVEL. Module pur (aucune API Roblox), testé par la CI.
-- Réglage : le simulateur (tools/sim/battle_sim) montre jusqu'où tient une composition à chaque niveau.

local BattleConfig = require(script.Parent.BattleConfig)

local MonsterLevelConfig = {}

MonsterLevelConfig.LEVEL_MAX = BattleConfig.DEFENDER_LEVEL.LEVEL_MAX

-- Captures CUMULÉES de l'espèce nécessaires pour être au niveau L (index L ; le niveau 1 = la première capture).
-- Les raretés hautes demandent moins d'exemplaires : elles sont bien plus difficiles à trouver.
MonsterLevelConfig.CAPTURES = table.freeze({
	Common = table.freeze({ 1, 3, 6, 10, 16, 25, 40, 60, 85, 120 }),
	Uncommon = table.freeze({ 1, 3, 5, 8, 12, 18, 28, 40, 55, 75 }),
	Rare = table.freeze({ 1, 2, 4, 6, 9, 13, 19, 27, 36, 48 }),
	Epic = table.freeze({ 1, 2, 3, 5, 7, 10, 14, 19, 25, 32 }),
	Legendary = table.freeze({ 1, 2, 3, 4, 6, 8, 10, 13, 17, 22 }),
	Mythic = table.freeze({ 1, 1, 2, 3, 4, 5, 7, 9, 11, 14 }),
	Secret = table.freeze({ 1, 1, 2, 2, 3, 3, 4, 4, 5, 6 }),
} :: { [string]: { number } })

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
MonsterLevelConfig.COST_GROWTH = 1.5

return table.freeze(MonsterLevelConfig)
