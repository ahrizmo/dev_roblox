--!strict
-- EscapeLogic : forme des trajets de fuite (module pur, testé). Tout est exprimé de 0 à 1.

local EscapeConfig = require(script.Parent.Parent.Config.EscapeConfig)

type EscapeDef = EscapeConfig.EscapeDef

local EscapeLogic = {}

local BURROW_DIG = 0.18 -- part du tunnel passée à creuser, puis à ressortir, sur place

local function smooth(x: number): number
	local a = math.clamp(x, 0, 1)
	return a * a * (3 - 2 * a)
end

-- Part du chemin parcourue au sol à l'instant alpha.
function EscapeLogic.travel(pose: string, alpha: number): number
	local a = math.clamp(alpha, 0, 1)
	if pose == "Burrow" then
		return smooth((a - BURROW_DIG) / (1 - 2 * BURROW_DIG))
	elseif pose == "Soar" or pose == "Takeoff" then
		return smooth(a)
	end
	return a
end

-- Hauteur (part de EscapeDef.height) à l'instant alpha : nulle au départ et à l'arrivée.
function EscapeLogic.height(pose: string, alpha: number): number
	local a = math.clamp(alpha, 0, 1)
	if pose == "Leap" then
		return 4 * a * (1 - a)
	elseif pose == "Drift" then
		return if a < 0.25 then smooth(a / 0.25) else 1 - (a - 0.25) / 0.75 -- saute, puis plane doucement
	elseif pose == "Soar" or pose == "Takeoff" then
		return math.min(smooth(a / 0.35), smooth((1 - a) / 0.35))
	end
	return 0
end

-- Course (Run) après `elapsed` secondes : facteur de vitesse, déviation (degrés), en plein effort ?, n° de l'effort.
function EscapeLogic.run(def: EscapeDef, elapsed: number): (number, number, boolean, number)
	local cycle = def.burst + def.rest
	local index = math.floor(elapsed / cycle)
	local active = def.rest <= 0 or elapsed - index * cycle < def.burst
	local angle = 0
	if def.zigzagAngle > 0 then
		angle = if (elapsed / def.zigzagPeriod) % 1 < 0.5 then def.zigzagAngle else -def.zigzagAngle
	end
	return if active then def.speed else def.restSpeed, angle, active, index
end

return table.freeze(EscapeLogic)
