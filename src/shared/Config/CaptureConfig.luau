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
-- Valeurs pour la Forêt et son grappin ; les autres zones s'en déduisent (Modules/CaptureLogic, GrappleStoreConfig).
-- Le grappin doit compter : à 7 clics/s, le grappin de départ gagne 0,18 de jauge par seconde. La perte continue
-- (decay ÷ pullPower) dépasse ce gain dès le Mythique : il faut alors un meilleur grappin ou des améliorations.
-- Colonnes : decay, reel, qtePrompts, qteWindow, miss, bonus, keyCount, finalPrompts, finalAllowedMisses, maxDuration
local DIFFICULTIES: { [string]: Difficulty } = {
	Common = difficulty(0.04, 3.5, 2, 1.5, 0.08, 0.04, 2, 3, 1, 30),
	Uncommon = difficulty(0.06, 3.25, 2, 1.3, 0.1, 0.04, 2, 3, 1, 30),
	Rare = difficulty(0.085, 3, 3, 1.15, 0.12, 0.035, 3, 4, 1, 30),
	Epic = difficulty(0.12, 2.75, 3, 1, 0.15, 0.03, 3, 5, 1, 30),
	Legendary = difficulty(0.17, 2.5, 4, 0.85, 0.18, 0.025, 4, 5, 1, 30),
	Mythic = difficulty(0.23, 2.25, 4, 0.72, 0.22, 0.02, 4, 6, 1, 30),
	Secret = difficulty(0.3, 2, 5, 0.62, 0.26, 0.02, 4, 7, 1, 30),
}

-- Touches du QTE. Index 1..4 ; le serveur tire un index, le client affiche la touche de l'appareil. Au clavier, un
-- KeyCode est une position QWERTY : la lettre affichée suit le clavier du joueur (client, UI/KeyLabel).
-- Manette : pas de A (saut) ; en tactile, on touche la bulle ; à la souris, elle ne répond pas.
export type QteKey = {
	keyboard: Enum.KeyCode,
	gamepad: Enum.KeyCode,
	gamepadLabel: string,
}

local QTE_KEYS: { QteKey } = {
	{ keyboard = Enum.KeyCode.Q, gamepad = Enum.KeyCode.ButtonX, gamepadLabel = "X" },
	{ keyboard = Enum.KeyCode.E, gamepad = Enum.KeyCode.ButtonY, gamepadLabel = "Y" },
	{ keyboard = Enum.KeyCode.R, gamepad = Enum.KeyCode.ButtonB, gamepadLabel = "B" },
	{ keyboard = Enum.KeyCode.F, gamepad = Enum.KeyCode.ButtonR1, gamepadLabel = "R1" },
}

-- Difficulté propre à une espèce (identifiant de MonsterConfig), en plus de sa rareté ; absente = 1.
-- 1.2 = résiste comme si le grappin était 1,2 fois moins puissant ; 0.8 = plus facile. Agit sur la VRAIE capture
-- (Modules/CaptureLogic.powerAgainst), donc aussi sur l'indicateur. Ex. : ["CraterGolem"] = 1.15
-- Côté grappins, tout se règle dans GrappleConfig (pullPower, clickPower, UPGRADE.POWER_PER_LEVEL).
local MONSTER_RESISTANCE: { [string]: number } = {}

-- Niveau affiché au joueur (jamais de pourcentage), selon l'effort demandé par le monstre : vitesse à laquelle il vide
-- la jauge ÷ gain maximal du grappin (CaptureLogic.effort). 1 = impossible de gagner du terrain en cliquant.
-- Un niveau s'applique jusqu'à son maxEffort compris. La CI compare ces niveaux aux chances réelles simulées.
-- IMPOSSIBLE est à part : il remplace EXTRÊME quand même un joueur parfait échoue (CaptureLogic.isPossible).
export type DifficultyLevel = {
	id: string,
	label: string,
	color: Color3,
	maxEffort: number,
	grappleTooWeak: boolean, -- une fuite à ce niveau peut venir du grappin (message après la fuite)
}

local DIFFICULTY_LEVELS: { DifficultyLevel } = {
	{
		id = "Easy",
		label = "EASY",
		color = Color3.fromRGB(96, 224, 96),
		maxEffort = 0.25,
		grappleTooWeak = false,
	},
	{
		id = "Medium",
		label = "MEDIUM",
		color = Color3.fromRGB(255, 222, 64),
		maxEffort = 0.43,
		grappleTooWeak = false,
	},
	{
		id = "Hard",
		label = "HARD",
		color = Color3.fromRGB(255, 150, 40),
		maxEffort = 0.75,
		grappleTooWeak = true,
	},
	{
		id = "Extreme",
		label = "EXTREME",
		color = Color3.fromRGB(255, 82, 76),
		maxEffort = math.huge,
		grappleTooWeak = true,
	},
}

local IMPOSSIBLE_LEVEL: DifficultyLevel = {
	id = "Impossible",
	label = "IMPOSSIBLE",
	color = Color3.fromRGB(190, 92, 255),
	maxEffort = math.huge,
	grappleTooWeak = true,
}

local CaptureConfig = {
	DIFFICULTIES = table.freeze(DIFFICULTIES),
	MONSTER_RESISTANCE = table.freeze(MONSTER_RESISTANCE),
	DIFFICULTY_LEVELS = table.freeze(DIFFICULTY_LEVELS),
	IMPOSSIBLE_LEVEL = IMPOSSIBLE_LEVEL,
	-- Message « grappin pas assez puissant » : seulement si le joueur a vraiment essayé (sinon la fuite vient de lui)
	WEAK_GRAPPLE_MIN_CLICKS = 2, -- clics comptés par seconde de phase Reel
	WEAK_GRAPPLE_GRACE = 1, -- s laissées pour réagir avant de compter
	WEAK_GRAPPLE_DURATION = 5.5, -- s à l'écran
	DIFFICULTY_FIELDS = table.freeze(DIFFICULTY_FIELDS),
	INTEGER_FIELDS = table.freeze(INTEGER_FIELDS),
	QTE_KEYS = table.freeze(QTE_KEYS),

	START_GAUGE = 0.35,
	CLICK_GAIN = 0.026, -- gain par clic avant multiplicateurs du grappin
	MAX_COUNTED_CLICKS_PER_SECOND = 7, -- clics au-delà ignorés : le grappin compte plus que la vitesse de clic

	PERFECT_BONUS = 0.05, -- combo : QTE de résistance sans aucune erreur
	FINAL_FAIL_GAUGE = 0.5, -- jauge après un QTE final raté
	QTE_GAP = 0.25, -- pause entre deux touches d'un même QTE (s)
	QTE_FIRST_PROMPT_BONUS = 0.3, -- temps en plus sur la première touche de chaque QTE : passer des clics aux touches (s)
	QTE_LATENCY_GRACE = 0.25, -- délai accordé en plus côté serveur, avant le ping du joueur (s)
	QTE_SHOW_WAIT = 2, -- attente maximale de l'affichage de la touche chez le joueur, avant que son délai coure (s)
	QTE_MAX_PING_GRACE = 0.4, -- part du ping ajoutée à ce délai, au plus (s) : un faux ping ne rapporte rien de plus
	-- Les grappins améliorent le QTE : fenêtre × fillSpeed, pénalité ÷ pullPower.

	-- Réseau
	SNAPSHOT_RATE = 15, -- états envoyés au joueur par seconde
	INPUT_RATE_PER_SECOND = 30, -- messages d'entrée max acceptés par seconde
	INPUT_BURST = 40,

	-- Après une capture réussie
	REEL_IN_DURATION = 0.6, -- animation d'attraction du monstre vers le grappin
	TEST_TARGET_RESPAWN_TIME = 4, -- réapparition des mannequins de test
}

table.freeze(IMPOSSIBLE_LEVEL)
local IMPOSSIBLE_ID: string = IMPOSSIBLE_LEVEL.id

function CaptureConfig.getLevel(id: unknown): DifficultyLevel?
	for _, level in DIFFICULTY_LEVELS do
		if level.id == id then
			return level
		end
	end
	return if id == IMPOSSIBLE_ID then IMPOSSIBLE_LEVEL :: any else nil
end

function CaptureConfig.getBaseDifficulty(rarity: string): Difficulty
	return DIFFICULTIES[rarity] or DIFFICULTIES.Common
end

return table.freeze(CaptureConfig)
