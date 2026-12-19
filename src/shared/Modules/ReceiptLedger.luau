--!strict
-- ReceiptLedger : reçus Robux en cours de traitement (module pur, sans API Roblox, testé par Lune).
-- Pourquoi : PurchaseService marque un reçu comme accordé AVANT la sauvegarde (qui peut durer plusieurs secondes).
-- Si Roblox représente le même reçu pendant ce temps, il ne faut PAS répondre « accordé » : la sauvegarde peut
-- encore échouer et être annulée, et l'achat serait alors perdu. Un reçu en cours répond donc « pas encore ».

export type Ledger = {
	pending: { [string]: number }, -- clé du reçu -> UserId de l'acheteur
}

-- "new" : à traiter (le reçu est maintenant marqué « en cours ») ;
-- "pending" : déjà en cours de traitement -> NotProcessedYet ;
-- "granted" : déjà accordé ET sauvegardé -> PurchaseGranted.
export type Decision = "new" | "pending" | "granted"

local ReceiptLedger = {}

function ReceiptLedger.new(): Ledger
	return { pending = {} }
end

-- À appeler au début du traitement d'un reçu. `processed` = reçus déjà accordés du profil.
function ReceiptLedger.check(ledger: Ledger, processed: { [string]: any }, userId: number, key: string): Decision
	-- « En cours » passe avant « accordé » : pendant la sauvegarde, le reçu est déjà dans `processed`
	if ledger.pending[key] ~= nil then
		return "pending"
	end
	if processed[key] ~= nil then
		return "granted"
	end
	ledger.pending[key] = userId
	return "new"
end

-- À appeler à la fin du traitement, qu'il ait réussi ou non.
function ReceiptLedger.finish(ledger: Ledger, key: string)
	ledger.pending[key] = nil
end

-- Vrai si un achat de ce joueur est en cours d'enregistrement (ses dépenses en Étoiles attendent).
function ReceiptLedger.hasPending(ledger: Ledger, userId: number): boolean
	for _, owner in ledger.pending do
		if owner == userId then
			return true
		end
	end
	return false
end

return table.freeze(ReceiptLedger)
