--!strict
-- Réglages du joueur (ReplicatedStorage.Shared.Config.SettingsConfig) : sauvegardés dans son profil.
-- Module PUR (testé par la CI) : valeurs par défaut et validation des valeurs envoyées par le client.

export type Effects = "auto" | "full" | "low" | "minimal"

export type TouchSize = "small" | "normal" | "large"

export type Settings = {
	musicVolume: number, -- 0 à 1
	sfxVolume: number, -- 0 à 1
	effects: Effects, -- "auto" : réduits sur écran tactile (Performance s'il rame), complets ailleurs
	showNames: boolean, -- noms des monstres au-dessus d'eux
	autoRetry: boolean, -- Campagne relancée toute seule après une défaite (bouton du bandeau de combat)
	cameraShake: boolean, -- tremblement de caméra (coups de queue, sabots...) ; désactivable par confort
	touchSize: TouchSize, -- taille des boutons tactiles
	leftHanded: boolean, -- boutons tactiles à gauche, joystick à droite
	petSignals: boolean, -- le familier actif signale les monstres de son flair
	vibration: boolean, -- téléphone et manette : accroche, touche ratée
}

local DEFAULTS: Settings = {
	musicVolume = 0.6,
	sfxVolume = 1,
	effects = "auto",
	showNames = true,
	autoRetry = false,
	cameraShake = true,
	touchSize = "normal",
	leftHanded = false,
	petSignals = true,
	vibration = true,
}

local SettingsConfig = {
	DEFAULTS = table.freeze(DEFAULTS),
	VOLUME_STEP = 0.1,
	EFFECTS = { "auto", "full", "low", "minimal" } :: { Effects },
	TOUCH_SIZES = { "small", "normal", "large" } :: { TouchSize },
	TOUCH_SCALES = { small = 0.85, normal = 1, large = 1.2 } :: { [TouchSize]: number },
}

local function isVolume(value: unknown): boolean
	return typeof(value) == "number" and value == value and value >= 0 and value <= 1
end

-- Vrai si (clé, valeur) est un réglage valide. Le serveur n'enregistre rien d'autre.
function SettingsConfig.validate(key: unknown, value: unknown): boolean
	if key == "musicVolume" or key == "sfxVolume" then
		return isVolume(value)
	elseif key == "effects" then
		return value == "auto" or value == "full" or value == "low" or value == "minimal"
	elseif key == "touchSize" then
		return value == "small" or value == "normal" or value == "large"
	elseif
		key == "showNames"
		or key == "cameraShake"
		or key == "autoRetry"
		or key == "leftHanded"
		or key == "petSignals"
		or key == "vibration"
	then
		return typeof(value) == "boolean"
	end
	return false
end

-- Arrondit un volume au pas de réglage (évite d'enregistrer 0.30000000004).
function SettingsConfig.roundVolume(value: number): number
	-- Diviser par le nombre de pas (et non multiplier par 0.1) donne la valeur décimale exacte la plus proche
	local steps = math.floor(1 / SettingsConfig.VOLUME_STEP + 0.5)
	return math.clamp(math.floor(value * steps + 0.5) / steps, 0, 1)
end

return table.freeze(SettingsConfig)
