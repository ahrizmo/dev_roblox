--!strict
-- GachaLogic : règles du tirage (pool, probabilités exactes, pity). Module PUR, testé automatiquement (Lune, CI).
-- Le serveur tire avec `draw` ; l'interface affiche `odds` : les deux utilisent `poolFor` + WeightedRandom,
-- donc les probabilités affichées sont exactement celles appliquées.

local WeightedRandom = require(script.Parent.WeightedRandom)

export type Item = {
	id: string,
	rarity: string,
	weight: number,
}

export type Banner = {
	items: { Item },
	pity: { threshold: number, rarities: { [string]: boolean } },
}

-- Générateur aléatoire : un objet Random de Roblox, ou n'importe quel objet ayant NextNumber() (tests).
export type Rng = { NextNumber: (self: any) -> number }

local GachaLogic = {}

local function weightOf(item: Item): number
	return item.weight
end

-- Vrai si le prochain tirage est garanti (pity atteint).
function GachaLogic.isPityDraw(banner: Banner, pityCount: number): boolean
	return pityCount >= banner.pity.threshold - 1
end

-- Objets tirables au prochain tirage : tous, ou seulement les raretés garanties si le pity est atteint.
function GachaLogic.poolFor(banner: Banner, pityCount: number): { Item }
	if not GachaLogic.isPityDraw(banner, pityCount) then
		return banner.items
	end
	local pool = {}
	for _, item in banner.items do
		if banner.pity.rarities[item.rarity] then
			table.insert(pool, item)
		end
	end
	return if #pool > 0 then pool else banner.items
end

-- Probabilités exactes du prochain tirage, objet par objet (clé = id ; 0 si l'objet n'est pas tirable).
function GachaLogic.odds(banner: Banner, pityCount: number): { [string]: number }
	local pool = GachaLogic.poolFor(banner, pityCount)
	local probabilities = WeightedRandom.odds(pool, weightOf)
	local result: { [string]: number } = {}
	for _, item in banner.items do
		result[item.id] = 0
	end
	for index, item in pool do
		result[item.id] = probabilities[index]
	end
	return result
end

-- Nouveau compteur de pity après avoir obtenu `item`.
function GachaLogic.nextPity(banner: Banner, pityCount: number, item: Item): number
	return if banner.pity.rarities[item.rarity] then 0 else pityCount + 1
end

-- Un tirage. Renvoie l'objet obtenu et le nouveau compteur de pity.
function GachaLogic.draw(banner: Banner, pityCount: number, rng: Rng): (Item, number)
	local pool = GachaLogic.poolFor(banner, pityCount)
	local item = WeightedRandom.pick(pool, weightOf, rng :: any) :: Item
	return item, GachaLogic.nextPity(banner, pityCount, item)
end

return table.freeze(GachaLogic)
