--!strict
-- Zones du monde (ReplicatedStorage.Shared.Config.ZoneConfig).
-- La zone par défaut est toujours ouverte. Les autres se débloquent une fois pour toutes (sauvegardé) en payant
-- `unlock.cost` pièces, à condition d'avoir validé la vague `unlock.requiredWave` en Campagne. Tant qu'elle est verrouillée,
-- une zone est entourée d'une barrière et le serveur renvoie dehors tout joueur qui y entrerait.

-- Nouvelle map : une île d'un monde (modèle Isle_<id> dans Workspace.Map.Worlds.<folder>.Island).
-- Position et taille sont lues dans la map (server/World/WorldAreas), seuls les monstres sont réglés ici.
-- Rectangle de sol ajouté au disque d'une île (éperon, terrasse au même niveau). Studs, vus en arrivant du hub, depuis le
-- centre de l'île : x = vers la droite, z = en s'éloignant du hub. Il doit toucher le disque et s'arrêter à ~4 studs du vide.
export type AreaExtension = { x: number, z: number, width: number, depth: number }

export type WorldAreaDef = {
	id: string,
	displayName: string,
	-- Palier de SpawnConfig.TIERS : nombre de monstres, chances par rareté, EXP. Tous les monstres de la zone y vivent.
	tier: string,
	-- Secondes entre deux apparitions sur cette île (nil = spawnInterval de la zone). Avec plusieurs joueurs sur
	-- l'île, le temps est divisé par leur nombre : chacun garde à peu près la même quantité de monstres.
	spawnInterval: number?,
	-- Vague de Campagne à avoir validée (record bestWave) pour accrocher les monstres de l'île (nil = ouverte). On peut s'y promener avant.
	unlock: { requiredWave: number }?,
	extensions: { AreaExtension }?,
	maxMonsters: number?, -- remplace le maximum du palier (île agrandie) ; les chances d'apparition ne changent pas
}

-- Zone secrète d'un monde : volume invisible posé dans la map (tag SecretZone, attributs WorldId et SecretId).
-- Y entrer la première fois la découvre (sauvegardé) et rapporte `reward` pièces.
export type SecretDef = {
	id: string, -- unique dans tout le jeu (clé de PlayerData.secretsFound)
	displayName: string,
	reward: number,
}

-- Parcours d'obstacles entre le hub et ce monde (à la place du pont). Le terminer une fois rapporte `reward` pièces
-- et débloque le portail du hub vers ce monde. Tracé dans la map : tag ParkourCheckpoint, attribut WorldId.
export type ParkourDef = {
	reward: number,
}

-- Parcours d'un monde qui n'est pas encore une zone du jeu : jouable par tous, checkpoints compris, mais sans prime ni
-- sauvegarde. À retirer d'ici quand le monde reçoit sa ZoneDef (avec son propre `parkour`).
export type PreviewParkourDef = { folder: string, displayName: string }

export type WorldDef = {
	folder: string, -- nom du dossier dans Workspace.Map.Worlds
	areas: { WorldAreaDef }, -- dans l'ordre d'affichage (menu Test)
	secrets: { SecretDef },
	parkour: ParkourDef?, -- nil = pas de parcours : portail ouvert dès que la zone l'est
}

export type ZoneDef = {
	id: string,
	displayName: string,
	center: Vector3, -- centre du sol de la zone (y = hauteur du sol)
	size: Vector2, -- largeur (X) et profondeur (Z) en studs
	maxMonsters: number, -- monstres présents en même temps
	spawnInterval: number, -- secondes entre deux apparitions tant que la zone n'est pas pleine
	minSpawnDistance: number, -- un monstre n'apparaît pas plus près d'un joueur que ça
	order: number, -- ordre d'affichage (bestiaire)
	unlock: { cost: number, requiredWave: number }?, -- nil = ouverte d'office
	coinMultiplier: number, -- multiplie les pièces de chaque capture faite dans la zone
	collectionReward: number, -- pièces quand tous les monstres de la zone sont dans le bestiaire (une fois)
	world: WorldDef?, -- nouvelle map : îles du monde (nil = zone pas encore présente dans la nouvelle map)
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
		coinMultiplier = 1,
		collectionReward = 1500,
		-- Nouvelle map : biome de 4 îles. Toutes les raretés partout ; plus l'île est avancée, plus les monstres rares
		-- sont fréquents et plus une capture rapporte d'EXP de monstre (SpawnConfig).
		world = {
			folder = "EnchantedForest",
			areas = {
				{ id = "Clearing", displayName = "Clairière des lucioles", tier = "Beginner" },
				{ id = "Ruins", displayName = "Ruines moussues", tier = "Intermediate" },
				{
					id = "DarkWood",
					displayName = "Bois sombre",
					tier = "Advanced",
					unlock = { requiredWave = 5 },
				},
				{
					id = "MotherTree",
					displayName = "Île de l'Arbre-mère",
					tier = "Landmark",
					unlock = { requiredWave = 10 },
				},
			},
			secrets = {
				-- Salle creuse dans le tronc de l'Arbre-mère (entrée par la porte du tronc)
				{ id = "MotherTreeHollow", displayName = "Cœur de l'Arbre-mère", reward = 500 },
			},
			parkour = { reward = 150 }, -- champignons rebondissants, difficulté ★
		},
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
		unlock = { cost = 1500, requiredWave = 20 },
		coinMultiplier = 2.5,
		collectionReward = 3750,
		-- Nouvelle map : 4 lieux (docs/desert-plan.md). Le tombeau secret reste à brancher.
		world = {
			folder = "AncientDesert",
			areas = {
				{ id = "Oasis", displayName = "Oasis du grappin", tier = "Beginner" },
				{ id = "Windmills", displayName = "Champ des éoliennes", tier = "Intermediate" },
				{
					id = "Canyon",
					displayName = "Canyon des machines",
					tier = "Advanced",
					unlock = { requiredWave = 25 },
				},
				{
					id = "Temple",
					displayName = "Temple des Obélisques",
					tier = "Landmark",
					unlock = { requiredWave = 30 },
				},
			},
			secrets = {
				-- Salle cachée derrière la fresque de droite du sanctuaire (Temple des Obélisques)
				{ id = "FirstHunterTomb", displayName = "Tombeau du premier chasseur", reward = 1250 },
			},
			parkour = { reward = 375 }, -- dalles qui s'effondrent, difficulté ★★
		},
		decor = {
			style = "Desert",
			seed = 7,
			groundColor = Color3.fromRGB(226, 196, 136),
			trees = 16, -- cactus
			mushrooms = 10, -- cristaux de sel lumineux
			rocks = 12,
		},
	},
	FrozenMountains = {
		id = "FrozenMountains",
		displayName = "Montagnes glacées",
		center = Vector3.new(-175, 0.2, -100), -- ancienne map seulement (comme `size`)
		size = Vector2.new(130, 120),
		maxMonsters = 7,
		spawnInterval = 3,
		minSpawnDistance = 18,
		order = 3,
		unlock = { cost = 30000, requiredWave = 40 },
		coinMultiplier = 5,
		collectionReward = 7500,
		world = {
			folder = "FrozenMountains",
			areas = {
				{ id = "Camp", displayName = "Camp du treuil", tier = "Beginner" },
				{ id = "Caverns", displayName = "Terrasse des cavernes", tier = "Intermediate" },
				{
					id = "Crevasse",
					displayName = "Bois de givre",
					tier = "Advanced",
					unlock = { requiredWave = 45 },
				},
				{
					id = "Summit",
					displayName = "Sommet du grand treuil",
					tier = "Landmark",
					unlock = { requiredWave = 50 },
					-- L'éperon rectangulaire au-dessus des grottes, jusqu'au bord côté hub
					extensions = { { x = 0, z = -172, width = 76, depth = 224 } },
					maxMonsters = 16, -- 12 pour les autres sommets : sol 1,5 fois plus grand
				},
			},
			secrets = {
				{ id = "FrozenHeart", displayName = "Cœur du glacier", reward = 2500 },
			},
			parkour = { reward = 750 }, -- glace glissante, difficulté ★★★
		},
		decor = {
			style = "Industrial", -- ancienne map seulement
			seed = 31,
			groundColor = Color3.fromRGB(226, 238, 248),
			trees = 8,
			mushrooms = 8,
			rocks = 12,
		},
	},
	Volcano = {
		id = "Volcano",
		displayName = "Volcan maudit",
		center = Vector3.new(-175, 0.2, -100),
		size = Vector2.new(130, 120),
		maxMonsters = 7,
		spawnInterval = 3,
		minSpawnDistance = 18,
		order = 4,
		unlock = { cost = 60000, requiredWave = 60 },
		coinMultiplier = 10,
		collectionReward = 15000,
		world = {
			folder = "CursedVolcano",
			areas = {
				{ id = "Shore", displayName = "Rivage des braises", tier = "Beginner" },
				{ id = "Arches", displayName = "Plateau des arches", tier = "Intermediate" },
				{
					id = "Forge",
					displayName = "Fosse d'obsidienne",
					tier = "Advanced",
					unlock = { requiredWave = 65 },
				},
				{
					id = "Crater",
					displayName = "Trône du volcan",
					tier = "Landmark",
					unlock = { requiredWave = 70 },
				},
			},
			secrets = {
				-- Salle creusée derrière la grande coulée, au bout des colonnes à l'ouest du Trône
				{ id = "ForgottenForge", displayName = "Forge oubliée", reward = 5000 },
			},
			parkour = { reward = 1500 }, -- geysers et lave, difficulté ★★★★★
		},
		decor = {
			style = "Industrial", -- ancienne map seulement
			seed = 66,
			groundColor = Color3.fromRGB(90, 80, 80),
			trees = 8,
			mushrooms = 8,
			rocks = 12,
		},
	},
	SkyIslands = {
		id = "SkyIslands",
		displayName = "Îles célestes",
		center = Vector3.new(-175, 0.2, -100), -- ancienne map seulement (comme `size`)
		size = Vector2.new(130, 120),
		maxMonsters = 7,
		spawnInterval = 3,
		minSpawnDistance = 18,
		order = 5,
		unlock = { cost = 120000, requiredWave = 80 },
		coinMultiplier = 20,
		collectionReward = 30000,
		world = {
			folder = "SkyIslands",
			areas = {
				{ id = "Plaza", displayName = "Parvis des nuages", tier = "Beginner" },
				{ id = "Gardens", displayName = "Jardins d'or", tier = "Intermediate" },
				{
					id = "Rotundas",
					displayName = "Rotondes du vent",
					tier = "Advanced",
					unlock = { requiredWave = 85 },
				},
				{
					id = "Temple",
					displayName = "Temple du Soleil",
					tier = "Landmark",
					unlock = { requiredWave = 90 },
				},
			},
			secrets = {
				{ id = "HiddenObservatory", displayName = "Observatoire oublié", reward = 10000 },
			},
			parkour = { reward = 3000 }, -- nuages mobiles et vent, difficulté ★★★★
		},
		decor = {
			style = "Industrial", -- ancienne map seulement
			seed = 51,
			groundColor = Color3.fromRGB(150, 190, 96),
			trees = 8,
			mushrooms = 8,
			rocks = 12,
		},
	},
	MysteryDimension = {
		id = "MysteryDimension",
		displayName = "Dimension mystérieuse",
		center = Vector3.new(-175, 0.2, -100), -- ancienne map seulement (comme `size`)
		size = Vector2.new(130, 120),
		maxMonsters = 7,
		spawnInterval = 3,
		minSpawnDistance = 18,
		order = 6,
		unlock = { cost = 270000, requiredWave = 100 },
		coinMultiplier = 40,
		collectionReward = 60000,
		world = {
			folder = "ForgottenDimension",
			areas = {
				{ id = "Runes", displayName = "Esplanade des runes", tier = "Beginner" },
				{ id = "Monoliths", displayName = "Champ des monolithes", tier = "Intermediate" },
				{
					id = "Pyramids",
					displayName = "Pyramides inversées",
					tier = "Advanced",
					unlock = { requiredWave = 105 },
				},
				{
					id = "Mirror",
					displayName = "Parvis du Miroir",
					tier = "Landmark",
					unlock = { requiredWave = 110 },
				},
			},
			secrets = {
				{ id = "DreamVault", displayName = "Chambre du premier rêve", reward = 20000 },
			},
			parkour = { reward = 6000 }, -- dalles qui disparaissent, difficulté ★★★★★★
		},
		decor = {
			style = "Industrial", -- ancienne map seulement
			seed = 61,
			groundColor = Color3.fromRGB(60, 44, 84),
			trees = 8,
			mushrooms = 8,
			rocks = 12,
		},
	},
}

local ZoneConfig = {
	ZONES = table.freeze(ZONES),
	PREVIEW_PARKOURS = table.freeze({} :: { PreviewParkourDef }),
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

-- Multiplicateur de pièces d'une zone (attribut ZoneId d'un monstre) ; 1 si la zone est inconnue.
function ZoneConfig.getCoinMultiplier(id: unknown): number
	local zone = if typeof(id) == "string" then ZONES[id] else nil
	return if zone then zone.coinMultiplier else 1
end

-- Échelle des primes sans zone (missions, paliers d'événement) : multiplicateur du monde le plus avancé débloqué.
-- Même calcul pour le serveur (versement) et l'interface (affichage).
function ZoneConfig.getRewardScale(unlockedZones: { [string]: boolean }): number
	local scale = 1
	for id, zone in ZONES do
		if unlockedZones[id] == true then
			scale = math.max(scale, zone.coinMultiplier)
		end
	end
	return scale
end

function ZoneConfig.scaleReward(coins: number, unlockedZones: { [string]: boolean }): number
	return math.floor(coins * ZoneConfig.getRewardScale(unlockedZones) + 0.5)
end

return table.freeze(ZoneConfig)
