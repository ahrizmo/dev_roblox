--!strict
-- WeightedRandom : tirage pondéré, et probabilités exactes correspondantes.
-- Réutilisé par le spawn des monstres (étape 4) et les gachas (étapes 7 et 8).
-- `odds` renvoie EXACTEMENT les probabilités utilisées par `pick` (même fonction de poids) :
-- c'est ce qui permettra d'afficher des probabilités conformes avant un tirage.

local WeightedRandom = {}

-- Tire un élément proportionnellement à son poids. Renvoie nil si la liste est vide ou si tous les poids sont nuls.
function WeightedRandom.pick<T>(entries: { T }, getWeight: (T) -> number, rng: Random): T?
	local total = 0
	for _, entry in entries do
		total += math.max(0, getWeight(entry))
	end
	if total <= 0 then
		return nil
	end
	local roll = rng:NextNumber() * total
	local last: T? = nil
	for _, entry in entries do
		local weight = math.max(0, getWeight(entry))
		if weight > 0 then
			last = entry
			if roll < weight then
				return entry
			end
			roll -= weight
		end
	end
	return last -- arrondi flottant : dernier élément de poids non nul
end

-- Probabilité (0..1) de chaque élément, dans l'ordre de la liste.
function WeightedRandom.odds<T>(entries: { T }, getWeight: (T) -> number): { number }
	local total = 0
	for _, entry in entries do
		total += math.max(0, getWeight(entry))
	end
	local result = table.create(#entries, 0)
	if total > 0 then
		for index, entry in entries do
			result[index] = math.max(0, getWeight(entry)) / total
		end
	end
	return result
end

return table.freeze(WeightedRandom)
