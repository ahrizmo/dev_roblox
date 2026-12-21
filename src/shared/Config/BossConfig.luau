--!strict
-- Boss du champ de bataille (ReplicatedStorage.Shared.Config.BossConfig) : familles originales, communes aux deux
-- modes. Chaque famille a un nom, une apparence (blocs voxel), des multiplicateurs de stats, une capacité spéciale et
-- un bonus de récompense. Les capacités n'agissent que sur le camp ennemi : un boss n'attaque JAMAIS les monstres
-- posés (ils sont invulnérables), son seul but est d'atteindre la base.
-- Capacités (appliquées par le serveur, Battle/EnemyRuntime) :
--   Armor  : toutes les `every` s, résistance + `amount` pendant `duration` s
--   Summon : toutes les `every` s, fait apparaître `count` sbires (ennemis normaux à `amount` × leurs PV) à sa hauteur
--   Phase  : toutes les `every` s, intouchable (non ciblable) pendant `duration` s
--   Regen  : rend `amount` × ses PV max par seconde
--   Rush   : toutes les `every` s, vitesse × `amount` pendant `duration` s
-- Module PUR (aucune API Roblox) : chargé par les tests Lune.

export type BossPart = {
	size: { number }, -- studs
	offset: { number }, -- par rapport au centre du corps (avant = -Z)
	color: { number }, -- RGB
	neon: boolean?,
}

export type BossAbility = {
	kind: string, -- "Armor" | "Summon" | "Phase" | "Regen" | "Rush"
	every: number,
	duration: number,
	amount: number,
	count: number,
	text: string, -- description affichée
}

export type BossFamily = {
	id: string,
	displayName: string,
	color: { number }, -- couleur du corps
	size: number, -- côté du corps (studs)
	hpMult: number,
	speedMult: number,
	coinMult: number, -- × récompense en pièces
	bonusFragments: number, -- fragments en plus à chaque victoire contre cette famille
	ability: BossAbility,
	parts: { BossPart }, -- décor du modèle, soudé au corps
}

local function freezeParts(parts: { BossPart }): { BossPart }
	for _, part in parts do
		table.freeze(part)
	end
	return table.freeze(parts)
end

local FAMILIES: { BossFamily } = {
	{
		id = "RocTitan",
		displayName = "Roc-Titan",
		color = { 120, 110, 100 },
		size = 7,
		hpMult = 1.3,
		speedMult = 0.85,
		coinMult = 1,
		bonusFragments = 0,
		ability = {
			kind = "Armor",
			every = 8,
			duration = 3,
			amount = 0.5,
			count = 0,
			text = "Se couvre de pierre : résistance accrue par moments",
		},
		parts = freezeParts({
			{ size = { 4, 3, 3 }, offset = { 0, 4.8, -1 }, color = { 100, 92, 84 } },
			{ size = { 0.8, 0.8, 0.4 }, offset = { -1, 5, -2.6 }, color = { 255, 140, 40 }, neon = true },
			{ size = { 0.8, 0.8, 0.4 }, offset = { 1, 5, -2.6 }, color = { 255, 140, 40 }, neon = true },
			{ size = { 2.5, 5, 2.5 }, offset = { -4.6, 0.5, 0 }, color = { 90, 84, 78 } },
			{ size = { 2.5, 5, 2.5 }, offset = { 4.6, 0.5, 0 }, color = { 90, 84, 78 } },
		}),
	},
	{
		id = "Ruchemere",
		displayName = "Ruchemère",
		color = { 220, 170, 40 },
		size = 6,
		hpMult = 1,
		speedMult = 0.9,
		coinMult = 1.1,
		bonusFragments = 1,
		ability = {
			kind = "Summon",
			every = 7,
			duration = 0,
			amount = 0.5,
			count = 3,
			text = "Fait éclore des sbires en avançant",
		},
		parts = freezeParts({
			{ size = { 3.5, 3, 3 }, offset = { 0, 4.2, -1.5 }, color = { 60, 40, 20 } },
			{ size = { 1, 1, 0.4 }, offset = { -0.9, 4.4, -3.1 }, color = { 255, 60, 60 }, neon = true },
			{ size = { 1, 1, 0.4 }, offset = { 0.9, 4.4, -3.1 }, color = { 255, 60, 60 }, neon = true },
			{ size = { 4, 0.4, 3 }, offset = { -4.5, 2.5, 1 }, color = { 200, 230, 255 } },
			{ size = { 4, 0.4, 3 }, offset = { 4.5, 2.5, 1 }, color = { 200, 230, 255 } },
			{ size = { 6.2, 1, 6.2 }, offset = { 0, 0, 0 }, color = { 50, 35, 20 } },
		}),
	},
	{
		id = "Brumorphe",
		displayName = "Brumorphe",
		color = { 150, 190, 220 },
		size = 6,
		hpMult = 0.9,
		speedMult = 1.05,
		coinMult = 1.2,
		bonusFragments = 1,
		ability = {
			kind = "Phase",
			every = 6,
			duration = 2,
			amount = 0,
			count = 0,
			text = "Se dissout dans la brume : intouchable par moments",
		},
		parts = freezeParts({
			{ size = { 3, 3, 3 }, offset = { 0, 4.5, 0 }, color = { 190, 220, 240 } },
			{ size = { 2.6, 0.6, 0.4 }, offset = { 0, 4.8, -1.6 }, color = { 120, 255, 255 }, neon = true },
			{ size = { 1.5, 1.5, 1.5 }, offset = { -4, 2, 0 }, color = { 170, 210, 235 } },
			{ size = { 1.5, 1.5, 1.5 }, offset = { 4, 2, 0 }, color = { 170, 210, 235 } },
			{ size = { 4, 2, 4 }, offset = { 0, -3.5, 0 }, color = { 130, 170, 200 } },
		}),
	},
	{
		id = "Verdhydre",
		displayName = "Verdhydre",
		color = { 60, 150, 70 },
		size = 7,
		hpMult = 1.15,
		speedMult = 0.8,
		coinMult = 1.2,
		bonusFragments = 2,
		ability = {
			kind = "Regen",
			every = 0,
			duration = 0,
			amount = 0.02,
			count = 0,
			text = "Repousse sans cesse : regagne des PV chaque seconde",
		},
		parts = freezeParts({
			{ size = { 2, 2, 2 }, offset = { -2.5, 5, -1.5 }, color = { 80, 180, 80 } },
			{ size = { 2, 2, 2 }, offset = { 0, 5.8, -1.5 }, color = { 80, 180, 80 } },
			{ size = { 2, 2, 2 }, offset = { 2.5, 5, -1.5 }, color = { 80, 180, 80 } },
			{ size = { 0.5, 0.5, 0.4 }, offset = { -2.5, 5.2, -2.6 }, color = { 255, 240, 80 }, neon = true },
			{ size = { 0.5, 0.5, 0.4 }, offset = { 0, 6, -2.6 }, color = { 255, 240, 80 }, neon = true },
			{ size = { 0.5, 0.5, 0.4 }, offset = { 2.5, 5.2, -2.6 }, color = { 255, 240, 80 }, neon = true },
		}),
	},
	{
		id = "Tonnebelier",
		displayName = "Tonnebélier",
		color = { 70, 80, 160 },
		size = 6.5,
		hpMult = 1.05,
		speedMult = 1,
		coinMult = 1.3,
		bonusFragments = 2,
		ability = {
			kind = "Rush",
			every = 9,
			duration = 2,
			amount = 2.2,
			count = 0,
			text = "Charge foudroyante : fonce vers la base par moments",
		},
		parts = freezeParts({
			{ size = { 3.5, 3, 3.5 }, offset = { 0, 2.5, -4.5 }, color = { 60, 66, 140 } },
			{ size = { 1, 3, 1 }, offset = { -2, 4.5, -4.5 }, color = { 240, 240, 200 } },
			{ size = { 1, 3, 1 }, offset = { 2, 4.5, -4.5 }, color = { 240, 240, 200 } },
			{ size = { 3.6, 0.5, 0.4 }, offset = { 0, 3, -6.3 }, color = { 120, 200, 255 }, neon = true },
		}),
	},
}

local byId: { [string]: BossFamily } = {}
for _, family in FAMILIES do
	byId[family.id] = family
	table.freeze(family.ability)
	table.freeze(family.color)
	table.freeze(family)
end

local BossConfig = {
	FAMILIES = table.freeze(FAMILIES),
}

function BossConfig.get(id: string): BossFamily?
	return byId[id]
end

return table.freeze(BossConfig)
