--!strict
-- MonsterBuilder : construit le Model d'un monstre à partir de sa définition (MonsterConfig).
-- Structure : Root (invisible, ancré, PrimaryPart, hitbox) + parts visuelles reliées par des Motor6D
-- (un Motor6D par part, nommé comme elle, attribut « Role » pour l'animation côté client ;
-- attribut « JointCount » sur le Root pour que le client sache quand tout est répliqué).
--
-- Sources de modèle, dans l'ordre :
-- 0. Maillages texturés publiés (MonsterMeshData, voir MonsterMeshBuilder), une fois préchargés.
-- 1. Modèle Blender importé : ServerStorage.MonsterModels.<Id> (fichier assets/monsters/models/<Id>.rbxm).
--    Couleurs, matériaux et rôles viennent de MonsterModelStyle (généré par tools/blender/generate_monsters.py).
--    Les marqueurs MarkerOrigin / MarkerFront / MarkerUp donnent le repère et l'échelle d'origine.
-- 2. Sinon (pas encore importé) : modèle en Parts décrit dans MonsterConfig.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local MonsterMeshBuilder = require(script.Parent.MonsterMeshBuilder)
local MonsterModelStyle = require(script.Parent.MonsterModelStyle)
local MutationLogic = require(ReplicatedStorage.Shared.Modules.MutationLogic)

local MARKER_SPACING = 2 -- distance (studs) entre MarkerOrigin et MarkerFront / MarkerUp dans le script Blender

local SHAPES: { [MonsterConfig.PartShape]: Enum.PartType } = {
	Block = Enum.PartType.Block,
	Ball = Enum.PartType.Ball,
	Cylinder = Enum.PartType.Cylinder,
	Wedge = Enum.PartType.Wedge,
}

local MonsterBuilder = {}

local function addJoint(
	root: BasePart,
	part: BasePart,
	offset: CFrame,
	role: string,
	pivot: Vector3?,
	chain: number?
): Motor6D
	local motor = Instance.new("Motor6D")
	motor.Name = part.Name
	motor.Part0 = root
	motor.Part1 = part
	motor.C0 = offset
	motor:SetAttribute("Role", role)
	if pivot then
		motor:SetAttribute("Pivot", pivot) -- articulation (repère du Root) : voir PartDef.pivot
	end
	if chain then
		motor:SetAttribute("Chain", chain) -- rang dans une queue articulée : voir PartDef.chain
	end
	motor.Parent = root
	return motor
end

local function addLight(part: BasePart, color: Color3)
	local pointLight = Instance.new("PointLight")
	pointLight.Color = color
	pointLight.Range = 10
	pointLight.Brightness = 1.5
	pointLight.Parent = part
end

local function prepareVisual(p: BasePart)
	p.Anchored = false
	p.CanCollide = false
	p.CanTouch = false
	p.Massless = true
end

local function buildPart(def: MonsterConfig.PartDef, root: BasePart, parent: Instance): number
	local p = Instance.new("Part")
	p.Name = def.name
	p.Shape = SHAPES[def.shape]
	p.Size = def.size
	p.Color = def.color
	p.Material = def.material
	p.Transparency = def.transparency
	prepareVisual(p)
	p.CastShadow = def.material ~= Enum.Material.Neon
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = root.CFrame * def.offset
	p.Parent = parent

	local light = def.light
	if light then
		addLight(p, light)
	end
	addJoint(root, p, def.offset, def.role, def.pivot, def.chain)
	return 1
end

local function findPart(container: Instance, name: string): BasePart?
	local found = container:FindFirstChild(name, true)
	return if found and found:IsA("BasePart") then found else nil
end

-- Construit les parts à partir du modèle Blender importé. Renvoie le nombre de joints, ou nil si le modèle
-- est inutilisable (marqueurs absents) : on retombe alors sur les Parts.
local function buildFromTemplate(
	template: Instance,
	styles: { [string]: any },
	root: BasePart,
	parent: Instance
): number?
	local copy = template:Clone()
	local origin = findPart(copy, "MarkerOrigin")
	local front = findPart(copy, "MarkerFront")
	local up = findPart(copy, "MarkerUp")
	if origin == nil or front == nil or up == nil then
		warn(`[MonsterBuilder] {template.Name} : marqueurs absents, modèle en Parts utilisé`)
		copy:Destroy()
		return nil
	end
	-- Repère d'origine reconstruit à partir des marqueurs : insensible aux conversions d'axes / d'unités de l'import.
	local toFront = front.Position - origin.Position
	local toUp = up.Position - origin.Position
	local scale = MARKER_SPACING / toFront.Magnitude
	local reference = CFrame.lookAt(origin.Position, front.Position, toUp.Unit)

	local count = 0
	for _, descendant in copy:GetDescendants() do
		if not descendant:IsA("BasePart") or descendant.Name:sub(1, 6) == "Marker" then
			continue
		end
		local relative = reference:ToObjectSpace(descendant.CFrame)
		local offset = CFrame.new(relative.Position * scale) * relative.Rotation
		descendant.Size *= scale
		prepareVisual(descendant)
		local style = styles[descendant.Name]
		if style then
			descendant.Color = style.color
			descendant.Material = style.material
			descendant.Transparency = style.transparency
			descendant.CastShadow = style.material ~= Enum.Material.Neon
			if style.light then
				addLight(descendant, style.light)
			end
		end
		descendant.CFrame = root.CFrame * offset
		descendant.Parent = parent
		addJoint(root, descendant, offset, if style then style.role else "body")
		count += 1
	end
	copy:Destroy()
	return count
end

-- Apparence d'une mutation : teinte et transparence (la taille est réglée par applyScale). Les particules et lumières sont ajoutées par chaque
-- client (Effects/MutationFx) à partir de l'attribut Mutation.
local function applyMutation(def: MonsterConfig.MonsterDef, model: Model, root: BasePart, mutation: string)
	local info = MutationLogic.get(mutation)
	if info == nil then
		return
	end
	model:SetAttribute(Constants.TARGET_ATTRIBUTES.MUTATION, mutation)
	model:SetAttribute(Constants.TARGET_ATTRIBUTES.DISPLAY_NAME, `{def.displayName} {info.displayName}`)
	local color = Color3.fromRGB(info.color[1], info.color[2], info.color[3])
	local index = 0
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part ~= root then
			-- Prismatique : une teinte d'arc-en-ciel par pièce (pas de couleur animée : rien à calculer en jeu)
			local target = if mutation == "Prismatic" then Color3.fromHSV(index * 0.13 % 1, 0.75, 1) else color
			part.Color = part.Color:Lerp(target, info.tint)
			part.Transparency = 1 - (1 - part.Transparency) * (1 - info.transparency)
			index += 1
		end
	end
end

local function applyScale(model: Model, root: BasePart, scale: number)
	if scale == 1 then
		return
	end
	model:ScaleTo(scale) -- agrandit aussi les Motor6D ; les articulations sont des attributs, à suivre à la main
	for _, motor in root:GetChildren() do
		local jointPivot = motor:GetAttribute("Pivot")
		if typeof(jointPivot) == "Vector3" then
			motor:SetAttribute("Pivot", jointPivot * scale)
		end
		local followPivot = motor:GetAttribute("FollowPivot")
		if typeof(followPivot) == "Vector3" then
			motor:SetAttribute("FollowPivot", followPivot * scale)
		end
	end
end

-- Échelle du modèle : mutation, puis réduction éventuelle à `maxHeight` studs de haut (hitbox).
function MonsterBuilder.scaleFor(def: MonsterConfig.MonsterDef, mutation: string?, maxHeight: number?): number
	local scale = MutationLogic.scaleFor(mutation or "", def.hitbox.Y)
	return if maxHeight then math.min(scale, maxHeight / def.hitbox.Y) else scale
end

-- Construit le monstre au point `pivot` (CFrame du Root). Le modèle n'est pas encore parenté.
-- `mutation` ("" ou nil = monstre normal) : l'appelant tient compte de MonsterBuilder.scaleFor pour la hauteur du Root.
-- `maxHeight` : hauteur maximale (socles des bases, trop serrés pour les très grandes espèces).
function MonsterBuilder.build(
	def: MonsterConfig.MonsterDef,
	pivot: CFrame,
	mutation: string?,
	maxHeight: number?
): Model
	local model = Instance.new("Model")
	model.Name = def.displayName
	-- Streaming : le monstre arrive chez le client d'un seul bloc, à son approche. Sinon le Model vide est envoyé dès
	-- la connexion et ses pièces bien plus tard : l'animation cessait de les attendre et le monstre restait figé.
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute(Constants.TARGET_ATTRIBUTES.MONSTER_ID, def.id)
	model:SetAttribute(Constants.TARGET_ATTRIBUTES.DISPLAY_NAME, def.displayName)
	model:SetAttribute(Constants.TARGET_ATTRIBUTES.RARITY, def.rarity)
	model:SetAttribute(Constants.TARGET_ATTRIBUTES.ZONE_ID, def.zone)

	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = def.hitbox
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.CastShadow = false
	root.CFrame = pivot
	root.Parent = model
	model.PrimaryPart = root

	local templates = ServerStorage:FindFirstChild("MonsterModels")
	local template = if templates then templates:FindFirstChild(def.id) else nil
	local styles = (MonsterModelStyle :: any)[def.id]
	local jointCount = MonsterMeshBuilder.build(def, root, model, addJoint, prepareVisual)
	if jointCount == nil and template and styles then
		jointCount = buildFromTemplate(template, styles, root, model)
	end
	if jointCount == nil then
		jointCount = 0
		for _, partDef in def.parts do
			jointCount += buildPart(partDef, root, model)
		end
	end
	root:SetAttribute("JointCount", jointCount)
	applyMutation(def, model, root, mutation or "")
	applyScale(model, root, MonsterBuilder.scaleFor(def, mutation, maxHeight))

	CollectionService:AddTag(model, Constants.TAGS.GRABBABLE)
	CollectionService:AddTag(model, Constants.TAGS.MONSTER)
	return model
end

return table.freeze(MonsterBuilder)
