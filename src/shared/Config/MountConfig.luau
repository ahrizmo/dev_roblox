--!strict
-- Montures (ReplicatedStorage.Shared.Config.MountConfig) : créatures à chevaucher pour se déplacer plus vite.
-- Module PUR (aucune API Roblox, couleur en {r, g, b}), testé par la CI.
-- Obtenues par l'Invocation (GachaConfig, « Œuf de monture »). Vitesse seulement : aucun effet sur
-- les captures ni le combat. Pas d'endurance consommée ; mise de côté pendant une capture et sur les parcours.
-- Modèle 3D : ReplicatedStorage.MountModels.<id> (Model avec PrimaryPart, face vers -Z, dos à ~2,1 studs du sol :
-- le joueur reste debout, à cheval dessus ; taille adaptée à ses jambes) s'il existe, sinon une monture en blocs de couleur.

export type MountDef = {
	id: string,
	displayName: string, -- noms provisoires
	rarity: string,
	speed: number, -- studs/s (marche 16, sprint 26 : voir SprintConfig)
	icon: string,
	color: { number },
}

-- Vitesse maximale : SecurityService tolère 51,6 studs/s à un joueur à pied. Rester nettement en dessous, sinon un
-- joueur qui descend de sa monture (encore lancé, latence) serait ramené en arrière.
local MOUNTS: { [string]: MountDef } = {
	Mossback = {
		id = "Mossback",
		displayName = "Mossback",
		rarity = "Uncommon",
		speed = 28,
		icon = ":boar:",
		color = { 110, 160, 80 },
	},
	Rillrunner = {
		id = "Rillrunner",
		displayName = "Rillrunner",
		rarity = "Rare",
		speed = 29,
		icon = ":stag:",
		color = { 80, 160, 230 },
	},
	Duskhorn = {
		id = "Duskhorn",
		displayName = "Duskhorn",
		rarity = "Epic",
		speed = 30,
		icon = ":ram:",
		color = { 150, 100, 220 },
	},
	Goldmane = {
		id = "Goldmane",
		displayName = "Goldmane",
		rarity = "Legendary",
		speed = 32,
		icon = ":lion:",
		color = { 245, 180, 60 },
	},
	Embermare = {
		id = "Embermare",
		displayName = "Embermare",
		rarity = "Mythic",
		speed = 34,
		icon = ":horse:",
		color = { 235, 80, 90 },
	},
	Starstrider = {
		id = "Starstrider",
		displayName = "Starstrider",
		rarity = "Divine",
		speed = 36,
		icon = ":unicorn:",
		color = { 255, 240, 180 },
	},
}

local MountConfig = {
	MOUNTS = table.freeze(MOUNTS),
	MOUNT_ORDER = table.freeze({ "Mossback", "Rillrunner", "Duskhorn", "Goldmane", "Embermare", "Starstrider" }),
	MODELS_FOLDER = "MountModels",

	-- Affichage (client)
	RIDER_LEGS = 2, -- hauteur de jambes (studs) pour laquelle les modèles sont faits
	MIN_SCALE = 0.5,
	MAX_SCALE = 1.5,
	BOB_HEIGHT = 0.3, -- rebond pendant la course
	BOB_SPEED = 14,
	VIEW_DISTANCE = 160, -- montures des autres joueurs cachées plus loin
}

return table.freeze(MountConfig)
