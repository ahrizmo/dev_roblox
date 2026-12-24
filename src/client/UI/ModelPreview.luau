--!strict
-- ModelPreview : aperçus 3D dans les fenêtres (mécanicien, base du joueur, monstres, grappins, œuf d'invocation).
-- Copies locales et purement visuelles : seules les pièces visibles sont gardées, sans tag (les contrôleurs qui suivent
-- les tags animeraient la copie), sans script, invite, panneau ni lumière.
-- Les aperçus de monstres et de grappins sont gardés en mémoire (attribut CACHED) : Window.clear les détache au lieu de
-- les détruire, car les fenêtres sont redessinées à chaque changement d'état.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local PetConfig = require(ReplicatedStorage.Shared.Config.PetConfig)
local Theme = require(script.Parent.Theme)

local ModelPreview = {}

ModelPreview.CACHED = "CachedPreview"

local SHAPES: { [MonsterConfig.PartShape]: Enum.PartType } = {
	Block = Enum.PartType.Block,
	Ball = Enum.PartType.Ball,
	Cylinder = Enum.PartType.Cylinder,
	Wedge = Enum.PartType.Wedge,
}
local STONE = Color3.fromRGB(112, 112, 150)
local FIELD_OF_VIEW = 30
local SILHOUETTE = Color3.fromRGB(8, 10, 24) -- monstre pas encore découvert

local cache: { [string]: ViewportFrame } = {}

local function copyParts(source: Instance, target: Instance)
	for _, instance in source:GetDescendants() do
		if instance:IsA("BasePart") and instance.Transparency < 1 then
			local copy = instance:Clone()
			for _, child in copy:GetChildren() do
				if not child:IsA("DataModelMesh") and not child:IsA("SurfaceAppearance") then
					child:Destroy()
				end
			end
			for _, tag in CollectionService:GetTags(copy) do
				CollectionService:RemoveTag(copy, tag)
			end
			copy.Anchored = true
			copy.Parent = target
		end
	end
end

local function part(
	parent: Instance,
	shape: Enum.PartType,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Shape = shape
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material
	p.Parent = parent
	return p
end

local function newViewport(world: WorldModel, from: Vector3, lookAt: Vector3, fieldOfView: number): ViewportFrame
	local viewport = Instance.new("ViewportFrame")
	viewport.BackgroundTransparency = 1
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.Ambient = Color3.fromRGB(170, 170, 190)
	viewport.LightColor = Color3.fromRGB(255, 244, 220)
	viewport.LightDirection = (lookAt - from).Unit + Vector3.new(0.4, -0.6, 0)
	local camera = Instance.new("Camera")
	camera.FieldOfView = fieldOfView
	camera.CFrame = CFrame.lookAt(from, lookAt)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	world.Parent = viewport
	return viewport
end

-- Cadre 3D remplissant `parent` ; `from` / `lookAt` en coordonnées du monde. source = nil : icône de repli.
function ModelPreview.create(
	parent: Instance,
	source: Instance?,
	from: Vector3,
	lookAt: Vector3,
	fieldOfView: number,
	fallbackIcon: string
): Frame
	local frame = Instance.new("Frame")
	frame.Name = "Preview"
	frame.Size = UDim2.fromScale(1, 1)
	frame.ClipsDescendants = true
	frame.Parent = parent
	Theme.gradient(frame, Color3.fromRGB(70, 122, 214), Color3.fromRGB(58, 44, 112))
	Theme.corner(frame, 12)
	Theme.outline(frame)

	local world = Instance.new("WorldModel")
	if source then
		copyParts(source, world)
	end
	if #world:GetChildren() == 0 then
		world:Destroy()
		local icon = Theme.icon(frame, fallbackIcon, 120)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		return frame
	end
	local viewport = newViewport(world, from, lookAt, fieldOfView)
	viewport.Parent = frame
	Theme.corner(viewport, 12)
	return frame
end

-- Socle de pierre rond à anneau lumineux, dessus à la hauteur `y`
local function pedestal(world: Instance, center: Vector3, y: number, radius: number, glow: Color3)
	local function disc(top: number, height: number, r: number, color: Color3, material: Enum.Material)
		part(
			world,
			Enum.PartType.Cylinder,
			Vector3.new(height, r * 2, r * 2),
			CFrame.new(center.X, top - height / 2, center.Z) * CFrame.Angles(0, 0, math.pi / 2),
			color,
			material
		)
	end
	-- Couleur assombrie : le Neon éclaircit beaucoup dans un ViewportFrame
	disc(y, radius * 0.06, radius * 0.86, Theme.darken(glow, 0.35), Enum.Material.Neon)
	disc(y - radius * 0.03, radius * 0.24, radius, STONE, Enum.Material.Slate)
	disc(y - radius * 0.27, radius * 0.26, radius * 1.16, Theme.darken(STONE, 0.3), Enum.Material.Slate)
end

-- Cadre la caméra sur le contenu de `model` (devant, un peu de côté et au-dessus)
local function frameModel(world: WorldModel, model: Model, glow: Color3?, zoom: number): ViewportFrame
	local box, size = model:GetBoundingBox()
	local center = box.Position
	local radius = math.max(size.X, size.Z) / 2
	local extent = math.max(size.Y, size.X * 0.95, size.Z * 0.8) / 2
	local lookAt = center
	if glow then
		local base = math.max(radius * 0.8, size.Y * 0.3)
		pedestal(world, center, center.Y - size.Y / 2, base, glow)
		extent = math.max(extent + base * 0.3, base * 1.25)
		lookAt = center - Vector3.new(0, base * 0.25, 0)
	end
	local distance = (extent * 1.12 / math.tan(math.rad(FIELD_OF_VIEW / 2)) + radius * 0.6) / zoom
	local direction = Vector3.new(0.45, 0.26, -1).Unit
	return newViewport(world, lookAt + direction * distance, lookAt, FIELD_OF_VIEW)
end

local function attach(key: string, parent: Instance, viewport: ViewportFrame): ViewportFrame
	viewport:SetAttribute(ModelPreview.CACHED, true)
	viewport.Name = "Preview"
	cache[key] = viewport
	viewport.Parent = parent
	return viewport
end

local function blacken(model: Model)
	for _, instance in model:GetDescendants() do
		if instance:IsA("MeshPart") then
			instance.TextureID = ""
			instance.Color = SILHOUETTE
			instance.Material = Enum.Material.SmoothPlastic
		end
	end
end

-- Monstre : maillages texturés publiés par le serveur (ReplicatedStorage.MonsterPreviews), sinon blocs de MonsterConfig
-- (monstre sans maillages, ou pas encore chargés). Sur un socle si `glow` est donné. hidden : silhouette noire (pas encore découvert).
function ModelPreview.monster(parent: Instance, monsterId: string, hidden: boolean, glow: Color3?): ViewportFrame?
	local def = MonsterConfig.get(monsterId)
	if def == nil then
		return nil
	end
	local folder = ReplicatedStorage:FindFirstChild(Constants.MONSTER_PREVIEWS)
	local source = folder and folder:FindFirstChild(monsterId)
	local key = `monster:{monsterId}:{glow ~= nil}:{hidden}:{source ~= nil}`
	local viewport = cache[key]
	if viewport then
		viewport.Parent = parent
	else
		local world = Instance.new("WorldModel")
		local model = Instance.new("Model")
		model.Parent = world
		if source then
			copyParts(source, model)
			if hidden then
				blacken(model)
			end
		end
		for _, block in if source then {} else def.parts do
			local p = part(
				model,
				SHAPES[block.shape],
				block.size,
				block.offset,
				if hidden then SILHOUETTE else block.color,
				if hidden then Enum.Material.SmoothPlastic else block.material
			)
			p.Transparency = block.transparency
		end
		viewport = attach(key, parent, frameModel(world, model, glow, 1))
	end
	return viewport
end

-- Grappin : modèle publié par le serveur (ReplicatedStorage.GrapplePreviews), griffes vers le haut à droite.
-- Renvoie nil tant qu'il n'est pas disponible (l'appelant montre une icône).
function ModelPreview.grapple(parent: Instance, grappleId: string, glow: Color3?): ViewportFrame?
	local key = `grapple:{grappleId}:{glow ~= nil}`
	local viewport = cache[key]
	if viewport then
		viewport.Parent = parent
		return viewport
	end
	local folder = ReplicatedStorage:FindFirstChild(Constants.GRAPPLE_PREVIEWS)
	local source = folder and folder:FindFirstChild(grappleId)
	if source == nil then
		return nil
	end
	local world = Instance.new("WorldModel")
	local model = Instance.new("Model")
	copyParts(source, model)
	model.Parent = world
	model:PivotTo(CFrame.Angles(0, math.rad(25), math.rad(135)) * model:GetPivot().Rotation)
	return attach(key, parent, frameModel(world, model, glow, if glow then 1.15 else 1.3))
end

-- Vignette au bord droit de `holder`, à `top` pixels du haut. C'est une copie : l'aperçu en cache n'a qu'un
-- seul parent, et un même objet peut apparaître plusieurs fois.
local function thumb(holder: Instance, cached: ViewportFrame?, size: number, top: number)
	if cached == nil then
		return -- modèle pas (encore) disponible
	end
	local view = cached:Clone()
	cached.Parent = nil
	view:SetAttribute(ModelPreview.CACHED, nil)
	view.AnchorPoint = Vector2.new(1, 0)
	view.Position = UDim2.new(1, -4, 0, top)
	view.Size = UDim2.fromOffset(size, size)
	view.ZIndex = 2
	view.Parent = holder
end

function ModelPreview.grappleThumb(holder: Instance, grappleId: string, size: number, top: number)
	thumb(holder, ModelPreview.grapple(holder, grappleId), size, top)
end

-- Familier : modèle publié par le serveur (PetConfig.MODELS_FOLDER). Renvoie nil tant qu'il n'est pas disponible.
function ModelPreview.pet(parent: Instance, petId: string): ViewportFrame?
	local key = `pet:{petId}`
	local viewport = cache[key]
	if viewport then
		viewport.Parent = parent
		return viewport
	end
	local folder = ReplicatedStorage:FindFirstChild(PetConfig.MODELS_FOLDER)
	local source = folder and folder:FindFirstChild(petId)
	if source == nil then
		return nil
	end
	local world = Instance.new("WorldModel")
	local model = Instance.new("Model")
	copyParts(source, model)
	model.Parent = world
	return attach(key, parent, frameModel(world, model, nil, 1.1))
end

function ModelPreview.petThumb(holder: Instance, petId: string, size: number)
	thumb(holder, ModelPreview.pet(holder, petId), size, 4)
end

function ModelPreview.monsterThumb(holder: Instance, monsterId: string, size: number)
	thumb(holder, ModelPreview.monster(holder, monsterId, false), size, 4)
end

-- Œuf d'invocation : œuf violet veiné de lumière sur un socle, entouré de cristaux
function ModelPreview.egg(parent: Instance): ViewportFrame
	local viewport = cache.egg
	if viewport then
		viewport.Parent = parent
		return viewport
	end
	local purple = Color3.fromRGB(112, 40, 190)
	local glow = Color3.fromRGB(196, 110, 255)
	local world = Instance.new("WorldModel")
	-- Deux ellipsoïdes de même largeur et de même centre : bas rond, haut allongé = un œuf
	local function ellipsoid(size: Vector3, color: Color3)
		local p = part(world, Enum.PartType.Block, size, CFrame.new(0, 1.85, 0), color, Enum.Material.SmoothPlastic)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	ellipsoid(Vector3.new(4, 3.9, 4), purple)
	ellipsoid(Vector3.new(4, 6.2, 4), purple)
	-- Anneau d'énergie incliné autour de l'œuf
	local segments = 40
	local ringRadius = 2.9
	local tilt = CFrame.new(0, 2, 0) * CFrame.Angles(math.rad(14), 0, math.rad(10))
	for i = 1, segments do
		local ring = tilt * CFrame.Angles(0, i / segments * 2 * math.pi, 0) * CFrame.new(0, 0, ringRadius)
		local length = 2 * math.pi * ringRadius / segments + 0.05
		part(world, Enum.PartType.Block, Vector3.new(length, 0.09, 0.09), ring, glow, Enum.Material.Neon)
	end
	pedestal(world, Vector3.zero, 0.1, 2.7, Color3.fromRGB(255, 150, 40))
	-- Éclats de cristal en lévitation
	local crystals = {
		{ -3.7, 3.9, 0.9 },
		{ 3.6, 4.4, 0.8 },
		{ -3.6, 0.9, 1.1 },
		{ 3.7, 0.9, 1.1 },
		{ -2.4, 5.6, 0.6 },
		{ 2.5, 5.9, 0.5 },
	}
	for index, spec in crystals do
		local width = spec[3] * 0.62
		local lean = CFrame.new(spec[1], spec[2], 0.4)
			* CFrame.Angles(math.rad(12), math.rad(20 + index * 25), math.rad(if index % 2 == 0 then 18 else -18))
		local color = Color3.fromRGB(150, 70, 235):Lerp(Color3.fromRGB(230, 90, 220), index % 3 * 0.4)
		part(
			world,
			Enum.PartType.Block,
			Vector3.new(width, width * 1.7, width),
			lean,
			color,
			Enum.Material.SmoothPlastic
		)
		-- Pointes : le même cube tourné sur sa diagonale, à chaque bout
		for _, side in { -1, 1 } do
			part(
				world,
				Enum.PartType.Block,
				Vector3.new(width * 0.7, width * 0.7, width * 0.99),
				lean * CFrame.new(0, side * width * 0.85, 0) * CFrame.Angles(0, 0, math.rad(45)),
				Theme.lighten(color, 0.2),
				Enum.Material.SmoothPlastic
			)
		end
	end
	return attach("egg", parent, newViewport(world, Vector3.new(0, 4.6, -17), Vector3.new(0, 2.3, 0), 30))
end

return ModelPreview
