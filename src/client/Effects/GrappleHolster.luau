--!strict
-- GrappleHolster : montre le grappin équipé dans le dos de chaque joueur tant qu'il n'est pas en main.
-- Purement visuel et local : copie du modèle publié par le serveur (GrappleModelBuilder.publishPreviews), soudée au
-- torse. Aucun remote : le grappin vient de l'attribut EquippedGrapple, l'outil en main se voit dans le personnage.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Constants = require(ReplicatedStorage.Shared.Constants)
local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)

local SkinConfig = require(ReplicatedStorage.Shared.Config.SkinConfig)
local SkinRig = require(ReplicatedStorage.Shared.Modules.SkinRig)

local GrappleHolster = {}

local MODEL_NAME = "BackGrapple" -- jamais TOOL_NAME : l'outil en main est cherché par son nom
local MODEL_CENTER = Vector3.new(0, 1.25, 0) -- milieu des modèles (griffes à Y = 0, poignée vers 2,5)
local TILT = math.rad(145) -- en travers du dos, griffes vers le haut derrière l'épaule droite
local SINK = 0.7 -- part de l'épaisseur du modèle laissée dans le dos (sinon le manche flotte)
local REFERENCE_TORSO_HEIGHT = 1.6 -- torse R15 standard
local MIN_SCALE = 0.7
local MAX_LENGTH = 4.6 -- un skin plus long (canne à pêche) est réduit dans le dos
local MAX_SCALE = 1.15

type Entry = {
	model: Model,
	character: Model,
	torso: BasePart,
	torsoSize: Vector3,
	modelId: string, -- modèle publié : grappin équipé, ou skin porté
}

local entries: { [Player]: Entry } = {}
local previews: Instance? = nil

local function remove(owner: Player)
	local entry = entries[owner]
	if entry then
		entry.model:Destroy()
		entries[owner] = nil
	end
end

local function getTorso(character: Model): BasePart?
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso") -- R15, R6
	return if torso and torso:IsA("BasePart") then torso else nil
end

local function attach(template: Model, character: Model, torso: BasePart): Model
	local model = template:Clone()
	model.Name = MODEL_NAME
	local scale = math.clamp(torso.Size.Y / REFERENCE_TORSO_HEIGHT, MIN_SCALE, MAX_SCALE)
	local center = MODEL_CENTER
	if template:GetAttribute(SkinRig.PART_COUNT) then
		local box, size = model:GetBoundingBox()
		center = Vector3.new(0, box.Position.Y, 0)
		scale *= math.min(1, MAX_LENGTH / size.Y)
	end

	-- Bord du modèle côté dos : l'avant du modèle (-Z) est contre le torse
	local front = 0
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			front = math.max(front, part.Size.Z / 2 - part.Position.Z)
		end
	end
	local depth = torso.Size.Z / 2 + front * scale * (1 - SINK)
	local offset = CFrame.new(0, 0, depth) * CFrame.Angles(0, 0, TILT)

	for _, part in model:GetChildren() do
		if not part:IsA("BasePart") then
			continue
		end
		local rotation = part.CFrame.Rotation
		local position = (part.Position - center) * scale
		part.Size *= scale
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CastShadow = part.Material ~= Enum.Material.Neon
		local weld = Instance.new("Weld")
		weld.Part0 = torso
		weld.Part1 = part
		weld.C0 = offset * CFrame.new(position) * rotation
		weld.Parent = part
		part.CFrame = torso.CFrame * weld.C0
		part.Anchored = false
	end
	-- Dans le personnage : Roblox le masque aussi en vue à la première personne
	model.Parent = character
	return model
end

local function updatePlayer(owner: Player, folder: Instance)
	local character = owner.Character
	local torso = character and getTorso(character)
	local grappleId = owner:GetAttribute(Constants.ATTRIBUTES.EQUIPPED_GRAPPLE)
	local skinId = owner:GetAttribute(Constants.ATTRIBUTES.EQUIPPED_SKIN)
	if
		character == nil
		or torso == nil
		or typeof(grappleId) ~= "string"
		or not character:IsDescendantOf(Workspace)
		or character:FindFirstChild(GrappleConfig.TOOL_NAME) ~= nil -- déjà en main
	then
		remove(owner)
		return
	end

	local modelId = grappleId
	if typeof(skinId) == "string" and folder:FindFirstChild(SkinConfig.PREVIEW_PREFIX .. skinId) then
		modelId = SkinConfig.PREVIEW_PREFIX .. skinId
	end
	local entry = entries[owner]
	if
		entry
		and entry.character == character
		and entry.torso == torso
		and entry.torsoSize == torso.Size
		and entry.modelId == modelId
		and entry.model.Parent == character
	then
		return
	end
	remove(owner)
	local template = folder:FindFirstChild(modelId)
	if template and template:IsA("Model") then
		entries[owner] = {
			model = attach(template, character, torso),
			character = character,
			torso = torso,
			torsoSize = torso.Size,
			modelId = modelId,
		}
	end
end

function GrappleHolster.start()
	Players.PlayerRemoving:Connect(remove)
	task.spawn(function()
		-- Publié par le serveur une fois tous les meshes chargés
		local folder = ReplicatedStorage:WaitForChild(Constants.GRAPPLE_PREVIEWS, 120)
		if folder == nil then
			warn("[GrappleHolster] Modèles des grappins absents : rien dans le dos des joueurs")
			return
		end
		task.wait(1) -- laisse arriver le contenu du dossier
		previews = folder
	end)
	RunService.Heartbeat:Connect(function()
		local folder = previews
		if folder then
			for _, owner in Players:GetPlayers() do
				updatePlayer(owner, folder)
			end
		end
	end)
end

return GrappleHolster
