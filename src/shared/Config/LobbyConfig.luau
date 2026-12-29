--!strict
-- Lobby de spawn : le « camp des chasseurs » (ReplicatedStorage.Shared.Config.LobbyConfig).
-- Place ronde où les joueurs apparaissent : portails vers les zones, autel d'invocation, tableau des meilleurs.
-- C'est une ZONE SÛRE : aucun monstre (ils restent dans leur zone), le grappin y est rangé et ne peut pas tirer.

local ZoneConfig = require(script.Parent.ZoneConfig)

export type PortalDef = {
	zoneId: string,
	angle: number, -- position sur le cercle des portails, en degrés (0 = nord, vers -Z ; 90 = est, vers +X)
}

local LobbyConfig = {
	CENTER = Vector3.new(0, 0.2, 48), -- centre du sol du camp
	RADIUS = 34, -- rayon de la place (et de la zone sûre)
	PORTAL_RING = 24, -- distance des portails au centre
	SPAWN_OFFSET = Vector3.new(0, 0, 14), -- point d'apparition, relatif au centre (au sud, face au nord)

	PORTALS = {
		{ zoneId = "EnchantedForest", angle = -25 },
		{ zoneId = "DesertMystery", angle = 30 },
	} :: { PortalDef },

	-- Nouvelle map (chantier « Map », construite à la main dans Workspace.Map) : emprise du hub au sol, qui sert
	-- de zone sûre (spawn, champ de bataille, portails, boutiques, arène des boss : aucun monstre à capturer).
	-- Port-Écaille (tortue géante : carapace X ±210, nageoires X ±350, tête jusqu'à Z 420) + îlot des bases
	-- (jusqu'à Z -560) + pont vers la Dimension (jusqu'à X 580).
	HUB_AREA = table.freeze({ minX = -370, maxX = 585, minZ = -560, maxZ = 440, maxY = 100 }), -- Z −560 : fond des bases

	-- Comptoirs des boutiques de la nouvelle map (tag ShopCounter) : clé = ShopId, ou "ShopId:Wing" pour un
	-- bâtiment à deux comptoirs. menu = fenêtre ouverte côté client (MenuController) ; textes de l'invite.
	SHOP_COUNTERS = table.freeze({
		GrappleStore = { menu = "grappleStore", actionText = "Browse", objectText = "Grapple Shop" },
		Upgrades = { menu = "upgrades", actionText = "Upgrade", objectText = "Workshop" },
		["Summoning:Free"] = { menu = "gacha", actionText = "Summon", objectText = "Summon" },
		["Summoning:Premium"] = { menu = "shop", actionText = "Shop", objectText = "Star Summon" },
		Cosmetics = { menu = "cosmetics", actionText = "Browse", objectText = "Cosmetic Shop" },
		Missions = { menu = "missions", actionText = "Missions", objectText = "Mission Office" },
		["Missions:Login"] = { menu = "missions", actionText = "View", objectText = "Chrono-Kraken" }, -- podium du 7e jour
		Shop = { menu = "shop", actionText = "Browse", objectText = "Shop" },
		["Shop:Monster"] = { menu = "shop", actionText = "View", objectText = "Exclusive monsters" },
		Bestiary = { menu = "bestiary", actionText = "Read", objectText = "Bestiary Archives" },
	}) :: { [string]: { menu: string, actionText: string, objectText: string } },

	ALTAR_OFFSET = Vector3.new(-17, 0, 6), -- autel d'invocation (gacha)
	BOARD_OFFSET = Vector3.new(19, 0, 10), -- tableau des meilleurs

	LEADERBOARD_SIZE = 5, -- joueurs affichés par colonne
	LEADERBOARD_REFRESH = 10, -- secondes entre deux mises à jour
	TRAVEL_COOLDOWN = 2, -- secondes entre deux voyages par portail
	ZONE_ENTRY_INSET = 12, -- l'arrivée dans une zone se fait à cette distance du bord le plus proche du camp
}

-- Vrai si la position est sur la place du camp (zone sûre).
function LobbyConfig.isInside(position: Vector3): boolean
	local flat = Vector3.new(position.X - LobbyConfig.CENTER.X, 0, position.Z - LobbyConfig.CENTER.Z)
	return flat.Magnitude <= LobbyConfig.RADIUS and position.Y < LobbyConfig.CENTER.Y + 40
end

-- Vrai si la position est dans l'emprise du hub de la nouvelle map.
function LobbyConfig.isInsideHub(position: Vector3): boolean
	local area = LobbyConfig.HUB_AREA
	return position.X >= area.minX
		and position.X <= area.maxX
		and position.Z >= area.minZ
		and position.Z <= area.maxZ
		and position.Y < area.maxY
end

-- Position d'un portail du camp (au sol), d'après son angle.
function LobbyConfig.getPortalPosition(portal: PortalDef): Vector3
	local radians = math.rad(portal.angle)
	return LobbyConfig.CENTER + Vector3.new(math.sin(radians), 0, -math.cos(radians)) * LobbyConfig.PORTAL_RING
end

-- Fiche du comptoir d'une boutique (attributs ShopId et Wing posés dans la map), ou nil si inconnu.
function LobbyConfig.getShopCounter(
	shopId: unknown,
	wing: unknown
): { menu: string, actionText: string, objectText: string }?
	if typeof(shopId) ~= "string" then
		return nil
	end
	local counters = LobbyConfig.SHOP_COUNTERS
	return if typeof(wing) == "string" then counters[`{shopId}:{wing}`] or counters[shopId] else counters[shopId]
end

-- Entrée d'une zone, côté camp : point d'arrivée (au sol) et emplacement du portail de retour,
-- tous deux juste à l'intérieur du bord de la zone le plus proche du camp.
function LobbyConfig.getZoneEntry(zone: ZoneConfig.ZoneDef): (Vector3, Vector3)
	local halfX, halfZ = zone.size.X / 2, zone.size.Y / 2
	local inset = LobbyConfig.ZONE_ENTRY_INSET
	local function clampInside(position: Vector3, margin: number): Vector3
		return Vector3.new(
			math.clamp(position.X, zone.center.X - halfX + margin, zone.center.X + halfX - margin),
			zone.center.Y,
			math.clamp(position.Z, zone.center.Z - halfZ + margin, zone.center.Z + halfZ - margin)
		)
	end
	local returnPortal = clampInside(LobbyConfig.CENTER, 5)
	local arrival = clampInside(LobbyConfig.CENTER, inset)
	return arrival, returnPortal
end

return table.freeze(LobbyConfig)
