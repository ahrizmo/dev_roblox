--!strict
-- CaptureLogic : difficulté de capture selon la zone, et niveau affiché au joueur. Module PUR, testé par la CI.
-- Le serveur (CaptureService) et l'indicateur de visée utilisent les mêmes fonctions : affiché = réel.
-- Les monstres d'une zone résistent à la hauteur du grappin de cette zone : avec lui, au même niveau, chaque rareté est
-- aussi difficile que dans la Forêt avec le Crochet de liane. Un grappin d'une zone précédente y est donc trop faible.

local CaptureConfig = require(script.Parent.Parent.Config.CaptureConfig)
local GrappleConfig = require(script.Parent.Parent.Config.GrappleConfig)
local GrappleStoreConfig = require(script.Parent.Parent.Config.GrappleStoreConfig)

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

-- Puissance du grappin (améliorations comprises) face à un monstre : zone avancée et résistance propre à l'espèce.
function CaptureLogic.powerAgainst(stats: Power, zoneId: unknown, monsterId: unknown): Power
	local power = CaptureLogic.effectivePower(
		stats,
		GrappleConfig.GRAPPLES[GrappleStoreConfig.getZoneGrapple(zoneId)],
		GrappleConfig.GRAPPLES[GrappleStoreConfig.REFERENCE_GRAPPLE]
	)
	local resistance = if typeof(monsterId) == "string" then CaptureConfig.MONSTER_RESISTANCE[monsterId] or 1 else 1
	power.pullPower /= resistance
	power.clickPower /= resistance
	return power
end

-- Effort demandé : perte de jauge par seconde ÷ gain au rythme maximal compté (mêmes formules que CaptureService).
function CaptureLogic.effort(difficulty: CaptureConfig.Difficulty, power: Power): number
	local loss = difficulty.decayPerSecond / power.pullPower
	return loss / (CaptureConfig.CLICK_GAIN * CaptureConfig.MAX_COUNTED_CLICKS_PER_SECOND * power.clickPower)
end

function CaptureLogic.levelFor(difficulty: CaptureConfig.Difficulty, power: Power): CaptureConfig.DifficultyLevel
	local effort = CaptureLogic.effort(difficulty, power)
	local levels = CaptureConfig.DIFFICULTY_LEVELS
	for _, level in levels do
		if effort <= level.maxEffort then
			return level
		end
	end
	return levels[#levels]
end

-- Fuite due au grappin ? Oui s'il est trop faible ET que le joueur a cliqué (clicks : clics comptés ; reelTime : s).
function CaptureLogic.isGrappleToBlame(level: CaptureConfig.DifficultyLevel, clicks: number, reelTime: number): boolean
	local expected = CaptureConfig.WEAK_GRAPPLE_MIN_CLICKS * (reelTime - CaptureConfig.WEAK_GRAPPLE_GRACE)
	return level.grappleTooWeak and clicks >= math.max(1, expected)
end

return table.freeze(CaptureLogic)
