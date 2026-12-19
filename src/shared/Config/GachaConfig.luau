--!strict
-- Gacha GRATUIT (ReplicatedStorage.Shared.Config.GachaConfig) : bannières, poids, pity, fragments.
-- Payé uniquement en pièces gagnées en jeu (aucun Robux) ; le gacha Premium sera séparé (étape 8).
-- Module PUR (aucune API Roblox) : il est chargé tel quel par les tests automatiques (Lune, CI).
--
-- Règles affichées au joueur, identiques à celles appliquées par le serveur :
-- - probabilité d'un objet = poids / somme des poids de la bannière (affichée exactement, par objet) ;
-- - pity transparent : si les (threshold - 1) derniers tirages n'ont donné aucun objet de rareté `pity.rarities`,
--   le tirage suivant est GARANTI dans ces raretés (tirage pondéré parmi elles uniquement, probabilités affichées) ;
-- - doublon : converti en fragments ; les fragments s'échangent contre le grappin de son choix (sans hasard).

export type GachaItem = {
	id: string, -- identifiant de GrappleConfig
	rarity: string,
	weight: number,
}

export type Banner = {
	id: string,
	displayName: string,
	costCoins: number, -- prix d'un tirage
	tenCostCoins: number, -- prix de 10 tirages
	items: { GachaItem },
	pity: { threshold: number, rarities: { [string]: boolean } },
}

local BANNERS: { [string]: Banner } = {
	Standard = {
		id = "Standard",
		displayName = "Invocation de grappins",
		costCoins = 300,
		tenCostCoins = 2700,
		-- Somme des poids = 1000 : poids / 10 = pourcentage
		items = {
			{ id = "Vine", rarity = "Uncommon", weight = 450 },
			{ id = "Amber", rarity = "Rare", weight = 300 },
			{ id = "Frost", rarity = "Epic", weight = 150 },
			{ id = "Ember", rarity = "Legendary", weight = 70 },
			{ id = "Astral", rarity = "Mythic", weight = 25 },
			{ id = "Destiny", rarity = "Divine", weight = 5 },
		},
		pity = { threshold = 60, rarities = { Legendary = true, Mythic = true, Divine = true } },
	},
}

local GachaConfig = {
	BANNERS = BANNERS,
	DEFAULT_BANNER = "Standard",
	FREE_SPIN_COOLDOWN = 24 * 60 * 60, -- un tirage gratuit par jour (vrai délai, pas de faux compte à rebours)

	-- Fragments reçus pour un doublon, selon la rareté du grappin
	DUPLICATE_FRAGMENTS = {
		Common = 2,
		Uncommon = 5,
		Rare = 10,
		Epic = 25,
		Legendary = 60,
		Mythic = 150,
		Divine = 400,
	} :: { [string]: number },

	-- Échange direct (non aléatoire) : prix en fragments de chaque grappin
	FRAGMENT_PRICES = {
		Vine = 50,
		Amber = 120,
		Frost = 300,
		Ember = 700,
		Astral = 1600,
		Destiny = 4000,
	} :: { [string]: number },
}

return table.freeze(GachaConfig)
