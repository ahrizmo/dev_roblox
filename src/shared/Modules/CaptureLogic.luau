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

-- Un joueur parfait (rythme maximal compté tenu sans relâche, aucune touche ratée) peut-il remplir la jauge à temps ?
-- Mêmes règles que CaptureService. Non = IMPOSSIBLE : la CI vérifie que même le joueur expert simulé échoue toujours.
function CaptureLogic.isPossible(difficulty: CaptureConfig.Difficulty, power: Power): boolean
	local clicks = CaptureConfig.CLICK_GAIN * CaptureConfig.MAX_COUNTED_CLICKS_PER_SECOND * power.clickPower
	local perSecond = clicks - difficulty.decayPerSecond / power.pullPower
	local qteGain = math.max(1, difficulty.qtePrompts) * difficulty.qteSuccessBonus + CaptureConfig.PERFECT_BONUS
	local reel = math.max(0.5, difficulty.reelDuration) -- réglage Studio à 0 : pas de boucle sans fin
	local gauge, left = CaptureConfig.START_GAUGE, difficulty.maxDuration
	while left > 0 do
		gauge += perSecond * math.min(reel, left)
		left -= reel
		if gauge <= 0 then
			return false
		end
		if left > 0 then
			gauge += qteGain -- résistance : jauge et chrono en pause, que des bonus
		end
		if gauge >= 1 then
			return true
		end
	end
	return false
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

-- Niveau affiché : comme levelFor, mais IMPOSSIBLE quand même un joueur parfait échouerait.
function CaptureLogic.shownLevelFor(difficulty: CaptureConfig.Difficulty, power: Power): CaptureConfig.DifficultyLevel
	local level = CaptureLogic.levelFor(difficulty, power)
	if level.maxEffort == math.huge and not CaptureLogic.isPossible(difficulty, power) then
		return CaptureConfig.IMPOSSIBLE_LEVEL
	end
	return level
end

export type Advice = { grappleId: string, level: number }

-- Grappin conseillé contre un monstre trop fort : le plus petit effort du joueur qui ramène la capture à DIFFICILE ou
-- moins. D'abord son grappin actuel amélioré, sinon le premier grappin plus puissant qui suffit, au niveau le plus bas.
-- nil = aucun grappin ne suffit.
function CaptureLogic.adviceFor(
	difficulty: CaptureConfig.Difficulty,
	zoneId: unknown,
	monsterId: unknown,
	grappleId: string,
	level: number
): Advice?
	local function firstLevel(id: string, from: number): number?
		for candidate = from, GrappleConfig.UPGRADE.MAX_LEVEL do
			local power = CaptureLogic.powerAgainst(GrappleConfig.getStats(id, candidate), zoneId, monsterId)
			if CaptureLogic.levelFor(difficulty, power).maxEffort < math.huge then
				return candidate
			end
		end
		return nil
	end
	local upgraded = firstLevel(grappleId, level + 1)
	if upgraded then
		return { grappleId = grappleId, level = upgraded }
	end
	local current = table.find(GrappleConfig.GRAPPLE_ORDER, grappleId) or 0
	for index = current + 1, #GrappleConfig.GRAPPLE_ORDER do
		local id = GrappleConfig.GRAPPLE_ORDER[index]
		local needed = firstLevel(id, 1)
		if needed then
			return { grappleId = id, level = needed }
		end
	end
	return nil
end

-- Fuite due au grappin ? Oui s'il est trop faible ET que le joueur a cliqué (clicks : clics comptés ; reelTime : s).
function CaptureLogic.isGrappleToBlame(level: CaptureConfig.DifficultyLevel, clicks: number, reelTime: number): boolean
	local expected = CaptureConfig.WEAK_GRAPPLE_MIN_CLICKS * (reelTime - CaptureConfig.WEAK_GRAPPLE_GRACE)
	return level.grappleTooWeak and clicks >= math.max(1, expected)
end

-- Temps affiché pour répondre à une touche : un meilleur grappin l'élargit, la première de chaque QTE dure un peu plus.
-- `index` = numéro de la touche dans son QTE (1 = la première).
function CaptureLogic.promptWindow(difficulty: CaptureConfig.Difficulty, power: Power, index: number): number
	local bonus = if index == 1 then CaptureConfig.QTE_FIRST_PROMPT_BONUS else 0
	return difficulty.qteWindow * power.fillSpeed + bonus
end

-- Délai accordé par le serveur après la fenêtre d'une touche : la touche met un trajet à arriver, la réponse un autre.
function CaptureLogic.latencyGrace(ping: number): number
	local trip = if ping == ping then math.clamp(ping, 0, CaptureConfig.QTE_MAX_PING_GRACE) else 0
	return CaptureConfig.QTE_LATENCY_GRACE + trip
end

-- Heure limite d'une touche. Tant que le client n'a pas dit qu'elle est à l'écran, on lui laisse QTE_SHOW_WAIT de plus
-- (message lent, image figée) ; une fois affichée, il a la fenêtre normale. Taire l'affichage ne rapporte que ce délai.
function CaptureLogic.promptDeadline(now: number, window: number, ping: number): number
	return now + window + CaptureLogic.latencyGrace(ping) + CaptureConfig.QTE_SHOW_WAIT
end

-- Ne fait que rapprocher l'heure limite : ce message ne peut jamais donner de temps en plus.
function CaptureLogic.shownDeadline(deadline: number, now: number, window: number, ping: number): number
	return math.min(deadline, now + window + CaptureLogic.latencyGrace(ping))
end

return table.freeze(CaptureLogic)
