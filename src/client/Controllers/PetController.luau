--!strict
-- PetController : menu « Compagnons » (onglets Familiers et Montures) et familiers visibles derrière les joueurs.
-- Les familiers sont purement visuels et créés par chaque client (aucune réplication de mouvement, aucune collision).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CompanionModel = require(script.Parent.Parent.Effects.CompanionModel)
local Constants = require(ReplicatedStorage.Shared.Constants)
local GachaPanel = require(script.Parent.Parent.UI.GachaPanel)
local MenuController = require(script.Parent.MenuController)
local MountController = require(script.Parent.MountController)
local MountsPanel = require(script.Parent.Parent.UI.MountsPanel)
local PetAnimator = require(script.Parent.Parent.Effects.PetAnimator)
local PetConfig = require(ReplicatedStorage.Shared.Config.PetConfig)
local PetsPanel = require(script.Parent.Parent.UI.PetsPanel)
local QualityManager = require(script.Parent.Parent.Effects.QualityManager)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)
local Theme = require(script.Parent.Parent.UI.Theme)
local Window = require(script.Parent.Parent.UI.Window)

local MENU_ID = "pets"
local RETRY_DELAY = 1 -- secondes entre deux essais tant que le vrai modèle n'est pas arrivé
local GROUND_RANGE = 14 -- hauteur sous le joueur où un familier marcheur cherche le sol

type Follower = {
	petId: string,
	model: Model,
	position: Vector3?,
	animator: PetAnimator.Animator?, -- nil : cube provisoire
	baseHeight: number, -- du pivot du modèle à ses pieds
}

local PetController = {}

local state: PetsPanel.PetState = { owned = {}, equipped = "" }
local followers: { [Player]: Follower } = {}
local folder: Folder
local showMounts = false -- onglet affiché
local nextRetry = 0
local groundParams = RaycastParams.new()
groundParams.RespectCanCollide = true

function PetController.getOwned(): { [string]: boolean }
	return state.owned
end

-- Cube de couleur avec deux yeux, en attendant le vrai modèle (ou s'il n'existe pas encore : Solarion)
local function placeholder(pet: PetConfig.PetDef): { CompanionModel.Block }
	local eyes = Color3.fromRGB(30, 30, 45)
	return {
		{
			size = Vector3.one * 1.3,
			position = Vector3.zero,
			color = Color3.fromRGB(pet.color[1], pet.color[2], pet.color[3]),
		},
		{ size = Vector3.new(0.2, 0.35, 0.1), position = Vector3.new(-0.3, 0.15, -0.68), color = eyes },
		{ size = Vector3.new(0.2, 0.35, 0.1), position = Vector3.new(0.3, 0.15, -0.68), color = eyes },
	}
end

local function removeFollower(player: Player)
	local follower = followers[player]
	if follower then
		followers[player] = nil
		follower.model:Destroy()
	end
end

local function syncFollower(player: Player)
	local value = player:GetAttribute(Constants.ATTRIBUTES.EQUIPPED_PET)
	local pet = if typeof(value) == "string" then PetConfig.PETS[value] else nil
	local current = followers[player]
	if current and pet and current.petId == pet.id then
		return
	end
	removeFollower(player)
	if pet then
		local model = CompanionModel.build(PetConfig.MODELS_FOLDER, pet.id, placeholder(pet))
		local animator = PetAnimator.new(model)
		local base = model:GetAttribute(PetAnimator.BASE_HEIGHT)
		followers[player] = {
			petId = pet.id,
			model = model,
			position = nil,
			animator = animator,
			baseHeight = if typeof(base) == "number" then base else 0.65,
		}
	end
end

-- Le serveur publie les modèles quelques secondes après le démarrage : remplacer alors les cubes provisoires.
local function upgradePlaceholders()
	for player, follower in table.clone(followers) do
		if follower.animator == nil and CompanionModel.isReady(PetConfig.MODELS_FOLDER, follower.petId) then
			removeFollower(player)
			syncFollower(player)
		end
	end
end

-- Hauteur du sol sous un point (marcheurs), ou celle des pieds du joueur s'il n'y a rien dessous.
local function groundY(point: Vector3, character: Model, feetY: number): number
	groundParams.FilterDescendantsInstances = { character }
	local hit = Workspace:Raycast(point, Vector3.new(0, -GROUND_RANGE, 0), groundParams)
	return if hit then hit.Position.Y else feetY
end

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local offset = PetConfig.FOLLOW_OFFSET
	local alpha = 1 - math.exp(-PetConfig.FOLLOW_SPEED * dt)
	local now = os.clock()
	if now >= nextRetry then
		nextRetry = now + RETRY_DELAY
		upgradePlaceholders()
	end
	local flyingBob = math.sin(now * PetConfig.BOB_SPEED) * PetConfig.BOB_HEIGHT
	local animationDistance = QualityManager.getAnimationDistance()
	for player, follower in followers do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if
			character == nil
			or root == nil
			or not root:IsA("BasePart")
			or (root.Position - camera.CFrame.Position).Magnitude > PetConfig.VIEW_DISTANCE
		then
			follower.model.Parent = nil
			follower.position = nil
			continue
		end
		local goal = root.CFrame:PointToWorldSpace(Vector3.new(offset[1], offset[2], offset[3]))
		local walks = PetConfig.PETS[follower.petId].motion == "Walk"
		if walks then
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			local hip = if humanoid and humanoid.RigType == Enum.HumanoidRigType.R15 then humanoid.HipHeight else 2
			local feetY = root.Position.Y - root.Size.Y / 2 - hip
			goal = Vector3.new(goal.X, groundY(goal, character, feetY) + follower.baseHeight, goal.Z)
		end
		local previous = follower.position
		local position = if previous and (goal - previous).Magnitude < PetConfig.SNAP_DISTANCE
			then previous:Lerp(goal, alpha)
			else goal
		follower.position = position
		local look = root.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		local animator = follower.animator
		local moved = if previous then Vector3.new(position.X - previous.X, 0, position.Z - previous.Z).Magnitude else 0
		if animator then
			animator:advance(dt, moved)
		end
		local bob = if walks then (if animator then animator:hop() else 0) else flyingBob
		local at = position + Vector3.new(0, bob, 0)
		local cframe = if flat.Magnitude > 0.01 then CFrame.lookAt(at, at + flat) else CFrame.new(at)
		if animator and (root.Position - camera.CFrame.Position).Magnitude <= animationDistance then
			animator:pose(cframe, now)
		else
			follower.model:PivotTo(cframe)
		end
		if follower.model.Parent ~= folder then
			follower.model.Parent = folder
		end
	end
end

local function openSummoning(bannerId: string)
	GachaPanel.selectBanner(bannerId)
	MenuController.open("gacha")
end

local function render(container: Instance)
	local function tab(text: string, mounts: boolean): Window.Button
		return {
			text = text,
			enabled = true,
			color = if showMounts == mounts then Theme.COLORS.BLUE else Theme.COLORS.PANEL_DARK,
			onClick = function()
				SoundPlayer.play("UiClick")
				showMounts = mounts
				MenuController.refresh(MENU_ID)
			end,
		}
	end
	Window.buttonRow(container, { tab("🐾 Familiers", false), tab("🏇 Montures", true) })
	if showMounts then
		MountsPanel.render(container, MountController.getState(), MountController.isRiding(), {
			equip = function(mountId)
				SoundPlayer.play("UiClick")
				MountController.equip(mountId)
			end,
			toggleRide = function()
				SoundPlayer.play("UiClick")
				MountController.toggleRide()
			end,
			openSummoning = function()
				openSummoning("Mounts")
			end,
		})
		return
	end
	PetsPanel.render(container, state, function(petId)
		SoundPlayer.play("UiClick")
		Remotes.getEvent("RequestEquipPet"):FireServer(petId)
	end, function()
		openSummoning("Pets")
	end)
end

local function watch(player: Player)
	player:GetAttributeChangedSignal(Constants.ATTRIBUTES.EQUIPPED_PET):Connect(function()
		syncFollower(player)
	end)
	syncFollower(player)
end

function PetController.init()
	folder = Instance.new("Folder")
	folder.Name = "Pets"
	folder.Parent = Workspace
end

function PetController.start()
	MenuController.addEntry({
		id = MENU_ID,
		label = "🐾 Compagnons",
		title = "Compagnons",
		options = function()
			return { icon = "🐾", ribbon = Theme.COLORS.GREEN }
		end,
		order = 2.5, -- entre le Bestiaire et l'Invocation
		render = render,
	})
	MountController.Changed:Connect(function()
		if showMounts then
			MenuController.refresh(MENU_ID)
		end
	end)
	Remotes.getEvent("ProgressUpdated").OnClientEvent:Connect(function(section: unknown, payload: unknown)
		if section == "Pets" and typeof(payload) == "table" then
			local data = payload :: any
			state = {
				owned = if typeof(data.owned) == "table" then data.owned else {},
				equipped = if typeof(data.equipped) == "string" then data.equipped else "",
			}
			MenuController.refresh(MENU_ID)
		end
	end)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(removeFollower)
	RunService.RenderStepped:Connect(step)
end

return PetController
