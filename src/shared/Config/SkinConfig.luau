--!strict
-- Skins de grappin (cosmétiques UNIQUEMENT) : l'objet tenu en main remplace le modèle du grappin équipé, jamais ses stats.
-- Achat direct en Étoiles, à prix fixe, sans hasard. Compatible avec les styles de corde : un style équipé garde ses couleurs.
-- Module PUR (couleurs en {r, g, b}), testé par Lune. Modèles : tools/blender/skins ; mouvements : Modules/SkinMotion.
-- Noms et prix provisoires, à valider par le porteur du projet.

export type Gesture = "Cast" | "Thrust" | "Raise" | "Recoil" | "Fling"

export type Skin = {
	id: string,
	displayName: string,
	description: string,
	rarity: string,
	price: number, -- en Étoiles
	rope: { number }, -- couleur de la corde (r, g, b)
	projectile: { number }, -- couleur de la lumière et des éclats (r, g, b)
	gesture: Gesture, -- geste du bras au lancer
	gripPitch: number, -- inclinaison de l'objet dans la main, en degrés vers le haut
	pullPitch: number?, -- inclinaison minimale quand le monstre tire (la canne se relève au lieu de piquer du nez)
}

local SKINS: { [string]: Skin } = {
	Plunger = {
		id = "Plunger",
		displayName = "Monster Plunger",
		description = "Grumpy suction cup, sticks to everything",
		rarity = "Uncommon",
		price = 120,
		rope = { 120, 225, 200 },
		projectile = { 255, 110, 100 },
		gesture = "Thrust",
		gripPitch = 0,
	},
	Umbrella = {
		id = "Umbrella",
		displayName = "Midseason Umbrella",
		description = "Pops open when thrown",
		rarity = "Rare",
		price = 200,
		rope = { 255, 215, 120 },
		projectile = { 255, 130, 190 },
		gesture = "Raise",
		gripPitch = 12,
	},
	FishingRod = {
		id = "FishingRod",
		displayName = "Old Fisher's Rod",
		description = "Bends and reels on the catch",
		rarity = "Rare",
		price = 220,
		rope = { 235, 250, 255 },
		projectile = { 255, 95, 90 },
		gesture = "Cast",
		gripPitch = 38,
		pullPitch = 34,
	},
	Magnet = {
		id = "Magnet",
		displayName = "Giant Magnet",
		description = "Crackles between its two poles",
		rarity = "Rare",
		price = 220,
		rope = { 120, 245, 255 },
		projectile = { 90, 225, 255 },
		gesture = "Recoil",
		gripPitch = 5,
	},
	SpringGlove = {
		id = "SpringGlove",
		displayName = "Spring Hand",
		description = "Bursts out of its box and grabs",
		rarity = "Epic",
		price = 340,
		rope = { 205, 215, 235 },
		projectile = { 255, 225, 90 },
		gesture = "Recoil",
		gripPitch = 8,
	},
	Kraken = {
		id = "Kraken",
		displayName = "Pocket Octopus",
		description = "Six tentacles, one eye, zero mercy",
		rarity = "Epic",
		price = 360,
		rope = { 190, 130, 255 },
		projectile = { 205, 150, 255 },
		gesture = "Fling",
		gripPitch = 8,
	},
	Dragonet = {
		id = "Dragonet",
		displayName = "Dragonet Jaws",
		description = "Flaps its wings and bites its prey",
		rarity = "Legendary",
		price = 600,
		rope = { 255, 160, 60 },
		projectile = { 255, 120, 40 },
		gesture = "Thrust",
		gripPitch = 10,
	},
	CosmicYoyo = {
		id = "CosmicYoyo",
		displayName = "Cosmic Yo-Yo",
		description = "A galaxy spinning on a string",
		rarity = "Mythic",
		price = 950,
		rope = { 150, 245, 255 },
		projectile = { 190, 120, 255 },
		gesture = "Fling",
		gripPitch = 12,
	},
}

return table.freeze({
	SKINS = SKINS,
	-- Ordre d'affichage : du moins cher au plus cher
	ORDER = { "Plunger", "Umbrella", "FishingRod", "Magnet", "SpringGlove", "Kraken", "Dragonet", "CosmicYoyo" },
	-- Modèle immobile d'un skin dans ReplicatedStorage.GrapplePreviews (à côté des grappins)
	PREVIEW_PREFIX = "Skin_",
})
