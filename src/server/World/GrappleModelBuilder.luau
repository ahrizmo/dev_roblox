--!strict
-- GrappleModelBuilder : habille l'outil Grappin avec le modèle 3D du grappin équipé (GrappleModelData).
-- Les MeshParts sont créées une fois par mesh (AssetService:CreateMeshPartAsync, en cache) puis clonées.
-- Les griffes sont reliées à la poignée par des Motor6D (attribut ClawSide) : le client les anime
-- localement (Effects/GrappleToolAnimator), comme les monstres. Un modèle par grappin.
-- Modèle indisponible : false (outil par défaut).

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local GrappleModelData = require(script.Parent.GrappleModelData)

local GrappleModelBuilder = {}

-- Point de prise en main dans le repère du modèle (haut du corps), et taille de la poignée invisible.
local GRIP_POINT = Vector3.new(0, 1.9, 0)
local HANDLE_SIZE = Vector3.new(0.4, 0.4, 0.6)
-- Point de départ de la corde : entre les griffes.
local ROPE_POINT = Vector3.new(0, 0.35, 0)

-- Repère de la poignée exprimé dans le repère du modèle : son -Z (sortie de l'outil) suit le -Y du
-- modèle (les griffes pointent vers l'avant), son haut est l'avant du modèle (-Z).
local HANDLE_IN_MODEL = CFrame.fromMatrix(GRIP_POINT, Vector3.xAxis, Vector3.new(0, 0, -1), Vector3.new(0, 1, 0))
local MODEL_IN_HANDLE = HANDLE_IN_MODEL:Inverse()
GrappleModelBuilder.MODEL_IN_HANDLE = MODEL_IN_HANDLE -- même repère pour les skins (SkinModelBuilder)

local templates: { [string]: MeshPart } = {}
local failed: { [string]: boolean } = {}
local loading: { [string]: boolean } = {} -- demandes en cours : un même mesh n'est chargé qu'une fois
local LOAD_ATTEMPTS = 3 -- une panne passagère ne doit pas priver tout le serveur du modèle
local RETRY_DELAY = 2 -- s

-- Peut attendre (chargement du mesh).
function GrappleModelBuilder.getTemplate(meshId: string): MeshPart?
	while loading[meshId] do
		task.wait()
	end
	local cached = templates[meshId]
	if cached then
		return cached
	end
	if failed[meshId] then
		return nil
	end
	loading[meshId] = true
	local ok, result = false, nil :: any
	for attempt = 1, LOAD_ATTEMPTS do
		ok, result = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri(meshId), {
				CollisionFidelity = Enum.CollisionFidelity.Box,
				RenderFidelity = Enum.RenderFidelity.Automatic,
			})
		end)
		if ok and result then
			break
		elseif attempt < LOAD_ATTEMPTS then
			task.wait(RETRY_DELAY)
		end
	end
	loading[meshId] = nil
	if not ok or result == nil then
		failed[meshId] = true
		warn("[GrappleModelBuilder] Mesh introuvable :", meshId, result)
		return nil
	end
	templates[meshId] = result
	return result
end

local function dress(part: MeshPart, data: GrappleModelData.PartData)
	part.Name = data.name
	part.Size = data.size
	part.Color = data.color
	part.Material = data.material
end

function GrappleModelBuilder.hasModel(grappleId: string): boolean
	return GrappleModelData[grappleId] ~= nil
end

-- Garde-fou au démarrage : chaque grappin a son propre modèle.
function GrappleModelBuilder.validate()
	for _, grappleId in GrappleConfig.GRAPPLE_ORDER do
		if GrappleModelData[grappleId] == nil then
			warn(`[GrappleModelBuilder] {grappleId} : aucun modèle 3D`)
		end
	end
end

-- Charge à l'avance les meshes de tous les grappins (appel qui attend : à lancer dans un task.spawn).
-- Un fil par modèle ; rend la main quand tous sont chargés.
function GrappleModelBuilder.preload()
	local remaining = 0
	for _, parts in GrappleModelData do
		remaining += 1
		task.spawn(function()
			for _, data in parts do
				GrappleModelBuilder.getTemplate(data.meshId)
			end
			remaining -= 1
		end)
	end
	while remaining > 0 do
		task.wait()
	end
end

-- Publie un modèle immobile de chaque grappin dans ReplicatedStorage : aperçus 3D des fenêtres (UI/ModelPreview).
-- À appeler après preload. Un grappin dont un mesh manque n'est pas publié (le client montre une icône).
function GrappleModelBuilder.publishPreviews(): Folder
	local folder = Instance.new("Folder")
	folder.Name = Constants.GRAPPLE_PREVIEWS
	for _, grappleId in GrappleConfig.GRAPPLE_ORDER do
		local parts = GrappleModelData[grappleId]
		local model = Instance.new("Model")
		model.Name = grappleId
		local complete = parts ~= nil
		for _, data in parts or {} do
			local template = GrappleModelBuilder.getTemplate(data.meshId)
			if template == nil then
				complete = false
				break
			end
			local part = template:Clone()
			dress(part, data)
			part.Anchored = true
			part.CFrame = CFrame.new(data.position)
			part.Parent = model
		end
		if complete then
			model.Parent = folder
		else
			model:Destroy()
		end
	end
	folder.Parent = ReplicatedStorage
	return folder
end

-- Poignée invisible, commune aux grappins et aux skins.
function GrappleModelBuilder.createHandle(tool: Tool): Part
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = HANDLE_SIZE
	handle.Transparency = 1
	handle.CanCollide = false
	handle.CanQuery = false
	handle.CanTouch = false
	handle.Massless = true
	handle.Parent = tool
	return handle
end

-- Remplit `tool` (vide) : poignée invisible + pièces du modèle. Faux si le modèle n'est pas disponible.
function GrappleModelBuilder.build(tool: Tool, grappleId: string): boolean
	local parts = GrappleModelData[grappleId]
	if parts == nil then
		return false
	end
	-- Tous les meshes d'abord : jamais un outil à moitié construit
	local meshes: { MeshPart } = {}
	for i, data in parts do
		local template = GrappleModelBuilder.getTemplate(data.meshId)
		if template == nil then
			return false
		end
		meshes[i] = template
	end

	local handle = GrappleModelBuilder.createHandle(tool)

	for i, data in parts do
		local part = meshes[i]:Clone()
		dress(part, data)
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.Anchored = false
		part.CastShadow = not data.glow
		part.CFrame = handle.CFrame * MODEL_IN_HANDLE * CFrame.new(data.position)
		if data.glow then
			part:SetAttribute("GrappleGlow", true)
		end
		part.Parent = tool

		if data.clawSide ~= 0 then
			local motor = Instance.new("Motor6D")
			motor.Name = "Claw_" .. data.name
			motor.Part0 = handle
			motor.Part1 = part
			-- L'axe Z du joint est tourné vers la direction de la griffe : le client n'a qu'un angle à appliquer
			local yaw = CFrame.Angles(0, math.rad(data.clawYaw), 0)
			motor.C0 = MODEL_IN_HANDLE * CFrame.new(data.hinge) * yaw
			motor.C1 = CFrame.new(data.hinge - data.position) * yaw
			motor:SetAttribute("ClawSide", data.clawSide)
			motor.Parent = handle
		else
			local weld = Instance.new("Weld")
			weld.Part0 = handle
			weld.Part1 = part
			weld.C0 = MODEL_IN_HANDLE * CFrame.new(data.position)
			weld.Parent = handle
		end
	end

	local attachment = Instance.new("Attachment")
	attachment.Name = "RopeAttachment"
	attachment.CFrame = MODEL_IN_HANDLE * CFrame.new(ROPE_POINT)
	attachment.Parent = handle

	tool:SetAttribute("GrappleModel", grappleId)
	return true
end

return GrappleModelBuilder
