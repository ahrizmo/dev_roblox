--!strict
-- LeaderboardConfig : classements mondiaux du hub (pur, sans API Roblox).

export type Stat = "coins" | "captures" | "streak" | "endless"

local STATS: { Stat } = { "coins", "captures", "streak", "endless" } -- attribut `Stat` des panneaux de la map

return table.freeze({
	STATS = STATS,
	-- Un OrderedDataStore par statistique, clé = UserId. Changer la version = repartir de zéro.
	STORE_PREFIX = "WorldTop_",
	STORE_SUFFIX = "_v1", -- _v2 : remise à zéro du 27/12/2026, abandonnée le 28/12/2026
	WORLD_REFRESH = 120, -- secondes entre deux lectures (quota Roblox : 5 + 2 × joueurs lectures par minute et par serveur)
	FETCH_COUNT = 20, -- places lues : plus que les 5 affichées, car un joueur présent peut descendre (pièces dépensées)
	SHUTDOWN_WAIT = 8, -- secondes laissées aux dernières écritures à l'arrêt du serveur
	-- Comptes jamais affichés (UserId) : par exemple un compte de test aux gains du menu Test
	HIDDEN_USERS = {} :: { number },
})
