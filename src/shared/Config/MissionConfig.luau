--!strict
-- Missions du jour et de la semaine (ReplicatedStorage.Shared.Config.MissionConfig). Module PUR (aucune API Roblox) : testé par Lune.
-- À chaque période (jour : minuit UTC ; semaine : lundi 00:00 UTC ; vrais délais), le serveur tire `count` missions au
-- hasard, au plus une par groupe, sans reprendre celles de la période précédente. Payées en Étoiles seulement : par mission, et un coffre quand toutes sont réclamées.
-- Les succès permanents, payés en Étoiles, sont dans AchievementConfig.

export type MissionKind =
	"Capture"
	| "CaptureRarity"
	| "Streak"
	| "Perfect"
	| "PerfectStreak"
	| "Mutation"
	| "Pull"
	| "Wave"
	| "Upgrade"
	| "LevelUp"

export type MissionDef = {
	id: string, -- unique, jour et semaine confondus (sauvegardé)
	group: string, -- deux missions du même groupe ne tombent jamais ensemble
	kind: MissionKind,
	target: number,
	minRarity: string?, -- CaptureRarity : rareté minimale du monstre capturé
	text: string, -- texte affiché (le nombre est dans le texte)
	stars: number, -- Étoiles gagnées (jamais de pièces)
}

export type PeriodId = "Daily" | "Weekly"

export type PeriodDef = {
	length: number, -- secondes
	epoch: number, -- début d'une période de référence (os.time)
	count: number, -- missions tirées
	missions: { MissionDef },
	-- Coffre, quand toutes les missions de la période sont réclamées
	bonusStars: number,
}

local function mission(
	id: string,
	group: string,
	kind: MissionKind,
	target: number,
	text: string,
	stars: number,
	minRarity: string?
): MissionDef
	return table.freeze({
		id = id,
		group = group,
		kind = kind,
		target = target,
		text = text,
		stars = stars,
		minRarity = minRarity,
	}) :: MissionDef
end

-- Chaque groupe a au moins deux missions : MissionLogic.pick écarte celles de la période précédente (rotation).
local DAILY: { MissionDef } = {
	mission("Capture5", "capture", "Capture", 5, "Capture 5 monsters", 1),
	mission("Capture10", "capture", "Capture", 10, "Capture 10 monsters", 1),
	mission("Capture15", "capture", "Capture", 15, "Capture 15 monsters", 2),
	mission("CaptureUncommon3", "rarity", "CaptureRarity", 3, "Capture 3 Uncommon or better monsters", 1, "Uncommon"),
	mission("CaptureRare2", "rarity", "CaptureRarity", 2, "Capture 2 Rare or better monsters", 2, "Rare"),
	mission("CaptureEpic1", "rarity", "CaptureRarity", 1, "Capture 1 Epic or better monster", 3, "Epic"),
	mission("Streak3", "streak", "Streak", 3, "Reach a streak of 3 captures", 1),
	mission("Streak6", "streak", "Streak", 6, "Reach a streak of 6 captures", 2),
	mission("Streak8", "streak", "Streak", 8, "Reach a streak of 8 captures", 3),
	mission("Perfect2", "perfect", "Perfect", 2, "Make 2 perfect captures (no mistakes)", 1),
	mission("Perfect3", "perfect", "Perfect", 3, "Make 3 perfect captures (no mistakes)", 1),
	mission("Perfect5", "perfect", "Perfect", 5, "Make 5 perfect captures (no mistakes)", 3),
	mission("PerfectRow2", "perfectStreak", "PerfectStreak", 2, "Make 2 perfect captures in a row", 1),
	mission("PerfectRow3", "perfectStreak", "PerfectStreak", 3, "Make 3 perfect captures in a row", 2),
	mission("Mutation1", "mutation", "Mutation", 1, "Capture 1 mutated monster", 1),
	mission("Mutation2", "mutation", "Mutation", 2, "Capture 2 mutated monsters", 3),
	mission("Wave3", "wave", "Wave", 3, "Clear 3 Campaign waves", 1),
	mission("Wave5", "wave", "Wave", 5, "Clear 5 Campaign waves", 2),
	mission("Wave8", "wave", "Wave", 8, "Clear 8 Campaign waves", 3),
	mission("Upgrade1", "upgrade", "Upgrade", 1, "Upgrade a grapple", 1),
	mission("Upgrade2", "upgrade", "Upgrade", 2, "Upgrade your grapples 2 times", 1),
	mission("LevelUp2", "levelUp", "LevelUp", 2, "Level up your monsters 2 times", 1),
	mission("LevelUp4", "levelUp", "LevelUp", 4, "Level up your monsters 4 times", 2),
	mission("Pull1", "pull", "Pull", 1, "Do one summon", 1), -- plus jamais tirée (MissionLogic.isAvailable)
}

local WEEKLY: { MissionDef } = {
	mission("WeekCapture100", "capture", "Capture", 100, "Capture 100 monsters", 5),
	mission("WeekCapture150", "capture", "Capture", 150, "Capture 150 monsters", 6),
	mission("WeekCapture200", "capture", "Capture", 200, "Capture 200 monsters", 8),
	mission("WeekRare30", "rarity", "CaptureRarity", 30, "Capture 30 Rare or better monsters", 6, "Rare"),
	mission("WeekEpic12", "rarity", "CaptureRarity", 12, "Capture 12 Epic or better monsters", 6, "Epic"),
	mission("WeekLegendary4", "rarity", "CaptureRarity", 4, "Capture 4 Legendary or better monsters", 8, "Legendary"),
	mission("WeekStreak15", "streak", "Streak", 15, "Reach a streak of 15 captures", 5),
	mission("WeekStreak20", "streak", "Streak", 20, "Reach a streak of 20 captures", 6),
	mission("WeekStreak25", "streak", "Streak", 25, "Reach a streak of 25 captures", 8),
	mission("WeekPerfect20", "perfect", "Perfect", 20, "Make 20 perfect captures (no mistakes)", 5),
	mission("WeekPerfect30", "perfect", "Perfect", 30, "Make 30 perfect captures (no mistakes)", 6),
	mission("WeekPerfect40", "perfect", "Perfect", 40, "Make 40 perfect captures (no mistakes)", 8),
	mission("WeekPerfectRow5", "perfectStreak", "PerfectStreak", 5, "Make 5 perfect captures in a row", 6),
	mission("WeekPerfectRow7", "perfectStreak", "PerfectStreak", 7, "Make 7 perfect captures in a row", 8),
	mission("WeekMutation10", "mutation", "Mutation", 10, "Capture 10 mutated monsters", 6),
	mission("WeekMutation15", "mutation", "Mutation", 15, "Capture 15 mutated monsters", 8),
	mission("WeekWave30", "wave", "Wave", 30, "Clear 30 Campaign waves", 5),
	mission("WeekWave40", "wave", "Wave", 40, "Clear 40 Campaign waves", 6),
	mission("WeekWave50", "wave", "Wave", 50, "Clear 50 Campaign waves", 8),
	mission("WeekUpgrade5", "upgrade", "Upgrade", 5, "Upgrade your grapples 5 times", 5),
	mission("WeekUpgrade8", "upgrade", "Upgrade", 8, "Upgrade your grapples 8 times", 6),
	mission("WeekLevelUp20", "levelUp", "LevelUp", 20, "Level up your monsters 20 times", 5),
	mission("WeekLevelUp30", "levelUp", "LevelUp", 30, "Level up your monsters 30 times", 6),
}

local PERIODS: { [PeriodId]: PeriodDef } = {
	Daily = table.freeze({
		length = 86400,
		epoch = 0,
		count = 5,
		missions = table.freeze(DAILY),
		bonusStars = 5,
	}) :: PeriodDef,
	Weekly = table.freeze({
		length = 604800,
		epoch = 345600, -- lundi 5 janvier 1970, 00:00 UTC
		count = 5,
		missions = table.freeze(WEEKLY),
		bonusStars = 20,
	}) :: PeriodDef,
}

local BY_ID: { [string]: MissionDef } = {}
for _, period in PERIODS do
	for _, def in period.missions do
		assert(BY_ID[def.id] == nil, `[MissionConfig] id en double : {def.id}`)
		BY_ID[def.id] = def
	end
end

local MissionConfig = {
	PERIODS = table.freeze(PERIODS),
	PERIOD_ORDER = table.freeze({ "Daily", "Weekly" }) :: { PeriodId },
	BY_ID = table.freeze(BY_ID),
	-- Ordre des raretés de monstre (sans dépendre de RarityConfig, qui utilise Color3 et n'est pas pur)
	RARITY_ORDER = table.freeze({
		Common = 1,
		Uncommon = 2,
		Rare = 3,
		Epic = 4,
		Legendary = 5,
		Mythic = 6,
		Secret = 7,
	}) :: { [string]: number },
}

return table.freeze(MissionConfig)
