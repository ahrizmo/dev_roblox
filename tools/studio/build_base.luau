--!strict
-- Générateur d'une base individuelle (tower defense + mécanicien), d'après le plan validé le 21/12/2026.
-- Refait le 22/12/2026 (demande du porteur) : hydre de pierre à 8 têtes (une par voie), crêtes entre les voies, fort à
-- la couleur de la base. La géométrie du combat (route, socles, ligne de défense, estrade, promenade) n'a pas changé.
-- Construit Workspace.Map.Bases.Base<N> pour la parcelle N (1 à 8, 9 à 12 = extension) : même plan partout, seuls la
-- couleur, les cornes et le petit décor (graine = numéro de base) varient. Outil de construction, PAS mappé par Rojo (dossier tools/) : rien ne tourne en jeu.
--
-- Lancement dans Studio (mode Edit) via le MCP `execute_luau`, en collant ce fichier dans une fonction :
--   local BaseBuilder = (function() <contenu de ce fichier> end)()
--   return BaseBuilder.build(4)              -- construit la base 4 (refuse si elle existe déjà)
--   return BaseBuilder.build(4, { replace = true })   -- la reconstruit
--   BaseBuilder.buildRidges() ; BaseBuilder.buildHydra() ; BaseBuilder.buildUnderside()   -- ensembles communs
--   return BaseBuilder.overlaps(4)           -- ce qui, dans Workspace.Map, gêne la parcelle 4 (aucune modification)
--   return BaseBuilder.audit(4)              -- faces superposées (z-fighting) dans la base 4
--   return BaseBuilder.clearance(4)          -- hauteur libre < 7.5 au-dessus des sols de la base 4
--
-- Repères (plan validé) : nord = −Z ; parcelle de 60 de large (56 + 2 × 2 de séparation) centrée en X = PLOT_X[N] ;
-- route de 10 de large du fond de la gueule (Z −518) à la ligne de défense (Z −271) ; socles 12 × 12 en X ±16,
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
local Z_JAW = -484 -- bout de la langue : la route pavée s'arrête là
local Z_SPAWN_S = -508 -- début du sol de la gueule (fin de la route)
local Z_SPAWN_N = -518 -- fond du sol de la gueule
local Z_END = -540 -- arrière des têtes
local BRIDGE_HALF = 9 -- demi-ouverture du garde-corps devant le chemin du hub (X = 0)

local HALF = 30 -- demi-largeur de la parcelle, séparation comprise
local SLOT_U = 16
local SLOT_Z = { -280, -298, -316, -334 }
local SLOT_HALF = 6

-- Palette
-- Pas de matériau Metal (il reflète le ciel, l'or vire au vert) ; pas de Neon clair (blanc avec le Bloom)
local C = {
	grass = "5f9e48",
	grassDark = "4f8a3a",
	stone = "a48c68",
	stoneLight = "b89e78",
	stoneDark = "6e5a48",
	slab = "a08a68",
	slabLight = "b09a76",
	slabDark = "57496a",
	road = "7a6548",
	roadEdge = "6e5a48",
	ridge = "7d6c5c",
	rock = "5c5168",
	rockDark = "473e55",
	mossDark = "4d4a5e",
	dead = "4a3b42",
	scale = "566a72",
	scaleDark = "43545e",
	scaleLight = "7b9090",
	belly = "93a096",
	horn = "cdb98e",
	bone = "e2d3ac",
	gum = "6e2a44",
	tongue = "a83452",
	cave = "1e1628",
	caveGlow = "5a1f9c",
	wood = "8c5e3a",
	woodDark = "5f3f2a",
	woodLight = "a8784c",
	metal = "7d8491",
	metalDark = "4a4d57",
	gold = "f0a828",
	goldDark = "c98618",
	night = "232a44",
	crystal = "4fc3dc",
	neonRed = "d83a3a",
	neonGreen = "3ccf6a",
	lamp = "ffb347",
	flame = "ff7a1f",
	leaf = "3f8f3a",
	leafLight = "5cb04a",
	skin = "e8b98a",
	cloth = "c9783a",
	clothDark = "3b3f58",
	leather = "7a4a2a",
	cap = "2f5d8a",
}

local M = Enum.Material
local HEAD = 1.28 -- échelle de la mâchoire haute des têtes d'hydre

-- Cornes des têtes (repère de la mâchoire haute, côté +X) : dressées, enroulées vers l'avant, couchées vers l'arrière
local HORNS = {
	{ Vector3.new(9, 13, 6), Vector3.new(13, 20, 0), Vector3.new(15, 28, -3), Vector3.new(14, 35, 1) },
	{ Vector3.new(10, 12, 4), Vector3.new(17, 16, -2), Vector3.new(20, 14, 8), Vector3.new(18, 11, 17) },
	{ Vector3.new(8, 13, 4), Vector3.new(10, 19, -4), Vector3.new(14, 23, -13), Vector3.new(19, 25, -21) },
}

type Props = { [string]: any }

type Ctx = {
	plot: number,
	xc: number,
	color: string, -- couleur de la base
	glow: string, -- même teinte, saturée, pour le Neon
	dark: string,
	roof: string,
	leaf: string,
	leafLight: string,
	rng: Random,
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
	text_.Font = Enum.Font.FredokaOne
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

-- Prisme hexagonal (3 pavés tournés, même couleur) : rappel des écailles du hub. Renvoie le pavé non tourné.
local function hexPrism(
	ctx: Ctx,
	parent: Instance,
	name: string,
	u: number,
	y0: number,
	y1: number,
	z: number,
	apothem: number,
	color: string,
	material: Enum.Material?,
	props: Props?
): Part
	local size = Vector3.new(apothem * 2, y1 - y0, apothem * 2 / math.sqrt(3))
	local first: Part? = nil
	for i = 0, 2 do
		local p = rotated(
			ctx,
			parent,
			name,
			size,
			u,
			(y0 + y1) / 2,
			z,
			CFrame.Angles(0, math.rad(60 * i), 0),
			color,
			material,
			if i == 0 then props else nil
		)
		first = first or p
	end
	return first :: Part
end

-- Poutre entre deux points du monde (cornes, cous, griffes)
local function beam(
	ctx: Ctx,
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	width: number,
	height: number,
	color: string,
	material: Enum.Material?,
	props: Props?
): Part
	local size = Vector3.new(width, height, (b - a).Magnitude)
	return part(ctx, parent, name, size, CFrame.lookAt((a + b) / 2, b), color, material, props)
end

-- Toit à deux pans (faîtage le long de X) : deux dalles inclinées, faîtière, pignons en gradins
local function gableRoof(
	ctx: Ctx,
	parent: Instance,
	u0: number,
	u1: number,
	eave: number,
	z: number,
	half: number,
	rise: number,
	color: string,
	ridgeColor: string
)
	local angle = math.atan2(rise, half)
	local length = math.sqrt(half * half + rise * rise) + 0.8
	for _, side in { -1, 1 } do
		rotated(
			ctx,
			parent,
			if side < 0 then "RoofN" else "RoofS",
			Vector3.new(u1 - u0, 0.8, length),
			(u0 + u1) / 2,
			eave + rise / 2,
			z + side * half / 2,
			CFrame.Angles(side * angle, 0, 0),
			color,
			M.WoodPlanks
		)
	end
	box(ctx, parent, "Ridge", u0 - 0.3, u1 + 0.3, eave + rise - 0.1, eave + rise + 0.8, z - 0.6, z + 0.6, ridgeColor)
	for _, u in { u0 + 0.6, u1 - 1.4 } do
		box(ctx, parent, "Gable1", u, u + 0.8, eave - 0.4, eave + rise * 0.4, z - half * 0.55, z + half * 0.55, C.wood)
		box(
			ctx,
			parent,
			"Gable2",
			u,
			u + 0.8,
			eave + rise * 0.4,
			eave + rise * 0.75,
			z - half * 0.22,
			z + half * 0.22,
			C.wood
		)
	end
end

-- Toit en flèche (étages de blocs) avec boule dorée
local function spire(
	ctx: Ctx,
	parent: Instance,
	u: number,
	y: number,
	z: number,
	half: number,
	height: number,
	color: string
)
	local step = height / 4
	for i = 0, 3 do
		local h = half * (1 - i * 0.24)
		box(ctx, parent, "Spire", u - h, u + h, y + step * i, y + step * (i + 1), z - h, z + h, color, M.WoodPlanks)
	end
	rotated(ctx, parent, "Finial", Vector3.new(0.9, 1.6, 0.9), u, y + height + 0.7, z, Y45, C.gold, nil, NO_HIT)
end

-- Mélange de deux couleurs (teintes propres à la base)
local function mix(a: string, b: string, t: number): string
	return hex(a):Lerp(hex(b), t):ToHex()
end

------------------------------------------------------------------------------------------------------------------------
-- Sections
------------------------------------------------------------------------------------------------------------------------

-- Sol : de l'herbe fraîche (base) à la terre corrompue (gueule), avec des plaques irrégulières aux transitions
local BANDS = {
	{ z = Z_SOUTH, color = "5f9e48", material = M.Grass },
	{ z = -352, color = "7d8f45", material = M.Grass },
	{ z = -412, color = "6f6348", material = M.Ground },
	{ z = -462, color = "4a3f55", material = M.Ground },
}

local function buildGround(ctx: Ctx, root: Model)
	local g = model(root, "Ground")
	for i, band in BANDS do
		local z0 = if BANDS[i + 1] then BANDS[i + 1].z else Z_END
		box(ctx, g, "Field", -HALF, HALF, GY - 4, GY, z0, band.z, band.color, band.material)
	end
	-- Plaques : la couleur du voisin déborde de chaque côté d'une transition
	for i = 2, #BANDS do
		for k = 0, 5 do
			local side = if k % 2 == 0 then -1 else 1
			local u = side * ctx.rng:NextNumber(10, 23)
			local w, d = ctx.rng:NextNumber(5, 9), ctx.rng:NextNumber(5, 11)
			local north = k < 3
			local z = BANDS[i].z + (if north then -d / 2 - 0.5 else d / 2 + 0.5)
			local source = BANDS[if north then i - 1 else i]
			local top = GY + 0.05 * (1 + k // 2)
			local half = math.min(w / 2, HALF - math.abs(u), math.abs(u) - 6)
			box(ctx, g, "Patch", u - half, u + half, GY - 0.3, top, z - d / 2, z + d / 2, source.color, source.material)
		end
	end
	for _, side in { -1, 1 } do
		local u0, u1 = if side < 0 then -HALF else HALF - 2, if side < 0 then -HALF + 2 else HALF
		box(ctx, g, "Parapet", u0, u1, GY, DECK + 1.2, Z_LINE, Z_SOUTH, C.stone, M.Slate)
	end

	local decor = model(root, "FieldDecor")
	-- Touffes et fleurs près de la base, rochers au milieu, ossements et cristaux près de la gueule
	for k = 1, 16 do
		local z = -356 - k * 7.4 + ctx.rng:NextNumber(-2, 2)
		local side = if k % 2 == 0 then -1 else 1
		local u = side * ctx.rng:NextNumber(9, 22)
		local spin = CFrame.Angles(0, ctx.rng:NextNumber(0, math.pi), 0)
		if z > -412 then
			local s = ctx.rng:NextNumber(1.6, 2.8)
			rotated(ctx, decor, "Bush", Vector3.new(s * 1.5, s, s * 1.3), u, GY + s / 2 - 0.1, z, spin, C.leaf, M.Grass)
			rotated(ctx, decor, "Flower", Vector3.new(0.7, 0.7, 0.7), u, GY + s + 0.1, z, spin, ctx.color, nil, NO_HIT)
		elseif z > -446 then
			local s = ctx.rng:NextNumber(1.6, 3.4)
			rotated(
				ctx,
				decor,
				"Boulder",
				Vector3.new(s * 1.6, s, s * 1.2),
				u,
				GY + s / 2 - 0.2,
				z,
				spin,
				C.rock,
				M.Slate
			)
		else
			-- Côte plantée dans le sol, courbée vers la route
			local base = Vector3.new(ctx.xc + u, GY - 0.3, z)
			local knee = base + Vector3.new(side * 0.8, 3.6, 0)
			beam(ctx, decor, "Rib", base, knee, 0.9, 0.9, C.bone)
			beam(ctx, decor, "Rib", knee, knee + Vector3.new(-side * 2.2, 2, 0), 0.7, 0.7, C.bone)
		end
	end
	-- Lampadaires de la base au milieu du champ, un sur deux éclaire
	for i, side in { -1, 1 } do
		local u, z = side * 23.6, -354
		box(ctx, decor, "PostFoot", u - 0.8, u + 0.8, GY, GY + 0.8, z - 0.8, z + 0.8, C.stoneDark, M.Slate)
		box(ctx, decor, "LanternPost", u - 0.35, u + 0.35, GY + 0.8, GY + 6.4, z - 0.35, z + 0.35, C.woodDark, M.Wood)
		local lamp = box(ctx, decor, "Lantern", u - 0.7, u + 0.7, GY + 6.4, GY + 7.9, z - 0.7, z + 0.7, C.lamp, M.Neon)
		box(ctx, decor, "LanternCap", u - 1, u + 1, GY + 7.9, GY + 8.4, z - 1, z + 1, ctx.dark, M.WoodPlanks)
		if i == 1 then
			light(ctx, lamp, C.lamp, 20, 1)
		end
	end
end

-- Route pavée : dalles irrégulières, de plus en plus sombres et cassées vers la gueule
local function buildLane(ctx: Ctx, root: Model)
	local r = model(root, "Road")
	box(ctx, r, "Road", -5, 5, -0.1, ROAD, Z_SPAWN_S, Z_LINE, C.road, M.Ground)
	local z = Z_LINE - 2.4
	local row = 0
	while z - 7 > Z_JAW do
		row += 1
		local depth = ctx.rng:NextNumber(5.4, 7)
		local t = math.clamp((Z_LINE - z) / 215, 0, 1)
		local split = ctx.rng:NextNumber(-1.8, 1.8)
		for i, span in { { -4.8, split - 0.2 }, { split + 0.2, 4.8 } } do
			if t < 0.45 or ctx.rng:NextNumber() > (t - 0.35) * 0.8 then
				local shade = mix(if (row + i) % 2 == 0 then C.slab else C.slabLight, C.slabDark, t)
				local top = ROAD + 0.05 + 0.05 * ((row + i) % 2)
				box(ctx, r, "Slab", span[1], span[2], ROAD - 0.1, top, z - depth, z, shade, M.Slate)
			end
		end
		z -= depth + 0.4
	end
	for _, side in { -1, 1 } do
		local u0, u1 = if side < 0 then -5.8 else 5, if side < 0 then -5 else 5.8
		box(ctx, r, "Edge", u0, u1, -0.1, ROAD + 0.25, Z_JAW, Z_LINE, C.roadEdge, M.Slate)
	end
	box(ctx, r, "DefenseGlow", -5, 5, ROAD, ROAD + 0.15, Z_LINE - 1.6, Z_LINE - 0.6, C.neonRed, M.Neon)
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
	-- Sol de la gueule : son dessus (0.3) = hauteur de marche des ennemis
	box(ctx, r, "EnemySpawn", -5, 5, 0.1, ROAD, Z_SPAWN_N, Z_SPAWN_S, C.gum, M.Slate, { Tags = { "LaneEnemySpawn" } })
end

-- Tête d'hydre pétrifiée : les ennemis sortent de sa gueule (passage 14 × 13.5 au plus étroit)
local function buildHead(ctx: Ctx, root: Model)
	local head = model(root, "HydraHead")
	local tilt = math.rad(ctx.rng:NextNumber(6, 9))
	local frame = CFrame.new(ctx.xc, 14, -534) * CFrame.Angles(-tilt, 0, 0)
	-- Repère de la mâchoire haute : y = 0 au palais, +Z vers le museau
	local function up(
		name: string,
		x: number,
		y: number,
		z: number,
		size: Vector3,
		color: string,
		rotation: CFrame?,
		material: Enum.Material?,
		props: Props?
	): Part
		local cframe = frame * CFrame.new(x * HEAD, y * HEAD, z * HEAD) * (rotation or CFrame.identity)
		return part(ctx, head, name, size * HEAD, cframe, color, material or M.Slate, props)
	end
	up("Skull", 0, 5.5, 5, Vector3.new(25, 11, 28), C.scale)
	up("SkullTop", 0, 11.6, 2, Vector3.new(17, 3, 22), C.scaleDark)
	up("Snout", 0, 4, 27, Vector3.new(21, 8, 19), C.scale)
	up("SnoutTip", 0, 3.4, 40, Vector3.new(17, 6.6, 10), C.scale)
	up("Bridge", 0, 8.4, 29, Vector3.new(7, 1.6, 20), C.scaleLight)
	up("Palate", 0, -0.2, 20, Vector3.new(15, 0.6, 46), C.gum)
	for _, side in { -1, 1 } do
		up("Lip", side * 10.6, 0.9, 20, Vector3.new(1.6, 2.6, 33), C.scaleLight)
		up("Nostril", side * 4.6, 6.6, 42.6, Vector3.new(2.6, 1.4, 3), C.scaleDark, CFrame.Angles(0, side * 0.3, 0))
		up("Socket", side * 7.6, 11.4, 17.5, Vector3.new(8.4, 6.6, 9), C.scaleDark)
		local slant = CFrame.Angles(0, 0, math.rad(side * 14))
		-- Œil aux couleurs de la base : on repère sa voie de loin
		up("Eye", side * 7.4, 11.4, 22.1, Vector3.new(6.4, 3.2, 0.6), ctx.glow, slant, M.Neon, NO_HIT)
		up("Pupil", side * 7.1, 11.4, 22.4, Vector3.new(0.9, 3, 0.5), C.cave, slant, nil, NO_HIT)
		up("Brow", side * 7.8, 14.6, 18.6, Vector3.new(10, 2.2, 10.5), C.scale, slant)
		up("CheekFin", side * 14, 6, -1, Vector3.new(1.2, 8, 11), C.scaleDark, CFrame.Angles(0, side * -0.45, 0))
		up("CheekFin", side * 14.4, 3, 7, Vector3.new(1.2, 5, 8), C.scaleLight, CFrame.Angles(0, side * -0.4, 0))
		-- Crocs
		up("Fang", side * 6.9, -1.6, 43.4, Vector3.new(2.2, 4, 2.2), C.bone)
		up("FangTip", side * 6.9, -4.6, 43.4, Vector3.new(1.3, 2.6, 1.3), C.bone)
		up("Tooth", side * 2.3, -1, 43.8, Vector3.new(1.6, 2.2, 1.6), C.bone)
		for i, z in { 20, 26, 32, 37.5 } do
			local length = if i % 2 == 0 then 3.6 else 2.4
			up("Tooth", side * 8.6, -length / 2 + 0.2, z, Vector3.new(1.5, length, 1.7), C.bone)
		end
		-- Cornes : trois formes selon la base
		local shape = HORNS[(ctx.plot - 1) % #HORNS + 1]
		for i = 1, #shape - 1 do
			local a, b = shape[i], shape[i + 1]
			beam(
				ctx,
				head,
				"Horn",
				frame * (Vector3.new(a.X * side, a.Y, a.Z) * HEAD),
				frame * (Vector3.new(b.X * side, b.Y, b.Z) * HEAD),
				6 - i * 1.4,
				6 - i * 1.4,
				if i == #shape - 1 then ctx.color else C.horn
			)
		end
		-- Mâchoire basse, de part et d'autre de la route
		local function side_(a: number, b: number): (number, number)
			return if side < 0 then -b else a, if side < 0 then -a else b
		end
		local u0, u1 = side_(7, 15.4)
		box(ctx, head, "Hinge", u0, u1, GY - 0.5, 15, Z_END + 0.2, -517, C.scale, M.Slate)
		u0, u1 = side_(7, 13)
		box(ctx, head, "Jaw", u0, u1, GY - 0.5, 3.6, -517, -489, C.scale, M.Slate)
		u0, u1 = side_(7.05, 11.4)
		box(ctx, head, "JawTip", u0, u1, GY - 0.5, 2.8, -489, -483, C.scaleLight, M.Slate)
		for i, z in { -486, -492, -498, -504, -510 } do
			local base = if i == 1 then 2.8 else 3.6
			local h = if i % 2 == 1 then 3.4 else 2
			local u = side * 9
			box(ctx, head, "LowTooth", u - 0.8, u + 0.8, base - 0.3, base + h, z - 0.9, z + 0.9, C.bone)
		end
	end
	for i, spot in { { 13.6, 9 }, { 13.8, 2 }, { 13.4, -5 } } do
		up("Crest", 0, spot[1], spot[2], Vector3.new(1.8, 7 - i, 5), ctx.color, CFrame.Angles(-0.5, 0, 0))
	end
	-- Fond de la gorge et langue fourchue posée sur la route
	box(ctx, head, "Throat", -7, 7, GY - 0.5, 16, Z_END + 0.3, Z_END + 4, C.cave, M.Slate)
	local glow =
		box(ctx, head, "ThroatGlow", -5.5, 5.5, GY + 0.6, 12.5, Z_END + 4, Z_END + 4.3, C.caveGlow, M.Neon, NO_HIT)
	light(ctx, glow, C.caveGlow, 40, 2.5)
	local y0, y1 = ROAD - 0.1, ROAD + 0.2
	box(ctx, head, "Tongue", -3.6, 3.6, y0, y1, Z_END + 4.5, -492, C.tongue, nil, NO_HIT)
	box(ctx, head, "Tongue", -2.7, 2.7, y0, y1, -492, -484, C.tongue, nil, NO_HIT)
	for _, side in { -1, 1 } do
		beam(
			ctx,
			head,
			"TongueFork",
			Vector3.new(ctx.xc + side * 1.4, (y0 + y1) / 2, -485),
			Vector3.new(ctx.xc + side * 3.6, (y0 + y1) / 2, -477),
			1.8,
			y1 - y0,
			C.tongue,
			nil,
			NO_HIT
		)
	end

	-- Éboulis de part et d'autre : la tête est prise dans la roche
	local cliff = model(root, "Cliff")
	for _, side in { -1, 1 } do
		for k = 0, 2 do
			local a, b = 15 + k * 14.95 / 3, 15 + (k + 1) * 14.95 / 3
			local u0, u1 = if side < 0 then -b else a, if side < 0 then -a else b
			local back = GY + 19 + ctx.rng:NextNumber(0, 5) + k * 1.8
			local front = GY + 7 + ctx.rng:NextNumber(0, 4) + k * 2.6
			local zf = -511 + ctx.rng:NextNumber(-3, 3) + k * 2
			local tone = if k % 2 == 0 then C.rock else C.rockDark
			box(ctx, cliff, "RockBack", u0, u1, GY - 0.5, back, Z_END + 0.1, -526, tone, M.Slate)
			box(
				ctx,
				cliff,
				"RockFront",
				u0,
				u1,
				GY - 0.5,
				front,
				-526,
				zf,
				if k % 2 == 0 then C.rockDark else C.rock,
				M.Slate
			)
			box(ctx, cliff, "Moss", u0 + 0.6, u1 - 0.6, back, back + 0.5, Z_END + 1, -527.5, C.mossDark, M.Grass)
		end
		local u = side * ctx.rng:NextNumber(18, 22)
		for j, tall in { 7, 4.5, 3.2 } do
			rotated(
				ctx,
				cliff,
				"Corruption",
				Vector3.new(tall * 0.32, tall, tall * 0.32),
				u + (j - 2) * 1.9,
				GY + tall / 2 - 0.4,
				-503 + j * 0.8,
				CFrame.Angles(0, j, math.rad((2 - j) * 16)),
				C.caveGlow,
				if j == 1 then M.Neon else M.SmoothPlastic,
				NO_HIT
			)
		end
	end
end

-- Socle hexagonal (écaille sertie d'or), anneau, numéro, cadenas
local function buildSlot(ctx: Ctx, parent: Instance, index: number, uc: number, zc: number)
	local s = model(parent, `Slot{index}`, { Slot = index })
	hexPrism(ctx, s, "Seam", uc, GY - 0.1, GY + 0.5, zc, 6.4, C.gold)
	-- Repère lu par BattleService : le monstre est posé sur le dessus de cette pièce (0.6 au-dessus du champ)
	hexPrism(
		ctx,
		s,
		"Pad",
		uc,
		GY,
		GY + 0.6,
		zc,
		SLOT_HALF,
		C.stone,
		M.Slate,
		{ Tags = { "LaneSlot" }, Attributes = { Slot = index } }
	)
	local plate = box(ctx, s, "NumberPlate", uc - 2, uc + 2, GY + 0.5, GY + 0.66, zc - 2, zc + 2, C.stoneDark, M.Slate)
	label(plate, Enum.NormalId.Top, "Number", tostring(index), C.gold, 0.8)

	-- Anneau (Neon) : montré par le serveur quand le socle est débloqué
	local ring = model(s, "Ring")
	for i = 0, 5 do
		local a = math.rad(60 * i)
		rotated(
			ctx,
			ring,
			"Edge",
			Vector3.new(0.5, 0.16, 5.3),
			uc + math.cos(a) * 4.6,
			GY + 0.64,
			zc - math.sin(a) * 4.6,
			CFrame.Angles(0, a, 0),
			ctx.glow,
			M.Neon,
			NO_HIT
		)
	end

	-- Cadenas et chaînes (sans collision) : montrés tant que le socle est verrouillé
	local lock = model(s, "Lock")
	local y = GY + 2.2
	box(ctx, lock, "Body", uc - 1.2, uc + 1.2, y, y + 2, zc - 0.55, zc + 0.55, C.goldDark, nil, NO_HIT)
	box(ctx, lock, "Keyhole", uc - 0.25, uc + 0.25, y + 0.5, y + 1.3, zc - 0.62, zc + 0.62, C.cave, nil, NO_HIT)
	for _, side in { -1, 1 } do
		local u = uc + side * 0.8
		box(ctx, lock, "Shackle", u - 0.22, u + 0.22, y + 2, y + 3.1, zc - 0.22, zc + 0.22, C.metal, nil, NO_HIT)
	end
	box(ctx, lock, "ShackleTop", uc - 1.02, uc + 1.02, y + 3.1, y + 3.5, zc - 0.22, zc + 0.22, C.metal, nil, NO_HIT)
	for i, angle in { 45, -45 } do
		rotated(
			ctx,
			lock,
			`Chain{i}`,
			Vector3.new(0.45, 0.45, 11),
			uc,
			GY + 1.1 + (i - 1) * 0.5,
			zc,
			CFrame.Angles(0, math.rad(angle), 0),
			C.metalDark,
			nil,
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

-- Estrade du fort, bastions, cœur, escalier, promenade, porte d'entrée et enseigne
local function buildDeck(ctx: Ctx, root: Model)
	local d = model(root, "Deck")
	box(ctx, d, "Deck", -HALF + 2, HALF - 2, GY, DECK, Z_DECK_N, Z_SOUTH, C.stone, M.Slate, { Tags = { "LaneBase" } })
	-- 4 marches de 0.6 × 1.5 de chaque côté du cœur, entre le cœur et les bastions
	for k = 1, 4 do
		local z0 = Z_LINE + 1.5 * (k - 1)
		local z1 = Z_LINE + 1.5 * k
		local tone = if k % 2 == 0 then C.stone else C.stoneLight
		box(ctx, d, `StepW{k}`, -23.5, -8, GY, GY + 0.6 * k, z0, z1, tone, M.Slate)
		box(ctx, d, `StepE{k}`, 8, 23.5, GY, GY + 0.6 * k, z0, z1, tone, M.Slate)
	end
	-- Médaillon aux couleurs de la base entre l'escalier et le cœur
	hexPrism(ctx, d, "MedalSeam", 0, DECK - 0.2, DECK + 0.05, -260.6, 4, C.gold)
	hexPrism(ctx, d, "Medal", 0, DECK - 0.2, DECK + 0.1, -260.6, 3.6, ctx.dark, M.Slate)
	-- Tapis devant l'atelier (zone d'interaction du mécanicien)
	box(ctx, d, "WorkshopMat", -25, -13, DECK, DECK + 0.05, -262, -256, ctx.dark, M.Fabric)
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

	-- Bastions aux deux angles avant
	for _, side in { -1, 1 } do
		local b = model(d, if side < 0 then "BastionW" else "BastionE")
		local u = side * 26.5
		local z = -268
		box(ctx, b, "Foot", u - 3.2, u + 3.2, GY - 0.1, DECK + 1.6, z - 3.2, z + 3.2, C.stoneDark, M.Slate)
		box(ctx, b, "Shaft", u - 2.6, u + 2.6, DECK + 1.6, DECK + 8, z - 2.6, z + 2.6, C.stone, M.Slate)
		box(ctx, b, "Crown", u - 3.2, u + 3.2, DECK + 8, DECK + 9.4, z - 3.2, z + 3.2, C.woodDark, M.WoodPlanks)
		spire(ctx, b, u, DECK + 9.4, z, 3.6, 5.6, ctx.roof)
		-- Meurtrière éclairée côté champ et côté fort
		for _, face in { -1, 1 } do
			local zf = z + face * 2.6
			box(ctx, b, "Slit", u - 0.5, u + 0.5, DECK + 3.4, DECK + 6, zf - 0.1, zf + 0.1, C.lamp, M.Neon, NO_HIT)
		end
	end

	-- Cœur de la base, sur la ligne de défense : seule cible des ennemis. Cristal tenu par des griffes de grappin
	local core = model(root, "Core")
	local coreZ = (Z_LINE + Z_DECK_N) / 2
	box(ctx, core, "Pedestal1", -8, 8, GY, GY + 1, Z_LINE, Z_DECK_N, C.stoneDark, M.Slate)
	hexPrism(ctx, core, "Pedestal2", 0, GY + 0.8, GY + 1.8, coreZ, 2.9, C.gold)
	hexPrism(ctx, core, "Pedestal3", 0, GY + 1.6, DECK + 0.2, coreZ, 2.4, C.stoneDark, M.Slate)
	rotated(
		ctx,
		core,
		"Crystal",
		Vector3.new(2.8, 6, 2.8),
		0,
		DECK + 3.4,
		coreZ,
		Y45,
		ctx.glow,
		M.Glass,
		{ Transparency = 0.35, Tags = { "BaseCore" } }
	)
	local heart =
		rotated(ctx, core, "Heart", Vector3.new(1.4, 4.4, 1.4), 0, DECK + 3.4, coreZ, Y45, ctx.glow, M.Neon, NO_HIT)
	light(ctx, heart, ctx.glow, 18, 1.5)
	rotated(ctx, core, "CrystalTip", Vector3.new(1.6, 1.4, 1.6), 0, DECK + 6.9, coreZ, Y45, ctx.glow, M.Neon, NO_HIT)
	for i = 0, 3 do
		local a = math.rad(45 + 90 * i)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local at = Vector3.new(ctx.xc, 0, coreZ)
		local foot = at + dir * 1.8 + Vector3.new(0, GY + 1.6, 0)
		local knee = at + dir * 3.1 + Vector3.new(0, DECK + 2.6, 0)
		local tip = at + dir * 1.9 + Vector3.new(0, DECK + 5, 0)
		beam(ctx, core, "Claw", foot, knee, 0.8, 0.8, C.woodDark, nil, NO_HIT)
		beam(ctx, core, "ClawTip", knee, tip, 0.6, 0.6, C.woodDark, nil, NO_HIT)
	end

	-- Escalier estrade → promenade : 10 marches de 0.555 × 1.5, murets de chaque côté
	local stairs = model(root, "Stairs")
	local rise = (PROM - DECK) / 10
	for j = 1, 10 do
		local z0 = Z_SOUTH - 15 + 1.5 * (j - 1)
		local tone = if j % 2 == 0 then C.stone else C.stoneLight
		box(ctx, stairs, `Step{j}`, -6, 6, DECK, DECK + rise * j, z0, z0 + 1.5, tone, M.Slate)
	end
	for s = 1, 5 do
		local z0 = Z_SOUTH - 15 + 3 * (s - 1)
		local topY = DECK + rise * 2 * s + 1
		for _, side in { -1, 1 } do
			local u0, u1 = if side < 0 then -7.2 else 6, if side < 0 then -6 else 7.2
			box(ctx, stairs, `Wall{s}`, u0, u1, DECK, topY, z0, z0 + 3, C.stoneDark, M.Slate)
			box(ctx, stairs, "WallCap", u0 - 0.1, u1 + 0.1, topY, topY + 0.3, z0, z0 + 3, C.woodLight, M.WoodPlanks)
		end
	end

	-- Tronçon de promenade (les tronçons voisins se touchent), garde-corps des deux côtés
	local p = model(root, "Promenade")
	box(ctx, p, "Walk", -HALF, HALF, PROM - 10, PROM, Z_SOUTH, Z_PROM_S, C.stone, M.Slate)
	box(ctx, p, "Carpet", -HALF, HALF, PROM - 0.1, PROM + 0.05, -234.4, -228.4, C.woodLight, M.WoodPlanks)
	box(ctx, p, "CarpetEdge", -HALF, HALF, PROM - 0.1, PROM + 0.1, -234.8, -234.4, C.goldDark)
	box(ctx, p, "CarpetEdge", -HALF, HALF, PROM - 0.1, PROM + 0.1, -228.4, -228, C.goldDark)
	for _, side in { -1, 1 } do
		local u0, u1 = if side < 0 then -HALF else 10.5, if side < 0 then -10.5 else HALF
		box(ctx, p, "Rail", u0, u1, PROM, PROM + 2.2, Z_SOUTH, Z_SOUTH + 0.8, C.stoneDark, M.Slate)
		box(
			ctx,
			p,
			"RailCap",
			u0,
			u1,
			PROM + 2.2,
			PROM + 2.6,
			Z_SOUTH - 0.15,
			Z_SOUTH + 0.95,
			C.woodLight,
			M.WoodPlanks
		)
	end
	-- Côté vide : ouvert seulement devant le chemin du hub (|X| < BRIDGE_HALF)
	for _, side in { -1, 1 } do
		local x0 = ctx.xc + (if side < 0 then -HALF else 0)
		local x1 = x0 + HALF
		if x0 >= -0.01 then
			x0 = math.max(x0, BRIDGE_HALF)
		else
			x1 = math.min(x1, -BRIDGE_HALF)
		end
		local u0, u1 = x0 - ctx.xc, x1 - ctx.xc
		box(ctx, p, "SouthRail", u0, u1, PROM, PROM + 2.2, Z_PROM_S - 0.8, Z_PROM_S, C.stoneDark, M.Slate)
		box(
			ctx,
			p,
			"SouthRailCap",
			u0,
			u1,
			PROM + 2.2,
			PROM + 2.6,
			Z_PROM_S - 0.95,
			Z_PROM_S + 0.15,
			C.woodLight,
			M.WoodPlanks
		)
		-- Contreforts et bannière côté hub, sous la promenade
		local u = side * 20
		box(ctx, p, "Buttress", u - 2, u + 2, GY - 3, PROM - 1.4, Z_PROM_S, Z_PROM_S + 1.6, C.stoneDark, M.Slate)
	end

	-- Porte d'entrée (passage 15 × 9), enseigne « BASE N » + propriétaire, lisible des deux côtés, toit de la couleur
	local arch = model(root, "Entrance")
	local az0, az1 = Z_SOUTH + 1, Z_SOUTH + 4
	for _, side in { -1, 1 } do
		local u = side * 9
		box(ctx, arch, "PillarFoot", u - 1.8, u + 1.8, PROM, PROM + 1.4, az0 - 0.3, az1 + 0.3, C.stoneDark, M.Slate)
		box(ctx, arch, "Pillar", u - 1.45, u + 1.45, PROM + 1.4, PROM + 9, az0, az1, C.stone, M.Slate)
	end
	box(ctx, arch, "Lintel", -11.4, 11.4, PROM + 9, PROM + 10.9, az0 - 0.2, az1 + 0.2, C.woodDark, M.WoodPlanks)
	for _, u in { -8.8, 8.8 } do
		box(ctx, arch, "SignPost", u - 0.7, u + 0.7, PROM + 10.9, PROM + 15.2, az0 + 0.7, az1 - 0.7, C.woodDark, M.Wood)
	end
	gableRoof(ctx, arch, -12.5, 12.5, PROM + 15, (az0 + az1) / 2, 3.6, 3.4, ctx.roof, C.gold)
	local sign = box(
		ctx,
		arch,
		"Sign",
		-7.8,
		7.8,
		PROM + 11,
		PROM + 14.5,
		Z_SOUTH + 1.6,
		Z_SOUTH + 3.4,
		C.night,
		nil,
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
		title.Position = UDim2.fromScale(0, 0.04)
		title.Size = UDim2.fromScale(1, 0.54)
		title.Font = Enum.Font.FredokaOne
		title.TextScaled = true
		title.TextColor3 = hex(C.gold)
		title.TextStrokeTransparency = 0
		title.Text = `BASE {ctx.plot}`
		title.Parent = gui
		local owner = Instance.new("TextLabel")
		owner.Name = "Owner" -- texte posé par le serveur : DisplayName du propriétaire, ou « Libre »
		owner.BackgroundTransparency = 1
		owner.Position = UDim2.fromScale(0.04, 0.6)
		owner.Size = UDim2.fromScale(0.92, 0.32)
		owner.Font = Enum.Font.BuilderSansBold
		owner.TextScaled = true
		owner.TextColor3 = Color3.new(1, 1, 1)
		owner.TextStrokeTransparency = 0.3
		owner.Text = "Libre"
		owner.Parent = gui
		gui.Parent = sign
	end
	-- Bannières aux couleurs de la base
	for _, u in { -9, 9 } do
		for _, zf in { az0 - 0.2, az1 } do
			box(ctx, arch, "Banner", u - 1, u + 1, PROM + 2.6, PROM + 8, zf, zf + 0.2, ctx.color, M.Fabric, {
				Attributes = { BaseBanner = true },
			})
		end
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
	local eave = DECK + 8 -- hauteur libre 8 sous le toit
	box(ctx, w, "Floor", -27, -10.1, DECK - 0.1, DECK + 0.05, -252.9, Z_SOUTH, C.woodLight, M.WoodPlanks)
	box(ctx, w, "WallW", -28, -27, DECK, eave, -253, Z_SOUTH, C.wood, M.WoodPlanks)
	box(ctx, w, "PostFront", -11, -10, DECK, eave, -253, -252, C.woodDark, M.Wood)
	box(ctx, w, "PostBack", -11, -10, DECK, eave, -242, Z_SOUTH, C.woodDark, M.Wood)
	box(ctx, w, "BeamFront", -28, -10, eave, eave + 0.8, -253.1, -252.1, C.woodDark, M.Wood)
	box(ctx, w, "BeamBack", -28, -10, eave, eave + 0.8, -242.2, Z_SOUTH - 0.1, C.woodDark, M.Wood)
	gableRoof(ctx, w, -29, -9, eave + 0.7, -247, 6.2, 4, ctx.roof, C.gold)
	local sign = box(ctx, w, "Sign", -26, -12, eave - 0.2, eave + 2, -254.7, -254.2, C.night)
	label(sign, Enum.NormalId.Front, "SignText", "AMÉLIORATIONS", C.gold, 0.8)
	for _, u in { -25, -13 } do
		box(ctx, w, "SignArm", u - 0.2, u + 0.2, eave + 0.2, eave + 0.6, -254.2, -253.1, C.woodDark, M.Wood)
	end
	local lamp = box(ctx, w, "Lantern", -11, -10, DECK + 4.85, DECK + 6.05, -253.8, -253, C.lamp, M.Neon)
	light(ctx, lamp, C.lamp, 16, 1)

	-- Forge : foyer rougeoyant et cheminée qui traverse le toit
	local forge = model(w, "Forge")
	box(ctx, forge, "Body", -26.9, -22.4, DECK, DECK + 3.2, -251.6, -247, C.stoneDark, M.Slate)
	box(ctx, forge, "Fire", -22.5, -22.3, DECK + 0.8, DECK + 2.4, -250.6, -248, C.flame, M.Neon, NO_HIT)
	box(ctx, forge, "Hood", -26.6, -23, DECK + 3.2, DECK + 5, -251.2, -247.4, C.metalDark)
	box(ctx, forge, "Chimney", -26.2, -23.6, DECK + 5, eave + 7, -250.6, -248, C.stoneDark, M.Slate)
	box(ctx, forge, "ChimneyTop", -26.6, -23.2, eave + 7, eave + 7.8, -251, -247.6, C.stone, M.Slate)

	-- Établi + panneau à outils contre le mur de la promenade
	local bench = model(w, "Workbench")
	box(ctx, bench, "Top", -26, -20, DECK + 2.8, DECK + 3.2, -244, Z_SOUTH - 0.5, C.wood, M.WoodPlanks)
	for _, u in { -26, -20.4 } do
		for _, z in { -244, Z_SOUTH - 0.9 } do
			box(ctx, bench, "Leg", u + 0.05, u + 0.35, DECK, DECK + 2.8, z + 0.05, z + 0.35, C.woodDark, M.Wood)
		end
	end
	box(ctx, bench, "Vise", -21.6, -20.6, DECK + 3.2, DECK + 4.0, -243.6, -242.6, C.metalDark)
	box(ctx, bench, "Wrench", -25, -23.4, DECK + 3.2, DECK + 3.35, -243.2, -242.8, C.metal)
	box(ctx, bench, "HammerHead", -23, -22.2, DECK + 3.2, DECK + 3.6, -242.6, -242.2, C.metalDark)
	box(ctx, bench, "HammerHandle", -22.8, -22.4, DECK + 3.2, DECK + 3.4, -243.8, -242.6, C.wood, M.Wood)
	box(ctx, bench, "Pegboard", -26, -20, DECK + 3.6, PROM - 0.1, Z_SOUTH - 0.2, Z_SOUTH, C.woodDark, M.WoodPlanks)
	for i, u in { -25, -23, -21.2 } do
		box(ctx, bench, `Tool{i}`, u - 0.3, u + 0.3, DECK + 4.0, DECK + 5.2, Z_SOUTH - 0.4, Z_SOUTH - 0.2, C.metal)
	end

	-- Engrenage qui tourne au mur (tag DecorSpin lu par HubDecorController) et caisses
	local gear = model(w, "Gear", { SpinSpeed = 40 })
	CollectionService:AddTag(gear, "DecorSpin")
	rotated(
		ctx,
		gear,
		"Wheel",
		Vector3.new(0.5, 2.6, 2.6),
		-18.4,
		DECK + 3.4,
		-242.6,
		CFrame.Angles(0, 0, math.rad(90)),
		C.gold,
		nil,
		{ Shape = Enum.PartType.Cylinder }
	)
	box(ctx, w, "GearStand", -19, -17.8, DECK, DECK + 3.1, -243.2, -242, C.metalDark)
	box(ctx, w, "Crate", -13.5, -11.2, DECK, DECK + 2.3, -244.2, -241.9, C.wood, M.WoodPlanks)
	box(ctx, w, "CrateSmall", -13.2, -11.5, DECK + 2.3, DECK + 4.0, -243.9, -242.2, C.woodLight, M.WoodPlanks)

	buildMechanic(ctx, w, -19, -255)
end

-- Jardin à l'est de l'estrade : le grand arbre de la base, à sa couleur
local function buildGarden(ctx: Ctx, root: Model)
	local g = model(root, "Garden")
	box(ctx, g, "Border", 9.6, HALF - 2, DECK - 0.1, DECK + 0.35, -256.4, Z_SOUTH, C.woodDark, M.Wood)
	box(ctx, g, "Grass", 10, HALF - 2, DECK, DECK + 0.45, -256, Z_SOUTH, C.grassDark, M.Grass)
	local top = DECK + 0.45
	local u, z = 21.5, -248
	box(ctx, g, "Trunk", u - 1.1, u + 1.1, top, top + 9.5, z - 1.1, z + 1.1, C.woodDark, M.Wood)
	for _, side in { -1, 1 } do
		box(
			ctx,
			g,
			"Root",
			u - 1.8,
			u + 1.8,
			top,
			top + 0.9,
			z + side * 1.2 - 0.6,
			z + side * 1.2 + 0.6,
			C.wood,
			M.Wood
		)
	end
	local light_, dark = mix(ctx.color, "ffffff", 0.18), ctx.leaf
	box(ctx, g, "Crown1", u - 5.5, u + 5.5, top + 8.6, top + 12.2, z - 4.6, z + 4.6, dark, M.Grass, NO_HIT)
	box(ctx, g, "Crown2", u - 4.4, u + 4.8, top + 12.2, top + 15, z - 5.2, z + 3.8, ctx.leafLight, M.Grass, NO_HIT)
	box(ctx, g, "Crown3", u - 2.8, u + 2.6, top + 15, top + 17.2, z - 3, z + 2.4, light_, M.Grass, NO_HIT)
	for i, spot in { { 12, -243.5 }, { 13.4, -254 }, { 26.6, -254.4 } } do
		local s = 1.8 + i * 0.3
		box(
			ctx,
			g,
			"Bush",
			spot[1] - s / 2,
			spot[1] + s / 2,
			top,
			top + s * 0.8,
			spot[2] - s / 2,
			spot[2] + s / 2,
			C.leaf,
			M.Grass
		)
		rotated(
			ctx,
			g,
			"Flower",
			Vector3.new(0.7, 0.7, 0.7),
			spot[1],
			top + s * 0.8 + 0.2,
			spot[2],
			Y45,
			ctx.color,
			nil,
			NO_HIT
		)
	end
	box(ctx, g, "LanternPost", 9.85, 10.55, top, top + 4.6, -255.9, -255.2, C.woodDark, M.Wood)
	local lamp = box(ctx, g, "Lantern", 9.5, 10.9, top + 4.6, top + 6, -256.25, -254.85, C.lamp, M.Neon)
	box(ctx, g, "LanternCap", 9.2, 11.2, top + 6, top + 6.5, -256.55, -254.55, ctx.dark, M.WoodPlanks)
	light(ctx, lamp, C.lamp, 16, 1)
end

-- Éléments d'amélioration, un modèle par niveau (attribut Tier) ; libellés dans BaseConfig.LEVEL_DECOR
local function buildTiers(ctx: Ctx, root: Model)
	local tiers = model(root, "Tiers")
	local function tier(n: number): Model
		return model(tiers, `Tier{n}`, { Tier = n })
	end
	local coreZ = (Z_LINE + Z_DECK_N) / 2
	local flagAttributes = { Attributes = { BaseBanner = true } }

	-- 2 : lanternes sous la porte d'entrée
	local t2 = tier(2)
	for i, u in { -6.4, 6.4 } do
		local z = Z_SOUTH + 2.5
		box(ctx, t2, "Hook", u - 0.12, u + 0.12, PROM + 8.7, PROM + 9, z - 0.12, z + 0.12, C.gold, nil, NO_HIT)
		local lamp = box(
			ctx,
			t2,
			"Lantern",
			u - 0.55,
			u + 0.55,
			PROM + 7.5,
			PROM + 8.7,
			z - 0.55,
			z + 0.55,
			C.lamp,
			M.Neon,
			NO_HIT
		)
		if i == 1 then
			light(ctx, lamp, C.lamp, 18, 1)
		end
	end

	-- 3 : cristaux au pied du grand arbre
	local t3 = tier(3)
	local gardenTop = DECK + 0.4
	for i, spot in { { 16.5, -252, 3.4 }, { 17.6, -244.2, 2.6 }, { 25.8, -250.6, 3 }, { 25.4, -243.8, 2.2 } } do
		crystal(ctx, t3, `Crystal{i}`, spot[1], gardenTop, spot[2], spot[3], { Color = hex(ctx.glow) })
	end

	-- 4 : parapets dorés et étendards sur les bastions
	local t4 = tier(4)
	for _, side in { -1, 1 } do
		local u0, u1 = if side < 0 then -HALF - 0.1 else HALF - 2.1, if side < 0 then -HALF + 2.1 else HALF + 0.1
		box(ctx, t4, "ParapetCap", u0, u1, DECK + 1.2, DECK + 1.6, -264.7, Z_SOUTH, C.gold)
		local e0, e1 = if side < 0 then -23 else 8, if side < 0 then -8 else 23
		box(ctx, t4, "Edge", e0, e1, DECK - 0.3, DECK + 0.08, Z_DECK_N + 0.05, Z_DECK_N + 0.6, C.gold)
		local u = side * 26.5
		for _, face in { -1, 1 } do
			local z = -268 + face * 2.7
			box(
				ctx,
				t4,
				"Banner",
				u - 1.5,
				u + 1.5,
				DECK + 1.9,
				DECK + 7.6,
				z - 0.12,
				z + 0.12,
				ctx.color,
				M.Fabric,
				merge(NO_HIT, flagAttributes)
			)
			box(
				ctx,
				t4,
				"BannerBadge",
				u - 0.7,
				u + 0.7,
				DECK + 4.4,
				DECK + 5.8,
				z - 0.14,
				z + 0.14,
				C.gold,
				nil,
				NO_HIT
			)
		end
	end

	-- 5 : quatre braseros entre les socles (une flamme sur deux éclaire)
	local t5 = tier(5)
	for i, z in { -289, -325 } do
		for _, side in { -1, 1 } do
			local u = side * 16
			box(ctx, t5, "BrazierBase", u - 1.1, u + 1.1, GY - 0.1, GY + 0.8, z - 1.1, z + 1.1, C.stoneDark, M.Slate)
			box(ctx, t5, "BrazierColumn", u - 0.6, u + 0.6, GY + 0.8, GY + 4.4, z - 0.6, z + 0.6, C.stone, M.Slate)
			hexPrism(ctx, t5, "BrazierBowl", u, GY + 4.4, GY + 5.3, z, 1.3, C.gold)
			local flame =
				box(ctx, t5, "Flame", u - 0.8, u + 0.8, GY + 5.3, GY + 6.6, z - 0.8, z + 0.8, C.flame, M.Neon, NO_HIT)
			rotated(ctx, t5, "FlameTip", Vector3.new(0.9, 1.3, 0.9), u, GY + 7.1, z, Y45, C.lamp, M.Neon, NO_HIT)
			if (side < 0) == (i == 1) then
				light(ctx, flame, C.flame, 20, 1.2)
			end
		end
	end

	-- 6 : seconde machine dans l'atelier + grandes griffes d'or autour du cœur
	local t6 = tier(6)
	box(ctx, t6, "Machine2Body", -17.4, -14.2, DECK, DECK + 3, -244.3, -241.5, C.metal)
	box(ctx, t6, "Machine2Top", -16.9, -14.7, DECK + 3, DECK + 3.8, -243.9, -241.9, C.metalDark)
	box(ctx, t6, "Machine2Gauge", -16.4, -15.2, DECK + 1.4, DECK + 2.4, -244.4, -244.2, C.neonGreen, M.Neon)
	box(ctx, t6, "Machine2Coil", -16.2, -15.4, DECK + 3.8, DECK + 5.2, -243.3, -242.5, ctx.glow, M.Neon)
	for _, side in { -1, 1 } do
		local at = Vector3.new(ctx.xc, 0, coreZ)
		local points = {
			at + Vector3.new(side * 6.4, GY + 0.8, 0),
			at + Vector3.new(side * 7.4, DECK + 4, 0),
			at + Vector3.new(side * 5.6, DECK + 8.4, 0),
			at + Vector3.new(side * 2.2, DECK + 10.2, 0),
		}
		box(
			ctx,
			t6,
			"GreatClawFoot",
			side * 6.4 - 1.2,
			side * 6.4 + 1.2,
			GY + 1,
			GY + 2.2,
			coreZ - 1.4,
			coreZ + 1.4,
			C.woodDark
		)
		for i = 1, 3 do
			beam(ctx, t6, "GreatClaw", points[i], points[i + 1], 1.6 - i * 0.25, 1.8 - i * 0.3, C.gold, nil, NO_HIT)
		end
	end

	-- 7 : îlots de cristal flottants au-dessus des bastions + runes le long de la route
	local t7 = tier(7)
	for i, side in { -1, 1 } do
		local islet = model(t7, `Islet{i}`, { SpinSpeed = 10, BobHeight = 0.6, BobSpeed = 0.15 })
		CollectionService:AddTag(islet, "DecorSpin")
		local u, y, z = side * 26.5, 23.5, -268
		box(ctx, islet, "Rock", u - 2, u + 2, y - 0.75, y + 0.75, z - 2, z + 2, C.rock, M.Slate, NO_HIT)
		box(ctx, islet, "Under", u - 1.2, u + 1.2, y - 2, y - 0.75, z - 1.2, z + 1.2, C.rockDark, M.Slate, NO_HIT)
		box(ctx, islet, "Moss", u - 2.1, u + 2.1, y + 0.75, y + 1.05, z - 2.1, z + 2.1, C.grass, M.Grass, NO_HIT)
		crystal(ctx, islet, "Crystal", u, y + 1.05, z, 3, merge(NO_HIT, { Color = hex(ctx.glow) }))
	end
	for k = 0, 13 do
		local z = Z_LINE - 8 - k * 14
		for _, u in { -5.4, 5.4 } do
			box(
				ctx,
				t7,
				"RoadRune",
				u - 0.25,
				u + 0.25,
				ROAD + 0.2,
				ROAD + 0.33,
				z - 2,
				z + 2,
				ctx.glow,
				M.Neon,
				NO_HIT
			)
		end
	end

	-- 8 : deux grandes tours de part et d'autre de la porte, couronne de cristaux autour du cœur
	local t8 = tier(8)
	for _, side in { -1, 1 } do
		local u = side * 15.6
		local z = Z_SOUTH + 2.9
		box(ctx, t8, "TowerFoot", u - 2.8, u + 2.8, PROM, PROM + 2, z - 2.8, z + 2.8, C.stoneDark, M.Slate)
		box(ctx, t8, "TowerShaft", u - 2.3, u + 2.3, PROM + 2, PROM + 17, z - 2.3, z + 2.3, C.stone, M.Slate)
		box(ctx, t8, "TowerBand", u - 2.5, u + 2.5, PROM + 10, PROM + 10.8, z - 2.5, z + 2.5, C.gold)
		box(ctx, t8, "TowerCrown", u - 3, u + 3, PROM + 17, PROM + 18.4, z - 3, z + 3, C.woodDark, M.WoodPlanks)
		spire(ctx, t8, u, PROM + 18.4, z, 3.4, 8, ctx.roof)
		for _, face in { -1, 1 } do
			local zf = z + face * 2.4
			box(
				ctx,
				t8,
				"Window",
				u - 0.8,
				u + 0.8,
				PROM + 12.4,
				PROM + 15,
				zf - 0.15,
				zf + 0.15,
				C.lamp,
				M.Neon,
				NO_HIT
			)
			box(
				ctx,
				t8,
				"Banner",
				u - 1.3,
				u + 1.3,
				PROM + 3.4,
				PROM + 9.6,
				zf - 0.12,
				zf + 0.12,
				ctx.color,
				M.Fabric,
				merge(NO_HIT, flagAttributes)
			)
		end
	end
	local crown = model(t8, "CoreCrown", { SpinSpeed = 30 })
	CollectionService:AddTag(crown, "DecorSpin")
	for i = 0, 3 do
		local a = math.rad(i * 90)
		crystal(
			ctx,
			crown,
			`Orbit{i + 1}`,
			math.cos(a) * 4,
			DECK + 4.2,
			coreZ + math.sin(a) * 4,
			1.8,
			merge(NO_HIT, { Color = hex(ctx.glow) })
		)
	end
	crown.WorldPivot = CFrame.new(ctx.xc, DECK + 4, coreZ)
	local star =
		rotated(ctx, t8, "CoreStar", Vector3.new(1.6, 2.6, 1.6), 0, DECK + 10.6, coreZ, Y45, ctx.glow, M.Neon, NO_HIT)
	light(ctx, star, ctx.glow, 22, 1)
end

local function newCtx(plot: number, xc: number, seed: number): Ctx
	local color = PLOT_COLOR[plot] or PLOT_COLOR[1]
	return {
		plot = plot,
		xc = xc,
		color = color,
		glow = mix(color, "000000", 0.12),
		dark = mix(color, "1a1a2a", 0.45),
		roof = mix(color, "3a2a2a", 0.22),
		leaf = mix(color, "2f6a35", 0.35),
		leafLight = mix(color, "5cb04a", 0.12),
		rng = Random.new(seed),
		parts = 0,
		lights = 0,
	}
end

------------------------------------------------------------------------------------------------------------------------
-- Ensembles communs aux 8 bases : crêtes entre les voies, corps de l'hydre
------------------------------------------------------------------------------------------------------------------------

local function sharedModel(name: string, options: { replace: boolean? }?): (Model, Instance)
	local map = Workspace:FindFirstChild("Map")
	local folder = map and map:FindFirstChild("Bases")
	assert(folder, "Workspace.Map.Bases introuvable (construire une base d'abord)")
	local existing = folder:FindFirstChild(name)
	if existing then
		assert(options and options.replace, `{name} existe déjà : passer replace = true pour le refaire`)
		existing:Destroy()
	end
	local m = Instance.new("Model")
	m.Name = name
	return m, folder
end

local function sharedCtx(seed: number): Ctx
	return newCtx(0, 0, seed)
end

-- Crêtes rocheuses entre les voies : basses près des socles (on voit ses voisins), hautes vers les gueules
function BaseBuilder.buildRidges(options: { replace: boolean? }?): { parts: number }
	local root, folder = sharedModel("Ridges", options)
	local total = 0
	for index = 0, 8 do
		local ctx = sharedCtx(700 + index)
		ctx.xc = -240 + index * 60
		local r = model(root, `Ridge{index}`)
		local z = Z_LINE - 3.4
		local k = 0
		while z > -508 do
			k += 1
			local t = math.clamp((-345 - z) / 150, 0, 1)
			local depth = ctx.rng:NextNumber(7, 11)
			local height = 1.4 + ctx.rng:NextNumber(0, 1.4) + t * (9 + ctx.rng:NextNumber(0, 5))
			local half = 2.4 + ctx.rng:NextNumber(0, 0.5) + t * ctx.rng:NextNumber(1.2, 2.6)
			local shift = ctx.rng:NextNumber(-0.4, 0.4)
			local z0 = z - depth
			local tone = mix(if k % 2 == 0 then C.stoneDark else C.ridge, if k % 2 == 0 then C.rockDark else C.rock, t)
			box(ctx, r, "Rock", shift - half, shift + half, GY - 0.3, GY + height, z0, z, tone, M.Slate)
			local cap = if z > -412 then mix(C.grass, "7d8f45", t * 1.6) else mix("6f6348", C.mossDark, t)
			box(
				ctx,
				r,
				"Cap",
				shift - half + 0.3,
				shift + half - 0.3,
				GY + height,
				GY + height + 0.6,
				z0 + 0.3,
				z - 0.3,
				cap,
				M.Grass
			)
			-- Bloc en contrebas, d'un côté puis de l'autre
			if t > 0.1 then
				local side = if k % 2 == 0 then -1 else 1
				local low = height * ctx.rng:NextNumber(0.35, 0.6)
				local u0 = shift + side * (half + 0.6)
				rotated(
					ctx,
					r,
					"Ledge",
					Vector3.new(3.4, low, depth * 0.6),
					u0,
					GY + low / 2 - 0.3,
					z - depth / 2,
					CFrame.Angles(0, ctx.rng:NextNumber(-0.3, 0.3), 0),
					C.ridge,
					M.Slate
				)
			end
			local top = GY + height + 0.5
			local zc = z - depth / 2
			if z > -420 and k % 3 == 2 then
				-- Arbre vivant
				local trunk = ctx.rng:NextNumber(6.5, 8.5)
				local leafy = if ctx.rng:NextNumber() < 0.5 then C.leaf else C.leafLight
				local s = ctx.rng:NextNumber(2.6, 3.6)
				box(ctx, r, "Trunk", -0.6, 0.6, top, top + trunk, zc - 0.6, zc + 0.6, C.woodDark, M.Wood)
				box(ctx, r, "Leaves", -s, s, top + trunk - 1, top + trunk + 2, zc - s, zc + s, leafy, M.Grass, NO_HIT)
				box(
					ctx,
					r,
					"LeavesTop",
					-s * 0.6,
					s * 0.7,
					top + trunk + 2,
					top + trunk + 3.8,
					zc - s * 0.7,
					zc + s * 0.5,
					C.leafLight,
					M.Grass,
					NO_HIT
				)
			elseif z <= -420 and k % 3 == 1 then
				-- Arbre mort
				local at = Vector3.new(ctx.xc, top - 0.3, zc)
				local fork = at + Vector3.new(0.5, 6, 0.4)
				beam(ctx, r, "DeadTrunk", at, fork, 1.1, 1.1, C.dead, M.Wood, NO_HIT)
				beam(ctx, r, "DeadBranch", fork, fork + Vector3.new(2.8, 3.2, -0.6), 0.7, 0.7, C.dead, M.Wood, NO_HIT)
				beam(ctx, r, "DeadBranch", fork, fork + Vector3.new(-2.2, 3.6, 0.8), 0.6, 0.6, C.dead, M.Wood, NO_HIT)
			elseif z <= -440 then
				for j, tall in { 4.6, 2.8 } do
					local tilt = CFrame.Angles(0, j, math.rad((j - 1.5) * 34))
					rotated(
						ctx,
						r,
						"Corruption",
						Vector3.new(tall * 0.34, tall, tall * 0.34),
						j * 1.4 - 2,
						top + tall / 2 - 0.5,
						zc,
						tilt,
						C.caveGlow,
						if j == 1 then M.Neon else nil,
						NO_HIT
					)
				end
			end
			z = z0
		end
		total += ctx.parts
		task.wait()
	end
	root.Parent = folder
	return { parts = total }
end

-- Cous et corps de l'hydre pétrifiée, derrière les bases (au-dessus du vide, hors de portée des joueurs)
function BaseBuilder.buildHydra(options: { replace: boolean? }?): { parts: number }
	local root, folder = sharedModel("Hydra", options)
	local ctx = sharedCtx(99)
	for plot = 1, 8 do
		local neck = model(root, `Neck{plot}`)
		local x = PLOT_X[plot]
		local center = 1 - math.abs(x) / 230
		local lift = ctx.rng:NextNumber(-7, 7) + center * 26
		local p0 = Vector3.new(x, 16, -546)
		local p1 = Vector3.new(x * 1.06, 80 + lift, -556)
		local p2 = Vector3.new(x * 0.8, 104 + lift, -622)
		local p3 = Vector3.new(x * 0.34, 14, -660)
		local function at(t: number): Vector3
			local s = 1 - t
			return p0 * (s * s * s) + p1 * (3 * s * s * t) + p2 * (3 * s * t * t) + p3 * (t * t * t)
		end
		local count = 13
		for i = 1, count do
			local a, b = at((i - 1) / count), at(i / count)
			local forward = (b - a).Unit
			local width = 15 + 9 * (i / count)
			local tone = if i % 2 == 0 then C.scale else C.scaleDark
			beam(
				ctx,
				neck,
				"Neck",
				a - forward * 1.6,
				b + forward * 1.6,
				width - (i % 2) * 1.2,
				width - (i % 2) * 1.2,
				tone,
				M.Slate,
				NO_HIT
			)
			local frame = CFrame.lookAt((a + b) / 2, b)
			-- Crête dorsale (vers l'extérieur de la courbe) et plaque ventrale
			part(
				ctx,
				neck,
				"Spike",
				Vector3.new(2.4, 9 + center * 3, 6),
				frame * CFrame.new(0, width / 2 + 2.5, 0) * CFrame.Angles(0.45, 0, 0),
				if i % 3 == 0 then PLOT_COLOR[plot] else C.scaleLight,
				M.Slate,
				NO_HIT
			)
			if i <= 8 then
				part(
					ctx,
					neck,
					"Belly",
					Vector3.new(width * 0.62, 2, (b - a).Magnitude * 0.8),
					frame * CFrame.new(0, -width / 2, 0),
					C.belly,
					M.Slate,
					NO_HIT
				)
			end
			if i == 4 then
				-- Collier d'or : les premiers chasseurs l'avaient enchaînée
				part(ctx, neck, "Collar", Vector3.new(width + 3, width + 3, 4), frame, C.goldDark, nil, NO_HIT)
			end
		end
		neck.Parent = root
	end
	local body = model(root, "Body")
	local yc, height = -14, 62
	for i = 0, 8 do
		local y = -66 + i * 13
		local f = math.sqrt(math.max(0.05, 1 - ((y + 6.5 - yc) / height) ^ 2))
		local hx, hz = 112 * f, 46 * f
		local tone = if i % 2 == 0 then C.scale else C.scaleDark
		box(ctx, body, "Mass", -hx, hx, y, y + 13, -676 - hz * 0.7, -676 + hz * 0.7, tone, M.Slate, NO_HIT)
		box(ctx, body, "Mass", -hx * 0.76, hx * 0.76, y + 0.3, y + 12.7, -676 - hz, -676 + hz, tone, M.Slate, NO_HIT)
	end
	for i = -4, 4 do
		local tall = 34 - math.abs(i) * 4
		rotated(
			ctx,
			body,
			"DorsalPlate",
			Vector3.new(15, tall, 5),
			i * 21,
			44 - math.abs(i) * 5,
			-688,
			CFrame.Angles(-0.35, 0, math.rad(45)),
			if i % 2 == 0 then C.scaleLight else C.caveGlow,
			M.Slate,
			NO_HIT
		)
	end
	root.Parent = folder
	return { parts = ctx.parts }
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
	local ctx = newCtx(plot, xc, 1000 + plot)
	-- Construit hors de la map puis rangé d'un coup (un seul ajout pour la réplication et l'historique)
	local root = Instance.new("Model")
	root.Name = `Base{plot}`
	root:SetAttribute("Lane", plot) -- numéro lu par BattleService (attribut Lane d'un ancêtre)
	root:SetAttribute("BaseColor", ctx.color)
	buildGround(ctx, root)
	buildLane(ctx, root)
	buildHead(ctx, root)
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
	local ctx = newCtx(0, 0, 1)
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
