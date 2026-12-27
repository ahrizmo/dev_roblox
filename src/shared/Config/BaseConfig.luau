--!strict
-- BaseConfig : bases individuelles du champ de bataille (une par joueur, attribuée à l'arrivée) et améliorations
-- vendues par le mécanicien de la base. Module pur (aucune API Roblox), testé par la CI.
-- Niveau N = N socles utilisables (1 à MAX_LEVEL) et décors Tier2…TierN visibles. Niveau 2 offert par la Campagne, les
-- suivants payés en pièces seulement.

local BaseConfig = {}

BaseConfig.MAX_LEVEL = 8
BaseConfig.START_LEVEL = 1

-- Valider la vague FREE_WAVE de la Campagne donne le niveau FREE_LEVEL (2e socle), sans pièces
BaseConfig.FREE_LEVEL = 2
BaseConfig.FREE_WAVE = 1

-- Prix en pièces pour PASSER à ce niveau (les niveaux 1 et 2 sont offerts)
BaseConfig.UPGRADE_COST = table.freeze({
	[3] = 800,
	[4] = 3000,
	[5] = 12000,
	[6] = 45000,
	[7] = 130000,
	[8] = 350000,
} :: { [number]: number })

-- Ce que montre chaque niveau (affiché dans la fenêtre du mécanicien) : décors du dossier Tiers/Tier<N> de la base
BaseConfig.LEVEL_DECOR = table.freeze({
	[1] = "Starter base",
	[2] = "Lanterns under the front gate",
	[3] = "Crystals at the foot of the great tree",
	[4] = "Golden parapets and banners",
	[5] = "Four braziers",
	[6] = "Second machine and golden claws",
	[7] = "Floating islets and road runes",
	[8] = "Great towers and a crown for the core",
} :: { [number]: string })

BaseConfig.MECHANIC_DISTANCE = 10 -- studs : portée de l'invite du mécanicien
BaseConfig.MECHANIC_CHECK_DISTANCE = 25 -- studs : distance revérifiée par le serveur à chaque amélioration

return table.freeze(BaseConfig)
