--!strict
-- AimAssist : assistance PURE à la visée tactile du grappin. Reçoit la boîte occupée à l'écran par chaque monstre et
-- classe ceux qui sont assez proches du viseur. Ne fait que proposer une cible : le serveur valide le tir. Testé par la CI.

export type Candidate = {
	-- Boîte à l'écran (pixels)
	left: number,
	top: number,
	right: number,
	bottom: number,
	distance: number, -- distance au joueur (studs)
	current: boolean?, -- déjà visé : gardé un peu plus longtemps, pour que le viseur n'hésite pas entre deux monstres
}

local AimAssist = {}

-- Distance (pixels) d'un point au bord d'une boîte ; 0 à l'intérieur.
function AimAssist.gap(c: Candidate, x: number, y: number): number
	local dx = math.max(c.left - x, 0, x - c.right)
	local dy = math.max(c.top - y, 0, y - c.bottom)
	return math.sqrt(dx * dx + dy * dy)
end

-- Indices des candidats à moins de `radius` pixels du viseur, du meilleur au moins bon : le plus près du viseur, puis
-- (à égalité, ex. deux monstres sous le viseur) le plus près du joueur. `sticky` ≥ 1 : avantage de la cible actuelle.
function AimAssist.rank(candidates: { Candidate }, x: number, y: number, radius: number, sticky: number): { number }
	local gaps: { [number]: number } = {}
	local order: { number } = {}
	for index, candidate in candidates do
		local gap = AimAssist.gap(candidate, x, y)
		if candidate.current then
			gap /= sticky
		end
		if gap <= radius then
			gaps[index] = gap
			table.insert(order, index)
		end
	end
	table.sort(order, function(a, b)
		if gaps[a] ~= gaps[b] then
			return gaps[a] < gaps[b]
		end
		local first, second = candidates[a], candidates[b]
		if first.distance ~= second.distance then
			return first.distance < second.distance
		end
		return a < b
	end)
	return order
end

return table.freeze(AimAssist)
