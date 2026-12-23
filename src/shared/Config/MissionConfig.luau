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
	reward: number, -- pièces dans la Forêt (× ZoneConfig.getRewardScale : monde le plus avancé débloqué)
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
	mission("Capture5", "capture", "Capture", 5, "Capturer 5 monstres", 100),
	mission("Capture15", "capture", "Capture", 15, "Capturer 15 monstres", 250),
	mission(
		"CaptureUncommon3",
		"rarity",
		"CaptureRarity",
		3,
		"Capturer 3 monstres Peu communs ou mieux",
		150,
		"Uncommon"
	),
	mission("CaptureRare2", "rarity", "CaptureRarity", 2, "Capturer 2 monstres Rares ou mieux", 250, "Rare"),
	mission("CaptureEpic1", "rarity", "CaptureRarity", 1, "Capturer 1 monstre Épique ou mieux", 400, "Epic"),
	mission("Streak3", "streak", "Streak", 3, "Atteindre une série de 3 captures", 150),
	mission("Streak6", "streak", "Streak", 6, "Atteindre une série de 6 captures", 300),
	mission("Pull1", "pull", "Pull", 1, "Faire une invocation", 100),
	mission("Wave3", "wave", "Wave", 3, "Repousser 3 vagues au champ de bataille", 200),
	mission("Upgrade1", "upgrade", "Upgrade", 1, "Améliorer un grappin", 150),
}

local BY_ID: { [string]: MissionDef } = {}
for _, def in MISSIONS do
	assert(BY_ID[def.id] == nil, `[MissionConfig] id en double : {def.id}`)
	BY_ID[def.id] = def
end

local MissionConfig = {
	DAILY_COUNT = 3,
	RESET_PERIOD = 86400, -- un jour : les missions changent à minuit UTC
	-- Bonus quand les DAILY_COUNT missions du jour sont réclamées (pièces × même échelle que les missions)
	BONUS_COINS = 350,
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
