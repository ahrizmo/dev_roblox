--!strict
-- KeyLabel : nom d'une touche tel qu'il est écrit sur le clavier du joueur (QWERTY, AZERTY, QWERTZ…).
-- Un KeyCode désigne la POSITION de la touche sur un clavier QWERTY : les commandes marchent donc partout sans réglage,
-- mais KeyCode.Q s'appelle « A » en AZERTY. Toujours passer par ici pour afficher une lettre.

local UserInputService = game:GetService("UserInputService")

local KeyLabel = {}

-- Relu à chaque affichage : le joueur peut changer de disposition en cours de partie.
function KeyLabel.of(keyCode: Enum.KeyCode): string
	local text = UserInputService:GetStringForKeyCode(keyCode)
	return if text:match("%S") then text:upper() else keyCode.Name
end

return KeyLabel
