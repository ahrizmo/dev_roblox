--!strict
-- Réglages du mini-jeu de capture (ReplicatedStorage.Shared.Config.CaptureConfig).
--
-- Déroulement : la jauge part de START_GAUGE.
-- - Phase « Reel » : chaque clic ajoute de la jauge ; le monstre la fait baisser en continu (decayPerSecond).
-- - Phase « Qte » (résistance), déclenchée toutes les reelDuration secondes : la jauge ET le chrono sont
--   en PAUSE. Une série de qtePrompts touches apparaît, une par une ; il faut appuyer sur la bonne touche
--   (ou toucher la bulle sur mobile) avant la fin du temps qteWindow. Réussite : petit bonus.
--   Raté (trop lent ou mauvaise touche) : la jauge perd qteMissPenalty. Puis retour en phase Reel.
-- Jauge à 1 = capturé. Jauge à 0 ou temps écoulé = le monstre s'échappe.
-- Toute la logique tourne sur le serveur ; le client n'envoie que ses clics et ses réponses au QTE.

export type Difficulty = {
	decayPerSecond: number, -- perte de jauge en phase Reel
	reelDuration: number, -- temps de phase Reel entre deux QTE (s)
	qtePrompts: number, -- nombre de touches par QTE
	qteWindow: number, -- temps pour répondre à chaque touche (s)
	qteMissPenalty: number, -- perte de jauge par touche ratée
	qteSuccessBonus: number, -- gain de jauge par touche réussie
	maxDuration: number, -- temps de phase Reel cumulé au-delà duquel le monstre s'échappe (s)
}

export type DifficultyField =
	"decayPerSecond"
	| "reelDuration"
	| "qtePrompts"
	| "qteWindow"
	| "qteMissPenalty"
	| "qteSuccessBonus"
	| "maxDuration"

-- Ordre d'affichage des champs (panneau de réglage Studio).
local DIFFICULTY_FIELDS: { DifficultyField } = {
	"decayPerSecond",
	"reelDuration",
	"qtePrompts",
	"qteWindow",
	"qteMissPenalty",
	"qteSuccessBonus",
	"maxDuration",
}

-- Difficulté par rareté de monstre (à équilibrer en jeu).
local DIFFICULTIES: { [string]: Difficulty } = {
	Common = {
		decayPerSecond = 0.06,
		reelDuration = 6,
		qtePrompts = 2,
		qteWindow = 1.6,
		qteMissPenalty = 0.08,
		qteSuccessBonus = 0.04,
		maxDuration = 30,
	},
	Uncommon = {
		decayPerSecond = 0.09,
		reelDuration = 5,
		qtePrompts = 3,
		qteWindow = 1.4,
		qteMissPenalty = 0.1,
		qteSuccessBonus = 0.035,
		maxDuration = 30,
	},
	Rare = {
		decayPerSecond = 0.13,
		reelDuration = 4.5,
		qtePrompts = 3,
		qteWindow = 1.2,
		qteMissPenalty = 0.12,
		qteSuccessBonus = 0.03,
		maxDuration = 35,
	},
	Epic = {
		decayPerSecond = 0.17,
		reelDuration = 4,
		qtePrompts = 4,
		qteWindow = 1.05,
		qteMissPenalty = 0.14,
		qteSuccessBonus = 0.03,
		maxDuration = 40,
	},
	Legendary = {
		decayPerSecond = 0.22,
		reelDuration = 3.5,
		qtePrompts = 4,
		qteWindow = 0.9,
		qteMissPenalty = 0.16,
		qteSuccessBonus = 0.025,
		maxDuration = 45,
	},
	Mythic = {
		decayPerSecond = 0.27,
		reelDuration = 3,
		qtePrompts = 5,
		qteWindow = 0.8,
		qteMissPenalty = 0.18,
		qteSuccessBonus = 0.02,
		maxDuration = 50,
	},
	Secret = {
		decayPerSecond = 0.33,
		reelDuration = 2.5,
		qtePrompts = 6,
		qteWindow = 0.7,
		qteMissPenalty = 0.2,
		qteSuccessBonus = 0.02,
		maxDuration = 60,
	},
}

-- Touches du QTE. Index 1..4 ; le serveur tire un index, le client affiche la touche de l'appareil.
-- Manette : pas de A (saut) ; sur mobile / à la souris, on touche / clique la bulle.
export type QteKey = {
	keyboard: Enum.KeyCode,
	gamepad: Enum.KeyCode,
	label: string, -- texte affiché au clavier
	gamepadLabel: string,
}

local QTE_KEYS: { QteKey } = {
	{ keyboard = Enum.KeyCode.Q, gamepad = Enum.KeyCode.ButtonX, label = "Q", gamepadLabel = "X" },
	{ keyboard = Enum.KeyCode.E, gamepad = Enum.KeyCode.ButtonY, label = "E", gamepadLabel = "Y" },
	{ keyboard = Enum.KeyCode.R, gamepad = Enum.KeyCode.ButtonB, label = "R", gamepadLabel = "B" },
	{ keyboard = Enum.KeyCode.F, gamepad = Enum.KeyCode.ButtonR1, label = "F", gamepadLabel = "R1" },
}

local CaptureConfig = {
	DIFFICULTIES = table.freeze(DIFFICULTIES),
	DIFFICULTY_FIELDS = table.freeze(DIFFICULTY_FIELDS),
	QTE_KEYS = table.freeze(QTE_KEYS),

	START_GAUGE = 0.3,
	CLICK_GAIN = 0.05, -- gain par clic avant multiplicateurs du grappin
	MAX_COUNTED_CLICKS_PER_SECOND = 10, -- clics au-delà ignorés (anti auto-clicker)

	QTE_GAP = 0.25, -- pause entre deux touches d'un même QTE (s)
	QTE_LATENCY_GRACE = 0.25, -- délai accordé en plus côté serveur pour compenser la latence (s)
	-- Les grappins améliorent le QTE : fenêtre × fillSpeed, pénalité ÷ pullPower.

	-- Réseau
	SNAPSHOT_RATE = 15, -- états envoyés au joueur par seconde
	INPUT_RATE_PER_SECOND = 30, -- messages d'entrée max acceptés par seconde
	INPUT_BURST = 40,

	-- Après une capture réussie
	REEL_IN_DURATION = 0.6, -- animation d'attraction du monstre vers le grappin
	TEST_TARGET_RESPAWN_TIME = 4, -- réapparition des mannequins de test
}

function CaptureConfig.getBaseDifficulty(rarity: string): Difficulty
	return DIFFICULTIES[rarity] or DIFFICULTIES.Common
end

return table.freeze(CaptureConfig)
