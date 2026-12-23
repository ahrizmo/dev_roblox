--!strict
-- Effets sonores (ReplicatedStorage.Shared.Config.SoundConfig).
-- Les fichiers sources sont dans assets/sounds/ (générés par tools/generate_sounds.py).
-- Publiés sur le compte du porteur du projet. Retoucher un son : le régénérer, le republier, puis coller ici
-- son nouvel identifiant ("rbxassetid://123456"). Un id vide = son muet.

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
	| "GeyserRumble"

export type SoundDef = {
	id: string, -- "rbxassetid://..." ou "" (muet)
	volume: number,
	file: string, -- fichier source dans assets/sounds/
}

local SOUNDS: { [SoundName]: SoundDef } = {
	GrappleLaunch = { id = "rbxassetid://118391146725738", volume = 0.6, file = "grapple_launch.wav" },
	GrappleHit = { id = "rbxassetid://136506441745654", volume = 0.7, file = "grapple_hit.wav" },
	CaptureClick = { id = "rbxassetid://104688236264727", volume = 0.35, file = "capture_click.wav" },
	QtePrompt = { id = "rbxassetid://105134080336644", volume = 0.3, file = "qte_prompt.wav" },
	QteSuccess = { id = "rbxassetid://132995408299886", volume = 0.6, file = "qte_success.wav" },
	QteFail = { id = "rbxassetid://96905621879965", volume = 0.3, file = "qte_fail.wav" },
	QtePerfect = { id = "rbxassetid://79958280453279", volume = 0.7, file = "qte_perfect.wav" },
	QteFinal = { id = "rbxassetid://101682890539319", volume = 0.35, file = "qte_final.wav" },
	CoinGain = { id = "rbxassetid://130349078490129", volume = 0.6, file = "coin_gain.wav" },
	Upgrade = { id = "rbxassetid://74972407231696", volume = 0.7, file = "upgrade.wav" },
	GachaRoll = { id = "rbxassetid://128834929866407", volume = 0.6, file = "gacha_roll.wav" },
	GachaReveal = { id = "rbxassetid://90321590867917", volume = 0.8, file = "gacha_reveal.wav" },
	UiClick = { id = "rbxassetid://116907657658401", volume = 0.4, file = "ui_click.wav" },
	CaptureSuccess = { id = "rbxassetid://113038143769992", volume = 0.7, file = "capture_success.wav" },
	CaptureEscape = { id = "rbxassetid://128883513298537", volume = 0.6, file = "capture_escape.wav" },
	-- Attaques des monstres (MonsterAttackFx) : sons placés dans le monde, sur la tête ou le Root du monstre
	MonsterRoar = { id = "rbxassetid://121450646794275", volume = 0.8, file = "monster_roar.wav" },
	MonsterSlam = { id = "rbxassetid://83095722838045", volume = 0.9, file = "monster_slam.wav" },
	MonsterCast = { id = "rbxassetid://74466080707093", volume = 0.7, file = "monster_cast.wav" },
	-- Parcours du volcan (ParkourHazards) : pendant les 0,9 s qui précèdent une éruption
	GeyserRumble = { id = "rbxassetid://115668344967750", volume = 0.8, file = "geyser_rumble.wav" },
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
