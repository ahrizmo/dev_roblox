--!strict
-- MonsterBuilder : construit le Model d'un monstre à partir de sa définition (MonsterConfig).
-- Structure : Root (invisible, ancré, PrimaryPart, hitbox) + parts visuelles reliées par des Motor6D
-- (un Motor6D par part, nommé comme elle, attribut « Role » pour l'animation côté client).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)

local SHAPES: { [MonsterConfig.PartShape]: Enum.PartType } = {
	Block = Enum.PartType.Block,
	Ball = Enum.PartType.Ball,
	Cylinder = Enum.PartType.Cylinder,
	Wedge = Enum.PartType.Wedge,
}

local MonsterBuilder = {}

local function buildPart(def: MonsterConfig.PartDef, root: BasePart, parent: Instance)
	local p = Instance.new("Part")
	p.Name = def.name
	p.Shape = SHAPES[def.shape]
	p.Size = def.size
	p.Color = def.color
	p.Material = def.material
	p.Transparency = def.transparency
	p.Anchored = false
	p.CanCollide = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = def.material ~= Enum.Material.Neon
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = root.CFrame * def.offset
	p.Parent = parent

	local light = def.light
	if light then
		local pointLight = Instance.new("PointLight")
		pointLight.Color = light
		pointLight.Range = 10
		pointLight.Brightness = 1.5
		pointLight.Parent = p
	end

	local motor = Instance.new("Motor6D")
	motor.Name = def.name
	motor.Part0 = root
	motor.Part1 = p
	motor.C0 = def.offset
	motor:SetAttribute("Role", def.role)
	motor.Parent = root
end

-- Construit le monstre au point `pivot` (CFrame du Root). Le modèle n'est pas encore parenté.
function MonsterBuilder.build(def: MonsterConfig.MonsterDef, pivot: CFrame): Model
	local model = Instance.new("Model")
	model.Name = def.displayName
	model:SetAttribute(Constants.TARGET_ATTRIBUTES.MONSTER_ID, def.id)
	model:SetAttribute(Constants.TARGET_ATTRIBUTES.DISPLAY_NAME, def.displayName)
	model:SetAttribute(Constants.TARGET_ATTRIBUTES.RARITY, def.rarity)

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

	for _, partDef in def.parts do
		buildPart(partDef, root, model)
	end

	CollectionService:AddTag(model, Constants.TAGS.GRABBABLE)
	CollectionService:AddTag(model, Constants.TAGS.MONSTER)
	return model
end

return table.freeze(MonsterBuilder)
