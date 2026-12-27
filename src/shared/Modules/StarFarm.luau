--!strict
-- StarFarm : Étoiles gagnées en capturant, à rythme limité (pur, sans API Roblox : testé par Lune).
-- 1 Étoile par capture réussie, au plus EconomyConfig.CAPTURE_STARS.PER_HOUR par heure. Un seul nombre est sauvegardé :
-- `readyAt`, l'heure à laquelle toute la réserve sera de nouveau pleine. Quitter puis revenir ne la remplit donc pas.

local EconomyConfig = require(script.Parent.Parent.Config.EconomyConfig)

local StarFarm = {}

local RULE = EconomyConfig.CAPTURE_STARS
local INTERVAL = 3600 / RULE.PER_HOUR -- s pour regagner une Étoile

-- Une capture réussie à l'instant `now` (s) : renvoie les Étoiles gagnées (0 ou 1), le nouveau `readyAt`, et l'attente
-- avant qu'une capture en rapporte de nouveau (s, 0 = tout de suite).
function StarFarm.capture(readyAt: number, now: number): (number, number, number)
	-- Borné : une horloge de serveur en avance ne bloque jamais le joueur longtemps
	local ready = math.clamp(readyAt, now, now + RULE.BURST * INTERVAL)
	local limit = now + (RULE.BURST - 1) * INTERVAL
	local stars = 0
	if ready <= limit then
		stars = 1
		ready += INTERVAL
	end
	return stars, ready, math.max(0, math.ceil(ready - limit))
end

return table.freeze(StarFarm)
