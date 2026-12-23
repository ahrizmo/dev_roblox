--!strict
-- EnemyModelBuilder : assemble les ennemis en modèle voxel (EnemyModelConfig) du champ de bataille.
-- Root invisible et ancré (déplacé par EnemyRuntime) -> Motor6D « BodyJoint » -> corps -> autres pièces soudées.
-- Membres articulés (gobelins) : la première pièce de chaque membre est reliée au corps par un Motor6D « Joint_<membre> »,
-- les suivantes lui sont soudées. Le client anime ces joints (EnemyVisualsController). Un gabarit par modèle et par taille est
-- gardé en mémoire puis cloné : une apparition ne reconstruit rien.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local EnemyModelConfig = require(ReplicatedStorage.Shared.Config.EnemyModelConfig)

local EnemyModelBuilder = {}

local templates: { [string]: Model } = {}

local function newPart(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Massless = true
	return part
end

local function createTemplate(def: EnemyModelConfig.EnemyModel, size: number): Model
	local model = Instance.new("Model")
	local root = newPart("Root", Vector3.one * size)
	root.Anchored = true
	root.Transparency = 1
	root.CFrame = CFrame.identity
	root.Parent = model
	model.PrimaryPart = root

	local body: Part? = nil
	local bodyOffset = CFrame.identity
	local leads: { [string]: Part } = {} -- première pièce de chaque membre
	for index, data in def.parts do
		local part = newPart(
			if index == 1 then "Body" else `Voxel{index}`,
			Vector3.new(data.size[1], data.size[2], data.size[3]) * size
		)
		part.Color = Color3.fromHex(data.color)
		part.Material = if data.neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Transparency = data.alpha or 0
		-- Sol du modèle à Y = 0 ; le centre du Root est à size / 2 au-dessus
		local offset = CFrame.new(Vector3.new(data.offset[1], data.offset[2] - 0.5, data.offset[3]) * size)
		local rot = data.rot
		if rot then
			offset *= CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
		end
		part.CFrame = offset
		part.Parent = model
		if data.shield then
			part:SetAttribute(Constants.SHIELD_PART, true)
		end
		local limb = data.limb
		local pivot = if limb and def.pivots then def.pivots[limb] else nil
		if body and limb and pivot and leads[limb] == nil then
			leads[limb] = part
			local at = CFrame.new(Vector3.new(pivot[1], pivot[2] - 0.5, pivot[3]) * size)
			local joint = Instance.new("Motor6D")
			joint.Name = `Joint_{limb}`
			joint.Part0 = body
			joint.Part1 = part
			joint.C0 = bodyOffset:Inverse() * at
			joint.C1 = offset:Inverse() * at
			joint.Parent = root
		elseif body then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = if limb and leads[limb] then leads[limb] else body
			weld.Part1 = part
			weld.Parent = part
		else
			body = part
			bodyOffset = offset
			local joint = Instance.new("Motor6D")
			joint.Name = "BodyJoint"
			joint.Part0 = root
			joint.Part1 = part
			-- Pivot au sol, sous l'ennemi : il se penche et rebondit autour de ses pieds
			joint.C0 = CFrame.new(0, -size / 2, 0)
			joint.C1 = offset:Inverse() * CFrame.new(0, -size / 2, 0)
			joint.Parent = root
		end
	end
	return model
end

-- Ajoute l'ennemi dans `model`, placé en `cframe` (centre du Root). Renvoie (Root, corps visible).
function EnemyModelBuilder.build(model: Model, modelId: string, size: number, cframe: CFrame): (BasePart, BasePart)
	local key = `{modelId}_{size}`
	local template = templates[key]
	if template == nil then
		local def = EnemyModelConfig.get(modelId)
		assert(def, `modèle d'ennemi inconnu : {modelId}`)
		template = createTemplate(def, size)
		templates[key] = template
	end
	local clone = template:Clone()
	clone:PivotTo(cframe)
	local root = clone:FindFirstChild("Root") :: BasePart
	local body = clone:FindFirstChild("Body") :: BasePart
	for _, child in clone:GetChildren() do
		child.Parent = model
	end
	clone:Destroy()
	return root, body
end

return table.freeze(EnemyModelBuilder)
