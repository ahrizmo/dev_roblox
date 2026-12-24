--!strict
-- SpawnConfig : peuplement des îles d'un monde, par palier (débutante -> remarquable). Module pur, testé par la CI.
-- Toutes les raretés vivent sur TOUTES les îles : une île avancée a seulement de meilleures chances de monstres rares
-- et rapporte plus d'EXP de monstre par capture. Les poids sont donnés par rareté ; ils sont partagés à parts égales
-- entre les monstres de la zone qui ont cette rareté (Modules/SpawnLogic).

export type TierDef = {
	maxMonsters: number, -- monstres présents en même temps sur l'île
	xpMultiplier: number, -- multiplie l'EXP de monstre de chaque capture (MonsterLevelConfig.CAPTURE_XP)
	rarityWeights: { [string]: number }, -- sur 1 000, une entrée par rareté de monstre
}

local TIERS: { [string]: TierDef } = {
	Beginner = {
		maxMonsters = 16,
		xpMultiplier = 1,
		rarityWeights = {
			Common = 500,
			Uncommon = 280,
			Rare = 130,
			Epic = 60,
			Legendary = 25,
			Mythic = 4.5,
			Secret = 0.5,
		},
	},
	Intermediate = {
		maxMonsters = 14,
		xpMultiplier = 1.25,
		rarityWeights = {
			Common = 330,
			Uncommon = 320,
			Rare = 200,
			Epic = 95,
			Legendary = 43,
			Mythic = 10,
			Secret = 2,
		},
	},
	Advanced = {
		maxMonsters = 12,
		xpMultiplier = 1.5,
		rarityWeights = {
			Common = 180,
			Uncommon = 240,
			Rare = 250,
			Epic = 190,
			Legendary = 105,
			Mythic = 30,
			Secret = 5,
		},
	},
	Landmark = {
		maxMonsters = 12,
		xpMultiplier = 2,
		rarityWeights = {
			Common = 100,
			Uncommon = 170,
			Rare = 250,
			Epic = 230,
			Legendary = 170,
			Mythic = 70,
			Secret = 10,
		},
	},
}

-- Un monstre sauvage disparaît au bout de ce temps (s), puis l'île en tire un nouveau. Jamais pendant une capture.
local LIFETIME = 180
local RARE_LIFETIME = 300 -- plus rares : le temps d'aller les chercher
local RARE_RARITIES: { [string]: boolean } = { Legendary = true, Mythic = true, Secret = true }

return table.freeze({
	TIERS = table.freeze(TIERS),
	LIFETIME = LIFETIME,
	RARE_LIFETIME = RARE_LIFETIME,
	ESCAPE_GRACE = 30, -- s laissées au moins après une capture ratée, pour retenter sa chance
	lifetimeOf = function(rarity: string): number
		return if RARE_RARITIES[rarity] then RARE_LIFETIME else LIFETIME
	end,
})
