--!strict
-- CaptureSceneLogic : choisit le duo d'animations de la scène de capture selon l'état du mini-jeu. Module pur, testé.
-- Le mini-jeu commande, la scène suit : rien ici ne retarde ni ne décide une capture.

local CaptureSceneConfig = require(script.Parent.Parent.Config.CaptureSceneConfig)

local CaptureSceneLogic = {}

export type State = {
	clip: string,
	elapsed: number, -- secondes depuis le début du clip
	length: number, -- durée du clip (un tour pour une boucle)
	powerDone: boolean, -- la traction puissante du QTE final en cours a déjà été jouée
}

export type Signals = {
	phase: string, -- "Reel" | "Qte" | "Final"
	gauge: number,
	slipped: boolean, -- touche ratée pendant la résistance, ou QTE final échoué
}

local END_MARGIN = 0.1 -- on quitte un clip non bouclé juste avant sa fin, pendant que sa piste joue encore

local function pullIndex(gauge: number): number
	for i, pull in CaptureSceneConfig.PULLS do
		if gauge < pull.upTo then
			return i
		end
	end
	return #CaptureSceneConfig.PULLS
end

local function pullClip(state: State, gauge: number): string
	local wanted = pullIndex(gauge)
	local current: number? = nil
	for i, pull in CaptureSceneConfig.PULLS do
		if pull.clip == state.clip then
			current = i
		end
	end
	if current == nil or current == wanted then
		return CaptureSceneConfig.PULLS[wanted].clip
	end
	-- Même résultat avec la marge : le seuil est vraiment passé
	local margin = if wanted > current then -CaptureSceneConfig.GAUGE_MARGIN else CaptureSceneConfig.GAUGE_MARGIN
	if state.elapsed < CaptureSceneConfig.MIN_PULL_TIME or pullIndex(gauge + margin) == current then
		return state.clip
	end
	return CaptureSceneConfig.PULLS[wanted].clip
end

-- Clip à jouer maintenant (le même = continuer).
function CaptureSceneLogic.nextClip(state: State, signals: Signals): string
	local running = state.elapsed < state.length - END_MARGIN
	if signals.slipped then
		return "Flee"
	elseif signals.phase == "Final" then
		if state.clip == "Power" and running then
			return "Power"
		end
		return if state.powerDone then "Exhausted" else "Power"
	elseif (state.clip == "Launch" or state.clip == "Flee") and running then
		return state.clip
	elseif signals.phase == "Qte" then
		return "Struggle"
	end
	return pullClip(state, signals.gauge)
end

return table.freeze(CaptureSceneLogic)
