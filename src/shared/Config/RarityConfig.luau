--!strict
-- Raretés du jeu (ReplicatedStorage.Shared.Config.RarityConfig).
-- Monstres : Common -> Secret. Grappins : Common -> Divine (pas de Secret).
-- La difficulté de capture par rareté est dans CaptureConfig.

export type RarityId = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythic" | "Secret" | "Divine"

export type RarityInfo = {
	id: RarityId,
	displayName: string,
	order: number, -- pour trier (1 = la plus commune)
	color: Color3,
}

local RARITIES: { [RarityId]: RarityInfo } = {
	Common = { id = "Common", displayName = "Commun", order = 1, color = Color3.fromRGB(190, 195, 205) },
	Uncommon = { id = "Uncommon", displayName = "Peu commun", order = 2, color = Color3.fromRGB(95, 210, 110) },
	Rare = { id = "Rare", displayName = "Rare", order = 3, color = Color3.fromRGB(70, 150, 255) },
	Epic = { id = "Epic", displayName = "Épique", order = 4, color = Color3.fromRGB(175, 90, 245) },
	Legendary = { id = "Legendary", displayName = "Légendaire", order = 5, color = Color3.fromRGB(255, 175, 40) },
	Mythic = { id = "Mythic", displayName = "Mythique", order = 6, color = Color3.fromRGB(255, 70, 110) },
	Secret = { id = "Secret", displayName = "Secret", order = 7, color = Color3.fromRGB(30, 30, 35) },
	Divine = { id = "Divine", displayName = "Divin", order = 8, color = Color3.fromRGB(255, 240, 150) },
}

local RarityConfig = {
	RARITIES = table.freeze(RARITIES),
	MONSTER_RARITIES = table.freeze({ "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }) :: { RarityId },
	GRAPPLE_RARITIES = table.freeze({ "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Divine" }) :: { RarityId },
}

-- Renvoie la rareté correspondante, ou Common si l'identifiant est inconnu.
function RarityConfig.get(id: string): RarityInfo
	return (RARITIES :: { [string]: RarityInfo })[id] or RARITIES.Common
end

return table.freeze(RarityConfig)
