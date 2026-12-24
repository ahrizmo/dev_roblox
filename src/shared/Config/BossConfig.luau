--!strict
-- Boss du champ de bataille (ReplicatedStorage.Shared.Config.BossConfig) : familles originales, communes aux deux
-- modes. Chaque famille a un nom, une apparence (blocs voxel), des multiplicateurs de stats, une capacité spéciale et
-- un bonus de récompense. Les capacités n'agissent que sur le camp ennemi : un boss n'attaque JAMAIS les monstres
-- posés (ils sont invulnérables), son seul but est d'atteindre la base.
-- Capacités : voir BattleConfig.EnemyAbility.
-- Module PUR (aucune API Roblox) : chargé par les tests Lune.

local BattleConfig = require(script.Parent.BattleConfig)

export type BossPart = {
	size: { number }, -- studs
	offset: { number }, -- par rapport au centre du corps (avant = -Z)
	color: { number }, -- RGB
	neon: boolean?,
}

export type BossAbility = BattleConfig.EnemyAbility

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
	model: string?, -- modèle voxel de EnemyModelConfig (remplace le corps et `parts`)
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

-- Boss des vagues 1 à 20 de la Campagne (CampaignConfig.ERAS) : grands slimes, puis le Roi, boss final de la Forêt
-- (vague 20). Hors de FAMILIES : ils n'entrent pas dans la rotation des autres vagues ni du mode Infini.
local SLIMES: { BossFamily } = {
	{
		id = "ChiefRed",
		displayName = "Grand Slime rouge",
		color = { 214, 48, 58 },
		size = 6.4,
		hpMult = 1.05,
		speedMult = 1,
		coinMult = 1,
		bonusFragments = 0,
		model = "RedSlime",
		ability = {
			kind = "Summon",
			every = 9,
			duration = 0,
			amount = 1,
			count = 2,
			minion = "RedMini",
			text = "Bourgeonne : des mini-slimes se détachent de lui",
		},
		parts = {},
	},
	{
		id = "ChiefYellow",
		displayName = "Grand Slime éclair",
		color = { 236, 208, 40 },
		size = 5.2,
		hpMult = 0.8,
		speedMult = 0.9,
		coinMult = 1,
		bonusFragments = 0,
		model = "YellowSlime",
		ability = {
			kind = "Rush",
			every = 5,
			duration = 1.2,
			amount = 2.2,
			count = 0,
			text = "Grande ruée : fonce vers la base par moments",
		},
		parts = {},
	},
	{
		id = "ChiefBlue",
		displayName = "Grand Slime blindé",
		color = { 34, 62, 160 },
		size = 7,
		hpMult = 1.1,
		speedMult = 0.8,
		coinMult = 1,
		bonusFragments = 0,
		model = "BlueSlime",
		ability = {
			kind = "Armor",
			every = 7,
			duration = 3,
			amount = 0.4,
			count = 0,
			text = "Gélatine durcie : résistance accrue par moments",
		},
		parts = {},
	},
	{
		id = "ChiefGreen",
		displayName = "Grand Slime toxique",
		color = { 70, 168, 50 },
		size = 6.4,
		hpMult = 1.1,
		speedMult = 0.9,
		coinMult = 1,
		bonusFragments = 0,
		model = "GreenSlime",
		ability = {
			kind = "Summon",
			every = 9,
			duration = 0,
			amount = 0.5,
			count = 1,
			minion = "GreenSlime",
			text = "Bouture : fait pousser des slimes toxiques devant lui",
		},
		parts = {},
	},
	{
		id = "ChiefPurple",
		displayName = "Grand Slime régénérant",
		color = { 98, 44, 178 },
		size = 5.8,
		hpMult = 1.1,
		speedMult = 0.9,
		coinMult = 1,
		bonusFragments = 0,
		model = "PurpleSlime",
		ability = {
			kind = "Regen",
			every = 0,
			duration = 0,
			amount = 0.01,
			count = 0,
			text = "Cellules immortelles : regagne des PV chaque seconde",
		},
		parts = {},
	},
	{
		id = "TitanSlimeKing",
		displayName = "Titan, Roi des slimes",
		color = { 40, 120, 130 },
		size = 8.5,
		hpMult = 1.4,
		speedMult = 0.85,
		coinMult = 1.1,
		bonusFragments = 1,
		model = "TitanSlimeKing",
		ability = {
			kind = "Court",
			every = 6,
			duration = 6,
			amount = 0.05,
			count = 3,
			minion = "Courtier",
			heal = 0.03,
			text = "Cour royale : appelle ses sujets, puis absorbe les survivants pour se soigner",
		},
		parts = {},
	},
}

-- Boss des vagues 21 à 40 de la Campagne (CampaignConfig.ERAS) : champions gobelins et leur Chef de guerre.
-- Hors de FAMILIES, comme les slimes.
local GOBLINS: { BossFamily } = {
	{
		id = "ChiefScout",
		displayName = "Grand Éclaireur gobelin",
		color = { 92, 150, 54 },
		size = 7.4,
		hpMult = 1.05,
		speedMult = 1,
		coinMult = 1,
		bonusFragments = 0,
		model = "GoblinScout",
		ability = {
			kind = "Summon",
			every = 8,
			duration = 0,
			amount = 0.6,
			count = 2,
			minion = "GoblinScout",
			text = "Cor d'alerte : appelle des éclaireurs en renfort",
		},
		parts = {},
	},
	{
		id = "ChiefRunner",
		displayName = "Grand Coureur gobelin",
		color = { 181, 48, 50 },
		size = 7,
		hpMult = 1,
		speedMult = 0.95,
		coinMult = 1,
		bonusFragments = 0,
		model = "GoblinRunner",
		ability = {
			kind = "Frenzy",
			every = 0,
			duration = 0,
			amount = 1.35,
			count = 0,
			threshold = 0.5,
			text = "Sauve-qui-peut : à la moitié de sa vie, il se met à foncer",
		},
		parts = {},
	},
	{
		id = "ChiefBrute",
		displayName = "Grande Brute gobeline",
		color = { 116, 116, 124 },
		size = 8.4,
		hpMult = 1.1,
		speedMult = 0.8,
		coinMult = 1,
		bonusFragments = 1,
		model = "GoblinBrute",
		ability = {
			kind = "Block",
			every = 0,
			duration = 0,
			amount = 0.6,
			count = 40,
			text = "Pavois : encaisse les 40 premiers coups, puis son bouclier se brise",
		},
		parts = {},
	},
	{
		id = "ChiefBomber",
		displayName = "Grand Bombardier gobelin",
		color = { 255, 154, 40 },
		size = 7.6,
		hpMult = 1.1,
		speedMult = 0.9,
		coinMult = 1,
		bonusFragments = 1,
		model = "GoblinBomber",
		ability = {
			kind = "Summon",
			every = 9,
			duration = 0,
			amount = 0.5,
			count = 1,
			minion = "GoblinBomber",
			text = "Mèche courte : envoie des bombardiers devant lui",
		},
		parts = {},
	},
	{
		id = "ChiefShaman",
		displayName = "Grand Chaman gobelin",
		color = { 180, 92, 255 },
		size = 7.6,
		hpMult = 1,
		speedMult = 0.9,
		coinMult = 1.1,
		bonusFragments = 1,
		model = "GoblinShaman",
		ability = {
			kind = "Phase",
			every = 7,
			duration = 2,
			amount = 0,
			count = 0,
			text = "Forme d'esprit : intouchable par moments",
		},
		parts = {},
	},
	{
		id = "GoblinWarChief",
		displayName = "Chef de guerre gobelin",
		color = { 142, 32, 40 },
		size = 10,
		hpMult = 1.35,
		speedMult = 0.85,
		coinMult = 1.2,
		bonusFragments = 2,
		model = "GoblinWarChief",
		ability = {
			kind = "Rally",
			every = 9,
			duration = 4,
			amount = 0.5,
			count = 2,
			minion = "GoblinScout",
			radius = 20,
			haste = 0.4,
			text = "Appel aux armes : appelle des éclaireurs et fait charger sa troupe",
		},
		parts = {},
	},
}

local byId: { [string]: BossFamily } = {}
for _, list in { FAMILIES, SLIMES, GOBLINS } do
	for _, family in list do
		byId[family.id] = family
		table.freeze(family.ability)
		table.freeze(family.color)
		table.freeze(family)
	end
end

local BossConfig = {
	FAMILIES = table.freeze(FAMILIES),
	SLIMES = table.freeze(SLIMES),
	GOBLINS = table.freeze(GOBLINS),
}

function BossConfig.get(id: string): BossFamily?
	return byId[id]
end

return table.freeze(BossConfig)
