--!strict
-- Game Passes (ReplicatedStorage.Shared.Config.PassConfig) : bonus permanents achetés une fois en Robux.
-- Module PUR (aucune API Roblox), testé par la CI. Le prix se règle dans le Creator Dashboard (Monetization > Passes),
-- jamais ici : la Boutique affiche le prix lu chez Roblox.
-- Le bonus porte sur les gains de JEU (captures, champ de bataille), jamais sur les primes uniques (quêtes, parcours,
-- secrets, collections), ni sur les Étoiles, ni sur la jauge d'œuf (objet aléatoire).

export type Gain = "Coins" | "MonsterXp"

export type Pass = {
	key: string, -- identifiant interne stable
	passId: number, -- Game Pass (Creator Dashboard) ; 0 = pas encore créé (achat désactivé)
	gain: Gain,
	multiplier: number,
	displayName: string,
	detail: string, -- où le bonus s'applique, affiché sur la carte
	icon: string,
	attribute: string, -- attribut du Player écrit par le serveur : bonus actif
}

local PASSES: { Pass } = {
	{
		key = "Coins2x",
		passId = 2134022953,
		gain = "Coins",
		multiplier = 2,
		displayName = "2x Coins",
		detail = "Captures and battles",
		icon = ":coin:",
		attribute = "PassCoins2x",
	},
	{
		key = "Xp2x",
		passId = 2134107167,
		gain = "MonsterXp",
		multiplier = 2,
		displayName = "2x EXP",
		detail = "Monster EXP from captures",
		icon = ":up:",
		attribute = "PassXp2x",
	},
}

local PassConfig = {
	PASSES = PASSES,
	REFRESH = 30, -- s entre deux vérifications de possession (fin d'un essai gratuit, remboursement, achat sur le site)
}

function PassConfig.getById(passId: number): Pass?
	if passId == 0 then
		return nil
	end
	for _, pass in PASSES do
		if pass.passId == passId then
			return pass
		end
	end
	return nil
end

-- Multiplicateur d'un gain. isActive : le joueur a-t-il ce pass en ce moment ?
function PassConfig.multiplier(gain: Gain, isActive: (pass: Pass) -> boolean): number
	local result = 1
	for _, pass in PASSES do
		if pass.gain == gain and isActive(pass) then
			result *= pass.multiplier
		end
	end
	return result
end

return table.freeze(PassConfig)
