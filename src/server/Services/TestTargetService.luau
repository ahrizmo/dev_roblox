--!strict
-- TestTargetService : mannequins de test pour le grappin et la capture, en attendant les monstres (étape 4).
-- Désactivable via ENABLED. Chaque mannequin est un Model tagué "Grabbable" avec un PrimaryPart,
-- un nom et une rareté (attributs), s'immobilise quand il est accroché et réapparaît après capture.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local CaptureConfig = require(ReplicatedStorage.Shared.Config.CaptureConfig)
local CaptureService = require(script.Parent.CaptureService)
local Constants = require(ReplicatedStorage.Shared.Constants)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)

local ENABLED = false -- remplacé par les vrais monstres (MonsterService) ; repasser à true pour tester

type DummyDef = {
	name: string,
	rarity: RarityConfig.RarityId,
	position: Vector3,
	moveOffset: Vector3?, -- si défini : va-et-vient entre position et position + moveOffset
}

-- Le joueur apparaît vers (0, 0, 0) : portée du grappin de départ = 60 studs.
local DUMMIES: { DummyDef } = {
	{ name = "Mannequin commun", rarity = "Common", position = Vector3.new(0, 3, -30) },
	{
		name = "Mannequin rare (mobile)",
		rarity = "Rare",
		position = Vector3.new(-25, 3, -45),
		moveOffset = Vector3.new(50, 0, 0),
	},
	{ name = "Mannequin légendaire", rarity = "Legendary", position = Vector3.new(28, 3, -30) },
	{ name = "Mannequin secret", rarity = "Secret", position = Vector3.new(-28, 3, -30) },
	{ name = "Mannequin hors de portée", rarity = "Common", position = Vector3.new(0, 3, -95) },
}

local TestTargetService = {}

local folder: Folder? = nil
local tweens: { [Model]: Tween } = {}

local function createDummy(def: DummyDef, parent: Instance): Model
	local rarity = RarityConfig.get(def.rarity)

	local model = Instance.new("Model")
	model.Name = def.name
	model:SetAttribute(Constants.TARGET_ATTRIBUTES.DISPLAY_NAME, def.name)
	model:SetAttribute(Constants.TARGET_ATTRIBUTES.RARITY, rarity.id)

	local body = Instance.new("Part")
	body.Name = "Body"
	body.Shape = Enum.PartType.Ball
	body.Size = Vector3.new(4, 4, 4)
	body.Color = rarity.color
	body.Material = Enum.Material.SmoothPlastic
	body.Anchored = true
	body.CFrame = CFrame.new(def.position)
	body.Parent = model

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(180, 34)
	billboard.StudsOffset = Vector3.new(0, 3.5, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 120
	billboard.Parent = body

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.RichText = true
	label.Text = `{def.name}\n<font color="#{rarity.color:ToHex()}">{rarity.displayName}</font>`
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
		tweens[model] = tween
	end

	-- Accroché : s'immobilise (comme le feront les monstres) ; relâché : repart.
	model:GetAttributeChangedSignal(Constants.TARGET_ATTRIBUTES.IS_HOOKED):Connect(function()
		local moving = tweens[model]
		if moving == nil then
			return
		end
		if model:GetAttribute(Constants.TARGET_ATTRIBUTES.IS_HOOKED) == true then
			moving:Pause()
		else
			moving:Play()
		end
	end)

	return model
end

-- Après une capture : disparaît une fois l'animation d'attraction finie, puis réapparaît.
local function onCaptured(_player: Player, target: Model)
	local parent = folder
	if parent == nil or target.Parent ~= parent then
		return
	end
	task.wait(CaptureConfig.REEL_IN_DURATION)
	target.Parent = ServerStorage -- retiré du monde pour tous les clients
	task.wait(CaptureConfig.TEST_TARGET_RESPAWN_TIME)
	if parent.Parent then
		target:SetAttribute(Constants.TARGET_ATTRIBUTES.IS_HOOKED, nil)
		target.Parent = parent
		local moving = tweens[target]
		if moving then
			moving:Play()
		end
	end
end

function TestTargetService.init() end

function TestTargetService.start()
	if not ENABLED then
		return
	end
	local newFolder = Instance.new("Folder")
	newFolder.Name = "TestTargets"
	newFolder.Parent = Workspace
	folder = newFolder
	for _, def in DUMMIES do
		createDummy(def, newFolder)
	end
	CaptureService.Captured:Connect(onCaptured)
	print(`[TestTargetService] {#DUMMIES} mannequin(s) de test créé(s)`)
end

return TestTargetService
