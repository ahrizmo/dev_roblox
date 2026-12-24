--!strict
-- MonsterAttackFx : effets d'« attaque » propres à certains monstres (repris des planches Blender, collection _FX,
-- qui n'est jamais exportée). Purement visuel et local ; déclenché par ce que le serveur écrit ou annonce :
-- - réaction (fuite du mini-jeu, téléportation) : suite d'événements datés (éclat, onde de choc, gerbe de cubes,
--   racines, secousse de caméra, son), calés sur l'animation de réaction de MonsterVisualsController ;
-- - accroché (attribut IsHooked) : bourrasque de cubes en spirale autour du monstre ;
-- - champ de bataille (remote BattleShot) : projectile + impact au lieu du simple trait.
-- Les cubes Neon (style voxel) restent visibles en effets réduits mais en plus petit nombre ; les particules
-- passent par QualityManager.burstCount (Emit ignore Enabled). Ajouter un monstre = une entrée dans PROFILES.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CameraShake = require(script.Parent.CameraShake)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local QualityManager = require(script.Parent.QualityManager)
local SoundConfig = require(ReplicatedStorage.Shared.Config.SoundConfig)
local SoundPlayer = require(script.Parent.SoundPlayer)

-- Point d'où part un événement : une part animée (tête, bout de la queue, patte avant gauche), le centre du Root,
-- ou l'avant du monstre (bord avant de la hitbox).
type Anchor = "head" | "tail" | "legFL" | "root" | "front"

type BurstDef = { color: Color3, count: number, speed: number, size: number }
type ShockDef = { color: Color3, radius: number, cubes: number, size: number }
-- Gerbe de cubes projetés. forward : -1..1, part de la vitesse dirigée vers l'avant (négatif = vers l'arrière) ;
-- gravity négative : les cubes s'envolent (corbeaux).
type SprayDef = {
	colors: { Color3 },
	count: number,
	size: number,
	up: NumberRange,
	out: NumberRange,
	forward: number?,
	gravity: number,
	duration: number,
}
type RootsDef = { color: Color3, count: number, radius: number, height: number }

type Event = {
	at: number, -- s après le début de la réaction
	anchor: Anchor,
	ground: boolean?, -- projeté sur le sol sous le point d'ancrage
	burst: BurstDef?, -- éclat de particules
	flash: { color: Color3, range: number }?, -- lumière brève
	shock: ShockDef?, -- anneau de cubes couchés qui s'élargit au sol
	spray: SprayDef?,
	roots: RootsDef?, -- racines lumineuses qui sortent du sol en cercle puis rentrent
	shake: { force: number, radius: number }?, -- secousse de caméra (si le joueur est proche)
	sound: SoundConfig.SoundName?,
}

type Profile = {
	react: { Event },
	-- radius et height : fractions de la hitbox (plus grande dimension au sol, hauteur)
	gust: { colors: { Color3 }, cubes: number, size: number, radius: number, height: number },
	shot: { colors: { Color3 }, size: number, impact: Color3, arc: number },
}

-- Couleurs reprises des planches (tools/blender/build_<monstre>.py). Délais calés sur la réaction de
-- MonsterVisualsController (1,2 s) : queue / sabot abattus entre 0,55 et 0,85 s, charge du Gallop au milieu.
local WYRM_SAP = Color3.fromHex("9aff6a")
local WYRM_LEAF = Color3.fromHex("6ab84a")
local WYRM_RUNE = Color3.fromHex("60ffc0")
local BOAR_THORN = Color3.fromHex("7ae05a")
local BOAR_THORN_LT = Color3.fromHex("62c64c")
local BOAR_DIRT = Color3.fromHex("6a4a30")
local BOAR_EYE = Color3.fromHex("ff5a1e")
local STAG_PETAL = Color3.fromHex("f8b4d2")
local STAG_ROOT = Color3.fromHex("c8ff6a")
local STAG_RUNE = Color3.fromHex("ffd24a")
local SYLVA_PETAL = Color3.fromHex("f4b0ec")
local SYLVA_LILAC = Color3.fromHex("b46cf0")
local SYLVA_LAMP = Color3.fromHex("7fe6d0")
local GRIM_CROW = Color3.fromHex("1e1a22")
local GRIM_RUNE = Color3.fromHex("b040ff")
local GRIM_STRAW = Color3.fromHex("c8a860")
local GRIM_GLOW = Color3.fromHex("ff8a3a")
local SPHINX_GEM = Color3.fromHex("5cf5e0")
local SPHINX_SUN = Color3.fromHex("ffd86a")
local MIRAGE_RUNE = Color3.fromHex("4fe8c0")
local MIRAGE_FLAME = Color3.fromHex("ffbe3c")
local TOMB_RUNE = Color3.fromHex("35e6bc")
local TOMB_STONE = Color3.fromHex("8a6a4a")
local SCORPION_LAVA = Color3.fromHex("ffa21e")
local SCORPION_SAND = Color3.fromHex("e2c48a")
local SCORPION_ROCK = Color3.fromHex("8a3c24")
local JACKAL_SUN = Color3.fromHex("ffb63e")
local JACKAL_SHADE = Color3.fromHex("2a2530")
local PYRAMID_SAND = Color3.fromHex("e0b676")
local PYRAMID_RUNE = Color3.fromHex("35e6bc")
local PYRAMID_GOLD = Color3.fromHex("ffc23a")

local VOID_PINK = Color3.fromHex("ec78f4")
local VOID_VIOLET = Color3.fromHex("7440bc")
local VOID_DARK = Color3.fromHex("2a2438")
local CLOCK_GOLD = Color3.fromHex("d8a848")
local SHARD_BLUE = Color3.fromHex("8fb4dc")
local SHARD_PINK = Color3.fromHex("c078d2")
local MANTIS_ROSE = Color3.fromHex("d050e8")
local CIPHER_PALE = Color3.fromHex("dcc0e4")

local PROFILES: { [string]: Profile } = {
	-- Rugit vers le ciel, puis abat la queue : onde de choc de sève et lianes.
	PrimordialWyrm = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = WYRM_RUNE, count = 40, speed = 18, size = 1.2 },
				flash = { color = WYRM_RUNE, range = 12 },
				sound = "MonsterRoar",
			},
			{
				at = 0.85,
				anchor = "tail",
				ground = true,
				shock = { color = WYRM_SAP, radius = 24, cubes = 30, size = 1.7 },
				spray = {
					colors = { WYRM_LEAF, WYRM_LEAF, WYRM_SAP },
					count = 14,
					size = 1.1,
					up = NumberRange.new(16, 28),
					out = NumberRange.new(4, 12),
					gravity = 40,
					duration = 0.9,
				},
				burst = { color = WYRM_SAP, count = 30, speed = 14, size = 1 },
				shake = { force = 1, radius = 60 },
				sound = "MonsterSlam",
			},
		},
		gust = { colors = { WYRM_LEAF, WYRM_SAP }, cubes = 28, size = 1.3, radius = 0.75, height = 1 },
		shot = { colors = { WYRM_SAP, WYRM_LEAF }, size = 1.8, impact = WYRM_SAP, arc = 2 },
	},
	-- Charge tête baissée (Gallop) : terre soulevée, coup de boutoir et gerbe d'épines vers l'avant.
	BrierBoar = {
		react = {
			{
				at = 0.1,
				anchor = "root",
				ground = true,
				spray = {
					colors = { BOAR_DIRT },
					count = 8,
					size = 0.45,
					up = NumberRange.new(5, 9),
					out = NumberRange.new(2, 5),
					forward = -0.6, -- vers l'arrière : les sabots poussent
					gravity = 35,
					duration = 0.6,
				},
				sound = "MonsterRoar",
			},
			{
				at = 0.6,
				anchor = "front",
				burst = { color = BOAR_EYE, count = 14, speed = 8, size = 0.5 },
				spray = {
					colors = { BOAR_THORN, BOAR_THORN_LT },
					count = 16,
					size = 0.4,
					up = NumberRange.new(3, 9),
					out = NumberRange.new(10, 18),
					forward = 0.85,
					gravity = 25,
					duration = 0.7,
				},
			},
			{
				at = 0.6,
				anchor = "front",
				ground = true,
				shock = { color = BOAR_DIRT, radius = 6, cubes = 14, size = 0.6 },
				shake = { force = 0.45, radius = 22 },
				sound = "MonsterSlam",
			},
		},
		gust = { colors = { BOAR_DIRT, BOAR_THORN_LT }, cubes = 14, size = 0.5, radius = 0.7, height = 0.5 },
		shot = { colors = { BOAR_THORN, BOAR_THORN_LT }, size = 0.7, impact = BOAR_THORN, arc = 0.5 },
	},
	-- Lève et abat le sabot avant : racines lumineuses qui jaillissent du sol, pétales, runes dorées.
	ElderwoodStag = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = STAG_RUNE, count = 18, speed = 7, size = 0.6 },
				flash = { color = STAG_RUNE, range = 10 },
				sound = "MonsterRoar",
			},
			{
				at = 0.55,
				anchor = "legFL",
				ground = true,
				roots = { color = STAG_ROOT, count = 9, radius = 3.2, height = 4.5 },
				shock = { color = STAG_ROOT, radius = 8, cubes = 16, size = 0.6 },
				spray = {
					colors = { STAG_PETAL, STAG_PETAL, STAG_ROOT },
					count = 16,
					size = 0.4,
					up = NumberRange.new(8, 14),
					out = NumberRange.new(2, 7),
					gravity = 12, -- les pétales retombent lentement
					duration = 1.1,
				},
				shake = { force = 0.55, radius = 28 },
				sound = "MonsterSlam",
			},
		},
		gust = { colors = { STAG_PETAL, STAG_ROOT }, cubes = 18, size = 0.5, radius = 0.8, height = 1 },
		shot = { colors = { STAG_ROOT, STAG_PETAL }, size = 0.9, impact = STAG_PETAL, arc = 1.2 },
	},
	-- Relève les bois : les lanternes s'illuminent, les fleurs lâchent une pluie de pétales.
	SylvaStag = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = SYLVA_LAMP, count = 16, speed = 7, size = 0.5 },
				flash = { color = SYLVA_LAMP, range = 9 },
				sound = "MonsterCast",
			},
			{
				at = 0.5,
				anchor = "head",
				spray = {
					colors = { SYLVA_PETAL, SYLVA_PETAL, SYLVA_LILAC },
					count = 16,
					size = 0.35,
					up = NumberRange.new(6, 11),
					out = NumberRange.new(3, 8),
					gravity = 12, -- les pétales retombent lentement
					duration = 1.1,
				},
			},
		},
		gust = { colors = { SYLVA_PETAL, SYLVA_LAMP }, cubes = 14, size = 0.4, radius = 0.8, height = 1 },
		shot = { colors = { SYLVA_PETAL, SYLVA_LAMP }, size = 0.7, impact = SYLVA_PETAL, arc = 1 },
	},
	-- Se fige, gueule éblouissante, puis corbeaux de paille et runes sombres qui s'envolent.
	Grimopaille = {
		react = {
			{
				at = 0.2,
				anchor = "head",
				burst = { color = GRIM_GLOW, count = 24, speed = 10, size = 0.8 },
				flash = { color = GRIM_GLOW, range = 14 },
				sound = "MonsterCast",
			},
			{
				at = 0.4,
				anchor = "head",
				spray = {
					colors = { GRIM_CROW, GRIM_CROW, GRIM_STRAW },
					count = 12,
					size = 0.55,
					up = NumberRange.new(4, 9),
					out = NumberRange.new(8, 14),
					gravity = -6, -- les corbeaux prennent de la hauteur
					duration = 1.2,
				},
				burst = { color = GRIM_RUNE, count = 26, speed = 9, size = 0.6 },
			},
		},
		gust = { colors = { GRIM_STRAW, GRIM_RUNE }, cubes = 16, size = 0.45, radius = 0.9, height = 1 },
		shot = { colors = { GRIM_RUNE, GRIM_CROW }, size = 0.9, impact = GRIM_RUNE, arc = 1.5 },
	},
	-- Désert mystérieux
	-- Rugit, son soleil éclate et lâche des plumes turquoise.
	DuneSphinx = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = SPHINX_SUN, count = 18, speed = 7, size = 0.5 },
				flash = { color = SPHINX_SUN, range = 10 },
				sound = "MonsterCast",
			},
			{
				at = 0.5,
				anchor = "root",
				spray = {
					colors = { SPHINX_GEM, SPHINX_GEM, SPHINX_SUN },
					count = 14,
					size = 0.35,
					up = NumberRange.new(6, 11),
					out = NumberRange.new(3, 8),
					gravity = 12,
					duration = 1.1,
				},
			},
		},
		gust = { colors = { SPHINX_GEM, SPHINX_SUN }, cubes = 14, size = 0.4, radius = 0.8, height = 1 },
		shot = { colors = { SPHINX_GEM, SPHINX_SUN }, size = 0.7, impact = SPHINX_GEM, arc = 1 },
	},
	-- Déploie sa coiffe runique, puis fouette l'air d'étincelles de cristal.
	MirageCobra = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = MIRAGE_RUNE, count = 18, speed = 7, size = 0.5 },
				flash = { color = MIRAGE_RUNE, range = 10 },
				sound = "MonsterCast",
			},
			{
				at = 0.7,
				anchor = "tail",
				spray = {
					colors = { MIRAGE_FLAME, MIRAGE_FLAME, MIRAGE_RUNE },
					count = 14,
					size = 0.35,
					up = NumberRange.new(5, 10),
					out = NumberRange.new(4, 9),
					gravity = 16,
					duration = 0.9,
				},
			},
		},
		gust = { colors = { MIRAGE_FLAME, MIRAGE_RUNE }, cubes = 14, size = 0.4, radius = 0.8, height = 1 },
		shot = { colors = { MIRAGE_FLAME, MIRAGE_RUNE }, size = 0.7, impact = MIRAGE_FLAME, arc = 1 },
	},
	-- Les hiéroglyphes s'allument, puis des piliers de lumière sortent du sable.
	SarcophagusCobra = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = TOMB_RUNE, count = 20, speed = 8, size = 0.6 },
				flash = { color = TOMB_RUNE, range = 11 },
				sound = "MonsterRoar",
			},
			{
				at = 0.6,
				anchor = "root",
				ground = true,
				shock = { color = TOMB_STONE, radius = 7, cubes = 14, size = 0.6 },
				roots = { color = TOMB_RUNE, count = 7, radius = 4, height = 4 },
				shake = { force = 0.45, radius = 24 },
				sound = "MonsterSlam",
			},
		},
		gust = { colors = { TOMB_STONE, TOMB_RUNE }, cubes = 16, size = 0.5, radius = 0.8, height = 1 },
		shot = { colors = { TOMB_RUNE, TOMB_STONE }, size = 0.8, impact = TOMB_RUNE, arc = 0.8 },
	},
	-- Abat le dard : la roche se fend, sable et braises jaillissent vers l'avant.
	SandstormScorpion = {
		react = {
			{
				at = 0.1,
				anchor = "root",
				burst = { color = SCORPION_SAND, count = 22, speed = 9, size = 0.7 },
				sound = "MonsterRoar",
			},
			{
				at = 0.7,
				anchor = "front",
				ground = true,
				burst = { color = SCORPION_LAVA, count = 24, speed = 10, size = 0.7 },
				flash = { color = SCORPION_LAVA, range = 12 },
				shock = { color = SCORPION_SAND, radius = 11, cubes = 18, size = 0.8 },
				spray = {
					colors = { SCORPION_LAVA, SCORPION_ROCK, SCORPION_SAND },
					count = 18,
					size = 0.5,
					up = NumberRange.new(7, 14),
					out = NumberRange.new(6, 13),
					forward = 0.5,
					gravity = 28,
					duration = 0.9,
				},
				shake = { force = 0.6, radius = 30 },
				sound = "MonsterSlam",
			},
		},
		gust = { colors = { SCORPION_SAND, SCORPION_LAVA }, cubes = 22, size = 0.6, radius = 0.8, height = 0.9 },
		shot = { colors = { SCORPION_LAVA, SCORPION_SAND }, size = 1, impact = SCORPION_LAVA, arc = 1 },
	},
	-- L'éclipse s'embrase, puis des ombres s'envolent en cercle.
	EclipseJackal = {
		react = {
			{
				at = 0.2,
				anchor = "head",
				burst = { color = JACKAL_SUN, count = 28, speed = 11, size = 0.8 },
				flash = { color = JACKAL_SUN, range = 15 },
				sound = "MonsterCast",
			},
			{
				at = 0.5,
				anchor = "root",
				ground = true,
				shock = { color = JACKAL_SUN, radius = 12, cubes = 20, size = 0.6 },
				spray = {
					colors = { JACKAL_SHADE, JACKAL_SHADE, JACKAL_SUN },
					count = 16,
					size = 0.5,
					up = NumberRange.new(5, 10),
					out = NumberRange.new(6, 12),
					gravity = -5,
					duration = 1.2,
				},
				shake = { force = 0.5, radius = 28 },
			},
		},
		gust = { colors = { JACKAL_SHADE, JACKAL_SUN }, cubes = 18, size = 0.5, radius = 0.8, height = 1 },
		shot = { colors = { JACKAL_SUN, JACKAL_SHADE }, size = 1, impact = JACKAL_SUN, arc = 1.4 },
	},
	-- Rugit, son pyramidion aveugle, puis il s'abat : onde de sable et blocs projetés.
	PyramidWyrm = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = PYRAMID_GOLD, count = 36, speed = 16, size = 1.1 },
				flash = { color = PYRAMID_GOLD, range = 14 },
				sound = "MonsterRoar",
			},
			{
				at = 0.85,
				anchor = "front",
				ground = true,
				burst = { color = PYRAMID_RUNE, count = 26, speed = 13, size = 0.9 },
				shock = { color = PYRAMID_SAND, radius = 20, cubes = 28, size = 1.4 },
				spray = {
					colors = { PYRAMID_SAND, PYRAMID_SAND, PYRAMID_RUNE },
					count = 16,
					size = 1,
					up = NumberRange.new(14, 24),
					out = NumberRange.new(5, 12),
					gravity = 38,
					duration = 0.9,
				},
				shake = { force = 0.9, radius = 50 },
				sound = "MonsterSlam",
			},
		},
		gust = { colors = { PYRAMID_SAND, PYRAMID_RUNE }, cubes = 26, size = 1.1, radius = 0.75, height = 1 },
		shot = { colors = { PYRAMID_GOLD, PYRAMID_RUNE }, size = 1.5, impact = PYRAMID_GOLD, arc = 1.8 },
	},
	-- Sa flamme s'embrase et crache des étincelles du vide.
	VoidLarva = {
		react = {
			{
				at = 0.3,
				anchor = "head",
				burst = { color = VOID_PINK, count = 16, speed = 7, size = 0.5 },
				flash = { color = VOID_PINK, range = 8 },
				spray = {
					colors = { VOID_PINK, VOID_VIOLET },
					count = 8,
					size = 0.3,
					up = NumberRange.new(4, 8),
					out = NumberRange.new(2, 5),
					forward = 0.4,
					gravity = 16,
					duration = 0.7,
				},
				sound = "MonsterCast",
			},
		},
		gust = { colors = { VOID_PINK, VOID_VIOLET }, cubes = 10, size = 0.3, radius = 0.8, height = 0.9 },
		shot = { colors = { VOID_PINK, VOID_VIOLET }, size = 0.5, impact = VOID_PINK, arc = 1.2 },
	},
	-- Se hérisse : une volée d'éclats prismatiques part de son dos.
	ShardChameleon = {
		react = {
			{
				at = 0.35,
				anchor = "root",
				burst = { color = SHARD_BLUE, count = 18, speed = 8, size = 0.5 },
				flash = { color = SHARD_PINK, range = 8 },
				spray = {
					colors = { SHARD_BLUE, SHARD_PINK, VOID_VIOLET },
					count = 12,
					size = 0.4,
					up = NumberRange.new(8, 13),
					out = NumberRange.new(4, 9),
					gravity = 28,
					duration = 0.8,
				},
				sound = "MonsterCast",
			},
		},
		gust = { colors = { SHARD_BLUE, SHARD_PINK }, cubes = 14, size = 0.35, radius = 0.8, height = 0.9 },
		shot = { colors = { SHARD_BLUE, SHARD_PINK }, size = 0.6, impact = SHARD_PINK, arc = 0.8 },
	},
	-- Lève ses deux poings, puis les abat : la dalle se fend.
	VoidSentinel = {
		react = {
			{
				at = 0.15,
				anchor = "root",
				burst = { color = VOID_PINK, count = 18, speed = 8, size = 0.6 },
				flash = { color = VOID_PINK, range = 11 },
			},
			{
				at = 0.65,
				anchor = "front",
				ground = true,
				burst = { color = VOID_PINK, count = 22, speed = 10, size = 0.7 },
				shock = { color = VOID_PINK, radius = 9, cubes = 16, size = 0.7 },
				spray = {
					colors = { VOID_DARK, VOID_DARK, VOID_PINK },
					count = 14,
					size = 0.6,
					up = NumberRange.new(8, 14),
					out = NumberRange.new(4, 9),
					forward = 0.3,
					gravity = 30,
					duration = 0.9,
				},
				shake = { force = 0.6, radius = 26 },
				sound = "MonsterSlam",
			},
		},
		gust = { colors = { VOID_DARK, VOID_PINK }, cubes = 16, size = 0.5, radius = 0.8, height = 0.9 },
		shot = { colors = { VOID_DARK, VOID_PINK }, size = 0.9, impact = VOID_PINK, arc = 1.5 },
	},
	-- Ses deux faux tranchent l'air : une faille s'ouvre devant elle.
	RiftMantis = {
		react = {
			{
				at = 0.2,
				anchor = "head",
				burst = { color = MANTIS_ROSE, count = 20, speed = 9, size = 0.6 },
				flash = { color = MANTIS_ROSE, range = 12 },
				sound = "MonsterCast",
			},
			{
				at = 0.6,
				anchor = "front",
				ground = true,
				burst = { color = MANTIS_ROSE, count = 22, speed = 14, size = 0.6 },
				shock = { color = VOID_VIOLET, radius = 9, cubes = 16, size = 0.6 },
				spray = {
					colors = { MANTIS_ROSE, VOID_VIOLET },
					count = 16,
					size = 0.45,
					up = NumberRange.new(4, 9),
					out = NumberRange.new(9, 16),
					forward = 0.8,
					gravity = 14,
					duration = 0.8,
				},
				shake = { force = 0.5, radius = 26 },
				sound = "MonsterSlam",
			},
		},
		gust = { colors = { MANTIS_ROSE, VOID_VIOLET }, cubes = 18, size = 0.45, radius = 0.8, height = 0.9 },
		shot = { colors = { MANTIS_ROSE, VOID_VIOLET }, size = 0.9, impact = MANTIS_ROSE, arc = 0.3 },
	},
	-- Le monolithe s'illumine, puis ses glyphes jaillissent du sol en cercle.
	CipherLeviathan = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = VOID_PINK, count = 30, speed = 12, size = 0.8 },
				flash = { color = VOID_PINK, range = 15 },
				sound = "MonsterRoar",
			},
			{
				at = 0.6,
				anchor = "root",
				ground = true,
				shock = { color = CIPHER_PALE, radius = 13, cubes = 20, size = 0.8 },
				spray = {
					colors = { VOID_PINK, CIPHER_PALE },
					count = 16,
					size = 0.5,
					up = NumberRange.new(6, 12),
					out = NumberRange.new(5, 11),
					gravity = -3,
					duration = 1.2,
				},
				roots = { color = VOID_PINK, count = 10, radius = 8, height = 4 },
				shake = { force = 0.6, radius = 30 },
				sound = "MonsterCast",
			},
		},
		gust = { colors = { VOID_PINK, CIPHER_PALE }, cubes = 20, size = 0.5, radius = 0.8, height = 1 },
		shot = { colors = { VOID_PINK, CIPHER_PALE }, size = 1.1, impact = VOID_PINK, arc = 1.6 },
	},
	-- Sa supernova éclate, puis ses quatre mains écrasent le sol.
	VoidSovereign = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = VOID_PINK, count = 38, speed = 15, size = 1 },
				flash = { color = VOID_PINK, range = 20 },
				sound = "MonsterRoar",
			},
			{
				at = 0.7,
				anchor = "root",
				ground = true,
				burst = { color = VOID_VIOLET, count = 26, speed = 13, size = 0.9 },
				shock = { color = VOID_PINK, radius = 16, cubes = 26, size = 0.9 },
				spray = {
					colors = { VOID_DARK, VOID_VIOLET, VOID_PINK },
					count = 20,
					size = 0.6,
					up = NumberRange.new(8, 16),
					out = NumberRange.new(7, 14),
					gravity = -4,
					duration = 1.2,
				},
				shake = { force = 0.8, radius = 36 },
				sound = "MonsterSlam",
			},
		},
		gust = { colors = { VOID_DARK, VOID_VIOLET, VOID_PINK }, cubes = 24, size = 0.55, radius = 0.8, height = 1 },
		shot = { colors = { VOID_PINK, VOID_VIOLET }, size = 1.3, impact = VOID_PINK, arc = 1.4 },
	},
	-- Le sablier éblouit, puis trois « secondes » tombent : ondes de plus en plus larges, engrenages d'or et éclats du vide.
	ParadoxWyrm = {
		react = {
			{
				at = 0.12,
				anchor = "head",
				burst = { color = VOID_PINK, count = 46, speed = 19, size = 1.2 },
				flash = { color = VOID_PINK, range = 30 },
				sound = "MonsterRoar",
			},
			{
				at = 0.42,
				anchor = "root",
				ground = true,
				shock = { color = CLOCK_GOLD, radius = 14, cubes = 22, size = 1.25 },
				shake = { force = 0.4, radius = 45 },
				sound = "MonsterCast",
			},
			{
				at = 0.66,
				anchor = "root",
				ground = true,
				shock = { color = VOID_VIOLET, radius = 22, cubes = 28, size = 1.35 },
				shake = { force = 0.6, radius = 50 },
			},
			{
				at = 0.9,
				anchor = "root",
				ground = true,
				burst = { color = VOID_PINK, count = 30, speed = 17, size = 1.1 },
				shock = { color = VOID_PINK, radius = 32, cubes = 34, size = 1.6 },
				spray = {
					colors = { CLOCK_GOLD, VOID_DARK, VOID_VIOLET, VOID_PINK },
					count = 28,
					size = 0.95,
					up = NumberRange.new(8, 17),
					out = NumberRange.new(9, 19),
					gravity = -3,
					duration = 1.3,
				},
				shake = { force = 1.1, radius = 60 },
				sound = "MonsterSlam",
			},
		},
		gust = {
			colors = { CLOCK_GOLD, VOID_DARK, VOID_VIOLET, VOID_PINK },
			cubes = 30,
			size = 0.75,
			radius = 0.85,
			height = 1,
		},
		shot = { colors = { VOID_PINK, CLOCK_GOLD }, size = 1.7, impact = VOID_PINK, arc = 1.4 },
	},
	-- Ses pinces claquent, puis il martèle le sol : des éclats de basalte jaillissent.
	BasaltCrab = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("ff7a2a"), count = 16, speed = 8, size = 0.5 },
				flash = { color = Color3.fromHex("ff7a2a"), range = 8 },
				sound = "MonsterSlam",
			},
			{
				at = 0.55,
				anchor = "root",
				ground = true,
				shock = { color = Color3.fromHex("8a7a80"), radius = 9, cubes = 16, size = 0.55 },
				spray = {
					colors = { Color3.fromHex("ff7a2a"), Color3.fromHex("8a7a80"), Color3.fromHex("4c4650") },
					count = 12,
					size = 0.41,
					up = NumberRange.new(6, 14),
					out = NumberRange.new(5, 11),
					gravity = 18,
					duration = 1.1,
				},
				shake = { force = 0.45, radius = 28 },
				sound = "MonsterSlam",
			},
		},
		gust = {
			colors = { Color3.fromHex("ff7a2a"), Color3.fromHex("8a7a80"), Color3.fromHex("4c4650") },
			cubes = 16,
			size = 0.33,
			radius = 0.8,
			height = 0.95,
		},
		shot = {
			colors = { Color3.fromHex("ff7a2a"), Color3.fromHex("8a7a80") },
			size = 0.9,
			impact = Color3.fromHex("ff7a2a"),
			arc = 1.4,
		},
	},
	-- Aboiement de soufre, puis gerbe de braises vers l'avant.
	BrimstoneHound = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("ffb03a"), count = 20, speed = 10, size = 0.6 },
				flash = { color = Color3.fromHex("ffb03a"), range = 10 },
				sound = "MonsterRoar",
			},
			{
				at = 0.5,
				anchor = "front",
				ground = true,
				shock = { color = Color3.fromHex("ff6a2a"), radius = 8, cubes = 14, size = 0.5 },
				spray = {
					colors = { Color3.fromHex("ffb03a"), Color3.fromHex("ff6a2a"), Color3.fromHex("3a2e30") },
					count = 11,
					size = 0.38,
					up = NumberRange.new(6, 14),
					out = NumberRange.new(5, 11),
					forward = 0.8,
					gravity = 14,
					duration = 1.1,
				},
				shake = { force = 0.35, radius = 26 },
				sound = "MonsterSlam",
			},
		},
		gust = {
			colors = { Color3.fromHex("ffb03a"), Color3.fromHex("ff6a2a"), Color3.fromHex("3a2e30") },
			cubes = 16,
			size = 0.3,
			radius = 0.8,
			height = 0.95,
		},
		shot = {
			colors = { Color3.fromHex("ffb03a"), Color3.fromHex("ff6a2a") },
			size = 0.9,
			impact = Color3.fromHex("ffb03a"),
			arc = 1.4,
		},
	},
	-- Il hurle, puis son bond fend le sol en laves.
	MagmaHound = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("ff5a1e"), count = 26, speed = 12, size = 0.7 },
				flash = { color = Color3.fromHex("ff5a1e"), range = 13 },
				sound = "MonsterRoar",
			},
			{
				at = 0.6,
				anchor = "front",
				ground = true,
				shock = { color = Color3.fromHex("ffa03a"), radius = 11, cubes = 18, size = 0.6 },
				spray = {
					colors = { Color3.fromHex("ff5a1e"), Color3.fromHex("ffa03a"), Color3.fromHex("33282c") },
					count = 14,
					size = 0.45,
					up = NumberRange.new(6, 14),
					out = NumberRange.new(5, 11),
					forward = 0.5,
					gravity = 18,
					duration = 1.1,
				},
				shake = { force = 0.55, radius = 32 },
				sound = "MonsterSlam",
			},
		},
		gust = {
			colors = { Color3.fromHex("ff5a1e"), Color3.fromHex("ffa03a"), Color3.fromHex("33282c") },
			cubes = 18,
			size = 0.36,
			radius = 0.8,
			height = 0.95,
		},
		shot = {
			colors = { Color3.fromHex("ff5a1e"), Color3.fromHex("ffa03a") },
			size = 1,
			impact = Color3.fromHex("ff5a1e"),
			arc = 1.4,
		},
	},
	-- Ses trois gueules s'embrasent, puis une pluie de météorites s'abat.
	MeteorHydra = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("ff7a2a"), count = 36, speed = 15, size = 1 },
				flash = { color = Color3.fromHex("ff7a2a"), range = 18 },
				sound = "MonsterRoar",
			},
			{
				at = 0.7,
				anchor = "root",
				ground = true,
				shock = { color = Color3.fromHex("8a5cff"), radius = 15, cubes = 24, size = 0.8 },
				spray = {
					colors = { Color3.fromHex("ff7a2a"), Color3.fromHex("8a5cff"), Color3.fromHex("3a3038") },
					count = 19,
					size = 0.6,
					up = NumberRange.new(6, 14),
					out = NumberRange.new(8, 17),
					gravity = 20,
					duration = 1.1,
				},
				shake = { force = 0.75, radius = 40 },
				sound = "MonsterSlam",
			},
		},
		gust = {
			colors = { Color3.fromHex("ff7a2a"), Color3.fromHex("8a5cff"), Color3.fromHex("3a3038") },
			cubes = 24,
			size = 0.48,
			radius = 0.8,
			height = 0.95,
		},
		shot = {
			colors = { Color3.fromHex("ff7a2a"), Color3.fromHex("8a5cff") },
			size = 1.3,
			impact = Color3.fromHex("ff7a2a"),
			arc = 1.4,
		},
	},
	-- Ses deux volcans crachent, puis il écrase le sol et la lave jaillit de son cratère.
	CraterGolem = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("ff8a22"), count = 34, speed = 15, size = 0.9 },
				flash = { color = Color3.fromHex("ff8a22"), range = 20 },
				sound = "MonsterRoar",
			},
			{
				at = 0.6,
				anchor = "front",
				ground = true,
				shock = { color = Color3.fromHex("f0481a"), radius = 15, cubes = 22, size = 0.8 },
				spray = {
					colors = { Color3.fromHex("ffd23c"), Color3.fromHex("f0481a"), Color3.fromHex("2f2a30") },
					count = 20,
					size = 0.7,
					up = NumberRange.new(12, 22),
					out = NumberRange.new(5, 12),
					forward = 0.2,
					gravity = 34,
					duration = 1.2,
				},
				shake = { force = 0.8, radius = 40 },
				sound = "MonsterSlam",
			},
		},
		gust = {
			colors = { Color3.fromHex("ff8a22"), Color3.fromHex("f0481a"), Color3.fromHex("2f2a30") },
			cubes = 22,
			size = 0.45,
			radius = 0.75,
			height = 0.95,
		},
		shot = {
			colors = { Color3.fromHex("2f2a30"), Color3.fromHex("ff8a22") },
			size = 1.4,
			impact = Color3.fromHex("ff8a22"),
			arc = 5,
		},
	},
	-- Son bâton appelle le givre et le feu, puis les runes de son cercle explosent.
	FrostfireLich = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("5ac8ff"), count = 44, speed = 18, size = 1.2 },
				flash = { color = Color3.fromHex("5ac8ff"), range = 26 },
				sound = "MonsterRoar",
			},
			{
				at = 0.75,
				anchor = "root",
				ground = true,
				shock = { color = Color3.fromHex("ff5a3a"), radius = 24, cubes = 30, size = 1.2 },
				spray = {
					colors = { Color3.fromHex("5ac8ff"), Color3.fromHex("ff5a3a"), Color3.fromHex("c8d4e8") },
					count = 24,
					size = 0.9,
					up = NumberRange.new(4, 9),
					out = NumberRange.new(8, 17),
					gravity = -3,
					duration = 1.1,
				},
				shake = { force = 0.9, radius = 58 },
				sound = "MonsterCast",
			},
		},
		gust = {
			colors = { Color3.fromHex("5ac8ff"), Color3.fromHex("ff5a3a"), Color3.fromHex("c8d4e8") },
			cubes = 28,
			size = 0.72,
			radius = 0.8,
			height = 0.95,
		},
		shot = {
			colors = { Color3.fromHex("5ac8ff"), Color3.fromHex("ff5a3a") },
			size = 1.6,
			impact = Color3.fromHex("5ac8ff"),
			arc = 1.4,
		},
	},
	-- Ses ailes lancent des éclairs d'or, puis son sabot tonne.
	TempestPegasus = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("ffd84a"), count = 26, speed = 13, size = 0.7 },
				flash = { color = Color3.fromHex("ffd84a"), range = 14 },
				sound = "MonsterCast",
			},
			{
				at = 0.55,
				anchor = "legFL",
				ground = true,
				shock = { color = Color3.fromHex("7c8cb0"), radius = 11, cubes = 18, size = 0.55 },
				spray = {
					colors = { Color3.fromHex("ffd84a"), Color3.fromHex("7c8cb0"), Color3.fromHex("ffffff") },
					count = 14,
					size = 0.41,
					up = NumberRange.new(6, 14),
					out = NumberRange.new(5, 11),
					gravity = 14,
					duration = 1.1,
				},
				shake = { force = 0.5, radius = 32 },
				sound = "MonsterSlam",
			},
		},
		gust = {
			colors = { Color3.fromHex("ffd84a"), Color3.fromHex("7c8cb0"), Color3.fromHex("ffffff") },
			cubes = 18,
			size = 0.33,
			radius = 0.8,
			height = 0.95,
		},
		shot = {
			colors = { Color3.fromHex("ffd84a"), Color3.fromHex("7c8cb0") },
			size = 1,
			impact = Color3.fromHex("ffd84a"),
			arc = 1.4,
		},
	},
	-- Rugissement solaire, puis sa patte fait voler des éclats de marbre.
	MarbleLion = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("f0c45a"), count = 32, speed = 14, size = 0.9 },
				flash = { color = Color3.fromHex("f0c45a"), range = 16 },
				sound = "MonsterRoar",
			},
			{
				at = 0.55,
				anchor = "legFL",
				ground = true,
				shock = { color = Color3.fromHex("efe8dc"), radius = 13, cubes = 20, size = 0.65 },
				spray = {
					colors = { Color3.fromHex("f0c45a"), Color3.fromHex("efe8dc"), Color3.fromHex("ffffff") },
					count = 16,
					size = 0.49,
					up = NumberRange.new(6, 14),
					out = NumberRange.new(8, 17),
					gravity = 18,
					duration = 1.1,
				},
				shake = { force = 0.65, radius = 36 },
				sound = "MonsterSlam",
			},
		},
		gust = {
			colors = { Color3.fromHex("f0c45a"), Color3.fromHex("efe8dc"), Color3.fromHex("ffffff") },
			cubes = 20,
			size = 0.39,
			radius = 0.8,
			height = 0.95,
		},
		shot = {
			colors = { Color3.fromHex("f0c45a"), Color3.fromHex("efe8dc") },
			size = 1.1,
			impact = Color3.fromHex("f0c45a"),
			arc = 1.4,
		},
	},
	-- Son halo s'illumine, puis des étoiles s'élèvent en cercle.
	ConstellationSeraph = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("ffe8a0"), count = 38, speed = 15, size = 0.9 },
				flash = { color = Color3.fromHex("ffe8a0"), range = 20 },
				sound = "MonsterCast",
			},
			{
				at = 0.7,
				anchor = "root",
				ground = true,
				shock = { color = Color3.fromHex("4a5cc0"), radius = 15, cubes = 24, size = 0.65 },
				spray = {
					colors = { Color3.fromHex("ffe8a0"), Color3.fromHex("4a5cc0"), Color3.fromHex("ffffff") },
					count = 19,
					size = 0.49,
					up = NumberRange.new(4, 9),
					out = NumberRange.new(8, 17),
					gravity = -4,
					duration = 1.1,
				},
				shake = { force = 0.55, radius = 40 },
				sound = "MonsterCast",
			},
		},
		gust = {
			colors = { Color3.fromHex("ffe8a0"), Color3.fromHex("4a5cc0"), Color3.fromHex("ffffff") },
			cubes = 24,
			size = 0.39,
			radius = 0.8,
			height = 0.95,
		},
		shot = {
			colors = { Color3.fromHex("ffe8a0"), Color3.fromHex("4a5cc0") },
			size = 1.2,
			impact = Color3.fromHex("ffe8a0"),
			arc = 1.4,
		},
	},
	-- Sa galaxie rayonne, puis une onde d'étoiles balaie le sol.
	GalaxyDragon = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("a070ff"), count = 44, speed = 18, size = 1.2 },
				flash = { color = Color3.fromHex("a070ff"), range = 26 },
				sound = "MonsterRoar",
			},
			{
				at = 0.8,
				anchor = "root",
				ground = true,
				shock = { color = Color3.fromHex("5ad0ff"), radius = 24, cubes = 30, size = 1.2 },
				spray = {
					colors = { Color3.fromHex("a070ff"), Color3.fromHex("5ad0ff"), Color3.fromHex("ffd8f8") },
					count = 24,
					size = 0.9,
					up = NumberRange.new(4, 9),
					out = NumberRange.new(8, 17),
					gravity = -2,
					duration = 1.1,
				},
				shake = { force = 1, radius = 58 },
				sound = "MonsterSlam",
			},
		},
		gust = {
			colors = { Color3.fromHex("a070ff"), Color3.fromHex("5ad0ff"), Color3.fromHex("ffd8f8") },
			cubes = 28,
			size = 0.72,
			radius = 0.8,
			height = 0.95,
		},
		shot = {
			colors = { Color3.fromHex("a070ff"), Color3.fromHex("5ad0ff") },
			size = 1.6,
			impact = Color3.fromHex("a070ff"),
			arc = 1.4,
		},
	},
	-- Se dresse puis retombe sur le ventre : gerbe de neige.
	SnowSeal = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("8ad8f4"), count = 17, speed = 9, size = 0.55 },
				flash = { color = Color3.fromHex("8ad8f4"), range = 9 },
				sound = "MonsterCast",
			},
			{
				at = 0.6,
				anchor = "root",
				ground = true,
				shock = { color = Color3.fromHex("ffffff"), radius = 7, cubes = 12, size = 0.45 },
				spray = {
					colors = { Color3.fromHex("ffffff"), Color3.fromHex("d8eef8") },
					count = 11,
					size = 0.39,
					up = NumberRange.new(7, 14),
					out = NumberRange.new(4, 9),
					gravity = 30,
					duration = 0.9,
				},
				shake = { force = 0.25, radius = 18 },
				sound = "MonsterSlam",
			},
		},
		gust = {
			colors = { Color3.fromHex("ffffff"), Color3.fromHex("d8eef8") },
			cubes = 13,
			size = 0.36,
			radius = 0.8,
			height = 0.9,
		},
		shot = {
			colors = { Color3.fromHex("ffffff"), Color3.fromHex("d8eef8") },
			size = 0.65,
			impact = Color3.fromHex("8ad8f4"),
			arc = 1.4,
		},
	},
	-- Se hérisse : une volée d'écailles de givre part de son dos.
	FrostPangolin = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("7fdcff"), count = 18, speed = 9, size = 0.57 },
				flash = { color = Color3.fromHex("7fdcff"), range = 9 },
				sound = "MonsterCast",
			},
			{
				at = 0.6,
				anchor = "tail",
				ground = true,
				shock = { color = Color3.fromHex("a8dcf0"), radius = 8, cubes = 13, size = 0.47 },
				spray = {
					colors = { Color3.fromHex("a8dcf0"), Color3.fromHex("e8f6ff") },
					count = 12,
					size = 0.40,
					up = NumberRange.new(8, 14),
					out = NumberRange.new(4, 9),
					gravity = 30,
					duration = 0.9,
				},
				shake = { force = 0.30, radius = 19 },
				sound = "MonsterSlam",
			},
		},
		gust = {
			colors = { Color3.fromHex("a8dcf0"), Color3.fromHex("e8f6ff") },
			cubes = 13,
			size = 0.38,
			radius = 0.8,
			height = 0.9,
		},
		shot = {
			colors = { Color3.fromHex("a8dcf0"), Color3.fromHex("e8f6ff") },
			size = 0.68,
			impact = Color3.fromHex("7fdcff"),
			arc = 1.4,
		},
	},
	-- Tête baissée, coup de cornes qui fend la glace.
	GlacierRam = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("5fe0ff"), count = 20, speed = 10, size = 0.61 },
				flash = { color = Color3.fromHex("5fe0ff"), range = 10 },
				sound = "MonsterCast",
			},
			{
				at = 0.6,
				anchor = "front",
				ground = true,
				shock = { color = Color3.fromHex("8fd8ee"), radius = 9, cubes = 14, size = 0.51 },
				spray = {
					colors = { Color3.fromHex("8fd8ee"), Color3.fromHex("f0f2f6") },
					count = 13,
					size = 0.44,
					up = NumberRange.new(8, 15),
					out = NumberRange.new(5, 10),
					gravity = 30,
					duration = 0.9,
				},
				shake = { force = 0.40, radius = 22 },
				sound = "MonsterSlam",
			},
		},
		gust = {
			colors = { Color3.fromHex("8fd8ee"), Color3.fromHex("f0f2f6") },
			cubes = 14,
			size = 0.40,
			radius = 0.8,
			height = 0.9,
		},
		shot = {
			colors = { Color3.fromHex("8fd8ee"), Color3.fromHex("f0f2f6") },
			size = 0.74,
			impact = Color3.fromHex("5fe0ff"),
			arc = 1.4,
		},
	},
	-- Frappe le sol de ses deux poings gelés.
	FrostYeti = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("4fe8e0"), count = 24, speed = 12, size = 0.69 },
				flash = { color = Color3.fromHex("4fe8e0"), range = 11 },
				sound = "MonsterRoar",
			},
			{
				at = 0.6,
				anchor = "front",
				ground = true,
				shock = { color = Color3.fromHex("7fd8e6"), radius = 11, cubes = 16, size = 0.59 },
				spray = {
					colors = { Color3.fromHex("7fd8e6"), Color3.fromHex("eef2fa"), Color3.fromHex("5a90c8") },
					count = 16,
					size = 0.51,
					up = NumberRange.new(10, 18),
					out = NumberRange.new(6, 12),
					gravity = 30,
					duration = 0.9,
				},
				shake = { force = 0.60, radius = 27 },
				sound = "MonsterSlam",
			},
		},
		gust = {
			colors = { Color3.fromHex("7fd8e6"), Color3.fromHex("eef2fa"), Color3.fromHex("5a90c8") },
			cubes = 17,
			size = 0.45,
			radius = 0.8,
			height = 0.9,
		},
		shot = {
			colors = { Color3.fromHex("7fd8e6"), Color3.fromHex("eef2fa"), Color3.fromHex("5a90c8") },
			size = 0.86,
			impact = Color3.fromHex("4fe8e0"),
			arc = 1.4,
		},
	},
	-- Rugit, puis fait jaillir des stalagmites en retombant.
	StalagmiteBear = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("3fd0ff"), count = 28, speed = 14, size = 0.77 },
				flash = { color = Color3.fromHex("3fd0ff"), range = 12 },
				sound = "MonsterRoar",
			},
			{
				at = 0.6,
				anchor = "front",
				ground = true,
				shock = { color = Color3.fromHex("6cc4e4"), radius = 13, cubes = 18, size = 0.67 },
				spray = {
					colors = { Color3.fromHex("6cc4e4"), Color3.fromHex("b8ecf4"), Color3.fromHex("e8eef5") },
					count = 19,
					size = 0.58,
					up = NumberRange.new(11, 20),
					out = NumberRange.new(7, 14),
					gravity = 30,
					duration = 0.9,
				},
				shake = { force = 0.80, radius = 32 },
				sound = "MonsterSlam",
			},
		},
		gust = {
			colors = { Color3.fromHex("6cc4e4"), Color3.fromHex("b8ecf4"), Color3.fromHex("e8eef5") },
			cubes = 19,
			size = 0.50,
			radius = 0.8,
			height = 0.9,
		},
		shot = {
			colors = { Color3.fromHex("6cc4e4"), Color3.fromHex("b8ecf4"), Color3.fromHex("e8eef5") },
			size = 0.98,
			impact = Color3.fromHex("3fd0ff"),
			arc = 1.4,
		},
	},
	-- Piaille : une bouffée de petits nuages.
	NimbusChirp = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("ffffff"), count = 15, speed = 8, size = 0.51 },
				flash = { color = Color3.fromHex("ffffff"), range = 8 },
				sound = "MonsterCast",
			},
			{
				at = 0.5,
				anchor = "root",
				ground = true,
				shock = { color = Color3.fromHex("ffffff"), radius = 6, cubes = 11, size = 0.41 },
				spray = {
					colors = { Color3.fromHex("ffffff"), Color3.fromHex("cfe4f6") },
					count = 10,
					size = 0.35,
					up = NumberRange.new(7, 12),
					out = NumberRange.new(3, 8),
					gravity = 30,
					duration = 0.9,
				},
				shake = { force = 0.15, radius = 15 },
				sound = "MonsterSlam",
			},
		},
		gust = {
			colors = { Color3.fromHex("ffffff"), Color3.fromHex("cfe4f6") },
			cubes = 11,
			size = 0.34,
			radius = 0.8,
			height = 0.9,
		},
		shot = {
			colors = { Color3.fromHex("ffffff"), Color3.fromHex("cfe4f6") },
			size = 0.59,
			impact = Color3.fromHex("ffffff"),
			arc = 1.4,
		},
	},
	-- Bat des ailes : rafale et plumes dorées.
	GaleGryph = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("f6fbff"), count = 19, speed = 10, size = 0.59 },
				flash = { color = Color3.fromHex("f6fbff"), range = 10 },
				sound = "MonsterCast",
			},
			{
				at = 0.6,
				anchor = "front",
				ground = true,
				shock = { color = Color3.fromHex("e9c572"), radius = 8, cubes = 13, size = 0.49 },
				spray = {
					colors = { Color3.fromHex("e9c572"), Color3.fromHex("6cc0de"), Color3.fromHex("fdfcfb") },
					count = 12,
					size = 0.42,
					up = NumberRange.new(8, 15),
					out = NumberRange.new(4, 10),
					gravity = 30,
					duration = 0.9,
				},
				shake = { force = 0.35, radius = 21 },
				sound = "MonsterSlam",
			},
		},
		gust = {
			colors = { Color3.fromHex("e9c572"), Color3.fromHex("6cc0de"), Color3.fromHex("fdfcfb") },
			cubes = 14,
			size = 0.39,
			radius = 0.8,
			height = 0.9,
		},
		shot = {
			colors = { Color3.fromHex("e9c572"), Color3.fromHex("6cc0de"), Color3.fromHex("fdfcfb") },
			size = 0.71,
			impact = Color3.fromHex("f6fbff"),
			arc = 1.4,
		},
	},
	-- Sa lanterne s'embrase et sème des étoiles.
	AetherOwl = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("ffe9a0"), count = 18, speed = 9, size = 0.57 },
				flash = { color = Color3.fromHex("ffe9a0"), range = 9 },
				sound = "MonsterCast",
			},
			{
				at = 0.5,
				anchor = "front",
				ground = true,
				shock = { color = Color3.fromHex("bdf6ff"), radius = 8, cubes = 13, size = 0.47 },
				spray = {
					colors = { Color3.fromHex("bdf6ff"), Color3.fromHex("ffd766") },
					count = 12,
					size = 0.40,
					up = NumberRange.new(8, 14),
					out = NumberRange.new(4, 9),
					gravity = 30,
					duration = 0.9,
				},
				shake = { force = 0.30, radius = 19 },
				sound = "MonsterSlam",
			},
		},
		gust = {
			colors = { Color3.fromHex("bdf6ff"), Color3.fromHex("ffd766") },
			cubes = 13,
			size = 0.38,
			radius = 0.8,
			height = 0.9,
		},
		shot = {
			colors = { Color3.fromHex("bdf6ff"), Color3.fromHex("ffd766") },
			size = 0.68,
			impact = Color3.fromHex("ffe9a0"),
			arc = 1.4,
		},
	},
	-- Souffle turquoise, puis coup de queue qui disperse les nuages.
	SkyWyrm = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("2ff0ff"), count = 24, speed = 12, size = 0.69 },
				flash = { color = Color3.fromHex("2ff0ff"), range = 11 },
				sound = "MonsterRoar",
			},
			{
				at = 0.7,
				anchor = "tail",
				ground = true,
				shock = { color = Color3.fromHex("ffffff"), radius = 11, cubes = 16, size = 0.59 },
				spray = {
					colors = { Color3.fromHex("ffffff"), Color3.fromHex("83d8da"), Color3.fromHex("f6d07c") },
					count = 16,
					size = 0.51,
					up = NumberRange.new(10, 18),
					out = NumberRange.new(6, 12),
					gravity = 30,
					duration = 0.9,
				},
				shake = { force = 0.60, radius = 27 },
				sound = "MonsterSlam",
			},
		},
		gust = {
			colors = { Color3.fromHex("ffffff"), Color3.fromHex("83d8da"), Color3.fromHex("f6d07c") },
			cubes = 17,
			size = 0.45,
			radius = 0.8,
			height = 0.9,
		},
		shot = {
			colors = { Color3.fromHex("ffffff"), Color3.fromHex("83d8da"), Color3.fromHex("f6d07c") },
			size = 0.86,
			impact = Color3.fromHex("2ff0ff"),
			arc = 1.4,
		},
	},
	-- L'étoile de son front résonne : anneau d'écho.
	EchoJelly = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("8dfbe2"), count = 16, speed = 8, size = 0.53 },
				flash = { color = Color3.fromHex("8dfbe2"), range = 9 },
				sound = "MonsterCast",
			},
			{
				at = 0.5,
				anchor = "root",
				ground = true,
				shock = { color = Color3.fromHex("8dfbe2"), radius = 7, cubes = 12, size = 0.43 },
				spray = {
					colors = { Color3.fromHex("8dfbe2"), Color3.fromHex("a491d6") },
					count = 10,
					size = 0.37,
					up = NumberRange.new(7, 13),
					out = NumberRange.new(4, 8),
					gravity = 30,
					duration = 0.9,
				},
				shake = { force = 0.20, radius = 17 },
				sound = "MonsterSlam",
			},
		},
		gust = {
			colors = { Color3.fromHex("8dfbe2"), Color3.fromHex("a491d6") },
			cubes = 12,
			size = 0.35,
			radius = 0.8,
			height = 0.9,
		},
		shot = {
			colors = { Color3.fromHex("8dfbe2"), Color3.fromHex("a491d6") },
			size = 0.62,
			impact = Color3.fromHex("8dfbe2"),
			arc = 1.4,
		},
	},
	-- Coup de queue qui ride l'espace.
	WarpAxolotl = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("ff9cf0"), count = 18, speed = 9, size = 0.57 },
				flash = { color = Color3.fromHex("ff9cf0"), range = 9 },
				sound = "MonsterCast",
			},
			{
				at = 0.6,
				anchor = "tail",
				ground = true,
				shock = { color = Color3.fromHex("a5f4ff"), radius = 8, cubes = 13, size = 0.47 },
				spray = {
					colors = { Color3.fromHex("a5f4ff"), Color3.fromHex("e07be0") },
					count = 12,
					size = 0.40,
					up = NumberRange.new(8, 14),
					out = NumberRange.new(4, 9),
					gravity = 30,
					duration = 0.9,
				},
				shake = { force = 0.30, radius = 19 },
				sound = "MonsterSlam",
			},
		},
		gust = {
			colors = { Color3.fromHex("a5f4ff"), Color3.fromHex("e07be0") },
			cubes = 13,
			size = 0.38,
			radius = 0.8,
			height = 0.9,
		},
		shot = {
			colors = { Color3.fromHex("a5f4ff"), Color3.fromHex("e07be0") },
			size = 0.68,
			impact = Color3.fromHex("ff9cf0"),
			arc = 1.4,
		},
	},
	-- Abat ses sabots : le sable d'or jaillit du sol.
	HourglassStag = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("ffd98a"), count = 23, speed = 11, size = 0.67 },
				flash = { color = Color3.fromHex("ffd98a"), range = 11 },
				sound = "MonsterCast",
			},
			{
				at = 0.55,
				anchor = "front",
				ground = true,
				shock = { color = Color3.fromHex("ffd98a"), radius = 11, cubes = 15, size = 0.57 },
				spray = {
					colors = { Color3.fromHex("ffd98a"), Color3.fromHex("fff2cf"), Color3.fromHex("6b4fa0") },
					count = 15,
					size = 0.49,
					up = NumberRange.new(9, 17),
					out = NumberRange.new(5, 11),
					gravity = 30,
					duration = 0.9,
				},
				shake = { force = 0.55, radius = 26 },
				sound = "MonsterSlam",
			},
		},
		gust = {
			colors = { Color3.fromHex("ffd98a"), Color3.fromHex("fff2cf"), Color3.fromHex("6b4fa0") },
			cubes = 16,
			size = 0.44,
			radius = 0.8,
			height = 0.9,
		},
		shot = {
			colors = { Color3.fromHex("ffd98a"), Color3.fromHex("fff2cf"), Color3.fromHex("6b4fa0") },
			size = 0.83,
			impact = Color3.fromHex("ffd98a"),
			arc = 1.4,
		},
	},
	-- Il gonfle son plumage, puis tape des pattes : petite bourrasque de flocons.
	SnowballPenguin = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("dff6ff"), count = 18, speed = 9, size = 0.5 },
				sound = "MonsterCast",
			},
			{
				at = 0.5,
				anchor = "root",
				ground = true,
				shock = { color = Color3.fromHex("b3dff0"), radius = 6, cubes = 12, size = 0.4 },
				spray = {
					colors = { Color3.fromHex("ffffff"), Color3.fromHex("d6ecf8"), Color3.fromHex("3b7fdc") },
					count = 12,
					size = 0.35,
					up = NumberRange.new(6, 12),
					out = NumberRange.new(4, 9),
					gravity = 16,
					duration = 1,
				},
			},
		},
		gust = {
			colors = { Color3.fromHex("ffffff"), Color3.fromHex("b3dff0") },
			cubes = 14,
			size = 0.3,
			radius = 0.8,
			height = 0.8,
		},
		shot = {
			colors = { Color3.fromHex("ffffff"), Color3.fromHex("6aa6ec") },
			size = 0.7,
			impact = Color3.fromHex("b3dff0"),
			arc = 2.4,
		},
	},
	-- Ses cristaux s'illuminent, puis un coup de queue sème des éclats de glace.
	FrostFox = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("4fd8ff"), count = 24, speed = 12, size = 0.6 },
				flash = { color = Color3.fromHex("4fd8ff"), range = 12 },
				sound = "MonsterCast",
			},
			{
				at = 0.6,
				anchor = "tail",
				ground = true,
				shock = { color = Color3.fromHex("8ad2f0"), radius = 9, cubes = 16, size = 0.5 },
				spray = {
					colors = { Color3.fromHex("8ad2f0"), Color3.fromHex("e2f8ff"), Color3.fromHex("56aedd") },
					count = 18,
					size = 0.45,
					up = NumberRange.new(9, 17),
					out = NumberRange.new(6, 13),
					gravity = 30,
					duration = 1,
				},
				shake = { force = 0.35, radius = 22 },
				sound = "MonsterSlam",
			},
		},
		gust = {
			colors = { Color3.fromHex("8ad2f0"), Color3.fromHex("e2f8ff") },
			cubes = 18,
			size = 0.35,
			radius = 0.8,
			height = 0.9,
		},
		shot = {
			colors = { Color3.fromHex("7fdcff"), Color3.fromHex("e2f8ff") },
			size = 0.8,
			impact = Color3.fromHex("4fd8ff"),
			arc = 1.2,
		},
	},
	-- Barrissement, puis il écrase le sol : avalanche de neige et de roche.
	GlacierMammoth = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("35e6ee"), count = 34, speed = 15, size = 1 },
				flash = { color = Color3.fromHex("35e6ee"), range = 18 },
				sound = "MonsterRoar",
			},
			{
				at = 0.6,
				anchor = "legFL",
				ground = true,
				shock = { color = Color3.fromHex("e8eef5"), radius = 17, cubes = 24, size = 0.9 },
				spray = {
					colors = { Color3.fromHex("ffffff"), Color3.fromHex("c6d6e4"), Color3.fromHex("5b6f82") },
					count = 22,
					size = 0.75,
					up = NumberRange.new(10, 20),
					out = NumberRange.new(7, 16),
					gravity = 36,
					duration = 1.2,
				},
				shake = { force = 0.9, radius = 45 },
				sound = "MonsterSlam",
			},
		},
		gust = {
			colors = { Color3.fromHex("ffffff"), Color3.fromHex("a6c6da"), Color3.fromHex("35e6ee") },
			cubes = 24,
			size = 0.55,
			radius = 0.8,
			height = 0.9,
		},
		shot = {
			colors = { Color3.fromHex("a6c6da"), Color3.fromHex("ffffff") },
			size = 1.4,
			impact = Color3.fromHex("35e6ee"),
			arc = 2,
		},
	},
	-- Ses orbites flamboient, puis il fait feu : salve de givre droit devant.
	FrostCorsair = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("74fbf2"), count = 28, speed = 12, size = 0.7 },
				flash = { color = Color3.fromHex("74fbf2"), range = 14 },
				sound = "MonsterCast",
			},
			{
				at = 0.55,
				anchor = "front",
				spray = {
					colors = { Color3.fromHex("8fd6e6"), Color3.fromHex("d8f6fb"), Color3.fromHex("8ff0f2") },
					count = 18,
					size = 0.5,
					up = NumberRange.new(5, 11),
					out = NumberRange.new(12, 22),
					gravity = 24,
					duration = 0.9,
				},
				burst = { color = Color3.fromHex("8ff0f2"), count = 30, speed = 20, size = 0.8 },
				flash = { color = Color3.fromHex("8ff0f2"), range = 18 },
				shake = { force = 0.5, radius = 30 },
				sound = "MonsterSlam",
			},
		},
		gust = {
			colors = { Color3.fromHex("8ff0f2"), Color3.fromHex("343251"), Color3.fromHex("d8f6fb") },
			cubes = 20,
			size = 0.42,
			radius = 0.8,
			height = 0.95,
		},
		shot = {
			colors = { Color3.fromHex("8ff0f2"), Color3.fromHex("d8f6fb") },
			size = 1,
			impact = Color3.fromHex("74fbf2"),
			arc = 0.4,
		},
	},
	-- Cri d'aurore, puis il rabat ses ailes : onde boréale et plumes lumineuses qui montent.
	AuroraPhoenix = {
		react = {
			{
				at = 0.15,
				anchor = "head",
				burst = { color = Color3.fromHex("48f4f0"), count = 44, speed = 18, size = 1.2 },
				flash = { color = Color3.fromHex("5cf0a4"), range = 26 },
				sound = "MonsterRoar",
			},
			{
				at = 0.8,
				anchor = "root",
				ground = true,
				shock = { color = Color3.fromHex("5cf0a4"), radius = 24, cubes = 30, size = 1.2 },
				spray = {
					colors = { Color3.fromHex("5cf0a4"), Color3.fromHex("a26cf0"), Color3.fromHex("4f8ad8") },
					count = 26,
					size = 0.9,
					up = NumberRange.new(6, 12),
					out = NumberRange.new(8, 17),
					gravity = -3,
					duration = 1.3,
				},
				shake = { force = 1, radius = 58 },
				sound = "MonsterSlam",
			},
		},
		gust = {
			colors = { Color3.fromHex("5cf0a4"), Color3.fromHex("a26cf0"), Color3.fromHex("8fd0ea") },
			cubes = 28,
			size = 0.72,
			radius = 0.8,
			height = 0.95,
		},
		shot = {
			colors = { Color3.fromHex("5cf0a4"), Color3.fromHex("a26cf0") },
			size = 1.6,
			impact = Color3.fromHex("48f4f0"),
			arc = 1.4,
		},
	},
}

local SHOCK_DURATION = 0.6
local ROOTS_DURATION = 1.1
local GUST_TURN_SPEED = 2.2 -- rad / s
local GUST_RISE_SPEED = 0.45 -- tours de hauteur / s
local PROJECTILE_SPEED = 90 -- studs / s (champ de bataille)
local LOW_CUBE_FACTOR = 0.4 -- part des cubes gardée en effets réduits

local MonsterAttackFx = {}

export type Instance_ = {
	react: (self: Instance_) -> (),
	update: (self: Instance_, now: number, hooked: number) -> (),
	destroy: (self: Instance_) -> (),
}

local fxFolder: Folder? = nil

local function getFolder(): Folder
	local folder = fxFolder
	if folder == nil or folder.Parent == nil then
		local newFolder = Instance.new("Folder")
		newFolder.Name = "MonsterFx"
		newFolder.Parent = Workspace
		fxFolder = newFolder
		return newFolder
	end
	return folder
end

local function cubeCount(count: number): number
	return if QualityManager.isLow() then math.max(1, math.ceil(count * LOW_CUBE_FACTOR)) else count
end

local function randomIn(range: NumberRange): number
	return range.Min + math.random() * (range.Max - range.Min)
end

local function pick(colors: { Color3 }, index: number): Color3
	return colors[(index - 1) % #colors + 1]
end

local function newCube(size: number, color: Color3): Part
	local cube = Instance.new("Part")
	cube.Anchored = true
	cube.CanCollide = false
	cube.CanQuery = false -- ne gêne ni la visée du grappin ni la ligne de vue
	cube.CanTouch = false
	cube.CastShadow = false
	cube.Material = Enum.Material.Neon
	cube.Color = color
	cube.Size = Vector3.one * size
	return cube
end

-- Fait vivre une liste de cubes pendant `duration` secondes : step(cube, index, alpha 0..1) place chaque cube.
local function animateCubes(cubes: { Part }, duration: number, step: (Part, number, number) -> ())
	local start = os.clock()
	local connection: RBXScriptConnection? = nil
	connection = RunService.RenderStepped:Connect(function()
		local alpha = math.min(1, (os.clock() - start) / duration)
		for index, cube in cubes do
			step(cube, index, alpha)
		end
		if alpha >= 1 then
			if connection then
				connection:Disconnect()
			end
			for _, cube in cubes do
				cube:Destroy()
			end
		end
	end)
end

local function burstAt(position: Vector3, color: Color3, count: number, speed: number, size: number)
	local anchor = Instance.new("Attachment")
	anchor.WorldPosition = position
	anchor.Parent = Workspace.Terrain
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false -- n'émet que par Emit()
	emitter.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new(size, 0)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.7, 0.4),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(0.4, 0.8)
	emitter.Speed = NumberRange.new(speed * 0.5, speed)
	emitter.Drag = 4
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Parent = anchor
	emitter:Emit(QualityManager.burstCount(count))
	Debris:AddItem(anchor, 1.5)
end

-- Lumière brève (coupée par QualityManager en effets réduits, comme les autres lumières).
local function flash(position: Vector3, color: Color3, range: number)
	local anchor = Instance.new("Attachment")
	anchor.WorldPosition = position
	anchor.Parent = Workspace.Terrain
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = 3
	light.Shadows = false
	light.Parent = anchor
	local start = os.clock()
	local connection: RBXScriptConnection? = nil
	connection = RunService.RenderStepped:Connect(function()
		local alpha = (os.clock() - start) / 0.35
		light.Brightness = 3 * math.max(0, 1 - alpha)
		if alpha >= 1 and connection then
			connection:Disconnect()
			anchor:Destroy()
		end
	end)
end

-- Onde de choc : anneau de cubes couchés qui s'élargit au sol en s'effaçant.
local function shockwave(center: Vector3, def: ShockDef)
	local count = cubeCount(def.cubes)
	local cubes: { Part } = {}
	local folder = getFolder()
	for i = 1, count do
		local cube = newCube(def.size, def.color)
		cube.Size = Vector3.new(def.size * 2.2, def.size * 0.5, def.size * 0.5)
		cube.Parent = folder
		cubes[i] = cube
	end
	local startRadius = math.min(1.5, def.radius * 0.1)
	animateCubes(cubes, SHOCK_DURATION, function(cube, index, alpha)
		local angle = index / count * math.pi * 2
		local eased = 1 - (1 - alpha) ^ 3
		local radius = startRadius + (def.radius - startRadius) * eased
		local offset = Vector3.new(math.cos(angle) * radius, def.size * 0.25, math.sin(angle) * radius)
		-- tangent au cercle (allongé dans le sens de l'onde)
		cube.CFrame = CFrame.lookAt(center + offset, center + offset + Vector3.new(-offset.Z, 0, offset.X))
			* CFrame.Angles(0, math.pi / 2, 0)
		cube.Transparency = alpha ^ 2
	end)
end

-- Gerbe : cubes projetés depuis `center`, qui retombent (ou s'envolent) en tournant et s'effacent.
local function spray(center: Vector3, look: Vector3, def: SprayDef)
	local count = cubeCount(def.count)
	local cubes: { Part } = {}
	local velocities: { Vector3 } = {}
	local spins: { Vector3 } = {}
	local folder = getFolder()
	local forward = def.forward or 0
	local flat = Vector3.new(look.X, 0, look.Z)
	local flatLook = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
	for i = 1, count do
		local cube = newCube(def.size * (0.7 + math.random() * 0.6), pick(def.colors, i))
		cube.Parent = folder
		cubes[i] = cube
		local angle = math.random() * math.pi * 2
		local around = Vector3.new(math.cos(angle), 0, math.sin(angle))
		-- mélange d'une direction au hasard et de l'avant (ou de l'arrière si forward < 0)
		local mixed = around * (1 - math.abs(forward)) + flatLook * forward
		local direction = if mixed.Magnitude > 0.01 then mixed.Unit else around
		velocities[i] = direction * randomIn(def.out) + Vector3.new(0, randomIn(def.up), 0)
		spins[i] = Vector3.new(math.random() * 8 - 4, math.random() * 8 - 4, math.random() * 8 - 4)
	end
	animateCubes(cubes, def.duration, function(cube, index, alpha)
		local t = alpha * def.duration
		local v = velocities[index]
		local position = center + Vector3.new(v.X * t, v.Y * t - 0.5 * def.gravity * t * t, v.Z * t)
		local spin = spins[index] * t
		cube.CFrame = CFrame.new(position) * CFrame.Angles(spin.X, spin.Y, spin.Z)
		cube.Transparency = math.max(0, (alpha - 0.5) * 2)
	end)
end

-- Racines : barres Neon inclinées vers l'extérieur qui sortent du sol en cercle, restent un instant puis rentrent.
local function rootsAt(center: Vector3, def: RootsDef)
	local count = cubeCount(def.count)
	local bars: { Part } = {}
	local folder = getFolder()
	for i = 1, count do
		local bar = newCube(1, def.color)
		bar.Size = Vector3.new(0.45, def.height * (0.7 + 0.3 * (i % 2)), 0.45)
		bar.Parent = folder
		bars[i] = bar
	end
	animateCubes(bars, ROOTS_DURATION, function(bar, index, alpha)
		local angle = index / count * math.pi * 2
		local radius = def.radius * (0.5 + 0.5 * ((index % 3) / 2))
		-- sort vite (0 -> 20 %), reste, rentre (75 % -> 100 %)
		local grow = if alpha < 0.2 then alpha / 0.2 elseif alpha > 0.75 then (1 - alpha) / 0.25 else 1
		local height = bar.Size.Y
		local base = center + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
		local tilt = CFrame.Angles(math.sin(angle) * 0.45, 0, -math.cos(angle) * 0.45)
		bar.CFrame = CFrame.new(base) * tilt * CFrame.new(0, height * (grow - 0.5), 0)
		bar.Transparency = if alpha > 0.85 then (alpha - 0.85) / 0.15 else 0
	end)
end

-- Sol sous un point (le décor de la map, sans le monstre ni les effets) ; repli : bas du Root.
-- Le rayon part de la hauteur du corps (fromY) : au coup de queue, le bout de la queue s'enfonce dans le sol.
local function groundBelow(position: Vector3, fromY: number, model: Model, fallbackY: number): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model, getFolder() }
	local origin = Vector3.new(position.X, math.max(fromY, position.Y + 2), position.Z)
	local result = Workspace:Raycast(origin, Vector3.new(0, -80, 0), params)
	if result then
		return result.Position
	end
	return Vector3.new(position.X, fallbackY, position.Z)
end

-- Part animée qui porte le rôle demandé (la plus avancée dans la queue pour "tail").
local function findRolePart(root: BasePart, role: string): BasePart?
	local best: BasePart? = nil
	local bestChain = -1
	for _, child in root:GetChildren() do
		if child:IsA("Motor6D") and child:GetAttribute("Role") == role and child.Part1 then
			local chain = child:GetAttribute("Chain")
			local rank = if typeof(chain) == "number" then chain else 0
			if rank > bestChain then
				best = child.Part1
				bestChain = rank
			end
		end
	end
	return best
end

-- Outils partagés avec EscapeFx (fuites des monstres)
MonsterAttackFx.getFolder = getFolder
MonsterAttackFx.newCube = newCube
MonsterAttackFx.burstAt = burstAt
MonsterAttackFx.shockwave = shockwave
MonsterAttackFx.spray = spray

function MonsterAttackFx.has(monsterId: string): boolean
	return PROFILES[monsterId] ~= nil
end

-- Effets attachés à un monstre suivi par MonsterVisualsController (nil si le monstre n'a pas de profil).
function MonsterAttackFx.new(model: Model, root: BasePart, def: MonsterConfig.MonsterDef): Instance_?
	local profile = PROFILES[def.id]
	if profile == nil then
		return nil
	end
	local animatedParts: { [string]: BasePart? } = {
		head = findRolePart(root, "head"),
		tail = findRolePart(root, "tail"),
		legFL = findRolePart(root, "legFL"),
	}
	local gustDef = profile.gust
	local radius = math.max(def.hitbox.X, def.hitbox.Z) * gustDef.radius
	local height = def.hitbox.Y * gustDef.height
	local destroyed = false
	local reactToken = 0

	-- Position (et part qui porte le son) d'un point d'ancrage.
	local function anchorPoint(anchor: Anchor): (Vector3, BasePart)
		if anchor == "root" then
			return root.Position, root
		elseif anchor == "front" then
			return root.Position + root.CFrame.LookVector * (def.hitbox.Z * 0.5), root
		end
		local part = animatedParts[anchor]
		if part then
			return part.Position, part
		end
		return root.Position, root
	end

	local function play(event: Event)
		local point, soundPart = anchorPoint(event.anchor)
		if event.ground then
			point = groundBelow(point, root.Position.Y, model, root.Position.Y - def.rootHeight)
		end
		local burst = event.burst
		if burst then
			burstAt(point + Vector3.new(0, 0.3, 0), burst.color, burst.count, burst.speed, burst.size)
		end
		local light = event.flash
		if light then
			flash(point, light.color, light.range)
		end
		local shock = event.shock
		if shock then
			shockwave(point, shock)
		end
		local sprayDef = event.spray
		if sprayDef then
			spray(point, root.CFrame.LookVector, sprayDef)
		end
		local roots = event.roots
		if roots then
			rootsAt(point, roots)
		end
		local shake = event.shake
		if shake then
			CameraShake.impulse(point, shake.force, shake.radius)
		end
		local sound = event.sound
		if sound then
			SoundPlayer.play(sound, soundPart)
		end
	end

	-- Bourrasque (accroché) : cubes créés au premier besoin, détruits quand l'accroche retombe.
	local gust: { Part }? = nil
	local gustPhase: { number } = {}

	local function clearGust()
		if gust then
			for _, cube in gust do
				cube:Destroy()
			end
			gust = nil
		end
	end

	local fx = {} :: Instance_

	function fx.react(_self: Instance_)
		local camera = Workspace.CurrentCamera
		if
			destroyed
			or camera == nil
			or (camera.CFrame.Position - root.Position).Magnitude > QualityManager.getAnimationDistance()
		then
			return
		end
		reactToken += 1
		local token = reactToken
		for _, event in profile.react do
			task.delay(event.at, function()
				if destroyed or token ~= reactToken or not model:IsDescendantOf(Workspace) then
					return
				end
				play(event)
			end)
		end
	end

	function fx.update(_self: Instance_, now: number, hooked: number)
		if destroyed then
			return
		end
		if hooked < 0.05 then
			clearGust()
			return
		end
		local cubes: { Part }
		local existing = gust
		if existing then
			cubes = existing
		else
			local newCubes: { Part } = {}
			local count = cubeCount(gustDef.cubes)
			local folder = getFolder()
			for i = 1, count do
				local cube = newCube(gustDef.size * (0.5 + math.random() * 0.5), pick(gustDef.colors, i))
				cube.Parent = folder
				newCubes[i] = cube
				gustPhase[i] = math.random()
			end
			gust = newCubes
			cubes = newCubes
			-- départ de la bourrasque : éclat de la première couleur
			burstAt(root.Position, gustDef.colors[1], 24, 12, gustDef.size)
		end
		local center = root.Position
		local count = #cubes
		for index, cube in cubes do
			local phase = gustPhase[index] or 0
			-- spirale qui monte et recommence en bas ; le rayon suit l'intensité de l'accroche
			local rise = (now * GUST_RISE_SPEED + phase) % 1
			local angle = index / count * math.pi * 2 + now * GUST_TURN_SPEED + rise * 2
			local r = radius * hooked * (0.75 + 0.35 * math.sin(now * 3 + index))
			local y = (rise - 0.5) * height
			local position = center + Vector3.new(math.cos(angle) * r, y, math.sin(angle) * r)
			cube.CFrame = CFrame.new(position) * CFrame.Angles(now * 3 + index, now * 2, 0)
			-- fondu en haut et en bas de la spirale (pas d'apparition sèche)
			local edge = math.min(rise, 1 - rise) * 5
			cube.Transparency = 1 - math.min(1, edge) * hooked
		end
	end

	function fx.destroy(_self: Instance_)
		destroyed = true
		clearGust()
	end

	return fx
end

-- Coup d'un monstre posé sur le champ de bataille. Renvoie false si ce monstre n'a pas d'effet propre
-- (l'appelant dessine alors le trait par défaut).
function MonsterAttackFx.battleShot(monsterId: string, from: Vector3, to: Vector3): boolean
	local profile = PROFILES[monsterId]
	if profile == nil then
		return false
	end
	local shot = profile.shot
	local projectile = newCube(shot.size, shot.colors[1])
	projectile.CFrame = CFrame.new(from)
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, shot.size * 0.4, 0)
	a0.Parent = projectile
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -shot.size * 0.4, 0)
	a1.Parent = projectile
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(shot.colors[1], pick(shot.colors, 2))
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.Lifetime = 0.25
	trail.LightEmission = 1
	trail.FaceCamera = true
	trail.Parent = projectile
	projectile.Parent = getFolder()

	local duration = math.clamp((to - from).Magnitude / PROJECTILE_SPEED, 0.08, 0.6)
	animateCubes({ projectile }, duration, function(cube, _index, alpha)
		local position = from:Lerp(to, alpha) + Vector3.new(0, math.sin(alpha * math.pi) * shot.arc, 0) -- léger arc
		cube.CFrame = CFrame.new(position) * CFrame.Angles(alpha * 8, alpha * 6, 0)
		if alpha >= 1 then
			burstAt(to, shot.impact, 18, 10, shot.size * 0.45)
		end
	end)
	return true
end

return MonsterAttackFx
