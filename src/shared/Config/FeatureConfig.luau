--!strict
-- Fonctionnalités en travaux (« WIP »). Module PUR (aucune API Roblox) : testé par Lune.
-- Menu en WIP : bouton gardé avec une étiquette, fenêtre fermée partout (menu, comptoirs, autel, liens).
-- Pour rouvrir une fonctionnalité : retirer sa ligne.

local FeatureConfig = {
	-- Clé = id du menu (MenuController.addEntry)
	WIP_MENUS = table.freeze({}) :: { [string]: boolean },
	-- Montures : fermées tant que leurs modèles 3D n'existent pas (onglets masqués, demandes refusées par le serveur)
	MOUNTS_OPEN = false,
}

-- Œuf d'invocation ouvert aux joueurs ? (kind : GachaConfig.BannerDef.kind)
function FeatureConfig.isSummonOpen(kind: string): boolean
	return kind ~= "Mount" or FeatureConfig.MOUNTS_OPEN
end

function FeatureConfig.isWip(menuId: string): boolean
	return FeatureConfig.WIP_MENUS[menuId] == true
end

return table.freeze(FeatureConfig)
