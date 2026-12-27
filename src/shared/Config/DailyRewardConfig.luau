--!strict
-- Récompenses de connexion (fenêtre Quêtes, onglet « Login ») : une par jour (minuit UTC), dans l'ordre. Un jour manqué ne
-- fait rien perdre : le calendrier attend le joueur (pas de fausse urgence). Le dernier jour donne un monstre exclusif,
-- une seule fois ; le calendrier recommence ensuite et ce jour-là donne FINAL_REPEAT_STARS Étoiles à la place.
-- Module PUR, testé par Lune.

export type DailyReward = {
	stars: number, -- Étoiles
	eggs: number, -- œufs de familier gratuits
	monster: boolean, -- le monstre du calendrier (MONSTER_ID)
}

local function reward(stars: number, eggs: number?, monster: boolean?): DailyReward
	return table.freeze({ stars = stars, eggs = eggs or 0, monster = monster == true }) :: DailyReward
end

local DailyRewardConfig = {
	MONSTER_ID = "DailyChampion", -- MonsterConfig (liste EXCLUSIVE)
	-- Dégâts, par rapport au meilleur monstre capturé du joueur (Astral-Nexus, payant : 1,5)
	MONSTER_POWER = 1.25,
	FINAL_REPEAT_STARS = 50,
	-- Une semaine : 7 récompenses
	DAYS = table.freeze({
		reward(5),
		reward(10),
		reward(0, 1),
		reward(10),
		reward(15),
		reward(20, 1),
		reward(0, 0, true),
	}) :: { DailyReward },
}

return table.freeze(DailyRewardConfig)
