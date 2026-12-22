--!strict
-- SpawnLogic : poids d'apparition des monstres d'une île (pur, testé par la CI). Le serveur tire avec `weights`
-- (MonsterService) et le bestiaire affiche `odds` : même calcul, donc chances affichées = chances réelles.

local SpawnConfig = require(script.Parent.Parent.Config.SpawnConfig)
local WeightedRandom = require(script.Parent.WeightedRandom)

export type Entry = { id: string, rarity: string }

local SpawnLogic = {}

-- Poids de chaque monstre (id -> poids) : le poids de sa rareté, partagé entre les monstres de cette rareté.
function SpawnLogic.weights(monsters: { Entry }, tier: SpawnConfig.TierDef): { [string]: number }
	local count: { [string]: number } = {}
	for _, monster in monsters do
		count[monster.rarity] = (count[monster.rarity] or 0) + 1
	end
	local result: { [string]: number } = {}
	for _, monster in monsters do
		result[monster.id] = (tier.rarityWeights[monster.rarity] or 0) / count[monster.rarity]
	end
	return result
end

-- Chance exacte (0..1) de chaque monstre (id -> chance) à chaque apparition sur l'île.
function SpawnLogic.odds(monsters: { Entry }, tier: SpawnConfig.TierDef): { [string]: number }
	local weights = SpawnLogic.weights(monsters, tier)
	local list = WeightedRandom.odds(monsters, function(monster: Entry): number
		return weights[monster.id]
	end)
	local result: { [string]: number } = {}
	for index, monster in monsters do
		result[monster.id] = list[index]
	end
	return result
end

return table.freeze(SpawnLogic)
