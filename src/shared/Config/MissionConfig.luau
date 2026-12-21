--!strict
-- Missions quotidiennes (ReplicatedStorage.Shared.Config.MissionConfig). Module PUR (aucune API Roblox) : testé par Lune.
-- Chaque jour (minuit UTC, vrai délai, aucun faux compte à rebours), le serveur tire DAILY_COUNT missions au hasard,
-- au plus une par groupe. Récompense en pièces par mission, et un bonus quand les trois sont réclamées.

export type MissionKind = "Capture" | "CaptureRarity" | "Streak" | "Pull" | "Wave" | "Upgrade"

export type MissionDef = {
	id: string,
	group: string, -- deux missions du même groupe ne tombent jamais le même jour
	kind: MissionKind,
	target: number,
	minRarity: string?, -- CaptureRarity : rareté minimale du monstre capturé
	text: string, -- texte affiché (le nombre est dans le texte)
	reward: number, -- pièces
}

local function mission(
	id: string,
	group: string,
	kind: MissionKind,
	target: number,
	text: string,
	reward: number,
	minRarity: string?
): MissionDef
	return table.freeze({
		id = id,
		group = group,
		kind = kind,
		target = target,
		text = text,
		reward = reward,
		minRarity = minRarity,
	}) :: MissionDef
end

local MISSIONS: { MissionDef } = {
	mission("Capture5", "capture", "Capture", 5, "Capturer 5 monstres", 150),
	mission("Capture15", "capture", "Capture", 15, "Capturer 15 monstres", 400),
	mission(
		"CaptureUncommon3",
		"rarity",
		"CaptureRarity",
		3,
		"Capturer 3 monstres Peu communs ou mieux",
		250,
		"Uncommon"
	),
	mission("CaptureRare2", "rarity", "CaptureRarity", 2, "Capturer 2 monstres Rares ou mieux", 400, "Rare"),
	mission("CaptureEpic1", "rarity", "CaptureRarity", 1, "Capturer 1 monstre Épique ou mieux", 600, "Epic"),
	mission("Streak3", "streak", "Streak", 3, "Atteindre une série de 3 captures", 200),
	mission("Streak6", "streak", "Streak", 6, "Atteindre une série de 6 captures", 450),
	mission("Pull3", "pull", "Pull", 3, "Faire 3 invocations de grappin", 200),
	mission("Wave3", "wave", "Wave", 3, "Repousser 3 vagues au champ de bataille", 300),
	mission("Upgrade1", "upgrade", "Upgrade", 1, "Améliorer un grappin", 250),
}

local BY_ID: { [string]: MissionDef } = {}
for _, def in MISSIONS do
	assert(BY_ID[def.id] == nil, `[MissionConfig] id en double : {def.id}`)
	BY_ID[def.id] = def
end

local MissionConfig = {
	DAILY_COUNT = 3,
	RESET_PERIOD = 86400, -- un jour : les missions changent à minuit UTC
	-- Bonus quand les DAILY_COUNT missions du jour sont réclamées
	BONUS_COINS = 500,
	BONUS_FRAGMENTS = 10,
	MISSIONS = table.freeze(MISSIONS),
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
