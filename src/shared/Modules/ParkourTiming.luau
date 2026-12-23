--!strict
-- Minutage des dangers des parcours (pur, testé) : geysers et rideaux de lave suivent l'horloge du serveur, donc tous
-- les joueurs voient la même chose sans aucun message réseau.
-- Un cycle : repos -> avertissement (`warning` s) -> actif (`active` s). `offset` décale deux pièces voisines.

local ParkourTiming = {}

export type Phase = "Idle" | "Warning" | "Active"

-- `period` <= `active` (ou nul) : toujours actif (mare de lave).
function ParkourTiming.phase(now: number, period: number, active: number, warning: number, offset: number): Phase
	if period <= active then
		return "Active"
	end
	local t = (now + offset) % period
	if t >= period - active then
		return "Active"
	elseif t >= period - active - warning then
		return "Warning"
	end
	return "Idle"
end

-- Va-et-vient d'un nuage : de -1 à 1, sans à-coup, un aller-retour par `period`.
function ParkourTiming.sway(now: number, period: number, offset: number): number
	if period <= 0 then
		return 0
	end
	return math.sin(((now + offset) % period) / period * 2 * math.pi)
end

return table.freeze(ParkourTiming)
