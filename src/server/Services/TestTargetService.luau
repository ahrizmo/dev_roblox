--!strict
-- TestTargetService : mannequins de test pour le grappin (étapes 2 et 3), en attendant les monstres (étape 4).
-- Désactivable via ENABLED. Chaque mannequin est un Model tagué "Grabbable" avec un PrimaryPart.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Constants = require(ReplicatedStorage.Shared.Constants)

local ENABLED = true

type DummyDef = {
	name: string,
	position: Vector3,
	color: Color3,
	moveOffset: Vector3?, -- si défini : va-et-vient entre position et position + moveOffset
}

-- Le joueur apparaît vers (0, 0, 0) : portée du grappin de départ = 60 studs.
local DUMMIES: { DummyDef } = {
	{ name = "Cible proche", position = Vector3.new(0, 3, -30), color = Color3.fromRGB(110, 220, 120) },
	{
		name = "Cible mobile",
		position = Vector3.new(-25, 3, -45),
		color = Color3.fromRGB(240, 190, 70),
		moveOffset = Vector3.new(50, 0, 0),
	},
	{ name = "Cible hors portée", position = Vector3.new(0, 3, -95), color = Color3.fromRGB(230, 90, 90) },
}

local TestTargetService = {}

local function createDummy(def: DummyDef, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = def.name

	local body = Instance.new("Part")
	body.Name = "Body"
	body.Shape = Enum.PartType.Ball
	body.Size = Vector3.new(4, 4, 4)
	body.Color = def.color
	body.Material = Enum.Material.SmoothPlastic
	body.Anchored = true
	body.CFrame = CFrame.new(def.position)
	body.Parent = model

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(160, 30)
	billboard.StudsOffset = Vector3.new(0, 3.5, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = body

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = def.name
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.4
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Parent = billboard

	model.PrimaryPart = body
	model.Parent = parent
	CollectionService:AddTag(model, Constants.TAGS.GRABBABLE)

	local offset = def.moveOffset
	if offset then
		local tween = TweenService:Create(
			body,
			TweenInfo.new(4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ CFrame = CFrame.new(def.position + offset) }
		)
		tween:Play()
	end

	return model
end

function TestTargetService.init() end

function TestTargetService.start()
	if not ENABLED then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "TestTargets"
	folder.Parent = Workspace
	for _, def in DUMMIES do
		createDummy(def, folder)
	end
	print(`[TestTargetService] {#DUMMIES} mannequin(s) de test créé(s)`)
end

return TestTargetService
