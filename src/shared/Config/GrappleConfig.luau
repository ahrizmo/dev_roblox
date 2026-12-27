--!strict
-- Réglages des grappins (ReplicatedStorage.Shared.Config.GrappleConfig).
-- Le serveur lit les stats ici pour valider les tirs : le client ne peut pas les modifier.

export type GrappleStats = {
	displayName: string,
	rarity: string,
	range: number, -- portée maximale (studs)
	projectileSpeed: number, -- vitesse du projectile (studs/s)
	cooldown: number, -- temps de recharge entre deux tirs (s)
	ropeStrength: number, -- la corde casse si la cible s'éloigne au-delà de range * ropeStrength
	-- Utilisées à partir de l'étape 3 (mini-jeu de capture) :
	pullPower: number, -- puissance d'attraction
	clickPower: number, -- progression de la jauge par clic
	fillSpeed: number, -- multiplicateur de remplissage de la jauge
	-- Apparence
	ropeColor: Color3,
	projectileColor: Color3,
	ropeStyle: string?, -- style de corde équipé (effets de RopeFx, purement visuel)
	trail: boolean?, -- traînée lumineuse derrière le projectile (styles de corde rares, purement visuel)
}

local function grapple(
	displayName: string,
	rarity: string,
	range: number,
	projectileSpeed: number,
	cooldown: number,
	ropeStrength: number,
	pullPower: number,
	clickPower: number,
	fillSpeed: number,
	ropeColor: Color3,
	projectileColor: Color3
): GrappleStats
	return {
		displayName = displayName,
		rarity = rarity,
		range = range,
		projectileSpeed = projectileSpeed,
		cooldown = cooldown,
		ropeStrength = ropeStrength,
		pullPower = pullPower,
		clickPower = clickPower,
		fillSpeed = fillSpeed,
		ropeColor = ropeColor,
		projectileColor = projectileColor,
	}
end

-- Un grappin par zone (GrappleStoreConfig), plus celui de départ. Attraction et puissance de clic : × 1,5 par zone, pour
-- qu'un grappin neuf dépasse toujours légèrement le précédent au niveau 10 (× 1,45).
-- Un grappin par rareté (originaux). Colonnes : portée, vitesse projectile, recharge, résistance corde,
-- attraction, puissance de clic, remplissage (fenêtre QTE). Achetés en pièces, sauf celui de départ.
local GRAPPLES: { [string]: GrappleStats } = {
	Starter = grapple(
		"Apprentice Grapple",
		"Common",
		60,
		140,
		1.2,
		1.4,
		1,
		1,
		1,
		Color3.fromRGB(170, 230, 255),
		Color3.fromRGB(120, 200, 255)
	),
	Vine = grapple(
		"Vine Hook",
		"Uncommon",
		66,
		150,
		1.1,
		1.45,
		1.2,
		1.2,
		1.05,
		Color3.fromRGB(140, 220, 120),
		Color3.fromRGB(90, 190, 80)
	),
	Amber = grapple(
		"Amber Harpoon",
		"Rare",
		72,
		165,
		1.0,
		1.5,
		1.8,
		1.8,
		1.1,
		Color3.fromRGB(255, 190, 90),
		Color3.fromRGB(240, 150, 40)
	),
	Frost = grapple(
		"Frost Grapple",
		"Epic",
		80,
		180,
		0.9,
		1.55,
		2.7,
		2.7,
		1.15,
		Color3.fromRGB(180, 240, 255),
		Color3.fromRGB(110, 200, 255)
	),
	Ember = grapple(
		"Ember Fang",
		"Legendary",
		88,
		200,
		0.8,
		1.6,
		4,
		4,
		1.25,
		Color3.fromRGB(255, 140, 80),
		Color3.fromRGB(255, 80, 40)
	),
	Astral = grapple(
		"Astral Anchor",
		"Mythic",
		96,
		220,
		0.7,
		1.65,
		6,
		6,
		1.35,
		Color3.fromRGB(200, 150, 255),
		Color3.fromRGB(150, 90, 255)
	),
	Destiny = grapple(
		"Thread of Destiny",
		"Divine",
		105,
		240,
		0.6,
		1.7,
		9,
		9,
		1.45,
		Color3.fromRGB(255, 235, 150),
		Color3.fromRGB(255, 210, 60)
	),
}

-- Ordre d'affichage (inventaire, gacha) : du plus commun au plus rare.
local GRAPPLE_ORDER = { "Starter", "Vine", "Amber", "Frost", "Ember", "Astral", "Destiny" }

-- Amélioration : chaque niveau au-delà du 1er ajoute ces bonus (en proportion de la stat de base).
local UPGRADE = {
	MAX_LEVEL = 10,
	-- Coût du passage au niveau suivant = BASE_COST[rareté] × COST_GROWTH^(niveau actuel - 1)
	BASE_COST = {
		Common = 40,
		Uncommon = 60,
		Rare = 300,
		Epic = 600,
		Legendary = 1300,
		Mythic = 3000,
		Divine = 8000,
	} :: { [string]: number },
	COST_GROWTH = 1.6,
	RANGE_PER_LEVEL = 0.03,
	SPEED_PER_LEVEL = 0.03,
	COOLDOWN_PER_LEVEL = 0.03, -- réduction
	POWER_PER_LEVEL = 0.05, -- attraction et puissance de clic
	FILL_PER_LEVEL = 0.02,
}

local GrappleConfig = {
	GRAPPLES = table.freeze(GRAPPLES),
	GRAPPLE_ORDER = table.freeze(GRAPPLE_ORDER),
	UPGRADE = table.freeze(UPGRADE),
	DEFAULT_GRAPPLE = "Starter",

	TOOL_NAME = "Grapple",

	-- Tolérance de portée côté serveur (latence, taille des cibles)
	RANGE_TOLERANCE = 6,
	-- Distance max du rayon de visée côté client
	MAX_AIM_DISTANCE = 500,

	-- Visée tactile (viseur « Griffes ») : proportions de l'écran, donc identiques sur tous les appareils.
	-- L'assistance propose une cible, le serveur valide le tir comme sur PC (portée, obstacles, recharge).
	TOUCH_AIM = table.freeze({
		HEIGHT = 0.38, -- hauteur du viseur (0 = haut, 0,5 = milieu) : au-dessus du personnage, qui cacherait la cible
		RADIUS = 0.12, -- rayon de l'assistance, en part du petit côté de l'écran
		STICKY = 1.3, -- la cible déjà visée est gardée jusqu'à 1,3 fois ce rayon
		REFRESH = 0.06, -- secondes entre deux recherches de cible
	}),

	-- Anti-spam (en plus du temps de recharge)
	FIRE_RATE_PER_SECOND = 4,
	FIRE_BURST = 4,

	-- Visuel
	RETRACT_SPEED = 180,
	ROPE_WIDTH = 0.12,
	PROJECTILE_SIZE = 0.6,
}

-- Stats d'un grappin à un niveau d'amélioration donné (1 = de base).
function GrappleConfig.getStats(grappleId: string, level: number?): GrappleStats
	local base = GRAPPLES[grappleId] or GRAPPLES[GrappleConfig.DEFAULT_GRAPPLE]
	local bonus = math.clamp(math.floor(level or 1), 1, UPGRADE.MAX_LEVEL) - 1
	if bonus == 0 then
		return base
	end
	local stats = table.clone(base)
	stats.range = base.range * (1 + UPGRADE.RANGE_PER_LEVEL * bonus)
	stats.projectileSpeed = base.projectileSpeed * (1 + UPGRADE.SPEED_PER_LEVEL * bonus)
	stats.cooldown = base.cooldown * (1 - UPGRADE.COOLDOWN_PER_LEVEL * bonus)
	stats.pullPower = base.pullPower * (1 + UPGRADE.POWER_PER_LEVEL * bonus)
	stats.clickPower = base.clickPower * (1 + UPGRADE.POWER_PER_LEVEL * bonus)
	stats.fillSpeed = base.fillSpeed * (1 + UPGRADE.FILL_PER_LEVEL * bonus)
	return stats
end

-- Coût en pièces pour passer du niveau `level` au suivant, ou nil au niveau maximum.
function GrappleConfig.getUpgradeCost(grappleId: string, level: number): number?
	if level >= UPGRADE.MAX_LEVEL then
		return nil
	end
	local base = GRAPPLES[grappleId] or GRAPPLES[GrappleConfig.DEFAULT_GRAPPLE]
	local cost = (UPGRADE.BASE_COST[base.rarity] or UPGRADE.BASE_COST.Common) * UPGRADE.COST_GROWTH ^ (level - 1)
	return math.floor(cost / 5 + 0.5) * 5 -- arrondi à 5
end

return table.freeze(GrappleConfig)
