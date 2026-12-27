--!strict
-- PetController : menu « Compagnons » (onglets Familiers et Montures) et familiers visibles derrière les joueurs.
-- Le familier du joueur local suit aussi son flair (PetSense) : il se place du côté de la cible choisie par le serveur.
-- Les familiers sont purement visuels et créés par chaque client (aucune réplication de mouvement, aucune collision).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CaptureSceneController = require(script.Parent.CaptureSceneController)
local ChestOpening = require(script.Parent.Parent.Effects.ChestOpening)
local CompanionModel = require(script.Parent.Parent.Effects.CompanionModel)
local Constants = require(ReplicatedStorage.Shared.Constants)
local FeatureConfig = require(ReplicatedStorage.Shared.Config.FeatureConfig)
local GachaPanel = require(script.Parent.Parent.UI.GachaPanel)
local MenuController = require(script.Parent.MenuController)
local MountController = require(script.Parent.MountController)
local MountsPanel = require(script.Parent.Parent.UI.MountsPanel)
local PetAnimator = require(script.Parent.Parent.Effects.PetAnimator)
local PetConfig = require(ReplicatedStorage.Shared.Config.PetConfig)
local PetFx = require(script.Parent.Parent.Effects.PetFx)
local PetsPanel = require(script.Parent.Parent.UI.PetsPanel)
local ProgressFeed = require(script.Parent.Parent.ProgressFeed)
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
	fx: PetFx.Fx?,
	jumpAt: number, -- début du dernier saut de joie
	spinAt: number, -- début de la dernière pirouette
	facing: Vector3?, -- direction du regard, adoucie
}

local PetController = {}

local ATTR = Constants.ATTRIBUTES
local JUMP_TIME, JUMP_HEIGHT = 0.5, 1.6
local SPIN_TIME = 0.7
local CHEER_LEVEL, SPIN_LEVEL = 2, 4 -- lien : réactions aux captures (PetConfig.BOND_REWARDS)
local TURN_SPEED = 9

local localPlayer = Players.LocalPlayer
local state: PetsPanel.PetState = { owned = {}, equipped = "", bonds = {} }
local signal: Remotes.PetSignal? = nil
local arrivedId = 0 -- dernière cible rejointe : le familier a repris sa place
local shownId = 0 -- cible dont la bulle est affichée
local lastCall = -math.huge
local pendingCheer: { perfect: boolean }? = nil -- capture à fêter dès que le familier est de nouveau visible
local followers: { [Player]: Follower } = {}
local folder: Folder
local showMounts = false -- onglet affiché
local nextRetry = 0
local groundParams = RaycastParams.new()
groundParams.RespectCanCollide = true

function PetController.getOwned(): { [string]: boolean }
	return state.owned
end

-- Cube de couleur avec deux yeux, en attendant le vrai modèle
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

local function bondLevelOf(player: Player): number
	local value = player:GetAttribute(ATTR.PET_BOND_LEVEL)
	return if typeof(value) == "number" then value else 1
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
		local color = Color3.fromRGB(pet.color[1], pet.color[2], pet.color[3])
		if player == localPlayer then
			shownId = 0 -- nouveau modèle : la bulle est à refaire
		end
		followers[player] = {
			petId = pet.id,
			model = model,
			position = nil,
			animator = animator,
			baseHeight = if typeof(base) == "number" then base else 0.65,
			fx = PetFx.new(model, color, bondLevelOf(player)),
			jumpAt = -math.huge,
			spinAt = -math.huge,
			facing = nil,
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

-- Direction (à plat) de la cible à montrer et intensité de 1 (loin) à 3 (tout près) ; nil = rien à signaler.
local function guide(follower: Follower, root: BasePart, now: number): (Vector3?, number)
	local fx = follower.fx
	local target = signal
	if target == nil or target.id == arrivedId or localPlayer:GetAttribute(ATTR.IN_LOBBY) == true then
		if shownId ~= 0 then
			shownId = 0
			if fx then
				fx:hideBubble()
			end
		end
		return nil, 0
	end
	local offset = target.position - root.Position
	local flat = Vector3.new(offset.X, 0, offset.Z)
	if offset.Magnitude < PetConfig.SENSE_ARRIVAL or flat.Magnitude < 1 then
		arrivedId = target.id
		follower.spinAt = now
		return nil, 0
	end
	if shownId ~= target.id then
		shownId = target.id
		if fx then
			fx:showBubble(target, follower.baseHeight)
		end
		follower.jumpAt = now
		if now - lastCall >= PetConfig.CALL_COOLDOWN then
			lastCall = now
			local pet = PetConfig.PETS[follower.petId]
			SoundPlayer.play(pet.call :: any, follower.model.PrimaryPart)
		end
	end
	return flat.Unit, if offset.Magnitude > 100 then 1 elseif offset.Magnitude > 60 then 2 else 3
end

-- Capture réussie : le familier du joueur la fête, selon son lien.
local function celebrate(perfect: boolean)
	local follower = followers[localPlayer]
	local level = bondLevelOf(localPlayer)
	if follower == nil or level < CHEER_LEVEL then
		return
	end
	follower.jumpAt = os.clock()
	if perfect and level >= SPIN_LEVEL then
		follower.spinAt = os.clock()
	end
	local fx = follower.fx
	if fx then
		fx:hearts(follower.baseHeight)
	end
end

-- Capture en cours, jusqu'au retour de la caméra derrière le joueur : aucun familier devant le monstre
local function isCaptureView(): boolean
	return localPlayer:GetAttribute(ATTR.IS_CAPTURING) == true or CaptureSceneController.isActive()
end

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local captureView = isCaptureView()
	local cheer = pendingCheer
	if cheer and not captureView then
		pendingCheer = nil
		celebrate(cheer.perfect)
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
			captureView
			or character == nil
			or root == nil
			or not root:IsA("BasePart")
			or (root.Position - camera.CFrame.Position).Magnitude > PetConfig.VIEW_DISTANCE
			-- Le premier familier obtenu est activé d'office : le montrer derrière l'œuf dévoilerait le butin
			or (player == localPlayer and ChestOpening.isPlaying())
		then
			follower.model.Parent = nil
			follower.position = nil
			continue
		end
		local goal = root.CFrame:PointToWorldSpace(Vector3.new(offset[1], offset[2], offset[3]))
		local lead: Vector3?, excitement = nil, 0
		if player == localPlayer then
			lead, excitement = guide(follower, root, now)
			if lead then
				goal = root.Position + lead * PetConfig.SENSE_LEAD + Vector3.new(0, offset[2], 0)
			end
		end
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
		local look = lead or root.CFrame.LookVector
		local wanted = Vector3.new(look.X, 0, look.Z)
		local flat = (follower.facing or wanted):Lerp(wanted, 1 - math.exp(-TURN_SPEED * dt))
		if flat.Magnitude < 0.05 then
			flat = wanted -- demi-tour exact : la moyenne s'annule
		end
		follower.facing = flat
		local animator = follower.animator
		local moved = if previous then Vector3.new(position.X - previous.X, 0, position.Z - previous.Z).Magnitude else 0
		if animator then
			animator:advance(dt, moved)
		end
		local bob = if walks then (if animator then animator:hop() else 0) else flyingBob
		if lead then
			bob += math.abs(math.sin(now * (3 + excitement * 2.5))) * 0.14 * excitement -- s'agite en approchant
		end
		local jump = (now - follower.jumpAt) / JUMP_TIME
		if jump < 1 then
			bob += math.sin(jump * math.pi) * JUMP_HEIGHT
		end
		local at = position + Vector3.new(0, bob, 0)
		local cframe = if flat.Magnitude > 0.01 then CFrame.lookAt(at, at + flat) else CFrame.new(at)
		local spin = (now - follower.spinAt) / SPIN_TIME
		if spin < 1 then
			cframe *= CFrame.Angles(0, spin * spin * (3 - 2 * spin) * 2 * math.pi, 0)
		end
		if animator and (root.Position - camera.CFrame.Position).Magnitude <= animationDistance then
			animator:pose(cframe, now)
		else
			follower.model:PivotTo(cframe)
		end
		local fx = follower.fx
		if fx then
			fx:update(cframe, now)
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
	if FeatureConfig.MOUNTS_OPEN then
		Window.buttonRow(container, { tab(":paw: Pets", false), tab(":horse: Mounts", true) })
	end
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
	-- Lien qui monte : le modèle est refait avec ses nouvelles récompenses visuelles
	player:GetAttributeChangedSignal(ATTR.PET_BOND_LEVEL):Connect(function()
		local previous = followers[player]
		removeFollower(player)
		syncFollower(player)
		local new = followers[player]
		if previous and new and previous.petId == new.petId then
			new.position, new.facing, new.jumpAt = previous.position, previous.facing, previous.jumpAt
		end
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
		label = ":paw: Companions",
		title = "Companions",
		options = function()
			return { icon = ":paw:", ribbon = Theme.COLORS.GREEN }
		end,
		order = 2.5, -- entre le Bestiaire et l'Invocation
		render = render,
	})
	MountController.Changed:Connect(function()
		if showMounts then
			MenuController.refresh(MENU_ID)
		end
	end)
	ProgressFeed.connect(function(section: unknown, payload: unknown)
		if section == "Pets" and typeof(payload) == "table" then
			local data = payload :: any
			state = {
				owned = if typeof(data.owned) == "table" then data.owned else {},
				equipped = if typeof(data.equipped) == "string" then data.equipped else "",
				bonds = if typeof(data.bonds) == "table" then data.bonds else {},
			}
			MenuController.refresh(MENU_ID)
		end
	end)
	Remotes.getEvent("ProgressEvent").OnClientEvent:Connect(function(kind: unknown, gains: unknown)
		if kind == "CaptureGains" and typeof(gains) == "table" then
			pendingCheer = { perfect = ((gains :: any).perfectStreak or 0) > 0 }
		end
	end)
	Remotes.getEvent("PetSense").OnClientEvent:Connect(function(incoming: unknown)
		signal = if typeof(incoming) == "table" then incoming :: any else nil
	end)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(removeFollower)
	RunService.RenderStepped:Connect(step)
end

return PetController
