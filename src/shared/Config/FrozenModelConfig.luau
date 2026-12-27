--!strict
-- Modèles voxel des Gelés du champ de bataille (vagues 41 à 60), d'après les planches du porteur du projet.
-- Unités : 1 = hauteur de l'ennemi (EnemySpec.size, en studs). Membres articulés : voir Modules/EnemyGait (démarches
-- Shiver, Skate, Haul, Husk, Chant, Colossus). Réunis aux slimes et aux gobelins dans EnemyModelConfig.
-- Aperçu sans Studio : tools/blender/preview_enemy_models.py.
-- Module PUR (aucune API Roblox) : chargé par les tests Lune.

local EnemyModelKit = require(script.Parent.EnemyModelKit)

local MODELS: { [string]: EnemyModelKit.EnemyModel } = {}
local kit = EnemyModelKit.new(MODELS)
local add, pair, spike, step, limb, limbs, finish =
	kit.add, kit.pair, kit.spike, kit.step, kit.limb, kit.limbs, kit.finish

local EYE, EYE_LIGHT = "1f8fe8", "7fe6ff"

-- ===== Grelottin : bloc de neige, seau cabossé, écharpe trouée, bras en brindilles =====
local SNOW, SNOW_BLUE, WOOD = "f4f8fc", "d3e6f6", "6b4430"
local WOOL_RED, WOOL_BLUE = "b03a42", "46648e"
step(0.44, 0.38, 0.2, 0.52, 0, SNOW, nil, 0.03)
add({ 0.36, 0.04, 0.3 }, { 0, 0.18, 0 }, SNOW_BLUE)
step(0.38, 0.34, 0.52, 0.76, 0, SNOW, nil, 0.03)
for _, p in { { 0.12, 0.3 }, { -0.14, 0.38 }, { 0.02, 0.25 } } do
	add({ 0.06, 0.05, 0.01 }, { p[1], p[2], -0.191 }, SNOW_BLUE)
	add({ 0.07, 0.04, 0.01 }, { -p[1], p[2] + 0.03, 0.191 }, SNOW_BLUE)
end
pair({ 0.01, 0.06, 0.08 }, { 0.222, 0.3, 0.05 }, SNOW_BLUE)
pair({ 0.08, 0.08, 0.02 }, { 0.09, 0.645, -0.168 }, EYE, { neon = true })
pair({ 0.04, 0.04, 0.02 }, { 0.07, 0.665, -0.176 }, EYE_LIGHT, { neon = true })
-- Écharpe : tour du cou en damier, pan devant
add({ 0.17, 0.13, 0.42 }, { 0.15, 0.51, 0 }, WOOL_RED)
add({ 0.16, 0.135, 0.425 }, { -0.005, 0.51, 0 }, WOOL_BLUE)
add({ 0.17, 0.13, 0.42 }, { -0.15, 0.51, 0 }, WOOL_RED)
pair({ 0.02, 0.1, 0.24 }, { 0.235, 0.51, 0 }, WOOL_BLUE)
add({ 0.12, 0.2, 0.03 }, { -0.11, 0.37, -0.215 }, WOOL_RED)
add({ 0.05, 0.08, 0.034 }, { -0.14, 0.4, -0.216 }, WOOL_BLUE)
for i = 0, 2 do
	add({ 0.03, 0.05, 0.025 }, { -0.15 + i * 0.04, 0.25 + (i % 2) * 0.01, -0.215 }, WOOL_RED)
end
for _, p in { { 0.14, 0.53, -0.213 }, { 0.03, 0.48, -0.216 }, { -0.09, 0.36, -0.233 }, { -0.15, 0.52, 0.213 } } do
	add({ 0.035, 0.03, 0.01 }, { p[1], p[2], p[3] }, "1a1518")
end
limb("Head", { 0, 0.74, 0 })
add({ 0.47, 0.045, 0.45 }, { 0, 0.75, 0.01 }, "3a3a42", { rot = { 0, 0, -3 } })
add({ 0.4, 0.13, 0.38 }, { 0, 0.83, 0.01 }, "4a4a52", { rot = { 0, 0, -3 } })
add({ 0.36, 0.12, 0.34 }, { 0.005, 0.935, 0.01 }, "50505a", { rot = { 0, 0, -3 } })
add({ 0.13, 0.05, 0.01 }, { 0.05, 0.95, -0.165 }, "3a3a42")
add({ 0.09, 0.07, 0.01 }, { 0.1, 0.84, -0.183 }, "6a6a74")
add({ 0.06, 0.05, 0.01 }, { -0.11, 0.86, -0.183 }, "2c2c33")
add({ 0.08, 0.06, 0.01 }, { -0.05, 0.84, 0.203 }, "6a6a74")
pair({ 0.03, 0.1, 0.05 }, { 0.235, 0.78, 0.01 }, "2c2c33")
limbs("Arm", { 0.21, 0.43, 0 })
pair({ 0.16, 0.05, 0.05 }, { 0.27, 0.38, -0.02 }, WOOD, { rot = { 0, 0, -38 } })
pair({ 0.12, 0.045, 0.045 }, { 0.365, 0.3, -0.03 }, "5a3828", { rot = { 0, 0, -42 } })
pair({ 0.035, 0.1, 0.035 }, { 0.36, 0.375, -0.03 }, WOOD, { rot = { 0, 0, 8 } })
pair({ 0.08, 0.03, 0.03 }, { 0.42, 0.29, -0.03 }, WOOD, { rot = { 0, 0, 5 } })
limbs("Leg", { 0.1, 0.2, 0 })
pair({ 0.16, 0.18, 0.17 }, { 0.105, 0.09, 0 }, "dbe9f5")
pair({ 0.165, 0.04, 0.2 }, { 0.105, 0.02, -0.01 }, "c2d8ec")
finish("Shiverling", "Shiver", "f4f8fc")

-- ===== Patineur : lutin de glace mince, longues lames, écharpe au vent =====
local ICE, ICE_LIGHT, ICE_DARK, TEAL = "6cc3d4", "a8e4ec", "4a9fb8", "2f7898"
add({ 0.24, 0.26, 0.17 }, { 0, 0.53, 0 }, ICE)
add({ 0.2, 0.1, 0.15 }, { 0, 0.39, 0 }, ICE_DARK)
add({ 0.1, 0.09, 0.01 }, { 0.05, 0.55, -0.088 }, ICE_LIGHT)
add({ 0.08, 0.06, 0.01 }, { -0.06, 0.48, -0.088 }, ICE_DARK)
add({ 0.12, 0.1, 0.01 }, { -0.04, 0.54, 0.088 }, ICE_LIGHT)
add({ 0.29, 0.08, 0.23 }, { 0, 0.665, 0 }, TEAL)
add({ 0.15, 0.08, 0.04 }, { 0, 0.62, -0.1 }, TEAL)
limb("Head", { 0, 0.69, 0 })
add({ 0.27, 0.22, 0.27 }, { 0, 0.82, -0.02 }, ICE)
add({ 0.31, 0.06, 0.31 }, { 0, 0.94, -0.01 }, ICE_LIGHT)
add({ 0.24, 0.04, 0.24 }, { 0, 0.98, -0.01 }, ICE)
pair({ 0.03, 0.2, 0.24 }, { 0.145, 0.85, 0.01 }, ICE_LIGHT)
add({ 0.27, 0.16, 0.03 }, { 0, 0.85, 0.135 }, ICE_LIGHT)
add({ 0.15, 0.06, 0.22 }, { 0, 0.7, -0.03 }, ICE_DARK)
pair({ 0.11, 0.035, 0.03 }, { 0.07, 0.885, -0.165 }, TEAL, { rot = { 0, 0, 16 } })
pair({ 0.075, 0.05, 0.02 }, { 0.07, 0.84, -0.16 }, "38c8ff", { neon = true })
pair({ 0.035, 0.035, 0.02 }, { 0.06, 0.838, -0.166 }, "e6fcff", { neon = true })
add({ 0.05, 0.06, 0.03 }, { 0, 0.8, -0.165 }, ICE_LIGHT)
limb("Scarf", { 0, 0.67, 0.1 })
for i = 0, 4 do
	local z, dark = 0.16 + i * 0.12, i % 2 == 0
	add({ 0.14, 0.06, 0.125 }, { 0.08, 0.67 + math.sin(i * 1.1) * 0.02, z }, if dark then TEAL else ICE_DARK)
	if i < 4 then
		add({ 0.13, 0.055, 0.125 }, { -0.08, 0.645 - math.sin(i * 1.1) * 0.02, z }, if dark then ICE_DARK else TEAL)
	end
end
for i = -1, 1 do
	add({ 0.03, 0.04, 0.06 }, { 0.075 + i * 0.042, 0.65, 0.73 }, TEAL)
	add({ 0.025, 0.035, 0.05 }, { -0.08 + i * 0.036, 0.64, 0.61 }, ICE_DARK)
end
limbs("Arm", { 0.14, 0.62, 0 })
pair({ 0.1, 0.17, 0.12 }, { 0.185, 0.55, 0.01 }, ICE, { rot = { 0, 0, 22 } })
pair({ 0.115, 0.17, 0.13 }, { 0.225, 0.42, -0.03 }, ICE_LIGHT, { rot = { 18, 0, 8 } })
pair({ 0.09, 0.06, 0.1 }, { 0.235, 0.32, -0.06 }, ICE_DARK, { rot = { 18, 0, 8 } })
limbs("Leg", { 0.075, 0.38, 0 })
pair({ 0.115, 0.18, 0.13 }, { 0.08, 0.31, -0.01 }, ICE)
pair({ 0.1, 0.14, 0.11 }, { 0.085, 0.17, 0 }, ICE_LIGHT)
pair({ 0.12, 0.04, 0.13 }, { 0.085, 0.115, 0 }, TEAL)
pair({ 0.115, 0.05, 0.17 }, { 0.085, 0.085, -0.02 }, "2a6a8c")
pair({ 0.025, 0.04, 0.03 }, { 0.085, 0.045, -0.06 }, "dff3fb")
pair({ 0.025, 0.04, 0.03 }, { 0.085, 0.045, 0.05 }, "dff3fb")
pair({ 0.035, 0.03, 0.4 }, { 0.085, 0.015, -0.04 }, "eef9ff")
pair({ 0.035, 0.09, 0.035 }, { 0.085, 0.055, -0.235 }, "eef9ff", { rot = { 25, 0, 0 } })
finish("IceSkater", "Skate", "a8e4ec")

-- ===== Porte-glacier : colosse voûté derrière une plaque de glacier =====
local NAVY, NAVY_LIGHT, NAVY_DARK = "2b3a5c", "3a4c74", "212c48"
add({ 0.5, 0.34, 0.36 }, { 0, 0.52, 0.06 }, NAVY)
add({ 0.6, 0.18, 0.4 }, { 0, 0.72, 0.04 }, NAVY)
add({ 0.46, 0.08, 0.34 }, { 0, 0.84, 0.04 }, NAVY_LIGHT)
add({ 0.32, 0.06, 0.24 }, { 0, 0.9, 0.06 }, NAVY)
add({ 0.44, 0.08, 0.32 }, { 0, 0.33, 0.06 }, NAVY_DARK)
for _, p in { { 0.12, 0.7, 0.13 }, { -0.14, 0.6, 0.1 }, { 0.05, 0.5, 0.09 }, { -0.05, 0.78, 0.08 } } do
	add({ p[3], 0.07, 0.01 }, { p[1], p[2], if p[2] > 0.63 then 0.243 else 0.243 }, NAVY_LIGHT)
end
-- Plaque : cœur bleu, contour de neige irrégulier, tenue à bout de bras
local SLAB_Z = -0.44
add({ 0.62, 0.54, 0.14 }, { 0, 0.41, SLAB_Z }, "8fcfe0")
add({ 0.76, 0.34, 0.13 }, { 0, 0.43, SLAB_Z }, "9ed8e6")
add({ 0.82, 0.18, 0.11 }, { 0.01, 0.46, SLAB_Z }, "c9eef4")
add({ 0.3, 0.05, 0.15 }, { 0.17, 0.69, SLAB_Z }, "e8f8fb")
add({ 0.26, 0.04, 0.15 }, { -0.17, 0.695, SLAB_Z }, "f4fcfe")
add({ 0.34, 0.05, 0.12 }, { -0.05, 0.145, SLAB_Z }, "c9eef4")
pair({ 0.06, 0.3, 0.145 }, { 0.36, 0.45, SLAB_Z }, "e8f8fb")
pair({ 0.08, 0.06, 0.145 }, { 0.3, 0.625, SLAB_Z }, "e8f8fb")
pair({ 0.08, 0.06, 0.145 }, { 0.3, 0.26, SLAB_Z }, "b8e6ee")
pair({ 0.1, 0.05, 0.145 }, { 0.22, 0.19, SLAB_Z }, "c9eef4")
for _, p in
	{ { 0.15, 0.55, 0.16, 0.06 }, { -0.12, 0.5, 0.12, 0.09 }, { 0.02, 0.36, 0.2, 0.05 }, { -0.2, 0.35, 0.09, 0.07 } }
do
	add({ p[3], p[4], 0.01 }, { p[1], p[2], SLAB_Z - 0.073 }, "b8e8f2")
end
add({ 0.13, 0.08, 0.01 }, { 0.16, 0.4, SLAB_Z - 0.073 }, "76bcd2")
add({ 0.1, 0.06, 0.01 }, { -0.04, 0.6, SLAB_Z - 0.073 }, "76bcd2")
limb("Head", { 0, 0.8, -0.14 })
add({ 0.26, 0.16, 0.22 }, { 0, 0.85, -0.22 }, NAVY)
add({ 0.29, 0.06, 0.26 }, { 0, 0.92, -0.21 }, NAVY_LIGHT)
add({ 0.21, 0.05, 0.2 }, { 0, 0.965, -0.2 }, NAVY)
pair({ 0.05, 0.08, 0.09 }, { 0.15, 0.85, -0.2 }, NAVY_DARK)
add({ 0.2, 0.05, 0.01 }, { 0, 0.85, -0.332 }, "121a2e")
pair({ 0.055, 0.035, 0.02 }, { 0.055, 0.85, -0.336 }, "5fe0ff", { neon = true })
limbs("Arm", { 0.32, 0.74, 0.02 })
pair({ 0.2, 0.24, 0.3 }, { 0.38, 0.7, 0.02 }, NAVY)
pair({ 0.17, 0.05, 0.25 }, { 0.375, 0.83, 0.02 }, NAVY_LIGHT)
pair({ 0.19, 0.26, 0.25 }, { 0.41, 0.52, -0.06 }, NAVY_LIGHT, { rot = { 25, 0, 0 } })
pair({ 0.17, 0.2, 0.24 }, { 0.415, 0.41, -0.22 }, NAVY, { rot = { 50, 0, 0 } })
pair({ 0.13, 0.17, 0.12 }, { 0.42, 0.42, -0.38 }, NAVY_DARK)
limbs("Leg", { 0.15, 0.32, 0.05 })
pair({ 0.2, 0.22, 0.24 }, { 0.15, 0.22, 0.05 }, NAVY)
pair({ 0.22, 0.12, 0.29 }, { 0.15, 0.06, 0.02 }, NAVY_LIGHT)
pair({ 0.2, 0.03, 0.06 }, { 0.15, 0.03, -0.14 }, NAVY_DARK)
finish("GlacierBearer", "Haul", "c9eef4")

-- ===== Coque-givre : coureur sombre pris dans une coque de glace (cassable) =====
local NIGHT, NIGHT_LIGHT, SHARD, SHARD_LIGHT = "2e2a40", "3c3752", "7fd6e2", "c8f4f8"
add({ 0.3, 0.26, 0.2 }, { 0, 0.5, 0 }, NIGHT)
add({ 0.34, 0.12, 0.23 }, { 0, 0.6, 0 }, NIGHT_LIGHT)
add({ 0.24, 0.07, 0.17 }, { 0, 0.36, 0 }, NIGHT)
spike({ 0, 0.62, 0.09 }, 40, 0, 0.13, 0.26, SHARD, SHARD_LIGHT)
spike({ 0, 0.47, 0.08 }, 62, 0, 0.11, 0.21, SHARD, SHARD_LIGHT)
spike({ 0.14, 0.64, 0.05 }, 25, -40, 0.1, 0.2, SHARD, SHARD_LIGHT)
spike({ -0.14, 0.64, 0.05 }, 25, 40, 0.1, 0.2, SHARD, SHARD_LIGHT)
limb("Head", { 0, 0.67, -0.02 })
add({ 0.33, 0.21, 0.3 }, { 0, 0.77, -0.04 }, NIGHT)
add({ 0.36, 0.05, 0.33 }, { 0, 0.88, -0.03 }, NIGHT_LIGHT)
add({ 0.26, 0.04, 0.24 }, { 0, 0.915, -0.03 }, NIGHT)
pair({ 0.1, 0.075, 0.02 }, { 0.085, 0.78, -0.192 }, "2f9ce0", { neon = true })
pair({ 0.045, 0.075, 0.02 }, { 0.07, 0.78, -0.198 }, "a6f2ff", { neon = true })
pair({ 0.12, 0.03, 0.03 }, { 0.085, 0.832, -0.195 }, "1e1b2c", { rot = { 0, 0, 12 } })
limbs("Arm", { 0.19, 0.62, 0 })
pair({ 0.11, 0.2, 0.13 }, { 0.225, 0.54, 0 }, NIGHT)
pair({ 0.13, 0.17, 0.15 }, { 0.235, 0.37, -0.01 }, NIGHT_LIGHT)
limbs("Leg", { 0.085, 0.34, 0 })
pair({ 0.12, 0.18, 0.14 }, { 0.09, 0.26, 0 }, NIGHT)
pair({ 0.11, 0.14, 0.12 }, { 0.09, 0.12, 0 }, NIGHT_LIGHT)
pair({ 0.14, 0.06, 0.2 }, { 0.09, 0.03, -0.02 }, NIGHT)
limb(nil)
local function shell(size: { number }, offset: { number }, color: string, alpha: number)
	add(size, offset, color, { alpha = alpha, shield = true })
end
shell({ 0.92, 0.72, 0.62 }, { 0, 0.52, 0 }, "6fd0da", 0.78)
shell({ 0.72, 0.88, 0.6 }, { 0, 0.53, 0 }, "8fe0e6", 0.8)
shell({ 0.74, 0.7, 0.76 }, { 0, 0.52, 0 }, "7ad8e0", 0.8)
for _, p in
	{
		{ 0.3, 0.97, 0.05, 0.3, 0.06, 0.34 },
		{ -0.2, 0.95, -0.1, 0.22, 0.05, 0.24 },
		{ 0.44, 0.72, 0, 0.08, 0.2, 0.36 },
		{ -0.45, 0.4, 0.05, 0.08, 0.24, 0.34 },
		{ -0.38, 0.82, -0.05, 0.12, 0.1, 0.4 },
		{ 0.38, 0.2, 0.02, 0.12, 0.08, 0.42 },
	}
do
	shell({ p[4], p[5], p[6] }, { p[1] * 0.96, p[2] * 0.98, p[3] }, "d8f8fa", 0.3)
end
for _, p in
	{ { 0.3, 0.7, 0.05, 0.16 }, { -0.32, 0.5, 0.05, 0.2 }, { 0.24, 0.28, 0.12, 0.04 }, { -0.22, 0.8, 0.14, 0.04 } }
do
	shell({ p[3], p[4], 0.02 }, { p[1], p[2], -0.385 }, "effdfe", 0.2)
	shell({ p[3], p[4], 0.02 }, { -p[1], p[2], 0.385 }, "effdfe", 0.2)
end
finish("FrostHusk", "Husk", "8fe0e6")

-- ===== Souffle-bise : chaman encapuchonné, bâton au flocon géant qui tourne =====
local LILAC, LILAC_DARK, ROBE, FUR, VOID = "c3b0e2", "a893cc", "75629a", "f2f4fa", "191a2c"
add({ 0.3, 0.42, 0.24 }, { 0, 0.25, 0 }, ROBE)
add({ 0.36, 0.12, 0.3 }, { 0, 0.1, 0.01 }, ROBE)
add({ 0.4, 0.035, 0.34 }, { 0, 0.035, 0.01 }, FUR)
pair({ 0.03, 0.34, 0.02 }, { 0.055, 0.24, -0.127 }, FUR, { rot = { 0, 0, 5 } })
pair({ 0.07, 0.3, 0.015 }, { 0.115, 0.26, -0.124 }, LILAC_DARK)
pair({ 0.09, 0.03, 0.1 }, { 0.08, 0.015, -0.13 }, VOID)
-- Cape : pans lavande étagés, bord de fourrure en dents
pair({ 0.1, 0.12, 0.34 }, { 0.17, 0.43, 0.02 }, LILAC, { rot = { 0, 0, -18 } })
pair({ 0.09, 0.13, 0.36 }, { 0.225, 0.33, 0.04 }, LILAC_DARK, { rot = { 0, 0, 12 } })
pair({ 0.08, 0.11, 0.34 }, { 0.255, 0.23, 0.06 }, LILAC, { rot = { 0, 0, 12 } })
for i = 0, 2 do
	pair({ 0.05, 0.06 + (i % 2) * 0.025, 0.1 }, { 0.27, 0.155, -0.05 + i * 0.11 }, FUR, { rot = { 0, 0, 12 } })
end
add({ 0.4, 0.14, 0.08 }, { 0, 0.43, 0.17 }, LILAC)
add({ 0.44, 0.14, 0.08 }, { 0, 0.31, 0.2 }, LILAC_DARK)
add({ 0.48, 0.12, 0.08 }, { 0, 0.2, 0.23 }, LILAC)
for i = -2, 2 do
	add({ 0.09, if i % 2 == 0 then 0.09 else 0.05, 0.06 }, { i * 0.096, if i % 2 == 0 then 0.115 else 0.13, 0.24 }, FUR)
end
add({ 0.2, 0.05, 0.02 }, { 0, 0.37, 0.215 }, LILAC)
add({ 0.1, 0.05, 0.02 }, { 0, 0.32, 0.245 }, LILAC)
add({ 0.36, 0.05, 0.3 }, { 0, 0.49, 0.01 }, LILAC_DARK)
add({ 0.06, 0.06, 0.03 }, { 0, 0.44, -0.145 }, "8fe6f6", { neon = true, rot = { 0, 0, 45 } })
-- Bâton noueux tenu par la main droite (fixe : le flocon tourne au bout)
local STAFF_X, STAFF_Z = 0.28, -0.12
add({ 0.09, 0.08, 0.12 }, { 0.21, 0.4, -0.08 }, LILAC)
add({ 0.05, 0.1, 0.13 }, { 0.225, 0.39, -0.1 }, FUR)
add({ 0.1, 0.1, 0.1 }, { STAFF_X, 0.38, STAFF_Z }, "2a2440")
add({ 0.04, 0.6, 0.04 }, { STAFF_X, 0.3, STAFF_Z }, "4c3c40")
add({ 0.05, 0.07, 0.05 }, { STAFF_X, 0.22, STAFF_Z }, "5e4c50")
add({ 0.045, 0.03, 0.045 }, { STAFF_X, 0.13, STAFF_Z }, "8fd8ee")
add({ 0.045, 0.03, 0.045 }, { STAFF_X, 0.53, STAFF_Z }, "8fd8ee")
add({ 0.05, 0.07, 0.05 }, { STAFF_X, 0.62, STAFF_Z }, "4c3c40")
for _, side in { 1, -1 } do
	add({ 0.05, 0.035, 0.045 }, { STAFF_X + side * 0.035, 0.655, STAFF_Z }, "5e4c50")
	add({ 0.03, 0.09, 0.04 }, { STAFF_X + side * 0.06, 0.7, STAFF_Z }, "4c3c40")
	add({ 0.03, 0.04, 0.04 }, { STAFF_X + side * 0.04, 0.75, STAFF_Z }, "5e4c50")
end
limb("Head", { 0, 0.5, 0 })
add({ 0.3, 0.24, 0.27 }, { 0, 0.62, 0.03 }, LILAC)
add({ 0.24, 0.05, 0.22 }, { 0, 0.755, 0.04 }, LILAC_DARK)
add({ 0.15, 0.04, 0.16 }, { 0, 0.79, 0.07 }, LILAC)
add({ 0.09, 0.08, 0.08 }, { 0, 0.77, 0.17 }, LILAC_DARK, { rot = { 30, 0, 0 } })
add({ 0.2, 0.19, 0.03 }, { 0, 0.615, -0.112 }, VOID)
pair({ 0.045, 0.2, 0.06 }, { 0.115, 0.62, -0.12 }, FUR)
add({ 0.2, 0.045, 0.06 }, { 0, 0.725, -0.12 }, FUR)
add({ 0.18, 0.04, 0.06 }, { 0, 0.51, -0.12 }, FUR)
pair({ 0.05, 0.05, 0.05 }, { 0.09, 0.7, -0.118 }, FUR)
pair({ 0.035, 0.05, 0.02 }, { 0.042, 0.635, -0.132 }, "3cc4ff", { neon = true })
limb("Flake", { STAFF_X, 0.855, STAFF_Z })
for i = 0, 2 do
	add({ 0.055, 0.34, 0.045 }, { STAFF_X, 0.855, STAFF_Z }, "7fdcf5", { neon = i == 0, rot = { 0, 0, i * 60 } })
end
for i = 0, 5 do
	local a = math.rad(i * 60)
	add(
		{ 0.12, 0.04, 0.04 },
		{ STAFF_X - math.sin(a) * 0.115, 0.855 + math.cos(a) * 0.115, STAFF_Z },
		"c8f4fc",
		{ rot = { 0, 0, i * 60 } }
	)
end
add({ 0.1, 0.1, 0.06 }, { STAFF_X, 0.855, STAFF_Z }, "e8fdff", { neon = true })
limb("ArmL", { -0.16, 0.44, 0 })
add({ 0.11, 0.17, 0.13 }, { -0.2, 0.37, -0.06 }, LILAC, { rot = { 25, 0, -10 } })
add({ 0.12, 0.04, 0.14 }, { -0.215, 0.29, -0.1 }, FUR, { rot = { 25, 0, -10 } })
add({ 0.07, 0.07, 0.07 }, { -0.22, 0.26, -0.13 }, "2a2440")
finish("GaleShaman", "Chant", "c3b0e2")

-- ===== Colosse du blizzard (boss) : roche fendue de bleu, massue de glacier, couronne de stalactites =====
local ROCK, ROCK_LIGHT, ROCK_DARK, GLOW = "3a3e46", "4a4f59", "2b2e36", "2fb4ff"
local GLACIER, GLACIER_LIGHT, BEARD = "86cdec", "b4e6f8", "e9ecf4"
add({ 0.34, 0.16, 0.24 }, { 0, 0.5, 0.01 }, ROCK_DARK)
pair({ 0.24, 0.18, 0.29 }, { 0.13, 0.605, 0.02 }, ROCK)
pair({ 0.17, 0.13, 0.05 }, { 0.135, 0.58, -0.135 }, ROCK_LIGHT)
pair({ 0.14, 0.15, 0.25 }, { 0.15, 0.455, 0.01 }, ROCK)
add({ 0.26, 0.09, 0.22 }, { 0, 0.36, 0.01 }, ROCK_DARK)
pair({ 0.11, 0.07, 0.05 }, { 0.07, 0.35, -0.115 }, ROCK_LIGHT)
-- Dos : grandes plaques de roche, fissures lumineuses entre elles
for _, p in
	{
		{ 0, 0.64, 0.14, 0.09 },
		{ 0.155, 0.615, 0.145, 0.13 },
		{ -0.155, 0.615, 0.145, 0.13 },
		{ 0.055, 0.535, 0.1, 0.09 },
		{ -0.055, 0.535, 0.1, 0.09 },
		{ 0.16, 0.47, 0.12, 0.13 },
		{ -0.16, 0.47, 0.12, 0.13 },
		{ 0, 0.43, 0.17, 0.09 },
	}
do
	add({ p[3], p[4], 0.05 }, { p[1], p[2], 0.18 }, if p[1] == 0 then ROCK_LIGHT else ROCK)
end
add({ 0.38, 0.27, 0.02 }, { 0, 0.535, 0.16 }, GLOW, { neon = true })
-- Fissures de face
pair({ 0.014, 0.1, 0.01 }, { 0.055, 0.56, -0.163 }, GLOW, { neon = true, rot = { 0, 0, -30 } })
pair({ 0.1, 0.014, 0.01 }, { 0.14, 0.52, -0.163 }, GLOW, { neon = true, rot = { 0, 0, 18 } })
pair({ 0.014, 0.08, 0.01 }, { 0.09, 0.39, -0.142 }, GLOW, { neon = true, rot = { 0, 0, 20 } })
limb("Storm", { 0, 0.47, -0.13 })
add({ 0.15, 0.15, 0.03 }, { 0, 0.47, -0.125 }, "16508f", { rot = { 0, 0, 45 } })
add({ 0.15, 0.15, 0.032 }, { 0, 0.47, -0.127 }, "1c64ad")
for i = 0, 3 do
	local a = math.rad(i * 90)
	add(
		{ 0.075, 0.022, 0.02 },
		{ math.cos(a) * 0.045 - math.sin(a) * 0.03, 0.47 + math.sin(a) * 0.045 + math.cos(a) * 0.03, -0.146 },
		"3fb8ff",
		{ neon = true, rot = { 0, 0, i * 90 - 20 } }
	)
end
add({ 0.045, 0.045, 0.03 }, { 0, 0.47, -0.15 }, "d8f6ff")
limb("Head", { 0, 0.68, -0.03 })
add({ 0.17, 0.13, 0.16 }, { 0, 0.745, -0.05 }, ROCK)
add({ 0.19, 0.03, 0.18 }, { 0, 0.79, -0.05 }, GLACIER)
pair({ 0.045, 0.024, 0.02 }, { 0.042, 0.755, -0.133 }, "4fd4ff", { neon = true })
pair({ 0.06, 0.025, 0.03 }, { 0.042, 0.777, -0.135 }, ROCK_DARK, { rot = { 0, 0, 10 } })
add({ 0.03, 0.04, 0.03 }, { 0, 0.74, -0.14 }, ROCK_LIGHT)
add({ 0.17, 0.05, 0.06 }, { 0, 0.71, -0.13 }, BEARD)
add({ 0.15, 0.06, 0.06 }, { 0, 0.665, -0.14 }, "d6dbe8")
add({ 0.1, 0.05, 0.05 }, { 0, 0.62, -0.145 }, BEARD)
add({ 0.05, 0.04, 0.04 }, { 0, 0.585, -0.148 }, "d6dbe8")
pair({ 0.04, 0.12, 0.12 }, { 0.1, 0.71, -0.05 }, BEARD)
add({ 0.2, 0.05, 0.1 }, { 0, 0.69, 0.06 }, BEARD)
spike({ 0, 0.79, -0.09 }, 0, 0, 0.075, 0.22, GLACIER, GLACIER_LIGHT)
spike({ 0.055, 0.79, -0.08 }, 0, -5, 0.065, 0.17, GLACIER, GLACIER_LIGHT)
spike({ -0.055, 0.79, -0.08 }, 0, 5, 0.065, 0.18, GLACIER, GLACIER_LIGHT)
spike({ 0.085, 0.79, -0.02 }, 0, -10, 0.065, 0.12, GLACIER, GLACIER_LIGHT)
spike({ -0.085, 0.79, -0.02 }, 0, 10, 0.065, 0.12, GLACIER, GLACIER_LIGHT)
spike({ 0.03, 0.79, 0.03 }, 8, -4, 0.07, 0.17, GLACIER, GLACIER_LIGHT)
spike({ -0.04, 0.79, 0.03 }, 8, 4, 0.07, 0.14, GLACIER, GLACIER_LIGHT)
limbs("Arm", { 0.26, 0.63, 0 })
pair({ 0.17, 0.14, 0.24 }, { 0.315, 0.645, 0 }, ROCK, { rot = { 0, 0, -8 } })
pair({ 0.12, 0.05, 0.18 }, { 0.305, 0.72, 0 }, ROCK_LIGHT, { rot = { 0, 0, -8 } })
pair({ 0.14, 0.02, 0.2 }, { 0.335, 0.57, 0 }, GLOW, { neon = true })
pair({ 0.15, 0.12, 0.2 }, { 0.35, 0.505, -0.01 }, ROCK_LIGHT)
pair({ 0.13, 0.02, 0.16 }, { 0.355, 0.44, -0.01 }, GLOW, { neon = true })
pair({ 0.17, 0.13, 0.21 }, { 0.365, 0.37, -0.03 }, ROCK)
pair({ 0.08, 0.014, 0.01 }, { 0.365, 0.39, -0.137 }, GLOW, { neon = true, rot = { 0, 0, 25 } })
pair({ 0.014, 0.09, 0.01 }, { 0.335, 0.65, -0.123 }, GLOW, { neon = true, rot = { 0, 0, 25 } })
-- Main droite et massue de glacier dressée
add({ 0.15, 0.09, 0.17 }, { 0.385, 0.27, -0.07 }, ROCK_DARK)
add({ 0.07, 0.2, 0.07 }, { 0.405, 0.24, -0.16 }, GLACIER, { rot = { 0, 0, -4 } })
add({ 0.11, 0.12, 0.1 }, { 0.41, 0.38, -0.17 }, GLACIER, { rot = { 0, 0, -4 } })
add({ 0.17, 0.17, 0.16 }, { 0.425, 0.5, -0.18 }, "9ad8f0", { rot = { 0, 0, -4 } })
add({ 0.23, 0.18, 0.21 }, { 0.435, 0.65, -0.19 }, GLACIER, { rot = { 0, 0, -4 } })
add({ 0.18, 0.13, 0.17 }, { 0.445, 0.78, -0.19 }, "9ad8f0", { rot = { 0, 0, -4 } })
add({ 0.11, 0.06, 0.1 }, { 0.455, 0.86, -0.19 }, GLACIER_LIGHT, { rot = { 0, 0, -4 } })
add({ 0.07, 0.12, 0.22 }, { 0.485, 0.62, -0.2 }, GLACIER_LIGHT, { rot = { 0, 0, -4 } })
add({ 0.1, 0.07, 0.23 }, { 0.395, 0.7, -0.19 }, GLACIER_LIGHT, { rot = { 0, 0, -4 } })
add({ 0.06, 0.1, 0.18 }, { 0.395, 0.52, -0.18 }, GLACIER_LIGHT, { rot = { 0, 0, -4 } })
-- Main gauche : blocs qui flottent, retenus par la lumière
add({ 0.06, 0.05, 0.08 }, { -0.375, 0.285, -0.04 }, GLOW, { neon = true })
add({ 0.11, 0.08, 0.13 }, { -0.385, 0.235, -0.05 }, ROCK_LIGHT)
add({ 0.05, 0.1, 0.06 }, { -0.435, 0.165, -0.07 }, ROCK, { rot = { 0, 0, -8 } })
add({ 0.05, 0.09, 0.06 }, { -0.375, 0.15, -0.09 }, ROCK_DARK)
add({ 0.045, 0.07, 0.05 }, { -0.32, 0.19, -0.09 }, ROCK, { rot = { 0, 0, 14 } })
limbs("Leg", { 0.11, 0.33, 0 })
pair({ 0.16, 0.15, 0.2 }, { 0.115, 0.26, 0 }, ROCK)
pair({ 0.13, 0.02, 0.17 }, { 0.12, 0.18, 0 }, GLOW, { neon = true })
pair({ 0.17, 0.09, 0.2 }, { 0.12, 0.13, 0 }, ROCK_LIGHT)
pair({ 0.2, 0.09, 0.26 }, { 0.125, 0.045, -0.02 }, ROCK)
pair({ 0.08, 0.05, 0.05 }, { 0.09, 0.035, -0.16 }, ROCK_DARK)
pair({ 0.014, 0.08, 0.01 }, { 0.13, 0.06, -0.153 }, GLOW, { neon = true, rot = { 0, 0, 25 } })
pair({ 0.09, 0.014, 0.01 }, { 0.115, 0.27, -0.103 }, GLOW, { neon = true, rot = { 0, 0, -20 } })
finish("BlizzardColossus", "Colossus", "86cdec")

return table.freeze({ MODELS = table.freeze(MODELS) })
