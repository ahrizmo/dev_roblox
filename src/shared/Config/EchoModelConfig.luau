--!strict
-- Modèles voxel des Échos (vagues 101 à 120), souvenirs déformés de la Dimension mystérieuse : pierre noire, lumière
-- violette, toujours un bloc décalé. Conception d'après docs/monster-descriptions.md. Unités et repère : voir EnemyModelKit.
-- Démarches : Modules/EnemyGait (Glitch, Limp, Totter, Backward, Tick, Origin).
-- Module PUR (aucune API Roblox) : chargé par les tests Lune.

local EnemyModelKit = require(script.Parent.EnemyModelKit)

local MODELS: { [string]: EnemyModelKit.EnemyModel } = {}
local kit = EnemyModelKit.new(MODELS)
local add, pair, spike, step, limb, limbs, finish =
	kit.add, kit.pair, kit.spike, kit.step, kit.limb, kit.limbs, kit.finish

local NEON: EnemyModelKit.Options = { neon = true }
local VOID, VOID_LIGHT, VOID_DARK = "2b2140", "44356a", "191327"
local VIOLET, VIOLET_LIGHT, WHITE = "9a4dff", "d0a4ff", "f4ecff"

-- ===== Reflet : silhouette en miroir sombre, sans visage, une moitié décalée d'un bloc =====
-- Le côté gauche est posé un cran plus haut et en avant : jointure lumineuse entre les deux
local SHIFT_Y, SHIFT_Z = 0.045, -0.05
local function split(size: { number }, y: number, z: number, color: string)
	local half = size[1] / 2
	add({ half, size[2], size[3] }, { half / 2, y, z }, color)
	add({ half, size[2], size[3] }, { -half / 2 - 0.012, y + SHIFT_Y, z + SHIFT_Z }, color)
end
split({ 0.3, 0.28, 0.18 }, 0.55, 0, VOID)
split({ 0.36, 0.08, 0.2 }, 0.67, 0, VOID_LIGHT)
split({ 0.24, 0.08, 0.16 }, 0.38, 0, VOID_DARK)
add({ 0.014, 0.4, 0.2 }, { -0.004, 0.55, -0.01 }, VIOLET, NEON)
add({ 0.02, 0.26, 0.02 }, { 0.152, 0.55, -0.085 }, VIOLET, NEON)
add({ 0.02, 0.26, 0.02 }, { -0.164, 0.595, -0.135 }, VIOLET, NEON)
add({ 0.07, 0.07, 0.07 }, { -0.27, 0.78, 0.05 }, VOID_LIGHT)
limb("Head", { 0, 0.71, 0 })
split({ 0.23, 0.2, 0.2 }, 0.82, 0, VOID)
split({ 0.17, 0.03, 0.15 }, 0.93, 0, VOID_LIGHT)
add({ 0.09, 0.14, 0.01 }, { 0.055, 0.82, -0.104 }, "6a5a9a")
add({ 0.09, 0.14, 0.01 }, { -0.067, 0.865, -0.154 }, "85a0d8")
add({ 0.03, 0.06, 0.01 }, { 0.075, 0.845, -0.11 }, WHITE, NEON)
add({ 0.02, 0.2, 0.02 }, { 0.115, 0.82, -0.098 }, VIOLET, NEON)
add({ 0.02, 0.2, 0.02 }, { -0.127, 0.865, -0.148 }, VIOLET, NEON)
add({ 0.05, 0.05, 0.05 }, { 0.17, 0.95, 0.02 }, VOID_LIGHT)
limbs("Arm", { 0.2, 0.67, 0 })
pair({ 0.09, 0.19, 0.12 }, { 0.225, 0.58, 0 }, VOID)
pair({ 0.085, 0.17, 0.11 }, { 0.23, 0.4, -0.01 }, VOID_DARK)
pair({ 0.1, 0.07, 0.12 }, { 0.23, 0.29, -0.015 }, VOID_LIGHT)
pair({ 0.02, 0.3, 0.02 }, { 0.272, 0.48, -0.055 }, VIOLET, NEON)
limbs("Leg", { 0.08, 0.36, 0 })
pair({ 0.11, 0.18, 0.13 }, { 0.085, 0.27, 0 }, VOID)
pair({ 0.1, 0.14, 0.12 }, { 0.085, 0.12, 0 }, VOID_DARK)
pair({ 0.12, 0.05, 0.19 }, { 0.085, 0.025, -0.03 }, VOID_LIGHT)
pair({ 0.02, 0.26, 0.02 }, { 0.135, 0.2, -0.062 }, VIOLET, NEON)
finish("Reflection", "Glitch", "9a4dff")

-- ===== Fragment : deux moitiés de cristal tenues par un fil de lumière, une jambe chacune =====
local MAGENTA, MAGENTA_LIGHT, MAGENTA_DARK = "d02a9a", "ff7ad0", "8a1a70"

-- Une moitié : `side` = 1 (droite) ou -1 ; `x` = centre
local function crystalHalf(side: number, x: number)
	add({ 0.2, 0.34, 0.26 }, { x, 0.5, 0 }, MAGENTA)
	add({ 0.15, 0.13, 0.2 }, { x - side * 0.01, 0.73, 0 }, MAGENTA_LIGHT)
	add({ 0.09, 0.13, 0.13 }, { x - side * 0.02, 0.86, 0 }, MAGENTA)
	add({ 0.045, 0.08, 0.07 }, { x - side * 0.03, 0.96, 0 }, MAGENTA_LIGHT)
	add({ 0.15, 0.08, 0.2 }, { x, 0.29, 0 }, MAGENTA_DARK)
	add({ 0.05, 0.25, 0.17 }, { x + side * 0.115, 0.52, 0 }, MAGENTA_DARK)
	add({ 0.07, 0.17, 0.01 }, { x + side * 0.03, 0.5, -0.134 }, MAGENTA_LIGHT, { rot = { 0, 0, side * 12 } })
	add({ 0.05, 0.12, 0.01 }, { x - side * 0.04, 0.42, 0.134 }, MAGENTA_LIGHT, { rot = { 0, 0, side * 12 } })
	add({ 0.075, 0.06, 0.02 }, { x - side * 0.01, 0.61, -0.134 }, VOID_DARK)
	add({ 0.045, 0.035, 0.02 }, { x - side * 0.02, 0.61, -0.142 }, WHITE, NEON)
	add({ 0.02, 0.3, 0.2 }, { x - side * 0.104, 0.52, 0 }, "ffb8ea", NEON)
	spike({ x + side * 0.1, 0.64, 0.02 }, 0, -side * 48, 0.09, 0.19, MAGENTA_DARK, MAGENTA_LIGHT)
	spike({ x, 0.6, 0.11 }, 55, -side * 10, 0.08, 0.17, MAGENTA_DARK, MAGENTA_LIGHT)
	add({ 0.09, 0.15, 0.11 }, { x, 0.19, 0 }, VOID_LIGHT)
	add({ 0.075, 0.08, 0.09 }, { x, 0.09, 0 }, MAGENTA_DARK)
	add({ 0.13, 0.05, 0.19 }, { x, 0.025, -0.03 }, VOID_LIGHT)
end
add({ 0.16, 0.025, 0.025 }, { 0, 0.52, 0 }, WHITE, NEON)
add({ 0.05, 0.05, 0.05 }, { 0, 0.52, 0 }, "ffb8ea", { neon = true, rot = { 45, 0, 45 } })
add({ 0.14, 0.015, 0.015 }, { 0, 0.63, 0.04 }, "ffb8ea", { neon = true, rot = { 0, 0, 14 } })
add({ 0.14, 0.015, 0.015 }, { 0, 0.41, -0.04 }, "ffb8ea", { neon = true, rot = { 0, 0, -14 } })
limb("HalfR", { 0.17, 0.05, 0 })
crystalHalf(1, 0.17)
limb("HalfL", { -0.17, 0.05, 0 })
crystalHalf(-1, -0.17)
finish("Shardling", "Limp", "ff7ad0")

-- Moitié seule, libérée quand le Fragment se brise
crystalHalf(1, 0)
finish("ShardHalf", "Hop", "ff7ad0")

-- ===== Monolithe : dalle gravée de runes, œil unique, petits bras et petits pieds =====
local OBSIDIAN, OBSIDIAN_LIGHT, OBSIDIAN_DARK = "3b3a48", "55546a", "262530"
step(0.56, 0.28, 0.16, 0.8, 0, OBSIDIAN, nil, 0.04)
step(0.46, 0.24, 0.8, 0.9, 0, OBSIDIAN_LIGHT, nil, 0.04)
add({ 0.3, 0.06, 0.18 }, { -0.03, 0.93, 0 }, OBSIDIAN)
add({ 0.13, 0.09, 0.15 }, { 0.17, 0.955, 0.02 }, OBSIDIAN_LIGHT, { rot = { 0, 14, 0 } }) -- le bloc décalé
step(0.62, 0.32, 0.12, 0.2, 0, OBSIDIAN_DARK, nil, 0.04)
-- Œil au centre
add({ 0.3, 0.2, 0.02 }, { 0, 0.62, -0.142 }, OBSIDIAN_DARK)
add({ 0.22, 0.14, 0.02 }, { 0, 0.62, -0.15 }, VIOLET, NEON)
add({ 0.12, 0.12, 0.02 }, { 0, 0.62, -0.157 }, VIOLET_LIGHT, NEON)
add({ 0.04, 0.12, 0.02 }, { 0, 0.62, -0.164 }, VOID_DARK)
add({ 0.32, 0.035, 0.04 }, { 0, 0.735, -0.145 }, OBSIDIAN_LIGHT)
add({ 0.24, 0.03, 0.04 }, { 0, 0.51, -0.145 }, OBSIDIAN_LIGHT)
-- Runes : { x, y, largeur, hauteur }, devant et derrière
for _, r in
	{
		{ -0.17, 0.4, 0.02, 0.11 },
		{ -0.145, 0.44, 0.06, 0.02 },
		{ -0.145, 0.38, 0.05, 0.02 },
		{ -0.02, 0.4, 0.02, 0.11 },
		{ 0.02, 0.4, 0.02, 0.06 },
		{ 0, 0.36, 0.06, 0.02 },
		{ 0.15, 0.4, 0.02, 0.11 },
		{ 0.15, 0.45, 0.08, 0.02 },
		{ 0.15, 0.35, 0.05, 0.02 },
		{ -0.08, 0.265, 0.1, 0.02 },
		{ 0.08, 0.265, 0.1, 0.02 },
		{ 0, 0.28, 0.02, 0.05 },
	}
do
	add({ r[3], r[4], 0.012 }, { r[1], r[2], -0.143 }, VIOLET, NEON)
	add({ r[3], r[4], 0.012 }, { -r[1], r[2] + 0.18, 0.143 }, VIOLET, NEON)
end
pair({ 0.012, 0.2, 0.02 }, { 0.282, 0.5, 0.02 }, VIOLET, NEON)
pair({ 0.012, 0.02, 0.1 }, { 0.282, 0.6, 0.02 }, VIOLET, NEON)
add({ 0.012, 0.3, 0.02 }, { 0.215, 0.62, -0.143 }, OBSIDIAN_DARK, { rot = { 0, 0, 10 } })
limbs("Arm", { 0.29, 0.52, 0 })
pair({ 0.1, 0.1, 0.12 }, { 0.335, 0.5, 0 }, OBSIDIAN_LIGHT)
pair({ 0.09, 0.14, 0.1 }, { 0.37, 0.39, -0.02 }, OBSIDIAN)
pair({ 0.11, 0.08, 0.12 }, { 0.37, 0.29, -0.03 }, OBSIDIAN_DARK)
limbs("Leg", { 0.15, 0.15, 0 })
pair({ 0.15, 0.1, 0.16 }, { 0.15, 0.1, 0 }, OBSIDIAN_DARK)
pair({ 0.18, 0.05, 0.24 }, { 0.15, 0.025, -0.03 }, OBSIDIAN_LIGHT)
finish("Monolith", "Totter", "55546a")

-- ===== Contretemps : voyageur au manteau trop long, tête en cadran, aiguilles à l'envers =====
local BLUE, BLUE_LIGHT, BLUE_DARK, ELECTRIC, DIAL = "2a4ec4", "4a74ee", "1b2f7c", "4ad4ff", "f0f2fa"
add({ 0.26, 0.26, 0.18 }, { 0, 0.53, 0 }, BLUE)
add({ 0.33, 0.08, 0.21 }, { 0, 0.645, 0 }, BLUE_LIGHT)
add({ 0.06, 0.28, 0.02 }, { 0, 0.52, -0.094 }, BLUE_DARK)
for i = 0, 2 do
	add({ 0.03, 0.03, 0.02 }, { 0.055, 0.6 - i * 0.08, -0.098 }, ELECTRIC, NEON)
end
add({ 0.28, 0.035, 0.2 }, { 0, 0.41, 0 }, "8a6a3a")
add({ 0.06, 0.05, 0.02 }, { 0, 0.41, -0.105 }, "e0b050")
pair({ 0.11, 0.1, 0.04 }, { 0.09, 0.67, -0.09 }, BLUE_DARK, { rot = { 0, 0, 24 } })
-- Pans du manteau, qui traînent par terre
limb("Coat", { 0, 0.42, 0.04 })
add({ 0.32, 0.14, 0.09 }, { 0, 0.34, 0.08 }, BLUE)
add({ 0.38, 0.14, 0.09 }, { 0, 0.21, 0.12 }, BLUE_DARK)
add({ 0.44, 0.11, 0.1 }, { 0, 0.09, 0.17 }, BLUE)
pair({ 0.05, 0.28, 0.18 }, { 0.165, 0.29, 0.02 }, BLUE, { rot = { 0, 0, 10 } })
pair({ 0.05, 0.13, 0.16 }, { 0.2, 0.1, 0.05 }, BLUE_DARK, { rot = { 0, 0, 10 } })
add({ 0.45, 0.025, 0.105 }, { 0, 0.045, 0.171 }, ELECTRIC, NEON)
for i = 0, 2 do
	add({ 0.1 - i * 0.02, 0.03, 0.09 }, { (i - 1) * 0.13, 0.03, 0.27 + (i % 2) * 0.05 }, BLUE_DARK)
end
-- Cadran rond, sans chiffres
local FACE_Y = 0.83
limb("Head", { 0, 0.69, 0 })
add({ 0.09, 0.05, 0.09 }, { 0, 0.69, 0 }, BLUE_DARK)
for i = 0, 3 do
	add({ 0.135, 0.31, 0.09 + i * 0.002 }, { 0, FACE_Y, 0 }, "c08a34", { rot = { 0, 0, i * 45 } })
	add({ 0.11, 0.26, 0.106 + i * 0.002 }, { 0, FACE_Y, 0 }, DIAL, { rot = { 0, 0, i * 45 } })
end
for i = 0, 11 do
	local a = math.rad(i * 30)
	add(
		{ 0.014, if i % 3 == 0 then 0.035 else 0.02, 0.01 },
		{ -math.sin(a) * 0.105, FACE_Y + math.cos(a) * 0.105, -0.06 },
		BLUE_DARK,
		{ rot = { 0, 0, i * 30 } }
	)
end
add({ 0.05, 0.03, 0.05 }, { 0, FACE_Y + 0.168, 0 }, "e0b050")
limb("HandLong", { 0, FACE_Y, -0.068 })
add({ 0.02, 0.11, 0.012 }, { 0, FACE_Y + 0.045, -0.066 }, "1a2a6a")
limb("HandShort", { 0, FACE_Y, -0.078 })
add({ 0.028, 0.07, 0.012 }, { 0, FACE_Y + 0.026, -0.078 }, ELECTRIC, NEON)
add({ 0.035, 0.035, 0.012 }, { 0, FACE_Y, -0.086 }, "e0b050")
limbs("Arm", { 0.17, 0.63, 0 })
pair({ 0.1, 0.2, 0.13 }, { 0.2, 0.54, 0 }, BLUE, { rot = { 0, 0, 10 } })
pair({ 0.12, 0.18, 0.15 }, { 0.225, 0.37, -0.01 }, BLUE_LIGHT)
pair({ 0.13, 0.03, 0.16 }, { 0.225, 0.275, -0.01 }, ELECTRIC, NEON)
pair({ 0.06, 0.05, 0.07 }, { 0.225, 0.24, -0.01 }, VOID_DARK)
limbs("Leg", { 0.07, 0.38, -0.02 })
pair({ 0.1, 0.18, 0.11 }, { 0.075, 0.29, -0.02 }, VOID)
pair({ 0.09, 0.14, 0.1 }, { 0.075, 0.13, -0.02 }, VOID_DARK)
pair({ 0.12, 0.06, 0.19 }, { 0.075, 0.03, -0.045 }, "6a4a2a")
finish("Backstep", "Backward", "4ad4ff")

-- ===== Métronome : automate pyramidal, balancier au-dessus de la tête, trois pieds fins =====
local BRASS, BRASS_LIGHT, BRASS_DARK, PLUM, PLUM_LIGHT = "b8862e", "e6bc5a", "7e5a1c", "5a2c86", "7c46b0"
add({ 0.44, 0.06, 0.36 }, { 0, 0.23, 0 }, BRASS)
add({ 0.48, 0.03, 0.4 }, { 0, 0.19, 0 }, BRASS_DARK)
for i = 0, 4 do
	add(
		{ 0.39 - i * 0.055, 0.09, 0.31 - i * 0.045 },
		{ 0, 0.3 + i * 0.088, 0 },
		if i % 2 == 0 then PLUM else PLUM_LIGHT
	)
	pair(
		{ 0.03, 0.095, 0.03 },
		{ 0.185 - i * 0.0275, 0.3 + i * 0.088, -0.15 + i * 0.0225 },
		BRASS_LIGHT,
		{ rot = { 0, 0, 14 } }
	)
end
add({ 0.17, 0.04, 0.14 }, { 0, 0.715, 0 }, BRASS)
-- Façade : fente graduée, yeux, clé de remontage
add({ 0.09, 0.3, 0.02 }, { 0, 0.47, -0.142 }, VOID_DARK, { rot = { 12, 0, 0 } })
for i = 0, 3 do
	add({ 0.05, 0.012, 0.02 }, { 0, 0.36 + i * 0.065, -0.166 + i * 0.014 }, BRASS_LIGHT)
end
pair({ 0.06, 0.06, 0.03 }, { 0.095, 0.42, -0.148 }, VOID_DARK)
pair({ 0.038, 0.038, 0.03 }, { 0.095, 0.42, -0.156 }, VIOLET_LIGHT, NEON)
add({ 0.04, 0.04, 0.12 }, { 0, 0.42, 0.18 }, BRASS_DARK)
pair({ 0.08, 0.09, 0.03 }, { 0.055, 0.42, 0.25 }, BRASS_LIGHT)
add({ 0.09, 0.07, 0.07 }, { 0.27, 0.56, 0.04 }, PLUM_LIGHT, { rot = { 10, 20, 15 } }) -- le bloc décalé
limb("Pendulum", { 0, 0.42, -0.19 })
add({ 0.025, 0.56, 0.02 }, { 0, 0.69, -0.19 }, "e8e4f0")
add({ 0.1, 0.07, 0.05 }, { 0, 0.82, -0.19 }, BRASS_LIGHT)
add({ 0.07, 0.03, 0.055 }, { 0, 0.82, -0.19 }, VIOLET, NEON)
add({ 0.04, 0.04, 0.04 }, { 0, 0.98, -0.19 }, VIOLET_LIGHT, { neon = true, rot = { 0, 0, 45 } })
add({ 0.05, 0.05, 0.03 }, { 0, 0.42, -0.19 }, BRASS)
limbs("Leg", { 0.17, 0.19, 0.1 })
pair({ 0.045, 0.17, 0.045 }, { 0.185, 0.1, 0.11 }, BRASS_DARK, { rot = { 0, 0, 10 } })
pair({ 0.09, 0.03, 0.09 }, { 0.2, 0.015, 0.11 }, BRASS_LIGHT)
limb("LegF", { 0, 0.19, -0.12 })
add({ 0.045, 0.17, 0.045 }, { 0, 0.1, -0.13 }, BRASS_DARK)
add({ 0.09, 0.03, 0.09 }, { 0, 0.015, -0.14 }, BRASS_LIGHT)
finish("Metronome", "Tick", "e6bc5a")

-- ===== Le Premier Écho (boss final) : pierre noire fendue de blanc, traces de tous les boss vaincus =====
local STONE, STONE_LIGHT, STONE_DARK = "28233a", "3e3756", "17131f"
add({ 0.05, 0.36, 0.14 }, { 0, 0.52, 0 }, WHITE, NEON)
pair({ 0.15, 0.17, 0.24 }, { 0.095, 0.61, 0 }, STONE)
pair({ 0.12, 0.13, 0.2 }, { 0.08, 0.46, 0 }, STONE_LIGHT)
pair({ 0.13, 0.08, 0.2 }, { 0.085, 0.355, 0 }, STONE_DARK)
pair({ 0.1, 0.09, 0.03 }, { 0.1, 0.625, -0.13 }, STONE_LIGHT, { rot = { 0, 0, -10 } })
add({ 0.03, 0.2, 0.27 }, { 0.01, 0.6, 0 }, VIOLET, { neon = true, rot = { 0, 0, 14 } })
pair({ 0.1, 0.02, 0.01 }, { 0.1, 0.55, -0.122 }, VIOLET, { neon = true, rot = { 0, 0, 16 } })
pair({ 0.1, 0.02, 0.01 }, { 0.1, 0.57, 0.122 }, VIOLET, { neon = true, rot = { 0, 0, -16 } })
-- Ventre de forge (Seigneur des scories)
add({ 0.17, 0.11, 0.03 }, { 0, 0.45, -0.105 }, "56565e")
add({ 0.12, 0.07, 0.02 }, { 0, 0.445, -0.122 }, "ff6a1c", NEON)
add({ 0.08, 0.03, 0.02 }, { 0, 0.43, -0.13 }, "ffd75a", NEON)
for i = -1, 1 do
	add({ 0.014, 0.09, 0.02 }, { i * 0.036, 0.45, -0.136 }, "393940")
end
-- Disque de l'Archonte, dans le dos
limb("Disc", { 0, 0.74, 0.17 })
add({ 0.05, 0.05, 0.03 }, { 0, 0.74, 0.17 }, "8a6420")
for i = 0, 11 do
	if i ~= 4 then
		local a = math.rad(i * 30)
		add(
			{ 0.12, 0.035, 0.03 },
			{ -math.sin(a) * 0.23, 0.74 + math.cos(a) * 0.23, 0.17 },
			if i % 2 == 0 then "f8d568" else "c0923a",
			{ rot = { 0, 0, i * 30 } }
		)
	end
end
limb("Head", { 0, 0.7, 0 })
add({ 0.17, 0.17, 0.17 }, { 0, 0.79, -0.02 }, STONE)
add({ 0.13, 0.14, 0.02 }, { 0, 0.785, -0.112 }, "8f9ccc")
add({ 0.05, 0.12, 0.01 }, { 0.025, 0.785, -0.124 }, "c8d4f6", { rot = { 0, 0, -14 } })
add({ 0.012, 0.15, 0.012 }, { -0.02, 0.785, -0.128 }, WHITE, { neon = true, rot = { 0, 0, 8 } })
-- Couronne du Roi des slimes
add({ 0.2, 0.035, 0.2 }, { 0, 0.885, -0.02 }, "e0a92e")
for i = -1, 1 do
	add({ 0.035, 0.07, 0.03 }, { i * 0.075, 0.93, -0.105 }, "f8d568")
	add({ 0.035, 0.07, 0.03 }, { i * 0.075, 0.93, 0.065 }, "f8d568")
end
pair({ 0.03, 0.06, 0.035 }, { 0.09, 0.925, -0.02 }, "f8d568")
add({ 0.035, 0.035, 0.02 }, { 0, 0.888, -0.124 }, "4fe0c0", { neon = true, rot = { 0, 0, 45 } })
-- Bras droit : épaulière du Chef de guerre ; bras gauche : glace du Colosse
limb("ArmR", { 0.2, 0.66, 0 })
add({ 0.17, 0.12, 0.2 }, { 0.255, 0.68, 0 }, "8e2028", { rot = { 0, 0, -8 } })
add({ 0.18, 0.03, 0.21 }, { 0.255, 0.63, 0 }, "9a9aa4", { rot = { 0, 0, -8 } })
spike({ 0.27, 0.73, -0.05 }, 0, -16, 0.045, 0.1, "e8dcc4", "f8f0e0")
spike({ 0.27, 0.73, 0.05 }, 0, -16, 0.045, 0.1, "e8dcc4", "f8f0e0")
add({ 0.13, 0.13, 0.15 }, { 0.275, 0.54, 0 }, STONE)
add({ 0.1, 0.02, 0.12 }, { 0.28, 0.465, 0 }, VIOLET, NEON)
add({ 0.15, 0.14, 0.17 }, { 0.285, 0.385, -0.02 }, STONE_LIGHT)
add({ 0.13, 0.09, 0.15 }, { 0.29, 0.26, -0.03 }, STONE_DARK)
add({ 0.02, 0.1, 0.01 }, { 0.285, 0.39, -0.11 }, WHITE, { neon = true, rot = { 0, 0, 20 } })
limb("ArmL", { -0.2, 0.66, 0 })
add({ 0.15, 0.13, 0.18 }, { -0.25, 0.67, 0 }, STONE_LIGHT, { rot = { 0, 0, 8 } })
add({ 0.13, 0.14, 0.15 }, { -0.275, 0.54, 0 }, "86cdec")
add({ 0.17, 0.15, 0.19 }, { -0.29, 0.4, -0.02 }, "9ad8f0")
add({ 0.15, 0.11, 0.17 }, { -0.295, 0.275, -0.03 }, "86cdec")
add({ 0.06, 0.13, 0.2 }, { -0.33, 0.42, -0.02 }, "b4e6f8")
spike({ -0.34, 0.48, 0.02 }, 0, 40, 0.06, 0.14, "86cdec", "d8f8fa")
spike({ -0.35, 0.38, 0.02 }, 0, 60, 0.05, 0.12, "86cdec", "d8f8fa")
spike({ -0.29, 0.62, 0.07 }, 30, 25, 0.06, 0.13, "86cdec", "d8f8fa")
limbs("Leg", { 0.1, 0.33, 0 })
pair({ 0.14, 0.15, 0.18 }, { 0.105, 0.25, 0 }, STONE)
pair({ 0.11, 0.02, 0.14 }, { 0.11, 0.17, 0 }, VIOLET, NEON)
pair({ 0.15, 0.1, 0.18 }, { 0.11, 0.11, 0 }, STONE_LIGHT)
pair({ 0.18, 0.07, 0.25 }, { 0.115, 0.035, -0.03 }, STONE_DARK)
-- Morceaux de mémoire en orbite
limb("Shards", { 0, 0.5, 0 })
for i = 0, 5 do
	local a = math.rad(i * 60)
	local size = 0.05 + (i % 3) * 0.015
	add(
		{ size, size, size },
		{ math.cos(a) * 0.46, 0.5 + math.sin(i * 2.1) * 0.16, math.sin(a) * 0.46 },
		if i % 2 == 0 then STONE_LIGHT else VIOLET_LIGHT,
		{ neon = i % 2 == 1, rot = { i * 25, i * 40, 0 } }
	)
end
finish("FirstEcho", "Origin", "d0a4ff")

return table.freeze({ MODELS = table.freeze(MODELS) })
