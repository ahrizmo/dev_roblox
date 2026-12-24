--!strict
-- CaptureLogic : difficulté de capture selon la zone. Module PUR, testé par la CI.
-- Les monstres d'une zone résistent à la hauteur du grappin de cette zone : avec lui, au même niveau, chaque rareté est
-- aussi difficile que dans la Forêt avec le Crochet de liane. Un grappin d'une zone précédente y est donc trop faible.

export type Power = { pullPower: number, clickPower: number, fillSpeed: number }

local CaptureLogic = {}

-- Stats du grappin du joueur, rapportées à la résistance de la zone (à utiliser à la place des stats brutes).
function CaptureLogic.effectivePower(stats: Power, zoneGrapple: Power, reference: Power): Power
	return {
		pullPower = stats.pullPower * reference.pullPower / zoneGrapple.pullPower,
		clickPower = stats.clickPower * reference.clickPower / zoneGrapple.clickPower,
		fillSpeed = stats.fillSpeed * reference.fillSpeed / zoneGrapple.fillSpeed,
	}
end

return table.freeze(CaptureLogic)
