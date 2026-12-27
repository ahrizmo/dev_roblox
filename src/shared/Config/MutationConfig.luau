--!strict
-- MutationConfig : mutations des monstres (module pur, testé). Une mutation est tirée par le serveur à l'APPARITION
-- du monstre (visible de loin), jamais vendue ni influencée par des Robux.
-- Les chances affichées dans le bestiaire viennent de MutationLogic.odds, le même code que le tirage.
-- Couleurs en { r, v, b } : aucune API Roblox ici.

export type MutationDef = {
	id: string,
	displayName: string, -- accolé au nom du monstre (« Falotin doré »)
	icon: string,
	weight: number, -- sur 1 000 (poids total, NONE_WEIGHT compris)
	coinMultiplier: number, -- pièces de la capture
	damageMultiplier: number, -- dégâts du monstre posé au champ de bataille
	effect: string?, -- "Slow" | "Burn" | "Pierce" : effet de ses coups (voir MutationLogic)
	effectText: string, -- description affichée
	color: { number },
	tint: number, -- 0..1 : part de la couleur dans la teinte du modèle
	transparency: number, -- transparence ajoutée au modèle
	scale: number, -- taille du modèle (bornée par MAX_SCALED_HEIGHT)
}

local MUTATIONS: { MutationDef } = {
	{
		id = "Golden",
		displayName = "Golden",
		icon = ":gold:",
		weight = 40,
		coinMultiplier = 2,
		damageMultiplier = 1.15,
		effect = nil,
		effectText = "+15% damage",
		color = { 255, 200, 50 },
		tint = 0.7,
		transparency = 0,
		scale = 1,
	},
	{
		id = "Giant",
		displayName = "Giant",
		icon = ":giant:",
		weight = 30,
		coinMultiplier = 1.5,
		damageMultiplier = 1.25,
		effect = nil,
		effectText = "+25% damage",
		color = { 230, 120, 90 },
		tint = 0,
		transparency = 0,
		scale = 1.4,
	},
	{
		id = "Frozen",
		displayName = "Frosted",
		icon = ":snow:",
		weight = 25,
		coinMultiplier = 1.5,
		damageMultiplier = 1,
		effect = "Slow",
		effectText = "slows enemies",
		color = { 130, 215, 255 },
		tint = 0.6,
		transparency = 0,
		scale = 1,
	},
	{
		id = "Burning",
		displayName = "Burning",
		icon = ":fire:",
		weight = 25,
		coinMultiplier = 1.5,
		damageMultiplier = 1,
		effect = "Burn",
		effectText = "burns enemies",
		color = { 255, 95, 40 },
		tint = 0.55,
		transparency = 0,
		scale = 1,
	},
	{
		id = "Spectral",
		displayName = "Spectral",
		icon = ":ghost:",
		weight = 10,
		coinMultiplier = 3,
		damageMultiplier = 1,
		effect = "Pierce",
		effectText = "ignores armor",
		color = { 150, 255, 225 },
		tint = 0.75,
		transparency = 0.45,
		scale = 1,
	},
	{
		id = "Prismatic",
		displayName = "Prismatic",
		icon = ":rainbow:",
		weight = 3,
		coinMultiplier = 5,
		damageMultiplier = 1.75,
		effect = nil,
		effectText = "+75% damage",
		color = { 255, 140, 240 },
		tint = 0.65, -- chaque pièce prend une teinte différente de l'arc-en-ciel (MonsterBuilder)
		transparency = 0,
		scale = 1,
	},
}

local MutationConfig = {
	MUTATIONS = MUTATIONS,
	NONE_WEIGHT = 867, -- monstre normal ; total = 1 000

	-- Un monstre agrandi ne dépasse pas cette hauteur de hitbox (studs), pour les très grandes espèces
	MAX_SCALED_HEIGHT = 24,

	-- Effets des coups au champ de bataille. Ils ne se cumulent pas : un nouveau coup les prolonge.
	SLOW_FACTOR = 0.2, -- part de vitesse retirée
	SLOW_FACTOR_BOSS = 0.1,
	SLOW_DURATION = 1.5, -- s
	BURN_SHARE = 0.6, -- dégâts de brûlure = cette part des dégâts du coup, étalés sur BURN_DURATION
	BURN_DURATION = 3, -- s
}

return table.freeze(MutationConfig)
