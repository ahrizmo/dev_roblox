--!strict
-- MonsterLevelConfig : niveau de chaque espèce capturée sur le champ de bataille (1 à LEVEL_MAX). Les niveaux montent
-- TOUT SEULS avec l'EXP, sans rien payer. À chaque capture, l'EXP va en entier à l'espèce capturée, et une 2e fois,
-- partagée à parts égales, aux monstres posés sur la base du joueur. Plus le monstre est rare et l'île avancée
-- (SpawnConfig), plus elle est grande. Bonus par niveau : BattleConfig.DEFENDER_LEVEL.
-- Module pur (aucune API Roblox), testé par la CI.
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
MonsterLevelConfig.XP_GROWTH = 1.8

return table.freeze(MonsterLevelConfig)
