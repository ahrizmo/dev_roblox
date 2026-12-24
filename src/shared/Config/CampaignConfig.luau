--!strict
-- Mode Campagne (ReplicatedStorage.Shared.Config.CampaignConfig) : WAVES_PER_ZONE vagues par zone du jeu, dans l'ordre
-- de ZoneConfig. Le boss arrive AVEC sa vague, au milieu des ennemis : la vague est validée quand il ne reste plus
-- personne. Un boss qui atteint la base (ou une base à 0 PV) la détruit et la campagne reprend au dernier palier.
-- Stats des ennemis : BattleConfig (formules communes), selon la FORCE de la vague (DIFFICULTY) ; boss : BossConfig.
-- Module PUR (aucune API Roblox) : chargé par les tests Lune.

local CampaignConfig = {
	-- La dernière vague d'une zone ouvre la zone suivante ; la moitié ouvre son île la plus avancée (ZoneConfig)
	WAVES_PER_ZONE = 20,
	-- Force d'une vague { vague, force }, en ligne droite entre deux points : c'est elle qui fixe PV, vitesse, nombre
	-- d'ennemis, PV du boss et pièces. La fin de chaque zone garde la difficulté réglée quand les zones s'ouvraient aux
	-- vagues 15 / 20 / 25 / 35 / 45. Au-delà du dernier point : même pente que le dernier segment.
	DIFFICULTY = table.freeze({
		table.freeze({ 1, 1 }),
		table.freeze({ 20, 15 }),
		table.freeze({ 40, 20 }),
		table.freeze({ 60, 25 }),
		table.freeze({ 80, 35 }),
		table.freeze({ 100, 45 }),
	}),
	-- Nombre d'ennemis (hors boss) d'une vague de force f : COUNT_BASE + COUNT_PER_WAVE × (f - 1), plafonné
	COUNT_BASE = 3,
	COUNT_PER_WAVE = 1.6,
	COUNT_MAX = 40,
	SPAWN_INTERVAL = 1.0, -- secondes entre deux apparitions (raccourci au fil des vagues…)
	SPAWN_INTERVAL_MIN = 0.45, -- … jusqu'à ce plancher
	SPAWN_INTERVAL_STEP = 0.01, -- secondes retirées par point de force
	PAUSE_BETWEEN_WAVES = 5, -- secondes entre la fin d'une vague et la suivante (passable)
	BOSS_POSITION = 0.6, -- le boss sort après cette part des ennemis de la vague (0 = premier, 1 = dernier)

	-- Types d'ennemis hors des époques (ERAS) : poids dans la vague, à partir de la vague `from`
	KIND_WEIGHTS = table.freeze({
		table.freeze({ kind = "Normal", weight = 60, from = 1 }),
		table.freeze({ kind = "Fast", weight = 15, from = 3 }),
		table.freeze({ kind = "Tank", weight = 15, from = 5 }),
		table.freeze({ kind = "Brute", weight = 10, from = 8 }),
		table.freeze({ kind = "Elite", weight = 3, from = 12 }),
	}),

	-- Époques : de la vague `first` à la vague `last`, les ennemis et les boss viennent d'une seule famille (types et boss
	-- ci-dessous, à partir de la vague `from`). Un nouveau type toutes les trois vagues ; après la dernière époque : types
	-- habituels (KIND_WEIGHTS) et rotation des boss (BossConfig.FAMILIES).
	ERAS = table.freeze({
		-- Forêt : slimes. Le grand frère de chaque type est le boss, puis ils défilent (16 à 19) ; le Roi est le boss final
		table.freeze({
			id = "Slimes",
			first = 1,
			last = 20,
			KIND_WEIGHTS = table.freeze({
				table.freeze({ kind = "RedSlime", weight = 50, from = 1 }),
				table.freeze({ kind = "YellowSlime", weight = 18, from = 4 }),
				table.freeze({ kind = "BlueSlime", weight = 13, from = 7 }),
				table.freeze({ kind = "GreenSlime", weight = 12, from = 10 }),
				table.freeze({ kind = "PurpleSlime", weight = 9, from = 13 }),
			}),
			BOSSES = table.freeze({
				table.freeze({ family = "ChiefRed", from = 1 }),
				table.freeze({ family = "ChiefYellow", from = 4 }),
				table.freeze({ family = "ChiefBlue", from = 7 }),
				table.freeze({ family = "ChiefGreen", from = 10 }),
				table.freeze({ family = "ChiefPurple", from = 13 }),
				table.freeze({ family = "ChiefRed", from = 16 }),
				table.freeze({ family = "ChiefYellow", from = 17 }),
				table.freeze({ family = "ChiefBlue", from = 18 }),
				table.freeze({ family = "ChiefGreen", from = 19 }),
				table.freeze({ family = "TitanSlimeKing", from = 20 }),
			}),
		}),
		-- Désert : gobelins. Même déroulé, le Chef de guerre est le boss final
		table.freeze({
			id = "Goblins",
			first = 21,
			last = 40,
			KIND_WEIGHTS = table.freeze({
				table.freeze({ kind = "GoblinScout", weight = 48, from = 21 }),
				table.freeze({ kind = "GoblinRunner", weight = 18, from = 24 }),
				table.freeze({ kind = "GoblinBrute", weight = 13, from = 27 }),
				table.freeze({ kind = "GoblinBomber", weight = 12, from = 30 }),
				table.freeze({ kind = "GoblinShaman", weight = 9, from = 33 }),
			}),
			BOSSES = table.freeze({
				table.freeze({ family = "ChiefScout", from = 21 }),
				table.freeze({ family = "ChiefRunner", from = 24 }),
				table.freeze({ family = "ChiefBrute", from = 27 }),
				table.freeze({ family = "ChiefBomber", from = 30 }),
				table.freeze({ family = "ChiefShaman", from = 33 }),
				table.freeze({ family = "ChiefScout", from = 36 }),
				table.freeze({ family = "ChiefRunner", from = 37 }),
				table.freeze({ family = "ChiefBrute", from = 38 }),
				table.freeze({ family = "ChiefBomber", from = 39 }),
				table.freeze({ family = "GoblinWarChief", from = 40 }),
			}),
		}),
	}),

	-- Boss de la vague w : stats d'un ennemi normal de la vague × multiplicateurs (puis × ceux de sa famille)
	-- PV du boss = PV d'un ennemi normal × multiplicateur, de BOSS_HP_MULT_START (force 1) à BOSS_HP_MULT (force
	-- 1 + BOSS_HP_RAMP), puis stable
	BOSS_HP_MULT_START = 1.5, -- toujours plus de PV que le plus résistant des ennemis de sa vague (test Lune)
	BOSS_HP_MULT = 40,
	BOSS_HP_RAMP = 30,
	BOSS_HP_RAMP_POWER = 2, -- montée en t² : lente au début, il arrive avec sa vague
	-- Vitesse du boss : lourd et lent à la force 1 (le temps de l'abattre avec un seul monstre), normale après la rampe
	BOSS_SPEED_MULT_START = 0.4,
	BOSS_SPEED_MULT = 0.8,
	BOSS_SPEED_RAMP = 8, -- points de force
	BOSS_DAMAGE = 999, -- un boss qui passe détruit la base
	BOSS_FAMILY_EVERY = 10, -- nouvelle famille de boss toutes les … vagues (puis on recommence, plus fort)
}

return table.freeze(CampaignConfig)
