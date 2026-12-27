--!strict
-- Familiers (ReplicatedStorage.Shared.Config.PetConfig) : créatures qui suivent le joueur et donnent un petit bonus.
-- Module PUR (aucune API Roblox, couleur en {r, g, b}), testé par la CI.
-- Obtenus par l'Invocation (GachaConfig). Un seul actif à la fois. Jamais de bonus de capture ni
-- de combat : les grappins et les monstres restent ce qui compte.
-- Modèle 3D : ReplicatedStorage.PetModels.<id>, publié par World/PetModelBuilder ; sinon un cube de couleur.

export type BonusKind = "Coins" | "MonsterXp"

-- Walk : marche au sol ; Fly : flotte à hauteur d'épaule
export type Motion = "Walk" | "Fly"

-- Flair : ce que le familier signale autour du joueur (docs/pets-plan.md). Il ne change aucune chance d'apparition.
export type Sense = {
	title: string,
	text: string,
	range: number, -- studs au lien niveau 1
	rarities: { string }?,
	mutations: { string }?,
	anyMutation: boolean?,
	newSpecies: boolean?, -- espèces jamais capturées (passent avant le reste)
	secrets: boolean?, -- lieux secrets non trouvés
}

export type PetDef = {
	id: string,
	displayName: string, -- noms provisoires
	rarity: string,
	bonusKind: BonusKind,
	bonus: number, -- part en plus sur chaque capture (0.03 = +3 %)
	icon: string,
	motion: Motion,
	color: { number },
	call: string, -- cri (SoundConfig.SOUNDS)
	sense: Sense,
}

local PETS: { [string]: PetDef } = {
	Sprig = {
		id = "Sprig",
		displayName = "Sprig",
		rarity = "Uncommon",
		bonusKind = "Coins",
		bonus = 0.03,
		icon = ":sprout:",
		motion = "Walk",
		color = { 120, 200, 90 },
		call = "PetCallSprig",
		sense = {
			title = "Curious",
			text = "species never captured, otherwise Epics",
			range = 100,
			newSpecies = true,
			rarities = { "Epic" },
		},
	},
	Droplet = {
		id = "Droplet",
		displayName = "Droplet",
		rarity = "Rare",
		bonusKind = "MonsterXp",
		bonus = 0.05,
		icon = ":drop:",
		motion = "Fly",
		color = { 80, 170, 255 },
		call = "PetCallDroplet",
		sense = { title = "Sensitive", text = "all mutations", range = 110, anyMutation = true },
	},
	Ambermoon = {
		id = "Ambermoon",
		displayName = "Ambermoon",
		rarity = "Epic",
		bonusKind = "Coins",
		bonus = 0.08,
		icon = ":moon:",
		motion = "Fly",
		color = { 190, 120, 255 },
		call = "PetCallAmbermoon",
		sense = { title = "Tracker", text = "Legendary monsters", range = 120, rarities = { "Legendary" } },
	},
	Crystalou = {
		id = "Crystalou",
		displayName = "Crystalou",
		rarity = "Legendary",
		bonusKind = "MonsterXp",
		bonus = 0.11,
		icon = ":gem:",
		motion = "Walk",
		color = { 255, 190, 70 },
		call = "PetCallCrystalou",
		sense = {
			title = "Seeker",
			text = "Spectral, Prismatic and secret areas",
			range = 130,
			mutations = { "Spectral", "Prismatic" },
			secrets = true,
		},
	},
	Nightwisp = {
		id = "Nightwisp",
		displayName = "Nightwisp",
		rarity = "Mythic",
		bonusKind = "Coins",
		bonus = 0.15,
		icon = ":orb:",
		motion = "Fly",
		color = { 255, 90, 160 },
		call = "PetCallNightwisp",
		sense = { title = "Oracle", text = "Mythics and Secrets", range = 140, rarities = { "Mythic", "Secret" } },
	},
	Sunling = {
		id = "Sunling",
		displayName = "Solarion",
		rarity = "Divine",
		bonusKind = "MonsterXp",
		bonus = 0.2,
		icon = ":sun:",
		motion = "Walk",
		color = { 255, 240, 150 },
		call = "PetCallSunling",
		sense = {
			title = "Sovereign",
			text = "Legendary or better, Spectral and Prismatic",
			range = 150,
			rarities = { "Legendary", "Mythic", "Secret" },
			mutations = { "Spectral", "Prismatic" },
		},
	},
}

local PetConfig = {
	PETS = table.freeze(PETS),
	PET_ORDER = table.freeze({ "Sprig", "Droplet", "Ambermoon", "Crystalou", "Nightwisp", "Sunling" }),
	MODELS_FOLDER = "PetModels",

	-- Affichage (client)
	FOLLOW_OFFSET = table.freeze({ 2.8, 0.4, 2.6 }), -- à droite, en hauteur, derrière le joueur (studs)
	FOLLOW_SPEED = 7, -- plus grand = suit de plus près
	BOB_HEIGHT = 0.35,
	BOB_SPEED = 3,
	SNAP_DISTANCE = 40, -- au-delà (téléportation), le familier rejoint son joueur d'un coup
	-- Flair
	SENSE_RANGE_PER_LEVEL = 5, -- studs de plus par niveau de lien
	SENSE_KEEP_MARGIN = 20, -- une cible déjà signalée est gardée jusqu'à portée + marge (pas d'hésitation)
	SENSE_ARRIVAL = 35, -- à cette distance, le familier fait un tour et reprend sa place
	SENSE_LEAD = 5.5, -- studs devant le joueur, du côté de la cible
	CALL_COOLDOWN = 8, -- s entre deux cris

	-- Lien d'affection : points cumulés pour atteindre chaque niveau (niveau 1 = 0). Il ne baisse jamais.
	BOND_THRESHOLDS = table.freeze({ 0, 5, 15, 30, 55, 90, 135, 195, 270, 360 }),
	BOND_CAPTURE = 1,
	BOND_SENSED_BONUS = 2, -- en plus, si le monstre capturé était celui qu'il signalait
	BOND_DUPLICATE = 10, -- doublon à l'Invocation
	BOND_REWARDS = table.freeze({
		table.freeze({ level = 2, text = "it celebrates your captures" }),
		table.freeze({ level = 4, text = "spins after a perfect capture" }),
		table.freeze({ level = 6, text = "aura in its own color" }),
		table.freeze({ level = 8, text = "glowing trail" }),
		table.freeze({ level = 10, text = "awakened look" }),
	}),

	VIEW_DISTANCE = 120, -- familiers des autres joueurs cachés plus loin
}

return table.freeze(PetConfig)
