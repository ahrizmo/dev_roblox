--!strict
-- Gacha GRATUIT (ReplicatedStorage.Shared.Config.GachaConfig) : bannières, poids, pity, fragments.
-- Payé uniquement en pièces gagnées en jeu (aucun Robux) ; le gacha Premium sera séparé (étape 8).
-- Module PUR (aucune API Roblox) : il est chargé tel quel par les tests automatiques (Lune, CI).
--
-- Règles affichées au joueur, identiques à celles appliquées par le serveur :
-- - probabilité d'un objet = poids / somme des poids de la bannière (affichée exactement, par objet) ;
-- - pity transparent : si les (threshold - 1) derniers tirages n'ont donné aucun objet de rareté `pity.rarities`,
--   le tirage suivant est GARANTI dans ces raretés (tirage pondéré parmi elles uniquement, probabilités affichées) ;
-- - doublon : converti en fragments ; les fragments s'échangent contre l'objet de son choix (sans hasard).
-- L'Invocation donne des familiers et des montures (un œuf chacun) ; les grappins s'achètent (GrappleStoreConfig).

export type GachaItem = {
	id: string, -- identifiant de PetConfig ou MountConfig (SummonCatalog)
	rarity: string,
	weight: number,
}

export type Banner = {
	id: string,
	kind: "Pet" | "Mount",
	displayName: string,
	freeDaily: boolean, -- le tirage gratuit du jour s'utilise sur cette bannière
	fragmentMultiplier: number, -- œuf deux fois plus cher = deux fois plus de fragments par doublon
	costCoins: number, -- prix d'un tirage
	tenCostCoins: number, -- prix de 10 tirages
	items: { GachaItem },
	pity: { threshold: number, rarities: { [string]: boolean } },
}

local BANNERS: { [string]: Banner } = {
	Pets = {
		id = "Pets",
		kind = "Pet",
		displayName = "Œuf de familier",
		freeDaily = true,
		fragmentMultiplier = 1,
		costCoins = 1500,
		tenCostCoins = 13500,
		-- Somme des poids = 1000 : poids / 10 = pourcentage
		items = {
			{ id = "Sprig", rarity = "Uncommon", weight = 450 },
			{ id = "Droplet", rarity = "Rare", weight = 300 },
			{ id = "Ambermoon", rarity = "Epic", weight = 150 },
			{ id = "Crystalou", rarity = "Legendary", weight = 70 },
			{ id = "Nightwisp", rarity = "Mythic", weight = 25 },
			{ id = "Sunling", rarity = "Divine", weight = 5 },
		},
		pity = { threshold = 60, rarities = { Legendary = true, Mythic = true, Divine = true } },
	},
	Mounts = {
		id = "Mounts",
		kind = "Mount",
		displayName = "Œuf de monture",
		freeDaily = false,
		fragmentMultiplier = 2,
		costCoins = 3000,
		tenCostCoins = 27000,
		-- Mêmes chances que l'œuf de familier (somme = 1000)
		items = {
			{ id = "Mossback", rarity = "Uncommon", weight = 450 },
			{ id = "Rillrunner", rarity = "Rare", weight = 300 },
			{ id = "Duskhorn", rarity = "Epic", weight = 150 },
			{ id = "Goldmane", rarity = "Legendary", weight = 70 },
			{ id = "Embermare", rarity = "Mythic", weight = 25 },
			{ id = "Starstrider", rarity = "Divine", weight = 5 },
		},
		pity = { threshold = 60, rarities = { Legendary = true, Mythic = true, Divine = true } },
	},
}

local GachaConfig = {
	BANNERS = BANNERS,
	DEFAULT_BANNER = "Pets",
	BANNER_ORDER = { "Pets", "Mounts" },
	FREE_SPIN_COOLDOWN = 24 * 60 * 60, -- un tirage gratuit par jour (vrai délai, pas de faux compte à rebours)

	-- Fragments reçus pour un doublon, selon la rareté (× fragmentMultiplier de la bannière)
	DUPLICATE_FRAGMENTS = {
		Common = 2,
		Uncommon = 5,
		Rare = 10,
		Epic = 25,
		Legendary = 60,
		Mythic = 150,
		Divine = 400,
	} :: { [string]: number },

	-- Échange direct (non aléatoire) : prix en fragments de chaque familier et monture
	FRAGMENT_PRICES = {
		Sprig = 50,
		Droplet = 120,
		Ambermoon = 300,
		Crystalou = 700,
		Nightwisp = 1600,
		Sunling = 4000,
		Mossback = 100,
		Rillrunner = 240,
		Duskhorn = 600,
		Goldmane = 1400,
		Embermare = 3200,
		Starstrider = 8000,
	} :: { [string]: number },
}

-- Fragments d'un doublon de cette bannière (même calcul pour le serveur et l'affichage).
function GachaConfig.getDuplicateFragments(banner: Banner, rarity: string): number
	return (GachaConfig.DUPLICATE_FRAGMENTS[rarity] or 0) * banner.fragmentMultiplier
end

return table.freeze(GachaConfig)
