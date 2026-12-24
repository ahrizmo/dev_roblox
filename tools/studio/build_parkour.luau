--!strict
-- Générateur des parcours entre le hub et les mondes (à la place des ponts). Outil de construction, PAS mappé par Rojo.
-- Lancement dans Studio (mode Edit) via le MCP `execute_luau`, en collant ce fichier dans une fonction :
--   local Parkour = (function() <contenu de ce fichier> end)()
--   return Parkour.build("EnchantedForest")   -- "AncientDesert", "CursedVolcano", "FrozenMountains", "SkyIslands", "ForgottenDimension" ; remplace Worlds/<Id>/Bridge (ou l'ancien Parkour) par le parcours
--   return Parkour.audit("EnchantedForest")   -- sauts possibles en marchant, faces superposées
-- Le portique (Gate) et le belvédère à mi-chemin de l'ancien pont sont gardés. L'ancien pont doit avoir une copie dans
-- assets/map-backups/ AVANT le premier lancement (<Id>_HubBridge.rbxm).
--
-- Repère d'un parcours : d = distance depuis HubEnd vers l'île, x = décalage à droite, y = hauteur au-dessus du sol du
-- hub (dessus des pièces). Difficulté = longueur des sauts à plat et taille des appuis (voir COURSES).
-- Lu par le jeu : tag ParkourCheckpoint (ParkourService), tags ParkourBounce, ParkourCrumble, ParkourGeyser et ParkourLava (ParkourController),
-- ParkourCloud, ParkourWind et ParkourPhase (Effects/ParkourPlatforms). ParkourIce : la glace garde l'élan.

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

type Step = {
	kind: "Stone"
		| "Stump"
		| "Log"
		| "Bounce"
		| "Deck"
		| "Crumble"
		| "Safe"
		| "SandDeck"
		| "Basalt"
		| "Obsidian"
		| "Geyser"
		| "Curtain"
		| "LavaFloor"
		| "Snow"
		| "Ice"
		| "Icicle"
		| "Marble"
		| "Cloud"
		| "WindBridge"
		| "Dream"
		| "Shard"
		| "Phase",
	d: number,
	x: number,
	y: number,
	w: number, -- largeur (x)
	l: number, -- longueur (d)
	power: number?, -- Geyser : vitesse de lancement (studs/s)
	offset: number?, -- Geyser, Curtain, Cloud, WindBridge, Phase : décalage du cycle (s)
	sway: number?, -- Cloud : amplitude du va-et-vient (studs) ; WindBridge : sens du vent (1 ou -1)
}
type Checkpoint = { d: number, x: number, y: number, w: number, l: number, label: string? }
type Course = {
	sign: string,
	signD: number, -- distance du panneau
	signColor: Color3,
	lampColor: Color3, -- lanternes des checkpoints
	belvedere: { d: number, w: number, l: number }, -- belvédère gardé de l'ancien pont (contrôle des sauts)
	steps: { Step },
	checkpoints: { Checkpoint },
}

local BOUNCE_POWER = 90 -- monte d'environ 20 studs
local CRUMBLE_DELAY = 0.9 -- s entre le premier pas et la chute d'une dalle
local CRUMBLE_RESPAWN = 2.5 -- s avant son retour

-- Volcan : cycles en secondes (client Effects/ParkourHazards), geyser actif 0,8 s sur 3,2 ; rideau 1,3 s sur 3
local GEYSER = { period = 3.2, active = 0.8 }
local CURTAIN = { period = 3, active = 1.3 }

-- Îles célestes : un nuage va et vient en 5 s ; rafales de 1,4 s sur 3,4 (6 studs/s, sur une passerelle de 7)
local CLOUD_PERIOD = 5
local WIND = { period = 3.4, active = 1.4, speed = 6 }
-- Dimension : une dalle manque 1,8 s sur 5 ; deux dalles voisines sont décalées, il y en a toujours une au rendez-vous
local PHASE = { period = 5, active = 1.8 }

-- Parcours décrit en deux moitiés (avant et après le belvédère) : les écarts entre appuis sont répartis également.
-- Un appui : { genre, x, y, largeur, longueur, réglages? } ; `cp` = checkpoint. Le premier touche le hub, le dernier l'île.
type Item = { any }
local function chain(length: number, first: { Item }, second: { Item }): ({ Step }, { Checkpoint })
	local steps: { Step }, checkpoints: { Checkpoint } = {}, {}
	local half = length / 2
	local count = 0
	local function place(items: { Item }, from: number, to: number)
		local total = 0
		for _, item in items do
			total += item[5]
		end
		local gap = (to - from - total) / #items -- autant d'écarts que d'appuis : un seul bout touche la terre ferme
		local cursor = if from == 0 then 0 else from + gap
		for _, item in items do
			local options = item[6] or {}
			local step: any =
				{ kind = item[1], d = cursor + item[5] / 2, x = item[2], y = item[3], w = item[4], l = item[5] }
			step.offset, step.sway = options.offset, options.sway
			table.insert(steps, step)
			if options.cp then
				local last = to == length and item == items[#items]
				local ends = from == 0 and item == items[1] or last
				count += if ends then 0 else 1
				table.insert(checkpoints, {
					d = step.d,
					x = 0,
					y = step.y,
					w = if ends then 30 else 26,
					l = math.min(step.l - 1, 13),
					label = if ends then nil else tostring(count),
				})
			end
			cursor += item[5] + gap
		end
	end
	place(first, 0, half - 12)
	count += 1
	table.insert(checkpoints, { d = half - 6.5, x = 0, y = 0.1, w = 30, l = 9, label = tostring(count) })
	place(second, half + 12, length)
	return steps, checkpoints
end

local START, SAVE, FINISH = { cp = true }, { cp = true }, { cp = true }

local function describe(
	sign: string,
	signColor: string,
	lampColor: string,
	length: number,
	first: { Item },
	second: { Item }
): Course
	local steps, checkpoints = chain(length, first, second)
	return {
		sign = sign,
		signD = 11.5,
		signColor = Color3.fromHex(signColor),
		lampColor = Color3.fromHex(lampColor),
		belvedere = { d = length / 2, w = 17, l = 24 },
		steps = steps,
		checkpoints = checkpoints,
	}
end

local COURSES: { [string]: Course } = {
	-- ★★★ : glace qui glisse (freiner avant le bord), pics de glace étroits mais adhérents
	FrozenMountains = describe(
		"PARCOURS ★★★\nLa glace glisse : freine avant le bord !",
		"2f5f8c",
		"8fe6ff",
		540,
		{
			{ "Snow", 0, 0.1, 14, 14, START },
			{ "Ice", 0, 0.1, 9, 10 },
			{ "Ice", 3, 1.1, 9, 10 },
			{ "Icicle", -2, 2.6, 6, 6 },
			{ "Ice", 1, 3.1, 8, 18 },
			{ "Icicle", 5, 5.1, 6, 6 },
			{ "Snow", 0, 6.1, 14, 12, SAVE },
			{ "Ice", -3, 6.1, 8, 10 },
			{ "Ice", 3, 6.1, 8, 10 },
			{ "Ice", -3, 7.1, 8, 10 },
			{ "Icicle", 1, 9.1, 6, 6 },
			{ "Snow", 0, 11.1, 14, 12, SAVE },
			{ "Ice", 0, 10.1, 7, 26 },
			{ "Icicle", 4, 8.1, 6, 6 },
			{ "Ice", -1, 5.1, 8, 10 },
			{ "Ice", 2, 2.1, 9, 12 },
		},
		{
			{ "Ice", 0, 0.1, 9, 10 },
			{ "Icicle", 4, 2.1, 6, 6 },
			{ "Ice", 0, 3.1, 7, 22 },
			{ "Icicle", -4, 5.1, 6, 6 },
			{ "Icicle", 1, 7.1, 6, 6 },
			{ "Snow", 0, 9.1, 14, 12, SAVE },
			{ "Ice", 3, 9.1, 7, 10 },
			{ "Ice", -3, 10.1, 7, 10 },
			{ "Ice", 3, 11.1, 7, 10 },
			{ "Icicle", -1, 13.1, 6, 6 },
			{ "Snow", 0, 14.1, 14, 12, SAVE },
			{ "Ice", 0, 13.1, 6, 26 },
			{ "Icicle", 4, 10.1, 6, 6 },
			{ "Ice", 0, 7.1, 7, 12 },
			{ "Icicle", -4, 4.1, 6, 6 },
			{ "Snow", 0, 0.1, 14, 14, FINISH },
		}
	),
	-- ★★★★ : nuages qui vont et viennent, passerelles de marbre balayées par le vent
	SkyIslands = describe("PARCOURS ★★★★\nLes nuages bougent, le vent pousse !", "b8862f", "ffe08a", 540, {
		{ "Marble", 0, 0.1, 14, 14, START },
		{ "Cloud", 0, 0.1, 10, 12, { sway = 5, offset = 0 } },
		{ "Cloud", 0, 2.1, 10, 12, { sway = 5, offset = 2.5 } },
		{ "Cloud", 0, 4.1, 10, 12, { sway = 6, offset = 0 } },
		{ "Marble", 0, 5.1, 14, 11, SAVE },
		{ "WindBridge", 0, 5.1, 7, 26, { sway = 1, offset = 0 } },
		{ "Cloud", 0, 7.1, 9, 11, { sway = 6, offset = 1.2 } },
		{ "Cloud", 0, 9.1, 9, 11, { sway = 6, offset = 3.7 } },
		{ "Marble", 0, 11.1, 14, 11, SAVE },
		{ "WindBridge", 0, 10.1, 7, 26, { sway = -1, offset = 1.7 } },
		{ "Cloud", 0, 8.1, 9, 11, { sway = 7, offset = 0 } },
		{ "Cloud", 0, 5.1, 9, 11, { sway = 7, offset = 2.5 } },
		{ "Cloud", 0, 2.1, 10, 12, { sway = 5, offset = 0 } },
	}, {
		{ "Cloud", 0, 1.1, 9, 9, { sway = 6, offset = 0 } },
		{ "Cloud", 0, 3.1, 9, 9, { sway = 7, offset = 2.5 } },
		{ "WindBridge", 0, 4.1, 6, 26, { sway = 1, offset = 0.8 } },
		{ "Marble", 0, 5.1, 14, 11, SAVE },
		{ "Cloud", 0, 7.1, 8, 8, { sway = 6, offset = 0 } },
		{ "Cloud", 0, 9.1, 8, 8, { sway = 6, offset = 1.7 } },
		{ "Cloud", 0, 11.1, 8, 8, { sway = 6, offset = 3.4 } },
		{ "Marble", 0, 13.1, 14, 11, SAVE },
		{ "WindBridge", 0, 12.1, 6, 26, { sway = -1, offset = 0 } },
		{ "WindBridge", 0, 10.1, 6, 26, { sway = 1, offset = 1.7 } },
		{ "Cloud", 0, 7.1, 9, 9, { sway = 7, offset = 0 } },
		{ "Cloud", 0, 3.6, 9, 9, { sway = 7, offset = 2.5 } },
		{ "Marble", 0, 0.1, 14, 14, FINISH },
	}),
	-- ★★★★★★ : dalles qui disparaissent et reviennent, éclats étroits
	ForgottenDimension = describe(
		"PARCOURS ★★★★★★\nLes dalles s'effacent : saute au bon moment !",
		"5a2f7c",
		"ff8af0",
		570,
		{
			{ "Dream", 0, 0.1, 14, 14, START },
			{ "Phase", 0, 0.1, 8, 10, { offset = 0 } },
			{ "Phase", 3, 1.6, 8, 10, { offset = 2.5 } },
			{ "Shard", -2, 3.1, 6, 6 },
			{ "Phase", 2, 4.6, 8, 10, { offset = 0 } },
			{ "Phase", -2, 6.1, 8, 10, { offset = 2.5 } },
			{ "Dream", 0, 7.6, 14, 11, SAVE },
			{ "Phase", -4, 8.1, 7, 9, { offset = 0 } },
			{ "Phase", 2, 9.6, 7, 9, { offset = 3.75 } },
			{ "Phase", -3, 11.1, 7, 9, { offset = 2.5 } },
			{ "Phase", 3, 12.6, 7, 9, { offset = 1.25 } },
			{ "Shard", 0, 14.1, 6, 6 },
			{ "Dream", 0, 15.6, 14, 11, SAVE },
			{ "Phase", 3, 13.1, 7, 9, { offset = 0 } },
			{ "Shard", -2, 11.1, 6, 6 },
			{ "Phase", 2, 8.1, 7, 9, { offset = 2.5 } },
			{ "Phase", -2, 5.1, 7, 9, { offset = 0 } },
			{ "Phase", 0, 2.1, 8, 10, { offset = 2.5 } },
		},
		{
			{ "Phase", 0, 1.1, 7, 9, { offset = 0 } },
			{ "Phase", 4, 2.6, 7, 9, { offset = 3.75 } },
			{ "Shard", 0, 4.1, 6, 6 },
			{ "Phase", -4, 5.6, 7, 9, { offset = 2.5 } },
			{ "Phase", 0, 7.1, 7, 9, { offset = 0 } },
			{ "Dream", 0, 8.6, 14, 11, SAVE },
			{ "Shard", 3, 9.6, 6, 6 },
			{ "Phase", -2, 11.1, 7, 9, { offset = 0 } },
			{ "Shard", 2, 12.6, 6, 6 },
			{ "Phase", -2, 14.1, 7, 9, { offset = 2.5 } },
			{ "Shard", 2, 15.6, 6, 6 },
			{ "Dream", 0, 17.1, 14, 11, SAVE },
			{ "Phase", -3, 15.1, 7, 9, { offset = 0 } },
			{ "Phase", 3, 12.1, 7, 9, { offset = 3.75 } },
			{ "Phase", -3, 9.1, 7, 9, { offset = 2.5 } },
			{ "Phase", 3, 6.1, 7, 9, { offset = 1.25 } },
			{ "Shard", 0, 3.1, 6, 6 },
			{ "Dream", 0, 0.1, 14, 14, FINISH },
		}
	),
	-- ★ : sauts de 3 à 4 studs, appuis de 7 ; champignons rebondissants pour monter
	EnchantedForest = {
		sign = "PARCOURS ★\nTermine-le pour ouvrir le portail",
		signD = 11.5,
		signColor = Color3.fromHex("2f5d34"),
		lampColor = Color3.fromHex("7dffb0"),
		belvedere = { d = 150, w = 17, l = 24 },
		steps = {
			{ kind = "Deck", d = 7, x = 0, y = 0.1, w = 14, l = 14 },
			{ kind = "Stump", d = 21, x = 0, y = 0.1, w = 7, l = 7 },
			{ kind = "Stone", d = 31, x = 4, y = 1.6, w = 7, l = 7 },
			{ kind = "Stump", d = 41.5, x = -1, y = 3.1, w = 7, l = 7 },
			{ kind = "Log", d = 56, x = -1, y = 3.1, w = 4, l = 14 },
			{ kind = "Stone", d = 74, x = 0, y = 3.1, w = 14, l = 14 }, -- checkpoint 1
			{ kind = "Bounce", d = 89, x = 0, y = 3.1, w = 9, l = 9 },
			{ kind = "Stone", d = 104, x = 0, y = 14, w = 12, l = 14 },
			{ kind = "Stump", d = 118.5, x = 4, y = 10.5, w = 7, l = 7 },
			{ kind = "Stone", d = 128.5, x = -2, y = 6.5, w = 7, l = 7 },
			-- d 138 à 162 : belvédère (checkpoint 2)
			{ kind = "Bounce", d = 170, x = 0, y = 0.1, w = 9, l = 9 },
			{ kind = "Bounce", d = 184, x = 2, y = 8.1, w = 9, l = 9 },
			{ kind = "Stone", d = 201, x = 0, y = 18, w = 12, l = 14 }, -- checkpoint 3
			{ kind = "Stump", d = 215, x = -4, y = 15.5, w = 7, l = 7 },
			{ kind = "Log", d = 229, x = -2, y = 13, w = 4, l = 14 },
			{ kind = "Stump", d = 242.5, x = 2, y = 10.5, w = 7, l = 7 },
			{ kind = "Bounce", d = 254, x = 0, y = 8.1, w = 9, l = 9 },
			{ kind = "Stone", d = 269, x = 0, y = 18, w = 12, l = 13 },
			{ kind = "Stone", d = 282.5, x = 2, y = 9.5, w = 7, l = 7 },
			{ kind = "Deck", d = 294, x = 0, y = 0.1, w = 14, l = 8 },
		},
		checkpoints = {
			{ d = 8, x = 0, y = 0.1, w = 14, l = 10 },
			{ d = 74, x = 0, y = 3.1, w = 26, l = 13, label = "1" },
			{ d = 143.5, x = 0, y = 0.1, w = 30, l = 9, label = "2" },
			{ d = 201, x = 0, y = 18, w = 26, l = 13, label = "3" },
			{ d = 296, x = 0, y = 0.1, w = 30, l = 9 },
		},
	},
	-- ★★ : dalles fissurées qui tombent 0,9 s après le premier pas, sauts de 4,5 à 8 studs
	AncientDesert = {
		sign = "PARCOURS ★★\nLes dalles fissurées tombent : ne t'arrête pas !",
		signD = 10.5,
		signColor = Color3.fromHex("9c4d38"),
		lampColor = Color3.fromHex("4ff0e6"),
		belvedere = { d = 110, w = 17, l = 24 },
		steps = {
			{ kind = "SandDeck", d = 6, x = 0, y = 0.1, w = 14, l = 12 },
			{ kind = "Crumble", d = 19.5, x = -2, y = 0.1, w = 6, l = 6 },
			{ kind = "Crumble", d = 30, x = 3, y = 1.1, w = 6, l = 6 },
			{ kind = "Crumble", d = 40.5, x = -2, y = 2.1, w = 6, l = 6 },
			{ kind = "Safe", d = 53, x = 0, y = 3.1, w = 14, l = 10 }, -- checkpoint 1
			{ kind = "Crumble", d = 65.5, x = 3, y = 4.1, w = 6, l = 6 },
			{ kind = "Crumble", d = 76, x = -2, y = 5.1, w = 6, l = 6 },
			{ kind = "Crumble", d = 87, x = 1, y = 4.1, w = 6, l = 6 },
			-- d 98 à 122 : belvédère (checkpoint 2)
			{ kind = "Crumble", d = 130.5, x = 0, y = 1.1, w = 6, l = 6 },
			{ kind = "Crumble", d = 141.5, x = 4, y = 3.1, w = 6, l = 6 },
			{ kind = "Crumble", d = 152, x = -1, y = 5.1, w = 6, l = 6 },
			{ kind = "Safe", d = 165, x = 0, y = 6.1, w = 14, l = 10 }, -- checkpoint 3
			-- pont de dalles : à traverser en courant, il s'écroule derrière le joueur
			{ kind = "Crumble", d = 174.5, x = 0, y = 6.1, w = 5, l = 5 },
			{ kind = "Crumble", d = 179.7, x = 0, y = 6.1, w = 5, l = 5 },
			{ kind = "Crumble", d = 184.9, x = 0, y = 6.1, w = 5, l = 5 },
			{ kind = "Crumble", d = 190.1, x = 0, y = 6.1, w = 5, l = 5 },
			{ kind = "Crumble", d = 201.5, x = -3, y = 4.1, w = 6, l = 6 },
			{ kind = "SandDeck", d = 216, x = 0, y = 0.1, w = 14, l = 8 },
		},
		checkpoints = {
			{ d = 6.5, x = 0, y = 0.1, w = 14, l = 10 },
			{ d = 53, x = 0, y = 3.1, w = 26, l = 9, label = "1" },
			{ d = 103.5, x = 0, y = 0.1, w = 30, l = 9, label = "2" },
			{ d = 165, x = 0, y = 6.1, w = 26, l = 9, label = "3" },
			{ d = 216, x = 0, y = 0.1, w = 30, l = 8 },
		},
	},
	-- ★★★★★ : geysers à prendre au bon moment, rideaux et mares de lave, sauts de 5,5 à 9 studs, 700 studs
	CursedVolcano = {
		sign = "PARCOURS ★★★★★\nMonte sur les geysers, évite la lave !",
		signD = 11.5,
		signColor = Color3.fromHex("7a2e1c"),
		lampColor = Color3.fromHex("ff8a3c"),
		belvedere = { d = 350, w = 17, l = 24 },
		steps = {
			{ kind = "Obsidian", d = 7, x = 0, y = 0.1, w = 14, l = 14 },
			{ kind = "Basalt", d = 23.5, x = -3, y = 1.1, w = 6, l = 6 },
			{ kind = "Basalt", d = 36, x = 3, y = 2.1, w = 6, l = 6 },
			{ kind = "Basalt", d = 48.5, x = -2, y = 3.1, w = 6, l = 6 },
			{ kind = "Basalt", d = 61, x = 2, y = 4.1, w = 6, l = 6 },
			{ kind = "Obsidian", d = 75, x = 0, y = 4.1, w = 14, l = 10 },
			{ kind = "Geyser", d = 90, x = 0, y = 4.1, w = 9, l = 9, power = 100, offset = 0 },
			{ kind = "Basalt", d = 106, x = 0, y = 18, w = 12, l = 10 },
			{ kind = "Basalt", d = 120.5, x = -3, y = 16.1, w = 6, l = 6 },
			{ kind = "Geyser", d = 134, x = 0, y = 14.1, w = 9, l = 9, power = 100, offset = 0 },
			{ kind = "Geyser", d = 151, x = 3, y = 24, w = 9, l = 9, power = 100, offset = 2 },
			{ kind = "Obsidian", d = 169, x = 0, y = 36, w = 14, l = 12 },
			{ kind = "Curtain", d = 188, x = 0, y = 34, w = 7, l = 14, offset = 0 },
			{ kind = "Basalt", d = 205, x = 3, y = 32, w = 6, l = 6 },
			{ kind = "Curtain", d = 222, x = 0, y = 30, w = 7, l = 14, offset = 1 },
			{ kind = "Curtain", d = 243, x = -2, y = 28, w = 7, l = 14, offset = 2 },
			{ kind = "Obsidian", d = 262, x = 0, y = 26, w = 14, l = 10 },
			{ kind = "LavaFloor", d = 285, x = 0, y = 22, w = 9, l = 24 },
			{ kind = "Basalt", d = 307, x = 4, y = 18, w = 6, l = 6 },
			{ kind = "Basalt", d = 319.5, x = -1, y = 12, w = 6, l = 6 },
			{ kind = "Basalt", d = 329.5, x = 1, y = 6, w = 6, l = 6 },
			{ kind = "Geyser", d = 373, x = 0, y = 0.1, w = 9, l = 9, power = 100, offset = 0 },
			{ kind = "Basalt", d = 389.5, x = 0, y = 14.1, w = 10, l = 10 },
			{ kind = "Curtain", d = 408, x = 0, y = 13.1, w = 7, l = 14, offset = 0 },
			{ kind = "LavaFloor", d = 434, x = 2, y = 12.1, w = 9, l = 24 },
			{ kind = "Obsidian", d = 459, x = 0, y = 12.1, w = 14, l = 12 },
			{ kind = "Geyser", d = 475.5, x = 0, y = 12.1, w = 9, l = 9, power = 100, offset = 0 },
			{ kind = "Geyser", d = 492.5, x = 4, y = 22, w = 9, l = 9, power = 100, offset = 2 },
			{ kind = "Geyser", d = 509.5, x = -3, y = 32, w = 9, l = 9, power = 100, offset = 0.8 },
			{ kind = "Basalt", d = 526.5, x = 0, y = 44, w = 12, l = 12 },
			{ kind = "Curtain", d = 546.5, x = 0, y = 42, w = 7, l = 14, offset = 1 },
			{ kind = "Obsidian", d = 565.5, x = 0, y = 40, w = 14, l = 10 },
			{ kind = "Basalt", d = 580, x = 3, y = 35, w = 6, l = 6 },
			{ kind = "Basalt", d = 592.5, x = -2, y = 30, w = 6, l = 6 },
			{ kind = "LavaFloor", d = 614.5, x = 0, y = 25, w = 9, l = 24 },
			{ kind = "Curtain", d = 640, x = 0, y = 20, w = 7, l = 14, offset = 0 },
			{ kind = "Basalt", d = 657.5, x = 3, y = 14, w = 6, l = 6 },
			{ kind = "Basalt", d = 670, x = -1, y = 7, w = 6, l = 6 },
			{ kind = "Obsidian", d = 690, x = 0, y = 0.1, w = 14, l = 20 },
		},
		checkpoints = {
			{ d = 7, x = 0, y = 0.1, w = 14, l = 12 },
			{ d = 75, x = 0, y = 4.1, w = 26, l = 9, label = "1" },
			{ d = 169, x = 0, y = 36, w = 26, l = 11, label = "2" },
			{ d = 262, x = 0, y = 26, w = 26, l = 9, label = "3" },
			{ d = 343.5, x = 0, y = 0.1, w = 30, l = 9, label = "4" },
			{ d = 459, x = 0, y = 12.1, w = 26, l = 11, label = "5" },
			{ d = 565.5, x = 0, y = 40, w = 26, l = 9, label = "6" },
			{ d = 692, x = 0, y = 0.1, w = 30, l = 14 },
		},
	},
}

local C = {
	grass = Color3.fromHex("5f8f3a"),
	moss = Color3.fromHex("4a7a34"),
	dirt = Color3.fromHex("6b4a2e"),
	rock = Color3.fromHex("6e5f50"),
	bark = Color3.fromHex("5a3d24"),
	wood = Color3.fromHex("a07850"),
	ring = Color3.fromHex("c79a68"),
	cap = Color3.fromHex("2fb8ad"),
	rim = Color3.fromHex("7dffb0"),
	sand = Color3.fromHex("e8b066"),
	sandDark = Color3.fromHex("bd6833"),
	clay = Color3.fromHex("d4864a"),
	crack = Color3.fromHex("5b3a26"),
	gold = Color3.fromHex("e0a83a"),
	rune = Color3.fromHex("4ff0e6"),
	stem = Color3.fromHex("e8dcc0"),
	dot = Color3.fromHex("f4fff0"),
	flag = Color3.fromHex("ffd34d"),
	basalt = Color3.fromHex("5c5458"),
	basaltTop = Color3.fromHex("8a8382"),
	basaltDark = Color3.fromHex("332a30"),
	obsidian = Color3.fromHex("3a2f4a"),
	-- Neon : bien plus sombre que voulu, le Bloom l'éclaircit
	lava = Color3.fromHex("e0640c"),
	lavaDark = Color3.fromHex("cc4408"),
	snow = Color3.fromHex("f1f8ff"),
	frozenRock = Color3.fromHex("6f8296"),
	ice = Color3.fromHex("7fd4f2"),
	iceDeep = Color3.fromHex("3f8fc4"),
	marble = Color3.fromHex("f6efe2"),
	marbleShade = Color3.fromHex("d9cbb4"),
	cloud = Color3.fromHex("ffffff"),
	cloudShade = Color3.fromHex("ffd9c2"),
	dream = Color3.fromHex("d8cbe6"),
	void = Color3.fromHex("2c2140"),
	voidLight = Color3.fromHex("4a3568"),
	magenta = Color3.fromHex("b8329e"),
}

local Parkour = {}

local function getWorld(id: string): any
	return (Workspace :: any).Map.Worlds[id]
end

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function decor(p: Part): Part
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	return p
end

-- `at(x, y, d)` : position monde dans le repère du parcours
type At = (number, number, number) -> CFrame

local builders: { [string]: (Instance, Step, At, Random) -> () } = {}

-- Rocher flottant couvert d'herbe
function builders.Stone(m: Instance, s: Step, at: At, rng: Random)
	part(m, "Top", Vector3.new(s.w, 1, s.l), at(s.x, s.y - 0.5, s.d), C.grass, Enum.Material.Grass)
	part(m, "Dirt", Vector3.new(s.w - 0.8, 1.6, s.l - 0.8), at(s.x, s.y - 1.8, s.d), C.dirt, Enum.Material.Ground)
	part(m, "Rock", Vector3.new(s.w * 0.7, 2.4, s.l * 0.7), at(s.x, s.y - 3.8, s.d), C.rock, Enum.Material.Slate)
	part(m, "RockTip", Vector3.new(s.w * 0.35, 2.6, s.l * 0.35), at(s.x, s.y - 6.3, s.d), C.rock, Enum.Material.Slate)
	for _, side in { -1, 1 } do
		local drop = rng:NextNumber(1.5, 3)
		decor(
			part(
				m,
				"Moss",
				Vector3.new(0.5, drop, rng:NextNumber(1.2, 2.4)),
				at(s.x + side * (s.w / 2 + 0.1), s.y - 0.2 - drop / 2, s.d + rng:NextNumber(-s.l / 4, s.l / 4)),
				C.moss,
				Enum.Material.Grass
			)
		)
	end
end

-- Souche géante : cernes sur le dessus, racines dessous
function builders.Stump(m: Instance, s: Step, at: At, _rng: Random)
	part(m, "Bark", Vector3.new(s.w, 4, s.l), at(s.x, s.y - 2.1, s.d), C.bark, Enum.Material.Wood)
	part(m, "Wood", Vector3.new(s.w - 1, 0.6, s.l - 1), at(s.x, s.y - 0.3, s.d), C.wood, Enum.Material.Wood)
	decor(part(m, "Ring", Vector3.new(s.w * 0.4, 0.2, s.l * 0.4), at(s.x, s.y - 0.04, s.d), C.ring, Enum.Material.Wood))
	for _, corner in { { -1, -1 }, { 1, 1 }, { -1, 1 }, { 1, -1 } } do
		local x, d = s.x + corner[1] * (s.w / 2 - 1), s.d + corner[2] * (s.l / 2 - 1)
		decor(part(m, "Root", Vector3.new(1.2, 3, 1.2), at(x, s.y - 5.3, d), C.bark, Enum.Material.Wood))
	end
end

-- Tronc couché, dans le sens de la marche
function builders.Log(m: Instance, s: Step, at: At, _rng: Random)
	part(m, "Trunk", Vector3.new(s.w, 3, s.l), at(s.x, s.y - 1.5, s.d), C.bark, Enum.Material.Wood)
	for _, side in { -1, 1 } do
		decor(
			part(
				m,
				"Cut",
				Vector3.new(s.w - 1, 2, 0.3),
				at(s.x, s.y - 1.5, s.d + side * (s.l / 2)),
				C.ring,
				Enum.Material.Wood
			)
		)
	end
	decor(
		part(
			m,
			"MossStrip",
			Vector3.new(1.6, 0.2, s.l * 0.5),
			at(s.x + 0.8, s.y - 0.04, s.d),
			C.moss,
			Enum.Material.Grass
		)
	)
end

-- Champignon rebondissant : pied fixe + modèle « BounceCap » (animé localement par ParkourController)
function builders.Bounce(m: Instance, s: Step, at: At, _rng: Random)
	part(m, "Stem", Vector3.new(3, 9, 3), at(s.x, s.y - 7, s.d), C.stem)
	decor(part(m, "StemFoot", Vector3.new(4.4, 1.6, 4.4), at(s.x, s.y - 12.2, s.d), C.stem))
	local model = Instance.new("Model")
	model.Name = "BounceCap"
	local cap = part(model, "Cap", Vector3.new(s.w, 1.6, s.l), at(s.x, s.y - 0.8, s.d), C.cap)
	part(model, "Rim", Vector3.new(s.w - 1.6, 0.7, s.l - 1.6), at(s.x, s.y - 1.95, s.d), C.rim, Enum.Material.Neon)
	for _, dot in { { -2.6, -2.2, 1.6 }, { 2.4, -2.6, 1.2 }, { 0.2, 0.3, 2 }, { -2.4, 2.6, 1.2 }, { 2.7, 2.2, 1.6 } } do
		decor(part(model, "Dot", Vector3.new(dot[3], 0.3, dot[3]), at(s.x + dot[1], s.y - 0.06, s.d + dot[2]), C.dot))
	end
	local spores = Instance.new("ParticleEmitter")
	spores.Name = "Spores"
	spores.Enabled = false -- émis par ParkourController au rebond
	spores.Color = ColorSequence.new(C.rim)
	spores.LightEmission = 0.6
	spores.Size = NumberSequence.new(0.5, 0)
	spores.Lifetime = NumberRange.new(0.5, 0.9)
	spores.Speed = NumberRange.new(8, 14)
	spores.SpreadAngle = Vector2.new(60, 60)
	spores.Acceleration = Vector3.new(0, -20, 0)
	spores.EmissionDirection = Enum.NormalId.Top
	spores.Parent = cap
	local light = Instance.new("PointLight")
	light.Color = C.rim
	light.Range = 14
	light.Brightness = 1
	light.Parent = cap
	model.PrimaryPart = cap
	model.WorldPivot = cap.CFrame
	model:SetAttribute("Power", BOUNCE_POWER)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Parent = m
	CollectionService:AddTag(model, "ParkourBounce")
end

-- Dalle fissurée qui tombe (ParkourController) : orange et craquelée, alors que les appuis sûrs sont bordés d'or
function builders.Crumble(m: Instance, s: Step, at: At, rng: Random)
	local model = Instance.new("Model")
	model.Name = "CrumbleTile"
	local slab = part(model, "Slab", Vector3.new(s.w, 1, s.l), at(s.x, s.y - 0.5, s.d), C.clay, Enum.Material.Sandstone)
	for _, crack in { { -0.9, -0.6, 25 }, { 0.8, 0.9, -40 }, { 0.4, -1.4, 80 } } do
		local cf = at(s.x + crack[1], s.y - 0.04, s.d + crack[2])
			* CFrame.Angles(0, math.rad(crack[3] + rng:NextNumber(-12, 12)), 0)
		decor(part(model, "Crack", Vector3.new(0.35, 0.2, s.l * 0.5), cf, C.crack)).CastShadow = false
	end
	decor(
		part(
			model,
			"Chunk",
			Vector3.new(s.w * 0.65, 1.6, s.l * 0.6),
			at(s.x + 0.3, s.y - 1.8, s.d),
			C.sandDark,
			Enum.Material.Sandstone
		)
	)
	decor(
		part(
			model,
			"Chunk",
			Vector3.new(s.w * 0.3, 1.8, s.l * 0.3),
			at(s.x - 0.4, s.y - 3.4, s.d + 0.3),
			C.sandDark,
			Enum.Material.Sandstone
		)
	)
	local dust = Instance.new("ParticleEmitter")
	dust.Name = "Dust"
	dust.Enabled = false -- émis par ParkourController à la chute
	dust.Color = ColorSequence.new(C.sand)
	dust.Size = NumberSequence.new(1.6, 0)
	dust.Lifetime = NumberRange.new(0.4, 0.8)
	dust.Speed = NumberRange.new(4, 9)
	dust.SpreadAngle = Vector2.new(180, 180)
	dust.Parent = slab
	model.PrimaryPart = slab
	model.WorldPivot = slab.CFrame
	model:SetAttribute("Delay", CRUMBLE_DELAY)
	model:SetAttribute("Respawn", CRUMBLE_RESPAWN)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Parent = m
	CollectionService:AddTag(model, "ParkourCrumble")
end

-- Appui sûr : grès bordé d'or, deux petits obélisques côté arrivée du joueur
function builders.Safe(m: Instance, s: Step, at: At, _rng: Random)
	local stone = Enum.Material.Sandstone
	part(m, "Top", Vector3.new(s.w, 1, s.l), at(s.x, s.y - 0.5, s.d), C.sand, stone)
	part(m, "Trim", Vector3.new(s.w + 0.6, 0.5, s.l + 0.6), at(s.x, s.y - 0.8, s.d), C.gold)
	part(m, "Rock", Vector3.new(s.w - 1, 2.4, s.l - 1), at(s.x, s.y - 2.2, s.d), C.clay, stone)
	part(m, "RockTip", Vector3.new(s.w * 0.55, 3, s.l * 0.55), at(s.x, s.y - 4.9, s.d), C.sandDark, stone)
	for _, side in { -1, 1 } do
		local x, d = s.x + side * (s.w / 2 - 1), s.d - s.l / 2 + 1
		part(m, "Obelisk", Vector3.new(1.5, 4.6, 1.5), at(x, s.y + 2.2, d), C.clay, stone)
		part(m, "ObeliskTip", Vector3.new(1, 0.8, 1), at(x, s.y + 4.8, d), C.gold)
		decor(part(m, "Rune", Vector3.new(0.5, 2.4, 1.7), at(x, s.y + 2.4, d), C.rune, Enum.Material.Neon))
	end
end

-- Bout de l'ancien pont du Désert : départ et arrivée
function builders.SandDeck(m: Instance, s: Step, at: At, _rng: Random)
	local stone = Enum.Material.Sandstone
	part(m, "Deck", Vector3.new(s.w, 1, s.l), at(s.x, s.y - 0.5, s.d), C.sand, stone)
	part(m, "Trim", Vector3.new(s.w + 0.6, 0.5, s.l - 0.4), at(s.x, s.y - 0.8, s.d), C.gold)
	part(m, "Under", Vector3.new(s.w - 2, 1.6, s.l - 1), at(s.x, s.y - 1.8, s.d), C.sandDark, stone)
end

-- Bout de l'ancien pont : départ et arrivée
function builders.Deck(m: Instance, s: Step, at: At, _rng: Random)
	part(m, "Deck", Vector3.new(s.w, 1, s.l), at(s.x, s.y - 0.5, s.d), C.wood, Enum.Material.WoodPlanks)
	for _, side in { -1, 1 } do
		part(
			m,
			"Stringer",
			Vector3.new(1.2, 1.4, s.l - 0.6),
			at(s.x + side * 6, s.y - 1.7, s.d),
			C.rock,
			Enum.Material.Slate
		)
	end
end

-- Colonne de basalte : dessus clair, bien lisible au-dessus de la lave
function builders.Basalt(m: Instance, s: Step, at: At, rng: Random)
	part(m, "Top", Vector3.new(s.w, 1, s.l), at(s.x, s.y - 0.5, s.d), C.basaltTop, Enum.Material.Slate)
	part(m, "Column", Vector3.new(s.w - 0.8, 4, s.l - 0.8), at(s.x, s.y - 3, s.d), C.basalt, Enum.Material.Slate)
	local drop = rng:NextNumber(3, 6)
	part(
		m,
		"Tip",
		Vector3.new(s.w * 0.5, drop, s.l * 0.5),
		at(s.x + 0.4, s.y - 5 - drop / 2, s.d - 0.3),
		C.basaltDark,
		Enum.Material.Slate
	)
	decor(
		part(
			m,
			"Vein",
			Vector3.new(0.5, 2.6, s.l - 0.6),
			at(s.x + s.w * 0.2, s.y - 3, s.d),
			C.lavaDark,
			Enum.Material.Neon
		)
	)
end

-- Appui sûr (checkpoints, départ, arrivée) : obsidienne sertie de braise
function builders.Obsidian(m: Instance, s: Step, at: At, _rng: Random)
	part(m, "Top", Vector3.new(s.w, 1, s.l), at(s.x, s.y - 0.5, s.d), C.obsidian, Enum.Material.Slate)
	part(m, "Trim", Vector3.new(s.w + 0.6, 0.4, s.l + 0.6), at(s.x, s.y - 0.7, s.d), C.lavaDark, Enum.Material.Neon)
	part(m, "Rock", Vector3.new(s.w - 1, 3, s.l - 1), at(s.x, s.y - 2.5, s.d), C.basaltDark, Enum.Material.Slate)
	part(m, "Tip", Vector3.new(s.w * 0.5, 4, s.l * 0.5), at(s.x, s.y - 6, s.d), C.basaltDark, Enum.Material.Slate)
	for _, side in { -1, 1 } do
		local x, d = s.x + side * (s.w / 2 - 0.9), s.d - s.l / 2 + 0.9
		part(m, "Shard", Vector3.new(1.3, 3.4, 1.3), at(x, s.y + 1.6, d), C.obsidian, Enum.Material.Slate)
		decor(part(m, "Ember", Vector3.new(0.8, 0.9, 0.8), at(x, s.y + 3.7, d), C.lava, Enum.Material.Neon))
	end
end

local function embers(parent: Instance, spread: number, speed: number)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Embers"
	e.Enabled = false -- émis par ParkourHazards
	e.Color = ColorSequence.new(Color3.fromHex("ffb04a"), Color3.fromHex("d8360c"))
	e.LightEmission = 0.6
	e.Size = NumberSequence.new(0.7, 0)
	e.Lifetime = NumberRange.new(0.5, 1)
	e.Speed = NumberRange.new(speed * 0.6, speed)
	e.SpreadAngle = Vector2.new(spread, spread)
	e.Acceleration = Vector3.new(0, -30, 0)
	e.EmissionDirection = Enum.NormalId.Top
	e.Parent = parent
end

local function hazard(model: Model, primary: Part, tag: string, parent: Instance, attributes: { [string]: number })
	model.PrimaryPart = primary
	model.WorldPivot = primary.CFrame
	for name, value in attributes do
		model:SetAttribute(name, value)
	end
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Parent = parent
	CollectionService:AddTag(model, tag)
end

-- Geyser : cratère bas au ras de la dalle (rien ne dépasse, on s'y tient debout), colonne de lave pendant l'éruption
function builders.Geyser(m: Instance, s: Step, at: At, _rng: Random)
	part(m, "Rock", Vector3.new(s.w - 1.4, 4, s.l - 1.4), at(s.x, s.y - 3.4, s.d), C.basaltDark, Enum.Material.Slate)
	part(m, "Tip", Vector3.new(s.w * 0.45, 4, s.l * 0.45), at(s.x, s.y - 7.4, s.d), C.basaltDark, Enum.Material.Slate)
	local model = Instance.new("Model")
	model.Name = "Geyser"
	local slab = part(model, "Slab", Vector3.new(s.w, 1.4, s.l), at(s.x, s.y - 0.7, s.d), C.basalt, Enum.Material.Slate)
	local vent =
		decor(part(model, "Vent", Vector3.new(4, 0.3, 4), at(s.x, s.y - 0.05, s.d), C.lavaDark, Enum.Material.Neon))
	for _, side in { -1, 1 } do
		decor(
			part(
				model,
				"Crack",
				Vector3.new(2.2, 0.2, 0.6),
				at(s.x + side * 3.1, s.y - 0.03, s.d),
				C.lava,
				Enum.Material.Neon
			)
		)
		decor(
			part(
				model,
				"Crack",
				Vector3.new(0.6, 0.2, 2.2),
				at(s.x, s.y - 0.03, s.d + side * 3.1),
				C.lava,
				Enum.Material.Neon
			)
		)
	end
	for _, jet in { { 3, 12, C.lavaDark }, { 1.6, 17, C.lava } } do
		local column = decor(
			part(
				model,
				"Jet",
				Vector3.new(jet[1], jet[2], jet[1]),
				at(s.x, s.y + jet[2] / 2 + 0.5 - jet[1] / 10, s.d),
				jet[3],
				Enum.Material.Neon
			)
		)
		column.Transparency = 0.35 -- le joueur reste visible dans la colonne
		column.CastShadow = false
	end
	embers(vent, 22, 34)
	hazard(model, slab, "ParkourGeyser", m, {
		Power = s.power or 100,
		Period = GEYSER.period,
		Active = GEYSER.active,
		Offset = s.offset or 0,
	})
end

-- Passerelle barrée par un rideau de lave intermittent, versé par un rocher suspendu
function builders.Curtain(m: Instance, s: Step, at: At, _rng: Random)
	part(m, "Deck", Vector3.new(s.w, 1, s.l), at(s.x, s.y - 0.5, s.d), C.basaltTop, Enum.Material.Slate)
	part(m, "Under", Vector3.new(s.w - 1, 2, s.l - 2), at(s.x, s.y - 2, s.d), C.basaltDark, Enum.Material.Slate)
	part(m, "Spout", Vector3.new(s.w + 3, 3, 5), at(s.x, s.y + 14.5, s.d), C.basalt, Enum.Material.Slate)
	part(m, "SpoutTop", Vector3.new(s.w - 1, 2, 3.4), at(s.x, s.y + 17, s.d), C.basaltDark, Enum.Material.Slate)
	decor(part(m, "Lip", Vector3.new(s.w + 1.4, 0.5, 2.6), at(s.x, s.y + 12.9, s.d), C.lava, Enum.Material.Neon))
	-- Trace au sol : montre où le rideau va tomber
	decor(part(m, "Scorch", Vector3.new(s.w - 0.4, 0.2, 2.6), at(s.x, s.y - 0.04, s.d), C.lavaDark, Enum.Material.Neon))
	local model = Instance.new("Model")
	model.Name = "LavaCurtain"
	local stream = decor(
		part(model, "Jet", Vector3.new(s.w + 0.8, 12.6, 1.8), at(s.x, s.y + 6.4, s.d), C.lava, Enum.Material.Neon)
	)
	stream.Transparency = 0.1
	stream.CastShadow = false
	embers(stream, 60, 14)
	hazard(model, stream, "ParkourLava", m, {
		Period = CURTAIN.period,
		Active = CURTAIN.active,
		Offset = s.offset or 0,
	})
end

-- Passerelle coupée par deux mares de lave à sauter (4 studs) ; 7 studs entre elles : un saut normal (8,7) retombe au sec
function builders.LavaFloor(m: Instance, s: Step, at: At, _rng: Random)
	part(m, "Deck", Vector3.new(s.w, 1, s.l), at(s.x, s.y - 0.5, s.d), C.basaltTop, Enum.Material.Slate)
	part(m, "Under", Vector3.new(s.w - 1, 2.4, s.l - 2), at(s.x, s.y - 2.2, s.d), C.basaltDark, Enum.Material.Slate)
	for i, d in { -7, 4 } do
		local model = Instance.new("Model")
		model.Name = `LavaPool{i}`
		local pool = decor(
			part(
				model,
				"Pool",
				Vector3.new(s.w + 0.3, 0.6, 4),
				at(s.x, s.y - 0.18, s.d + d),
				C.lavaDark,
				Enum.Material.Neon
			)
		)
		pool.CastShadow = false
		hazard(model, pool, "ParkourLava", m, {})
	end
end

-- Appui adhérent (checkpoints, départ, arrivée) : neige sur roche, deux lanternes de glace
function builders.Snow(m: Instance, s: Step, at: At, _rng: Random)
	part(m, "Top", Vector3.new(s.w, 1.2, s.l), at(s.x, s.y - 0.6, s.d), C.snow, Enum.Material.Snow)
	part(m, "Rock", Vector3.new(s.w - 1, 2.6, s.l - 1), at(s.x, s.y - 2.4, s.d), C.frozenRock, Enum.Material.Slate)
	part(m, "Tip", Vector3.new(s.w * 0.55, 4, s.l * 0.55), at(s.x, s.y - 5.5, s.d), C.iceDeep, Enum.Material.Ice)
	part(m, "TipLow", Vector3.new(s.w * 0.28, 4, s.l * 0.28), at(s.x, s.y - 9.3, s.d), C.ice, Enum.Material.Ice)
	for _, side in { -1, 1 } do
		local x, d = s.x + side * (s.w / 2 - 0.9), s.d - s.l / 2 + 0.9
		part(m, "Post", Vector3.new(1.2, 3.2, 1.2), at(x, s.y + 1.5, d), C.frozenRock, Enum.Material.Slate)
		decor(part(m, "Glow", Vector3.new(0.8, 1, 0.8), at(x, s.y + 3.55, d), C.iceDeep, Enum.Material.Neon))
	end
end

-- Plaque de glace : presque aucun frottement, bord blanc pour voir où elle s'arrête
function builders.Ice(m: Instance, s: Step, at: At, _rng: Random)
	local slab = part(m, "IceSlab", Vector3.new(s.w, 1, s.l), at(s.x, s.y - 0.5, s.d), C.ice, Enum.Material.Ice)
	slab.CustomPhysicalProperties = PhysicalProperties.new(0.9, 0.02, 0.05, 100, 1)
	CollectionService:AddTag(slab, "ParkourIce") -- élan gardé par ParkourPlatforms
	part(m, "Frost", Vector3.new(s.w + 0.5, 0.5, s.l + 0.5), at(s.x, s.y - 0.7, s.d), C.snow, Enum.Material.Snow)
	part(m, "Under", Vector3.new(s.w - 1.2, 1.8, s.l - 1.2), at(s.x, s.y - 1.95, s.d), C.iceDeep, Enum.Material.Ice)
	for k = -1, 1 do
		local drop = 2.4 + (k + 1) % 2 * 1.6
		local cf = at(s.x + k * s.w * 0.28, s.y - 2.8 - drop / 2, s.d + k * s.l * 0.22)
		decor(part(m, "Stalactite", Vector3.new(1.3, drop, 1.3), cf, C.ice, Enum.Material.Ice))
	end
end

-- Pic de glace coiffé de neige : étroit, mais on y tient
function builders.Icicle(m: Instance, s: Step, at: At, _rng: Random)
	part(m, "Top", Vector3.new(s.w, 1, s.l), at(s.x, s.y - 0.5, s.d), C.snow, Enum.Material.Snow)
	for i, size in { 0.86, 0.62, 0.36 } do
		local color = if i % 2 == 1 then C.iceDeep else C.ice
		part(
			m,
			"Shaft",
			Vector3.new(s.w * size, 4, s.l * size),
			at(s.x, s.y + 0.9 - i * 3.8, s.d),
			color,
			Enum.Material.Ice
		)
	end
end

-- Appui sûr des Îles célestes : marbre cerclé d'or, deux vasques
function builders.Marble(m: Instance, s: Step, at: At, _rng: Random)
	part(m, "Top", Vector3.new(s.w, 1, s.l), at(s.x, s.y - 0.5, s.d), C.marble, Enum.Material.Marble)
	part(m, "Trim", Vector3.new(s.w + 0.6, 0.5, s.l + 0.6), at(s.x, s.y - 0.8, s.d), C.gold)
	part(
		m,
		"Rock",
		Vector3.new(s.w - 1.4, 2.4, s.l - 1.4),
		at(s.x, s.y - 2.2, s.d),
		C.marbleShade,
		Enum.Material.Marble
	)
	part(m, "Tip", Vector3.new(s.w * 0.5, 3, s.l * 0.5), at(s.x, s.y - 4.9, s.d), C.rock, Enum.Material.Slate)
	for _, side in { -1, 1 } do
		local x, d = s.x + side * (s.w / 2 - 0.9), s.d - s.l / 2 + 0.9
		part(m, "Column", Vector3.new(1.1, 4, 1.1), at(x, s.y + 1.9, d), C.marble, Enum.Material.Marble)
		part(m, "Bowl", Vector3.new(1.7, 0.6, 1.7), at(x, s.y + 4.2, d), C.gold)
	end
end

-- Nuage mobile (ParkourPlatforms) : cinq blocs, déplacé d'un seul tenant
function builders.Cloud(m: Instance, s: Step, at: At, _rng: Random)
	local model = Instance.new("Model")
	model.Name = "MovingCloud"
	local slab = part(model, "Puff", Vector3.new(s.w, 1.4, s.l), at(s.x, s.y - 0.7, s.d), C.cloud)
	for _, puff in { { -0.42, 0.2, 0.5 }, { 0.42, -0.2, 0.5 }, { 0, 0.42, 0.42 }, { 0.05, -0.05, 0.66 } } do
		local drop = if puff[3] > 0.6 then 1.9 else 1.05
		decor(
			part(
				model,
				"Puff",
				Vector3.new(s.w * puff[3], 1.8, s.l * puff[3]),
				at(s.x + puff[1] * s.w, s.y - drop - 0.05, s.d + puff[2] * s.l),
				if puff[3] > 0.6 then C.cloudShade else C.cloud
			)
		)
	end
	model.PrimaryPart = slab
	model.WorldPivot = slab.CFrame
	model:SetAttribute("Sway", s.sway or 5)
	model:SetAttribute("Period", CLOUD_PERIOD)
	model:SetAttribute("Offset", s.offset or 0)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Parent = m
	CollectionService:AddTag(model, "ParkourCloud")
end

-- Passerelle de marbre dans le vent : le volume pousse vers la droite du parcours (sway = 1) ou la gauche (-1)
function builders.WindBridge(m: Instance, s: Step, at: At, _rng: Random)
	part(m, "Deck", Vector3.new(s.w, 1, s.l), at(s.x, s.y - 0.5, s.d), C.marble, Enum.Material.Marble)
	part(m, "Trim", Vector3.new(s.w + 0.5, 0.4, s.l - 0.6), at(s.x, s.y - 0.75, s.d), C.gold)
	part(m, "Under", Vector3.new(s.w - 1.4, 1.4, s.l - 2), at(s.x, s.y - 1.7, s.d), C.marbleShade, Enum.Material.Marble)
	local side = s.sway or 1
	-- Tête de vent dorée, du côté d'où il souffle : on sait vers où se pencher
	for _, d in { -0.3, 0.3 } do
		local x = s.x - side * (s.w / 2 + 4)
		part(m, "Vane", Vector3.new(1.2, 6, 3), at(x, s.y + 2, s.d + d * s.l), C.gold)
		decor(part(m, "VaneMouth", Vector3.new(0.5, 3, 1.6), at(x + side * 0.55, s.y + 3, s.d + d * s.l), C.cloud))
	end
	local turn = if side > 0 then CFrame.identity else CFrame.Angles(0, math.pi, 0)
	local gust = decor(part(m, "Wind", Vector3.new(s.w + 6, 12, s.l), at(s.x, s.y + 5.5, s.d) * turn, C.cloud))
	gust.Transparency = 1
	gust.CastShadow = false
	local e = Instance.new("ParticleEmitter")
	e.Name = "Gusts"
	e.Enabled = false -- allumé par ParkourPlatforms pendant la rafale
	e.Color = ColorSequence.new(C.cloud)
	e.Transparency = NumberSequence.new(0.35, 1)
	e.Size = NumberSequence.new(0.35, 0.1)
	e.Lifetime = NumberRange.new(0.4, 0.6)
	e.Rate = 60
	e.Speed = NumberRange.new(22, 30)
	e.EmissionDirection = Enum.NormalId.Right
	e.SpreadAngle = Vector2.new(4, 4)
	e.Parent = gust
	gust:SetAttribute("Speed", WIND.speed)
	gust:SetAttribute("Period", WIND.period)
	gust:SetAttribute("Active", WIND.active)
	gust:SetAttribute("Offset", s.offset or 0)
	CollectionService:AddTag(gust, "ParkourWind")
end

-- Appui sûr de la Dimension : pierre pâle, deux lanternes magenta
function builders.Dream(m: Instance, s: Step, at: At, _rng: Random)
	part(m, "Top", Vector3.new(s.w, 1, s.l), at(s.x, s.y - 0.5, s.d), C.dream, Enum.Material.Slate)
	part(m, "Trim", Vector3.new(s.w + 0.6, 0.4, s.l + 0.6), at(s.x, s.y - 0.75, s.d), C.magenta, Enum.Material.Neon)
	part(m, "Rock", Vector3.new(s.w - 1.4, 3, s.l - 1.4), at(s.x, s.y - 2.5, s.d), C.void, Enum.Material.Slate)
	part(m, "Tip", Vector3.new(s.w * 0.5, 4, s.l * 0.5), at(s.x, s.y - 6, s.d), C.voidLight, Enum.Material.Slate)
	for _, side in { -1, 1 } do
		local x, d = s.x + side * (s.w / 2 - 0.9), s.d - s.l / 2 + 0.9
		part(m, "Post", Vector3.new(0.9, 3.4, 0.9), at(x, s.y + 1.6, d), C.void, Enum.Material.Slate)
		decor(part(m, "Glow", Vector3.new(1.2, 1.2, 1.2), at(x, s.y + 3.85, d), C.magenta, Enum.Material.Neon))
	end
end

-- Éclat fixe : petit, toujours là
function builders.Shard(m: Instance, s: Step, at: At, _rng: Random)
	part(m, "Top", Vector3.new(s.w, 1, s.l), at(s.x, s.y - 0.5, s.d), C.dream, Enum.Material.Slate)
	part(m, "Core", Vector3.new(s.w - 0.8, 3, s.l - 0.8), at(s.x, s.y - 2.5, s.d), C.voidLight, Enum.Material.Slate)
	part(m, "Tip", Vector3.new(s.w * 0.45, 3, s.l * 0.45), at(s.x, s.y - 5.4, s.d), C.void, Enum.Material.Slate)
end

-- Dalle intermittente (ParkourPlatforms) : verre violet cerné de magenta
function builders.Phase(m: Instance, s: Step, at: At, _rng: Random)
	local model = Instance.new("Model")
	model.Name = "PhaseTile"
	local slab = part(model, "Slab", Vector3.new(s.w, 1, s.l), at(s.x, s.y - 0.5, s.d), C.voidLight)
	for _, side in { -1, 1 } do
		local along, across = Vector3.new(0.5, 0.5, s.l + 0.3), Vector3.new(s.w - 0.8, 0.5, 0.5)
		decor(
			part(model, "Edge", along, at(s.x + side * (s.w / 2 - 0.1), s.y - 0.18, s.d), C.magenta, Enum.Material.Neon)
		)
		decor(
			part(
				model,
				"Edge",
				across,
				at(s.x, s.y - 0.18, s.d + side * (s.l / 2 - 0.1)),
				C.magenta,
				Enum.Material.Neon
			)
		)
	end
	decor(part(model, "Eye", Vector3.new(1.8, 0.2, 1.8), at(s.x, s.y - 0.03, s.d), C.magenta, Enum.Material.Neon))
	model.PrimaryPart = slab
	model.WorldPivot = slab.CFrame
	model:SetAttribute("Period", PHASE.period)
	model:SetAttribute("Active", PHASE.active)
	model:SetAttribute("Offset", s.offset or 0)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Parent = m
	CollectionService:AddTag(model, "ParkourPhase")
end

local function label(face: Part, text: string)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back -- côté joueur (il arrive du hub)
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.3
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextScaled = true
	l.TextColor3 = Color3.fromRGB(255, 244, 214)
	l.FontFace = Font.fromName("BuilderSans", Enum.FontWeight.Bold)
	l.Parent = gui
	gui.Parent = face
end

local function buildSign(m: Instance, x: number, y: number, d: number, at: At, text: string, color: Color3)
	local sign = Instance.new("Model")
	sign.Name = "ParkourSign"
	part(sign, "Post", Vector3.new(0.6, 3.2, 0.6), at(x, y + 1.6, d), C.bark, Enum.Material.Wood)
	label(part(sign, "Board", Vector3.new(5, 2.6, 0.4), at(x, y + 4.4, d), color), text)
	sign.Parent = m
end

local function buildFlag(m: Instance, x: number, y: number, d: number, at: At, text: string, lampColor: Color3)
	local flag = Instance.new("Model")
	flag.Name = "CheckpointFlag"
	decor(part(flag, "Pole", Vector3.new(0.4, 8, 0.4), at(x, y + 4, d), C.bark, Enum.Material.Wood))
	local cloth = decor(part(flag, "Cloth", Vector3.new(3, 2, 0.2), at(x + 1.7, y + 6.8, d), C.flag))
	label(cloth, text)
	local lamp = decor(part(flag, "Lamp", Vector3.new(0.9, 0.9, 0.9), at(x, y + 8.4, d), lampColor, Enum.Material.Neon))
	local light = Instance.new("PointLight")
	light.Color = lampColor
	light.Range = 18
	light.Parent = lamp
	flag.Parent = m
end

function Parkour.build(id: string): string
	local course = COURSES[id]
	assert(course, `aucun parcours décrit pour {id}`)
	local world = getWorld(id)
	local old = world:FindFirstChild("Parkour") or world:FindFirstChild("Bridge")
	assert(old, `{id} : ni Bridge ni Parkour`)
	local hubEnd: Vector3, islandEnd: Vector3 = old:GetAttribute("HubEnd"), old:GetAttribute("IslandEnd")
	local frame = CFrame.lookAt(hubEnd, Vector3.new(islandEnd.X, hubEnd.Y, islandEnd.Z))
	local function at(x: number, y: number, d: number): CFrame
		return frame * CFrame.new(x, y, -d)
	end

	local root = Instance.new("Model")
	root.Name = "Parkour"
	root:SetAttribute("HubEnd", hubEnd)
	root:SetAttribute("IslandEnd", islandEnd)
	for _, name in { "Gate", "Belvedere" } do
		local kept = old:FindFirstChild(name)
		assert(kept, `{id} : {name} introuvable`)
		kept:Clone().Parent = root
	end

	local rng = Random.new(77)
	for i, s in course.steps do
		local m = Instance.new("Model")
		m.Name = string.format("Step%02d_%s", i, s.kind)
		builders[s.kind](m, s, at, rng)
		m.Parent = root
	end

	buildSign(root, 5, 0.1, course.signD, at, course.sign, course.signColor)
	for i, c in course.checkpoints do
		local v = part(root, `Checkpoint{i - 1}`, Vector3.new(c.w, 24, c.l), at(c.x, c.y + 12, c.d), C.flag)
		decor(v)
		v.Transparency = 1
		v.CastShadow = false
		v:SetAttribute("WorldId", id)
		v:SetAttribute("Index", i - 1)
		CollectionService:AddTag(v, "ParkourCheckpoint")
		if c.label then
			buildFlag(root, c.x - 5.5, c.y, c.d + c.l / 2 - 1, at, c.label, course.lampColor)
		end
	end

	root.Parent = world
	old:Destroy()
	local parts, lights = 0, 0
	for _, d in root:GetDescendants() do
		parts += if d:IsA("BasePart") then 1 else 0
		lights += if d:IsA("Light") then 1 else 0
	end
	return `{root:GetFullName()} : {parts} pièces, {lights} lumières`
end

-- Contrôle : chaque saut est faisable en MARCHANT (16 studs/s), et relevé des faces horizontales confondues.
function Parkour.audit(id: string): string
	local out = {}
	local g, walk, jump = 196.2, 16, math.sqrt(2 * 196.2 * 7.2)
	local steps: { any } = table.clone(COURSES[id].steps)
	local rest = COURSES[id].belvedere
	table.insert(steps, { kind = "Belvedere", d = rest.d, x = 0, y = 0.1, w = rest.w, l = rest.l })
	table.sort(steps, function(a, b)
		return a.d < b.d
	end)
	for i = 2, #steps do
		local a, b = steps[i - 1], steps[i]
		local bounce = a.kind == "Bounce" or a.kind == "Geyser"
		local v = if a.kind == "Geyser" then a.power else if bounce then BOUNCE_POWER else jump
		local under = v * v - 2 * g * (b.y - a.y)
		local reach = if under < 0 then -1 else walk * (v + math.sqrt(under)) / g
		-- rebond : depuis le centre du chapeau ; saut : depuis le bord
		local gd = (b.d - b.l / 2) - (if bounce then a.d else a.d + a.l / 2)
		local gx = math.max(0, math.abs(b.x - a.x) - b.w / 2 - (if bounce then 0 else a.w / 2))
		local gap = math.sqrt(math.max(0, gd) ^ 2 + gx * gx)
		table.insert(
			out,
			string.format(
				"%s->%s écart %.1f portée %.1f %s",
				a.kind,
				b.kind,
				gap,
				reach,
				if gap <= reach * 0.9 then "ok" else "TROP LOIN"
			)
		)
	end
	local parts = {}
	for _, p in getWorld(id).Parkour:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 then
			table.insert(parts, p)
		end
	end
	local cases = 0
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { getWorld(id) }
	for i, a in parts do
		for j = i + 1, #parts do
			local b = parts[j]
			if
				(a.Color == b.Color and a.Material == b.Material)
				or (a.Position - b.Position).Magnitude > (a.Size.Magnitude + b.Size.Magnitude) / 2
			then
				continue
			end
			local o = a.CFrame:PointToObjectSpace(b.Position)
			local sa, sb = a.Size / 2, b.Size / 2
			local axes = { "X", "Y", "Z" }
			for _, axis in axes do
				local overlap = true
				for _, other in axes do
					if
						other ~= axis
						and math.abs((o :: any)[other]) >= (sa :: any)[other] + (sb :: any)[other] - 0.02
					then
						overlap = false
					end
				end
				if overlap then
					for _, sign in { -1, 1 } do
						local gap = math.abs((o :: any)[axis] + sign * (sb :: any)[axis] - sign * (sa :: any)[axis])
						if gap < 0.045 then
							cases += 1
							if cases <= 15 then
								table.insert(
									out,
									`faces {axis} : {a.Parent.Name}/{a.Name} - {b.Parent.Name}/{b.Name} ({string.format(
										"%.3f",
										gap
									)})`
								)
							end
						end
					end
				end
			end
		end
	end
	table.insert(out, `{cases} cas de faces confondues`)
	return table.concat(out, "\n")
end

return Parkour
