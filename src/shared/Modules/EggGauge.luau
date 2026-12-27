--!strict
-- EggGauge : jauge d'œuf remplie par les captures (pur, sans API Roblox : testé par Lune). Pleine = un œuf gratuit ; le
-- surplus est gardé pour le suivant. Aucun hasard ici : le tirage de l'œuf suit GachaLogic, comme les autres.

local GachaConfig = require(script.Parent.Parent.Config.GachaConfig)

local EggGauge = {}

-- Points d'une capture (rareté inconnue = 1)
function EggGauge.pointsFor(rarity: string): number
	return GachaConfig.EGG_GAUGE.points[rarity] or 1
end

-- Ajoute une capture : renvoie la jauge ensuite, et les œufs gagnés.
function EggGauge.add(gauge: number, rarity: string): (number, number)
	local goal = GachaConfig.EGG_GAUGE.goal
	local total = math.max(0, math.floor(gauge)) + EggGauge.pointsFor(rarity)
	return total % goal, total // goal
end

return table.freeze(EggGauge)
