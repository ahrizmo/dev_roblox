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
	| "GrappleLevel" -- niveau du grappin grappleId (rempli d'office avec le grappin d'un monde suivant), ou du meilleur
	| "Secrets" -- salles secrètes trouvées
	| "Collections" -- collections de monde complètes
	| "Pets" -- familiers possédés
	| "Portal" -- a voyagé par un portail du hub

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
	-- Boutons montrés par une flèche (UI/GuideArrow), le plus précis d'abord : le premier visible est retenu
	arrows: { string }?,
}

-- Suite d'objectifs portant un même titre (en-tête de la carte)
export type ChapterDef = { title: string, first: number, count: number }

local STEPS: { StepDef } = {
	{
		id = "FirstCapture",
		kind = "Captures",
		target = 1,
		title = "Capture your first monster",
		hint = "Hop from mushroom to mushroom to reach the Forest: arriving opens its portal in the hub. Then aim at a monster.",
		reward = 25,
		place = "Parkour",
	},
	{
		id = "Captures5",
		kind = "Captures",
		target = 5,
		title = "Capture 5 monsters",
		hint = "Commons are the easiest. Parkour done? The Forest portal in the hub takes you straight back.",
		reward = 50,
		place = "Parkour",
	},
	{
		id = "ClaimBase",
		arrows = { "returnToHub" },
		kind = "HasBase",
		target = 1,
		title = "Claim a base",
		hint = 'Go back with the "Hub" button at the top left, then claim a free base under its entrance arch.',
		reward = 50,
		place = "Base",
	},
	{
		id = "PlaceMonster",
		arrows = { "bestTeam", "playCampaign", "battle" },
		kind = "Placed",
		target = 1,
		title = "Place a monster",
		hint = 'Open the Battle menu and choose Campaign. Then press "Best team", or place a monster on a slot yourself.',
		reward = 50,
		place = nil,
	},
	{
		id = "StartFight",
		arrows = { "startBattle", "playCampaign", "battle" },
		kind = "Wave",
		target = 1,
		title = "Start the battle",
		hint = 'Press the green "Start" button at the top of the screen and beat wave 1. Its boss comes with it.',
		reward = 50,
		place = nil,
	},
	{
		id = "Place2",
		arrows = { "bestTeam" },
		kind = "Placed",
		target = 2,
		title = "Place a 2nd monster",
		hint = 'Wave 1 opened your 2nd slot for free: press "Best team", or place another species on it yourself.',
		reward = 50,
		place = "Base",
	},
	{
		id = "Wave3",
		kind = "Wave",
		target = 3,
		title = "Clear wave 3",
		hint = 'Waves follow on their own: go capture in the meantime. Base destroyed? Try again with "Start".',
		reward = 50,
		place = nil,
	},
	{
		id = "Wave5",
		kind = "Wave",
		target = ZoneWaves.DARK_WOOD,
		title = `Clear wave {ZoneWaves.DARK_WOOD}`,
		hint = 'Battle menu > Campaign: place your two best monsters, then "Start". Opens the Dark Wood.',
		reward = 100,
		place = nil,
	},
	{
		id = "BuyVine",
		arrows = { "buy_Vine", "returnToHub" },
		kind = "Grapple",
		target = 1,
		grappleId = "Vine",
		title = "Buy the Vine Hook",
		hint = "At the Grapple Shop: it makes rare monsters much easier to capture.",
		reward = 100,
		place = "GrappleStore",
	},
	{
		id = "MonsterLevel3",
		kind = "MonsterLevel",
		target = 3,
		title = "A level 3 monster",
		hint = "Go capture! The captured species and the monsters placed on your base gain EXP and level up on their own.",
		reward = 50,
		place = "Base",
	},
	{
		id = "Base3",
		kind = "BaseLevel",
		target = 3,
		title = "Base level 3",
		hint = "A 3rd slot: place your rarest monster there.",
		reward = 150,
		place = "Base",
	},
	{
		id = "Wave10",
		kind = "Wave",
		target = ZoneWaves.MOTHER_TREE,
		title = `Clear wave {ZoneWaves.MOTHER_TREE}`,
		hint = 'Halfway through the Forest: this opens the Mother Tree. Place three monsters, then "Start".',
		reward = 300,
		place = nil,
	},
	{
		id = "Wave20",
		kind = "Wave",
		target = ZoneWaves.DESERT,
		title = `Clear wave {ZoneWaves.DESERT}`,
		hint = "Beat Titan, King of Slimes, to open the Mysterious Desert. A 4th slot and an Epic monster help a lot.",
		reward = 500,
		place = nil,
	},
}

local CHAPTERS: { ChapterDef } = { { title = "First Steps", first = 1, count = #STEPS } }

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
		ofZone = "from the Desert",
		baseLevel = 4,
		lastWave = 40,
		finale = "Beat the Goblin Warchief to open the Frozen Mountains.",
	},
	{
		zoneId = "FrozenMountains",
		ofZone = "from the Frozen Mountains",
		baseLevel = 5,
		lastWave = 60,
		finale = "The last wave of the Frozen Mountains opens the Cursed Volcano.",
	},
	{
		zoneId = "Volcano",
		ofZone = "from the Volcano",
		baseLevel = 6,
		lastWave = 80,
		finale = "The last wave of the Volcano opens the Sky Islands.",
	},
	{
		zoneId = "SkyIslands",
		ofZone = "from the Sky Islands",
		baseLevel = 7,
		lastWave = 100,
		finale = "The last wave of the Sky Islands opens the Mystery Dimension.",
	},
	{
		zoneId = "MysteryDimension",
		ofZone = "from the Dimension",
		baseLevel = 8,
		lastWave = 120,
		finale = "The last wave of the Dimension: you'll need your full base and your best monsters.",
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

-- 270000 -> « 270,000 »
local function spaced(value: number): string
	local text = string.format("%d", value):reverse():gsub("(%d%d%d)", "%1,")
	return (text:reverse():gsub("^,", ""))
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
		`Unlock: {zone.displayName}`,
		`Pay {spaced(zone.unlock.cost)} Coins at the terminal, at the start of the parkour to this world.`
	).place =
		"Parkour"
	add(
		"Parkour",
		R.parkour,
		"ParkourDone",
		1,
		"Finish the parkour",
		`Reach this world on foot: its portal in the hub will then open for good.`
	).place =
		"Parkour"
	add(
		"Species3",
		R.species3,
		"Species",
		3,
		`3 species {quest.ofZone}`,
		"Capture three different species from this world. The first capture of a species pays double."
	).place =
		"World"
	local buy = add(
		"Grapple",
		R.grapple,
		"Grapple",
		1,
		`Buy: {grappleName}`,
		"At the Grapple Shop: this world's monsters are tuned for it."
	)
	buy.grappleId = offer.id
	buy.place = "GrappleStore"
	add(
		"Wave3rdIsland",
		R.thirdIsland,
		"Wave",
		third.wave,
		`Clear wave {third.wave}`,
		`Battle menu > Campaign. Opens a new area: {third.name}.`
	)
	add(
		"Base",
		R.base,
		"BaseLevel",
		quest.baseLevel,
		`Base level {quest.baseLevel}`,
		"One more slot from your mechanic: place your strongest monster there."
	).place =
		"Base"
	local upgrade = add(
		"GrappleLevel",
		R.grappleLevel,
		"GrappleLevel",
		GRAPPLE_LEVEL,
		`{grappleName}: level {GRAPPLE_LEVEL}`,
		"At the workshop or in the Grapples menu. Rare monsters become easier to capture."
	)
	upgrade.grappleId = offer.id
	upgrade.place = "Upgrades"
	add(
		"Species6",
		R.species6,
		"Species",
		6,
		`6 species {quest.ofZone}`,
		"The Bestiary shows the species you're missing in each world."
	).place =
		"World"
	add(
		"Wave4thIsland",
		R.fourthIsland,
		"Wave",
		fourth.wave,
		`Clear wave {fourth.wave}`,
		`Opens the richest area of this world: {fourth.name}.`
	)
	local legendary = add(
		"Legendary",
		R.legendary,
		"Rarity",
		1,
		`The Legendary {quest.ofZone}`,
		`It appears much more often here: {fourth.name}.`
	)
	legendary.rarity = "Legendary"
	legendary.place = "World"
	add("LastWave", R.lastWave, "Wave", quest.lastWave, `Clear wave {quest.lastWave}`, quest.finale)
	addChapter(zone.displayName, steps)
end

for _, quest in WORLD_QUESTS do
	addWorld(quest)
end

-- Épilogue : la part de chance (Secret) et d'exploration est ici, où elle ne bloque plus l'histoire principale
addChapter("Legend of the Hunters", {
	{
		id = "Secrets3",
		kind = "Secrets",
		target = 3,
		title = "Find 3 secret rooms",
		hint = "Every world hides one: behind a painting, a fresco, a lava flow…",
		reward = 12000,
	},
	{
		id = "Collections3",
		kind = "Collections",
		target = 3,
		title = "Complete 3 collections",
		hint = "Capture every species of a world. The Bestiary shows which ones are missing.",
		reward = 20000,
	},
	{
		id = "SecretMonster",
		kind = "Rarity",
		target = 1,
		rarity = "Secret",
		title = "Capture a Secret monster",
		hint = "The rarest of all. Go to the last island of a world with a level 10 grapple.",
		reward = 30000,
	},
	{
		id = "Secrets6",
		kind = "Secrets",
		target = 6,
		title = "Find all 6 secret rooms",
		hint = "One per world, from the Forest to the Dimension.",
		reward = 30000,
	},
	{
		id = "Collections6",
		kind = "Collections",
		target = 6,
		title = "Complete all 6 collections",
		hint = "Every species from every world: you are the legend.",
		reward = 100000,
	},
})

-- Quêtes annexes : montrées À LA PLACE de l'objectif en cours dès que `after` objectifs sont finis et qu'elles sont
-- faisables (œuf gratuit prêt, portail ouvert : GuideLogic.side), une seule fois, dans l'ordre de la liste.
-- Sauvegardées par identifiant (sideQuests) : en ajouter une ne décale personne, contrairement à STEPS.
-- header : en-tête de la carte (« BONUS » si absent)
export type SideDef = { after: number, header: string?, step: StepDef }
local SIDE_QUESTS: { SideDef } = {
	-- Suite du tutoriel, juste après le 2e monstre posé : le joueur est au hub, près de l'atelier et des portails
	{
		after = 6,
		header = "FIRST STEPS · Grapple",
		step = {
			id = "UpgradeGrapple",
			arrows = { "upgrade", "grapples" },
			kind = "GrappleLevel",
			target = 2,
			title = "Upgrade your grapple",
			hint = "Open the Grapples menu (or visit the workshop) and spend Coins on Upgrade: more range, more pull, easier captures.",
			reward = 50,
			place = "Upgrades",
		},
	},
	{
		after = 6,
		header = "FIRST STEPS · Portals",
		step = {
			id = "UsePortal",
			arrows = { "returnToHub" },
			kind = "Portal",
			target = 1,
			title = "Travel through a portal",
			hint = 'No need to redo the parkour! In the hub ("Hub" button), walk up to the Forest portal and choose Travel.',
			reward = 50,
			place = "World",
		},
	},
	{
		after = 5, -- juste après le premier combat
		step = {
			id = "FirstPet",
			arrows = { "openEgg", "gacha" },
			kind = "Pets",
			target = 1,
			title = "Summon your first pet",
			hint = "Your captures earned you an egg! Open the Summon menu. Your pet will point out rare monsters.",
			reward = 100,
		},
	},
}

for _, step in STEPS do
	table.freeze(step)
end
for _, chapter in CHAPTERS do
	table.freeze(chapter)
end

return table.freeze({
	STEPS = table.freeze(STEPS),
	CHAPTERS = table.freeze(CHAPTERS),
	SIDE_QUESTS = table.freeze(SIDE_QUESTS),
	ZONE_WAVES = table.freeze(ZoneWaves),
	CHECK_INTERVAL = 1, -- secondes entre deux lectures de la progression
})
