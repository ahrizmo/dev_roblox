--!strict
-- PetModelBuilder : publie dans ReplicatedStorage.PetModels un modèle par familier (maillages de PetMeshData).
-- Chaque client en fait des copies locales (Effects/CompanionModel) et les anime (Effects/PetAnimator) : attributs
-- Group et Pivot sur les pièces, BaseHeight et PartCount sur le modèle. Un familier dont un maillage manque n'est pas
-- publié : les clients gardent alors un cube de couleur.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ModelPublisher = require(script.Parent.ModelPublisher)
local PetConfig = require(ReplicatedStorage.Shared.Config.PetConfig)
local PetMeshData = require(script.Parent.PetMeshData)

local PetModelBuilder = {}

local function createPart(data: PetMeshData.MeshPartData): MeshPart?
	local ok, result = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri(data.meshId), {
			CollisionFidelity = Enum.CollisionFidelity.Box,
			RenderFidelity = Enum.RenderFidelity.Automatic,
		})
	end)
	if not ok or result == nil then
		warn("[PetModelBuilder] Mesh introuvable :", data.name, result)
		return nil
	end
	local part = result :: MeshPart
	part.Name = data.name
	part.Size = data.size
	if data.glow then
		part.Material = Enum.Material.Neon
		part.Color = data.color
	else
		part.TextureID = data.textureId or ""
		part.Material = Enum.Material.SmoothPlastic
		part.Color = Color3.new(1, 1, 1)
	end
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

local function publish(petId: string, meshes: { PetMeshData.MeshPartData }, folder: Folder)
	local model = Instance.new("Model")
	model.Name = petId
	local bottom, top = math.huge, -math.huge
	for _, data in meshes do
		bottom = math.min(bottom, data.position.Y - data.size.Y / 2)
		top = math.max(top, data.position.Y + data.size.Y / 2)
	end
	-- Pivot du modèle : au centre, à mi-hauteur
	local center = Vector3.new(0, (bottom + top) / 2, 0)
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.one * 0.2
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CFrame = CFrame.new(center)
	root.Parent = model
	model.PrimaryPart = root
	for _, data in meshes do
		local part = createPart(data)
		if part == nil then
			model:Destroy()
			return
		end
		part.CFrame = CFrame.new(data.position)
		part:SetAttribute("Group", data.group)
		part:SetAttribute("Pivot", data.pivot - center)
		part.Parent = model
	end
	model:SetAttribute("BaseHeight", center.Y - bottom)
	model:SetAttribute("PartCount", #meshes + 1)
	model.Parent = folder
	print(`[PetModelBuilder] {petId} : modèle prêt`)
end

-- Rend la main tout de suite : un fil par familier (quelques secondes de chargement).
function PetModelBuilder.publishAll()
	local folder = Instance.new("Folder")
	folder.Name = PetConfig.MODELS_FOLDER
	folder.Parent = ReplicatedStorage
	for petId, meshes in PetMeshData do
		if PetConfig.PETS[petId] then
			ModelPublisher.run(function()
				publish(petId, meshes, folder)
			end)
		else
			warn(`[PetModelBuilder] Familier inconnu : {petId}`)
		end
	end
end

return table.freeze(PetModelBuilder)
