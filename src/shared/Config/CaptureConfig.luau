--!strict
-- Réglages du mini-jeu de capture (ReplicatedStorage.Shared.Config.CaptureConfig).
--
-- Déroulement : la jauge part de START_GAUGE.
-- - Phase « Reel » : chaque clic ajoute de la jauge ; le monstre la fait baisser en continu (decayPerSecond).
-- - Phase « Struggle » (résistance) : une zone bouge sur une barre ; maintenir le clic pousse le curseur
--   vers la droite, relâcher le laisse retomber. Curseur dans la zone : la jauge monte un peu ;
--   en dehors : elle baisse vite. Les clics ne remplissent plus la jauge pendant cette phase.
-- Jauge à 1 = capturé. Jauge à 0 ou temps écoulé = le monstre s'échappe.
-- Toute la simulation tourne sur le serveur ; le client n'envoie que « appuyé / relâché ».

export type Difficulty = {
	decayPerSecond: number, -- perte de jauge en phase Reel
	reelDuration: number, -- durée d'une phase Reel avant une résistance (s)
	struggleDuration: number, -- durée d'une phase de résistance (s)
	zoneWidth: number, -- largeur de la zone (0..1 de la barre)
	zoneSpeed: number, -- vitesse de déplacement de la zone (barre/s)
	jumpChancePerSecond: number, -- probabilité de mouvement brusque par seconde
	insideGainPerSecond: number, -- gain de jauge quand le curseur est dans la zone
	outsideLossPerSecond: number, -- perte de jauge quand le curseur est hors de la zone
	maxDuration: number, -- au-delà, le monstre s'échappe (s)
}

-- Difficulté par rareté de monstre (à équilibrer en jeu).
local DIFFICULTIES: { [string]: Difficulty } = {
	Common = {
		decayPerSecond = 0.06,
		reelDuration = 6,
		struggleDuration = 2,
		zoneWidth = 0.36,
		zoneSpeed = 0.3,
		jumpChancePerSecond = 0,
		insideGainPerSecond = 0.06,
		outsideLossPerSecond = 0.12,
		maxDuration = 30,
	},
	Uncommon = {
		decayPerSecond = 0.09,
		reelDuration = 5,
		struggleDuration = 2.5,
		zoneWidth = 0.32,
		zoneSpeed = 0.4,
		jumpChancePerSecond = 0.05,
		insideGainPerSecond = 0.05,
		outsideLossPerSecond = 0.16,
		maxDuration = 30,
	},
	Rare = {
		decayPerSecond = 0.13,
		reelDuration = 4.5,
		struggleDuration = 3,
		zoneWidth = 0.28,
		zoneSpeed = 0.5,
		jumpChancePerSecond = 0.1,
		insideGainPerSecond = 0.05,
		outsideLossPerSecond = 0.2,
		maxDuration = 35,
	},
	Epic = {
		decayPerSecond = 0.17,
		reelDuration = 4,
		struggleDuration = 3.5,
		zoneWidth = 0.24,
		zoneSpeed = 0.6,
		jumpChancePerSecond = 0.15,
		insideGainPerSecond = 0.04,
		outsideLossPerSecond = 0.24,
		maxDuration = 40,
	},
	Legendary = {
		decayPerSecond = 0.22,
		reelDuration = 3.5,
		struggleDuration = 4,
		zoneWidth = 0.2,
		zoneSpeed = 0.7,
		jumpChancePerSecond = 0.2,
		insideGainPerSecond = 0.04,
		outsideLossPerSecond = 0.28,
		maxDuration = 45,
	},
	Mythic = {
		decayPerSecond = 0.27,
		reelDuration = 3,
		struggleDuration = 4.5,
		zoneWidth = 0.17,
		zoneSpeed = 0.8,
		jumpChancePerSecond = 0.25,
		insideGainPerSecond = 0.035,
		outsideLossPerSecond = 0.32,
		maxDuration = 50,
	},
	Secret = {
		decayPerSecond = 0.33,
		reelDuration = 2.5,
		struggleDuration = 5,
		zoneWidth = 0.14,
		zoneSpeed = 0.95,
		jumpChancePerSecond = 0.3,
		insideGainPerSecond = 0.03,
		outsideLossPerSecond = 0.36,
		maxDuration = 60,
	},
}

local CaptureConfig = {
	DIFFICULTIES = table.freeze(DIFFICULTIES),

	START_GAUGE = 0.3,
	CLICK_GAIN = 0.05, -- gain par clic avant multiplicateurs (grappin, rareté)
	MAX_COUNTED_CLICKS_PER_SECOND = 10, -- clics au-delà ignorés (anti auto-clicker)

	-- Curseur de la phase de résistance (barre de 0 à 1)
	MARKER_HOLD_ACCELERATION = 3.2, -- maintenir : accélère vers la droite
	MARKER_GRAVITY = 2.6, -- relâcher : retombe vers la gauche
	MARKER_MAX_SPEED = 1.2,
	MARKER_BOUNCE = 0.3, -- rebond sur les bords

	-- Réseau
	SNAPSHOT_RATE = 20, -- états envoyés au joueur par seconde
	INPUT_RATE_PER_SECOND = 30, -- messages d'entrée max acceptés par seconde
	INPUT_BURST = 40,

	-- Après une capture réussie
	REEL_IN_DURATION = 0.6, -- animation d'attraction du monstre vers le grappin
	TEST_TARGET_RESPAWN_TIME = 4, -- réapparition des mannequins de test
}

function CaptureConfig.getDifficulty(rarity: string): Difficulty
	return DIFFICULTIES[rarity] or DIFFICULTIES.Common
end

-- Simulation du curseur, partagée : le serveur fait foi, le client l'utilise pour prédire l'affichage.
function CaptureConfig.stepMarker(position: number, velocity: number, holding: boolean, dt: number): (number, number)
	local acceleration = if holding then CaptureConfig.MARKER_HOLD_ACCELERATION else -CaptureConfig.MARKER_GRAVITY
	velocity = math.clamp(velocity + acceleration * dt, -CaptureConfig.MARKER_MAX_SPEED, CaptureConfig.MARKER_MAX_SPEED)
	position += velocity * dt
	if position < 0 then
		position = 0
		velocity = -velocity * CaptureConfig.MARKER_BOUNCE
	elseif position > 1 then
		position = 1
		velocity = -velocity * CaptureConfig.MARKER_BOUNCE
	end
	return position, velocity
end

return table.freeze(CaptureConfig)
