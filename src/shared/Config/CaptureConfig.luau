--!strict
-- Réglages du mini-jeu de capture (ReplicatedStorage.Shared.Config.CaptureConfig).
--
-- Déroulement : la jauge part de START_GAUGE.
-- - Phase « Reel » : chaque clic ajoute de la jauge ; le monstre la fait baisser en continu (decayPerSecond).
-- - Phase « Qte » (résistance), toutes les reelDuration secondes : la jauge ET le chrono sont en PAUSE.
--   qtePrompts touches apparaissent une par une ; il faut presser la bonne avant la fin de qteWindow.
--   Réussie : +qteSuccessBonus. Ratée (trop lent / mauvaise touche) : -qteMissPenalty.
--   Série parfaite (aucune erreur) : +PERFECT_BONUS en plus (combo).
-- - Phase « Final » : dès que la jauge est pleine, un dernier QTE de finalPrompts touches.
--   Au plus finalAllowedMisses erreurs = capturé. Sinon la jauge retombe à FINAL_FAIL_GAUGE et on reprend.
-- Jauge à 0 ou temps écoulé = le monstre s'échappe. Le chrono ne tourne qu'en phase Reel.
-- Toute la logique tourne sur le serveur ; le client n'envoie que ses clics et ses réponses au QTE.

export type Difficulty = {
	decayPerSecond: number, -- perte de jauge en phase Reel
	reelDuration: number, -- temps de phase Reel entre deux QTE (s)
	qtePrompts: number, -- nombre de touches par QTE de résistance
	qteWindow: number, -- temps pour répondre à chaque touche (s)
	qteMissPenalty: number, -- perte de jauge par touche ratée
	qteSuccessBonus: number, -- gain de jauge par touche réussie
	keyCount: number, -- nombre de touches différentes utilisées (1..4) : plus c'est rare, plus il y en a
	finalPrompts: number, -- touches du QTE final
	finalAllowedMisses: number, -- erreurs tolérées au QTE final
	maxDuration: number, -- temps de phase Reel cumulé au-delà duquel le monstre s'échappe (s)
}

export type DifficultyField =
	"decayPerSecond"
	| "reelDuration"
	| "qtePrompts"
	| "qteWindow"
	| "qteMissPenalty"
	| "qteSuccessBonus"
	| "keyCount"
	| "finalPrompts"
	| "finalAllowedMisses"
	| "maxDuration"

-- Ordre d'affichage des champs (panneau de réglage Studio).
local DIFFICULTY_FIELDS: { DifficultyField } = {
	"decayPerSecond",
	"reelDuration",
	"qtePrompts",
	"qteWindow",
	"qteMissPenalty",
	"qteSuccessBonus",
	"keyCount",
	"finalPrompts",
	"finalAllowedMisses",
	"maxDuration",
}

-- Champs entiers (arrondis par le panneau de réglage).
local INTEGER_FIELDS: { DifficultyField } = { "qtePrompts", "keyCount", "finalPrompts", "finalAllowedMisses" }

local function difficulty(
	decay: number,
	reel: number,
	prompts: number,
	window: number,
	miss: number,
	bonus: number,
	keys: number,
	finalPrompts: number,
	finalMisses: number,
	maxDuration: number
): Difficulty
	return {
		decayPerSecond = decay,
		reelDuration = reel,
		qtePrompts = prompts,
		qteWindow = window,
		qteMissPenalty = miss,
		qteSuccessBonus = bonus,
		keyCount = keys,
		finalPrompts = finalPrompts,
		finalAllowedMisses = finalMisses,
		maxDuration = maxDuration,
	}
end

-- Difficulté par rareté de monstre (à équilibrer en jeu avec le panneau « Réglages »).
-- Colonnes : decay, reel, qtePrompts, qteWindow, miss, bonus, keyCount, finalPrompts, finalAllowedMisses, maxDuration
local DIFFICULTIES: { [string]: Difficulty } = {
	Common = difficulty(0.035, 7, 2, 1.9, 0.05, 0.05, 2, 2, 1, 40),
	Uncommon = difficulty(0.05, 6.5, 2, 1.7, 0.06, 0.045, 2, 3, 1, 40),
	Rare = difficulty(0.07, 6, 3, 1.5, 0.07, 0.04, 3, 3, 1, 45),
	Epic = difficulty(0.09, 5.5, 3, 1.35, 0.08, 0.04, 3, 4, 1, 50),
	Legendary = difficulty(0.12, 5, 4, 1.2, 0.09, 0.035, 4, 4, 1, 55),
	Mythic = difficulty(0.15, 4.5, 4, 1.05, 0.1, 0.03, 4, 5, 1, 60),
	Secret = difficulty(0.19, 4, 5, 0.9, 0.12, 0.03, 4, 6, 0, 70),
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
	INTEGER_FIELDS = table.freeze(INTEGER_FIELDS),
	QTE_KEYS = table.freeze(QTE_KEYS),

	START_GAUGE = 0.4,
	CLICK_GAIN = 0.06, -- gain par clic avant multiplicateurs du grappin
	MAX_COUNTED_CLICKS_PER_SECOND = 10, -- clics au-delà ignorés (anti auto-clicker)

	PERFECT_BONUS = 0.08, -- combo : QTE de résistance sans aucune erreur
	FINAL_FAIL_GAUGE = 0.75, -- jauge après un QTE final raté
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
