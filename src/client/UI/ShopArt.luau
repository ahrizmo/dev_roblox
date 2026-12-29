--!strict
-- ShopArt : visuels de la Boutique, dessinés en code (aucune image publiée) : rayons de lumière, reflets en biais,
-- corde et projectile d'un style, étoiles et coffre voxel. Purement décoratif.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local IdlePoser = require(script.Parent.Parent.Effects.IdlePoser)
local ModelPreview = require(script.Parent.ModelPreview)
local PremiumConfig = require(ReplicatedStorage.Shared.Config.PremiumConfig)
local QualityManager = require(script.Parent.Parent.Effects.QualityManager)
local RopeFx = require(script.Parent.Parent.Effects.RopeFx)
local Theme = require(script.Parent.Theme)

local ShopArt = {}

local WHITE = Color3.new(1, 1, 1)
local FIELD_OF_VIEW = 30

local function block(parent: Instance, className: string, size: Vector3, cframe: CFrame, color: Color3): BasePart
	local p = Instance.new(className) :: BasePart
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

local function newViewport(name: string, from: Vector3, lookAt: Vector3): (ViewportFrame, WorldModel)
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = name
	viewport.BackgroundTransparency = 1
	viewport.Size = UDim2.fromScale(1, 1)
	local camera = Instance.new("Camera")
	camera.FieldOfView = FIELD_OF_VIEW
	camera.CFrame = CFrame.lookAt(from, lookAt)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	return viewport, world
end

-- Modèles construits une seule fois puis copiés : la fenêtre est redessinée à chaque changement d'état.
local templates: { [string]: ViewportFrame } = {}

local function fromTemplate(key: string, parent: Instance, build: () -> ViewportFrame): ViewportFrame
	local template = templates[key]
	if template == nil then
		template = build()
		templates[key] = template
	end
	local copy = template:Clone()
	-- La copie doit viser SA caméra
	copy.CurrentCamera = copy:FindFirstChildOfClass("Camera") :: Camera
	copy.Parent = parent
	return copy
end

-- Rayons de lumière partant du centre (fond des cartes). `strength` : 0 = invisible, 1 = blanc opaque.
function ShopArt.sunburst(parent: Instance, strength: number, radius: number): ViewportFrame
	local view = fromTemplate("sunburst", parent, function()
		local viewport, world = newViewport("Sunburst", Vector3.new(40, 0, 0), Vector3.zero)
		viewport.Ambient = WHITE
		viewport.LightColor = Color3.new(0, 0, 0)
		local rays = 12
		local length = 160 -- dépasse aussi des cartes très larges
		local width = length * math.tan(math.pi / rays)
		for i = 1, rays do
			-- La pointe du WedgePart (en bas à l'avant) est posée au centre
			local cframe = CFrame.Angles(i / rays * 2 * math.pi, 0, 0) * CFrame.new(0, width / 2, length / 2)
			block(world, "WedgePart", Vector3.new(0.1, width, length), cframe, WHITE)
		end
		return viewport
	end)
	view.ImageTransparency = 1 - strength
	Theme.corner(view, radius)
	return view
end

-- Reflets en biais sur toute la surface (barre de titre, pastilles). Le dégradé suit les coins arrondis.
function ShopArt.shine(parent: Instance, radius: number, strength: number): Frame
	local shine = Instance.new("Frame")
	shine.Name = "Shine"
	shine.Size = UDim2.fromScale(1, 1)
	shine.BackgroundColor3 = WHITE
	shine.BorderSizePixel = 0
	shine.Parent = parent
	Theme.corner(shine, radius)
	local keys = { NumberSequenceKeypoint.new(0, 1) }
	for _, band in { { 0.2, 0.28 }, { 0.31, 0.33 }, { 0.66, 0.78 } } do
		table.insert(keys, NumberSequenceKeypoint.new(band[1], 1))
		table.insert(keys, NumberSequenceKeypoint.new(band[1] + 0.002, 1 - strength))
		table.insert(keys, NumberSequenceKeypoint.new(band[2], 1 - strength))
		table.insert(keys, NumberSequenceKeypoint.new(band[2] + 0.002, 1))
	end
	table.insert(keys, NumberSequenceKeypoint.new(1, 1))
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 20
	gradient.Transparency = NumberSequence.new(keys)
	gradient.Parent = shine
	return shine
end

-- Texte en dégradé (titres de bannière). Le contour garde sa couleur.
function ShopArt.textGradient(label: TextLabel, top: Color3, bottom: Color3)
	label.TextColor3 = WHITE
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(top, bottom)
	gradient.Parent = label
end

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- La vraie corde du style, avec ses effets animés (les mêmes qu'en jeu). Immobile en effets réduits.
local LIVE_FROM, LIVE_TO = Vector3.new(-2.5, -0.5, 0), Vector3.new(2.1, 0.45, 0)
-- Petites vignettes presque carrées (coffre) : corde courte, plus penchée
local TILE_FROM, TILE_TO = Vector3.new(-0.95, -0.6, 0), Vector3.new(0.5, 0.4, 0)

-- Vrai si l'élément n'est pas défilé hors de sa fenêtre : inutile d'animer ce qu'on ne voit pas
local function isOnScreen(object: GuiObject, scroll: ScrollingFrame?): boolean
	if scroll == nil then
		return true
	end
	local top = object.AbsolutePosition.Y
	local from = scroll.AbsolutePosition.Y
	return top + object.AbsoluteSize.Y > from and top < from + scroll.AbsoluteSize.Y
end

function ShopArt.liveRope(parent: Instance, style: PremiumConfig.Style, tile: boolean?)
	local from, to = if tile then TILE_FROM else LIVE_FROM, if tile then TILE_TO else LIVE_TO
	local distance = if tile then 5.3 else 4.7
	local viewport, world = newViewport("LiveRope", Vector3.new(0, 0.15, distance), Vector3.new(0, 0.15, 0))
	viewport.Ambient = Color3.fromRGB(215, 215, 215)
	viewport.LightColor = Color3.fromRGB(120, 120, 120)
	viewport.ZIndex = 5
	local span = to - from
	block(world, "Part", Vector3.new(0.16, 0.16, span.Magnitude), CFrame.lookAt((from + to) / 2, to), rgb(style.rope))
	local ball =
		block(world, "Part", Vector3.one * (if tile then 0.6 else 0.75), CFrame.new(to), rgb(style.projectile)) :: Part
	ball.Shape = Enum.PartType.Ball
	viewport.Parent = parent
	local effect = RopeFx.new(world, style.id)
	if effect == nil then
		return
	end
	local points = { from, to }
	local head = if tile then nil else to -- sans halo dans une petite vignette : il cacherait la boule
	effect:update(points, head)
	if QualityManager.isLow() then
		return
	end
	local scroll = parent:FindFirstAncestorWhichIsA("ScrollingFrame")
	local connection = RunService.RenderStepped:Connect(function()
		if isOnScreen(viewport, scroll) then
			effect:update(points, head)
		end
	end)
	viewport.Destroying:Connect(function()
		connection:Disconnect()
	end)
end

-- Affiché pour de vrai : ni détaché, ni dans une fenêtre fermée
local function isShown(object: GuiObject): boolean
	local current: Instance? = object
	while current and current:IsA("GuiObject") do
		if not current.Visible then
			return false
		end
		current = current.Parent
	end
	return current ~= nil and current:IsA("LayerCollector") and current.Enabled
end

local LOW_INTERVAL = 1 / 20 -- s entre deux images en effets réduits (téléphones)
local animatedViews: { [ViewportFrame]: boolean } = {}

-- Aperçu d'un monstre qui joue son attente propre (IdleMotion). Immobile en mode Performance ou s'il n'en a pas.
function ShopArt.liveMonster(parent: Instance, monsterId: string): ViewportFrame?
	local viewport = ModelPreview.monster(parent, monsterId, false, nil, true)
	if viewport == nil or animatedViews[viewport] then
		return viewport -- gardé en mémoire d'un affichage à l'autre : déjà animé
	end
	local poser = IdlePoser.new(viewport, monsterId)
	if poser == nil then
		return viewport
	end
	animatedViews[viewport] = true
	local waiting = 0
	RunService.RenderStepped:Connect(function(dt)
		local level = QualityManager.getLevel()
		if level == "minimal" or not isShown(viewport) then
			return
		end
		if not isOnScreen(viewport, viewport:FindFirstAncestorWhichIsA("ScrollingFrame")) then
			return
		end
		waiting += dt
		if level == "low" and waiting < LOW_INTERVAL then
			return
		end
		poser:update(math.min(waiting, 0.1), CFrame.identity, 1)
		waiting = 0
	end)
	return viewport
end

local STAR = {
	"....#....",
	"....#....",
	"...###...",
	"#########",
	".#######.",
	"..#####..",
	"..#####..",
	".###.###.",
	".#.....#.",
}
local STAR_COLOR = Color3.fromRGB(255, 200, 30)

-- Étoile voxel de `width` studs, face vers -Z
local function star(world: Instance, at: CFrame, width: number)
	local cell = width / 9
	for row, line in STAR do
		local from, run = line:find("#+")
		while from and run do
			local count = run - from + 1
			local x = (from + run) / 2 - 5
			block(
				world,
				"Part",
				Vector3.new(count * cell, cell, cell * 2.4),
				at * CFrame.new(x * cell, (5 - row) * cell, 0),
				Theme.lighten(STAR_COLOR, math.max(0, (5 - row) * 0.09))
					:Lerp(Color3.fromRGB(240, 130, 10), math.max(0, (row - 5) * 0.12))
			)
			from, run = line:find("#+", run + 1)
		end
	end
end

local function chest(world: Instance)
	local wood = Color3.fromRGB(120, 62, 214)
	local dark = Color3.fromRGB(78, 36, 156)
	local gold = Theme.COLORS.GOLD
	block(world, "Part", Vector3.new(6.4, 2.6, 4), CFrame.new(0, 1.3, 0), wood)
	block(world, "Part", Vector3.new(6.7, 0.45, 4.3), CFrame.new(0, 2.55, 0), gold)
	block(world, "Part", Vector3.new(6.7, 0.45, 4.3), CFrame.new(0, 0.2, 0), gold)
	for _, x in { -3.05, 3.05 } do
		block(world, "Part", Vector3.new(0.6, 2.7, 4.35), CFrame.new(x, 1.35, 0), gold)
	end
	block(world, "Part", Vector3.new(1.3, 1.3, 0.5), CFrame.new(0, 1.9, -2.15), Theme.lighten(gold, 0.35))
	block(world, "Part", Vector3.new(0.4, 0.6, 0.2), CFrame.new(0, 1.85, -2.45), dark)
	-- Couvercle ouvert vers l'arrière
	local lid = CFrame.new(0, 2.8, 2) * CFrame.Angles(math.rad(70), 0, 0) * CFrame.new(0, 0.7, -2)
	block(world, "Part", Vector3.new(6.4, 1.4, 4), lid, dark)
	for _, x in { -3.05, 3.05 } do
		block(world, "Part", Vector3.new(0.6, 1.55, 4.2), lid * CFrame.new(x, 0, 0), gold)
	end
	block(world, "Part", Vector3.new(6.7, 1.5, 0.45), lid * CFrame.new(0, 0, -1.95), gold)
	-- Étoiles qui débordent
	for _, s in
		{
			{ -1.7, 3.4, -0.5, 2.7, 16 },
			{ 1.8, 3.4, -0.6, 2.6, -14 },
			{ 0, 4.1, -0.9, 3.4, 4 },
			{ -2.9, 0.8, -3.2, 1.9, 12 },
			{ 2.8, 0.8, -3.1, 1.7, -18 },
		}
	do
		star(world, CFrame.new(s[1], s[2], s[3]) * CFrame.Angles(0, 0, math.rad(s[5])), s[4])
	end
end

-- Étoiles d'un pack : 1 = une étoile, 2 = un tas, 3 et plus = un coffre plein.
function ShopArt.stars(parent: Instance, level: number): ViewportFrame
	local kind = math.clamp(level, 1, 3)
	return fromTemplate(`stars{kind}`, parent, function()
		local lookAt = if kind == 3 then Vector3.new(0, 2.7, 0) else Vector3.zero
		local from = if kind == 3 then Vector3.new(3.4, 6.2, -16.5) else Vector3.new(2.2, 1.2, -13)
		local viewport, world = newViewport("Stars", from, lookAt)
		viewport.Ambient = Color3.fromRGB(180, 175, 185)
		viewport.LightColor = Color3.fromRGB(255, 244, 220)
		viewport.LightDirection = (lookAt - from).Unit + Vector3.new(0.4, -0.7, 0)
		if kind == 1 then
			star(world, CFrame.Angles(0, 0, math.rad(8)), 4.6)
		elseif kind == 2 then
			star(world, CFrame.new(0, 1.1, 0.8) * CFrame.Angles(0, 0, math.rad(-4)), 3.5)
			star(world, CFrame.new(-1.6, -0.9, -0.3) * CFrame.Angles(0, 0, math.rad(12)), 3.1)
			star(world, CFrame.new(1.6, -1, -0.5) * CFrame.Angles(0, 0, math.rad(-12)), 3.1)
		else
			chest(world)
		end
		return viewport
	end)
end

return ShopArt
