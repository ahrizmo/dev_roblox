--!strict
-- Cadeau de remerciement, une seule fois par joueur : un petit pop-up offre des Étoiles et invite à mettre un like.
-- Roblox ne dit pas à un jeu qui a mis un like : le cadeau ne dépend donc PAS du like, et le texte le dit.
-- Ne jamais écrire « like pour recevoir ». Module PUR, testé par Lune.

local ThanksConfig = {
	CAPTURES = 10, -- captures réussies avant le cadeau : le joueur a eu le temps de se faire un avis
	STARS = 25,
}

function ThanksConfig.isReady(totalCaptures: number, received: boolean): boolean
	return not received and totalCaptures >= ThanksConfig.CAPTURES
end

return table.freeze(ThanksConfig)
