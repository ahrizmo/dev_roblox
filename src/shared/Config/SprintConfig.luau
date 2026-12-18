--!strict
-- Réglages du sprint et de l'endurance (ReplicatedStorage.Shared.Config.SprintConfig).
-- Lu par le serveur (autorité) et par le client (affichage, effets).

local SprintConfig = {
	-- Vitesses (studs/seconde). 16 = vitesse de marche par défaut de Roblox.
	WALK_SPEED = 16,
	SPRINT_SPEED = 26,

	-- Endurance
	MAX_STAMINA = 100,
	DRAIN_PER_SECOND = 20, -- 5 s de sprint continu avec la jauge pleine
	REGEN_PER_SECOND = 18,
	REGEN_DELAY = 0.8, -- secondes d'attente après l'arrêt du sprint avant de récupérer
	MIN_STAMINA_TO_START = 10, -- en dessous, on ne peut pas commencer un sprint
	EXHAUSTED_RECOVERY = 35, -- une fois épuisé, il faut remonter jusqu'ici pour resprinter

	-- En dessous de cette vitesse horizontale, le joueur est considéré immobile (pas de consommation).
	MOVING_SPEED_THRESHOLD = 2,

	-- Réseau : fréquence max de mise à jour de l'attribut d'endurance
	STAMINA_REPLICATION_INTERVAL = 0.1,

	-- Anti-spam : nombre max de changements d'intention de sprint par seconde et par joueur
	INTENT_RATE_PER_SECOND = 10,
	INTENT_BURST = 15,

	-- Effets client
	FOV_NORMAL = 70,
	FOV_SPRINT = 80,
	FOV_TWEEN_TIME = 0.25,
	STAMINA_BAR_HIDE_DELAY = 1.5, -- la barre disparaît quand elle est pleine depuis ce délai
	LOW_STAMINA_RATIO = 0.25,

	-- Mobile : true = appui pour activer / désactiver ; false = maintenir le bouton
	TOUCH_TOGGLE = true,
}

return table.freeze(SprintConfig)
