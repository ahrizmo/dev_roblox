--!strict
-- Événements hebdomadaires (ReplicatedStorage.Shared.Config.EventConfig). Module PUR (testé par Lune).
-- Un événement par semaine (du lundi 00:00 UTC au lundi suivant), en rotation dans l'ordre de EVENTS : la date de
-- fin affichée est la vraie (aucun faux compte à rebours). Pendant l'événement, les captures qui correspondent
-- rapportent un bonus de pièces et font avancer des paliers de récompenses (réclamés dans l'ordre, une seule fois).

export type EventTier = {
	goal: number, -- captures comptées nécessaires
	coins: number, -- dans la Forêt (× ZoneConfig.getRewardScale : monde le plus avancé débloqué)
	fragments: number,
}

export type EventDef = {
	id: string,
	displayName: string,
	icon: string,
	description: string,
	minRarity: string?, -- capture comptée si la rareté du monstre est au moins celle-ci
	minStreak: number?, -- capture comptée si la série atteinte est au moins celle-ci
	coinBonus: number, -- bonus de pièces sur les captures comptées (0.25 = +25 %)
	tiers: { EventTier },
}

local EVENTS: { EventDef } = {
	{
		id = "GrandHunt",
		displayName = "Grande chasse",
		icon = "🏹",
		description = "Toutes les captures comptent.",
		coinBonus = 0.1,
		tiers = {
			{ goal = 10, coins = 300, fragments = 0 },
			{ goal = 30, coins = 800, fragments = 10 },
			{ goal = 60, coins = 1500, fragments = 25 },
		},
	},
	{
		id = "RareNight",
		displayName = "Nuit des raretés",
		icon = "🌙",
		description = "Les captures de monstres Rares ou mieux comptent.",
		minRarity = "Rare",
		coinBonus = 0.25,
		tiers = {
			{ goal = 3, coins = 400, fragments = 0 },
			{ goal = 8, coins = 1000, fragments = 15 },
			{ goal = 15, coins = 2000, fragments = 30 },
		},
	},
	{
		id = "StreakFestival",
		displayName = "Festival des séries",
		icon = "🔥",
		description = "Les captures faites avec une série de 3 ou plus comptent.",
		minStreak = 3,
		coinBonus = 0.15,
		tiers = {
			{ goal = 5, coins = 350, fragments = 0 },
			{ goal = 15, coins = 900, fragments = 10 },
			{ goal = 30, coins = 1800, fragments = 25 },
		},
	},
	{
		id = "LegendWeek",
		displayName = "Semaine des légendes",
		icon = "👑",
		description = "Les captures de monstres Légendaires ou mieux comptent.",
		minRarity = "Legendary",
		coinBonus = 0.3,
		tiers = {
			{ goal = 1, coins = 600, fragments = 5 },
			{ goal = 3, coins = 1500, fragments = 20 },
			{ goal = 6, coins = 3000, fragments = 40 },
		},
	},
}

local BY_ID: { [string]: EventDef } = {}
for _, event in EVENTS do
	assert(BY_ID[event.id] == nil, `[EventConfig] id en double : {event.id}`)
	BY_ID[event.id] = event
	table.freeze(event.tiers)
	table.freeze(event)
end

local EventConfig = {
	PERIOD = 7 * 86400, -- une semaine
	EPOCH = 4 * 86400, -- lundi 5 janvier 1970, 00:00 UTC : les semaines commencent le lundi
	EVENTS = table.freeze(EVENTS),
	BY_ID = table.freeze(BY_ID),
}

return table.freeze(EventConfig)
