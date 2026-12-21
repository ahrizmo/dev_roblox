--!strict
-- Effets sonores (ReplicatedStorage.Shared.Config.SoundConfig).
-- Les fichiers sources sont dans assets/sounds/ (générés par tools/generate_sounds.py).
-- Pour les activer : les importer dans Roblox (Asset Manager > Import), puis coller ici chaque
-- identifiant sous la forme "rbxassetid://123456". Tant qu'un id est vide, le son est simplement muet.

export type SoundName =
	"GrappleLaunch"
	| "GrappleHit"
	| "CaptureClick"
	| "QtePrompt"
	| "QteSuccess"
	| "QteFail"
	| "QtePerfect"
	| "QteFinal"
	| "CoinGain"
	| "Upgrade"
	| "GachaRoll"
	| "GachaReveal"
	| "UiClick"
	| "CaptureSuccess"
	| "CaptureEscape"
	| "MonsterRoar"
	| "MonsterSlam"
	| "MonsterCast"

export type SoundDef = {
	id: string, -- "rbxassetid://..." ou "" (muet)
	volume: number,
	file: string, -- fichier source dans assets/sounds/
}

local SOUNDS: { [SoundName]: SoundDef } = {
	GrappleLaunch = { id = "", volume = 0.6, file = "grapple_launch.wav" },
	GrappleHit = { id = "", volume = 0.7, file = "grapple_hit.wav" },
	CaptureClick = { id = "", volume = 0.35, file = "capture_click.wav" },
	QtePrompt = { id = "", volume = 0.6, file = "qte_prompt.wav" },
	QteSuccess = { id = "", volume = 0.6, file = "qte_success.wav" },
	QteFail = { id = "", volume = 0.6, file = "qte_fail.wav" },
	QtePerfect = { id = "", volume = 0.7, file = "qte_perfect.wav" },
	QteFinal = { id = "", volume = 0.7, file = "qte_final.wav" },
	CoinGain = { id = "", volume = 0.6, file = "coin_gain.wav" },
	Upgrade = { id = "", volume = 0.7, file = "upgrade.wav" },
	GachaRoll = { id = "", volume = 0.6, file = "gacha_roll.wav" },
	GachaReveal = { id = "", volume = 0.8, file = "gacha_reveal.wav" },
	UiClick = { id = "", volume = 0.4, file = "ui_click.wav" },
	CaptureSuccess = { id = "", volume = 0.7, file = "capture_success.wav" },
	CaptureEscape = { id = "", volume = 0.6, file = "capture_escape.wav" },
	-- Attaques des monstres (MonsterAttackFx) : sons placés dans le monde, sur la tête ou le Root du monstre
	MonsterRoar = { id = "", volume = 0.8, file = "monster_roar.wav" },
	MonsterSlam = { id = "", volume = 0.9, file = "monster_slam.wav" },
	MonsterCast = { id = "", volume = 0.7, file = "monster_cast.wav" },
}

-- Musique d'ambiance : à choisir dans le Creator Store (onglet Audio, musiques sous licence Roblox).
-- Id vide = pas de musique. Le joueur pourra la couper (réglages, étape 10).
local MUSIC = table.freeze({
	id = "",
	volume = 0.25,
})

return table.freeze({
	SOUNDS = table.freeze(SOUNDS),
	MUSIC = MUSIC,
})
