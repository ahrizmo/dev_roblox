--!strict
-- Familiers (ReplicatedStorage.Shared.Config.PetConfig) : créatures qui suivent le joueur et donnent un petit bonus.
-- Module PUR (aucune API Roblox, couleur en {r, g, b}), testé par la CI.
-- Obtenus par l'Invocation (GachaConfig) ou contre des fragments. Un seul actif à la fois. Jamais de bonus de capture ni
-- de combat : les grappins et les monstres restent ce qui compte.
-- Modèle 3D : ReplicatedStorage.PetModels.<id>, publié par World/PetModelBuilder ; sinon un cube de couleur.

export type BonusKind = "Coins" | "MonsterXp"

-- Walk : marche au sol ; Fly : flotte à hauteur d'épaule
export type Motion = "Walk" | "Fly"

export type PetDef = {
	id: string,
	displayName: string, -- noms provisoires
	rarity: string,
	bonusKind: BonusKind,
	bonus: number, -- part en plus sur chaque capture (0.03 = +3 %)
	icon: string,
	motion: Motion,
	color: { number },
}

local PETS: { [string]: PetDef } = {
	Sprig = {
		id = "Sprig",
		displayName = "Brindillou",
		rarity = "Uncommon",
		bonusKind = "Coins",
		bonus = 0.03,
		icon = "🌱",
		motion = "Walk",
		color = { 120, 200, 90 },
	},
	Droplet = {
		id = "Droplet",
		displayName = "Gouttelin",
		rarity = "Rare",
		bonusKind = "MonsterXp",
		bonus = 0.05,
		icon = "💧",
		motion = "Fly",
		color = { 80, 170, 255 },
	},
	Ambermoon = {
		id = "Ambermoon",
		displayName = "Ambrelune",
		rarity = "Epic",
		bonusKind = "Coins",
		bonus = 0.08,
		icon = "🌙",
		motion = "Fly",
		color = { 190, 120, 255 },
	},
	Crystalou = {
		id = "Crystalou",
		displayName = "Cristalou",
		rarity = "Legendary",
		bonusKind = "MonsterXp",
		bonus = 0.11,
		icon = "💎",
		motion = "Walk",
		color = { 255, 190, 70 },
	},
	Nightwisp = {
		id = "Nightwisp",
		displayName = "Nocturnin",
		rarity = "Mythic",
		bonusKind = "Coins",
		bonus = 0.15,
		icon = "🔮",
		motion = "Fly",
		color = { 255, 90, 160 },
	},
	Sunling = {
		id = "Sunling",
		displayName = "Solarion",
		rarity = "Divine",
		bonusKind = "MonsterXp",
		bonus = 0.2,
		icon = "🌞",
		motion = "Fly",
		color = { 255, 240, 150 },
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
	VIEW_DISTANCE = 120, -- familiers des autres joueurs cachés plus loin
}

return table.freeze(PetConfig)
