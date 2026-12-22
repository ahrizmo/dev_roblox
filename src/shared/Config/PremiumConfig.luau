--!strict
-- Premium (ReplicatedStorage.Shared.Config.PremiumConfig) : Étoiles (monnaie achetée en Robux), styles de corde
-- (cosmétiques UNIQUEMENT : aucun effet sur les stats, aucun avantage sur les joueurs gratuits), bannière Premium.
-- Module PUR (aucune API Roblox, couleurs en {r, g, b}) : chargé tel quel par les tests automatiques (Lune, CI).
--
-- Règles (politique Roblox des objets aléatoires payants, revérifiée le 19/12/2026) :
-- - Les Étoiles s'achètent en quantités FIXES (Developer Products, aucun hasard), via ProcessReceipt uniquement.
-- - La bannière Premium est un objet aléatoire payant (payée en monnaie achetée en Robux) : probabilités exactes
--   de chaque style affichées avant chaque tirage (total 100 %), pity annoncé (nombre de tirages et compteur).
-- - Joueur restreint (PolicyService : ArePaidRandomItemsRestricted, ou politique inconnue) : bannière BLOQUÉE ;
--   il garde l'achat direct de chaque style à prix fixe (alternative non aléatoire, accessible à tous).
-- - Doublon : remboursé en Étoiles (un tirage apporte toujours un bénéfice non nul).
-- - Aucun échange entre joueurs (IsPaidItemTradingAllowed sera vérifié si un échange est ajouté un jour).

export type Product = {
	key: string, -- identifiant interne stable
	productId: number, -- Developer Product (Creator Dashboard) ; 0 = pas encore créé (achat désactivé)
	stars: number, -- Étoiles accordées par achat
}

export type Style = {
	id: string,
	displayName: string,
	rarity: string,
	rope: { number }, -- couleur de la corde (r, g, b)
	projectile: { number }, -- couleur du projectile et de la lumière (r, g, b)
	directPrice: number, -- prix en Étoiles de l'achat direct (sans hasard)
	trail: boolean?, -- traînée lumineuse derrière le projectile (styles rares)
}

export type BannerItem = { id: string, rarity: string, weight: number }

export type Banner = {
	id: string,
	displayName: string,
	costStars: number,
	tenCostStars: number,
	items: { BannerItem },
	pity: { threshold: number, rarities: { [string]: boolean } },
}

-- Les ids de produits sont à créer par le porteur du projet (Creator Dashboard > Monetization > Developer Products),
-- avec le prix en Robux de son choix, puis à coller ici.
local PRODUCTS: { Product } = {
	{ key = "Stars100", productId = 0, stars = 100 },
	{ key = "Stars550", productId = 0, stars = 550 },
	{ key = "Stars1200", productId = 0, stars = 1200 },
}

local STYLES: { [string]: Style } = {
	Ember = {
		id = "Ember",
		displayName = "Braise douce",
		rarity = "Uncommon",
		rope = { 255, 140, 80 },
		projectile = { 255, 110, 50 },
		directPrice = 150,
	},
	Lagoon = {
		id = "Lagoon",
		displayName = "Lagon",
		rarity = "Uncommon",
		rope = { 80, 210, 220 },
		projectile = { 40, 180, 255 },
		directPrice = 150,
	},
	Aurora = {
		id = "Aurora",
		displayName = "Aurore",
		rarity = "Rare",
		rope = { 140, 255, 190 },
		projectile = { 120, 255, 220 },
		directPrice = 300,
	},
	Amethyst = {
		id = "Amethyst",
		displayName = "Améthyste",
		rarity = "Epic",
		rope = { 190, 120, 255 },
		projectile = { 210, 90, 255 },
		directPrice = 600,
	},
	RoyalGold = {
		id = "RoyalGold",
		displayName = "Or royal",
		rarity = "Legendary",
		rope = { 255, 215, 90 },
		projectile = { 255, 235, 140 },
		directPrice = 1200,
		trail = true,
	},
	Nebula = {
		id = "Nebula",
		displayName = "Nébuleuse",
		rarity = "Mythic",
		rope = { 255, 110, 200 },
		projectile = { 150, 120, 255 },
		directPrice = 2500,
		trail = true,
	},
}

local BANNERS: { [string]: Banner } = {
	Starlight = {
		id = "Starlight",
		displayName = "Invocation étoilée",
		costStars = 100,
		tenCostStars = 900,
		-- Somme des poids = 1000 : poids / 10 = pourcentage exact
		items = {
			{ id = "Ember", rarity = "Uncommon", weight = 350 },
			{ id = "Lagoon", rarity = "Uncommon", weight = 300 },
			{ id = "Aurora", rarity = "Rare", weight = 200 },
			{ id = "Amethyst", rarity = "Epic", weight = 100 },
			{ id = "RoyalGold", rarity = "Legendary", weight = 40 },
			{ id = "Nebula", rarity = "Mythic", weight = 10 },
		},
		pity = { threshold = 40, rarities = { Legendary = true, Mythic = true } },
	},
}

local PremiumConfig = {
	CURRENCY_NAME = "Étoiles",
	CURRENCY_ICON = "⭐",
	PRODUCTS = PRODUCTS,
	STYLES = STYLES,
	STYLE_ORDER = { "Ember", "Lagoon", "Aurora", "Amethyst", "RoyalGold", "Nebula" },
	BANNERS = BANNERS,

	-- Offre de la semaine (Modules/ShopLogic) : un style à prix réduit, vraiment limité à la semaine (lundi 00:00 UTC),
	-- puis le suivant de la liste. Chaque style revient donc à son tour.
	OFFER_ROTATION = { "Amethyst", "Ember", "RoyalGold", "Aurora", "Nebula", "Lagoon" },
	OFFER_DISCOUNT = 20, -- réduction en % du prix direct
	DEFAULT_BANNER = "Starlight",

	-- Étoiles rendues pour un style déjà possédé, selon sa rareté
	DUPLICATE_REFUND = {
		Common = 10,
		Uncommon = 15,
		Rare = 30,
		Epic = 50,
		Legendary = 80,
		Mythic = 120,
	} :: { [string]: number },

	MAX_RECEIPTS_KEPT = 500, -- reçus traités mémorisés dans le profil (anti double attribution)
}

function PremiumConfig.getProductById(productId: number): Product?
	if productId == 0 then
		return nil
	end
	for _, product in PRODUCTS do
		if product.productId == productId then
			return product
		end
	end
	return nil
end

-- Étoiles en plus par Robux de chaque pack, en % entiers (arrondi vers le bas), par rapport au pack le moins avantageux.
-- `prices` : productId -> prix en Robux lu auprès de Roblox. Vide tant qu'un prix manque : on n'annonce jamais une
-- « meilleure offre » sans l'avoir calculée sur les vrais prix.
function PremiumConfig.getPackBonuses(prices: { [number]: number }): { [string]: number }
	local worst = math.huge
	for _, product in PRODUCTS do
		local price = prices[product.productId]
		if product.productId == 0 or price == nil or price <= 0 then
			return {}
		end
		worst = math.min(worst, product.stars / price)
	end
	local bonuses = {}
	for _, product in PRODUCTS do
		bonuses[product.key] = math.floor((product.stars / prices[product.productId] / worst - 1) * 100 + 1e-6)
	end
	return bonuses
end

return table.freeze(PremiumConfig)
