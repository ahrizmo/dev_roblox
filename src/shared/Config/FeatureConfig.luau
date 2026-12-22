--!strict
-- Fonctionnalités en travaux (« WIP »). Module PUR (aucune API Roblox) : testé par Lune.
-- Menu en WIP : bouton gardé avec une étiquette, fenêtre fermée partout (menu, comptoirs, autel, liens).
-- Pour rouvrir une fonctionnalité : retirer sa ligne.

local FeatureConfig = {
	-- Clé = id du menu (MenuController.addEntry)
	WIP_MENUS = table.freeze({
		gacha = true, -- Invocation
		pets = true, -- Compagnons (familiers et montures viennent de l'Invocation)
	}) :: { [string]: boolean },
}

function FeatureConfig.isWip(menuId: string): boolean
	return FeatureConfig.WIP_MENUS[menuId] == true
end

return table.freeze(FeatureConfig)
