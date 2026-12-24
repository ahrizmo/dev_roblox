--!strict
-- Zones du monde (ReplicatedStorage.Shared.Config.ZoneConfig).
-- La zone par défaut est toujours ouverte. Les autres se débloquent une fois pour toutes (sauvegardé) en payant
-- `unlock.cost` pièces, à condition d'avoir fait `unlock.requiredCaptures` captures. Tant qu'elle est verrouillée,
-- une zone est entourée d'une barrière et le serveur renvoie dehors tout joueur qui y entrerait.

export type ZoneDef = {
	id: string,
	displayName: string,
	center: Vector3, -- centre du sol de la zone (y = hauteur du sol)
	size: Vector2, -- largeur (X) et profondeur (Z) en studs
	maxMonsters: number, -- monstres présents en même temps
	spawnInterval: number, -- secondes entre deux apparitions tant que la zone n'est pas pleine
	minSpawnDistance: number, -- un monstre n'apparaît pas plus près d'un joueur que ça
	order: number, -- ordre d'affichage (bestiaire)
	unlock: { cost: number, requiredCaptures: number }?, -- nil = ouverte d'office
	collectionReward: number, -- pièces quand tous les monstres de la zone sont dans le bestiaire (une fois)
	decor: {
		style: "Island" | "Desert" | "Industrial",
		seed: number, -- décor identique à chaque lancement
		groundColor: Color3,
		trees: number, -- Island : petits arbres ; Industrial : machines et cheminées
		mushrooms: number, -- Industrial : lampadaires et grilles lumineuses
		rocks: number, -- Island : piliers en ruine ; Industrial : caisses et tas de ferraille
	},
}

-- Le joueur apparaît au camp des chasseurs (LobbyConfig, centré en z = 48) ; la forêt est une île flottante au nord
-- du camp, au-dessus d'un vide (voir VOID), reliée au camp par un pont de pierre.
local ZONES: { [string]: ZoneDef } = {
	EnchantedForest = {
		id = "EnchantedForest",
		displayName = "Forêt enchantée",
		center = Vector3.new(0, 0.2, -115),
		size = Vector2.new(130, 120),
		maxMonsters = 8,
		spawnInterval = 2.5,
		minSpawnDistance = 18,
		order = 1,
		unlock = nil,
		collectionReward = 1500,
		decor = {
			style = "Island", -- île flottante voxel (World/IslandBuilder)
			seed = 42,
			groundColor = Color3.fromRGB(95, 143, 58),
			trees = 12,
			mushrooms = 22,
			rocks = 8,
		},
	},
	DesertMystery = {
		id = "DesertMystery",
		displayName = "Désert mystérieux",
		center = Vector3.new(175, 0.2, -100),
		size = Vector2.new(130, 120),
		maxMonsters = 7,
		spawnInterval = 3,
		minSpawnDistance = 18,
		order = 2,
		unlock = { cost = 500, requiredCaptures = 15 },
		collectionReward = 3000,
		decor = {
			style = "Desert",
			seed = 7,
			groundColor = Color3.fromRGB(226, 196, 136),
			trees = 16, -- cactus
			mushrooms = 10, -- cristaux de sel lumineux
			rocks = 12,
		},
	},
	-- Zone industrielle, à l'ouest de la forêt (symétrique du désert). Monstres voxel, dont le Secret Lycanforge.
	RustFoundry = {
		id = "RustFoundry",
		displayName = "Fonderie abandonnée",
		center = Vector3.new(-175, 0.2, -100),
		size = Vector2.new(130, 120),
		maxMonsters = 7,
		spawnInterval = 3,
		minSpawnDistance = 18,
		order = 3,
		unlock = { cost = 2000, requiredCaptures = 60 },
		collectionReward = 6000,
		decor = {
			style = "Industrial",
			seed = 19,
			groundColor = Color3.fromRGB(104, 104, 108),
			trees = 12,
			mushrooms = 12,
			rocks = 14,
		},
	},
}

local ZoneConfig = {
	ZONES = table.freeze(ZONES),
	DEFAULT_ZONE = "EnchantedForest",
	-- Vide sous l'île de la forêt : le sol de base (default.project.json) n'existe pas pour |x| < halfWidth et
	-- z < southZ. À garder identique aux dalles Baseplate / BaseplateWest / BaseplateEast du projet Rojo.
	VOID = table.freeze({ halfWidth = 90, southZ = -28, northZ = -256 }),
	BARRIER_HEIGHT = 16,
}

-- Zones triées par ordre d'affichage.
function ZoneConfig.getOrdered(): { ZoneDef }
	local list: { ZoneDef } = {}
	for _, zone in ZONES do
		table.insert(list, zone)
	end
	table.sort(list, function(a: ZoneDef, b: ZoneDef)
		return a.order < b.order
	end)
	return list
end

-- Vrai si la position (sol) est dans le rectangle de la zone, agrandi de `margin` studs.
function ZoneConfig.contains(zone: ZoneDef, position: Vector3, margin: number?): boolean
	local extra = margin or 0
	return math.abs(position.X - zone.center.X) <= zone.size.X / 2 + extra
		and math.abs(position.Z - zone.center.Z) <= zone.size.Y / 2 + extra
end

function ZoneConfig.get(id: string): ZoneDef?
	return ZONES[id]
end

return table.freeze(ZoneConfig)
