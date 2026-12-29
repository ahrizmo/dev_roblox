--!strict
-- SessionGate : un seul passage à la fois par joueur dans CE serveur (module pur, testé par Lune).
-- Pourquoi : le verrou de session du DataStore protège d'un AUTRE serveur. Un joueur qui quitte et revient tout de suite
-- sur le même serveur a le même identifiant de session : son nouveau chargement pouvait lire la donnée d'avant la
-- dernière sauvegarde, puis perdre le verrou que cette sauvegarde libérait. Il attend maintenant son tour.

export type Gate = { [number]: unknown } -- UserId -> passage en cours (l'objet Player)

local SessionGate = {}

function SessionGate.new(): Gate
	return {}
end

-- Vrai si `owner` détient maintenant le passage de ce joueur
function SessionGate.acquire(gate: Gate, userId: number, owner: unknown): boolean
	if gate[userId] ~= nil and gate[userId] ~= owner then
		return false
	end
	gate[userId] = owner
	return true
end

-- Sans effet si le passage appartient à quelqu'un d'autre
function SessionGate.release(gate: Gate, userId: number, owner: unknown)
	if gate[userId] == owner then
		gate[userId] = nil
	end
end

return table.freeze(SessionGate)
