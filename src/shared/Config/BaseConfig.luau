--!strict
-- BaseConfig : bases individuelles du champ de bataille (une par joueur, attribuée à l'arrivée) et améliorations
-- vendues par le mécanicien de la base. Module pur (aucune API Roblox), testé par la CI.
-- Niveau N = N socles utilisables (1 à MAX_LEVEL) et décors Tier2…TierN visibles. Payé en pièces seulement.

local BaseConfig = {}

BaseConfig.MAX_LEVEL = 8
BaseConfig.START_LEVEL = 1

-- Prix en pièces pour PASSER à ce niveau (le niveau 1 est offert)
BaseConfig.UPGRADE_COST = table.freeze({
	[2] = 250,
	[3] = 800,
	[4] = 2000,
	[5] = 5000,
	[6] = 12000,
	[7] = 28000,
	[8] = 60000,
} :: { [number]: number })

-- Ce que montre chaque niveau (affiché dans la fenêtre du mécanicien) : décors du dossier Tiers/Tier<N> de la base
BaseConfig.LEVEL_DECOR = table.freeze({
	[1] = "Base de départ",
	[2] = "Lanternes sous l'arche d'entrée",
	[3] = "Cristaux dans le jardin",
	[4] = "Parapets dorés et drapeaux",
	[5] = "Quatre braseros",
	[6] = "Seconde machine et arche de cristal",
	[7] = "Îlots flottants et route lumineuse",
	[8] = "Grande arche et couronne du cœur",
} :: { [number]: string })

BaseConfig.MECHANIC_DISTANCE = 10 -- studs : portée de l'invite du mécanicien
BaseConfig.MECHANIC_CHECK_DISTANCE = 25 -- studs : distance revérifiée par le serveur à chaque amélioration

return table.freeze(BaseConfig)
