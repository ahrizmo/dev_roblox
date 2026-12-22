--!strict
-- TailMotion : mouvement des queues articulées des monstres (module pur, testé par tests/run.luau).
-- Deux règles, valables quel que soit le nombre de segments :
--  - la phase s'accumule image par image. Jamais `temps × vitesse variable` : après une heure de jeu, le moindre
--    changement de vitesse ferait sauter la queue de milliers de radians ;
--  - chaque segment hérite des rotations des précédents : l'angle TOTAL est borné, puis partagé entre les segments
--    (sinon une queue de 6 segments se replie dans le corps).

export type State = {
	moving: number, -- 0 (immobile) .. 1 (en marche)
	hooked: number, -- 0 .. 1
	react: number, -- 0 .. 1 (enveloppe de la réaction)
	reactProgress: number, -- 0 .. 1 pendant la réaction
}

local TailMotion = {}

TailMotion.MAX_CURL = 1.5 -- rad, enroulement total une fois accroché
TailMotion.MAX_LIFT = 1.1 -- rad, levée totale de la réaction
TailMotion.LOWER_FACTOR = 0.35 -- la queue s'abat moins bas qu'elle ne se lève (sinon elle traverse le sol)

local SEGMENT_CURL = 0.45
local SEGMENT_LIFT = 0.6
local TREMBLE_SPEED = 19
local SEGMENT_LAG = 0.8 -- retard d'un segment sur le précédent (rad)

-- Vitesse d'ondulation (rad / s) : à ajouter à la phase à chaque image.
function TailMotion.speed(moving: number): number
	return 2 + 3 * moving
end

-- Lacet et tangage (rad) du segment `index` (0 = attaché au corps) d'une queue de `count` segments.
function TailMotion.angles(index: number, count: number, phase: number, clock: number, state: State): (number, number)
	local segments = math.max(1, count)
	local h = state.hooked
	local sway = math.sin(phase - index * SEGMENT_LAG) * (0.12 + 0.18 * state.moving) * (1 - h)
	local curl = math.min(SEGMENT_CURL, TailMotion.MAX_CURL / segments) * h
	local tremble = math.sin(clock * TREMBLE_SPEED + index) * 0.06 * h
	local wave = math.sin(math.pi * 2 * state.reactProgress) * math.min(1, state.react * 3) -- lève puis abat
	if wave < 0 then
		wave *= TailMotion.LOWER_FACTOR
	end
	local lift = math.min(SEGMENT_LIFT, TailMotion.MAX_LIFT / segments)
	return sway - curl + tremble, -lift * wave
end

return table.freeze(TailMotion)
