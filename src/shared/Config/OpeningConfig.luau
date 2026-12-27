--!strict
-- Réglages de la séquence d'ouverture (œuf de familier, coffre étoilé). Module PUR, testé par la CI.
-- Tout est visuel et sonore : le serveur a déjà tiré et accordé le butin avant que la séquence commence.

local SoundConfig = require(script.Parent.SoundConfig)

export type Level = {
	order: number, -- même ordre que RarityConfig
	anticipation: number, -- secondes de montée avant l'ouverture (0,5 à 1,5)
	sparks: number, -- étincelles à l'explosion
	rays: number, -- opacité des faisceaux qui restent derrière le butin (0 à 1)
	shake: number, -- tremblement de caméra (0 à 1)
	zoom: number, -- coup de zoom, en degrés de champ de vision
	bloom: number, -- éblouissement de l'image, au plus fort
	flash: number, -- opacité du flash (0 à 1)
	chime: SoundConfig.SoundName, -- carillon à la révélation
}

local LEVELS: { [string]: Level } = {
	Common = {
		order = 1,
		anticipation = 0.7,
		sparks = 14,
		rays = 0.25,
		shake = 0.15,
		zoom = 1,
		bloom = 0,
		flash = 0.35,
		chime = "OpeningChimeSmall",
	},
	Uncommon = {
		order = 2,
		anticipation = 0.8,
		sparks = 20,
		rays = 0.3,
		shake = 0.2,
		zoom = 1.5,
		bloom = 0.2,
		flash = 0.4,
		chime = "OpeningChimeSmall",
	},
	Rare = {
		order = 3,
		anticipation = 1,
		sparks = 32,
		rays = 0.45,
		shake = 0.35,
		zoom = 3,
		bloom = 0.5,
		flash = 0.5,
		chime = "OpeningChimeRare",
	},
	Epic = {
		order = 4,
		anticipation = 1.2,
		sparks = 48,
		rays = 0.6,
		shake = 0.5,
		zoom = 4.5,
		bloom = 0.9,
		flash = 0.6,
		chime = "OpeningChimeEpic",
	},
	Legendary = {
		order = 5,
		anticipation = 1.4,
		sparks = 70,
		rays = 0.8,
		shake = 0.7,
		zoom = 6.5,
		bloom = 1.4,
		flash = 0.75,
		chime = "OpeningChimeLegendary",
	},
	Mythic = {
		order = 6,
		anticipation = 1.5,
		sparks = 90,
		rays = 0.9,
		shake = 0.85,
		zoom = 8,
		bloom = 1.8,
		flash = 0.85,
		chime = "OpeningChimeMythic",
	},
	Divine = {
		order = 8,
		anticipation = 1.5,
		sparks = 110,
		rays = 1,
		shake = 1,
		zoom = 9,
		bloom = 2.2,
		flash = 0.9,
		chime = "OpeningChimeDivine",
	},
}

-- Moments sonores de la séquence -> bruitages de SoundConfig (le carillon est dans LEVELS)
local AUDIO: { [string]: SoundConfig.SoundName } = {
	charge = "OpeningCharge", -- bourdonnement dont la hauteur monte avec la tension
	fizzle = "OpeningFizzle", -- fausse alerte : la lumière grésille
	surge = "OpeningSurge", -- fausse alerte : la rareté grimpe
	impact = "OpeningImpact", -- choc grave à l'ouverture
	card = "OpeningCard", -- chaque carte qui jaillit
}

return table.freeze({
	LEVELS = table.freeze(LEVELS),
	AUDIO = table.freeze(AUDIO),
	CHARGE_PITCH = table.freeze({ 0.8, 2.1 }), -- hauteur du bourdonnement, début et fin de la montée

	ANNOUNCE_AT = 0.45, -- part de l'anticipation après laquelle la lueur prend la couleur de la rareté

	-- Fausse alerte : une rareté plus basse est annoncée, la lumière grésille, puis la vraie rareté éclate.
	-- Toujours vers le HAUT : jamais une rareté annoncée puis retirée.
	FAKE_OUT_CHANCE = 0.15,
	FAKE_OUT_FROM = 3, -- à partir de Rare (order)
	FAKE_OUT_FLOOR = "Uncommon", -- rareté la plus basse annoncée
	FIZZLE_TIME = 0.45,
	SURGE_TIME = 0.65,

	FAST_SPEED = 3, -- toucher pendant la montée : trois fois plus vite
	HITSTOP = 0.07, -- image figée au moment du choc
	CARD_DELAY = 0.07, -- entre deux cartes
	CARD_FLIGHT = 0.55, -- vol d'une carte, du coffre à sa place
	COLUMNS = 5, -- cartes par rangée
})
