--!strict
-- Modèles voxel des slimes du champ de bataille (ReplicatedStorage.Shared.Config.EnemyModelConfig), d'après les
-- planches du porteur du projet. Assemblés en Parts par World/EnemyModelBuilder, sans aucun mesh à publier.
-- Unités : 1 = largeur de l'ennemi (EnemySpec.size, en studs). Repère : sol à Y = 0, avant = -Z.
-- La première pièce de chaque modèle est son corps (aspect changé par les capacités).
-- Module PUR (aucune API Roblox) : chargé par les tests Lune.

export type ModelPart = {
	size: { number },
	offset: { number }, -- centre de la pièce
	color: string, -- hexadécimal
	neon: boolean?,
	alpha: number?, -- transparence (gelée)
	rot: { number }?, -- degrés (X, Y, Z)
}

export type EnemyModel = {
	parts: { ModelPart },
	style: string, -- animation du client : "Hop" (bonds), "Glide" (glisse), "Stomp" (pas lourds)
	splash: string, -- couleur des éclats (mort, apparition d'un mini-slime)
}

type Options = { neon: boolean?, alpha: number?, rot: { number }? }

local MODELS: { [string]: EnemyModel } = {}

local parts: { ModelPart } = {}

local function add(size: { number }, offset: { number }, color: string, options: Options?)
	local o: Options = options or {}
	table.insert(parts, {
		size = size,
		offset = offset,
		color = color,
		neon = o.neon,
		alpha = o.alpha,
		rot = o.rot,
	})
end

-- Pièce et son miroir gauche / droite
local function pair(size: { number }, offset: { number }, color: string, options: Options?)
	add(size, offset, color, options)
	local mirrored: Options = table.clone(options or {} :: Options)
	local rot = mirrored.rot
	if rot then
		mirrored.rot = { rot[1], -rot[2], -rot[3] }
	end
	add(size, { -offset[1], offset[2], offset[3] }, color, mirrored)
end

-- Étage aux coins coupés (deux boîtes croisées), de y0 à y1. z = décalage vers l'arrière.
local function step(
	w: number,
	d: number,
	y0: number,
	y1: number,
	z: number,
	color: string,
	alpha: number?,
	cut: number?
)
	local c = cut or 0.07
	local h, y = y1 - y0, (y0 + y1) / 2
	add({ w, h, d - 2 * c }, { 0, y, z }, color, { alpha = alpha })
	add({ w - 2 * c, h - 0.012, d }, { 0, y, z }, color, { alpha = alpha })
end

local function finish(id: string, style: string, splash: string)
	for _, part in parts do
		table.freeze(part)
	end
	MODELS[id] = table.freeze({ parts = table.freeze(parts), style = style, splash = splash }) :: any
	parts = {}
end

-- ===== Slime rouge : cube de gelée souriant =====
step(0.86, 0.84, 0.1, 0.62, 0, "d8333d", 0.22)
step(1, 1, 0, 0.12, 0.02, "b81f2c", 0.1)
step(0.93, 0.92, 0.12, 0.32, 0.03, "c92836", 0.25)
step(0.72, 0.7, 0.62, 0.74, 0.02, "e04a50", 0.18)
step(0.5, 0.48, 0.74, 0.83, 0.03, "ea6a6c", 0.15)
add({ 0.56, 0.5, 0.5 }, { 0, 0.36, 0.05 }, "9c1422")
pair({ 0.13, 0.17, 0.05 }, { 0.19, 0.52, -0.43 }, "17131a")
pair({ 0.05, 0.05, 0.02 }, { 0.16, 0.57, -0.462 }, "ffffff")
pair({ 0.14, 0.07, 0.04 }, { 0.3, 0.38, -0.43 }, "ff9a9a")
add({ 0.28, 0.08, 0.04 }, { 0, 0.34, -0.445 }, "4d0b14")
pair({ 0.06, 0.05, 0.04 }, { 0.15, 0.39, -0.442 }, "4d0b14")
add({ 0.05, 0.05, 0.04 }, { 0.06, 0.24, -0.45 }, "ff7f80")
add({ 0.05, 0.05, 0.04 }, { -0.24, 0.22, -0.45 }, "ff7f80")
pair({ 0.04, 0.06, 0.06 }, { 0.44, 0.48, 0.12 }, "ff7f80")
add({ 0.06, 0.06, 0.04 }, { 0.1, 0.5, 0.43 }, "ff7f80")
add({ 0.05, 0.05, 0.04 }, { -0.18, 0.4, 0.43 }, "ff7f80")
finish("RedSlime", "Hop", "e04a50")

-- Mini-slime (division) : même tête, peu de pièces (il y en a beaucoup)
step(0.9, 0.86, 0.12, 0.66, 0, "e8545a", 0.15, 0.1)
add({ 1, 0.14, 1 }, { 0, 0.07, 0 }, "c92836")
add({ 0.6, 0.12, 0.56 }, { 0, 0.71, 0 }, "f07a7c")
pair({ 0.16, 0.22, 0.05 }, { 0.2, 0.48, -0.44 }, "17131a")
add({ 0.26, 0.08, 0.05 }, { 0, 0.27, -0.44 }, "4d0b14")
finish("RedMini", "Hop", "e8545a")

-- ===== Slime éclair : goutte allongée, crête de feu =====
step(0.9, 0.62, 0.05, 0.72, -0.2, "e8cf2e", 0.12)
step(0.72, 0.5, 0.72, 0.84, -0.16, "f4e04a", 0.12)
add({ 0.8, 0.07, 1.1 }, { 0, 0.035, 0.08 }, "c9a81c")
add({ 0.8, 0.62, 0.34 }, { 0, 0.4, 0.27 }, "e2c628", { alpha = 0.12 })
add({ 0.64, 0.5, 0.3 }, { 0, 0.38, 0.57 }, "dcbe24", { alpha = 0.12 })
add({ 0.44, 0.36, 0.26 }, { 0, 0.36, 0.83 }, "e2c628", { alpha = 0.12 })
add({ 0.26, 0.22, 0.22 }, { 0, 0.36, 1.05 }, "f0da44")
add({ 0.12, 0.12, 0.18 }, { 0, 0.38, 1.24 }, "fff07a")
add({ 0.1, 0.2, 0.18 }, { 0, 0.88, -0.38 }, "e2451c")
add({ 0.12, 0.2, 0.34 }, { 0, 0.93, -0.14 }, "f58a1e")
add({ 0.06, 0.26, 0.2 }, { 0, 0.94, -0.16 }, "ffe14a", { neon = true })
add({ 0.1, 0.16, 0.3 }, { 0, 0.82, 0.18 }, "f58a1e")
add({ 0.08, 0.12, 0.26 }, { 0, 0.72, 0.44 }, "e2451c")
pair({ 0.2, 0.17, 0.04 }, { 0.22, 0.42, -0.51 }, "fff6ea")
pair({ 0.11, 0.17, 0.04 }, { 0.18, 0.42, -0.522 }, "2a1a14")
pair({ 0.28, 0.07, 0.06 }, { 0.21, 0.54, -0.52 }, "2a1a14", { rot = { 0, 0, 20 } })
add({ 0.16, 0.05, 0.04 }, { 0, 0.26, -0.52 }, "3a2412")
pair({ 0.04, 0.12, 0.3 }, { 0.44, 0.5, -0.12 }, "fff48a", { neon = true })
pair({ 0.04, 0.1, 0.26 }, { 0.4, 0.34, 0.24 }, "fff48a", { neon = true })
finish("YellowSlime", "Glide", "ffe14a")

-- ===== Slime blindé : dôme trapu, plaques et verrues =====
step(0.9, 0.86, 0.1, 0.42, 0.02, "22408f")
step(1, 0.98, 0, 0.16, 0.03, "2f8fae")
step(0.8, 0.78, 0.42, 0.58, 0.01, "2750a8")
step(0.66, 0.62, 0.58, 0.7, 0.02, "2f62c0")
add({ 0.46, 0.06, 0.42 }, { 0, 0.73, 0.03 }, "3a74d4")
add({ 0.7, 0.44, 0.06 }, { 0, 0.33, -0.42 }, "1e3478")
pair({ 0.17, 0.15, 0.04 }, { 0.17, 0.45, -0.46 }, "f4f6ff")
pair({ 0.07, 0.08, 0.03 }, { 0.14, 0.45, -0.482 }, "141830")
pair({ 0.3, 0.09, 0.09 }, { 0.19, 0.56, -0.46 }, "3f86e0", { rot = { 0, 0, 16 } })
add({ 0.42, 0.045, 0.04 }, { 0, 0.3, -0.46 }, "0e1436")
pair({ 0.045, 0.08, 0.04 }, { 0.22, 0.26, -0.46 }, "0e1436")
pair({ 0.1, 0.1, 0.1 }, { 0.45, 0.32, -0.12 }, "2c2f7c")
pair({ 0.08, 0.08, 0.08 }, { 0.46, 0.22, 0.2 }, "2c2f7c")
pair({ 0.09, 0.08, 0.09 }, { 0.4, 0.5, 0.14 }, "2c2f7c")
pair({ 0.09, 0.07, 0.09 }, { 0.16, 0.78, -0.02 }, "2c2f7c")
add({ 0.12, 0.12, 0.08 }, { -0.14, 0.34, 0.46 }, "2c2f7c")
add({ 0.09, 0.09, 0.08 }, { 0.2, 0.26, 0.46 }, "2c2f7c")
finish("BlueSlime", "Stomp", "2f62c0")

-- ===== Slime toxique : cloche hérissée de piquants =====
step(0.76, 0.74, 0.1, 0.72, 0, "58b030", 0.15)
step(0.94, 0.92, 0, 0.11, 0, "9ad83c")
step(0.6, 0.58, 0.72, 0.84, 0, "7ccc3c", 0.1)
add({ 0.52, 0.56, 0.5 }, { 0, 0.38, 0.02 }, "2c7a24")
add({ 0.56, 0.3, 0.05 }, { 0, 0.54, -0.375 }, "86d23a")
pair({ 0.16, 0.06, 0.04 }, { 0.15, 0.6, -0.402 }, "0c180c", { rot = { 0, 0, 18 } })
add({ 0.36, 0.1, 0.03 }, { 0, 0.48, -0.402 }, "0c180c")
pair({ 0.05, 0.04, 0.02 }, { 0.05, 0.51, -0.42 }, "f4ffe6")
pair({ 0.05, 0.04, 0.02 }, { 0.13, 0.46, -0.42 }, "f4ffe6")
-- Piquants : base large + pointe, orientés vers l'extérieur
local function spike(x: number, y: number, z: number, rx: number, rz: number)
	add({ 0.13, 0.12, 0.13 }, { x, y, z }, "2e8a3a", { rot = { rx, 0, rz } })
	local ax, az = math.rad(rx), math.rad(rz)
	-- direction « haut » de la pièce tournée (X puis Z, comme CFrame.Angles)
	local ux, uy, uz = -math.sin(az), math.cos(ax) * math.cos(az), math.sin(ax) * math.cos(az)
	add({ 0.075, 0.12, 0.075 }, { x + ux * 0.11, y + uy * 0.11, z + uz * 0.11 }, "3fae4a", { rot = { rx, 0, rz } })
end
spike(0, 0.88, 0, 0, 0)
spike(0.24, 0.82, -0.06, 0, -35)
spike(-0.24, 0.82, -0.06, 0, 35)
spike(0.42, 0.58, 0.02, 0, -80)
spike(-0.42, 0.58, 0.02, 0, 80)
spike(0.42, 0.32, -0.1, 0, -90)
spike(-0.42, 0.32, -0.1, 0, 90)
spike(0, 0.7, 0.36, 60, 0)
spike(0.18, 0.42, 0.4, 85, 0)
spike(-0.2, 0.36, 0.4, 85, 0)
pair({ 0.06, 0.06, 0.04 }, { 0.18, 0.24, -0.38 }, "c8f05a", { neon = true })
add({ 0.05, 0.05, 0.04 }, { 0.03, 0.17, -0.38 }, "c8f05a", { neon = true })
finish("GreenSlime", "Hop", "7ccc3c")

-- ===== Slime régénérant : haute cloche violette, pousses et cellules lumineuses =====
step(0.8, 0.78, 0.18, 0.96, 0, "4b259c")
step(1, 0.98, 0, 0.14, 0.01, "7a32c8")
step(0.9, 0.88, 0.14, 0.3, 0.01, "8f3fd8")
step(0.66, 0.62, 0.96, 1.08, 0, "5a35b4")
add({ 0.42, 0.06, 0.4 }, { 0, 1.11, 0 }, "6a48c8")
pair({ 0.16, 0.17, 0.04 }, { 0.2, 0.8, -0.4 }, "ffb0f4", { neon = true })
add({ 0.28, 0.07, 0.04 }, { 0, 0.62, -0.4 }, "180a34")
add({ 0.06, 0.24, 0.06 }, { 0.02, 1.24, 0 }, "6a48c8")
add({ 0.11, 0.11, 0.11 }, { 0.02, 1.4, 0 }, "ff8ae8", { neon = true })
add({ 0.05, 0.12, 0.05 }, { 0.16, 1.18, 0.05 }, "8f5fe0")
add({ 0.05, 0.1, 0.05 }, { -0.14, 1.17, -0.03 }, "8f5fe0")
add({ 0.07, 0.07, 0.04 }, { 0.12, 0.48, -0.4 }, "f070e8", { neon = true })
add({ 0.06, 0.06, 0.04 }, { -0.16, 0.42, -0.4 }, "c050f0", { neon = true })
add({ 0.26, 0.08, 0.04 }, { 0, 0.22, -0.44 }, "ff9af0", { neon = true })
pair({ 0.04, 0.08, 0.08 }, { 0.41, 0.56, 0.1 }, "f070e8", { neon = true })
pair({ 0.04, 0.07, 0.07 }, { 0.41, 0.4, -0.14 }, "c050f0", { neon = true })
add({ 0.08, 0.08, 0.04 }, { 0.14, 0.52, 0.4 }, "f070e8", { neon = true })
add({ 0.07, 0.07, 0.04 }, { -0.12, 0.38, 0.4 }, "c050f0", { neon = true })
finish("PurpleSlime", "Hop", "c050f0")

-- ===== Sujet du Roi : petit cube turquoise aux yeux jaunes =====
step(0.92, 0.9, 0, 0.8, 0, "3fc4b0", 0.25, 0.09)
add({ 0.56, 0.46, 0.54 }, { 0, 0.32, 0.03 }, "1f6f7c")
pair({ 0.16, 0.12, 0.05 }, { 0.2, 0.5, -0.46 }, "ffe85a", { neon = true })
finish("Courtier", "Hop", "3fc4b0")

-- ===== Titan, Roi des slimes : montagne de slimes, couronne d'or, cape royale =====
step(0.62, 0.56, 0.06, 0.52, -0.02, "1f5a68", 0.1, 0.06)
step(0.98, 0.86, 0, 0.05, -0.04, "4fe0c0", 0.2, 0.08)
step(0.8, 0.7, 0.05, 0.22, -0.03, "2c8c8c", 0.25)
step(0.5, 0.46, 0.52, 0.62, 0, "1c4c5c")
-- Colonnes de gelée du devant et des côtés
local columns = {
	{ 0, 0.4, -0.31, 0.15 },
	{ 0.15, 0.34, -0.33, 0.13 },
	{ -0.15, 0.36, -0.33, 0.13 },
	{ 0.28, 0.28, -0.28, 0.12 },
	{ -0.28, 0.3, -0.28, 0.12 },
	{ 0.36, 0.32, -0.12, 0.13 },
	{ -0.36, 0.28, -0.12, 0.13 },
	{ 0.38, 0.24, 0.04, 0.12 },
	{ -0.38, 0.26, 0.04, 0.12 },
}
for _, c in columns do
	add({ c[4], c[2], c[4] }, { c[1], c[2] / 2 + 0.04, c[3] }, "2f8f92", { alpha = 0.2 })
	add({ c[4] - 0.03, 0.02, c[4] - 0.03 }, { c[1], c[2] + 0.05, c[3] }, "62e8cc")
end
-- Petits slimes à ses pieds
local subjects = {
	{ 0.1, -0.46, 0.1 },
	{ -0.12, -0.47, 0.12 },
	{ 0.3, -0.41, 0.11 },
	{ -0.33, -0.4, 0.1 },
	{ 0.46, -0.22, 0.1 },
	{ -0.47, -0.2, 0.11 },
}
for _, s in subjects do
	add({ s[3], s[3], s[3] }, { s[1], s[3] / 2, s[2] }, "49cdb8", { alpha = 0.2 })
	add({ s[3] * 0.7, 0.02, 0.012 }, { s[1], s[3] * 0.62, s[2] - s[3] / 2 - 0.004 }, "f4ff7a", { neon = true })
end
-- Cœur lumineux et épées avalées
add({ 0.12, 0.12, 0.03 }, { 0, 0.42, -0.395 }, "8affe8", { neon = true })
pair({ 0.02, 0.13, 0.015 }, { 0.15, 0.22, -0.402 }, "ffd45a")
pair({ 0.07, 0.02, 0.015 }, { 0.15, 0.185, -0.41 }, "ffd45a")
-- Tête : regard sévère, barbe de gelée
step(0.36, 0.34, 0.62, 0.86, -0.03, "1e5866", nil, 0.04)
pair({ 0.09, 0.04, 0.02 }, { 0.085, 0.77, -0.205 }, "ffe95a", { neon = true })
pair({ 0.14, 0.035, 0.05 }, { 0.09, 0.81, -0.21 }, "2f8a90", { rot = { 0, 0, 14 } })
add({ 0.2, 0.03, 0.02 }, { 0, 0.68, -0.205 }, "0c2830")
pair({ 0.05, 0.08, 0.04 }, { 0.12, 0.66, -0.21 }, "2f8a90")
add({ 0.07, 0.07, 0.04 }, { 0, 0.74, -0.215 }, "2f8a90")
-- Couronne
step(0.42, 0.4, 0.86, 0.92, -0.03, "e0a02c", nil, 0.04)
for _, p in { { 0.18, -0.2 }, { -0.18, -0.2 }, { 0.18, 0.14 }, { -0.18, 0.14 } } do
	add({ 0.07, 0.12, 0.07 }, { p[1], 0.97, p[2] }, "f2b83c")
end
for _, p in { { 0, -0.21 }, { 0, 0.15 }, { 0.19, -0.03 }, { -0.19, -0.03 } } do
	add({ 0.08, 0.16, 0.06 }, { p[1], 0.98, p[2] }, "ffcc50")
end
add({ 0.07, 0.07, 0.03 }, { 0, 0.92, -0.245 }, "e0307a", { neon = true })
pair({ 0.045, 0.045, 0.03 }, { 0.13, 0.9, -0.24 }, "4a9cff", { neon = true })
-- Col de la cape, broche
pair({ 0.24, 0.05, 0.1 }, { 0.15, 0.585, -0.2 }, "e0a02c", { rot = { 0, 0, -16 } })
add({ 0.08, 0.08, 0.05 }, { 0, 0.575, -0.27 }, "e0307a", { neon = true })
add({ 0.56, 0.06, 0.3 }, { 0, 0.6, 0.12 }, "e0a02c")
-- Cape : pans qui descendent vers l'arrière, bordés d'or
local cape = {
	{ 0.6, 0.2, 0.52, 0.24 },
	{ 0.7, 0.18, 0.38, 0.33 },
	{ 0.78, 0.16, 0.25, 0.42 },
	{ 0.84, 0.13, 0.13, 0.52 },
	{ 0.88, 0.06, 0.04, 0.66 },
}
for i, c in cape do
	local depth = if i == 5 then 0.26 else 0.13
	add({ c[1], c[2], depth }, { 0, c[3], c[4] }, if i % 2 == 1 then "5a2458" else "6e2a62")
	pair({ 0.04, c[2] + 0.01, depth + 0.02 }, { c[1] / 2, c[3], c[4] }, "e0a02c")
end
pair({ 0.06, 0.34, 0.3 }, { 0.37, 0.4, 0.14 }, "5a2458", { rot = { 0, 0, 20 } })
add({ 0.94, 0.045, 0.05 }, { 0, 0.035, 0.8 }, "e0a02c")
add({ 0.16, 0.2, 0.02 }, { 0.12, 0.4, 0.405 }, "8c2f6c")
add({ 0.12, 0.14, 0.02 }, { -0.2, 0.26, 0.49 }, "8c2f6c")
finish("TitanSlimeKing", "Stomp", "4fe0c0")

local EnemyModelConfig = {
	MODELS = table.freeze(MODELS),
}

function EnemyModelConfig.get(id: string): EnemyModel?
	return MODELS[id]
end

return table.freeze(EnemyModelConfig)
