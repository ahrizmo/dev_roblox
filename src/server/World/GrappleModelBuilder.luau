--!strict
-- GrappleModelBuilder : habille l'outil Grappin avec le modèle 3D du grappin équipé (GrappleModelData).
-- Les MeshParts sont créées une fois par mesh (AssetService:CreateMeshPartAsync, en cache) puis clonées.
-- Les griffes sont reliées à la poignée par des Motor6D (attribut ClawSide) : le client les anime
-- localement (Effects/GrappleToolAnimator), comme les monstres. Les grappins sans modèle propre reprennent
-- un modèle recoloré (GrappleModelVariants). Modèle indisponible : false (outil par défaut).

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local GrappleModelData = require(script.Parent.GrappleModelData)
local GrappleModelVariants = require(script.Parent.GrappleModelVariants)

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

local templates: { [string]: MeshPart } = {}
local failed: { [string]: boolean } = {}

local function getTemplate(meshId: string): MeshPart?
	local cached = templates[meshId]
	if cached then
		return cached
	end
	if failed[meshId] then
		return nil
	end
	local ok, result = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri(meshId), {
			CollisionFidelity = Enum.CollisionFidelity.Box,
			RenderFidelity = Enum.RenderFidelity.Automatic,
		})
	end)
	if not ok or result == nil then
		failed[meshId] = true
		warn("[GrappleModelBuilder] Mesh introuvable :", meshId, result)
		return nil
	end
	templates[meshId] = result
	return result
end

-- Pièces du modèle d'un grappin (le sien, ou celui de sa variante) et couleurs à remplacer.
local function resolve(
	grappleId: string
): ({ GrappleModelData.PartData }?, { [string]: GrappleModelVariants.PartOverride })
	local own = GrappleModelData[grappleId]
	if own then
		return own, {}
	end
	local variant = GrappleModelVariants[grappleId]
	if variant then
		return GrappleModelData[variant.base], variant.parts
	end
	return nil, {}
end

-- Nom, taille, couleur et matériau d'une pièce (couleurs de la variante en priorité)
local function dress(part: MeshPart, data: GrappleModelData.PartData, override: GrappleModelVariants.PartOverride?)
	part.Name = data.name
	part.Size = data.size
	part.Color = if override then override.color else data.color
	-- Les pièces lumineuses restent en Neon
	part.Material = if override and override.material and not data.glow then override.material else data.material
end

function GrappleModelBuilder.hasModel(grappleId: string): boolean
	return (resolve(grappleId)) ~= nil
end

-- Garde-fou au démarrage : une variante doit viser un modèle et des pièces qui existent.
function GrappleModelBuilder.validate()
	for grappleId, variant in GrappleModelVariants do
		local parts = GrappleModelData[variant.base]
		if parts == nil then
			warn(`[GrappleModelBuilder] {grappleId} : modèle de base inconnu "{variant.base}"`)
			continue
		end
		local names: { [string]: boolean } = {}
		for _, data in parts do
			names[data.name] = true
		end
		for name in variant.parts do
			if not names[name] then
				warn(`[GrappleModelBuilder] {grappleId} : pièce inconnue "{name}" dans "{variant.base}"`)
			end
		end
	end
end

-- Charge à l'avance les meshes de tous les grappins (appel qui attend : à lancer dans un task.spawn).
function GrappleModelBuilder.preload()
	for _, parts in GrappleModelData do
		for _, data in parts do
			getTemplate(data.meshId)
		end
	end
end

-- Publie un modèle immobile de chaque grappin dans ReplicatedStorage : aperçus 3D des fenêtres (UI/ModelPreview).
-- À appeler après preload. Un grappin dont un mesh manque n'est pas publié (le client montre une icône).
function GrappleModelBuilder.publishPreviews()
	local folder = Instance.new("Folder")
	folder.Name = Constants.GRAPPLE_PREVIEWS
	for _, grappleId in GrappleConfig.GRAPPLE_ORDER do
		local parts, overrides = resolve(grappleId)
		local model = Instance.new("Model")
		model.Name = grappleId
		local complete = parts ~= nil
		for _, data in parts or {} do
			local template = getTemplate(data.meshId)
			if template == nil then
				complete = false
				break
			end
			local part = template:Clone()
			dress(part, data, overrides[data.name])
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
end

-- Remplit `tool` (vide) : poignée invisible + pièces du modèle. Faux si le modèle n'est pas disponible.
function GrappleModelBuilder.build(tool: Tool, grappleId: string): boolean
	local parts, overrides = resolve(grappleId)
	if parts == nil then
		return false
	end
	-- Tous les meshes d'abord : jamais un outil à moitié construit
	local meshes: { MeshPart } = {}
	for i, data in parts do
		local template = getTemplate(data.meshId)
		if template == nil then
			return false
		end
		meshes[i] = template
	end

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = HANDLE_SIZE
	handle.Transparency = 1
	handle.CanCollide = false
	handle.CanQuery = false
	handle.CanTouch = false
	handle.Massless = true
	handle.Parent = tool

	for i, data in parts do
		local part = meshes[i]:Clone()
		dress(part, data, overrides[data.name])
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
			motor.C0 = MODEL_IN_HANDLE * CFrame.new(data.hinge)
			motor.C1 = CFrame.new(data.hinge - data.position)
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
