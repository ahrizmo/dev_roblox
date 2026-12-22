--!strict
-- Règles de la Boutique (pur, sans API Roblox : testé par Lune). Utilisé par le serveur (prix débité) et par
-- l'interface (prix et fin affichés) : l'offre affichée est exactement celle qui est appliquée.
-- L'offre de la semaine est une VRAIE offre limitée : une fois la semaine finie, le style repasse à son prix normal.

local EventConfig = require(script.Parent.Parent.Config.EventConfig)
local PremiumConfig = require(script.Parent.Parent.Config.PremiumConfig)

export type Offer = {
	styleId: string,
	price: number, -- prix réduit, en Étoiles
	endsAt: number, -- heure Unix de fin
}

local ShopLogic = {}

-- Offre en cours à l'heure Unix `now` (même semaine que les événements : lundi 00:00 UTC).
function ShopLogic.weeklyOffer(now: number): Offer
	local week = math.floor((now - EventConfig.EPOCH) / EventConfig.PERIOD)
	local rotation = PremiumConfig.OFFER_ROTATION
	local styleId = rotation[week % #rotation + 1]
	local full = PremiumConfig.STYLES[styleId].directPrice
	return {
		styleId = styleId,
		price = math.floor(full * (100 - PremiumConfig.OFFER_DISCOUNT) / 100),
		endsAt = EventConfig.EPOCH + (week + 1) * EventConfig.PERIOD,
	}
end

-- Prix d'achat direct d'un style à l'heure `now` (réduit s'il est en offre). nil : style inconnu.
function ShopLogic.priceOf(styleId: string, now: number): number?
	local style = PremiumConfig.STYLES[styleId]
	if style == nil then
		return nil
	end
	local offer = ShopLogic.weeklyOffer(now)
	return if offer.styleId == styleId then offer.price else style.directPrice
end

-- « 4 j 19 h », « 3 h 12 min », « 5 min 08 s » (jamais négatif)
function ShopLogic.remainingText(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	if s >= 86400 then
		return `{s // 86400} j {s % 86400 // 3600} h`
	elseif s >= 3600 then
		return `{s // 3600} h {s % 3600 // 60} min`
	end
	return string.format("%d min %02d s", s // 60, s % 60)
end

return table.freeze(ShopLogic)
