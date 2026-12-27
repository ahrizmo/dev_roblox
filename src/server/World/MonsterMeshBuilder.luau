--!strict
-- MonsterMeshBuilder : construit un monstre en maillages texturés (MonsterMeshData) au lieu de ses blocs voxel.
-- Un MeshPart par articulation (texture pixel cuite dans un atlas) + un MeshPart Neon par articulation pour les
-- blocs lumineux. Les MeshParts sont créées une fois par mesh (AssetService:CreateMeshPartAsync, en cache, préchargées
-- au démarrage) puis clonées : build() ne bloque jamais. Tant qu'un monstre n'est pas entièrement chargé (ou si un
-- mesh est introuvable), build() renvoie nil et MonsterBuilder construit les blocs (repli).
-- Les rôles d'animation viennent de MonsterDef.rig (mêmes noms de groupes Blender que le modèle voxel).

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local ModelPublisher = require(script.Parent.ModelPublisher)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local MonsterMeshData = require(script.Parent.MonsterMeshData)

local MonsterMeshBuilder = {}

local templates: { [string]: MeshPart } = {}
local ready: { [string]: boolean } = {}
local pending = 0 -- monstres dont le chargement n'est pas fini

local function loadTemplate(meshId: string): MeshPart?
	local cached = templates[meshId]
	if cached then
		return cached
	end
	local ok, result = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri(meshId), {
			CollisionFidelity = Enum.CollisionFidelity.Box,
			RenderFidelity = Enum.RenderFidelity.Automatic,
		})
	end)
	if not ok or result == nil then
		warn("[MonsterMeshBuilder] Mesh introuvable :", meshId, result)
		return nil
	end
	templates[meshId] = result
	return result
end

-- MeshPart habillée (texture ou Neon), à partir d'un mesh déjà chargé.
local function newPart(data: MonsterMeshData.MeshPartData): MeshPart
	local part = (templates[data.meshId] :: MeshPart):Clone()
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
	return part
end

-- Modèle pour les aperçus 3D des fenêtres (UI/ModelPreview) et le stand du hub. Un monstre qui a une attente propre porte
-- en plus ses articulations : le client l'anime (Effects/IdlePoser).
local function publishPreview(monsterId: string, folder: Folder)
	local model = Instance.new("Model")
	model.Name = monsterId
	local def = MonsterConfig.get(monsterId)
	local pivotFrom = if def and def.rig then def.rig.pivotFrom or {} else {}
	local pivots: { [string]: Vector3 } = {}
	for _, data in MonsterMeshData[monsterId] do
		pivots[data.group] = data.pivot
	end
	for _, data in MonsterMeshData[monsterId] do
		local part = newPart(data)
		part.Anchored = true
		part.CFrame = CFrame.new(data.position)
		if def and def.anim.idle then
			part:SetAttribute(Constants.PREVIEW_PIVOT, pivots[pivotFrom[data.group] or data.group])
		end
		part.Parent = model
	end
	model.Parent = folder
end

-- Charge tous les meshes, un monstre par fil (à lancer dans un task.spawn au démarrage : quelques secondes).
function MonsterMeshBuilder.preload()
	local previews = Instance.new("Folder")
	previews.Name = Constants.MONSTER_PREVIEWS
	previews.Parent = ReplicatedStorage
	for monsterId, meshes in MonsterMeshData do
		pending += 1
		ModelPublisher.run(function()
			local complete = true
			for _, data in meshes do
				if loadTemplate(data.meshId) == nil then
					complete = false
				end
			end
			ready[monsterId] = complete
			if complete then
				publishPreview(monsterId, previews)
			end
			pending -= 1
			print(`[MonsterMeshBuilder] {monsterId} : {if complete then "maillages prêts" else "repli sur les blocs"}`)
		end)
	end
end

-- Attend la fin du préchargement, `timeout` secondes au plus (ensuite : repli sur les blocs).
function MonsterMeshBuilder.waitUntilLoaded(timeout: number)
	local deadline = os.clock() + timeout
	while pending > 0 and os.clock() < deadline do
		task.wait(0.2)
	end
end

-- Construit les MeshParts sous `parent`, reliées au Root. Renvoie le nombre de joints, ou nil (pas prêt : repli).
function MonsterMeshBuilder.build(
	def: MonsterConfig.MonsterDef,
	root: BasePart,
	parent: Instance,
	addJoint: (BasePart, BasePart, CFrame, string, Vector3?, number?) -> Motor6D,
	prepareVisual: (BasePart) -> ()
): number?
	local meshes = MonsterMeshData[def.id]
	local rig = def.rig
	if meshes == nil or rig == nil or not ready[def.id] then
		return nil
	end
	local shift = Vector3.new(0, def.rootHeight, 0)
	local groupPivots: { [string]: Vector3 } = {}
	for _, data in meshes do
		groupPivots[data.group] = data.pivot
	end
	local pivotFrom = rig.pivotFrom or {}
	local chain = rig.chain or {}
	local axes = rig.axes or {}
	local follow = rig.follow or {}

	for _, data in meshes do
		local part = newPart(data)
		prepareVisual(part)
		local offset = CFrame.new(data.position - shift)
		part.CFrame = root.CFrame * offset
		for _, lightPosition in data.lights do
			local attachment = Instance.new("Attachment")
			attachment.Position = lightPosition - data.position
			attachment.Parent = part
			local light = Instance.new("PointLight")
			light.Color = data.color
			light.Range = math.clamp(def.hitbox.Y * 1.5, 7, 14)
			light.Brightness = 1.5
			light.Parent = attachment
		end
		part.Parent = parent
		local from = pivotFrom[data.group]
		local pivot = (if from then groupPivots[from] or data.pivot else data.pivot) - shift
		local motor = addJoint(root, part, offset, rig.roles[data.group] or "body", pivot, chain[data.group])
		-- Roue et groupe porté par un autre : lus par MonsterVisualsController (voir VoxelRig)
		local axis = axes[data.group]
		if axis then
			motor:SetAttribute("Axis", axis)
		end
		local carrier = follow[data.group]
		local carrierPivot = carrier and groupPivots[carrier]
		if carrier and carrierPivot then
			motor:SetAttribute("FollowRole", rig.roles[carrier])
			motor:SetAttribute("FollowGroup", carrier)
			motor:SetAttribute("FollowPivot", carrierPivot - shift)
		end
	end
	return #meshes
end

return table.freeze(MonsterMeshBuilder)
