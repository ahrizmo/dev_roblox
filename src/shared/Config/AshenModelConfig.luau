--!strict
-- Modèles voxel des Cendreux du champ de bataille (vagues 61 à 80), restes de la forge du Volcan maudit : charbon, scories
-- et fissures de braise. Conception d'après docs/monster-descriptions.md. Unités et repère : voir EnemyModelKit.
-- Démarches : Modules/EnemyGait (Kindle, Blaze, Haul, Ashwalk, Waddle, Forge).
-- Module PUR (aucune API Roblox) : chargé par les tests Lune.

local EnemyModelKit = require(script.Parent.EnemyModelKit)

local MODELS: { [string]: EnemyModelKit.EnemyModel } = {}
local kit = EnemyModelKit.new(MODELS)
local add, pair, spike, step, limb, limbs, finish =
	kit.add, kit.pair, kit.spike, kit.step, kit.limb, kit.limbs, kit.finish

local NEON: EnemyModelKit.Options = { neon = true }
local COAL, COAL_LIGHT, COAL_DARK = "2a2628", "413a3b", "1b181a"
local EMBER, FLAME, YELLOW = "ff6a1c", "ff9a2a", "ffd75a"

-- Flamme en escalier : quatre étages de plus en plus clairs, `h` de haut
local function flame(x: number, y: number, z: number, w: number, h: number)
	add({ w, h * 0.34, w }, { x, y + h * 0.17, z }, EMBER, NEON)
	add({ w * 0.74, h * 0.3, w * 0.74 }, { x + w * 0.1, y + h * 0.45, z }, FLAME, NEON)
	add({ w * 0.48, h * 0.26, w * 0.48 }, { x - w * 0.06, y + h * 0.7, z }, FLAME, NEON)
	add({ w * 0.24, h * 0.2, w * 0.24 }, { x + w * 0.05, y + h * 0.9, z }, YELLOW, NEON)
end

-- ===== Tisonnet : morceau de charbon à petites jambes, flamme de bougie sur la tête =====
step(0.56, 0.48, 0.18, 0.62, 0, COAL, nil, 0.06)
step(0.44, 0.38, 0.62, 0.7, 0, COAL_LIGHT, nil, 0.05)
add({ 0.44, 0.05, 0.36 }, { 0, 0.165, 0 }, COAL_DARK)
for _, p in { { 0.2, 0.3, 0.13, 0.1 }, { -0.19, 0.25, 0.12, 0.08 }, { -0.21, 0.56, 0.09, 0.08 } } do
	add({ p[3], p[4], 0.02 }, { p[1], p[2], -0.242 }, COAL_LIGHT)
	add({ p[3], p[4], 0.02 }, { -p[1], p[2] + 0.08, 0.242 }, COAL_LIGHT)
end
-- Fissures de braise
add({ 0.03, 0.16, 0.02 }, { 0.12, 0.28, -0.244 }, EMBER, { neon = true, rot = { 0, 0, 24 } })
add({ 0.1, 0.03, 0.02 }, { 0.06, 0.22, -0.244 }, EMBER, { neon = true, rot = { 0, 0, -18 } })
add({ 0.03, 0.2, 0.02 }, { -0.08, 0.42, 0.244 }, EMBER, { neon = true, rot = { 0, 0, -28 } })
add({ 0.12, 0.03, 0.02 }, { 0.01, 0.34, 0.244 }, EMBER, { neon = true, rot = { 0, 0, 20 } })
pair({ 0.02, 0.03, 0.14 }, { 0.281, 0.34, 0.04 }, EMBER, { neon = true, rot = { 22, 0, 0 } })
-- Grands yeux ronds, bouche timide
pair({ 0.15, 0.17, 0.02 }, { 0.12, 0.47, -0.246 }, COAL_DARK)
pair({ 0.11, 0.13, 0.02 }, { 0.12, 0.47, -0.254 }, FLAME, NEON)
pair({ 0.045, 0.06, 0.02 }, { 0.1, 0.48, -0.262 }, "fff0c0", NEON)
add({ 0.09, 0.025, 0.02 }, { -0.02, 0.36, -0.246 }, COAL_DARK)
limb("Flame", { 0, 0.7, 0 })
add({ 0.035, 0.07, 0.035 }, { 0, 0.72, 0 }, COAL_DARK)
flame(0, 0.735, 0, 0.17, 0.27)
limbs("Arm", { 0.27, 0.42, 0 })
pair({ 0.09, 0.17, 0.1 }, { 0.315, 0.35, 0 }, COAL_LIGHT, { rot = { 0, 0, 18 } })
pair({ 0.1, 0.09, 0.11 }, { 0.345, 0.25, -0.01 }, COAL)
limbs("Leg", { 0.13, 0.2, 0 })
pair({ 0.12, 0.13, 0.13 }, { 0.13, 0.12, 0 }, COAL_LIGHT)
pair({ 0.15, 0.06, 0.2 }, { 0.13, 0.03, -0.025 }, COAL_DARK)
finish("Emberling", "Kindle", "ff9a2a")

-- ===== Flammèche : coureur maigre tout en flammes, sourire inquiet =====
local FIRE_DARK, FIRE_RED = "b8330e", "e04a14"
add({ 0.2, 0.26, 0.15 }, { 0, 0.52, 0 }, FIRE_RED)
add({ 0.13, 0.18, 0.02 }, { 0, 0.53, -0.08 }, FLAME, NEON)
add({ 0.07, 0.1, 0.02 }, { 0, 0.52, -0.088 }, YELLOW, NEON)
add({ 0.17, 0.08, 0.13 }, { 0, 0.37, 0 }, FIRE_DARK)
pair({ 0.07, 0.07, 0.13 }, { 0.12, 0.64, 0 }, FIRE_RED, { rot = { 0, 0, -14 } })
limb("Head", { 0, 0.66, 0 })
add({ 0.25, 0.2, 0.23 }, { 0, 0.76, -0.01 }, "f0621c")
add({ 0.21, 0.13, 0.02 }, { 0, 0.745, -0.13 }, "ffb040")
pair({ 0.06, 0.075, 0.02 }, { 0.055, 0.775, -0.138 }, COAL_DARK)
pair({ 0.02, 0.025, 0.02 }, { 0.045, 0.79, -0.146 }, "ffffff")
pair({ 0.065, 0.02, 0.02 }, { 0.06, 0.835, -0.138 }, FIRE_DARK, { rot = { 0, 0, -20 } })
-- Sourire de travers
for i = -2, 2 do
	add({ 0.03, 0.022, 0.02 }, { i * 0.028, 0.71 + (i % 2) * 0.014, -0.138 }, FIRE_DARK)
end
limb("Flame", { 0, 0.84, 0.02 })
flame(0, 0.83, 0.02, 0.2, 0.17)
for _, side in { 1, -1 } do
	add({ 0.08, 0.12, 0.1 }, { side * 0.1, 0.87, 0.05 }, EMBER, { neon = true, rot = { 25, 0, -side * 14 } })
	add({ 0.045, 0.08, 0.06 }, { side * 0.12, 0.945, 0.09 }, FLAME, { neon = true, rot = { 25, 0, -side * 14 } })
end
-- Traîne de feu dans le dos, en marches
add({ 0.17, 0.12, 0.12 }, { 0, 0.8, 0.16 }, EMBER, NEON)
add({ 0.13, 0.1, 0.12 }, { 0.01, 0.84, 0.26 }, FLAME, NEON)
add({ 0.08, 0.07, 0.1 }, { -0.01, 0.88, 0.35 }, YELLOW, NEON)
limb("Trail", { 0, 0.55, 0.08 })
add({ 0.16, 0.2, 0.1 }, { 0, 0.52, 0.11 }, EMBER, NEON)
add({ 0.12, 0.14, 0.12 }, { 0.01, 0.52, 0.21 }, FLAME, NEON)
add({ 0.07, 0.09, 0.11 }, { -0.01, 0.55, 0.31 }, YELLOW, NEON)
limbs("Arm", { 0.13, 0.62, 0 })
pair({ 0.07, 0.17, 0.08 }, { 0.155, 0.54, 0 }, FIRE_RED, { rot = { 0, 0, 12 } })
pair({ 0.075, 0.16, 0.085 }, { 0.175, 0.39, 0 }, "f0621c")
pair({ 0.1, 0.09, 0.1 }, { 0.18, 0.28, 0 }, FLAME, NEON)
pair({ 0.06, 0.07, 0.07 }, { 0.185, 0.21, 0.01 }, YELLOW, NEON)
limbs("Leg", { 0.06, 0.36, 0 })
pair({ 0.08, 0.18, 0.09 }, { 0.065, 0.27, 0 }, FIRE_DARK)
pair({ 0.07, 0.14, 0.08 }, { 0.065, 0.12, 0 }, FIRE_RED)
pair({ 0.1, 0.05, 0.17 }, { 0.065, 0.025, -0.03 }, FLAME, NEON)
finish("Flamelet", "Blaze", "ff6a1c")

-- ===== Scorion : guerrier trapu derrière une porte de fourneau en fonte =====
local IRON, IRON_LIGHT, IRON_DARK, RIVET = "56565e", "74747e", "393940", "9a9aa4"
add({ 0.46, 0.32, 0.32 }, { 0, 0.5, 0.05 }, IRON_DARK)
add({ 0.54, 0.16, 0.36 }, { 0, 0.67, 0.04 }, IRON)
add({ 0.42, 0.09, 0.3 }, { 0, 0.33, 0.05 }, COAL)
add({ 0.36, 0.2, 0.04 }, { 0, 0.55, 0.225 }, IRON)
add({ 0.22, 0.03, 0.02 }, { 0, 0.58, 0.25 }, EMBER, NEON)
add({ 0.22, 0.03, 0.02 }, { 0, 0.52, 0.25 }, EMBER, NEON)
pair({ 0.02, 0.18, 0.02 }, { 0.2, 0.46, 0.218 }, EMBER, { neon = true, rot = { 0, 0, 14 } })
limb("Head", { 0, 0.76, -0.02 })
add({ 0.27, 0.2, 0.26 }, { 0, 0.84, -0.05 }, IRON)
add({ 0.31, 0.05, 0.3 }, { 0, 0.93, -0.05 }, IRON_LIGHT)
add({ 0.2, 0.04, 0.2 }, { 0, 0.97, -0.05 }, IRON)
add({ 0.21, 0.11, 0.02 }, { 0, 0.84, -0.185 }, EMBER, NEON)
for i = -2, 2 do
	add({ 0.018, 0.13, 0.03 }, { i * 0.048, 0.84, -0.194 }, IRON_DARK)
end
pair({ 0.05, 0.1, 0.12 }, { 0.155, 0.84, -0.04 }, IRON_DARK)
limbs("Arm", { 0.3, 0.7, 0.02 })
pair({ 0.18, 0.18, 0.26 }, { 0.35, 0.69, 0.02 }, IRON_LIGHT)
pair({ 0.13, 0.05, 0.2 }, { 0.35, 0.8, 0.02 }, IRON)
pair({ 0.14, 0.2, 0.18 }, { 0.36, 0.53, -0.04 }, COAL_LIGHT, { rot = { 25, 0, 0 } })
pair({ 0.15, 0.14, 0.22 }, { 0.35, 0.43, -0.18 }, IRON_DARK, { rot = { 60, 0, 0 } })
limbs("Leg", { 0.14, 0.32, 0.05 })
pair({ 0.18, 0.2, 0.2 }, { 0.14, 0.22, 0.05 }, COAL_LIGHT)
pair({ 0.21, 0.13, 0.27 }, { 0.14, 0.065, 0.02 }, IRON)
pair({ 0.21, 0.03, 0.02 }, { 0.14, 0.09, -0.12 }, RIVET)
limb(nil)
-- Porte : cadre, panneau, grille rougeoyante, poignée et rivets
local function door(size: { number }, offset: { number }, color: string, neon: boolean?)
	add(size, offset, color, { shield = true, neon = neon })
end
local DOOR = -0.33
door({ 0.68, 0.56, 0.07 }, { 0, 0.4, DOOR }, IRON_DARK)
door({ 0.54, 0.07, 0.07 }, { 0, 0.71, DOOR }, IRON_DARK)
door({ 0.36, 0.05, 0.07 }, { 0, 0.765, DOOR }, IRON_DARK)
for _, side in { 1, -1 } do
	door({ 0.06, 0.58, 0.09 }, { side * 0.32, 0.4, DOOR - 0.012 }, IRON_LIGHT)
	for i = 0, 3 do
		door({ 0.03, 0.03, 0.02 }, { side * 0.32, 0.19 + i * 0.14, DOOR - 0.064 }, RIVET)
	end
	door({ 0.1, 0.05, 0.04 }, { side * 0.39, 0.3 + (side + 1) * 0.12, DOOR }, IRON_DARK)
end
door({ 0.58, 0.06, 0.09 }, { 0, 0.14, DOOR - 0.012 }, IRON_LIGHT)
door({ 0.58, 0.06, 0.09 }, { 0, 0.66, DOOR - 0.012 }, IRON_LIGHT)
door({ 0.4, 0.2, 0.02 }, { 0, 0.48, DOOR - 0.04 }, EMBER, true)
door({ 0.3, 0.06, 0.02 }, { 0, 0.42, DOOR - 0.046 }, YELLOW, true)
for i = -3, 3 do
	door({ 0.024, 0.22, 0.03 }, { i * 0.058, 0.48, DOOR - 0.056 }, IRON)
end
door({ 0.44, 0.03, 0.04 }, { 0, 0.36, DOOR - 0.05 }, IRON_LIGHT)
door({ 0.18, 0.04, 0.05 }, { 0.08, 0.26, DOOR - 0.06 }, RIVET)
finish("SlagGuard", "Haul", "74747e")

-- ===== Braise-morte : silhouette de cendre effritée, cœur rouge dans la poitrine =====
local ASH, ASH_LIGHT, ASH_DARK, HEART = "8d8884", "aaa5a0", "67625f", "ff2e1a"
add({ 0.26, 0.1, 0.17 }, { 0, 0.42, 0 }, ASH_DARK)
pair({ 0.1, 0.24, 0.18 }, { 0.12, 0.56, 0 }, ASH)
add({ 0.32, 0.07, 0.19 }, { 0, 0.675, 0 }, ASH_LIGHT)
add({ 0.15, 0.2, 0.05 }, { 0, 0.56, 0.065 }, ASH_DARK)
add({ 0.12, 0.13, 0.08 }, { 0, 0.56, -0.02 }, HEART, NEON)
add({ 0.06, 0.07, 0.03 }, { 0, 0.565, -0.07 }, "ffb070", NEON)
add({ 0.16, 0.022, 0.03 }, { 0, 0.62, -0.085 }, ASH_DARK, { rot = { 0, 0, 8 } })
add({ 0.16, 0.022, 0.03 }, { 0, 0.5, -0.085 }, ASH_DARK, { rot = { 0, 0, -8 } })
for _, p in { { 0.13, 0.6, 0.06 }, { -0.12, 0.5, 0.07 }, { -0.14, 0.62, 0.04 } } do
	add({ p[3], 0.04, 0.01 }, { p[1], p[2], -0.095 }, ASH_LIGHT)
	add({ p[3], 0.05, 0.01 }, { -p[1], p[2], 0.095 }, ASH_LIGHT)
end
-- Miettes qui se détachent de l'épaule
add({ 0.05, 0.05, 0.05 }, { -0.2, 0.75, 0.02 }, ASH, { rot = { 20, 10, 30 } })
add({ 0.03, 0.03, 0.03 }, { -0.25, 0.81, 0.04 }, ASH_LIGHT, { rot = { 40, 20, 10 } })
limb("Head", { 0, 0.7, 0 })
add({ 0.1, 0.05, 0.1 }, { 0, 0.72, 0 }, ASH_DARK)
add({ 0.23, 0.17, 0.22 }, { 0, 0.82, -0.02 }, ASH)
add({ 0.17, 0.07, 0.19 }, { 0.025, 0.935, -0.01 }, ASH_LIGHT)
add({ 0.08, 0.05, 0.1 }, { 0.055, 0.985, 0 }, ASH)
add({ 0.17, 0.05, 0.2 }, { 0, 0.725, -0.03 }, ASH_DARK)
pair({ 0.07, 0.055, 0.02 }, { 0.055, 0.83, -0.125 }, COAL_DARK)
pair({ 0.025, 0.02, 0.02 }, { 0.055, 0.822, -0.132 }, "a03a24", NEON)
pair({ 0.08, 0.025, 0.02 }, { 0.055, 0.868, -0.128 }, ASH_DARK, { rot = { 0, 0, -14 } })
add({ 0.018, 0.1, 0.02 }, { -0.085, 0.89, -0.124 }, HEART, { neon = true, rot = { 0, 0, 20 } })
limbs("Arm", { 0.19, 0.65, 0 })
pair({ 0.1, 0.18, 0.12 }, { 0.215, 0.57, 0 }, ASH)
pair({ 0.07, 0.03, 0.08 }, { 0.22, 0.465, 0 }, HEART, NEON)
pair({ 0.09, 0.16, 0.1 }, { 0.225, 0.37, -0.01 }, ASH_DARK)
pair({ 0.03, 0.08, 0.04 }, { 0.2, 0.26, -0.03 }, ASH)
pair({ 0.03, 0.06, 0.04 }, { 0.245, 0.27, -0.03 }, ASH_LIGHT)
limbs("Leg", { 0.08, 0.4, 0 })
pair({ 0.12, 0.17, 0.13 }, { 0.085, 0.3, 0 }, ASH)
pair({ 0.07, 0.03, 0.08 }, { 0.085, 0.205, 0 }, HEART, NEON)
pair({ 0.1, 0.14, 0.11 }, { 0.085, 0.12, 0 }, ASH_DARK)
pair({ 0.14, 0.06, 0.2 }, { 0.085, 0.03, -0.03 }, ASH)
finish("DeadEmber", "Ashwalk", "aaa5a0")

-- ===== Marmiteur : cuisinier de lave ventru, marmite débordante sur le dos =====
local LAVA_RED, LAVA_DARK, APRON, COPPER, COPPER_LIGHT = "a82c1c", "7a1e16", "d8c4a4", "8a5a3a", "b07a4c"
step(0.44, 0.38, 0.26, 0.56, -0.04, LAVA_RED, nil, 0.05)
step(0.36, 0.3, 0.56, 0.64, -0.03, LAVA_DARK, nil, 0.05)
-- Tablier brûlé
add({ 0.28, 0.27, 0.02 }, { 0, 0.4, -0.242 }, APRON)
add({ 0.18, 0.1, 0.02 }, { 0, 0.57, -0.19 }, APRON, { rot = { -14, 0, 0 } })
add({ 0.46, 0.03, 0.4 }, { 0, 0.46, -0.04 }, "8a7454")
for i = -2, 2 do
	add({ 0.05, 0.05 + (i % 2) * 0.03, 0.022 }, { i * 0.056, 0.265, -0.242 }, if i % 2 == 0 then "6a4a34" else APRON)
end
add({ 0.07, 0.06, 0.01 }, { 0.07, 0.4, -0.256 }, "6a4a34")
add({ 0.09, 0.03, 0.01 }, { -0.06, 0.34, -0.256 }, FLAME, NEON)
-- Marmite
add({ 0.36, 0.3, 0.3 }, { 0, 0.6, 0.3 }, COPPER)
add({ 0.42, 0.22, 0.24 }, { 0, 0.6, 0.3 }, COPPER)
add({ 0.28, 0.22, 0.36 }, { 0, 0.6, 0.3 }, COPPER)
add({ 0.26, 0.05, 0.24 }, { 0, 0.44, 0.3 }, "5e3c28")
add({ 0.42, 0.05, 0.36 }, { 0, 0.76, 0.3 }, COPPER_LIGHT)
add({ 0.34, 0.03, 0.28 }, { 0, 0.785, 0.3 }, EMBER, NEON)
add({ 0.13, 0.06, 0.12 }, { 0.06, 0.81, 0.27 }, FLAME, NEON)
add({ 0.08, 0.08, 0.08 }, { -0.09, 0.82, 0.34 }, YELLOW, NEON)
add({ 0.07, 0.2, 0.03 }, { 0.09, 0.69, 0.49 }, EMBER, NEON)
add({ 0.05, 0.13, 0.03 }, { -0.05, 0.72, 0.49 }, FLAME, NEON)
add({ 0.03, 0.14, 0.07 }, { -0.215, 0.7, 0.33 }, EMBER, NEON)
pair({ 0.06, 0.04, 0.1 }, { 0.235, 0.68, 0.24 }, "5e3c28")
pair({ 0.05, 0.34, 0.03 }, { 0.14, 0.5, -0.235 }, "5a3a28", { rot = { 0, 0, 8 } })
limb("Head", { 0, 0.64, -0.06 })
add({ 0.25, 0.17, 0.23 }, { 0, 0.725, -0.08 }, "c43a22")
add({ 0.29, 0.07, 0.14 }, { 0, 0.68, -0.12 }, LAVA_RED)
pair({ 0.05, 0.05, 0.02 }, { 0.06, 0.755, -0.202 }, YELLOW, NEON)
pair({ 0.08, 0.025, 0.03 }, { 0.06, 0.793, -0.202 }, COAL_DARK, { rot = { 0, 0, 12 } })
add({ 0.07, 0.05, 0.05 }, { 0, 0.72, -0.21 }, "e0563a")
add({ 0.17, 0.035, 0.03 }, { 0, 0.68, -0.2 }, COAL)
pair({ 0.05, 0.05, 0.03 }, { 0.09, 0.665, -0.2 }, COAL)
add({ 0.24, 0.07, 0.22 }, { 0, 0.835, -0.08 }, "e6dccb")
add({ 0.29, 0.1, 0.26 }, { 0.01, 0.91, -0.07 }, "f2eadc")
add({ 0.19, 0.05, 0.18 }, { 0.02, 0.975, -0.06 }, "e6dccb")
add({ 0.07, 0.05, 0.01 }, { -0.08, 0.92, -0.204 }, "6a4a34")
limbs("Arm", { 0.23, 0.55, -0.04 })
pair({ 0.12, 0.18, 0.14 }, { 0.265, 0.48, -0.05 }, LAVA_RED, { rot = { 0, 0, 14 } })
pair({ 0.12, 0.13, 0.14 }, { 0.29, 0.35, -0.08 }, "c43a22", { rot = { 25, 0, 0 } })
add({ 0.035, 0.42, 0.035 }, { 0.3, 0.47, -0.17 }, "5a3a28", { rot = { -8, 0, -6 } })
add({ 0.13, 0.08, 0.12 }, { 0.325, 0.71, -0.2 }, COPPER_LIGHT)
add({ 0.09, 0.03, 0.08 }, { 0.325, 0.755, -0.2 }, EMBER, NEON)
limbs("Leg", { 0.12, 0.27, -0.02 })
pair({ 0.15, 0.17, 0.17 }, { 0.12, 0.18, -0.02 }, LAVA_DARK)
pair({ 0.18, 0.09, 0.25 }, { 0.125, 0.045, -0.05 }, COAL)
finish("Cauldroner", "Waddle", "ff6a1c")

-- ===== Seigneur des scories (boss) : forgeron géant, haut-fourneau à la place du ventre, marteau-enclume =====
local BASALT, BASALT_LIGHT, BASALT_DARK = "332e32", "4b444a", "221e22"
add({ 0.38, 0.28, 0.28 }, { 0, 0.5, 0.02 }, BASALT)
add({ 0.46, 0.14, 0.32 }, { 0, 0.64, 0.02 }, BASALT_LIGHT)
add({ 0.34, 0.08, 0.25 }, { 0, 0.34, 0.02 }, BASALT_DARK)
pair({ 0.1, 0.12, 0.04 }, { 0.13, 0.64, -0.155 }, BASALT)
-- Fourneau : bouche de lave, cadre de fonte, portes ouvertes de chaque côté
add({ 0.24, 0.2, 0.02 }, { 0, 0.47, -0.125 }, COAL_DARK)
add({ 0.21, 0.13, 0.02 }, { 0, 0.445, -0.135 }, EMBER, NEON)
add({ 0.17, 0.06, 0.02 }, { 0, 0.415, -0.144 }, FLAME, NEON)
add({ 0.05, 0.1, 0.02 }, { 0.04, 0.47, -0.144 }, FLAME, NEON)
add({ 0.04, 0.07, 0.02 }, { -0.05, 0.455, -0.144 }, YELLOW, NEON)
add({ 0.29, 0.035, 0.05 }, { 0, 0.585, -0.135 }, IRON_LIGHT)
add({ 0.29, 0.035, 0.07 }, { 0, 0.36, -0.145 }, IRON_LIGHT)
pair({ 0.035, 0.22, 0.05 }, { 0.135, 0.47, -0.135 }, IRON)
pair({ 0.02, 0.2, 0.12 }, { 0.17, 0.47, -0.2 }, IRON_DARK, { rot = { 0, 24, 0 } })
pair({ 0.022, 0.03, 0.08 }, { 0.18, 0.47, -0.205 }, RIVET, { rot = { 0, 24, 0 } })
-- Dos : plaques et veines de lave
for _, p in { { 0.1, 0.62, 0.15, 0.1 }, { -0.1, 0.62, 0.15, 0.1 }, { 0, 0.49, 0.2, 0.1 }, { 0, 0.38, 0.14, 0.07 } } do
	add({ p[3], p[4], 0.04 }, { p[1], p[2], 0.185 }, BASALT_LIGHT)
end
add({ 0.3, 0.02, 0.02 }, { 0, 0.555, 0.18 }, EMBER, NEON)
add({ 0.02, 0.24, 0.02 }, { 0.13, 0.48, 0.162 }, EMBER, { neon = true, rot = { 0, 0, 12 } })
add({ 0.02, 0.2, 0.02 }, { -0.13, 0.46, 0.162 }, EMBER, { neon = true, rot = { 0, 0, -16 } })
-- Épaules en cheminées
pair({ 0.13, 0.2, 0.13 }, { 0.2, 0.78, 0.08 }, IRON_DARK)
pair({ 0.16, 0.04, 0.16 }, { 0.2, 0.88, 0.08 }, IRON)
pair({ 0.15, 0.03, 0.15 }, { 0.2, 0.74, 0.08 }, IRON)
pair({ 0.1, 0.02, 0.1 }, { 0.2, 0.902, 0.08 }, EMBER, NEON)
pair({ 0.07, 0.06, 0.07 }, { 0.205, 0.935, 0.085 }, "5a5558", { alpha = 0.35 })
pair({ 0.09, 0.05, 0.09 }, { 0.215, 0.985, 0.1 }, "77727a", { alpha = 0.55 })
limb("Head", { 0, 0.7, -0.05 })
add({ 0.17, 0.16, 0.16 }, { 0, 0.78, -0.07 }, BASALT)
add({ 0.18, 0.17, 0.03 }, { 0, 0.775, -0.16 }, IRON)
add({ 0.2, 0.035, 0.19 }, { 0, 0.865, -0.075 }, IRON_LIGHT)
for i = -1, 1 do
	add({ 0.024, 0.09, 0.02 }, { i * 0.05, 0.785, -0.175 }, FLAME, NEON)
end
add({ 0.1, 0.03, 0.03 }, { 0, 0.71, -0.165 }, IRON_DARK)
spike({ 0.08, 0.87, -0.06 }, 0, -22, 0.045, 0.1, BASALT_LIGHT, EMBER)
spike({ -0.08, 0.87, -0.06 }, 0, 22, 0.045, 0.1, BASALT_LIGHT, EMBER)
limbs("Arm", { 0.27, 0.66, 0 })
pair({ 0.16, 0.16, 0.22 }, { 0.32, 0.64, 0 }, BASALT_LIGHT, { rot = { 0, 0, -8 } })
pair({ 0.12, 0.02, 0.17 }, { 0.335, 0.55, 0 }, EMBER, NEON)
pair({ 0.14, 0.13, 0.18 }, { 0.345, 0.48, -0.01 }, BASALT)
pair({ 0.17, 0.12, 0.2 }, { 0.35, 0.365, -0.03 }, IRON)
pair({ 0.175, 0.025, 0.205 }, { 0.35, 0.41, -0.03 }, RIVET)
pair({ 0.13, 0.09, 0.15 }, { 0.355, 0.27, -0.05 }, BASALT_DARK)
-- Marteau-enclume, tenu dressé par la main droite
add({ 0.05, 0.52, 0.05 }, { 0.375, 0.42, -0.17 }, "4a3428")
add({ 0.06, 0.05, 0.06 }, { 0.375, 0.17, -0.17 }, IRON)
add({ 0.14, 0.12, 0.24 }, { 0.375, 0.76, -0.17 }, IRON_DARK)
add({ 0.17, 0.05, 0.34 }, { 0.375, 0.84, -0.17 }, IRON_LIGHT)
add({ 0.17, 0.04, 0.28 }, { 0.375, 0.69, -0.17 }, IRON)
add({ 0.09, 0.04, 0.09 }, { 0.375, 0.84, -0.37 }, IRON_LIGHT)
add({ 0.145, 0.025, 0.18 }, { 0.375, 0.765, -0.17 }, EMBER, { neon = true })
add({ 0.02, 0.06, 0.245 }, { 0.375, 0.765, -0.17 }, FLAME, NEON)
limbs("Leg", { 0.11, 0.33, 0.02 })
pair({ 0.15, 0.15, 0.18 }, { 0.115, 0.25, 0.02 }, BASALT)
pair({ 0.12, 0.02, 0.15 }, { 0.12, 0.17, 0.02 }, EMBER, NEON)
pair({ 0.16, 0.1, 0.19 }, { 0.12, 0.11, 0.01 }, BASALT_LIGHT)
pair({ 0.2, 0.07, 0.27 }, { 0.125, 0.035, -0.02 }, IRON_DARK)
pair({ 0.2, 0.02, 0.05 }, { 0.125, 0.06, -0.14 }, RIVET)
finish("SlagLord", "Forge", "ff6a1c")

return table.freeze({ MODELS = table.freeze(MODELS) })
