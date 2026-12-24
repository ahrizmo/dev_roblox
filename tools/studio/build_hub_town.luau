--!strict
-- Ville de Port-Écaille : spawn, 8 boutiques, 6 portails, maisons, étangs, habitants et végétation du hub.
-- Outil de construction, PAS mappé par Rojo : voir build_hub.luau (à lancer avant), puis
--   local Town = require(game.ServerStorage.HubTown:Clone())
--   Town.buildSpawn() ; Town.buildShops() ; Town.buildPortals() ; Town.buildLife()
-- Chaque bâtiment est construit dans le repère de son écaille : origine au sol, -Z = vers la place centrale.
-- Les boutiques sont des pavillons ouverts : comptoir visible et accessible sans porte (caméra mobile).

local ServerStorage = game:GetService("ServerStorage")

local Hub = require((script :: any).Parent:FindFirstChild("HubTool") or ServerStorage:FindFirstChild("HubTool")) :: any

local M = Enum.Material
local C = Hub.C
local hex, part, ghost, cylinder, model, tag, light =
	Hub.hex, Hub.part, Hub.ghost, Hub.cylinder, Hub.model, Hub.tag, Hub.light

local Town = {}
local GROUND = 0.12 -- dessus du pavé intérieur d'une écaille

-- Repère d'une écaille : angle en degrés depuis le nord (horaire), rayon depuis le centre, tourné vers la place
local function site(q: number, r: number, y: number): CFrame
	local center = Hub.hexAt(q, r, y + GROUND)
	return CFrame.lookAt(center, Vector3.new(Hub.CENTER.X, center.Y, Hub.CENTER.Z))
end

type Ctx = { m: Instance, f: CFrame }

-- Pavé posé dans le repère du site ; y = bas de la pièce
local function b(
	c: Ctx,
	name: string,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: Color3,
	material: Enum.Material?,
	rot: CFrame?
): Part
	return part(
		c.m,
		name,
		Vector3.new(sx, sy, sz),
		c.f * CFrame.new(x, y + sy / 2, z) * (rot or CFrame.identity),
		color,
		material
	)
end

local function cyl(
	c: Ctx,
	name: string,
	x: number,
	y: number,
	z: number,
	d: number,
	h: number,
	color: Color3,
	material: Enum.Material?
): Part
	return cylinder(c.m, name, d, h, c.f * CFrame.new(x, y + h / 2, z), color, material)
end

local function sub(c: Ctx, name: string): Ctx
	return { m = model(c.m, name), f = c.f }
end

local function sign(
	c: Ctx,
	name: string,
	x: number,
	y: number,
	z: number,
	w: number,
	h: number,
	text: string,
	back: Color3,
	front: Color3
)
	return Hub.sign(c.m, name, Vector3.new(w, h, 0.5), c.f * CFrame.new(x, y + h / 2, z), text, back, front)
end

local WHITE = hex("fff4d8")

-- PNJ en blocs, face vers -Z du repère donné ; salué par HubDecorController (WavingNpc)
local function npc(
	parent: Instance,
	name: string,
	role: string,
	greeting: string,
	at: CFrame,
	shirt: Color3,
	hair: Color3,
	hat: Color3?
)
	local m = model(parent, `NPC_{name}`)
	local skin = hex("e8b98a")
	local s = 1.15
	local function p(
		n: string,
		x: number,
		y: number,
		z: number,
		sx: number,
		sy: number,
		sz: number,
		color: Color3
	): Part
		return part(m, n, Vector3.new(sx, sy, sz) * s, at * CFrame.new(x * s, y * s, z * s), color)
	end
	p("LegL", -0.5, 1, 0, 0.98, 2, 0.98, hex("4a3626"))
	p("LegR", 0.5, 1, 0, 0.98, 2, 0.98, hex("4a3626"))
	p("Torso", 0, 3, 0, 2, 2, 1, shirt)
	p("ArmL", -1.5, 3, 0, 1, 2, 1, shirt:Lerp(Color3.new(), 0.2))
	p("ArmR", 1.5, 3, 0, 1, 2, 1, shirt:Lerp(Color3.new(), 0.2))
	p("HandL", -1.5, 1.75, 0, 0.94, 0.5, 0.94, skin)
	p("HandR", 1.5, 1.75, 0, 0.94, 0.5, 0.94, skin)
	local head = p("Head", 0, 4.6, 0, 1.2, 1.2, 1.2, skin)
	p("Hair", 0, 5.3, 0.12, 1.34, 0.42, 1.34, hair)
	if hat then
		p("Hat", 0, 5.62, 0, 1.9, 0.26, 1.9, hat)
		p("HatTop", 0, 6, 0, 1.1, 0.55, 1.1, hat)
	end
	local face = Instance.new("Decal")
	face.Texture = "rbxasset://textures/face.png"
	face.Face = Enum.NormalId.Front
	face.Parent = head
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(170, 40)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 45
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.RichText = true
	label.TextScaled = true
	label.Font = Enum.Font.BuilderSansBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Text = `<b>{name}</b>\n{role}`
	label.Parent = gui
	gui.Parent = head
	m.WorldPivot = at
	tag(m, "WavingNpc", { NpcName = name, Greeting = greeting })
end

local function tree(parent: Instance, foot: Vector3, kind: number, scale: number, yaw: number)
	local palettes = {
		{ "4f9a48", "68b456" },
		{ "e58fb6", "f2abc9" },
		{ "3fa892", "5cc4a6" },
		{ "e0a03c", "efb95a" },
	}
	local dark, bright = hex(palettes[kind][1]), hex(palettes[kind][2])
	local m = model(parent, "Tree")
	local at = CFrame.new(foot) * CFrame.Angles(0, yaw, 0)
	local function p(name: string, x: number, y: number, z: number, sx: number, sy: number, sz: number, color: Color3)
		return part(m, name, Vector3.new(sx, sy, sz) * scale, at * CFrame.new(Vector3.new(x, y, z) * scale), color)
	end
	p("Trunk", 0, 4.5, 0, 2, 9.4, 2, hex("7a5236"))
	p("Root", 0.6, 0.6, 0.5, 3, 1.4, 2.6, hex("6a4630"))
	for _, leaf in
		{
			p("Leaves", 0, 11, 0, 11, 4.4, 10, dark),
			p("Leaves", 0.8, 14.6, -0.4, 8, 3.6, 7.6, bright),
			p("Leaves", -3.4, 9.2, 2.2, 5, 3, 5.4, bright),
		}
	do
		leaf.CanCollide = false
	end
end

local function bush(parent: Instance, foot: Vector3, color: Color3, flower: Color3?)
	part(parent, "Bush", Vector3.new(4, 2.2, 3.6), CFrame.new(foot + Vector3.new(0, 1, 0)), color).CanCollide = false
	part(
		parent,
		"Bush",
		Vector3.new(2.6, 1.6, 2.8),
		CFrame.new(foot + Vector3.new(0.5, 2.6, 0.2)),
		color:Lerp(Color3.new(1, 1, 1), 0.12)
	).CanCollide =
		false
	if flower then
		for _, o in { Vector3.new(-1.3, 2.3, -1), Vector3.new(1.2, 3.6, 0.8), Vector3.new(1.6, 2.2, -1.5) } do
			ghost(part(parent, "Flower", Vector3.new(0.7, 0.7, 0.7), CFrame.new(foot + o), flower))
		end
	end
end

local function crate(c: Ctx, x: number, y: number, z: number, s: number, yaw: number)
	b(c, "Crate", x, y, z, s, s, s, C.wood, nil, CFrame.Angles(0, yaw, 0))
	b(c, "CrateLid", x, y + s, z, s + 0.2, 0.25, s + 0.2, C.woodDark, nil, CFrame.Angles(0, yaw, 0))
end

local function barrel(c: Ctx, x: number, z: number)
	cyl(c, "Barrel", x, 0, z, 1.9, 2.6, C.wood)
	cyl(c, "BarrelBand", x, 0.6, z, 2.05, 0.3, C.goldDark)
	cyl(c, "BarrelBand", x, 1.7, z, 2.05, 0.3, C.goldDark)
end

-- Spawn -------------------------------------------------------------------------------------------------------

function Town.buildSpawn(): string
	local root = Hub.section("Spawn")
	local center = Hub.hexAt(0, 2, Hub.LEVEL.mid + GROUND)
	local pad = Instance.new("SpawnLocation")
	pad.Name = "HubSpawn"
	pad.Size = Vector3.new(14, 0.4, 14)
	pad.CFrame = CFrame.new(center + Vector3.new(0, 0.1, 6))
	pad.Color = C.gold
	pad.Material = M.SmoothPlastic
	pad.Anchored = true
	pad.Neutral = true
	pad.Duration = 0
	pad.TopSurface = Enum.SurfaceType.Smooth
	pad.Parent = root
	part(root, "PadInner", Vector3.new(11, 0.4, 11), CFrame.new(center + Vector3.new(0, 0.2, 6)), hex("3a7f8c"))
	-- Rose des vents : une flèche vers la place
	part(root, "Arrow", Vector3.new(1.6, 0.4, 7), CFrame.new(center + Vector3.new(0, 0.28, 6)), WHITE)
	for _, side in { -1, 1 } do
		part(
			root,
			"Arrow",
			Vector3.new(1.6, 0.4, 4),
			CFrame.new(center + Vector3.new(side * 1.3, 0.34, 3.6)) * CFrame.Angles(0, side * math.rad(45), 0),
			WHITE
		)
		-- Panneaux des deux quais
		local c: Ctx = {
			m = model(root, "Signpost"),
			f = CFrame.new(center + Vector3.new(side * 16, 0, -4))
				* CFrame.Angles(0, side * math.rad(-28) + math.pi, 0),
		}
		b(c, "Post", 0, 0, 0, 1, 7, 1, C.woodDark)
		sign(c, "Board", 0, 4.4, -0.8, 10, 2.2, if side > 0 then "QUAI EST ➜" else "⬅ QUAI OUEST", C.wood, WHITE)
		sign(
			c,
			"Board",
			0,
			2,
			-0.8,
			10,
			2,
			if side > 0 then "Forêt · Désert · Dimension" else "Glace · Volcan · Ciel",
			C.woodDark,
			hex("ffd98a")
		)
		Hub.lantern(root, center + Vector3.new(side * 11, 0, -10), true)
	end
	return Hub.close(root)
end

-- Boutiques ---------------------------------------------------------------------------------------------------

type Look = { wall: Color3, trim: Color3, roof: Color3, title: string, signAt: Vector2? }

-- Pavillon ouvert : plancher, mur du fond, ailes, colonnes, linteau et enseigne. Le toit est propre à chaque boutique.
local function pavilion(c: Ctx, look: Look)
	b(c, "Floor", 0, 0, 10, 28, 0.4, 17, C.woodLight)
	b(c, "FloorEdge", 0, 0, 1.2, 28.6, 0.3, 0.8, look.trim)
	b(c, "BackWall", 0, 0.4, 18, 27, 11.2, 0.8, look.wall)
	for _, side in { -1, 1 } do
		b(c, "SideWall", side * 13.4, 0.4, 14.4, 0.8, 11.2, 6.4, look.wall)
		b(c, "SideTrim", side * 13.4, 0.4, 14.4, 1.1, 1.4, 6.8, look.trim)
		b(c, "Column", side * 13, 0.4, 2.6, 1.6, 11.2, 1.6, look.trim)
		b(c, "ColumnFoot", side * 13, 0.4, 2.6, 2.3, 1.2, 2.3, C.stoneDark)
	end
	b(c, "Lintel", 0, 9.6, 2.6, 24.4, 2, 1.2, look.trim)
	b(c, "Ceiling", 0, 11.6, 10, 29, 0.8, 18.4, look.trim:Lerp(Color3.new(), 0.25))
	local at = look.signAt or Vector2.new(8.9, 1.4) -- hauteur, profondeur
	sign(c, "Sign", 0, at.X, at.Y, 19, 3.4, look.title, look.trim:Lerp(Color3.new(), 0.45), WHITE)
	local lamp = b(c, "Lamp", 0, 10.6, 10, 2.4, 1, 2.4, C.lamp, M.Neon)
	light(lamp, hex("ffd9a0"), 28, 1.2)
end

local function counter(
	c: Ctx,
	shopId: string,
	wing: string?,
	x: number,
	z: number,
	w: number,
	color: Color3,
	top: Color3
)
	local p = b(c, `{shopId}{wing or ""}Counter`, x, 0.4, z, w, 2.7, 2, color)
	b(c, "CounterTop", x, 3.1, z, w + 0.5, 0.35, 2.5, top)
	tag(p, "ShopCounter", { ShopId = shopId, Wing = wing })
end

local function steppedRoof(c: Ctx, color: Color3, layers: number, y: number)
	for i = 0, layers - 1 do
		local shade = if i % 2 == 0 then color else color:Lerp(Color3.new(1, 1, 1), 0.1)
		b(c, "Roof", 0, y + i * 1.6, 10, 31 - i * 5.4, 1.6, 20.4 - i * 3.6, shade)
	end
end

local function emitter(name: string, parent: Instance): ParticleEmitter?
	local kit: any = ServerStorage:FindFirstChild("HubKit")
	local source = kit and kit:FindFirstChild(`Emit_{name}`)
	if source then
		local e = source:Clone()
		e.Parent = parent
		return e
	end
	return nil
end

local function displayed(c: Ctx, id: string, source: string, at: CFrame, scale: number, spin: number?)
	local kit: any = ServerStorage:FindFirstChild("HubKit")
	local clone = kit[source]:Clone() :: Model
	clone.Name = source
	local current = clone:GetAttribute("DisplayScale") :: number
	clone:ScaleTo(clone:GetScale() * scale / current)
	clone:PivotTo(c.f * at)
	clone.Parent = c.m
	tag(clone, "GrappleDisplay", { DisplayGrapple = id, DisplayScale = scale })
	if spin then
		tag(clone, "DecorSpin", { SpinSpeed = spin })
	else
		clone:SetAttribute("SpinSpeed", nil)
	end
end

local SHOPS: { { id: string, q: number, r: number, build: (Ctx) -> () } } = {}
local function shop(id: string, q: number, r: number, build: (Ctx) -> ())
	table.insert(SHOPS, { id = id, q = q, r = r, build = build })
end

-- Magasin de grappins : un grappin géant tourne sur le toit
shop("Hall_GrappleStore", 1, 1, function(c)
	pavilion(c, { wall = hex("3f6fb8"), trim = hex("8a4f26"), roof = hex("2b4f96"), title = "GRAPPINS" })
	steppedRoof(c, hex("2b4f96"), 3, 12.4)
	cyl(c, "GiantStand", 0, 17.2, 10, 8, 1.6, C.goldDark)
	displayed(c, "Starter", "Giant", CFrame.new(0, 19.6, 10), 4.6, 30)
	counter(c, "GrappleStore", nil, 0, 11.5, 9, C.woodDark, C.gold)
	npc(
		c.m,
		"Corda",
		"Marchande de grappins",
		"Viens voir mes grappins !",
		c.f * CFrame.new(0, 0.4, 14.6),
		hex("2f6fd6"),
		hex("8a4a20"),
		hex("8a6038")
	)
	local ids = { "Vine", "Amber", "Frost", "Ember", "Astral", "Destiny" }
	for i, id in ids do
		local side = if i <= 3 then -1 else 1
		local k = (i - 1) % 3
		local x, z = side * (11.4 - k * 0.3), 5 + k * 3.6
		cyl(c, "Stand", x, 0.4, z, 2.4, 1.6, C.stoneDark)
		cyl(c, "StandTop", x, 2, z, 2.7, 0.3, C.gold)
		displayed(c, id, `Grapple_{id}`, CFrame.new(x, 2.5, z) * CFrame.Angles(0, math.rad(90), 0), 1.4)
	end
	local anchor = ghost(b(c, "EquippedShowcase", 0, 13.4, -0.4, 0.4, 0.4, 0.4, WHITE))
	anchor.Transparency = 1
	anchor.CFrame = c.f * CFrame.new(6.6, 4, 11.5)
	tag(anchor, "EquippedGrappleShowcase", { Scale = 1.1, SpinSpeed = 15 })
end)

-- Atelier : forge, enclume, presse
shop("Hall_Upgrades", 2, 0, function(c)
	pavilion(c, { wall = hex("8c4a3a"), trim = hex("3f3a40"), roof = hex("a5452e"), title = "ATELIER" })
	steppedRoof(c, hex("a5452e"), 3, 12.4)
	b(c, "Chimney", 9, 12.4, 14, 4.6, 14, 4.6, hex("6a3a30"))
	b(c, "ChimneyTop", 9, 26.4, 14, 5.6, 1.4, 5.6, hex("3f3a40"))
	local ember = b(c, "ChimneyGlow", 9, 27.4, 14, 3.4, 0.6, 3.4, hex("e0641a"), M.Neon)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(hex("cfc4bd"))
	smoke.Transparency = NumberSequence.new(0.6, 1)
	smoke.Size = NumberSequence.new(3, 9)
	smoke.Lifetime = NumberRange.new(4, 5)
	smoke.Speed = NumberRange.new(5, 7)
	smoke.Rate = 4
	smoke.Parent = ember
	-- Forge
	b(c, "Forge", 9, 0.4, 14.8, 7, 5, 5, hex("5a4a48"))
	light(b(c, "ForgeFire", 9, 1.6, 12.2, 4.4, 2.4, 0.4, hex("e0641a"), M.Neon), hex("ff9a4a"), 18, 1.6)
	counter(c, "Upgrades", nil, -1, 11.5, 9, hex("4a3a34"), hex("6a6a74"))
	npc(
		c.m,
		"Maître Boulon",
		"Forgeron",
		"Ton grappin a besoin d'un coup de neuf ?",
		c.f * CFrame.new(-1, 0.4, 14.6),
		hex("a5452e"),
		hex("3a2a22"),
		nil
	)
	-- Enclume : le grappin équipé y est posé
	b(c, "AnvilBase", 7.5, 0.4, 6, 2.4, 1.6, 2, hex("4a4650"))
	b(c, "AnvilTop", 7.5, 2, 6, 4, 1.1, 2.4, hex("6a6672"))
	local anvil = ghost(b(c, "AnvilShowcase", 7.5, 3.5, 6, 0.3, 0.3, 0.3, WHITE))
	anvil.Transparency = 1
	tag(anvil, "EquippedGrappleShowcase", { Scale = 1, SpinSpeed = 0 })
	local spark = ghost(b(c, "UpgradeSparkPoint", 7.5, 3.3, 6, 2, 0.2, 1.2, WHITE))
	spark.Transparency = 1
	emitter("UpgradeSparkPoint", spark)
	tag(spark, "UpgradeSparkPoint")
	-- Presse
	b(c, "PressBase", -9.4, 0.4, 12, 5, 1.6, 4, hex("4a4650"))
	emitter("PressCore", b(c, "PressCore", -9.4, 2, 12, 2.6, 0.5, 2, hex("d8701a"), M.Neon))
	for _, side in { -1, 1 } do
		b(c, "PressArm", -9.4 + side * 2.1, 2, 12, 0.8, 6.4, 1.6, hex("6a6672"))
	end
	b(c, "PressHead", -9.4, 8.4, 12, 5.6, 1.2, 2.6, hex("4a4650"))
	local piston = sub(c, "PressPiston")
	local ram = b(piston, "PressRam", -9.4, 5.2, 12, 3, 2.6, 1.5, hex("8a8692"));
	(piston.m :: Model).WorldPivot = ram.CFrame
	tag(piston.m, "DecorPiston", { Stroke = 2.4, Period = 3.2, FlashTarget = "PressCore" })
end)

-- Invocation : temple rond à ciel ouvert, grand œuf et cercle de runes
shop("Hall_Summoning", 2, -2, function(c)
	local violet, deep = hex("6d4bc0"), hex("3f2c7a")
	cyl(c, "Platform", 0, 0, 7, 32, 0.4, hex("8d7bb8"))
	cyl(c, "PlatformInner", 0, 0.1, 7, 27, 0.4, hex("a594cc"))
	local rune = cyl(c, "RuneRing", 0, 0.16, 7, 17, 0.42, violet, M.Neon)
	tag(rune, "SummonCircle", { Radius = 11 })
	cyl(c, "RuneInner", 0, 0.22, 7, 15.4, 0.42, hex("a594cc"))
	cyl(c, "Dais", 0, 0.5, 7, 9, 1, deep)
	cyl(c, "DaisTop", 0, 1.5, 7, 7.6, 0.4, C.gold)
	local holder = ghost(b(c, "SummonParticles", 0, 0.8, 7, 12, 0.2, 12, violet))
	holder.Transparency = 1
	local sparkles = emitter("SummonParticles", holder)
	if sparkles then
		sparkles.Enabled = false
	end
	-- L'œuf
	local egg = sub(c, "GiantEgg")
	for i, ring in { { 4.4, 1.4 }, { 6, 1.6 }, { 6.8, 2 }, { 6.2, 1.8 }, { 4.8, 1.5 }, { 2.8, 1.2 } } do
		local y = ({ 3.4, 4.8, 6.4, 8.4, 10.2, 11.7 })[i]
		local color = if i % 2 == 0 then hex("8f6be0") else hex("e6d8ff")
		ghost(b(egg, "EggLayer", 0, y, 7, ring[1], ring[2], ring[1], color))
	end
	(egg.m :: Model).WorldPivot = c.f * CFrame.new(0, 7, 7)
	tag(egg.m, "DecorSpin", { SpinSpeed = 22, BobHeight = 0.5, BobSpeed = 0.2 })
	-- Colonnes et couronne
	for i = 0, 5 do
		local a = math.rad(180 + (i - 2.5) * 38)
		local x, z = math.sin(a) * 14, 7 - math.cos(a) * 14
		cyl(c, "Pillar", x, 0.4, z, 2.2, 13 + (i % 2) * 3, hex("d8ccee"))
		cyl(c, "PillarCap", x, 13.4 + (i % 2) * 3, z, 3, 1, C.goldDark)
		local gem = ghost(
			b(
				c,
				"PillarGem",
				x,
				15.4 + (i % 2) * 3,
				z,
				1.8,
				1.8,
				1.8,
				violet,
				M.Neon,
				CFrame.Angles(math.rad(45), 0, math.rad(35))
			)
		)
		if i % 3 == 1 then
			light(gem, hex("b89cff"), 24, 1.3)
		end
	end
	local crown = sub(c, "CrystalRing")
	for i = 0, 9 do
		local a = math.rad(i * 36)
		ghost(
			b(
				crown,
				"CrystalShard",
				math.sin(a) * 7,
				19,
				7 - math.cos(a) * 7,
				1.1,
				3.4,
				1.1,
				if i % 2 == 0 then violet else C.gold,
				M.Neon,
				CFrame.Angles(0, -a, math.rad(20))
			)
		)
	end
	(crown.m :: Model).WorldPivot = c.f * CFrame.new(0, 20, 7)
	tag(crown.m, "DecorSpin", { SpinSpeed = -18, BobHeight = 0.8, BobSpeed = 0.12, SpinDistance = 260 })
	counter(c, "Summoning", "Free", -10.4, 7, 5, deep, C.gold)
	counter(c, "Summoning", "Premium", 10.4, 7, 5, C.goldDark, violet)
	npc(
		c.m,
		"Sage Lumen",
		"Invocations",
		"Les œufs t'attendent, chasseur !",
		c.f * CFrame.new(-10.4, 0.5, 10),
		violet,
		hex("e8e8f0"),
		deep
	)
	npc(
		c.m,
		"Astra",
		"Boutique étoilée",
		"Envie d'une invocation étoilée ?",
		c.f * CFrame.new(10.4, 0.5, 10),
		hex("d8a02c"),
		hex("5a3a80"),
		nil
	)
	sign(c, "Sign", 0, 1.7, 1.9, 11, 2.2, "INVOCATION", deep, WHITE)
end)

-- Boutique cosmétique : toile rose, gemme géante, cabine d'essayage
shop("Hall_Cosmetics", 1, -2, function(c)
	local pink, teal = hex("e0669e"), hex("2fa8a8")
	pavilion(
		c,
		{ wall = hex("f0a8c8"), trim = teal, roof = pink, title = "COSMÉTIQUES", signAt = Vector2.new(12.6, -0.8) }
	)
	for i = 0, 9 do
		b(
			c,
			"Awning",
			-13.5 + i * 3,
			11.2,
			-0.2,
			3,
			0.7,
			5,
			if i % 2 == 0 then pink else WHITE,
			nil,
			CFrame.Angles(math.rad(-16), 0, 0)
		)
	end
	steppedRoof(c, pink, 2, 12.4)
	local gem = sub(c, "GiantGem")
	for _, g in { { 0, 5.4, 1.6 }, { 1.6, 7.4, 1.6 }, { 3.2, 5.6, 1.4 }, { 4.6, 3.4, 1.2 } } do
		ghost(
			b(gem, "GemLayer", 0, 17.4 + g[1], 10, g[2], g[3], g[2], if g[2] > 6 then hex("c23f86") else pink, M.Neon)
		)
	end
	(gem.m :: Model).WorldPivot = c.f * CFrame.new(0, 20, 10)
	tag(gem.m, "DecorSpin", { SpinSpeed = 25, BobHeight = 0.6, BobSpeed = 0.3 })
	counter(c, "Cosmetics", nil, 2, 12, 8, teal, WHITE)
	npc(
		c.m,
		"Paillette",
		"Styliste de cordes",
		"Tu veux essayer un style ?",
		c.f * CFrame.new(2, 0.4, 15),
		pink,
		hex("f0d060"),
		nil
	)
	-- Cabine d'essayage : même contrat que StylePreview (PreviewHook = point haut de la corde)
	local cabin = sub(c, "StylePreview")
	cyl(cabin, "PreviewStand", -8.5, 0.4, 9, 3.4, 0.6, C.gold)
	cyl(cabin, "PreviewGlow", -8.5, 1, 9, 2.8, 0.12, pink, M.Neon)
	b(cabin, "PreviewHook", -8.5, 8, 9, 0.6, 0.3, 0.6, C.gold)
	local point = ghost(b(cabin, "PreviewPoint", -8.5, 3, 9, 0.4, 0.4, 0.4, WHITE))
	point.Transparency = 1
	tag(point, "StylePreview", { RopeTop = "PreviewHook", Scale = 1.6 })
	for i, color in { hex("f5ad24"), hex("8f5fd0"), hex("2f8fd0"), hex("4fae5a"), hex("d8483a") } do
		cyl(c, "RopeSpool", 9 + ((i - 1) % 2) * 2.6, 0.4 + math.floor((i - 1) / 2) * 1.7, 15.6, 2.2, 1.5, color)
	end
	local bulbs = sub(c, "Marquee")
	for i = 0, 15 do
		local bulb = b(bulbs, "MarqueeBulb", -9 + i * 1.2, 12.5, 1.2, 0.5, 0.5, 0.5, hex("f0b040"), M.Neon)
		bulb:SetAttribute("Order", i)
	end
	tag(bulbs.m, "MarqueeLights", { Speed = 7 })
end)

-- Bureau des missions : relais de chasse, grand parchemin
shop("Hall_Missions", -1, 2, function(c)
	pavilion(c, { wall = hex("a9764a"), trim = hex("3f7a48"), roof = hex("2f6a3c"), title = "MISSIONS" })
	steppedRoof(c, hex("2f6a3c"), 4, 12.4)
	-- Cible géante plantée d'un grappin
	local target = c.f * CFrame.new(0, 20.4, 0.6) * CFrame.Angles(math.rad(90), 0, 0)
	for i, ring in { { 11, "d8483a" }, { 8.4, "fff4d8" }, { 5.6, "d8483a" }, { 2.8, "f5ad24" } } do
		cylinder(c.m, "Target", ring[1], 0.8, target * CFrame.new(0, -i * 0.16, 0), hex(ring[2] :: string))
	end
	b(c, "TargetPost", 0, 14, 2, 1.6, 8, 1.6, C.woodDark)
	for _, x in { -8.4, 0, 8.4 } do
		b(c, "Parchment", x, 4, 17.4, 6, 5.6, 0.3, hex("f0dfb0"))
		for i = 0, 2 do
			b(c, "ParchmentLine", x, 5 + i * 1.3, 17.2, 4.4, 0.4, 0.2, hex("8a6a48"))
		end
		b(c, "Seal", x + 2, 4.3, 17.05, 1, 1, 0.4, hex("d8483a"))
	end
	counter(c, "Missions", nil, 0, 11.5, 10, C.woodDark, hex("3f7a48"))
	npc(
		c.m,
		"Capitaine Ronce",
		"Missions du jour",
		"Trois missions t'attendent chaque jour !",
		c.f * CFrame.new(0, 0.4, 14.4),
		hex("3f7a48"),
		hex("c06a30"),
		hex("2f4a34")
	)
	crate(c, -10, 0.4, 7, 2.2, 0.3)
	crate(c, -10.6, 0.4, 10, 1.8, 0)
	barrel({ m = c.m, f = c.f * CFrame.new(0, 0.4, 0) }, 10.4, 7)
	barrel({ m = c.m, f = c.f * CFrame.new(0, 0.4, 0) }, 10.8, 9.6)
end)

-- Archives du bestiaire : un livre ouvert en guise de toit
shop("Hall_Bestiary", -2, 2, function(c)
	pavilion(c, { wall = hex("4f7f7a"), trim = hex("5f3f2a"), roof = hex("8a2f3a"), title = "BESTIAIRE" })
	for _, side in { -1, 1 } do
		local tilt = CFrame.Angles(0, 0, side * math.rad(20))
		b(c, "BookCover", side * 8, 14.4, 10, 17, 1, 21, hex("8a2f3a"), nil, tilt)
		b(c, "BookPages", side * 7.6, 15.5, 10, 15.6, 1.3, 19, hex("f3e6c4"), nil, tilt)
		for i = 0, 4 do
			b(c, "BookLine", side * 7.4, 16.9, 4 + i * 3, 11, 0.16, 0.9, hex("8a7a60"), nil, tilt)
		end
		b(c, "BookPillar", side * 13, 12.4, 10, 1.4, 3.4, 12, hex("5f3f2a"))
	end
	b(c, "BookSpine", 0, 12.4, 10, 3, 1.4, 21.4, C.goldDark)
	-- Étagères
	for _, x in { -8.6, 8.6 } do
		b(c, "Shelf", x, 0.4, 16.8, 8, 8, 1.5, C.woodDark)
		for row = 0, 2 do
			for i = 0, 5 do
				b(
					c,
					"Book",
					x - 3.1 + i * 1.24,
					1.2 + row * 2.5,
					15.95,
					0.9,
					1.6 + ((i + row) % 3) * 0.2,
					0.7,
					({ hex("d8483a"), hex("2f8fd0"), hex("e2a838"), hex("4fae5a"), hex("8f5fd0") })[(i * 2 + row) % 5 + 1]
				)
			end
		end
	end
	counter(c, "Bestiary", nil, 0, 11.5, 8, C.woodDark, hex("8a2f3a"))
	npc(
		c.m,
		"Archiviste Plume",
		"Gardienne du bestiaire",
		"Chaque monstre a son histoire.",
		c.f * CFrame.new(0, 0.4, 14.4),
		hex("5a4a8a"),
		hex("d8d8e0"),
		nil
	)
	b(c, "Globe", -9.6, 0.4, 7, 1.2, 2, 1.2, C.woodDark)
	local globe = b(c, "GlobeBall", -9.6, 2.4, 7, 2.8, 2.8, 2.8, hex("2f8fa8"))
	globe.Shape = Enum.PartType.Ball
end)

-- Pavillon des événements : petit chapiteau
shop("Hall_Events", -2, 0, function(c)
	local red = hex("d23f3a")
	pavilion(c, { wall = hex("f0d9a0"), trim = hex("d8862a"), roof = red, title = "ÉVÉNEMENTS" })
	for i = 0, 4 do
		for k = 0, 6 do
			local w = (31 - i * 5.6) / 7
			b(
				c,
				"TentStripe",
				-(31 - i * 5.6) / 2 + (k + 0.5) * w,
				12.4 + i * 2,
				10,
				w,
				2,
				20.4 - i * 3.8,
				if k % 2 == 0 then red else WHITE
			)
		end
	end
	b(c, "TentPole", 0, 22.4, 10, 0.8, 8, 0.8, C.gold)
	local flag = sub(c, "TentFlag")
	ghost(b(flag, "Cloth", 2.6, 27, 10, 4.6, 2.8, 0.3, hex("8f5fd0")));
	(flag.m :: Model).WorldPivot = c.f * CFrame.new(0.4, 28, 10)
	tag(flag.m, "DecorSway", { SwayAngle = 8, SwaySpeed = 0.4 })
	local launcher = ghost(b(c, "FireworkLauncher", 0, 30, 10, 1, 1, 1, WHITE))
	launcher.Transparency = 1
	tag(launcher, "FireworkLauncher", { Interval = 30, Height = 18 })
	counter(c, "Events", nil, 0, 11.5, 9, red, WHITE)
	npc(
		c.m,
		"Mélodie",
		"Événement de la semaine",
		"Un nouvel événement chaque semaine !",
		c.f * CFrame.new(0, 0.4, 14.4),
		hex("8f5fd0"),
		hex("e0669e"),
		red
	)
	-- Roue des saisons sur le mur du fond
	local wheel = sub(c, "Wheel")
	for i = 0, 7 do
		local a = math.rad(i * 45)
		ghost(
			b(
				wheel,
				"WheelLight",
				math.sin(a) * 4,
				6 + math.cos(a) * 3.4,
				17.3,
				1.4,
				1.4,
				0.4,
				if i % 2 == 0 then hex("e2a838") else hex("d23f3a"),
				M.Neon
			)
		)
	end
	local bulbs = sub(c, "Marquee")
	for i = 0, 17 do
		local bulb = b(bulbs, "MarqueeBulb", -10.2 + i * 1.2, 12.5, 1.4, 0.5, 0.5, 0.5, hex("f0b040"), M.Neon)
		bulb:SetAttribute("Order", i)
	end
	tag(bulbs.m, "MarqueeLights", { Speed = 8 })
end)

-- Classements : mur des trophées et podium
shop("Monument_Leaderboards", -1, -1, function(c)
	local navy = hex("2c3a6a")
	cyl(c, "Plinth", 0, 0, 9, 32, 0.4, hex("a88a5c"))
	b(c, "Wall", 0, 0.4, 15.4, 32, 15, 1.6, navy)
	b(c, "WallCap", 0, 15.4, 15.4, 33.4, 1.4, 2.8, C.gold)
	for _, x in { -15.6, 15.6 } do
		b(c, "WallPillar", x, 0.4, 15.4, 2.4, 17, 2.6, C.goldDark)
	end
	local kit: any = ServerStorage:FindFirstChild("HubKit")
	for i, stat in { "coins", "captures", "streak" } do
		local x = (i - 2) * -9.9
		b(c, "PanelFrame", x, 5, 14.5, 9.5, 9.6, 0.5, C.goldDark)
		local panel = b(c, `Panel_{stat}`, x, 5.4, 14.2, 8.8, 8.8, 0.3, hex("1c2546"))
		local gui = kit[`Board_{stat}`]:Clone()
		gui.Face = Enum.NormalId.Front
		gui.Name = "SurfaceGui"
		gui.Parent = panel
		tag(panel, "LeaderboardPanel", { Stat = stat })
	end
	sign(c, "Sign", 0, 16.9, 15, 22, 4, "🏆 MEILLEURS CHASSEURS", navy, hex("ffd98a"))
	-- Podium
	for i, step in { { 0, 2.4, "f5ad24" }, { -4.4, 1.7, "c0c8d0" }, { 4.4, 1.1, "c07a40" } } do
		local x, h = step[1] :: number, step[2] :: number
		local block = b(c, "PodiumStep", x, 0.4, 6.4, 4.2, h, 4, hex(step[3] :: string))
		Hub.sign(
			c.m,
			"PodiumNumber",
			Vector3.new(1.6, 1, 0.2),
			block.CFrame * CFrame.new(0, 0, -2.08),
			tostring(i),
			hex(step[3] :: string),
			hex("3a2a20")
		)
	end
	-- Coupe
	cyl(c, "CupFoot", 0, 2.8, 6.4, 2, 0.6, C.goldDark)
	cyl(c, "CupStem", 0, 3.4, 6.4, 0.8, 1.6, C.gold)
	local cup = cyl(c, "Cup", 0, 5, 6.4, 3, 2.8, C.gold)
	light(cup, hex("ffd070"), 18, 1)
	tag(cup, "DecorPulseLight", { MinBrightness = 0.3, MaxBrightness = 2.2, Period = 2.4 })
	local zone = ghost(b(c, "ConfettiZone", 0, 1, 6, 13.4, 6, 5, WHITE))
	zone.Transparency = 1
	zone.CanQuery = false
	emitter("ConfettiZone", zone)
	tag(zone, "ConfettiZone", { Burst = 60 })
end)

function Town.buildShops(): { string }
	local out = {}
	for _, s in SHOPS do
		local m = Hub.section(s.id, "Shops")
		s.build({ m = m, f = site(s.q, s.r, Hub.LEVEL.mid) })
		table.insert(out, Hub.close(m, "Shops"))
	end
	return out
end

-- Portails ----------------------------------------------------------------------------------------------------

type Portal =
	{ id: string, name: string, x: number, z: number, look: Vector3, stone: string, glow: string, veil: string }

-- Trois portails par quai, du même côté que leur monde
local PORTALS: { Portal } = {
	{
		id = "ForgottenDimension",
		name = "Dimension oubliée",
		x = 141,
		z = 24,
		look = Vector3.new(96, 0, 58),
		stone = "4a3a6a",
		glow = "a04fe0",
		veil = "46236e",
	},
	{
		id = "EnchantedForest",
		name = "Forêt enchantée",
		x = 176,
		z = 60,
		look = Vector3.new(90, 0, 60),
		stone = "3f7a48",
		glow = "3fbf6a",
		veil = "1e5a32",
	},
	{
		id = "AncientDesert",
		name = "Désert des anciens",
		x = 141,
		z = 96,
		look = Vector3.new(96, 0, 62),
		stone = "c98f4a",
		glow = "e09a2a",
		veil = "785a28",
	},
	{
		id = "SkyIslands",
		name = "Îles célestes",
		x = -141,
		z = 24,
		look = Vector3.new(-96, 0, 58),
		stone = "c8d4e4",
		glow = "5fa8e0",
		veil = "6e82a0",
	},
	{
		id = "FrozenMountains",
		name = "Montagnes glacées",
		x = -176,
		z = 60,
		look = Vector3.new(-90, 0, 60),
		stone = "7fb0d0",
		glow = "3fb0e0",
		veil = "32648c",
	},
	{
		id = "CursedVolcano",
		name = "Volcan maudit",
		x = -141,
		z = 96,
		look = Vector3.new(-96, 0, 62),
		stone = "4a3a3a",
		glow = "e0501a",
		veil = "822814",
	},
}

local DRESS: { [string]: (Ctx, Color3, Color3) -> () } = {
	EnchantedForest = function(c)
		for _, m in { { -14, 4, 5.4 }, { -11.6, -3.4, 3.4 }, { 14, 3, 6.4 }, { 11.8, -3.6, 3 } } do
			local x, z, h = m[1], m[2], m[3]
			cyl(c, "MushStem", x, 0, z, h * 0.3, h, hex("efe0c0"))
			cyl(c, "MushCap", x, h * 0.86, z, h, h * 0.28, hex("c14a6b"))
			cyl(c, "MushTop", x, h * 1.1, z, h * 0.62, h * 0.2, hex("d8658a"))
		end
		for i = 0, 5 do
			ghost(b(c, "Vine", -7.5 + i * 3, 17.6 + (i % 3) * 1.2, -1.6, 0.6, 5.4 - (i % 3) * 1.2, 0.4, hex("5cb048")))
		end
	end,
	AncientDesert = function(c, stone, glow)
		for _, side in { -1, 1 } do
			b(c, "Obelisk", side * 14, 0, 1, 3.4, 15, 3.4, stone)
			b(c, "ObeliskBand", side * 14, 9, 1, 3.7, 0.8, 3.7, glow, M.Neon)
			b(c, "ObeliskCap", side * 14, 15, 1, 2.2, 2, 2.2, C.gold)
			for i = 0, 2 do
				b(c, "Dune", side * 12.4, 0, -3.4, 7 - i * 2, 0.7 * (i + 1), 5 - i * 1.4, hex("e8c27a"))
			end
		end
	end,
	FrozenMountains = function(c, stone, glow)
		for _, s in
			{
				{ -14, 1, 13, 8 },
				{ -11.6, -3, 7, -12 },
				{ -15.6, 5, 8, 14 },
				{ 14, 1, 15, -8 },
				{ 11.8, -3, 6, 13 },
				{ 15.8, 5, 9, -14 },
			}
		do
			b(
				c,
				"IceSpike",
				s[1],
				-0.8,
				s[2],
				2.6,
				s[3],
				2.6,
				if s[3] > 8 then hex("9fd4ec") else glow,
				nil,
				CFrame.Angles(0, math.rad(30), math.rad(s[4]))
			)
		end
		for i = 0, 5 do
			ghost(b(c, "Icicle", -7.5 + i * 3, 19 + (i % 2) * 1.4, -1.6, 0.9, 4 - (i % 2) * 1.4, 0.7, hex("d4f0fb")))
		end
	end,
	CursedVolcano = function(c, stone, glow)
		for _, side in { -1, 1 } do
			for i = 0, 3 do
				b(
					c,
					"Basalt",
					side * (12.6 + (i % 2) * 2.4),
					0,
					-2.6 + i * 2.5,
					2.7,
					4 + ((i * 7) % 5) * 2,
					2.7,
					if i % 2 == 0 then hex("3a3034") else stone
				)
			end
			local fire = b(c, "LavaPot", side * 9.6, 25.4, 0, 3, 1.2, 3, glow, M.Neon)
			local flame = Instance.new("Fire")
			flame.Size = 7
			flame.Heat = 10
			flame.Parent = fire
			b(c, "LavaCrack", side * 8.4, 0.62, -6, 0.6, 0.1, 9, glow, M.Neon, CFrame.Angles(0, side * 0.3, 0))
		end
	end,
	SkyIslands = function(c)
		for _, s in
			{ { -14, 0, 9 }, { -12, 6, 6.4 }, { 14, 0, 9.6 }, { 12.6, 7, 6 }, { -8, 25.6, 7 }, { 8.6, 26.4, 6 } }
		do
			ghost(b(c, "CloudPuff", s[1], s[2], 0.4, s[3], s[3] * 0.42, s[3] * 0.7, C.cloud))
			ghost(
				b(
					c,
					"CloudPuff",
					s[1] + 0.8,
					s[2] + s[3] * 0.36,
					0.2,
					s[3] * 0.6,
					s[3] * 0.34,
					s[3] * 0.5,
					C.cloudShade
				)
			)
		end
	end,
	ForgottenDimension = function(c, stone, glow)
		for i, s in
			{ { -14, 5, 3.4 }, { -13, 13, 2.4 }, { -15, 21, 2.8 }, { 14, 7, 3 }, { 15, 15, 3.6 }, { 13, 23, 2.2 } }
		do
			local cube = sub(c, "VoidCube")
			ghost(
				b(
					cube,
					"Cube",
					s[1],
					s[2],
					0,
					s[3],
					s[3],
					s[3],
					if i % 2 == 0 then glow else stone,
					if i % 2 == 0 then M.Neon else nil,
					CFrame.Angles(math.rad(35), math.rad(i * 40), 0)
				)
			);
			(cube.m :: Model).WorldPivot = c.f * CFrame.new(s[1], s[2] + s[3] / 2, 0)
			tag(cube.m, "DecorSpin", { SpinSpeed = 20 + i * 6, BobHeight = 0.9, BobSpeed = 0.15 })
		end
	end,
}

function Town.buildPortals(): { string }
	local out = {}
	for _, p in PORTALS do
		local m = Hub.section(`Portal_{p.id}`, "Portals")
		m:SetAttribute("WorldId", p.id)
		m:SetAttribute("DisplayName", p.name)
		local y = Hub.LEVEL.low + GROUND
		local at = Vector3.new(p.x, y, p.z)
		local c: Ctx = { m = m, f = CFrame.lookAt(at, Vector3.new(p.look.X, y, p.look.Z)) }
		local stone, glow = hex(p.stone), hex(p.glow)
		local dark = stone:Lerp(Color3.new(), 0.3)
		b(c, "Base", 0, 0, 0, 24, 0.55, 6, C.stoneDark)
		for _, side in { -1, 1 } do
			for i = 0, 5 do
				b(
					c,
					"PillarBlock",
					side * (9.6 + (i % 2) * 0.2),
					0.55 + i * 4,
					0,
					3.6 - (i % 2) * 0.4,
					4,
					3.6 - (i % 2) * 0.4,
					if i % 2 == 0 then stone else dark
				)
			end
			ghost(b(c, "GlowEdge", side * 7.7, 0.55, 0, 0.5, 23.4, 1.2, glow, M.Neon))
		end
		b(c, "Lintel", 0, 24.55, 0, 25, 3, 4, stone)
		b(c, "LintelTop", 0, 27.55, 0, 17, 1.8, 3.2, dark)
		local key = b(c, "Keystone", 0, 24.2, -1.4, 3.4, 3.8, 2.2, glow, M.Neon)
		light(key, glow:Lerp(Color3.new(1, 1, 1), 0.35), 34, 1.6)
		sign(c, "NameBoard", 0, 29.4, 0, 18, 3.4, p.name, hex("3c2d23"), WHITE)
		-- Surface du portail : invite posée par LobbyService (le bas doit rester à hauteur de joueur)
		local veil =
			part(m, "Membrane", Vector3.new(15.2, 23.6, 0.4), c.f * CFrame.new(0, 12.4, 0), hex(p.veil), M.Neon)
		veil.Transparency = 0.35
		veil.CanCollide = false
		veil.CastShadow = false
		tag(veil, "PortalMembrane")
		local pad = b(c, "GatherPad", 0, 0, -9.6, 15, 0.35, 13, dark)
		tag(pad, "PortalPad")
		for i = 0, 6 do
			local tile = b(c, `Tile_{p.id}`, -6 + i * 2, 0.35, -15, 1.5, 0.08, 1.5, glow)
			tile.Transparency = 0.45
			tag(tile, "PortalGlowTile", { WorldId = p.id })
		end
		DRESS[p.id](sub(c, "Dressing"), stone, glow)
		table.insert(out, Hub.close(m, "Portals"))
	end
	return out
end

-- Vie du quartier ---------------------------------------------------------------------------------------------

local function house(parent: Instance, f: CFrame, wall: Color3, roof: Color3, w: number)
	local c: Ctx = { m = model(parent, "House"), f = f }
	b(c, "Foot", 0, 0, 0, w + 1, 0.9, 11, C.stoneDark)
	b(c, "Walls", 0, 0.9, 0, w, 9, 10, wall)
	for _, x in { -w / 2, w / 2 } do
		b(c, "Corner", x, 0.9, -5, 0.9, 9.1, 0.9, C.woodDark)
	end
	b(c, "Door", 0, 0.9, -5.1, 4, 7.4, 0.5, C.woodDark)
	b(c, "DoorKnob", 1.4, 4, -5.5, 0.4, 0.4, 0.4, C.gold)
	b(c, "DoorStep", 0, 0, -6.4, 5.4, 0.5, 1.9, C.stone)
	for _, side in { -1, 1 } do
		b(c, "WindowFrame", side * (w / 2 - 1.9), 3.8, -5.1, 3, 3.6, 0.5, WHITE)
		b(c, "Window", side * (w / 2 - 1.9), 4.2, -5.25, 2.2, 2.8, 0.5, hex("e8a53c"), M.Neon)
		b(c, "FlowerBox", side * (w / 2 - 1.9), 3, -5.8, 3.2, 0.8, 1.1, C.wood)
		ghost(b(c, "Flowers", side * (w / 2 - 1.9), 3.7, -5.8, 2.8, 0.6, 0.8, hex("e0669e")))
	end
	-- Toit en écailles, comme la carapace
	for i = 0, 4 do
		b(
			c,
			"Roof",
			0,
			9.9 + i * 1.5,
			0,
			w + 3 - i * (w + 1) / 5,
			1.5,
			13 - i * 1.1,
			if i % 2 == 0 then roof else roof:Lerp(Color3.new(1, 1, 1), 0.12)
		)
	end
end

local function stall(parent: Instance, f: CFrame, cloth: Color3, goods: { string })
	local c: Ctx = { m = model(parent, "Stall"), f = f }
	b(c, "Table", 0, 0, 0, 9, 2.7, 3, C.wood)
	b(c, "TableTop", 0, 2.7, 0, 9.6, 0.3, 3.6, C.woodLight)
	for i, color in goods do
		b(c, "Goods", -3.4 + (i - 1) * 2.3, 3, 0, 1.7, 1, 1.9, hex(color))
	end
	for _, x in { -4.4, 4.4 } do
		b(c, "Pole", x, 0, 2.4, 0.6, 9.4, 0.6, C.woodDark)
		b(c, "Pole", x, 0, -2.4, 0.6, 8.2, 0.6, C.woodDark)
	end
	for i = 0, 4 do
		b(
			c,
			"Cloth",
			-4.4 + i * 2.2,
			8.7,
			0,
			2.2,
			0.4,
			7,
			if i % 2 == 0 then cloth else WHITE,
			nil,
			CFrame.Angles(math.rad(-13), 0, 0)
		)
	end
end

function Town.buildLife(): string
	local root = Hub.section("Life")
	local low = Hub.LEVEL.low + GROUND

	-- Quatre hameaux, au bord de la carapace
	local hamlets = {
		{ q = 2, r = -3, wall = "f0d9b0", roof = "b8543a", wall2 = "bcd8c8", roof2 = "3f7f8c" },
		{ q = -2, r = -1, wall = "e8c8a8", roof = "7a4fa0", wall2 = "f0e0b8", roof2 = "4f8f48" },
		{ q = 2, r = 1, wall = "f0d9b0", roof = "3f7f8c", wall2 = "e8c0a8", roof2 = "c8842c" },
		{ q = -2, r = 3, wall = "c8d8e4", roof = "b8543a", wall2 = "f0d9b0", roof2 = "5a6fb0" },
	}
	for _, h in hamlets do
		local f = site(h.q, h.r, Hub.LEVEL.low)
		house(root, f * CFrame.new(-9.4, 0, 9) * CFrame.Angles(0, math.rad(-12), 0), hex(h.wall), hex(h.roof), 13)
		house(root, f * CFrame.new(8.6, 0, 11) * CFrame.Angles(0, math.rad(14), 0), hex(h.wall2), hex(h.roof2), 11)
	end
	local function on(q: number, r: number, x: number, z: number, yaw: number): CFrame
		return site(q, r, Hub.LEVEL.low) * CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
	end
	stall(root, on(2, -3, 14, -5, 40), hex("d8483a"), { "d8483a", "e2a838", "6fae4b", "e0669e" })
	npc(
		root,
		"Mila",
		"Fruits du ciel",
		"Ces pommes ont poussé sur une tortue !",
		on(2, -3, 16.4, -2.2, 40),
		hex("4fae5a"),
		hex("8a4a20"),
		hex("e2a838")
	)
	stall(root, on(-2, 3, 14, -5, 40), hex("2f8fd0"), { "c07a40", "e8c890", "c07a40", "e8c890" })
	npc(
		root,
		"Gaspard",
		"Boulanger",
		"Du pain chaud ! La carapace garde la chaleur.",
		on(-2, 3, 16.4, -2.2, 40),
		WHITE,
		hex("5a3a22"),
		WHITE
	)
	npc(
		root,
		"Tobin",
		"Cordier",
		"Une bonne corde, ça ne lâche jamais.",
		on(3, 0, 13, 4, 10),
		hex("c8842c"),
		hex("3a2a22"),
		nil
	)
	npc(
		root,
		"Odette",
		"Doyenne",
		"Elle nage depuis mille ans. Chut, elle écoute.",
		CFrame.lookAt(Vector3.new(10, 38.02, 346), Vector3.new(0, 38.02, 310)),
		hex("8f5fd0"),
		hex("e8e8f0"),
		hex("5a3a80")
	)

	-- Étangs : passerelle et cascade qui tombe dans le vide
	for _, side in { -1, 1 } do
		local q, r = side, if side > 0 then -3 else -2
		local center = Hub.hexAt(q, r, Hub.LEVEL.low)
		local pond = model(root, "Pond")
		local from, to = Hub.hexAt(0, -3, 0), Hub.hexAt(side * 2, if side > 0 then -3 else -1, 0)
		local bridge = CFrame.lookAt(center, center + (to - from) * Vector3.new(1, 0, 1))
		part(pond, "Bridge", Vector3.new(9, 0.7, 40), bridge * CFrame.new(0, 0.2, 0), C.woodLight)
		for i = -5, 5 do
			part(pond, "BridgePlank", Vector3.new(9.4, 0.1, 1.6), bridge * CFrame.new(0, 0.56, i * 3.6), C.wood)
		end
		local out = (center - Hub.CENTER) * Vector3.new(1, 0, 1)
		local dir = out.Unit
		local edge = Hub.CENTER + dir * 196
		local flow = CFrame.lookAt(center + dir * 24, center + dir * 60)
		local length = (Vector3.new(edge.X, 0, edge.Z) - Vector3.new(center.X, 0, center.Z)).Magnitude - 22
		ghost(part(pond, "Stream", Vector3.new(11, 0.5, length), flow * CFrame.new(0, 0, -length / 2 + 6), C.water))
		local lip = flow * CFrame.new(0, 0, -length + 6)
		local fall = ghost(part(pond, "Waterfall", Vector3.new(11, 84, 1.6), lip * CFrame.new(0, -41.7, -0.8), C.water))
		fall.Transparency = 0.25
		for i = -1, 1 do
			local foam =
				ghost(part(pond, "Foam", Vector3.new(1.6, 84, 0.4), lip * CFrame.new(i * 3.4, -41.7, -1.9), C.cloud))
			foam.Transparency = 0.35
		end
		local mist = Instance.new("ParticleEmitter")
		mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
		mist.Color = ColorSequence.new(hex("eaf6ff"))
		mist.Transparency = NumberSequence.new(0.7, 1)
		mist.Size = NumberSequence.new(8, 20)
		mist.Lifetime = NumberRange.new(3, 5)
		mist.Speed = NumberRange.new(3, 6)
		mist.Rate = 5
		local foot = ghost(part(pond, "Mist", Vector3.new(12, 1, 6), lip * CFrame.new(0, -80, -3), C.cloud))
		foot.Transparency = 1
		mist.Parent = foot
		for i = 0, 6 do
			local a = i * 0.9 + side
			local p = center + Vector3.new(math.cos(a) * 13, 0.2, math.sin(a) * 13)
			if Hub.pathDistance(p) > 10 and math.abs(bridge:PointToObjectSpace(p).X) > 6.5 then
				ghost(cylinder(pond, "LilyPad", 3, 0.2, CFrame.new(p), hex("4f9a48")))
				ghost(
					part(
						pond,
						"LilyFlower",
						Vector3.new(0.9, 0.7, 0.9),
						CFrame.new(p + Vector3.new(0.3, 0.4, 0)),
						hex("f2abc9")
					)
				)
			end
		end
	end

	-- Quais : caisses, tonneaux, cordages près des pontons
	for _, side in { -1, 1 } do
		for _, z in { -12, 132 } do
			local c: Ctx =
				{ m = model(root, "Cargo"), f = CFrame.new(side * 122, low, z + (if z < 0 then -15 else 14)) }
			crate(c, 0, 0, 0, 3, 0.2)
			crate(c, 3.4, 0, 0.6, 2.4, -0.3)
			crate(c, 0.3, 3.25, 0.1, 2, 0.6)
			barrel(c, -3, 0.4)
			cyl(c, "RopeCoil", 6.6, 0, 0, 2.8, 0.9, C.rope)
		end
	end

	-- Bancs et lanternes de la place, au bord des écailles
	for i = 0, 5 do
		local a = math.rad(30 + i * 60)
		local p = Hub.CENTER + Vector3.new(math.sin(a) * 49, Hub.LEVEL.high + GROUND, -math.cos(a) * 49)
		Hub.lantern(root, p, true)
		local at = CFrame.lookAt(p, Vector3.new(Hub.CENTER.X, p.Y, Hub.CENTER.Z)) * CFrame.new(0, 0, -5)
		local seat = Instance.new("Seat")
		seat.Name = "Bench"
		seat.Size = Vector3.new(5, 0.4, 1.8)
		seat.CFrame = at * CFrame.new(0, 1.7, 0)
		seat.Color = C.woodLight
		seat.Anchored = true
		seat.TopSurface = Enum.SurfaceType.Smooth
		seat.Parent = root
		part(root, "BenchLeg", Vector3.new(4, 1.5, 1.2), at * CFrame.new(0, 0.75, 0), C.woodDark)
		part(root, "BenchBack", Vector3.new(5, 1.8, 0.4), at * CFrame.new(0, 2.9, 1.1), C.wood)
	end

	-- Arche de la queue : vers les bases
	local gate: Ctx =
		{ m = model(root, "BaseGate"), f = CFrame.lookAt(Vector3.new(0, low, -88), Vector3.new(0, low, 0)) }
	for _, side in { -1, 1 } do
		b(gate, "GatePillar", side * 10, 0, 0, 3.4, 13, 3.4, C.shell)
		b(gate, "GateFoot", side * 10, 0, 0, 4.4, 2, 4.4, C.stoneDark)
		b(gate, "GateBanner", side * 10, 4, -1.9, 2.4, 7, 0.3, hex("d8483a"))
		local bowl = b(gate, "Brazier", side * 10, 13, 0, 3, 1.2, 3, C.goldDark)
		local flame = Instance.new("Fire")
		flame.Size = 5
		flame.Heat = 8
		flame.Parent = bowl
	end
	b(gate, "GateBeam", 0, 9.6, 0, 16.6, 2.6, 2.4, C.shellLight)
	sign(gate, "GateSign", 0, 9.5, -1.5, 15.4, 2.8, "⚔ LES BASES", C.woodDark, WHITE)
	sign(
		{ m = gate.m, f = gate.f * CFrame.Angles(0, math.pi, 0) },
		"GateSignBack",
		0,
		9.5,
		-1.5,
		15.4,
		2.8,
		"PORT-ÉCAILLE",
		C.woodDark,
		WHITE
	)
	-- Et celle de la nuque
	local nape: Ctx =
		{ m = model(root, "NapeGate"), f = CFrame.lookAt(Vector3.new(0, low, 219), Vector3.new(0, low, 0)) }
	for _, side in { -1, 1 } do
		b(nape, "GatePost", side * 9, 0, 0, 1.4, 11, 1.4, C.woodDark)
	end
	b(nape, "GateBeam", 0, 10.4, 0, 21, 1.2, 1.6, C.woodDark)
	sign(nape, "GateSign", 0, 7.8, 0, 14, 2.4, "BELVÉDÈRE DU CRÂNE", C.wood, WHITE)

	-- Végétation : sur le pourtour moussu, loin des passages, et quelques arbres dans les hameaux
	local green = model(root, "Greenery")
	local rng = Random.new(77)
	local scutes = Hub.scutes()
	local placed: { Vector3 } = {}
	local trees, bushes = 0, 0
	for _ = 1, 3000 do
		if trees >= 46 and bushes >= 60 then
			break
		end
		local x, z = rng:NextNumber(-205, 205), rng:NextNumber(-125, 245)
		local p = Vector3.new(x, 10.4, z)
		local ratio = Hub.shellRatio(x, z)
		if ratio > 0.86 or Hub.pathDistance(p) < 17 then
			continue
		end
		local ok = true
		for _, s in scutes do
			if ((s.center - p) * Vector3.new(1, 0, 1)).Magnitude < 28.5 then
				ok = false
			end
		end
		for _, o in placed do
			if (o - p).Magnitude < 9 then
				ok = false
			end
		end
		-- Lits des cascades
		local offset = p - Hub.CENTER
		if offset.Z < 0 and math.abs(math.deg(math.atan2(math.abs(offset.X), -offset.Z)) - 19) < 7 then
			ok = false
		end
		if not ok then
			continue
		end
		table.insert(placed, p)
		if trees < 46 and #placed % 2 == 0 then
			trees += 1
			tree(green, p, rng:NextInteger(1, 4), rng:NextNumber(0.8, 1.35), rng:NextNumber(0, 6))
		else
			bushes += 1
			bush(
				green,
				p,
				if rng:NextNumber() < 0.5 then hex("4f9a48") else hex("3f8f6a"),
				({ hex("f2abc9"), hex("ffd257"), hex("fff4d8") })[rng:NextInteger(1, 3)]
			)
		end
	end
	-- Crâne de la tortue : un petit cerisier, bien gagné
	tree(green, Vector3.new(-17, 38, 322), 2, 1.1, 0.4)
	bush(green, Vector3.new(18.3, 37.9, 320.3), hex("4f9a48"), hex("ffd257"))
	bush(green, Vector3.new(20.3, 37.9, 330.3), hex("3f8f6a"), hex("f2abc9"))
	-- Cerisiers derrière le spawn
	for _, side in { -1, 1 } do
		tree(green, Vector3.new(side * 21, Hub.LEVEL.low + 0.1, 186), 2, 0.95, side)
	end
	return Hub.close(root)
end

return Town
