--!strict
-- Règles de la Boutique (pur, sans API Roblox : testé par Lune). Utilisé par le serveur (prix débité) et par
-- l'interface (prix affiché). Les cordes ont un prix fixe ; seule offre limitée : le lancement du monstre payant.

local PaidMonster = require(script.Parent.PaidMonster)
local PaidMonsterConfig = require(script.Parent.Parent.Config.PaidMonsterConfig)
local PremiumConfig = require(script.Parent.Parent.Config.PremiumConfig)
local WeightedRandom = require(script.Parent.WeightedRandom)

export type Chest = {
	items: { PremiumConfig.BannerItem }, -- styles encore à obtenir, seuls tirables
	odds: { [string]: number }, -- chance exacte de chacun (absent = déjà possédé)
	price: number, -- prix de CE coffre, en Étoiles
}

local ShopLogic = {}

local function weightOf(item: PremiumConfig.BannerItem): number
	return item.weight
end

-- Prochain coffre du joueur : jamais de doublon. nil = tous les styles sont possédés, plus rien à vendre.
-- Le serveur (tirage, prix débité) et l'interface (chances, prix affiché) appellent cette même fonction.
function ShopLogic.chest(banner: PremiumConfig.Banner, owned: { [string]: boolean }): Chest?
	local items: { PremiumConfig.BannerItem } = {}
	for _, item in banner.items do
		if not owned[item.id] then
			table.insert(items, item)
		end
	end
	if #items == 0 then
		return nil
	end
	local odds: { [string]: number } = {}
	local value = 0
	for index, chance in WeightedRandom.odds(items, weightOf) do
		local id = items[index].id
		odds[id] = chance
		value += chance * PremiumConfig.STYLES[id].directPrice
	end
	local price = value * (100 - PremiumConfig.CHEST_DISCOUNT) / 100
	return { items = items, odds = odds, price = math.max(10, math.floor(price / 10 + 0.5) * 10) }
end

function ShopLogic.openChest(chest: Chest, rng: any): PremiumConfig.BannerItem
	return WeightedRandom.pick(chest.items, weightOf, rng) :: PremiumConfig.BannerItem
end

-- Prix d'achat direct d'un style, en Étoiles. nil : style inconnu ou jamais vendu.
function ShopLogic.priceOf(styleId: string): number?
	local style = PremiumConfig.STYLES[styleId]
	if style == nil or PremiumConfig.isEarned(style) then
		return nil
	end
	return style.directPrice
end

-- Plus forte réduction (%) dont CE joueur peut profiter à l'heure `now`, 0 si aucune : étiquette du bouton Boutique.
-- Un article déjà possédé ne compte pas : l'étiquette n'annonce jamais une offre inutile au joueur.
function ShopLogic.bestDiscount(ownedMonsters: { [string]: boolean }, now: number): number
	if PaidMonster.isLaunchOffer(now) and not ownedMonsters[PaidMonsterConfig.ID] then
		return PaidMonsterConfig.LAUNCH_DISCOUNT
	end
	return 0
end

-- « 4d 19h », « 3h 12m », « 5m 08s » (jamais négatif)
function ShopLogic.remainingText(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	if s >= 86400 then
		return `{s // 86400}d {s % 86400 // 3600}h`
	elseif s >= 3600 then
		return `{s // 3600}h {s % 3600 // 60}m`
	end
	return string.format("%dm %02ds", s // 60, s % 60)
end

return table.freeze(ShopLogic)
