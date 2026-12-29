--!strict
-- Monstres payants (décision du porteur du projet, 26 et 28/12/2026) : achat direct en Étoiles, à prix fixe, sans hasard.
-- SEULE exception à la règle « aucun avantage décisif payant » : posé au champ de bataille, chacun frappe POWER fois plus
-- fort que le meilleur monstre CAPTURÉ de son propriétaire, et le suit quand celui-ci progresse (Modules/PaidMonster).
-- Ils n'apparaissent jamais dans un monde : ni capture, ni mutation, ni niveau, ni Bestiaire.
-- Rotation : ils sont TOUS en vente en permanence au prix normal ; tous les OFFER_DAYS jours, le suivant de MONSTERS passe à
-- −OFFER_DISCOUNT %, prix appliqué par le serveur. Le compte à rebours affiché est donc toujours vrai.
-- Ajouter un monstre : une ligne À LA FIN de MONSTERS (+ MonsterConfig.EXCLUSIVE, AttackConfig, EscapeConfig).
-- Module PUR, testé par Lune.

export type PaidDef = { id: string, price: number }

local MONSTERS: { PaidDef } = {
	{ id = "AstralNexus", price = 1500 }, -- en Étoiles
	{ id = "SporeSovereign", price = 1500 },
	{ id = "KintsuRevenant", price = 1500 },
	{ id = "AegisCore", price = 1500 },
	{ id = "MirageSeraph", price = 1500 },
	{ id = "GlacierWyrm", price = 1500 },
	{ id = "SylvanSovereign", price = 1500 },
}

return table.freeze({
	MONSTERS = table.freeze(MONSTERS),
	MAX_MONSTERS = 7, -- taille prévue de la rotation
	POWER = 1.5, -- dégâts, par rapport au meilleur monstre capturé du joueur (même cadence, même portée)
	OFFER_DISCOUNT = 20, -- %
	OFFER_DAYS = 2,
	OFFER_START = 1798416000, -- 28/12/2026 00:00 UTC : début du premier tour. Ne plus y toucher une fois publié
	-- Joueur sans aucun monstre : rareté qui sert de référence, au niveau 1
	FALLBACK_RARITY = "Common",
})
