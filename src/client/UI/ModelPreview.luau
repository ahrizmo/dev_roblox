--!strict
-- ModelPreview : aperçus 3D dans les fenêtres (mécanicien, base du joueur, monstres, grappins, familiers).
-- Copies locales et purement visuelles : seules les pièces visibles sont gardées, sans tag (les contrôleurs qui suivent
-- les tags animeraient la copie), sans script, invite, panneau ni lumière.
-- Les aperçus de monstres et de grappins sont gardés en mémoire (attribut CACHED) : Window.clear les détache au lieu de
-- les détruire, car les fenêtres sont redessinées à chaque changement d'état.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local PetConfig = require(ReplicatedStorage.Shared.Config.PetConfig)
local SkinRig = require(ReplicatedStorage.Shared.Modules.SkinRig)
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
local LATE_CHECK = 0.25 -- s entre deux essais quand un modèle n'est pas encore arrivé
local LATE_TIMEOUT = 180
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
-- `live` : aperçu à part, que l'appelant anime (ShopArt.liveMonster) ; les vignettes copient l'autre, immobile.
function ModelPreview.monster(
	parent: Instance,
	monsterId: string,
	hidden: boolean,
	glow: Color3?,
	live: boolean?
): ViewportFrame?
	local def = MonsterConfig.get(monsterId)
	if def == nil then
		return nil
	end
	local folder = ReplicatedStorage:FindFirstChild(Constants.MONSTER_PREVIEWS)
	local source = folder and folder:FindFirstChild(monsterId)
	local key = `monster:{monsterId}:{glow ~= nil}:{hidden}:{source ~= nil}:{live == true}`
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
		viewport = attach(key, parent, frameModel(world, model, glow, if live then 0.88 else 1)) -- de la place pour ses gestes
	end
	return viewport
end

-- Grappin : modèle publié par le serveur (ReplicatedStorage.GrapplePreviews), griffes vers le haut à droite.
-- Skin de grappin : même dossier, nom précédé de SkinConfig.PREVIEW_PREFIX.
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
	local count = source:GetAttribute(SkinRig.PART_COUNT)
	if typeof(count) == "number" and #source:GetChildren() < count then
		return nil -- skin pas encore entièrement arrivé
	end
	local world = Instance.new("WorldModel")
	local model = Instance.new("Model")
	copyParts(source, model)
	model.Parent = world
	model:PivotTo(CFrame.Angles(0, math.rad(25), math.rad(135)) * model:GetPivot().Rotation)
	-- Tête large des skins : cadrage plus large, sinon elle touche le bord
	local zoom = if glow then 1.15 elseif count then 1.08 else 1.3
	return attach(key, parent, frameModel(world, model, glow, zoom))
end

-- Modèle pas encore arrivé (le serveur les publie quelques secondes après le démarrage) : appelle `draw` jusqu'à ce qu'il
-- réponde vrai. Abandonne dès que `holder` quitte l'écran : une fenêtre redessinée relance sa propre attente.
local function retryLater(holder: Instance, draw: () -> boolean)
	task.spawn(function()
		local deadline = os.clock() + LATE_TIMEOUT
		repeat
			task.wait(LATE_CHECK)
			if not holder:IsDescendantOf(game) then
				return
			end
		until draw() or os.clock() > deadline
	end)
end

-- Grappin ou skin, avec une icône en attendant que le modèle arrive.
function ModelPreview.grappleOrIcon(
	parent: Instance,
	grappleId: string,
	iconSize: number,
	glow: Color3?,
	zIndex: number?
)
	local icon: ImageLabel? = nil
	local function draw(): boolean
		local viewport = ModelPreview.grapple(parent, grappleId, glow)
		if viewport == nil then
			return false
		end
		if zIndex then
			viewport.ZIndex = zIndex
		end
		if icon then
			icon:Destroy()
		end
		return true
	end
	if draw() then
		return
	end
	local waiting = Theme.icon(parent, ":hook:", iconSize)
	waiting.AnchorPoint = Vector2.new(0.5, 0.5)
	waiting.Position = UDim2.fromScale(0.5, 0.5)
	icon = waiting
	retryLater(parent, draw)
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

-- Renvoie faux si le modèle n'est pas (encore) disponible.
function ModelPreview.grappleThumb(holder: Instance, grappleId: string, size: number, top: number): boolean
	-- L'aperçu peut être affiché ailleurs (carte de la Boutique qu'on vient d'équiper) : il y retourne après la copie
	local shown = cache[`grapple:{grappleId}:false`]
	local home = shown and shown.Parent
	local viewport = ModelPreview.grapple(holder, grappleId)
	thumb(holder, viewport, size, top)
	if shown and home then
		shown.Parent = home
	end
	return viewport ~= nil
end

-- Même vignette, posée plus tard si le modèle n'est pas encore arrivé.
function ModelPreview.grappleThumbLate(holder: Instance, grappleId: string, size: number, top: number)
	if not ModelPreview.grappleThumb(holder, grappleId, size, top) then
		retryLater(holder, function()
			return ModelPreview.grappleThumb(holder, grappleId, size, top)
		end)
	end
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

-- Renvoie faux si le modèle n'est pas (encore) disponible.
function ModelPreview.petThumb(holder: Instance, petId: string, size: number, top: number?): boolean
	local viewport = ModelPreview.pet(holder, petId)
	thumb(holder, viewport, size, top or 4)
	return viewport ~= nil
end

function ModelPreview.monsterThumb(holder: Instance, monsterId: string, size: number)
	thumb(holder, ModelPreview.monster(holder, monsterId, false), size, 4)
end

return ModelPreview
