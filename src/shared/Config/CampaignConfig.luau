--!strict
-- Mode Campagne (ReplicatedStorage.Shared.Config.CampaignConfig) : vagues, puis un boss obligatoire à la fin de
-- chaque vague. Vaincre le boss valide la vague ; un boss qui atteint la base (ou une base à 0 PV) la détruit et la
-- campagne repart à la vague 1. Stats des ennemis : BattleConfig (formules communes) ; boss : BossConfig.
-- Module PUR (aucune API Roblox) : chargé par les tests Lune.

local CampaignConfig = {
	-- Nombre d'ennemis (hors boss) de la vague w : COUNT_BASE + COUNT_PER_WAVE × (w - 1), plafonné
	COUNT_BASE = 5,
	COUNT_PER_WAVE = 1.5,
	COUNT_MAX = 40,
	SPAWN_INTERVAL = 1.0, -- secondes entre deux apparitions (raccourci au fil des vagues…)
	SPAWN_INTERVAL_MIN = 0.45, -- … jusqu'à ce plancher
	SPAWN_INTERVAL_STEP = 0.01, -- secondes retirées par vague
	PAUSE_BETWEEN_WAVES = 5, -- secondes entre la victoire sur le boss et la vague suivante (passable)
	BOSS_DELAY = 2, -- secondes entre le dernier ennemi éliminé et l'arrivée du boss (annonce)

	-- Types d'ennemis hors des époques (ERAS) : poids dans la vague, à partir de la vague `from`
	KIND_WEIGHTS = table.freeze({
		table.freeze({ kind = "Normal", weight = 60, from = 1 }),
		table.freeze({ kind = "Fast", weight = 15, from = 3 }),
		table.freeze({ kind = "Tank", weight = 15, from = 5 }),
		table.freeze({ kind = "Brute", weight = 10, from = 8 }),
		table.freeze({ kind = "Elite", weight = 3, from = 12 }),
	}),

	-- Époques : de la vague `first` à la vague `last`, les ennemis et les boss viennent d'une seule famille (types et boss
	-- ci-dessous, à partir de la vague `from`). Un nouveau type toutes les deux vagues ; après la dernière époque : types
	-- habituels (KIND_WEIGHTS) et rotation des boss (BossConfig.FAMILIES).
	ERAS = table.freeze({
		-- Slimes : le grand frère de chaque type est le boss ; le Roi des slimes règne dès la vague 10
		table.freeze({
			id = "Slimes",
			first = 1,
			last = 14,
			KIND_WEIGHTS = table.freeze({
				table.freeze({ kind = "RedSlime", weight = 50, from = 1 }),
				table.freeze({ kind = "YellowSlime", weight = 18, from = 3 }),
				table.freeze({ kind = "BlueSlime", weight = 13, from = 5 }),
				table.freeze({ kind = "GreenSlime", weight = 12, from = 7 }),
				table.freeze({ kind = "PurpleSlime", weight = 9, from = 9 }),
			}),
			BOSSES = table.freeze({
				table.freeze({ family = "ChiefRed", from = 1 }),
				table.freeze({ family = "ChiefYellow", from = 3 }),
				table.freeze({ family = "ChiefBlue", from = 5 }),
				table.freeze({ family = "ChiefGreen", from = 7 }),
				table.freeze({ family = "ChiefPurple", from = 9 }),
				table.freeze({ family = "TitanSlimeKing", from = 10 }),
			}),
		}),
		-- Gobelins : le Chef de guerre mène l'invasion (vague 15), envoie ses champions, puis revient pour la fin
		table.freeze({
			id = "Goblins",
			first = 15,
			last = 30,
			KIND_WEIGHTS = table.freeze({
				table.freeze({ kind = "GoblinScout", weight = 48, from = 15 }),
				table.freeze({ kind = "GoblinRunner", weight = 18, from = 17 }),
				table.freeze({ kind = "GoblinBrute", weight = 13, from = 19 }),
				table.freeze({ kind = "GoblinBomber", weight = 12, from = 21 }),
				table.freeze({ kind = "GoblinShaman", weight = 9, from = 23 }),
			}),
			BOSSES = table.freeze({
				table.freeze({ family = "GoblinWarChief", from = 15 }),
				table.freeze({ family = "ChiefScout", from = 16 }),
				table.freeze({ family = "ChiefRunner", from = 17 }),
				table.freeze({ family = "ChiefBrute", from = 19 }),
				table.freeze({ family = "ChiefBomber", from = 21 }),
				table.freeze({ family = "ChiefShaman", from = 23 }),
				table.freeze({ family = "GoblinWarChief", from = 25 }),
			}),
		}),
	}),

	-- Boss de la vague w : stats d'un ennemi normal de la vague × multiplicateurs (puis × ceux de sa famille)
	-- PV du boss = PV d'un ennemi normal × multiplicateur, de BOSS_HP_MULT_START (vague 1) à BOSS_HP_MULT (vague
	-- 1 + BOSS_HP_RAMP), puis stable
	BOSS_HP_MULT_START = 1,
	BOSS_HP_MULT = 40,
	BOSS_HP_RAMP = 30,
	BOSS_HP_RAMP_POWER = 2, -- montée en t² (lente au début)
	BOSS_SPEED_MULT = 0.8,
	BOSS_DAMAGE = 999, -- un boss qui passe détruit la base
	BOSS_FAMILY_EVERY = 10, -- nouvelle famille de boss toutes les … vagues (puis on recommence, plus fort)
}

return table.freeze(CampaignConfig)
