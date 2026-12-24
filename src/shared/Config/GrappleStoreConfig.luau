--!strict
-- Magasin de grappins (ReplicatedStorage.Shared.Config.GrappleStoreConfig) : un grappin par zone, acheté en pièces.
-- Module PUR (aucune API Roblox), testé par la CI. Les stats sont dans GrappleConfig.
-- Le grappin d'une zone s'achète une fois cette zone débloquée. Il sert aussi de référence à la difficulté de capture
-- de la zone (Modules/CaptureLogic). Le grappin de départ n'est pas en vente : il est donné.

export type Offer = {
	id: string, -- identifiant de GrappleConfig
	zone: string, -- identifiant de ZoneConfig (zone pas encore créée = pas encore en vente)
	zoneName: string, -- nom affiché, y compris tant que la zone n'existe pas
	price: number, -- pièces
	fragments: number, -- ou ce prix en fragments
}

-- Dans l'ordre des zones (docs/progression-plan.md). Prix = ouverture de la zone (500 pour la Forêt, gratuite).
local OFFERS: { Offer } = {
	{ id = "Vine", zone = "EnchantedForest", zoneName = "Forêt enchantée", price = 500, fragments = 50 },
	{ id = "Amber", zone = "DesertMystery", zoneName = "Désert mystérieux", price = 1500, fragments = 120 },
	{ id = "Frost", zone = "FrozenMountains", zoneName = "Montagnes glacées", price = 30000, fragments = 600 },
	{ id = "Ember", zone = "Volcano", zoneName = "Volcan", price = 60000, fragments = 1050 },
	{ id = "Astral", zone = "SkyIslands", zoneName = "Îles célestes", price = 120000, fragments = 1920 },
	{
		id = "Destiny",
		zone = "MysteryDimension",
		zoneName = "Dimension mystérieuse",
		price = 270000,
		fragments = 4320,
	},
}

local GrappleStoreConfig = {
	OFFERS = table.freeze(OFFERS),
	-- CaptureConfig.DIFFICULTIES est réglé pour ce grappin, dans sa zone
	REFERENCE_GRAPPLE = "Vine",
}

function GrappleStoreConfig.getOffer(grappleId: string): Offer?
	for _, offer in OFFERS do
		if offer.id == grappleId then
			return offer
		end
	end
	return nil
end

-- Grappin de référence d'une zone (attribut ZoneId d'un monstre) ; celui de la Forêt si la zone est inconnue.
function GrappleStoreConfig.getZoneGrapple(zoneId: unknown): string
	for _, offer in OFFERS do
		if offer.zone == zoneId then
			return offer.id
		end
	end
	return GrappleStoreConfig.REFERENCE_GRAPPLE
end

return table.freeze(GrappleStoreConfig)
