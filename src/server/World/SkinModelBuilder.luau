--!strict
-- SkinModelBuilder : habille l'outil Grappin avec un skin (maillages texturés de SkinMeshData), à la place du modèle du
-- grappin équipé. Chaque pièce a son Motor6D depuis la poignée : le client y écrit directement le déplacement de sa partie
-- (Modules/SkinRig), dans le repère de la poignée. Maillage indisponible : faux, l'outil garde le modèle du grappin.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GrappleModelBuilder = require(script.Parent.GrappleModelBuilder)
local ModelPublisher = require(script.Parent.ModelPublisher)
local SkinConfig = require(ReplicatedStorage.Shared.Config.SkinConfig)
local SkinMeshData = require(script.Parent.SkinMeshData)
local SkinMotion = require(ReplicatedStorage.Shared.Modules.SkinMotion)
local SkinRig = require(ReplicatedStorage.Shared.Modules.SkinRig)

local SkinModelBuilder = {}

local MODEL_IN_HANDLE = GrappleModelBuilder.MODEL_IN_HANDLE

-- Une copie prête de chaque pièce, dans l'ordre des données. nil si un maillage manque.
local function createParts(skinId: string): { MeshPart }?
	local parts: { MeshPart } = {}
	for i, data in SkinMeshData[skinId] or {} do
		local template = GrappleModelBuilder.getTemplate(data.meshId)
		if template == nil then
			return nil
		end
		local part = template:Clone()
		part.Name = data.name
		part.Size = data.size
		if data.glow then
			part.Material = Enum.Material.Neon
			part.Color = data.color
			part.CastShadow = false
		else
			part.TextureID = data.textureId or ""
			part.Material = Enum.Material.SmoothPlastic
			part.Color = Color3.new(1, 1, 1)
		end
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part:SetAttribute(SkinRig.GROUP, data.group)
		part:SetAttribute(SkinRig.PIVOT, MODEL_IN_HANDLE * data.pivot)
		parts[i] = part
	end
	return if #parts > 0 then parts else nil
end

local function getPivots(skinId: string): SkinRig.Pivots
	local pivots: SkinRig.Pivots = {}
	for _, data in SkinMeshData[skinId] or {} do
		pivots[data.group] = MODEL_IN_HANDLE * data.pivot
	end
	return pivots
end

-- Remplit `tool` (vide). Peut attendre (chargement des maillages).
function SkinModelBuilder.build(tool: Tool, skinId: string): boolean
	local parts = createParts(skinId)
	if parts == nil then
		return false
	end
	local pivots = getPivots(skinId)
	local handle = GrappleModelBuilder.createHandle(tool)
	for i, part in parts do
		local place = MODEL_IN_HANDLE * CFrame.new(SkinMeshData[skinId][i].position)
		part.Anchored = false
		part.CFrame = handle.CFrame * place
		part.Parent = tool
		local motor = Instance.new("Motor6D")
		motor.Name = part.Name
		motor.Part0 = handle
		motor.Part1 = part
		motor.C1 = place:Inverse()
		motor.Parent = handle
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "RopeAttachment"
	attachment.Position = SkinRig.ropePoint(skinId, pivots, SkinRig.transforms(skinId, pivots, SkinMotion.REST))
	attachment.Parent = handle
	tool:SetAttribute(SkinRig.PART_COUNT, #parts)
	tool:SetAttribute(SkinRig.TOOL_SKIN, skinId)
	return true
end

-- Lance le chargement de tous les maillages, un fil par skin, sans attendre.
function SkinModelBuilder.preload()
	for _, skinId in SkinConfig.ORDER do
		task.spawn(function()
			for _, data in SkinMeshData[skinId] or {} do
				GrappleModelBuilder.getTemplate(data.meshId)
			end
		end)
	end
end

-- Ajoute à `folder` un modèle immobile de chaque skin, au repos (parapluie fermé) : Boutique, case du grappin, dos du joueur.
-- Même repère que les grappins. Rend la main tout de suite : un fil par skin.
function SkinModelBuilder.publishPreviews(folder: Folder)
	for _, skinId in SkinConfig.ORDER do
		ModelPublisher.run(function()
			local parts = createParts(skinId)
			if parts == nil then
				warn(`[SkinModelBuilder] {skinId} : modèle 3D indisponible`)
				return
			end
			local pose = SkinRig.transforms(skinId, getPivots(skinId), SkinMotion.REST)
			local model = Instance.new("Model")
			model.Name = SkinConfig.PREVIEW_PREFIX .. skinId
			for i, part in parts do
				local data = SkinMeshData[skinId][i]
				part.Anchored = true
				part.CFrame = MODEL_IN_HANDLE:Inverse() * pose[data.group] * MODEL_IN_HANDLE * CFrame.new(data.position)
				part.Parent = model
			end
			model:SetAttribute(SkinRig.PART_COUNT, #parts)
			model.Parent = folder
		end)
	end
end

return table.freeze(SkinModelBuilder)
