--!strict
-- GrappleModelBuilder : habille l'outil Grappin avec le modèle 3D du grappin équipé (GrappleModelData).
-- Les MeshParts sont créées une fois par mesh (AssetService:CreateMeshPartAsync, en cache) puis clonées.
-- Les griffes sont reliées à la poignée par des Motor6D (attribut ClawSide) : le client les anime
-- localement (Effects/GrappleToolAnimator), comme les monstres. Grappin sans modèle : false (outil par défaut).

local AssetService = game:GetService("AssetService")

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

function GrappleModelBuilder.hasModel(grappleId: string): boolean
	return GrappleModelData[grappleId] ~= nil
end

-- Charge à l'avance les meshes de tous les grappins (appel qui attend : à lancer dans un task.spawn).
function GrappleModelBuilder.preload()
	for _, parts in GrappleModelData do
		for _, data in parts do
			getTemplate(data.meshId)
		end
	end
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
		part.Name = data.name
		part.Size = data.size
		part.Color = data.color
		part.Material = data.material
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
