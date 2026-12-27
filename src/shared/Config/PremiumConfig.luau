--!strict
-- Premium (ReplicatedStorage.Shared.Config.PremiumConfig) : Étoiles (monnaie achetée en Robux), styles de corde
-- (cosmétiques UNIQUEMENT : aucun effet sur les stats, aucun avantage sur les joueurs gratuits), bannière Premium.
-- Module PUR (aucune API Roblox, couleurs en {r, g, b}) : chargé tel quel par les tests automatiques (Lune, CI).
--
-- Règles (politique Roblox des objets aléatoires payants, revérifiée le 19/12/2026) :
-- - Les Étoiles s'achètent en quantités FIXES (Developer Products, aucun hasard), via ProcessReceipt uniquement.
-- - Le coffre étoilé (bannière Premium) est un objet aléatoire payant (payé en monnaie achetée en Robux) : probabilités
--   exactes de chaque style affichées avant chaque achat (total 100 %).
-- - Joueur restreint (PolicyService : ArePaidRandomItemsRestricted, ou politique inconnue) : bannière BLOQUÉE ;
--   il garde l'achat direct de chaque style à prix fixe (alternative non aléatoire, accessible à tous).
-- - Jamais de doublon (26/12/2026, choix du porteur) : le coffre ne tire que les styles non possédés, ses chances et son
--   prix sont recalculés à chaque fois (Modules/ShopLogic.chest). Aucune Étoile rendue, aucune garantie à compter.
-- - Aucun échange entre joueurs (IsPaidItemTradingAllowed sera vérifié si un échange est ajouté un jour).

local RopeMotion = require(script.Parent.Parent.Modules.RopeMotion)
local SoundConfig = require(script.Parent.SoundConfig)

export type Product = {
	key: string, -- identifiant interne stable
	productId: number, -- Developer Product (Creator Dashboard) ; 0 = pas encore créé (achat désactivé)
	stars: number, -- Étoiles accordées par achat
}

-- Effet en blocs lumineux autour de la corde (client/Effects/RopeFx), de plus en plus riche avec la rareté
export type RopeEffect = {
	motion: RopeMotion.Kind,
	blocks: number, -- blocs le long de la corde (moins en effets réduits)
	halo: number, -- blocs qui tournent autour du projectile
	haloRadius: number,
	haloSpeed: number, -- radians par seconde
	burst: number, -- blocs de l'éclat à l'accroche
	lift: number, -- les débris de l'éclat montent (> 0) ou retombent (< 0), en studs
	palette: { { number } }, -- couleurs (r, g, b), au moins deux
}

export type Style = {
	id: string,
	displayName: string,
	rarity: string,
	rope: { number }, -- couleur de la corde (r, g, b)
	projectile: { number }, -- couleur du projectile et de la lumière (r, g, b)
	directPrice: number, -- prix en Étoiles de l'achat direct (sans hasard) ; 0 = jamais en vente (corde à gagner)
	earnedZone: string?, -- corde offerte pour le Bestiaire complet de cette zone (ZoneConfig), ni vendue ni tirée
	earnedLevel: number?, -- corde offerte en atteignant ce niveau du mode Infini, ni vendue ni tirée
	sound: SoundConfig.SoundName, -- bruit du tir, ajouté à celui du grappin
	effect: string, -- nom de l'effet affiché dans la Boutique
	fx: RopeEffect,
	trail: boolean?, -- traînée lumineuse derrière le projectile (styles rares)
}

export type BannerItem = { id: string, rarity: string, weight: number }

export type Banner = {
	id: string,
	displayName: string,
	items: { BannerItem },
}

-- Produits créés le 26/12/2026 dans l'expérience Hook Hunters. Leur prix en Robux se règle dans le Creator Dashboard
-- (Monetization > Developer Products), jamais ici : la Boutique affiche le prix lu chez Roblox.
local PRODUCTS: { Product } = {
	{ key = "Stars100", productId = 3752573226, stars = 100 },
	{ key = "Stars550", productId = 3752573232, stars = 550 },
	{ key = "Stars1200", productId = 3752573235, stars = 1200 },
	{ key = "Stars2600", productId = 3752573242, stars = 2600 },
}

local STYLES: { [string]: Style } = {
	Ember = {
		id = "Ember",
		displayName = "Soft Ember",
		rarity = "Uncommon",
		rope = { 255, 140, 80 },
		projectile = { 255, 110, 50 },
		directPrice = 80,
		sound = "RopeEmber",
		effect = "embers",
		fx = {
			motion = "Embers",
			blocks = 36,
			halo = 5,
			haloRadius = 0.55,
			haloSpeed = 3,
			burst = 16,
			lift = 2,
			palette = { { 255, 205, 90 }, { 255, 130, 30 }, { 225, 55, 20 }, { 110, 25, 20 } },
		},
	},
	Lagoon = {
		id = "Lagoon",
		displayName = "Lagoon",
		rarity = "Uncommon",
		rope = { 80, 210, 220 },
		projectile = { 40, 180, 255 },
		directPrice = 80,
		sound = "RopeLagoon",
		effect = "waves",
		fx = {
			motion = "Waves",
			blocks = 36,
			halo = 5,
			haloRadius = 0.55,
			haloSpeed = -4,
			burst = 16,
			lift = -4,
			palette = { { 20, 110, 220 }, { 30, 180, 235 }, { 160, 240, 250 } },
		},
	},
	Aurora = {
		id = "Aurora",
		displayName = "Aurora",
		rarity = "Rare",
		rope = { 140, 255, 190 },
		projectile = { 120, 255, 220 },
		directPrice = 150,
		sound = "RopeAurora",
		effect = "aurora veils",
		fx = {
			motion = "Ribbons",
			blocks = 44,
			halo = 8,
			haloRadius = 0.65,
			haloSpeed = 3,
			burst = 20,
			lift = 2,
			palette = { { 40, 220, 130 }, { 50, 200, 215 }, { 150, 95, 235 } },
		},
	},
	Amethyst = {
		id = "Amethyst",
		displayName = "Amethyst",
		rarity = "Epic",
		rope = { 190, 120, 255 },
		projectile = { 210, 90, 255 },
		directPrice = 250,
		sound = "RopeAmethyst",
		effect = "crystals",
		fx = {
			motion = "Crystals",
			blocks = 48,
			halo = 8,
			haloRadius = 0.7,
			haloSpeed = -5,
			burst = 24,
			lift = -3,
			palette = { { 105, 40, 200 }, { 170, 70, 245 }, { 235, 160, 255 } },
		},
	},
	RoyalGold = {
		id = "RoyalGold",
		displayName = "Royal Gold",
		rarity = "Legendary",
		rope = { 255, 215, 90 },
		projectile = { 255, 235, 140 },
		directPrice = 450,
		sound = "RopeRoyalGold",
		effect = "golden chain",
		fx = {
			motion = "Chain",
			blocks = 54,
			halo = 10,
			haloRadius = 0.75,
			haloSpeed = 4,
			burst = 30,
			lift = -4,
			palette = { { 195, 148, 20 }, { 245, 200, 50 }, { 255, 242, 170 } },
		},
		trail = true,
	},
	Nebula = {
		id = "Nebula",
		displayName = "Nebula",
		rarity = "Mythic",
		rope = { 255, 110, 200 },
		projectile = { 150, 120, 255 },
		directPrice = 800,
		sound = "RopeNebula",
		effect = "galaxy",
		fx = {
			motion = "Galaxy",
			blocks = 60,
			halo = 14,
			haloRadius = 0.85,
			haloSpeed = 7,
			burst = 36,
			lift = 1,
			palette = { { 255, 225, 250 }, { 250, 80, 180 }, { 125, 70, 240 }, { 45, 110, 240 }, { 255, 225, 250 } },
		},
		trail = true,
	},
	-- Une corde par monde, qui se gagne en jouant (Bestiaire du monde complet) : jamais en vente, jamais dans le coffre
	Blossom = {
		id = "Blossom",
		displayName = "Blossom Vine",
		rarity = "Legendary",
		rope = { 120, 200, 90 },
		projectile = { 255, 150, 200 },
		directPrice = 0,
		earnedZone = "EnchantedForest",
		sound = "RopeBlossom",
		effect = "leaves and petals",
		fx = {
			motion = "Vines",
			blocks = 54,
			halo = 10,
			haloRadius = 0.75,
			haloSpeed = 2.5,
			burst = 30,
			lift = -2,
			palette = { { 112, 146, 88 }, { 168, 206, 128 }, { 255, 196, 222 }, { 255, 164, 204 } },
		},
		trail = true,
	},
	Sandstorm = {
		id = "Sandstorm",
		displayName = "Breath of the Dunes",
		rarity = "Legendary",
		rope = { 230, 190, 120 },
		projectile = { 255, 215, 130 },
		directPrice = 0,
		earnedZone = "DesertMystery",
		sound = "RopeSandstorm",
		effect = "swirling sand",
		fx = {
			motion = "Sand",
			blocks = 56,
			halo = 10,
			haloRadius = 0.8,
			haloSpeed = 6,
			burst = 30,
			lift = -1,
			palette = { { 178, 134, 78 }, { 222, 182, 112 }, { 250, 226, 170 } },
		},
		trail = true,
	},
	Icebound = {
		id = "Icebound",
		displayName = "Eternal Frost",
		rarity = "Legendary",
		rope = { 170, 220, 250 },
		projectile = { 200, 240, 255 },
		directPrice = 0,
		earnedZone = "FrozenMountains",
		sound = "RopeIcebound",
		effect = "icicles and snowflakes",
		fx = {
			motion = "Icicles",
			blocks = 60,
			halo = 10,
			haloRadius = 0.75,
			haloSpeed = 2.5,
			burst = 30,
			lift = -3,
			palette = { { 112, 170, 215 }, { 170, 215, 242 }, { 228, 246, 255 } },
		},
		trail = true,
	},
	Magma = {
		id = "Magma",
		displayName = "Lava Vein",
		rarity = "Legendary",
		rope = { 255, 130, 40 },
		projectile = { 255, 120, 40 },
		directPrice = 0,
		earnedZone = "Volcano",
		sound = "RopeMagma",
		effect = "rock and lava",
		fx = {
			motion = "Lava",
			blocks = 60,
			halo = 10,
			haloRadius = 0.75,
			haloSpeed = 3,
			burst = 32,
			lift = -3,
			palette = { { 66, 46, 44 }, { 120, 52, 36 }, { 240, 98, 34 }, { 255, 178, 70 } },
		},
		trail = true,
	},
	Thunder = {
		id = "Thunder",
		displayName = "Thunder Thread",
		rarity = "Legendary",
		rope = { 215, 228, 250 },
		projectile = { 255, 236, 140 },
		directPrice = 0,
		earnedZone = "SkyIslands",
		sound = "RopeThunder",
		effect = "clouds and lightning",
		fx = {
			motion = "Storm",
			blocks = 60,
			halo = 10,
			haloRadius = 0.8,
			haloSpeed = 3,
			burst = 32,
			lift = 1,
			palette = { { 196, 210, 232 }, { 232, 240, 250 }, { 255, 228, 104 } },
		},
		trail = true,
	},
	Rift = {
		id = "Rift",
		displayName = "Rift",
		rarity = "Mythic",
		rope = { 150, 110, 240 },
		projectile = { 90, 235, 220 },
		directPrice = 0,
		earnedZone = "MysteryDimension",
		sound = "RopeRift",
		effect = "unstable frames and cubes",
		fx = {
			motion = "Rift",
			blocks = 66,
			halo = 14,
			haloRadius = 0.85,
			haloSpeed = -5,
			burst = 36,
			lift = 1,
			palette = { { 80, 220, 205 }, { 120, 90, 235 }, { 225, 120, 245 }, { 80, 220, 205 } },
		},
		trail = true,
	},
	-- Une couleur par famille d'ennemis : slimes, gobelins, Gelés, Cendreux, Garde des nuées, Échos
	Chaos = {
		id = "Chaos",
		displayName = "Chaos Thread",
		rarity = "Divine",
		rope = { 255, 236, 170 },
		projectile = { 255, 120, 90 },
		directPrice = 0,
		-- L'équipe la plus forte possible s'arrête vers le niveau 144 (tools/sim/infinite_sim opmax) : 150 serait impossible
		earnedLevel = 140,
		sound = "RopeChaos",
		effect = "six clashing colors",
		fx = {
			motion = "Chaos",
			blocks = 72,
			halo = 16,
			haloRadius = 0.9,
			haloSpeed = 6,
			burst = 40,
			lift = 2,
			palette = {
				{ 90, 220, 80 },
				{ 235, 150, 40 },
				{ 90, 205, 250 },
				{ 240, 65, 35 },
				{ 255, 220, 95 },
				{ 165, 85, 245 },
			},
		},
		trail = true,
	},
}

local BANNERS: { [string]: Banner } = {
	Starlight = {
		id = "Starlight",
		displayName = "Star Summon",
		-- Somme des poids = 1000 : poids / 10 = pourcentage exact du premier coffre (ensuite, partagé entre les restants)
		items = {
			{ id = "Ember", rarity = "Uncommon", weight = 350 },
			{ id = "Lagoon", rarity = "Uncommon", weight = 300 },
			{ id = "Aurora", rarity = "Rare", weight = 200 },
			{ id = "Amethyst", rarity = "Epic", weight = 100 },
			{ id = "RoyalGold", rarity = "Legendary", weight = 40 },
			{ id = "Nebula", rarity = "Mythic", weight = 10 },
		},
	},
}

local PremiumConfig = {
	CURRENCY_NAME = "Stars",
	CURRENCY_ICON = ":star:",
	PRODUCTS = PRODUCTS,
	STYLES = STYLES,
	STYLE_ORDER = {
		"Ember",
		"Lagoon",
		"Aurora",
		"Amethyst",
		"RoyalGold",
		"Nebula",
		"Blossom",
		"Sandstorm",
		"Icebound",
		"Magma",
		"Thunder",
		"Rift",
		"Chaos",
	},
	BANNERS = BANNERS,

	DEFAULT_BANNER = "Starlight",

	-- Prix d'un coffre = valeur moyenne de ce qu'il peut encore donner (chance × prix direct), moins cette réduction (%),
	-- arrondie à la dizaine
	CHEST_DISCOUNT = 20,

	MAX_RECEIPTS_KEPT = 500, -- reçus traités mémorisés dans le profil (anti double attribution)
}

-- Corde qui se gagne en jouant : jamais vendue, ni en offre, ni dans le coffre.
function PremiumConfig.isEarned(style: Style): boolean
	return style.earnedZone ~= nil or style.earnedLevel ~= nil
end

-- Corde offerte pour le Bestiaire complet d'une zone, nil si cette zone n'en donne pas.
function PremiumConfig.styleForZone(zoneId: string): Style?
	for _, style in STYLES do
		if style.earnedZone == zoneId then
			return style
		end
	end
	return nil
end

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
