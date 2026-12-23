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

return table.freeze(ParkourTiming)
