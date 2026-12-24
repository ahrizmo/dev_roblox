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
	[4] = 3000,
	[5] = 12000,
	[6] = 45000,
	[7] = 130000,
	[8] = 350000,
} :: { [number]: number })

-- Ce que montre chaque niveau (affiché dans la fenêtre du mécanicien) : décors du dossier Tiers/Tier<N> de la base
BaseConfig.LEVEL_DECOR = table.freeze({
	[1] = "Base de départ",
	[2] = "Lanternes sous la porte d'entrée",
	[3] = "Cristaux au pied du grand arbre",
	[4] = "Parapets dorés et bannières",
	[5] = "Quatre braseros",
	[6] = "Seconde machine et griffes d'or",
	[7] = "Îlots flottants et runes de la route",
	[8] = "Grandes tours et couronne du cœur",
} :: { [number]: string })

BaseConfig.MECHANIC_DISTANCE = 10 -- studs : portée de l'invite du mécanicien
BaseConfig.MECHANIC_CHECK_DISTANCE = 25 -- studs : distance revérifiée par le serveur à chaque amélioration

return table.freeze(BaseConfig)
