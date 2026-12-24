--!strict
-- GuideConfig : objectifs guidés, dans l'ordre. D'abord le tutoriel (du premier monstre à la vague qui ouvre le Désert),
-- puis les quêtes de progression : un chapitre par monde, et un épilogue.
-- Testé par la CI. Le serveur (GuideService) lit la progression dans le profil et verse les primes ; le client
-- n'affiche que l'objectif en cours.
-- La sauvegarde retient seulement le NOMBRE d'objectifs finis (guideStep) : une fois publié, ajouter à la fin est sans
-- risque ; insérer ou retirer un objectif décale tous les joueurs déjà passés plus loin.

local GrappleConfig = require(script.Parent.GrappleConfig)
local GrappleStoreConfig = require(script.Parent.GrappleStoreConfig)
local ZoneConfig = require(script.Parent.ZoneConfig)

local ZoneWaves = {
	DARK_WOOD = 5, -- ZoneConfig : ouverture du Bois sombre
	MOTHER_TREE = 10, -- ZoneConfig : ouverture de l'Arbre-mère
	DESERT = 20, -- ZoneConfig : ouverture du Désert (égalité vérifiée au démarrage par GuideService)
}

export type StepKind =
	"Captures" -- captures totales
	| "HasBase" -- tient une base
	| "Placed" -- monstres posés sur ses socles
	| "Wave" -- meilleure vague de Campagne validée
	| "BaseLevel"
	| "Grapple" -- possède le grappin grappleId
	| "MonsterLevel" -- niveau de sa meilleure espèce
	| "Zone" -- monde zoneId débloqué
	| "ParkourDone" -- parcours vers zoneId terminé
	| "Species" -- espèces différentes capturées dans zoneId
	| "Rarity" -- espèces de cette rareté capturées (dans zoneId, ou partout)
	| "GrappleLevel" -- niveau du grappin grappleId (rempli d'office avec le grappin d'un monde suivant)
	| "Secrets" -- salles secrètes trouvées
	| "Collections" -- collections de monde complètes

-- Endroit montré par le repère à l'écran (position calculée par le serveur)
export type Place = "Parkour" | "Base" | "GrappleStore" | "Upgrades" | "World"

export type StepDef = {
	id: string,
	kind: StepKind,
	target: number,
	grappleId: string?,
	zoneId: string?,
	rarity: string?,
	title: string,
	hint: string,
	reward: number, -- pièces, versées une seule fois
	place: Place?,
}

-- Suite d'objectifs portant un même titre (en-tête de la carte)
export type ChapterDef = { title: string, first: number, count: number }

local STEPS: { StepDef } = {
	{
		id = "FirstCapture",
		kind = "Captures",
		target = 1,
		title = "Capture ton premier monstre",
		hint = "Saute de champignon en champignon jusqu'à la Forêt, puis vise un monstre avec ton grappin.",
		reward = 25,
		place = "Parkour",
	},
	{
		id = "Captures5",
		kind = "Captures",
		target = 5,
		title = "Capture 5 monstres",
		hint = "Les Communs sont les plus faciles. Capturer d'affilée rapporte plus.",
		reward = 50,
		place = "Parkour",
	},
	{
		id = "ClaimBase",
		kind = "HasBase",
		target = 1,
		title = "Prends une base",
		hint = "Reviens au hub et prends une base libre, sous son arche d'entrée.",
		reward = 50,
		place = "Base",
	},
	{
		id = "PlaceMonster",
		kind = "Placed",
		target = 1,
		title = "Pose un monstre",
		hint = "Ouvre le menu Combat, choisis Campagne, puis pose un monstre sur un socle de ta base.",
		reward = 50,
		place = nil,
	},
	{
		id = "StartFight",
		kind = "Wave",
		target = 1,
		title = "Lance le combat",
		hint = "Appuie sur le bouton vert « Commencer », en haut de l'écran, et bats la vague 1. Son boss arrive avec elle.",
		reward = 50,
		place = nil,
	},
	{
		id = "Wave3",
		kind = "Wave",
		target = 3,
		title = "Valide la vague 3",
		hint = "Les vagues s'enchaînent seules : va capturer pendant ce temps. Base détruite ? Relance avec « Commencer ».",
		reward = 50,
		place = nil,
	},
	{
		id = "Base2",
		kind = "BaseLevel",
		target = 2,
		title = "Base au niveau 2",
		hint = "Ton mécanicien débloque un 2e socle contre des pièces.",
		reward = 50,
		place = "Base",
	},
	{
		id = "Wave5",
		kind = "Wave",
		target = ZoneWaves.DARK_WOOD,
		title = `Valide la vague {ZoneWaves.DARK_WOOD}`,
		hint = "Menu Combat > Campagne : pose un 2e monstre, d'une autre espèce, puis « Commencer ». Ouvre le Bois sombre.",
		reward = 100,
		place = nil,
	},
	{
		id = "BuyVine",
		kind = "Grapple",
		target = 1,
		grappleId = "Vine",
		title = "Achète le Crochet de liane",
		hint = "Au magasin de grappins : il rend les monstres rares bien plus faciles à capturer.",
		reward = 100,
		place = "GrappleStore",
	},
	{
		id = "MonsterLevel3",
		kind = "MonsterLevel",
		target = 3,
		title = "Un monstre au niveau 3",
		hint = "Capture ! L'espèce capturée et les monstres posés sur ta base gagnent de l'EXP et montent tout seuls.",
		reward = 50,
		place = "Base",
	},
	{
		id = "Base3",
		kind = "BaseLevel",
		target = 3,
		title = "Base au niveau 3",
		hint = "Un 3e socle : poses-y ton monstre le plus rare.",
		reward = 150,
		place = "Base",
	},
	{
		id = "Wave10",
		kind = "Wave",
		target = ZoneWaves.MOTHER_TREE,
		title = `Valide la vague {ZoneWaves.MOTHER_TREE}`,
		hint = "La moitié de la Forêt : elle ouvre l'Arbre-mère. Pose trois monstres, puis « Commencer ».",
		reward = 300,
		place = nil,
	},
	{
		id = "Wave20",
		kind = "Wave",
		target = ZoneWaves.DESERT,
		title = `Valide la vague {ZoneWaves.DESERT}`,
		hint = "Bats Titan, Roi des slimes, pour ouvrir le Désert mystérieux. Un 4e socle et un monstre Épique aident beaucoup.",
		reward = 500,
		place = nil,
	},
}

local CHAPTERS: { ChapterDef } = { { title = "Premiers pas", first = 1, count = #STEPS } }

local function addChapter(title: string, steps: { StepDef })
	table.insert(CHAPTERS, { title = title, first = #STEPS + 1, count = #steps })
	table.move(steps, 1, #steps, #STEPS + 1, STEPS)
end

-- Un chapitre par monde après la Forêt. `ofZone` = « … du Désert » ; baseLevel = niveau que le joueur moyen simulé
-- atteint dans ce monde (tools/sim/economy_sim) ; lastWave = dernière vague du monde.
type WorldQuest = { zoneId: string, ofZone: string, baseLevel: number, lastWave: number, finale: string }
local WORLD_QUESTS: { WorldQuest } = {
	{
		zoneId = "DesertMystery",
		ofZone = "du Désert",
		baseLevel = 4,
		lastWave = 40,
		finale = "Bats le Chef de guerre gobelin pour ouvrir les Montagnes glacées.",
	},
	{
		zoneId = "FrozenMountains",
		ofZone = "des Montagnes glacées",
		baseLevel = 5,
		lastWave = 60,
		finale = "La dernière vague des Montagnes glacées ouvre le Volcan maudit.",
	},
	{
		zoneId = "Volcano",
		ofZone = "du Volcan",
		baseLevel = 6,
		lastWave = 80,
		finale = "La dernière vague du Volcan ouvre les Îles célestes.",
	},
	{
		zoneId = "SkyIslands",
		ofZone = "des Îles célestes",
		baseLevel = 7,
		lastWave = 100,
		finale = "La dernière vague des Îles célestes ouvre la Dimension mystérieuse.",
	},
	{
		zoneId = "MysteryDimension",
		ofZone = "de la Dimension",
		baseLevel = 8,
		lastWave = 120,
		finale = "La dernière vague de la Dimension : ta base complète et tes meilleurs monstres seront utiles.",
	},
}

-- Prime d'un objectif = montant ci-dessous × multiplicateur de pièces du monde. Total 1 500, comme le tutoriel.
local WORLD_REWARDS = table.freeze({
	unlock = 80,
	parkour = 80,
	species3 = 80,
	grapple = 80,
	thirdIsland = 100,
	base = 140,
	grappleLevel = 100,
	species6 = 140,
	fourthIsland = 150,
	legendary = 200,
	lastWave = 350,
})
local GRAPPLE_LEVEL = 3 -- pas plus : le joueur garde ses pièces pour le monde suivant

-- 270000 -> « 270 000 »
local function spaced(value: number): string
	local text = string.format("%d", value):reverse():gsub("(%d%d%d)", "%1 ")
	return (text:reverse():gsub("^ ", ""))
end

local function addWorld(quest: WorldQuest)
	local zone = ZoneConfig.get(quest.zoneId)
	assert(zone and zone.unlock and zone.world, quest.zoneId)
	local offer = GrappleStoreConfig.getOffer(GrappleStoreConfig.getZoneGrapple(quest.zoneId))
	assert(offer and offer.zone == quest.zoneId, quest.zoneId)
	local grappleName = GrappleConfig.GRAPPLES[offer.id].displayName
	local islands: { { name: string, wave: number } } = {}
	for _, area in zone.world.areas do
		if area.unlock then
			table.insert(islands, { name = area.displayName, wave = area.unlock.requiredWave })
		end
	end
	local third, fourth = islands[1], islands[2]
	assert(third and fourth, quest.zoneId)

	local steps: { StepDef } = {}
	local function add(id: string, reward: number, kind: StepKind, target: number, title: string, hint: string): StepDef
		local step: StepDef = {
			id = `{quest.zoneId}_{id}`,
			kind = kind,
			target = target,
			zoneId = quest.zoneId,
			title = title,
			hint = hint,
			reward = reward * zone.coinMultiplier,
		}
		table.insert(steps, step)
		return step
	end
	local R = WORLD_REWARDS
	add(
		"Unlock",
		R.unlock,
		"Zone",
		1,
		`Débloque : {zone.displayName}`,
		`Paie {spaced(zone.unlock.cost)} pièces à la borne, au départ du parcours vers ce monde.`
	).place =
		"Parkour"
	add(
		"Parkour",
		R.parkour,
		"ParkourDone",
		1,
		"Termine le parcours",
		`Rejoins ce monde à pied : le portail du hub s'ouvrira ensuite pour de bon.`
	).place =
		"Parkour"
	add(
		"Species3",
		R.species3,
		"Species",
		3,
		`3 espèces {quest.ofZone}`,
		"Capture trois espèces différentes de ce monde. La première capture d'une espèce rapporte le double."
	).place =
		"World"
	local buy = add(
		"Grapple",
		R.grapple,
		"Grapple",
		1,
		`Achète : {grappleName}`,
		"Au magasin de grappins : les monstres de ce monde sont réglés pour lui."
	)
	buy.grappleId = offer.id
	buy.place = "GrappleStore"
	add(
		"Wave3rdIsland",
		R.thirdIsland,
		"Wave",
		third.wave,
		`Valide la vague {third.wave}`,
		`Menu Combat > Campagne. Ouvre un nouveau lieu : {third.name}.`
	)
	add(
		"Base",
		R.base,
		"BaseLevel",
		quest.baseLevel,
		`Base au niveau {quest.baseLevel}`,
		"Un socle de plus chez ton mécanicien : poses-y ton monstre le plus fort."
	).place =
		"Base"
	local upgrade = add(
		"GrappleLevel",
		R.grappleLevel,
		"GrappleLevel",
		GRAPPLE_LEVEL,
		`{grappleName} : niveau {GRAPPLE_LEVEL}`,
		"À l'atelier ou dans le menu Grappins. Les monstres rares deviennent plus faciles à capturer."
	)
	upgrade.grappleId = offer.id
	upgrade.place = "Upgrades"
	add(
		"Species6",
		R.species6,
		"Species",
		6,
		`6 espèces {quest.ofZone}`,
		"Le Bestiaire montre les espèces qui te manquent et leurs chances sur chaque île."
	).place =
		"World"
	add(
		"Wave4thIsland",
		R.fourthIsland,
		"Wave",
		fourth.wave,
		`Valide la vague {fourth.wave}`,
		`Ouvre le lieu le plus riche de ce monde : {fourth.name}.`
	)
	local legendary = add(
		"Legendary",
		R.legendary,
		"Rarity",
		1,
		`Le Légendaire {quest.ofZone}`,
		`Il apparaît bien plus souvent ici : {fourth.name}.`
	)
	legendary.rarity = "Legendary"
	legendary.place = "World"
	add("LastWave", R.lastWave, "Wave", quest.lastWave, `Valide la vague {quest.lastWave}`, quest.finale)
	addChapter(zone.displayName, steps)
end

for _, quest in WORLD_QUESTS do
	addWorld(quest)
end

-- Épilogue : la part de chance (Secret) et d'exploration est ici, où elle ne bloque plus l'histoire principale
addChapter("Légende des chasseurs", {
	{
		id = "Secrets3",
		kind = "Secrets",
		target = 3,
		title = "Trouve 3 salles secrètes",
		hint = "Chaque monde en cache une : derrière un tableau, une fresque, une coulée de lave…",
		reward = 12000,
	},
	{
		id = "Collections3",
		kind = "Collections",
		target = 3,
		title = "Complète 3 collections",
		hint = "Capture toutes les espèces d'un même monde. Le Bestiaire indique celles qui manquent.",
		reward = 20000,
	},
	{
		id = "SecretMonster",
		kind = "Rarity",
		target = 1,
		rarity = "Secret",
		title = "Capture un monstre Secret",
		hint = "Le plus rare de tous. Va sur la dernière île d'un monde, avec un grappin au niveau 10.",
		reward = 30000,
	},
	{
		id = "Secrets6",
		kind = "Secrets",
		target = 6,
		title = "Trouve les 6 salles secrètes",
		hint = "Une par monde, de la Forêt à la Dimension.",
		reward = 30000,
	},
	{
		id = "Collections6",
		kind = "Collections",
		target = 6,
		title = "Complète les 6 collections",
		hint = "Toutes les espèces de tous les mondes : la légende, c'est toi.",
		reward = 100000,
	},
})

for _, step in STEPS do
	table.freeze(step)
end
for _, chapter in CHAPTERS do
	table.freeze(chapter)
end

return table.freeze({
	STEPS = table.freeze(STEPS),
	CHAPTERS = table.freeze(CHAPTERS),
	ZONE_WAVES = table.freeze(ZoneWaves),
	CHECK_INTERVAL = 1, -- secondes entre deux lectures de la progression
})
