--!strict
-- Modèles voxel de la Garde des nuées (vagues 81 à 100), gardiens des temples des Îles célestes : or, marbre et nuage ; une
-- lumière sous le casque à la place du visage. Conception d'après docs/monster-descriptions.md. Unités et repère : voir
-- EnemyModelKit. Démarches : Modules/EnemyGait (Parade, Tiptoe, Haul, Hover, Toll, Archon).
-- Module PUR (aucune API Roblox) : chargé par les tests Lune.

local EnemyModelKit = require(script.Parent.EnemyModelKit)

local MODELS: { [string]: EnemyModelKit.EnemyModel } = {}
local kit = EnemyModelKit.new(MODELS)
local add, pair, spike, step, limb, limbs, finish =
	kit.add, kit.pair, kit.spike, kit.step, kit.limb, kit.limbs, kit.finish

local NEON: EnemyModelKit.Options = { neon = true }
local CLOUD, CLOUD_SHADE, CLOUD_DEEP = "f7f9fd", "dde6f3", "bccbe2"
local GOLD, GOLD_LIGHT, GOLD_DARK = "e0a92e", "f8d568", "a8751c"
local VISOR, LIGHT = "2a2f48", "9fe8ff"

-- ===== Plumeau : petit garde de nuage, casque doré trop grand, lance courte =====
step(0.48, 0.42, 0.16, 0.46, 0, CLOUD, nil, 0.08)
step(0.36, 0.32, 0.46, 0.54, 0, CLOUD_SHADE, nil, 0.06)
add({ 0.34, 0.06, 0.3 }, { 0, 0.14, 0 }, CLOUD_DEEP)
for _, p in { { 0.2, 0.22, 0.14 }, { -0.21, 0.3, 0.13 }, { 0.17, 0.4, 0.12 }, { -0.15, 0.2, 0.12 } } do
	add({ p[3], p[3] * 0.8, p[3] }, { p[1], p[2], -0.13 }, CLOUD)
	add({ p[3], p[3] * 0.8, p[3] }, { -p[1], p[2] + 0.04, 0.14 }, CLOUD_SHADE)
end
add({ 0.5, 0.045, 0.44 }, { 0, 0.32, 0 }, GOLD)
add({ 0.09, 0.09, 0.03 }, { 0, 0.32, -0.225 }, GOLD_LIGHT, { rot = { 0, 0, 45 } })
limb("Head", { 0, 0.52, 0 })
add({ 0.4, 0.2, 0.38 }, { 0, 0.64, 0 }, GOLD)
add({ 0.33, 0.07, 0.31 }, { 0, 0.77, 0 }, GOLD_LIGHT)
add({ 0.45, 0.045, 0.43 }, { 0, 0.55, 0 }, GOLD_DARK)
add({ 0.26, 0.1, 0.02 }, { 0, 0.635, -0.192 }, VISOR)
pair({ 0.06, 0.055, 0.02 }, { 0.06, 0.635, -0.2 }, LIGHT, NEON)
add({ 0.035, 0.16, 0.04 }, { 0, 0.66, -0.2 }, GOLD_LIGHT)
pair({ 0.04, 0.14, 0.16 }, { 0.215, 0.64, 0.02 }, GOLD_LIGHT)
-- Plumeau blanc, en touffes
add({ 0.06, 0.05, 0.06 }, { 0, 0.82, 0 }, GOLD_DARK)
add({ 0.13, 0.08, 0.17 }, { 0, 0.87, 0.02 }, CLOUD)
add({ 0.17, 0.07, 0.21 }, { 0, 0.93, 0.05 }, "ffffff")
add({ 0.11, 0.05, 0.14 }, { 0, 0.98, 0.09 }, CLOUD_SHADE)
add({ 0.08, 0.1, 0.07 }, { 0, 0.87, 0.16 }, CLOUD)
limbs("Arm", { 0.24, 0.42, 0 })
pair({ 0.11, 0.13, 0.13 }, { 0.285, 0.38, 0 }, CLOUD_SHADE)
pair({ 0.1, 0.09, 0.11 }, { 0.3, 0.28, -0.03 }, GOLD)
add({ 0.035, 0.68, 0.035 }, { 0.32, 0.38, -0.1 }, "b98a54")
add({ 0.09, 0.04, 0.05 }, { 0.32, 0.72, -0.1 }, GOLD_DARK)
add({ 0.07, 0.1, 0.035 }, { 0.32, 0.78, -0.1 }, "e8eef6")
add({ 0.035, 0.07, 0.035 }, { 0.32, 0.86, -0.1 }, "ffffff")
limbs("Leg", { 0.11, 0.17, 0 })
pair({ 0.12, 0.1, 0.13 }, { 0.115, 0.11, 0 }, CLOUD_DEEP)
pair({ 0.15, 0.06, 0.2 }, { 0.115, 0.03, -0.025 }, GOLD)
finish("Puffguard", "Parade", "f7f9fd")

-- ===== Éclaireur du vent : messager mince, masque d'oiseau, ailettes aux chevilles, long foulard =====
local SKY, SKY_LIGHT, SKY_DARK = "5fb4ec", "a5dbfa", "3a80c0"
add({ 0.2, 0.22, 0.14 }, { 0, 0.56, 0 }, SKY)
add({ 0.15, 0.1, 0.12 }, { 0, 0.42, 0 }, SKY_DARK)
add({ 0.12, 0.16, 0.02 }, { 0, 0.57, -0.075 }, CLOUD)
add({ 0.05, 0.05, 0.02 }, { 0, 0.6, -0.086 }, GOLD_LIGHT, { rot = { 0, 0, 45 } })
add({ 0.21, 0.035, 0.15 }, { 0, 0.465, 0 }, GOLD)
pair({ 0.08, 0.05, 0.13 }, { 0.12, 0.665, 0 }, GOLD)
-- Sacoche de messager
add({ 0.05, 0.1, 0.12 }, { -0.13, 0.42, 0.02 }, "9a6a3c")
add({ 0.03, 0.3, 0.02 }, { 0.01, 0.56, -0.088 }, "9a6a3c", { rot = { 0, 0, -38 } })
limb("Head", { 0, 0.69, 0 })
add({ 0.2, 0.18, 0.2 }, { 0, 0.8, 0 }, SKY_DARK)
add({ 0.18, 0.15, 0.04 }, { 0, 0.8, -0.11 }, "f4f1e6")
add({ 0.09, 0.07, 0.09 }, { 0, 0.775, -0.16 }, GOLD)
add({ 0.05, 0.05, 0.08 }, { 0, 0.755, -0.23 }, GOLD_DARK, { rot = { -18, 0, 0 } })
pair({ 0.045, 0.045, 0.02 }, { 0.055, 0.825, -0.134 }, VISOR)
pair({ 0.026, 0.026, 0.02 }, { 0.055, 0.825, -0.14 }, LIGHT, NEON)
add({ 0.05, 0.07, 0.2 }, { 0, 0.915, 0.02 }, SKY_LIGHT, { rot = { -20, 0, 0 } })
add({ 0.04, 0.05, 0.14 }, { 0, 0.955, 0.1 }, CLOUD, { rot = { -20, 0, 0 } })
pair({ 0.025, 0.08, 0.15 }, { 0.115, 0.85, 0.05 }, CLOUD, { rot = { -24, 0, 0 } })
pair({ 0.02, 0.05, 0.1 }, { 0.12, 0.89, 0.13 }, SKY_LIGHT, { rot = { -24, 0, 0 } })
limb("Scarf", { 0, 0.68, 0.05 })
add({ 0.21, 0.06, 0.18 }, { 0, 0.69, 0 }, "f6f2ff")
for i = 0, 5 do
	add(
		{ 0.13 - i * 0.012, 0.045, 0.115 },
		{ 0.03 + math.sin(i * 1.2) * 0.02, 0.68 + math.sin(i * 1.4) * 0.02, 0.12 + i * 0.105 },
		if i % 2 == 0 then CLOUD else SKY_LIGHT
	)
end
limbs("Arm", { 0.13, 0.65, 0 })
pair({ 0.07, 0.17, 0.09 }, { 0.15, 0.57, 0 }, SKY, { rot = { 0, 0, 10 } })
pair({ 0.075, 0.14, 0.09 }, { 0.17, 0.43, -0.02 }, SKY_LIGHT)
pair({ 0.085, 0.04, 0.1 }, { 0.17, 0.49, -0.015 }, GOLD)
pair({ 0.06, 0.06, 0.07 }, { 0.17, 0.33, -0.03 }, SKY_DARK)
limbs("Leg", { 0.06, 0.4, 0 })
pair({ 0.085, 0.18, 0.1 }, { 0.065, 0.31, 0 }, SKY_DARK)
pair({ 0.07, 0.17, 0.08 }, { 0.065, 0.15, 0 }, CLOUD)
pair({ 0.085, 0.05, 0.16 }, { 0.065, 0.025, -0.03 }, GOLD)
pair({ 0.02, 0.07, 0.12 }, { 0.115, 0.12, 0.06 }, CLOUD, { rot = { -30, 0, 0 } })
pair({ 0.02, 0.045, 0.09 }, { 0.12, 0.165, 0.12 }, SKY_LIGHT, { rot = { -30, 0, 0 } })
finish("WindScout", "Tiptoe", "a5dbfa")

-- ===== Bouclier d'or : sentinelle de marbre et d'or, bouclier rond au soleil =====
local MARBLE, MARBLE_SHADE = "ece8e0", "cfc8bc"
add({ 0.42, 0.32, 0.28 }, { 0, 0.52, 0.05 }, MARBLE)
add({ 0.5, 0.14, 0.33 }, { 0, 0.68, 0.04 }, GOLD)
add({ 0.38, 0.09, 0.27 }, { 0, 0.34, 0.05 }, GOLD_DARK)
add({ 0.3, 0.22, 0.03 }, { 0, 0.52, 0.2 }, GOLD)
add({ 0.13, 0.13, 0.03 }, { 0, 0.52, 0.215 }, GOLD_LIGHT, { rot = { 0, 0, 45 } })
pair({ 0.03, 0.2, 0.03 }, { 0.12, 0.52, 0.215 }, GOLD_LIGHT)
for i = -1, 1 do
	add({ 0.11, 0.15, 0.03 }, { i * 0.125, 0.26, -0.09 }, if i == 0 then GOLD else MARBLE_SHADE)
	add({ 0.11, 0.15, 0.03 }, { i * 0.125, 0.26, 0.19 }, if i == 0 then GOLD else MARBLE_SHADE)
end
limb("Head", { 0, 0.76, 0 })
add({ 0.22, 0.17, 0.22 }, { 0, 0.835, -0.02 }, GOLD)
add({ 0.18, 0.05, 0.18 }, { 0, 0.935, -0.02 }, GOLD_LIGHT)
add({ 0.17, 0.045, 0.02 }, { 0, 0.85, -0.134 }, VISOR)
add({ 0.13, 0.025, 0.02 }, { 0, 0.85, -0.14 }, LIGHT, NEON)
add({ 0.03, 0.1, 0.02 }, { 0, 0.8, -0.135 }, VISOR)
add({ 0.04, 0.09, 0.26 }, { 0, 0.97, 0.01 }, MARBLE)
pair({ 0.035, 0.13, 0.12 }, { 0.125, 0.85, -0.01 }, GOLD_DARK)
limbs("Arm", { 0.29, 0.7, 0.02 })
pair({ 0.18, 0.15, 0.25 }, { 0.34, 0.71, 0.02 }, GOLD_LIGHT)
pair({ 0.14, 0.05, 0.19 }, { 0.34, 0.81, 0.02 }, GOLD)
pair({ 0.13, 0.2, 0.17 }, { 0.35, 0.54, -0.02 }, MARBLE, { rot = { 25, 0, 0 } })
pair({ 0.15, 0.2, 0.18 }, { 0.34, 0.44, -0.16 }, GOLD, { rot = { 60, 0, 0 } })
limbs("Leg", { 0.13, 0.32, 0.05 })
pair({ 0.16, 0.18, 0.18 }, { 0.13, 0.24, 0.05 }, MARBLE)
pair({ 0.18, 0.12, 0.2 }, { 0.13, 0.12, 0.04 }, GOLD)
pair({ 0.19, 0.06, 0.27 }, { 0.13, 0.03, 0.01 }, GOLD_DARK)
limb(nil)
-- Bouclier : disque (trois boîtes croisées), couronne, soleil lumineux à huit rayons
local SHIELD_Z, SHIELD_Y = -0.31, 0.45
local function plate(size: { number }, offset: { number }, color: string, neon: boolean?, rz: number?)
	add(size, offset, color, { shield = true, neon = neon, rot = if rz then { 0, 0, rz } else nil })
end
for i = 0, 3 do
	plate({ 0.29, 0.7, 0.05 + i * 0.002 }, { 0, SHIELD_Y, SHIELD_Z }, GOLD_DARK, nil, i * 45)
	plate({ 0.24, 0.6, 0.074 + i * 0.002 }, { 0, SHIELD_Y, SHIELD_Z }, GOLD, nil, i * 45)
end
for i = 0, 7 do
	local a = math.rad(i * 45)
	local x, y = -math.sin(a), math.cos(a)
	plate({ 0.05, 0.12, 0.02 }, { x * 0.2, SHIELD_Y + y * 0.2, SHIELD_Z - 0.046 }, "fff0b0", true, i * 45)
	plate({ 0.045, 0.045, 0.02 }, { x * 0.315, SHIELD_Y + y * 0.315, SHIELD_Z - 0.036 }, GOLD_LIGHT, nil, i * 45)
end
plate({ 0.19, 0.19, 0.03 }, { 0, SHIELD_Y, SHIELD_Z - 0.044 }, GOLD_LIGHT)
plate({ 0.19, 0.19, 0.032 }, { 0, SHIELD_Y, SHIELD_Z - 0.044 }, GOLD_LIGHT, nil, 45)
plate({ 0.11, 0.11, 0.03 }, { 0, SHIELD_Y, SHIELD_Z - 0.056 }, "fff6cc", true, 45)
finish("GoldShield", "Haul", "f8d568")

-- ===== Brumeux : armure vide, pièces flottant autour de la brume, cape de nuage =====
local PEARL, PEARL_LIGHT, PEARL_DARK, MIST = "a9b2c4", "d2d9e6", "76809a", "cfe4f4"
add({ 0.15, 0.36, 0.13 }, { 0, 0.5, 0 }, MIST, { alpha = 0.45 })
add({ 0.09, 0.09, 0.09 }, { 0, 0.55, 0 }, LIGHT, NEON)
-- Plastron en deux moitiés, écartées du vide
pair({ 0.14, 0.2, 0.05 }, { 0.085, 0.58, -0.1 }, PEARL, { rot = { 0, -14, 0 } })
pair({ 0.08, 0.1, 0.02 }, { 0.09, 0.59, -0.132 }, PEARL_LIGHT, { rot = { 0, -14, 0 } })
add({ 0.27, 0.2, 0.05 }, { 0, 0.58, 0.1 }, PEARL_DARK)
add({ 0.2, 0.06, 0.18 }, { 0, 0.42, 0 }, PEARL_DARK)
pair({ 0.09, 0.12, 0.04 }, { 0.08, 0.34, -0.08 }, PEARL, { rot = { 10, 0, -6 } })
pair({ 0.09, 0.12, 0.04 }, { 0.08, 0.34, 0.08 }, PEARL_DARK, { rot = { -10, 0, -6 } })
-- Traîne de brume à la place des jambes
add({ 0.2, 0.12, 0.18 }, { 0, 0.25, 0.01 }, MIST, { alpha = 0.35 })
add({ 0.14, 0.1, 0.13 }, { 0.02, 0.15, 0.04 }, MIST, { alpha = 0.5 })
add({ 0.08, 0.08, 0.08 }, { -0.02, 0.07, 0.08 }, MIST, { alpha = 0.65 })
limb("Head", { 0, 0.72, 0 })
add({ 0.2, 0.06, 0.2 }, { 0, 0.93, 0 }, PEARL)
add({ 0.2, 0.15, 0.04 }, { 0, 0.83, 0.09 }, PEARL_DARK)
pair({ 0.04, 0.17, 0.18 }, { 0.095, 0.83, 0 }, PEARL)
pair({ 0.06, 0.07, 0.03 }, { 0.06, 0.765, -0.095 }, PEARL_LIGHT)
add({ 0.2, 0.05, 0.03 }, { 0, 0.895, -0.095 }, PEARL_LIGHT)
add({ 0.15, 0.13, 0.13 }, { 0, 0.83, 0 }, VISOR)
pair({ 0.04, 0.03, 0.02 }, { 0.04, 0.84, -0.072 }, LIGHT, NEON)
add({ 0.04, 0.09, 0.2 }, { 0, 0.965, 0.03 }, CLOUD)
add({ 0.05, 0.05, 0.12 }, { 0, 0.945, 0.17 }, CLOUD_SHADE)
limb("Cape", { 0, 0.68, 0.13 })
for i = 0, 3 do
	add(
		{ 0.3 + i * 0.045, 0.13, 0.05 },
		{ 0, 0.62 - i * 0.12, 0.17 + i * 0.03 },
		if i % 2 == 0 then CLOUD else CLOUD_SHADE
	)
	pair({ 0.08, 0.08, 0.07 }, { 0.14 + i * 0.022, 0.6 - i * 0.12, 0.18 + i * 0.03 }, CLOUD)
end
for i = -2, 2 do
	add({ 0.085, 0.07 + (i % 2) * 0.05, 0.06 }, { i * 0.09, 0.18 - (i % 2) * 0.02, 0.27 }, CLOUD)
end
limbs("Arm", { 0.24, 0.66, 0 })
pair({ 0.15, 0.1, 0.18 }, { 0.255, 0.68, 0 }, PEARL_LIGHT, { rot = { 0, 0, -14 } })
pair({ 0.11, 0.05, 0.14 }, { 0.26, 0.6, 0 }, PEARL)
pair({ 0.06, 0.1, 0.06 }, { 0.27, 0.51, -0.01 }, MIST, { alpha = 0.45 })
pair({ 0.11, 0.13, 0.12 }, { 0.28, 0.4, -0.03 }, PEARL)
pair({ 0.12, 0.03, 0.13 }, { 0.28, 0.46, -0.03 }, GOLD)
pair({ 0.09, 0.09, 0.1 }, { 0.285, 0.27, -0.06 }, PEARL_DARK)
finish("Mistling", "Hover", "d2d9e6")

-- ===== Carillonneur : prêtre en longue robe, arche à trois cloches sur les épaules =====
local IVORY, IVORY_SHADE, ROSE, ROSE_LIGHT = "f3ead6", "d9cbb0", "d8849a", "f0b4c2"
step(0.42, 0.34, 0, 0.14, 0, IVORY, nil, 0.05)
step(0.36, 0.29, 0.14, 0.32, 0, IVORY, nil, 0.05)
step(0.3, 0.24, 0.32, 0.54, 0, IVORY, nil, 0.04)
add({ 0.43, 0.035, 0.26 }, { 0, 0.03, 0 }, GOLD)
add({ 0.33, 0.035, 0.352 }, { 0, 0.032, 0 }, GOLD)
add({ 0.1, 0.5, 0.02 }, { 0, 0.28, -0.166 }, ROSE, { rot = { -6, 0, 0 } })
for i = 0, 2 do
	add({ 0.045, 0.045, 0.02 }, { 0, 0.14 + i * 0.12, -0.186 + i * 0.012 }, GOLD_LIGHT, { rot = { 0, 0, 45 } })
end
pair({ 0.05, 0.4, 0.02 }, { 0.1, 0.27, 0.15 }, IVORY_SHADE, { rot = { 6, 0, 0 } })
add({ 0.36, 0.09, 0.28 }, { 0, 0.55, 0 }, ROSE)
add({ 0.28, 0.05, 0.22 }, { 0, 0.605, 0 }, ROSE_LIGHT)
-- Mains jointes devant
pair({ 0.1, 0.13, 0.2 }, { 0.15, 0.44, -0.09 }, IVORY_SHADE, { rot = { 20, 28, 0 } })
pair({ 0.11, 0.05, 0.07 }, { 0.095, 0.42, -0.18 }, ROSE, { rot = { 0, 28, 0 } })
add({ 0.07, 0.1, 0.07 }, { 0, 0.45, -0.22 }, GOLD)
-- Arche portée sur les épaules
pair({ 0.05, 0.36, 0.06 }, { 0.3, 0.72, 0.03 }, GOLD)
pair({ 0.14, 0.05, 0.08 }, { 0.225, 0.57, 0.03 }, GOLD_DARK)
pair({ 0.07, 0.04, 0.08 }, { 0.3, 0.55, 0.03 }, GOLD_LIGHT)
pair({ 0.14, 0.05, 0.06 }, { 0.245, 0.92, 0.03 }, GOLD, { rot = { 0, 0, -24 } })
add({ 0.4, 0.05, 0.06 }, { 0, 0.955, 0.03 }, GOLD)
add({ 0.1, 0.045, 0.08 }, { 0, 0.98, 0.03 }, GOLD_LIGHT)
limb("Head", { 0, 0.61, 0 })
add({ 0.17, 0.16, 0.17 }, { 0, 0.69, -0.03 }, IVORY)
add({ 0.13, 0.1, 0.02 }, { 0, 0.685, -0.12 }, VISOR)
pair({ 0.03, 0.03, 0.02 }, { 0.033, 0.69, -0.127 }, "ffd9a0", NEON)
add({ 0.19, 0.03, 0.19 }, { 0, 0.765, -0.03 }, GOLD)
pair({ 0.03, 0.14, 0.13 }, { 0.095, 0.68, 0 }, ROSE)
limbs("Bell", { 0.2, 0.91, 0.03 })
pair({ 0.025, 0.05, 0.025 }, { 0.2, 0.89, 0.03 }, GOLD_DARK)
pair({ 0.07, 0.05, 0.07 }, { 0.2, 0.855, 0.03 }, GOLD_LIGHT)
pair({ 0.1, 0.07, 0.1 }, { 0.2, 0.805, 0.03 }, GOLD)
pair({ 0.13, 0.025, 0.13 }, { 0.2, 0.76, 0.03 }, GOLD_LIGHT)
pair({ 0.035, 0.035, 0.035 }, { 0.2, 0.735, 0.03 }, "fff0b0", NEON)
limb("BellC", { 0, 0.94, 0.03 })
add({ 0.025, 0.035, 0.025 }, { 0, 0.925, 0.03 }, GOLD_DARK)
add({ 0.08, 0.04, 0.08 }, { 0, 0.895, 0.03 }, GOLD_LIGHT)
add({ 0.12, 0.06, 0.12 }, { 0, 0.85, 0.03 }, GOLD)
add({ 0.15, 0.025, 0.15 }, { 0, 0.81, 0.03 }, GOLD_LIGHT)
finish("Chimer", "Toll", "f0b4c2")

-- ===== Archonte de l'orage (boss) : juge en armure d'or sombre, quatre bras, porté par un nuage noir =====
local BRONZE, BRONZE_LIGHT, BRONZE_DARK, STORM, STORM_LIGHT, BOLT =
	"8a6420", "c0923a", "5c4016", "3a3f55", "555c78", "a8ecff"
add({ 0.26, 0.2, 0.18 }, { 0, 0.56, 0 }, BRONZE)
add({ 0.34, 0.09, 0.22 }, { 0, 0.67, 0 }, BRONZE_LIGHT)
add({ 0.2, 0.1, 0.15 }, { 0, 0.42, 0 }, BRONZE_DARK)
pair({ 0.1, 0.1, 0.03 }, { 0.065, 0.6, -0.1 }, BRONZE_LIGHT, { rot = { 0, 0, -8 } })
add({ 0.07, 0.07, 0.03 }, { 0, 0.55, -0.105 }, BOLT, { neon = true, rot = { 0, 0, 45 } })
add({ 0.24, 0.03, 0.18 }, { 0, 0.475, 0 }, "f0e6cc")
add({ 0.09, 0.2, 0.02 }, { 0, 0.35, -0.095 }, "f0e6cc", { rot = { -8, 0, 0 } })
pair({ 0.08, 0.16, 0.04 }, { 0.09, 0.35, -0.07 }, BRONZE, { rot = { -10, 0, -12 } })
pair({ 0.08, 0.16, 0.04 }, { 0.09, 0.35, 0.08 }, BRONZE_DARK, { rot = { 10, 0, -12 } })
add({ 0.2, 0.16, 0.03 }, { 0, 0.58, 0.1 }, BRONZE_LIGHT)
-- Nuage d'orage
limb("Cloud", { 0, 0.2, 0 })
add({ 0.44, 0.13, 0.36 }, { 0, 0.2, 0.01 }, STORM)
add({ 0.56, 0.08, 0.28 }, { 0, 0.17, 0.02 }, STORM)
add({ 0.32, 0.08, 0.28 }, { 0, 0.09, 0.02 }, "2b2f42")
for _, p in
	{
		{ 0.2, 0.25, -0.1, 0.16 },
		{ -0.19, 0.24, -0.12, 0.18 },
		{ 0.24, 0.23, 0.12, 0.17 },
		{ -0.23, 0.25, 0.13, 0.15 },
		{ 0.02, 0.22, -0.18, 0.15 },
		{ 0.03, 0.24, 0.19, 0.18 },
		{ -0.29, 0.17, 0, 0.12 },
		{ 0.3, 0.16, -0.01, 0.12 },
	}
do
	add({ p[4], p[4] * 0.75, p[4] }, { p[1], p[2], p[3] }, STORM_LIGHT)
end
for _, p in { { 0.14, 0.06, -0.12, 1 }, { -0.16, 0.05, 0.03, -1 }, { 0.06, 0.05, 0.12, 1 } } do
	add({ 0.03, 0.08, 0.03 }, { p[1], p[2] + 0.02, p[3] }, BOLT, { neon = true, rot = { 0, 0, 28 * p[4] } })
	add({ 0.025, 0.06, 0.025 }, { p[1], p[2] - 0.028, p[3] }, BOLT, { neon = true, rot = { 0, 0, -28 * p[4] } })
end
limb("Head", { 0, 0.72, 0 })
add({ 0.13, 0.14, 0.14 }, { 0, 0.8, -0.01 }, BRONZE)
add({ 0.15, 0.03, 0.16 }, { 0, 0.875, -0.01 }, BRONZE_LIGHT)
add({ 0.09, 0.1, 0.02 }, { 0, 0.795, -0.084 }, "14182a")
pair({ 0.028, 0.02, 0.02 }, { 0.024, 0.81, -0.092 }, BOLT, NEON)
add({ 0.02, 0.12, 0.03 }, { 0, 0.8, -0.092 }, BRONZE_LIGHT)
spike({ 0, 0.885, -0.03 }, 0, 0, 0.035, 0.1, BRONZE_LIGHT, "fff0b0")
spike({ 0.055, 0.88, -0.02 }, 0, -18, 0.03, 0.08, BRONZE_LIGHT, "fff0b0")
spike({ -0.055, 0.88, -0.02 }, 0, 18, 0.03, 0.08, BRONZE_LIGHT, "fff0b0")
-- Disque solaire brisé : douze segments, deux manquants, un décroché
limb("Disc", { 0, 0.8, 0.12 })
add({ 0.05, 0.05, 0.03 }, { 0, 0.8, 0.12 }, BRONZE_DARK)
for i = 0, 11 do
	if i ~= 2 and i ~= 7 then
		local a = math.rad(i * 30)
		local r = if i == 3 then 0.21 else 0.18
		add(
			{ 0.092, 0.035, 0.03 },
			{ -math.sin(a) * r, 0.8 + math.cos(a) * r, 0.12 },
			if i % 2 == 0 then GOLD_LIGHT else BRONZE_LIGHT,
			{ rot = { 0, 0, i * 30 } }
		)
		if i % 2 == 0 then
			add(
				{ 0.03, 0.07, 0.025 },
				{ -math.sin(a) * (r + 0.05), 0.8 + math.cos(a) * (r + 0.05), 0.12 },
				"fff0b0",
				{ neon = true, rot = { 0, 0, i * 30 } }
			)
		end
	end
end
limbs("Arm", { 0.17, 0.67, 0 })
pair({ 0.13, 0.09, 0.16 }, { 0.215, 0.69, 0 }, BRONZE_LIGHT, { rot = { 0, 0, 12 } })
pair({ 0.08, 0.13, 0.09 }, { 0.255, 0.6, -0.01 }, BRONZE_DARK, { rot = { 0, 0, 24 } })
pair({ 0.09, 0.12, 0.1 }, { 0.3, 0.5, -0.05 }, BRONZE, { rot = { 25, 0, 14 } })
pair({ 0.07, 0.07, 0.08 }, { 0.32, 0.42, -0.09 }, "f0e6cc")
-- Éclairs tenus comme des lances
pair({ 0.035, 0.2, 0.035 }, { 0.335, 0.34, -0.1 }, BOLT, { neon = true, rot = { 0, 0, 14 } })
pair({ 0.035, 0.2, 0.035 }, { 0.335, 0.51, -0.1 }, "e6fbff", { neon = true, rot = { 0, 0, -14 } })
pair({ 0.035, 0.2, 0.035 }, { 0.335, 0.68, -0.1 }, BOLT, { neon = true, rot = { 0, 0, 14 } })
pair({ 0.07, 0.025, 0.035 }, { 0.335, 0.425, -0.1 }, BOLT, NEON)
pair({ 0.07, 0.025, 0.035 }, { 0.335, 0.595, -0.1 }, BOLT, NEON)
pair({ 0.06, 0.06, 0.03 }, { 0.31, 0.8, -0.1 }, "e6fbff", { neon = true, rot = { 0, 0, 45 } })
limbs("Low", { 0.13, 0.56, 0 })
pair({ 0.07, 0.13, 0.08 }, { 0.165, 0.49, -0.03 }, BRONZE_DARK, { rot = { 25, 0, 20 } })
pair({ 0.07, 0.07, 0.15 }, { 0.17, 0.42, -0.12 }, BRONZE, { rot = { 14, 24, 0 } })
pair({ 0.06, 0.03, 0.07 }, { 0.14, 0.445, -0.21 }, "f0e6cc")
pair({ 0.045, 0.045, 0.045 }, { 0.14, 0.49, -0.21 }, BOLT, { neon = true, rot = { 45, 0, 45 } })
finish("StormArchon", "Archon", "a8ecff")

return table.freeze({ MODELS = table.freeze(MODELS) })
