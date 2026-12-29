--!strict
-- Règles du menu admin (AdminService) : qui y a droit et quelles demandes sont valables. Côté serveur seulement.
-- Le jeu appartient à un groupe : les admins sont donc écrits ici, un par un. Ajouter un UserId = donner TOUS les droits.
-- Module PUR, testé par Lune.

export type Request =
	{ kind: "Coins" | "Stars" | "Ban", target: number, amount: number }
	| { kind: "Kick" | "Reset", target: number }
	| { kind: "Message", text: string }

local AdminRules = {
	USER_IDS = table.freeze({
		639034765, -- UnPseudoOHasard
		2048914542, -- ahrizmo84
	}) :: { number },
	MAX_COINS = 5_000_000, -- au plus EconomyConfig.MAX_SINGLE_GAIN
	MAX_STARS = 10_000,
	MAX_MESSAGE = 150, -- octets
	MESSAGE_DELAY = 60, -- s entre deux messages (règle de Roblox pour un texte écrit par un joueur)
	BAN_DAYS = table.freeze({ 1, 7, -1 }) :: { number }, -- -1 : définitif
}

function AdminRules.isAdmin(userId: number): boolean
	return table.find(AdminRules.USER_IDS, userId) ~= nil
end

local function isAmount(value: unknown, max: number): boolean
	return typeof(value) == "number" and value == value and value >= 1 and value <= max and value % 1 == 0
end

-- Demande reçue du client, vérifiée de bout en bout ; nil si elle n'est pas valable
function AdminRules.parse(kind: unknown, target: unknown, value: unknown): Request?
	if kind == "Message" then
		if typeof(value) ~= "string" or #value > AdminRules.MAX_MESSAGE then
			return nil
		end
		local raw = value :: string
		local text: string = raw:gsub("%s+", " "):match("^%s*(.-)%s*$") or ""
		return if #text > 0 then { kind = "Message", text = text } else nil
	end
	if typeof(target) ~= "number" or target ~= target then
		return nil
	end
	if kind == "Coins" and isAmount(value, AdminRules.MAX_COINS) then
		return { kind = "Coins", target = target, amount = value :: number }
	elseif kind == "Stars" and isAmount(value, AdminRules.MAX_STARS) then
		return { kind = "Stars", target = target, amount = value :: number }
	elseif kind == "Reset" then
		return { kind = "Reset", target = target }
	elseif AdminRules.isAdmin(target) then
		return nil -- un admin ne peut être ni expulsé ni banni
	elseif kind == "Kick" then
		return { kind = "Kick", target = target }
	elseif kind == "Ban" and typeof(value) == "number" and table.find(AdminRules.BAN_DAYS, value) then
		return { kind = "Ban", target = target, amount = value }
	end
	return nil
end

return table.freeze(AdminRules)
