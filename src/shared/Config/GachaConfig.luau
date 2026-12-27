--!strict
-- Invocation (ReplicatedStorage.Shared.Config.GachaConfig) : bannières, poids, pity, jauge d'œuf.
-- Un œuf de familier ne s'obtient que de deux façons, avec les MÊMES chances et le même compteur de garantie : la jauge
-- remplie par les captures (EGG_GAUGE), ou des Étoiles (monnaie achetée en Robux). Jamais en pièces (choix du porteur).
-- Payé en Étoiles, l'œuf est un « objet aléatoire payant » (politique Roblox revérifiée le 26/12/2026) : chances exactes
-- et garantie affichées avant l'achat ; joueur restreint ou politique illisible = Étoiles refusées par le serveur,
-- il garde les œufs des captures (gratuits).
-- Doublon : du lien pour le familier (PetConfig.BOND_DUPLICATE), aucune Étoile rendue (choix du porteur).
-- Module PUR (aucune API Roblox) : il est chargé tel quel par les tests automatiques (Lune, CI).
--
-- Règles affichées au joueur, identiques à celles appliquées par le serveur :
-- - probabilité d'un objet = poids / somme des poids de la bannière (affichée exactement, par objet) ;
-- - pity transparent : si les (threshold - 1) derniers tirages n'ont donné aucun objet de rareté `pity.rarities`,
--   le tirage suivant est GARANTI dans ces raretés (tirage pondéré parmi elles uniquement, probabilités affichées).
-- L'Invocation donne des familiers et des montures (un œuf chacun) ; les grappins s'achètent (GrappleStoreConfig).

export type GachaItem = {
	id: string, -- identifiant de PetConfig ou MountConfig (SummonCatalog)
	rarity: string,
	weight: number,
}

-- Egg : œuf gagné par les captures ; Stars : Étoiles
export type Payment = "Egg" | "Stars"

export type Banner = {
	id: string,
	kind: "Pet" | "Mount",
	displayName: string,
	captureEggs: boolean, -- les œufs gagnés par les captures s'utilisent sur cette bannière
	costStars: number?, -- prix en Étoiles (nil = jamais vendu en Étoiles)
	tenCostStars: number?,
	items: { GachaItem },
	pity: { threshold: number, rarities: { [string]: boolean } },
}

local BANNERS: { [string]: Banner } = {
	Pets = {
		id = "Pets",
		kind = "Pet",
		displayName = "Pet Egg",
		captureEggs = true,
		costStars = 100,
		tenCostStars = 900,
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
		displayName = "Mount Egg",
		-- Aucun paiement : fermé (FeatureConfig.MOUNTS_OPEN). À décider avant de le rouvrir : façon de l'obtenir, et ce que
		-- donne un doublon (rien pour l'instant)
		captureEggs = false,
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

	-- Jauge d'œuf : chaque capture réussie la remplit ; pleine = un œuf gratuit (Modules/EggGauge)
	EGG_GAUGE = {
		goal = 25,
		points = {
			Common = 1,
			Uncommon = 1,
			Rare = 1,
			Epic = 2,
			Legendary = 2,
			Mythic = 3,
			Secret = 5,
		} :: { [string]: number },
	},
}

-- Prix en Étoiles ; nil = cette bannière ne se vend pas.
function GachaConfig.getStarPrice(banner: Banner, pulls: number): number?
	return if pulls == 10 then banner.tenCostStars else banner.costStars
end

return table.freeze(GachaConfig)
