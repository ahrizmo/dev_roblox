--!strict
-- Monstre payant (décision du porteur du projet, 26/12/2026) : achat direct en Étoiles, à prix fixe, sans hasard.
-- SEULE exception à la règle « aucun avantage décisif payant » : posé au champ de bataille, il frappe POWER fois plus
-- fort que le meilleur AUTRE monstre de son propriétaire, et le suit quand celui-ci progresse (Modules/PaidMonster).
-- Il n'apparaît jamais dans un monde : ni capture, ni mutation, ni niveau, ni Bestiaire.
-- Offre de lancement : VRAIE offre. Après LAUNCH_END, le prix normal s'applique partout, serveur compris.
-- Module PUR, testé par Lune.

local PaidMonsterConfig = {
	ID = "AstralNexus", -- MonsterConfig (liste PAID)
	PRICE = 1500, -- en Étoiles
	POWER = 1.5, -- dégâts, par rapport au meilleur autre monstre du joueur (même cadence, même portée)
	LAUNCH_DISCOUNT = 20, -- %
	-- Dates de l'offre, heure Unix UTC : à régler sur le vrai jour de publication, puis à ne plus prolonger.
	LAUNCH_START = 1798243200, -- 26/12/2026 00:00
	LAUNCH_END = 1799452800, -- 09/01/2027 00:00
	-- Joueur sans aucun monstre : rareté qui sert de référence, au niveau 1
	FALLBACK_RARITY = "Common",
}

return table.freeze(PaidMonsterConfig)
