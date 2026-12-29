--!strict
-- PromptTimer : chrono d'une touche du QTE côté client. Il ne part qu'une fois la bulle vraiment à l'écran : si l'image se
-- fige au moment où elle apparaît, le cercle attend au lieu d'arriver déjà refermé. Le client prévient alors le serveur
-- ("QteShown"), qui compte le délai à partir de là.
-- Module pur (aucune API Roblox), testé par tests/run.luau.

local MIN_FRAMES = 2 -- la durée de l'image qui dessine la bulle n'est connue qu'à l'image suivante
local MAX_FRAMES = 5 -- appareil toujours lent : on part quand même
local SMOOTH_FRAME = 0.1 -- s : au-delà, l'image était figée

export type PromptTimer = {
	-- À appeler à chaque image : avancée du cercle (0 = ouvert, 1 = refermé), et vrai à l'image où le chrono part.
	step: (dt: number) -> (number, boolean),
}

local PromptTimer = {
	MAX_FRAMES = MAX_FRAMES,
}

function PromptTimer.new(window: number): PromptTimer
	local frames = 0
	local running = false
	local elapsed = 0

	return {
		step = function(dt)
			if running then
				elapsed += dt
				return math.clamp(elapsed / math.max(window, 0.01), 0, 1), false
			end
			frames += 1
			running = frames >= MAX_FRAMES or (frames >= MIN_FRAMES and dt <= SMOOTH_FRAME)
			return 0, running
		end,
	}
end

return table.freeze(PromptTimer)
