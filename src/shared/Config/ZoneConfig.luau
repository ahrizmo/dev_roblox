--!strict
-- Zones du monde (ReplicatedStorage.Shared.Config.ZoneConfig).
-- Étape 4 : une seule zone (Forêt enchantée), toujours ouverte. Déblocage des zones : étape 6.

export type ZoneDef = {
	id: string,
	displayName: string,
	center: Vector3, -- centre du sol de la zone (y = hauteur du sol)
	size: Vector2, -- largeur (X) et profondeur (Z) en studs
	maxMonsters: number, -- monstres présents en même temps
	spawnInterval: number, -- secondes entre deux apparitions tant que la zone n'est pas pleine
	minSpawnDistance: number, -- un monstre n'apparaît pas plus près d'un joueur que ça
	decor: {
		seed: number, -- décor identique à chaque lancement
		groundColor: Color3,
		trees: number,
		mushrooms: number,
		rocks: number,
	},
}

-- Le joueur apparaît vers (0, 0, 0) ; la forêt commence 30 studs devant lui.
local ZONES: { [string]: ZoneDef } = {
	EnchantedForest = {
		id = "EnchantedForest",
		displayName = "Forêt enchantée",
		center = Vector3.new(0, 0.2, -100),
		size = Vector2.new(150, 120),
		maxMonsters = 8,
		spawnInterval = 2.5,
		minSpawnDistance = 18,
		decor = {
			seed = 42,
			groundColor = Color3.fromRGB(76, 140, 72),
			trees = 26,
			mushrooms = 18,
			rocks = 10,
		},
	},
}

local ZoneConfig = {
	ZONES = table.freeze(ZONES),
	DEFAULT_ZONE = "EnchantedForest",
}

function ZoneConfig.get(id: string): ZoneDef?
	return ZONES[id]
end

return table.freeze(ZoneConfig)
