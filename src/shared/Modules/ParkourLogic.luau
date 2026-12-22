--!strict
-- Règles des parcours entre le hub et les mondes (pur, testé) : ordre des checkpoints et arrivée.
-- Les checkpoints sont numérotés de 0 (départ) à `finish` (arrivée). Ils se valident dans l'ordre : on ne peut pas
-- atteindre l'arrivée en sautant une partie du parcours. Revenir sur un ancien checkpoint ne fait rien perdre.

local ParkourLogic = {}

export type Step = "None" | "Start" | "Checkpoint" | "Finish" | "Skipped"

-- `current` : dernier checkpoint validé (nil = parcours pas commencé) ; `index` : checkpoint où se trouve le joueur.
-- Renvoie le nouveau checkpoint validé et ce qui vient de se passer.
function ParkourLogic.advance(current: number?, index: number, finish: number): (number?, Step)
	if index == 0 then
		return current or 0, if current == nil then "Start" else "None"
	end
	if current == nil or index > current + 1 then
		return current, "Skipped"
	end
	if index <= current then
		return current, "None"
	end
	return index, if index == finish then "Finish" else "Checkpoint"
end

return table.freeze(ParkourLogic)
