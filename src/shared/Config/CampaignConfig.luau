--!strict
-- Mode Campagne (ReplicatedStorage.Shared.Config.CampaignConfig) : WAVES_PER_ZONE vagues par zone du jeu, dans l'ordre
-- de ZoneConfig. Le boss arrive AVEC sa vague, au milieu des ennemis : la vague est validée quand il ne reste plus
-- personne. Un boss qui atteint la base (ou une base à 0 PV) la détruit et la campagne reprend au dernier palier.
-- Stats des ennemis : BattleConfig (formules communes), selon la FORCE de la vague (DIFFICULTY) ; boss : BossConfig.
-- La Campagne se termine à LAST_WAVE : ensuite, les dernières vagues peuvent être rejouées (BattleRewards.playableWave).
-- Module PUR (aucune API Roblox) : chargé par les tests Lune.

local CampaignConfig = {
	LAST_WAVE = 120, -- dernière vague de la dernière époque (ERAS)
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
	-- PV des ennemis et des boss de la Campagne seulement (le mode Infini, les pièces et les sbires appelés ne changent pas) :
	-- { vague, multiplicateur }, en ligne droite entre deux points. La baisse finale compense la montée de la force : la
	-- vague 120 demande 4 Secret et les meilleurs monstres de la Dimension au niveau 5 (test Lune).
	TOUGHNESS = table.freeze({
		table.freeze({ 1, 1 }),
		table.freeze({ 11, 1.15 }),
		table.freeze({ 100, 1.15 }),
		table.freeze({ 120, 0.85 }),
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
			displayName = "Slimes",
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
			displayName = "Goblins",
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
		-- Montagnes glacées : Gelés. Même déroulé, le Colosse du blizzard est le boss final
		table.freeze({
			id = "Frozen",
			displayName = "The Frozen",
			first = 41,
			last = 60,
			KIND_WEIGHTS = table.freeze({
				table.freeze({ kind = "Shiverling", weight = 48, from = 41 }),
				table.freeze({ kind = "IceSkater", weight = 18, from = 44 }),
				table.freeze({ kind = "GlacierBearer", weight = 13, from = 47 }),
				table.freeze({ kind = "FrostHusk", weight = 12, from = 50 }),
				table.freeze({ kind = "GaleShaman", weight = 9, from = 53 }),
			}),
			BOSSES = table.freeze({
				table.freeze({ family = "ChiefShiverling", from = 41 }),
				table.freeze({ family = "ChiefSkater", from = 44 }),
				table.freeze({ family = "ChiefBearer", from = 47 }),
				table.freeze({ family = "ChiefHusk", from = 50 }),
				table.freeze({ family = "ChiefGale", from = 53 }),
				table.freeze({ family = "ChiefShiverling", from = 56 }),
				table.freeze({ family = "ChiefSkater", from = 57 }),
				table.freeze({ family = "ChiefBearer", from = 58 }),
				table.freeze({ family = "ChiefHusk", from = 59 }),
				table.freeze({ family = "BlizzardColossus", from = 60 }),
			}),
		}),
		-- Volcan : Cendreux. Même déroulé, le Seigneur des scories est le boss final
		table.freeze({
			id = "Ashen",
			displayName = "The Ashen",
			first = 61,
			last = 80,
			KIND_WEIGHTS = table.freeze({
				table.freeze({ kind = "Emberling", weight = 48, from = 61 }),
				table.freeze({ kind = "Flamelet", weight = 18, from = 64 }),
				table.freeze({ kind = "SlagGuard", weight = 13, from = 67 }),
				table.freeze({ kind = "DeadEmber", weight = 12, from = 70 }),
				table.freeze({ kind = "Cauldroner", weight = 9, from = 73 }),
			}),
			BOSSES = table.freeze({
				table.freeze({ family = "ChiefEmberling", from = 61 }),
				table.freeze({ family = "ChiefFlamelet", from = 64 }),
				table.freeze({ family = "ChiefSlagGuard", from = 67 }),
				table.freeze({ family = "ChiefDeadEmber", from = 70 }),
				table.freeze({ family = "ChiefCauldroner", from = 73 }),
				table.freeze({ family = "ChiefEmberling", from = 76 }),
				table.freeze({ family = "ChiefFlamelet", from = 77 }),
				table.freeze({ family = "ChiefSlagGuard", from = 78 }),
				table.freeze({ family = "ChiefDeadEmber", from = 79 }),
				table.freeze({ family = "SlagLord", from = 80 }),
			}),
		}),
		-- Îles célestes : Garde des nuées. Même déroulé, l'Archonte de l'orage est le boss final
		table.freeze({
			id = "SkyGuard",
			displayName = "Sky Guard",
			first = 81,
			last = 100,
			KIND_WEIGHTS = table.freeze({
				table.freeze({ kind = "Puffguard", weight = 48, from = 81 }),
				table.freeze({ kind = "WindScout", weight = 18, from = 84 }),
				table.freeze({ kind = "GoldShield", weight = 13, from = 87 }),
				table.freeze({ kind = "Mistling", weight = 12, from = 90 }),
				table.freeze({ kind = "Chimer", weight = 9, from = 93 }),
			}),
			BOSSES = table.freeze({
				table.freeze({ family = "ChiefPuffguard", from = 81 }),
				table.freeze({ family = "ChiefWindScout", from = 84 }),
				table.freeze({ family = "ChiefGoldShield", from = 87 }),
				table.freeze({ family = "ChiefMistling", from = 90 }),
				table.freeze({ family = "ChiefChimer", from = 93 }),
				table.freeze({ family = "ChiefPuffguard", from = 96 }),
				table.freeze({ family = "ChiefWindScout", from = 97 }),
				table.freeze({ family = "ChiefGoldShield", from = 98 }),
				table.freeze({ family = "ChiefMistling", from = 99 }),
				table.freeze({ family = "StormArchon", from = 100 }),
			}),
		}),
		-- Dimension mystérieuse : Échos. Même déroulé, le Premier Écho est le boss final
		table.freeze({
			id = "Echoes",
			displayName = "Echoes",
			first = 101,
			last = 120,
			KIND_WEIGHTS = table.freeze({
				table.freeze({ kind = "Reflection", weight = 48, from = 101 }),
				table.freeze({ kind = "Shardling", weight = 18, from = 104 }),
				table.freeze({ kind = "Monolith", weight = 13, from = 107 }),
				table.freeze({ kind = "Backstep", weight = 12, from = 110 }),
				table.freeze({ kind = "Metronome", weight = 9, from = 113 }),
			}),
			BOSSES = table.freeze({
				table.freeze({ family = "ChiefReflection", from = 101 }),
				table.freeze({ family = "ChiefShardling", from = 104 }),
				table.freeze({ family = "ChiefMonolith", from = 107 }),
				table.freeze({ family = "ChiefBackstep", from = 110 }),
				table.freeze({ family = "ChiefMetronome", from = 113 }),
				table.freeze({ family = "ChiefReflection", from = 116 }),
				table.freeze({ family = "ChiefShardling", from = 117 }),
				table.freeze({ family = "ChiefMonolith", from = 118 }),
				table.freeze({ family = "ChiefBackstep", from = 119 }),
				table.freeze({ family = "FirstEcho", from = 120 }),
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
