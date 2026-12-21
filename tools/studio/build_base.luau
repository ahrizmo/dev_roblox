--!strict
-- Générateur d'une base individuelle (tower defense + mécanicien), d'après le plan validé le 21/12/2026.
-- Construit Workspace.Map.Bases.Base<N> pour la parcelle N (1 à 8, 9 à 12 = extension), toujours identique :
-- même code = 8 bases identiques. Outil de construction, PAS mappé par Rojo (dossier tools/) : rien ne tourne en jeu.
--
-- Lancement dans Studio (mode Edit) via le MCP `execute_luau`, en collant ce fichier dans une fonction :
--   local BaseBuilder = (function() <contenu de ce fichier> end)()
--   return BaseBuilder.build(4)              -- construit la base 4 (refuse si elle existe déjà)
--   return BaseBuilder.build(4, { replace = true })   -- la reconstruit
--   return BaseBuilder.overlaps(4)           -- ce qui, dans Workspace.Map, gêne la parcelle 4 (aucune modification)
--   return BaseBuilder.audit(4)              -- faces superposées (z-fighting) dans la base 4
--   return BaseBuilder.clearance(4)          -- hauteur libre < 7.5 au-dessus des sols de la base 4
--
-- Repères (plan validé) : nord = −Z ; parcelle de 60 de large (56 + 2 × 2 de séparation) centrée en X = PLOT_X[N] ;
-- route de 10 de large du fond de la grotte (Z −518) à la ligne de défense (Z −271) ; socles 12 × 12 en X ±16,
-- Z −280 / −298 / −316 / −334 ; estrade (Y 2.65) de Z −271 à −241 ; promenade (Y 8.2) de Z −241 à −225.
-- Les éléments d'amélioration sont rangés dans Tiers/Tier2…Tier8 (attribut Tier) : le serveur (étape 5) n'affichera
-- que ceux dont Tier ≤ niveau de la base. Les socles 1 à 8 portent un cadenas (Lock) et un anneau (Ring) que le serveur
-- montrera / colorera selon le niveau et le monstre posé.

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

-- Centres X des parcelles : 1 à 8 d'ouest en est, puis l'extension à 12 (2 de chaque côté).
local PLOT_X = { -210, -150, -90, -30, 30, 90, 150, 210, -270, 270, -330, 330 }

-- Couleur propre à chaque base (bannières, drapeaux)
local PLOT_COLOR = {
	"d94a4a",
	"e8893a",
	"e8c93a",
	"5cbf4a",
	"3ab8d9",
	"4a6fd9",
	"9a4ad9",
	"d94aa8",
	"3ad9a8",
	"a8763e",
	"e6e6e6",
	"4a4a5a",
}

-- Hauteurs (dessus des sols)
local GY = 0.25 -- sol du champ (0,05 au-dessus du dessus de l'îlot actuel, 0.2)
local ROAD = 0.3 -- dessus de la route et du sol de la grotte
local DECK = 2.65 -- estrade : 4 marches de 0.6 au-dessus du champ
local PROM = 8.2 -- promenade (ancien balcon)

-- Profondeurs (Z)
local Z_PROM_S = -225 -- bord sud de la promenade
local Z_SOUTH = -241 -- bord sud de l'estrade = bord nord de la promenade
local Z_DECK_N = -265 -- bord nord de l'estrade (après les marches avant)
local Z_LINE = -271 -- ligne de défense (cœur de la base)
local Z_CLIFF = -505 -- face de la falaise
local Z_SPAWN_S = -508 -- début du sol de la grotte (fin de la route)
local Z_SPAWN_N = -518 -- fond du sol de la grotte
local Z_END = -540 -- arrière de la falaise

local HALF = 30 -- demi-largeur de la parcelle, séparation comprise
local SLOT_U = 16
local SLOT_Z = { -280, -298, -316, -334 }
local SLOT_HALF = 6

-- Palette
local C = {
	grass = "6aa84f",
	grassDark = "4f8a3a",
	dirt = "7a5a3a",
	stone = "a8a29a",
	stoneDark = "5b5f6e",
	stoneLight = "d6c4a0",
	road = "c9b48a",
	roadEdge = "8a7a5e",
	rock = "6e6a7a",
	rockDark = "4a4656",
	cave = "3a2f4a",
	caveGlow = "7a3ab8",
	wood = "8a5a32",
	woodDark = "6b4a2e",
	roof = "a5502e",
	roofDark = "7e3a20",
	metal = "7d8491",
	metalDark = "4a4d57",
	gold = "ffcf4a",
	crystal = "8ff0ff",
	crystalCore = "4ad9ff",
	neonTeal = "5fe0c8",
	neonRed = "e04a4a",
	neonGreen = "6aff9a",
	lamp = "ffd27a",
	flame = "ff9a3a",
	leaf = "3f8f3a",
	leafLight = "5cb04a",
	skin = "e8b98a",
	cloth = "c9783a",
	clothDark = "3b3f58",
	leather = "7a4a2a",
	cap = "2f5d8a",
}

type Props = { [string]: any }

type Ctx = {
	plot: number,
	xc: number,
	color: string,
	parts: number,
	lights: number,
}

local BaseBuilder = {}

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

local function model(parent: Instance, name: string, attributes: Props?): Model
	local m = Instance.new("Model")
	m.Name = name
	if attributes then
		for key, value in attributes do
			m:SetAttribute(key, value)
		end
	end
	m.Parent = parent
	return m
end

local function apply(instance: Instance, props: Props?)
	if props == nil then
		return
	end
	for key, value in props do
		if key == "Tags" then
			for _, tag in value :: { string } do
				CollectionService:AddTag(instance, tag)
			end
		elseif key == "Attributes" then
			for attribute, attributeValue in value :: Props do
				instance:SetAttribute(attribute, attributeValue)
			end
		else
			(instance :: any)[key] = value
		end
	end
end

-- Pièce par son centre (repère monde) ; la plupart des pièces passent par box() ci-dessous.
local function part(
	ctx: Ctx,
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: string,
	material: Enum.Material?,
	props: Props?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = hex(color)
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	apply(p, props)
	p.Parent = parent
	ctx.parts += 1
	return p
end

-- Pièce par ses bornes, en coordonnées locales de la parcelle (u = X − centre de la parcelle ; y et z = monde).
local function box(
	ctx: Ctx,
	parent: Instance,
	name: string,
	u0: number,
	u1: number,
	y0: number,
	y1: number,
	z0: number,
	z1: number,
	color: string,
	material: Enum.Material?,
	props: Props?
): Part
	assert(u1 > u0 and y1 > y0 and z1 > z0, `bornes inversées : {name}`)
	local size = Vector3.new(u1 - u0, y1 - y0, z1 - z0)
	local center = Vector3.new(ctx.xc + (u0 + u1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
	return part(ctx, parent, name, size, CFrame.new(center), color, material, props)
end

-- Pièce tournée autour de son centre (u, y, z locaux) : cristaux, chaînes, engrenage
local function rotated(
	ctx: Ctx,
	parent: Instance,
	name: string,
	size: Vector3,
	u: number,
	y: number,
	z: number,
	rotation: CFrame,
	color: string,
	material: Enum.Material?,
	props: Props?
): Part
	return part(ctx, parent, name, size, CFrame.new(ctx.xc + u, y, z) * rotation, color, material, props)
end

local function light(ctx: Ctx, parent: BasePart, color: string, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = hex(color)
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = parent
	ctx.lights += 1
end

-- Texte sur une face (enseignes, numéros des socles) ; aucun texte libre de joueur.
local function label(parent: BasePart, face: Enum.NormalId, name: string, text: string, color: string, height: number?)
	local gui = Instance.new("SurfaceGui")
	gui.Name = name
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	local text_ = Instance.new("TextLabel")
	text_.Name = "Text"
	text_.BackgroundTransparency = 1
	text_.Size = UDim2.fromScale(1, height or 1)
	text_.Position = UDim2.fromScale(0, (1 - (height or 1)) / 2)
	text_.Font = Enum.Font.Arcade
	text_.TextScaled = true
	text_.TextColor3 = hex(color)
	text_.TextStrokeTransparency = 0.2
	text_.Text = text
	text_.Parent = gui
	gui.Parent = parent
end

local NO_HIT = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
local MARKER = { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }

local function merge(a: Props, b: Props): Props
	local out = table.clone(a)
	for key, value in b do
		out[key] = value
	end
	return out
end

local Y45 = CFrame.Angles(0, math.rad(45), 0)

local function crystal(
	ctx: Ctx,
	parent: Instance,
	name: string,
	u: number,
	y0: number,
	z: number,
	height: number,
	extra: Props?
)
	local width = height * 0.4
	rotated(
		ctx,
		parent,
		name,
		Vector3.new(width, height, width),
		u,
		y0 + height / 2,
		z,
		Y45,
		C.crystal,
		Enum.Material.Glass,
		if extra then merge({ Transparency = 0.15 }, extra) else { Transparency = 0.15 }
	)
end

------------------------------------------------------------------------------------------------------------------------
-- Sections
------------------------------------------------------------------------------------------------------------------------

-- Sol du champ, séparations basses, bandes de décor
local function buildGround(ctx: Ctx, root: Model)
	local g = model(root, "Ground")
	box(ctx, g, "Field", -HALF, HALF, GY - 4, GY, Z_END, Z_SOUTH, C.grass, Enum.Material.Grass)
	for _, side in { -1, 1 } do
		local u0, u1 = if side < 0 then -HALF else HALF - 2, if side < 0 then -HALF + 2 else HALF
		box(ctx, g, "Curb", u0, u1, GY, GY + 1.2, Z_CLIFF, Z_LINE, C.stone, Enum.Material.Slate)
		box(ctx, g, "Parapet", u0, u1, GY, DECK + 1.2, Z_LINE, Z_SOUTH, C.stone, Enum.Material.Slate)
	end

	local decor = model(root, "FieldDecor")
	-- Buissons voxel (≤ 3 de haut) dans les bandes latérales (u ±23 à ±28), jamais entre la route et les socles
	for _, z in { -300, -345, -390, -440, -485 } do
		for _, side in { -1, 1 } do
			local u = side * 25.5
			box(ctx, decor, "Bush", u - 1.5, u + 1.5, GY, GY + 2.2, z - 1.5, z + 1.5, C.leaf, Enum.Material.Grass)
			box(ctx, decor, "BushTop", u - 1, u + 1, GY + 2.2, GY + 3, z - 1, z + 1, C.leafLight, Enum.Material.Grass)
		end
	end
	-- Lanternes du champ (une sur deux éclaire)
	local lit = true
	for _, z in { -362, -468 } do
		for _, side in { -1, 1 } do
			local u = side * 25.5
			box(
				ctx,
				decor,
				"LanternPost",
				u - 0.4,
				u + 0.4,
				GY,
				GY + 4,
				z - 0.4,
				z + 0.4,
				C.woodDark,
				Enum.Material.Wood
			)
			local lamp = box(
				ctx,
				decor,
				"Lantern",
				u - 0.7,
				u + 0.7,
				GY + 4,
				GY + 5.4,
				z - 0.7,
				z + 0.7,
				C.lamp,
				Enum.Material.Neon
			)
			if lit then
				light(ctx, lamp, C.lamp, 18, 1)
			end
			lit = not lit
		end
	end
end

-- Route, ligne de défense, grotte d'apparition et falaise
local function buildLane(ctx: Ctx, root: Model)
	local r = model(root, "Road")
	box(ctx, r, "Road", -5, 5, -0.1, ROAD, Z_SPAWN_S, Z_LINE, C.road, Enum.Material.Cobblestone)
	box(ctx, r, "EdgeW", -5.5, -5, -0.1, ROAD + 0.05, Z_SPAWN_S, Z_LINE, C.roadEdge, Enum.Material.Slate)
	box(ctx, r, "EdgeE", 5, 5.5, -0.1, ROAD + 0.05, Z_SPAWN_S, Z_LINE, C.roadEdge, Enum.Material.Slate)
	box(ctx, r, "DefenseGlow", -5, 5, ROAD, ROAD + 0.05, Z_LINE - 1.5, Z_LINE - 0.5, C.neonRed, Enum.Material.Neon)
	-- Repère lu par BattleService : centre = fin de la route
	box(
		ctx,
		r,
		"DefenseLine",
		-5,
		5,
		ROAD,
		ROAD + 0.2,
		Z_LINE - 0.5,
		Z_LINE + 0.5,
		C.neonRed,
		nil,
		merge(MARKER, { Tags = { "LaneDefenseLine" } })
	)
	-- Sol de la grotte : son dessus (0.3) = hauteur de marche des ennemis
	box(
		ctx,
		r,
		"EnemySpawn",
		-5,
		5,
		0.1,
		ROAD,
		Z_SPAWN_N,
		Z_SPAWN_S,
		C.cave,
		Enum.Material.Slate,
		{ Tags = { "LaneEnemySpawn" } }
	)

	local cliff = model(root, "Cliff")
	local top = GY + 24
	box(ctx, cliff, "CliffW", -HALF, -6, GY, top, Z_END, Z_CLIFF, C.rock, Enum.Material.Rock)
	box(ctx, cliff, "CliffE", 6, HALF, GY, top, Z_END, Z_CLIFF, C.rock, Enum.Material.Rock)
	box(ctx, cliff, "Lintel", -6, 6, GY + 12, top, Z_END, Z_CLIFF, C.rock, Enum.Material.Rock)
	box(ctx, cliff, "CaveBack", -6, 6, GY, GY + 12, Z_END, Z_END + 5, C.rockDark, Enum.Material.Rock)
	box(
		ctx,
		cliff,
		"CaveGlow",
		-5.5,
		5.5,
		GY + 0.5,
		GY + 11.5,
		Z_END + 5.05,
		Z_END + 5.25,
		C.caveGlow,
		Enum.Material.Neon,
		NO_HIT
	)
	-- Encadrement lumineux de la bouche (devant la face de la falaise)
	box(ctx, cliff, "RimW", -6.4, -6, GY, GY + 12, Z_CLIFF, Z_CLIFF + 0.4, C.caveGlow, Enum.Material.Neon)
	box(ctx, cliff, "RimE", 6, 6.4, GY, GY + 12, Z_CLIFF, Z_CLIFF + 0.4, C.caveGlow, Enum.Material.Neon)
	box(ctx, cliff, "RimTop", -6.4, 6.4, GY + 12, GY + 12.4, Z_CLIFF, Z_CLIFF + 0.4, C.caveGlow, Enum.Material.Neon)
	-- Rochers en gradins sur le dessus (style voxel)
	box(ctx, cliff, "Crest1", -22, -10, top, top + 3, Z_END + 4, Z_CLIFF - 8, C.rockDark, Enum.Material.Rock)
	box(ctx, cliff, "Crest2", 12, 24, top, top + 2, Z_END + 6, Z_CLIFF - 6, C.rockDark, Enum.Material.Rock)
	crystal(ctx, cliff, "CrestCrystal", -16, top + 3, Z_END + 14, 4)
end

-- Un socle : dalle en croix (octogone voxel), anneau, numéro, cadenas
local function buildSlot(ctx: Ctx, parent: Instance, index: number, uc: number, zc: number)
	local s = model(parent, `Slot{index}`, { Slot = index })
	local pad = box(
		ctx,
		s,
		"Pad",
		uc - SLOT_HALF,
		uc + SLOT_HALF,
		GY,
		GY + 0.6,
		zc - 4,
		zc + 4,
		C.stoneLight,
		Enum.Material.Slate,
		{ Tags = { "LaneSlot" }, Attributes = { Slot = index } }
	)
	box(ctx, s, "CapN", uc - 4, uc + 4, GY, GY + 0.6, zc - SLOT_HALF, zc - 4, C.stoneLight, Enum.Material.Slate)
	box(ctx, s, "CapS", uc - 4, uc + 4, GY, GY + 0.6, zc + 4, zc + SLOT_HALF, C.stoneLight, Enum.Material.Slate)
	label(pad, Enum.NormalId.Top, "Number", tostring(index), C.stoneDark, 0.5)

	-- Anneau (Neon) : le serveur le colorera (rareté du monstre posé) ou le cachera (socle verrouillé)
	local ring = model(s, "Ring")
	local y0, y1 = GY + 0.6, GY + 0.7
	box(ctx, ring, "N", uc - 3.9, uc + 3.9, y0, y1, zc - 3.9, zc - 3.3, C.neonTeal, Enum.Material.Neon)
	box(ctx, ring, "S", uc - 3.9, uc + 3.9, y0, y1, zc + 3.3, zc + 3.9, C.neonTeal, Enum.Material.Neon)
	box(ctx, ring, "W", uc - 3.9, uc - 3.3, y0, y1, zc - 3.3, zc + 3.3, C.neonTeal, Enum.Material.Neon)
	box(ctx, ring, "E", uc + 3.3, uc + 3.9, y0, y1, zc - 3.3, zc + 3.3, C.neonTeal, Enum.Material.Neon)

	-- Cadenas et chaînes (sans collision) : montrés tant que le socle est verrouillé
	local lock = model(s, "Lock")
	local ly = GY + 2.6
	box(
		ctx,
		lock,
		"Body",
		uc - 0.9,
		uc + 0.9,
		ly,
		ly + 1.6,
		zc - 0.45,
		zc + 0.45,
		C.metalDark,
		Enum.Material.Metal,
		NO_HIT
	)
	box(
		ctx,
		lock,
		"Keyhole",
		uc - 0.15,
		uc + 0.15,
		ly + 0.5,
		ly + 1.0,
		zc + 0.45,
		zc + 0.55,
		C.gold,
		Enum.Material.Neon,
		NO_HIT
	)
	box(
		ctx,
		lock,
		"ShackleW",
		uc - 0.75,
		uc - 0.4,
		ly + 1.6,
		ly + 2.4,
		zc - 0.2,
		zc + 0.2,
		C.metal,
		Enum.Material.Metal,
		NO_HIT
	)
	box(
		ctx,
		lock,
		"ShackleE",
		uc + 0.4,
		uc + 0.75,
		ly + 1.6,
		ly + 2.4,
		zc - 0.2,
		zc + 0.2,
		C.metal,
		Enum.Material.Metal,
		NO_HIT
	)
	box(
		ctx,
		lock,
		"ShackleTop",
		uc - 0.75,
		uc + 0.75,
		ly + 2.4,
		ly + 2.75,
		zc - 0.2,
		zc + 0.2,
		C.metal,
		Enum.Material.Metal,
		NO_HIT
	)
	for i, angle in { 45, -45 } do
		rotated(
			ctx,
			lock,
			`Chain{i}`,
			Vector3.new(0.35, 0.35, 10.5),
			uc,
			GY + 1.2 + (i - 1) * 0.4,
			zc,
			CFrame.Angles(0, math.rad(angle), 0),
			C.metalDark,
			Enum.Material.Metal,
			NO_HIT
		)
	end
end

local function buildSlots(ctx: Ctx, root: Model)
	local slots = model(root, "Slots")
	-- Ordre de déblocage : gauche / droite en alternant, en partant de la base
	local index = 0
	for _, zc in SLOT_Z do
		for _, side in { -1, 1 } do
			index += 1
			buildSlot(ctx, slots, index, side * SLOT_U, zc)
		end
	end
end

-- Estrade, marches avant, cœur, escalier, promenade, arche d'entrée et enseigne
local function buildDeck(ctx: Ctx, root: Model)
	local d = model(root, "Deck")
	box(
		ctx,
		d,
		"Deck",
		-HALF + 2,
		HALF - 2,
		GY,
		DECK,
		Z_DECK_N,
		Z_SOUTH,
		C.stone,
		Enum.Material.Slate,
		{ Tags = { "LaneBase" } }
	)
	-- 4 marches de 0.6 × 1.5 de chaque côté du cœur
	for k = 1, 4 do
		local z0 = Z_LINE + 1.5 * (k - 1)
		local z1 = Z_LINE + 1.5 * k
		box(ctx, d, `StepW{k}`, -HALF + 2, -8, GY, GY + 0.6 * k, z0, z1, C.stone, Enum.Material.Slate)
		box(ctx, d, `StepE{k}`, 8, HALF - 2, GY, GY + 0.6 * k, z0, z1, C.stone, Enum.Material.Slate)
	end
	-- Tapis devant l'atelier (zone d'interaction du mécanicien)
	box(ctx, d, "WorkshopMat", -26, -12, DECK, DECK + 0.05, -264, -257, C.cap, Enum.Material.Fabric)
	-- Point d'arrivée pour un futur « Voir ma base »
	box(
		ctx,
		d,
		"Arrival",
		-2,
		2,
		DECK,
		DECK + 0.2,
		-262,
		-258,
		C.gold,
		nil,
		merge(MARKER, { Tags = { "BaseArrival" } })
	)

	-- Cœur de la base, sur la ligne de défense : seule cible des ennemis
	local core = model(root, "Core")
	box(ctx, core, "Pedestal1", -8, 8, GY, GY + 1, Z_LINE, Z_DECK_N, C.stoneDark, Enum.Material.Slate)
	box(ctx, core, "Pedestal2", -5, 5, GY + 1, GY + 2, Z_LINE + 1, Z_DECK_N - 1, C.stoneDark, Enum.Material.Slate)
	box(ctx, core, "Pedestal3", -3, 3, GY + 2, DECK, Z_LINE + 1.5, Z_DECK_N - 1.5, C.gold, Enum.Material.Metal)
	local coreZ = (Z_LINE + Z_DECK_N) / 2
	rotated(
		ctx,
		core,
		"Crystal",
		Vector3.new(2.6, 6, 2.6),
		0,
		DECK + 3,
		coreZ,
		Y45,
		C.crystal,
		Enum.Material.Glass,
		{ Transparency = 0.2, Tags = { "BaseCore" } }
	)
	local heart = rotated(
		ctx,
		core,
		"Heart",
		Vector3.new(1.2, 4.5, 1.2),
		0,
		DECK + 3,
		coreZ,
		Y45,
		C.crystalCore,
		Enum.Material.Neon,
		NO_HIT
	)
	light(ctx, heart, C.crystalCore, 16, 1.5)
	for i, side in { -1, 1 } do
		rotated(
			ctx,
			core,
			`SideCrystal{i}`,
			Vector3.new(1, 3, 1),
			side * 2.1,
			DECK + 1.3,
			coreZ,
			CFrame.Angles(0, 0, math.rad(-side * 20)),
			C.crystal,
			Enum.Material.Glass,
			{ Transparency = 0.2 }
		)
	end

	-- Escalier estrade → promenade : 10 marches de 0.555 × 1.5, murets de chaque côté
	local stairs = model(root, "Stairs")
	local rise = (PROM - DECK) / 10
	for j = 1, 10 do
		local z0 = Z_SOUTH - 15 + 1.5 * (j - 1)
		box(ctx, stairs, `Step{j}`, -6, 6, DECK, DECK + rise * j, z0, z0 + 1.5, C.stoneLight, Enum.Material.Slate)
	end
	for s = 1, 5 do
		local z0 = Z_SOUTH - 15 + 3 * (s - 1)
		local topY = DECK + rise * 2 * s + 1
		box(ctx, stairs, `WallW{s}`, -7, -6, DECK, topY, z0, z0 + 3, C.stone, Enum.Material.Slate)
		box(ctx, stairs, `WallE{s}`, 6, 7, DECK, topY, z0, z0 + 3, C.stone, Enum.Material.Slate)
	end

	-- Tronçon de promenade (les tronçons des bases voisines se touchent) et garde-corps au-dessus de l'estrade
	local p = model(root, "Promenade")
	box(ctx, p, "Walk", -HALF, HALF, PROM - 10, PROM, Z_SOUTH, Z_PROM_S, C.stoneLight, Enum.Material.Slate)
	box(ctx, p, "RailW", -HALF, -7, PROM, PROM + 1.2, Z_SOUTH, Z_SOUTH + 1, C.stone, Enum.Material.Slate)
	box(ctx, p, "RailE", 7, HALF, PROM, PROM + 1.2, Z_SOUTH, Z_SOUTH + 1, C.stone, Enum.Material.Slate)

	-- Arche d'entrée (passage 15 × 9) et enseigne « BASE N » + propriétaire, lisible des deux côtés
	local arch = model(root, "Entrance")
	local az0, az1 = Z_SOUTH + 1, Z_SOUTH + 3
	box(ctx, arch, "PillarW", -9.5, -7.5, PROM, PROM + 9, az0, az1, C.stoneDark, Enum.Material.Slate)
	box(ctx, arch, "PillarE", 7.5, 9.5, PROM, PROM + 9, az0, az1, C.stoneDark, Enum.Material.Slate)
	box(ctx, arch, "Lintel", -10, 10, PROM + 9, PROM + 11, az0, az1, C.stoneDark, Enum.Material.Slate)
	local sign = box(
		ctx,
		arch,
		"Sign",
		-7,
		7,
		PROM + 11,
		PROM + 14.5,
		Z_SOUTH + 1.7,
		Z_SOUTH + 2.3,
		C.woodDark,
		Enum.Material.Wood,
		{ Attributes = { Lane = ctx.plot } }
	)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Name = if face == Enum.NormalId.Front then "SignNorth" else "SignSouth"
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0
		local title = Instance.new("TextLabel")
		title.Name = "Title"
		title.BackgroundTransparency = 1
		title.Size = UDim2.fromScale(1, 0.55)
		title.Font = Enum.Font.Arcade
		title.TextScaled = true
		title.TextColor3 = hex(C.gold)
		title.TextStrokeTransparency = 0
		title.Text = `BASE {ctx.plot}`
		title.Parent = gui
		local owner = Instance.new("TextLabel")
		owner.Name = "Owner" -- texte posé par le serveur : DisplayName du propriétaire, ou « Libre »
		owner.BackgroundTransparency = 1
		owner.Position = UDim2.fromScale(0, 0.55)
		owner.Size = UDim2.fromScale(1, 0.4)
		owner.Font = Enum.Font.BuilderSansBold
		owner.TextScaled = true
		owner.TextColor3 = Color3.new(1, 1, 1)
		owner.TextStrokeTransparency = 0.3
		owner.Text = "Libre"
		owner.Parent = gui
		gui.Parent = sign
	end
	-- Bannières aux couleurs de la base (attribut BaseBanner : recolorées par le serveur si besoin)
	for _, u in { -8.5, 8.5 } do
		box(
			ctx,
			arch,
			"BannerS",
			u - 0.8,
			u + 0.8,
			PROM + 2.3,
			PROM + 7.3,
			az1,
			az1 + 0.2,
			ctx.color,
			Enum.Material.Fabric,
			{
				Attributes = { BaseBanner = true },
			}
		)
		box(
			ctx,
			arch,
			"BannerN",
			u - 0.8,
			u + 0.8,
			PROM + 2.3,
			PROM + 7.3,
			az0 - 0.2,
			az0,
			ctx.color,
			Enum.Material.Fabric,
			{
				Attributes = { BaseBanner = true },
			}
		)
	end
end

-- Mécanicien voxel (original) : pieds au centre (u, DECK, z), regard vers le nord
local function buildMechanic(ctx: Ctx, parent: Instance, u: number, z: number)
	local m = model(parent, "Mechanic", { NpcRole = "Mechanic", Lane = ctx.plot })
	local y = DECK
	local function b(
		name: string,
		x0: number,
		x1: number,
		y0: number,
		y1: number,
		z0: number,
		z1: number,
		color: string,
		material: Enum.Material?
	)
		return box(ctx, m, name, u + x0, u + x1, y + y0, y + y1, z + z0, z + z1, color, material, NO_HIT)
	end
	b("BootL", -1.05, -0.05, 0, 0.5, -0.7, 0.5, C.leather)
	b("BootR", 0.05, 1.05, 0, 0.5, -0.7, 0.5, C.leather)
	b("LegL", -1, -0.1, 0.5, 2.6, -0.45, 0.45, C.clothDark, Enum.Material.Fabric)
	b("LegR", 0.1, 1, 0.5, 2.6, -0.45, 0.45, C.clothDark, Enum.Material.Fabric)
	b("Belt", -1.25, 1.25, 2.6, 2.95, -0.7, 0.7, C.leather)
	b("Torso", -1.2, 1.2, 2.95, 5.0, -0.65, 0.65, C.cloth, Enum.Material.Fabric)
	b("Apron", -1.05, 1.05, 2.4, 4.6, -0.85, -0.65, C.leather, Enum.Material.Fabric)
	b("ArmL", -2.0, -1.2, 2.9, 5.0, -0.4, 0.4, C.cloth, Enum.Material.Fabric)
	b("ArmR", 1.2, 2.0, 2.9, 5.0, -0.4, 0.4, C.cloth, Enum.Material.Fabric)
	b("HandL", -2.0, -1.2, 2.3, 2.9, -0.4, 0.4, C.skin)
	b("HandR", 1.2, 2.0, 2.3, 2.9, -0.4, 0.4, C.skin)
	b("Head", -1.0, 1.0, 5.0, 6.9, -0.95, 0.95, C.skin)
	b("Goggles", -1.05, 1.05, 6.05, 6.45, -1.0, 1.0, C.metalDark, Enum.Material.Metal)
	b("LensL", -0.85, -0.2, 6.0, 6.5, -1.15, -1.0, C.crystal, Enum.Material.Neon)
	b("LensR", 0.2, 0.85, 6.0, 6.5, -1.15, -1.0, C.crystal, Enum.Material.Neon)
	b("Mustache", -0.6, 0.6, 5.35, 5.65, -1.1, -0.95, C.woodDark)
	b("Cap", -1.1, 1.1, 6.9, 7.4, -1.05, 1.05, C.cap, Enum.Material.Fabric)
	b("Visor", -0.8, 0.8, 6.9, 7.1, -1.85, -1.05, C.cap, Enum.Material.Fabric)
	b("WrenchHandle", 1.45, 1.75, 0.7, 2.3, -0.3, 0.0, C.metal, Enum.Material.Metal)
	b("WrenchHead", 1.2, 2.0, 0.2, 0.7, -0.3, 0.0, C.metal, Enum.Material.Metal)
	-- Point d'accroche de l'invite « Améliorer la base » (créée et filtrée par le serveur à l'étape 5)
	local anchor = b("PromptAnchor", -1, 1, 3, 5, -0.6, 0.6, C.cloth)
	apply(anchor, merge(MARKER, { Tags = { "BaseMechanic" }, Attributes = { Lane = ctx.plot } }))
	local head = m:FindFirstChild("Head") :: BasePart
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "NameTag"
	billboard.Size = UDim2.fromOffset(160, 36)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	billboard.MaxDistance = 60
	billboard.LightInfluence = 0
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.BuilderSansBold
	text.TextScaled = true
	text.TextColor3 = hex(C.gold)
	text.TextStrokeTransparency = 0.2
	text.Text = "Mécanicien"
	text.Parent = billboard
	billboard.Parent = head
	m.PrimaryPart = anchor
end

-- Atelier au coin sud-ouest de l'estrade (u −28 à −10, Z −253 à −241)
local function buildWorkshop(ctx: Ctx, root: Model)
	local w = model(root, "Workshop")
	local roofY = DECK + 8 -- hauteur libre 8 sous le toit
	box(ctx, w, "WallW", -28, -27, DECK, roofY, -253, Z_SOUTH, C.woodDark, Enum.Material.WoodPlanks)
	box(ctx, w, "PostFront", -11, -10, DECK, roofY, -253, -252, C.woodDark, Enum.Material.Wood)
	box(ctx, w, "PostBack", -11, -10, DECK, roofY, -242, Z_SOUTH, C.woodDark, Enum.Material.Wood)
	box(ctx, w, "Roof", -28, -10, roofY, roofY + 0.6, -253, Z_SOUTH, C.roof, Enum.Material.WoodPlanks)
	box(ctx, w, "RoofTop", -27, -11, roofY + 0.6, roofY + 1.2, -252, Z_SOUTH - 1, C.roofDark, Enum.Material.WoodPlanks)
	local sign = box(ctx, w, "Sign", -26, -12, roofY + 0.6, roofY + 2.6, -253, -252.5, C.wood, Enum.Material.Wood)
	label(sign, Enum.NormalId.Front, "SignText", "AMÉLIORATIONS", C.gold, 0.8)
	local lamp = box(ctx, w, "Lantern", -11, -10, DECK + 4.85, DECK + 6.05, -253.8, -253, C.lamp, Enum.Material.Neon)
	light(ctx, lamp, C.lamp, 16, 1)

	-- Établi + panneau à outils contre le mur de la promenade
	local bench = model(w, "Workbench")
	box(ctx, bench, "Top", -26, -20, DECK + 2.8, DECK + 3.2, -244, Z_SOUTH - 0.5, C.wood, Enum.Material.WoodPlanks)
	for _, u in { -26, -20.4 } do
		for _, z in { -244, Z_SOUTH - 0.9 } do
			box(ctx, bench, "Leg", u, u + 0.4, DECK, DECK + 2.8, z, z + 0.4, C.woodDark, Enum.Material.Wood)
		end
	end
	box(ctx, bench, "Vise", -21.6, -20.6, DECK + 3.2, DECK + 4.0, -243.6, -242.6, C.metalDark, Enum.Material.Metal)
	box(ctx, bench, "Wrench", -25, -23.4, DECK + 3.2, DECK + 3.35, -243.2, -242.8, C.metal, Enum.Material.Metal)
	box(ctx, bench, "HammerHead", -23, -22.2, DECK + 3.2, DECK + 3.6, -242.6, -242.2, C.metalDark, Enum.Material.Metal)
	box(ctx, bench, "HammerHandle", -22.8, -22.4, DECK + 3.2, DECK + 3.4, -243.8, -242.6, C.wood, Enum.Material.Wood)
	box(
		ctx,
		bench,
		"Pegboard",
		-26,
		-20,
		DECK + 3.6,
		PROM - 0.1,
		Z_SOUTH - 0.2,
		Z_SOUTH,
		C.woodDark,
		Enum.Material.WoodPlanks
	)
	for i, u in { -25, -23, -21.2 } do
		box(
			ctx,
			bench,
			`Tool{i}`,
			u - 0.3,
			u + 0.3,
			DECK + 4.0,
			DECK + 5.2,
			Z_SOUTH - 0.4,
			Z_SOUTH - 0.2,
			C.metal,
			Enum.Material.Metal
		)
	end

	-- Machine (manomètre lumineux, cheminée, engrenage qui tourne : tag DecorSpin lu par HubDecorController)
	local machine = model(w, "Machine")
	box(ctx, machine, "Body", -26.5, -22.5, DECK, DECK + 3.5, -251, -247, C.metal, Enum.Material.Metal)
	box(ctx, machine, "Top", -26, -23, DECK + 3.5, DECK + 4.5, -250.5, -247.5, C.metalDark, Enum.Material.Metal)
	box(ctx, machine, "Gauge", -25.2, -24, DECK + 2, DECK + 3.2, -251.1, -251, C.neonGreen, Enum.Material.Neon)
	box(ctx, machine, "Pipe", -23.3, -22.7, DECK + 4.5, DECK + 6.5, -247.9, -247.3, C.metalDark, Enum.Material.Metal)
	local gear = model(machine, "Gear", { SpinSpeed = 40 })
	CollectionService:AddTag(gear, "DecorSpin")
	rotated(
		ctx,
		gear,
		"Wheel",
		Vector3.new(0.4, 2.4, 2.4),
		-24.5,
		DECK + 4.7,
		-249,
		CFrame.Angles(0, 0, math.rad(90)),
		C.gold,
		Enum.Material.Metal,
		{ Shape = Enum.PartType.Cylinder }
	)

	-- Caisses et planches
	box(ctx, w, "Crate", -13.5, -11.2, DECK, DECK + 2.3, -244, -241.7, C.wood, Enum.Material.WoodPlanks)
	box(ctx, w, "CrateSmall", -13.2, -11.5, DECK + 2.3, DECK + 4.0, -243.7, -242, C.wood, Enum.Material.WoodPlanks)
	box(ctx, w, "Planks1", -14, -11, DECK, DECK + 0.3, -249, -247.5, C.wood, Enum.Material.WoodPlanks)
	box(ctx, w, "Planks2", -13.8, -11.2, DECK + 0.3, DECK + 0.6, -248.9, -247.6, C.woodDark, Enum.Material.WoodPlanks)
	box(ctx, w, "Planks3", -13.6, -11.4, DECK + 0.6, DECK + 0.9, -248.8, -247.7, C.wood, Enum.Material.WoodPlanks)

	buildMechanic(ctx, w, -19, -255)
end

-- Jardin à l'est de l'estrade (décors de niveau)
local function buildGarden(ctx: Ctx, root: Model)
	local g = model(root, "Garden")
	box(ctx, g, "Grass", 10, HALF - 2, DECK, DECK + 0.3, -256, Z_SOUTH, C.grassDark, Enum.Material.Grass)
	local top = DECK + 0.3
	box(ctx, g, "Bush", 22, 25, top, top + 2.2, -246, -243, C.leaf, Enum.Material.Grass)
	box(ctx, g, "BushTop", 22.5, 24.5, top + 2.2, top + 3, -245.5, -243.5, C.leafLight, Enum.Material.Grass)
	box(ctx, g, "LanternPost", 11.6, 12.4, top, top + 4, -255.4, -254.6, C.woodDark, Enum.Material.Wood)
	local lamp = box(ctx, g, "Lantern", 11.3, 12.7, top + 4, top + 5.4, -255.7, -254.3, C.lamp, Enum.Material.Neon)
	light(ctx, lamp, C.lamp, 16, 1)
end

-- Éléments d'amélioration, un modèle par niveau (attribut Tier)
local function buildTiers(ctx: Ctx, root: Model)
	local tiers = model(root, "Tiers")
	local function tier(n: number): Model
		return model(tiers, `Tier{n}`, { Tier = n })
	end
	local az0, az1 = Z_SOUTH + 1, Z_SOUTH + 3

	-- 2 : lanternes sur l'arche
	local t2 = tier(2)
	for i, u in { -8.5, 8.5 } do
		box(
			ctx,
			t2,
			"Bracket",
			u - 0.15,
			u + 0.15,
			PROM + 8.6,
			PROM + 8.9,
			az1,
			az1 + 1.4,
			C.metalDark,
			Enum.Material.Metal
		)
		local lamp = box(
			ctx,
			t2,
			"Lantern",
			u - 0.5,
			u + 0.5,
			PROM + 7.4,
			PROM + 8.6,
			az1 + 0.7,
			az1 + 1.7,
			C.lamp,
			Enum.Material.Neon,
			NO_HIT
		)
		if i == 1 then
			light(ctx, lamp, C.lamp, 18, 1)
		end
	end

	-- 3 : premiers cristaux du jardin
	local t3 = tier(3)
	local gardenTop = DECK + 0.3
	crystal(ctx, t3, "Crystal1", 15, gardenTop, -250, 3.5)
	crystal(ctx, t3, "Crystal2", 19, gardenTop, -253, 2.5)
	crystal(ctx, t3, "Crystal3", 26, gardenTop, -250.5, 3)

	-- 4 : bordures dorées (parapets, bord de l'estrade) et drapeaux sur le linteau
	local t4 = tier(4)
	for _, side in { -1, 1 } do
		local u0, u1 = if side < 0 then -HALF else HALF - 2, if side < 0 then -HALF + 2 else HALF
		box(ctx, t4, "ParapetCap", u0, u1, DECK + 1.2, DECK + 1.4, Z_LINE, Z_SOUTH, C.gold, Enum.Material.Metal)
	end
	box(ctx, t4, "EdgeW", -HALF + 2, -8, DECK, DECK + 0.1, Z_DECK_N - 0.6, Z_DECK_N, C.gold, Enum.Material.Metal)
	box(ctx, t4, "EdgeE", 8, HALF - 2, DECK, DECK + 0.1, Z_DECK_N - 0.6, Z_DECK_N, C.gold, Enum.Material.Metal)
	for _, u in { -9, 9 } do
		box(
			ctx,
			t4,
			"FlagPole",
			u - 0.2,
			u + 0.2,
			PROM + 11,
			PROM + 17,
			az0 + 0.8,
			az0 + 1.2,
			C.metalDark,
			Enum.Material.Metal
		)
		box(
			ctx,
			t4,
			"Flag",
			u - (if u < 0 then 2.6 else -0.2),
			u + (if u < 0 then -0.2 else 2.6),
			PROM + 15,
			PROM + 16.8,
			az0 + 0.9,
			az0 + 1.1,
			ctx.color,
			Enum.Material.Fabric,
			merge(NO_HIT, {
				Attributes = { BaseBanner = true },
			})
		)
	end

	-- 5 : piliers à braseros le long des bandes latérales (une flamme sur deux éclaire)
	local t5 = tier(5)
	local lit = true
	for _, z in { -290, -325 } do
		for _, side in { -1, 1 } do
			local u = side * 25.5
			box(
				ctx,
				t5,
				"BrazierBase",
				u - 1.2,
				u + 1.2,
				GY,
				GY + 0.6,
				z - 1.2,
				z + 1.2,
				C.stoneDark,
				Enum.Material.Slate
			)
			box(
				ctx,
				t5,
				"BrazierColumn",
				u - 0.8,
				u + 0.8,
				GY + 0.6,
				GY + 5.1,
				z - 0.8,
				z + 0.8,
				C.stone,
				Enum.Material.Slate
			)
			box(
				ctx,
				t5,
				"BrazierBowl",
				u - 1.3,
				u + 1.3,
				GY + 5.1,
				GY + 5.9,
				z - 1.3,
				z + 1.3,
				C.metalDark,
				Enum.Material.Metal
			)
			local flame = box(
				ctx,
				t5,
				"Flame",
				u - 0.7,
				u + 0.7,
				GY + 5.9,
				GY + 7.5,
				z - 0.7,
				z + 0.7,
				C.flame,
				Enum.Material.Neon,
				NO_HIT
			)
			if lit then
				light(ctx, flame, C.flame, 18, 1.2)
			end
			lit = not lit
		end
	end

	-- 6 : deuxième machine dans l'atelier + arche de cristal au-dessus du cœur
	local t6 = tier(6)
	box(ctx, t6, "Machine2Body", -18, -14, DECK, DECK + 3, -244, -241.5, C.metal, Enum.Material.Metal)
	box(ctx, t6, "Machine2Top", -17.5, -14.5, DECK + 3, DECK + 3.8, -243.6, -241.9, C.metalDark, Enum.Material.Metal)
	box(ctx, t6, "Machine2Gauge", -16.6, -15.4, DECK + 1.4, DECK + 2.4, -244.1, -244, C.neonGreen, Enum.Material.Neon)
	box(
		ctx,
		t6,
		"Machine2Coil",
		-16.4,
		-15.6,
		DECK + 3.8,
		DECK + 5.2,
		-243.2,
		-242.4,
		C.crystalCore,
		Enum.Material.Neon
	)
	local coreZ = (Z_LINE + Z_DECK_N) / 2
	for _, side in { -1, 1 } do
		local u0, u1 = if side < 0 then -8 else 6.5, if side < 0 then -6.5 else 8
		box(
			ctx,
			t6,
			"CrystalColumn",
			u0,
			u1,
			GY + 1,
			GY + 9,
			coreZ - 0.75,
			coreZ + 0.75,
			C.crystal,
			Enum.Material.Glass,
			{
				Transparency = 0.2,
			}
		)
	end
	box(ctx, t6, "CrystalLintel", -8, 8, GY + 9, GY + 10, coreZ - 0.75, coreZ + 0.75, C.crystalCore, Enum.Material.Neon)

	-- 7 : îlots de cristal flottants au-dessus du jardin + bords de route lumineux
	local t7 = tier(7)
	for i, spot in { { 16, 13, -248 }, { 23, 15, -251 } } do
		local islet = model(t7, `Islet{i}`, { SpinSpeed = 10, BobHeight = 0.6, BobSpeed = 0.15 })
		CollectionService:AddTag(islet, "DecorSpin")
		local u, y, z = spot[1], spot[2], spot[3]
		box(
			ctx,
			islet,
			"Rock",
			u - 1.5,
			u + 1.5,
			y - 0.75,
			y + 0.75,
			z - 1.5,
			z + 1.5,
			C.rock,
			Enum.Material.Rock,
			NO_HIT
		)
		box(ctx, islet, "Under", u - 1, u + 1, y - 1.75, y - 0.75, z - 1, z + 1, C.rockDark, Enum.Material.Rock, NO_HIT)
		box(
			ctx,
			islet,
			"Moss",
			u - 1.5,
			u + 1.5,
			y + 0.75,
			y + 0.95,
			z - 1.5,
			z + 1.5,
			C.grass,
			Enum.Material.Grass,
			NO_HIT
		)
		crystal(ctx, islet, "Crystal", u, y + 0.95, z, 2, NO_HIT)
	end
	for _, u in { -5.4, 5.1 } do
		box(
			ctx,
			t7,
			"RoadGlow",
			u,
			u + 0.3,
			ROAD + 0.05,
			ROAD + 0.1,
			Z_SPAWN_S,
			Z_LINE,
			C.neonTeal,
			Enum.Material.Neon,
			NO_HIT
		)
	end

	-- 8 : arche monumentale, cadre doré de l'enseigne, drapeaux, couronne de cristaux autour du cœur
	local t8 = tier(8)
	local oz0, oz1 = Z_SOUTH + 1, Z_SOUTH + 4
	box(ctx, t8, "GrandPillarW", -14, -11, PROM, PROM + 14, oz0, oz1, C.stoneDark, Enum.Material.Slate)
	box(ctx, t8, "GrandPillarE", 11, 14, PROM, PROM + 14, oz0, oz1, C.stoneDark, Enum.Material.Slate)
	box(ctx, t8, "GrandCrown", -15, 15, PROM + 14, PROM + 16, oz0, oz1, C.gold, Enum.Material.Metal)
	crystal(ctx, t8, "CrownCrystal", 0, PROM + 16, (oz0 + oz1) / 2, 4)
	box(
		ctx,
		t8,
		"SignFrameTop",
		-7.3,
		7.3,
		PROM + 14.5,
		PROM + 14.8,
		Z_SOUTH + 1.6,
		Z_SOUTH + 2.4,
		C.gold,
		Enum.Material.Metal
	)
	box(
		ctx,
		t8,
		"SignFrameW",
		-7.3,
		-7,
		PROM + 11,
		PROM + 14.5,
		Z_SOUTH + 1.6,
		Z_SOUTH + 2.4,
		C.gold,
		Enum.Material.Metal
	)
	box(
		ctx,
		t8,
		"SignFrameE",
		7,
		7.3,
		PROM + 11,
		PROM + 14.5,
		Z_SOUTH + 1.6,
		Z_SOUTH + 2.4,
		C.gold,
		Enum.Material.Metal
	)
	for _, u in { -29, 29 } do
		for _, z in { Z_LINE + 1, Z_SOUTH - 10 } do
			box(
				ctx,
				t8,
				"FlagPole",
				u - 0.2,
				u + 0.2,
				DECK + 1.4,
				DECK + 8.4,
				z - 0.2,
				z + 0.2,
				C.metalDark,
				Enum.Material.Metal
			)
			box(
				ctx,
				t8,
				"Flag",
				u - 0.05,
				u + 0.05,
				DECK + 6.4,
				DECK + 8.2,
				z + 0.2,
				z + 2.8,
				ctx.color,
				Enum.Material.Fabric,
				merge(NO_HIT, {
					Attributes = { BaseBanner = true },
				})
			)
		end
	end
	local crown = model(t8, "CoreCrown", { SpinSpeed = 30 })
	CollectionService:AddTag(crown, "DecorSpin")
	local coreCenter = Vector3.new(ctx.xc, DECK + 4, coreZ)
	for i = 0, 3 do
		local a = math.rad(i * 90)
		crystal(ctx, crown, `Orbit{i + 1}`, math.cos(a) * 2.8, DECK + 4.2, coreZ + math.sin(a) * 2.8, 1.6, NO_HIT)
	end
	crown.WorldPivot = CFrame.new(coreCenter)
	local glow = box(
		ctx,
		t8,
		"CoreGlow",
		-0.3,
		0.3,
		DECK + 6.1,
		DECK + 6.5,
		coreZ - 0.3,
		coreZ + 0.3,
		C.crystalCore,
		Enum.Material.Neon,
		NO_HIT
	)
	light(ctx, glow, C.crystalCore, 28, 2)
end

------------------------------------------------------------------------------------------------------------------------
-- API
------------------------------------------------------------------------------------------------------------------------

local function plotCenter(plot: number): number
	local xc = PLOT_X[plot]
	assert(xc ~= nil, `parcelle inconnue : {plot} (1 à {#PLOT_X})`)
	return xc
end

local function basesFolder(): Model
	local map = Workspace:FindFirstChild("Map")
	assert(map, "Workspace.Map introuvable : ouvrir la place Hook Hunters (nouvelle map)")
	local bases = map:FindFirstChild("Bases")
	if bases == nil then
		bases = model(map, "Bases")
	end
	return bases :: Model
end

export type BuildResult = { base: string, parts: number, lights: number, tiers: number }

function BaseBuilder.build(plot: number, options: { replace: boolean? }?): BuildResult
	local xc = plotCenter(plot)
	local bases = basesFolder()
	local existing = bases:FindFirstChild(`Base{plot}`)
	if existing then
		assert(options and options.replace, `Base{plot} existe déjà : passer replace = true pour la reconstruire`)
		existing:Destroy()
	end
	local ctx: Ctx = { plot = plot, xc = xc, color = PLOT_COLOR[plot], parts = 0, lights = 0 }
	-- Construit hors de la map puis rangé d'un coup (un seul ajout pour la réplication et l'historique)
	local root = Instance.new("Model")
	root.Name = `Base{plot}`
	root:SetAttribute("Lane", plot) -- numéro lu par BattleService (attribut Lane d'un ancêtre)
	root:SetAttribute("BaseColor", ctx.color)
	buildGround(ctx, root)
	buildLane(ctx, root)
	buildSlots(ctx, root)
	buildDeck(ctx, root)
	buildWorkshop(ctx, root)
	buildGarden(ctx, root)
	buildTiers(ctx, root)
	root.WorldPivot = CFrame.new(xc, GY, Z_LINE)
	root.Parent = bases
	local tiers = root:FindFirstChild("Tiers")
	return {
		base = root:GetFullName(),
		parts = ctx.parts,
		lights = ctx.lights,
		tiers = if tiers then #tiers:GetChildren() else 0,
	}
end

-- Ce qui, dans Workspace.Map (hors bases), occupe l'emprise de la parcelle : à retirer ou déplacer avant de construire.
-- Ne modifie rien. Regroupé par modèle de 2e / 3e niveau sous Map (ex. Map.BattleArena.Lane2).
-- Dessous rocheux (style de BattleIsland, en gradins) sous les parties des parcelles 1 à 8 qui dépassent de l'îlot
-- actuel (X ±167, Z −523) : bandes ouest et est, et bande du fond. Construit Workspace.Map.Bases.Underside.
local ISLAND_X0, ISLAND_X1, ISLAND_Z0 = -160, 162, -517 -- bords de l'îlot, un peu à l'intérieur (recouvrement caché)
local UNDER_LAYERS = {
	{ top = GY - 4.05, bottom = GY - 11, inset = 0, color = "786e64" },
	{ top = GY - 11.05, bottom = GY - 19, inset = 8, color = "6e655c" },
	{ top = GY - 19.05, bottom = GY - 29, inset = 20, color = "645b53" },
	{ top = GY - 29.05, bottom = GY - 41, inset = 34, color = "5a524a" },
}

function BaseBuilder.buildUnderside(options: { replace: boolean? }?): { parts: number }
	local map = Workspace:FindFirstChild("Map")
	assert(map, "Workspace.Map introuvable")
	local folder = map:FindFirstChild("Bases") :: Instance
	assert(folder, "Workspace.Map.Bases introuvable (construire une base d'abord)")
	local existing = folder:FindFirstChild("Underside")
	if existing then
		assert(options and options.replace, "Underside existe déjà : passer replace = true pour la refaire")
		existing:Destroy()
	end
	local ctx: Ctx = { plot = 0, xc = 0, color = PLOT_COLOR[1], parts = 0, lights = 0 }
	local root = model(folder, "Underside")
	local xMin, xMax = PLOT_X[1] - HALF, PLOT_X[8] + HALF
	-- { x0, x1, z0, z1, bords extérieurs (ouest, est, nord) }
	local strips = {
		{ xMin, ISLAND_X0, Z_END, Z_PROM_S, true, false, true },
		{ ISLAND_X1, xMax, Z_END, Z_PROM_S, false, true, true },
		{ ISLAND_X0, ISLAND_X1, Z_END, ISLAND_Z0, false, false, true },
	}
	for index, strip in strips do
		local x0, x1, z0, z1 = strip[1] :: number, strip[2] :: number, strip[3] :: number, strip[4] :: number
		for layerIndex, layer in UNDER_LAYERS do
			local ax0 = x0 + (if strip[5] then layer.inset else 0)
			local ax1 = x1 - (if strip[6] then layer.inset else 0)
			local az0 = z0 + (if strip[7] then layer.inset else 0)
			local az1 = z1 - layer.inset -- côté hub : l'îlot actuel recouvre déjà ce bord
			if ax1 > ax0 and az1 > az0 then
				box(
					ctx,
					root,
					`Rock{index}_{layerIndex}`,
					ax0,
					ax1,
					layer.bottom,
					layer.top,
					az0,
					az1,
					layer.color,
					Enum.Material.Slate
				)
			end
		end
	end
	return { parts = ctx.parts }
end

function BaseBuilder.overlaps(plot: number): { [string]: number }
	local xc = plotCenter(plot)
	local map = Workspace:FindFirstChild("Map")
	assert(map, "Workspace.Map introuvable")
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local bases = map:FindFirstChild("Bases")
	params.FilterDescendantsInstances = if bases then { bases } else {}
	local center = CFrame.new(xc, 12, (Z_END + Z_PROM_S) / 2)
	local size = Vector3.new(HALF * 2, 30, Z_PROM_S - Z_END)
	local counts: { [string]: number } = {}
	for _, hit in Workspace:GetPartBoundsInBox(center, size, params) do
		if not hit:IsDescendantOf(map) then
			continue
		end
		-- Chemin court : Map.<A>.<B>
		local chain = {}
		local current: Instance? = hit
		while current and current ~= map do
			table.insert(chain, 1, current.Name)
			current = current.Parent
		end
		local key = "Map." .. table.concat(chain, ".", 1, math.min(2, #chain))
		counts[key] = (counts[key] or 0) + 1
	end
	return counts
end

-- Faces superposées (z-fighting) entre pièces non tournées de la base : faces de même sens à moins de 0,045,
-- qui se recouvrent, de couleur ou de matériau différents, visibles. Les repères invisibles sont ignorés.
function BaseBuilder.audit(plot: number): { string }
	local base = basesFolder():FindFirstChild(`Base{plot}`)
	assert(base, `Base{plot} introuvable`)
	type Box = { part: BasePart, lo: Vector3, hi: Vector3 }
	local boxes: { Box } = {}
	for _, d in base:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.9 then
			local r = d.CFrame - d.CFrame.Position
			if r:FuzzyEq(CFrame.identity, 1e-4) then
				local half = d.Size / 2
				table.insert(boxes, { part = d, lo = d.CFrame.Position - half, hi = d.CFrame.Position + half })
			end
		end
	end
	local function comp(v: Vector3, axis: number): number
		return if axis == 1 then v.X elseif axis == 2 then v.Y else v.Z
	end
	local function overlap1(a0: number, a1: number, b0: number, b1: number): number
		return math.min(a1, b1) - math.max(a0, b0)
	end
	local issues: { string } = {}
	for i = 1, #boxes do
		local a = boxes[i]
		for j = i + 1, #boxes do
			local b = boxes[j]
			if a.part.Color == b.part.Color and a.part.Material == b.part.Material then
				continue
			end
			for axis = 1, 3 do
				local o1, o2 = if axis == 1 then 2 else 1, if axis == 3 then 2 else 3
				local s1 = overlap1(comp(a.lo, o1), comp(a.hi, o1), comp(b.lo, o1), comp(b.hi, o1))
				local s2 = overlap1(comp(a.lo, o2), comp(a.hi, o2), comp(b.lo, o2), comp(b.hi, o2))
				if s1 <= 0.01 or s2 <= 0.01 then
					continue
				end
				for _, side in { "lo", "hi" } do
					local va = comp((a :: any)[side], axis)
					local vb = comp((b :: any)[side], axis)
					if math.abs(va - vb) < 0.045 then
						local axisName = if axis == 1 then "X" elseif axis == 2 then "Y" else "Z"
						table.insert(
							issues,
							`{a.part:GetFullName()} / {b.part:GetFullName()} : face {side} {axisName} = {string.format(
								"%.2f",
								va
							)}`
						)
					end
				end
			end
		end
	end
	return issues
end

-- Hauteur libre : grille de 2 studs ; sur chaque sol marchable de la base, rayon vers le haut de 7.5.
-- Les obstacles trouvés sont regroupés par nom (meubles et décors attendus : établi, caisses…).
function BaseBuilder.clearance(plot: number): { [string]: { count: number, min: number } }
	local xc = plotCenter(plot)
	local base = basesFolder():FindFirstChild(`Base{plot}`)
	assert(base, `Base{plot} introuvable`)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { base }
	params.RespectCanCollide = true
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Include
	overlap.FilterDescendantsInstances = { base }
	overlap.RespectCanCollide = true
	local found: { [string]: { count: number, min: number } } = {}
	for x = xc - HALF + 1.3, xc + HALF - 1, 2 do
		for z = Z_END + 1.3, Z_PROM_S - 1, 2 do
			-- Tous les sols empilés sur cette colonne (toit, puis estrade dessous, etc.)
			local fromY = 60
			for _ = 1, 8 do
				local down = Workspace:Raycast(Vector3.new(x, fromY, z), Vector3.new(0, -(fromY + 10), 0), params)
				if down == nil then
					break
				end
				fromY = down.Position.Y - 0.05
				if down.Normal.Y < 0.7 then
					continue
				end
				-- Sol enfoui (dessus d'une pièce recouvert par une autre, ex. le champ sous l'estrade) : ignoré
				local probe = CFrame.new(down.Position + Vector3.new(0, 0.3, 0))
				if #Workspace:GetPartBoundsInBox(probe, Vector3.new(0.1, 0.1, 0.1), overlap) > 0 then
					continue
				end
				local up = Workspace:Raycast(down.Position + Vector3.new(0, 0.05, 0), Vector3.new(0, 7.5, 0), params)
				if up then
					local key = up.Instance:GetFullName()
					local entry = found[key] or { count = 0, min = math.huge }
					entry.count += 1
					entry.min = math.min(entry.min, up.Distance)
					found[key] = entry
				end
			end
		end
	end
	return found
end

return BaseBuilder
