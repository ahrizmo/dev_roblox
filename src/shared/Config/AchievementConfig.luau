--!strict
-- Succès permanents (ReplicatedStorage.Shared.Config.AchievementConfig), payés en Étoiles. Module PUR : testé par Lune.
-- Chaque succès suit un nombre déjà sauvegardé dans le profil (AchievementService.statsOf) : un ancien joueur retrouve
-- donc tout ce qu'il a déjà accompli. Les paliers se réclament dans l'ordre, une seule fois.
-- Aucun succès ne parle d'invocation ni d'achat : il ne doit jamais pousser à payer.
-- Total borné par un test : les Étoiles gratuites paient quelques cordes, pas toute la Boutique.

export type StatId =
	"captures"
	| "streak"
	| "species"
	| "legends"
	| "mutations"
	| "collections"
	| "monsterLevel"
	| "bestWave"
	| "bosses"
	| "infiniteKills"
	| "baseLevel"
	| "parkours"
	| "secrets"

export type Tier = { goal: number, stars: number }

export type AchievementDef = {
	id: string, -- sauvegardé (achievements) : ne pas renommer
	stat: StatId,
	icon: string,
	title: string,
	text: string, -- {n} = objectif du palier en cours
	tiers: { Tier }, -- en ajouter seulement à la fin
}

local function tiers(list: { { number } }): { Tier }
	local result: { Tier } = {}
	for _, pair in list do
		table.insert(result, { goal = pair[1], stars = pair[2] })
	end
	return result
end

local ACHIEVEMENTS: { AchievementDef } = {
	{
		id = "Hunter",
		stat = "captures",
		icon = ":bow:",
		title = "Hunter",
		text = "Capture {n} monsters",
		tiers = tiers({ { 25, 5 }, { 100, 5 }, { 300, 10 }, { 750, 15 }, { 1500, 25 }, { 3000, 40 } }),
	},
	{
		id = "Streak",
		stat = "streak",
		icon = ":fire:",
		title = "Unstoppable",
		text = "Reach a streak of {n} captures",
		tiers = tiers({ { 5, 5 }, { 10, 10 }, { 20, 15 }, { 40, 25 } }),
	},
	{
		id = "Explorer",
		stat = "species",
		icon = ":book:",
		title = "Naturalist",
		text = "Discover {n} species",
		tiers = tiers({ { 5, 5 }, { 15, 10 }, { 30, 15 }, { 45, 20 } }),
	},
	{
		id = "Legends",
		stat = "legends",
		icon = ":crown:",
		title = "Legend Hunter",
		text = "Legendary or better species discovered: {n}",
		tiers = tiers({ { 1, 5 }, { 5, 15 }, { 10, 25 } }),
	},
	{
		id = "Mutations",
		stat = "mutations",
		icon = ":rainbow:",
		title = "Geneticist",
		text = "Collect {n} different mutations",
		tiers = tiers({ { 3, 5 }, { 10, 10 }, { 30, 15 }, { 75, 25 } }),
	},
	{
		id = "Collections",
		stat = "collections",
		icon = ":trophy:",
		title = "Bestiary Master",
		text = "World Bestiaries completed: {n}",
		tiers = tiers({ { 1, 15 }, { 3, 25 }, { 6, 40 } }),
	},
	{
		id = "Trainer",
		stat = "monsterLevel",
		icon = ":up:",
		title = "Trainer",
		text = "Get a monster to level {n}",
		tiers = tiers({ { 3, 5 }, { 6, 10 }, { 10, 15 } }),
	},
	{
		id = "Defender",
		stat = "bestWave",
		icon = ":swords:",
		title = "Defender",
		text = "Clear Campaign wave {n}",
		tiers = tiers({ { 10, 5 }, { 20, 10 }, { 40, 15 }, { 60, 15 }, { 80, 20 }, { 100, 20 }, { 120, 30 } }),
	},
	{
		id = "Bosses",
		stat = "bosses",
		icon = ":skull:",
		title = "Boss Slayer",
		text = "Defeat {n} bosses",
		tiers = tiers({ { 10, 5 }, { 50, 10 }, { 150, 15 }, { 400, 25 } }),
	},
	{
		id = "Infinite",
		stat = "infiniteKills",
		icon = ":infinity:",
		title = "Never Ending",
		text = "Defeat {n} enemies in Endless Mode",
		tiers = tiers({ { 100, 5 }, { 1000, 10 }, { 5000, 20 } }),
	},
	{
		id = "Builder",
		stat = "baseLevel",
		icon = ":castle:",
		title = "Builder",
		text = "Get your base to level {n}",
		tiers = tiers({ { 3, 5 }, { 5, 10 }, { 8, 20 } }),
	},
	{
		id = "Parkour",
		stat = "parkours",
		icon = ":boot:",
		title = "Acrobat",
		text = "Parkours completed: {n}",
		tiers = tiers({ { 1, 5 }, { 3, 10 }, { 6, 20 } }),
	},
	{
		id = "Secrets",
		stat = "secrets",
		icon = ":search:",
		title = "Snooper",
		text = "Secret areas found: {n}",
		tiers = tiers({ { 1, 5 }, { 3, 10 }, { 6, 20 } }),
	},
}

local BY_ID: { [string]: AchievementDef } = {}
for _, def in ACHIEVEMENTS do
	assert(BY_ID[def.id] == nil, `[AchievementConfig] id en double : {def.id}`)
	BY_ID[def.id] = def
end

return table.freeze({
	ACHIEVEMENTS = table.freeze(ACHIEVEMENTS),
	BY_ID = table.freeze(BY_ID),
})
