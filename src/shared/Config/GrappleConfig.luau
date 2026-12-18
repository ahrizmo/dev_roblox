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
}

local GRAPPLES: { [string]: GrappleStats } = {
	Starter = {
		displayName = "Grappin d'apprenti",
		rarity = "Common",
		range = 60,
		projectileSpeed = 140,
		cooldown = 1.2,
		ropeStrength = 1.4,
		pullPower = 1,
		clickPower = 1,
		fillSpeed = 1,
		ropeColor = Color3.fromRGB(170, 230, 255),
		projectileColor = Color3.fromRGB(120, 200, 255),
	},
}

local GrappleConfig = {
	GRAPPLES = table.freeze(GRAPPLES),
	DEFAULT_GRAPPLE = "Starter",

	TOOL_NAME = "Grappin",

	-- Tolérance de portée côté serveur (latence, taille des cibles)
	RANGE_TOLERANCE = 6,
	-- Distance max du rayon de visée côté client
	MAX_AIM_DISTANCE = 500,

	-- TEMPORAIRE (étape 2) : durée d'accroche avant le retour automatique du grappin.
	-- Sera remplacé par le mini-jeu de capture à l'étape 3.
	HOOK_HOLD_TIME = 2.5,

	-- Anti-spam (en plus du temps de recharge)
	FIRE_RATE_PER_SECOND = 4,
	FIRE_BURST = 4,

	-- Visuel
	RETRACT_SPEED = 180,
	ROPE_WIDTH = 0.12,
	PROJECTILE_SIZE = 0.6,
}

function GrappleConfig.getStats(grappleId: string): GrappleStats
	return GRAPPLES[grappleId] or GRAPPLES[GrappleConfig.DEFAULT_GRAPPLE]
end

return table.freeze(GrappleConfig)
