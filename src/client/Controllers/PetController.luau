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
local PetConfig = require(ReplicatedStorage.Shared.Config.PetConfig)
local PetsPanel = require(script.Parent.Parent.UI.PetsPanel)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)
local Theme = require(script.Parent.Parent.UI.Theme)
local Window = require(script.Parent.Parent.UI.Window)

local MENU_ID = "pets"

type Follower = { petId: string, model: Model, position: Vector3? }

local PetController = {}

local state: PetsPanel.PetState = { owned = {}, equipped = "" }
local followers: { [Player]: Follower } = {}
local folder: Folder
local showMounts = false -- onglet affiché

function PetController.getOwned(): { [string]: boolean }
	return state.owned
end

-- Cube de couleur avec deux yeux, en attendant un vrai modèle dans ReplicatedStorage.PetModels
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
		followers[player] = {
			petId = pet.id,
			model = CompanionModel.build(PetConfig.MODELS_FOLDER, pet.id, placeholder(pet)),
			position = nil,
		}
	end
end

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local offset = PetConfig.FOLLOW_OFFSET
	local alpha = 1 - math.exp(-PetConfig.FOLLOW_SPEED * dt)
	local bob = math.sin(os.clock() * PetConfig.BOB_SPEED) * PetConfig.BOB_HEIGHT
	for player, follower in followers do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if
			root == nil
			or not root:IsA("BasePart")
			or (root.Position - camera.CFrame.Position).Magnitude > PetConfig.VIEW_DISTANCE
		then
			follower.model.Parent = nil
			follower.position = nil
			continue
		end
		local goal = root.CFrame:PointToWorldSpace(Vector3.new(offset[1], offset[2], offset[3]))
		local previous = follower.position
		local position = if previous and (goal - previous).Magnitude < PetConfig.SNAP_DISTANCE
			then previous:Lerp(goal, alpha)
			else goal
		follower.position = position
		local look = root.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		local at = position + Vector3.new(0, bob, 0)
		follower.model:PivotTo(if flat.Magnitude > 0.01 then CFrame.lookAt(at, at + flat) else CFrame.new(at))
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
