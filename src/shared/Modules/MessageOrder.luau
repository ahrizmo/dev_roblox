--!strict
-- MessageOrder : écarte les messages arrivés en retard. Un UnreliableRemoteEvent ne garantit pas l'ordre : un état envoyé
-- AVANT une touche du QTE peut arriver APRÈS elle, et la ferait disparaître. Le serveur numérote donc tout ce qu'il
-- envoie pendant une capture ; un état plus ancien que le dernier message reçu est ignoré.
-- Module pur (aucune API Roblox), testé par tests/run.luau.

export type MessageOrder = {
	mark: (seq: unknown) -> (), -- message fiable reçu : toujours traité
	accept: (seq: unknown) -> boolean, -- état non fiable : faux s'il est périmé
}

local MessageOrder = {}

function MessageOrder.new(): MessageOrder
	local last = 0

	return {
		mark = function(seq)
			if type(seq) == "number" then
				last = math.max(last, seq)
			end
		end,
		accept = function(seq)
			if type(seq) ~= "number" or not (seq > last) then
				return false
			end
			last = seq
			return true
		end,
	}
end

return table.freeze(MessageOrder)
