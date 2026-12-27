--!strict
-- MountController : monter / descendre (G, croix haut, bouton tactile) et montures visibles sous les joueurs.
-- Le serveur décide qui est en selle (attribut RidingMount) ; ici, seulement les demandes et l'affichage local.
-- Le joueur reste debout, à cheval sur la monture : ni hauteur ni collisions du personnage ne changent.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CompanionModel = require(script.Parent.Parent.Effects.CompanionModel)
local Constants = require(ReplicatedStorage.Shared.Constants)
local MountConfig = require(ReplicatedStorage.Shared.Config.MountConfig)
local MountsPanel = require(script.Parent.Parent.UI.MountsPanel)
local ProgressFeed = require(script.Parent.Parent.ProgressFeed)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)
local TouchActions = require(script.Parent.Parent.UI.TouchActions)

local ATTR = Constants.ATTRIBUTES
local ACTION_NAME = "HookHunters_Mount"
local MOVING_SPEED = 2

-- lift : hauteur du pivot du modèle au-dessus du sol, à l'échelle 1
type Ridden = { mountId: string, model: Model, lift: number, scale: number, baseScale: number }

local MountController = {}

-- État modifié (collection, choix, en selle ou non) : la fenêtre se redessine
MountController.Changed = Signal.new() :: Signal.Signal<>

local player = Players.LocalPlayer
local state: MountsPanel.MountState = { owned = {}, equipped = "" }
local ridden: { [Player]: Ridden } = {}
local folder: Folder

function MountController.getState(): MountsPanel.MountState
	return state
end

function MountController.isRiding(): boolean
	local value = player:GetAttribute(ATTR.RIDING_MOUNT)
	return typeof(value) == "string" and value ~= ""
end

function MountController.toggleRide()
	Remotes.getEvent("RequestRide"):FireServer(not MountController.isRiding())
end

function MountController.equip(mountId: string)
	Remotes.getEvent("RequestEquipMount"):FireServer(mountId)
end

local function placeholder(mount: MountConfig.MountDef): { CompanionModel.Block }
	local color = Color3.fromRGB(mount.color[1], mount.color[2], mount.color[3])
	local dark = color:Lerp(Color3.new(0, 0, 0), 0.35)
	local blocks: { CompanionModel.Block } = {
		{ size = Vector3.new(2.3, 1.3, 4.4), position = Vector3.new(0, 1.45, 0), color = color },
		{ size = Vector3.new(1.5, 1.5, 1.5), position = Vector3.new(0, 2.9, -2.7), color = color },
		{ size = Vector3.new(0.5, 0.5, 1.2), position = Vector3.new(0, 2, 2.7), color = dark },
	}
	for _, side in { -1, 1 } do
		for _, z in { -1.7, 1.7 } do
			table.insert(
				blocks,
				{ size = Vector3.new(0.6, 0.9, 0.6), position = Vector3.new(0.8 * side, 0.45, z), color = dark }
			)
		end
		table.insert(blocks, {
			size = Vector3.new(0.2, 0.35, 0.1),
			position = Vector3.new(0.4 * side, 3.1, -3.48),
			color = Color3.fromRGB(30, 30, 45),
		})
		table.insert(
			blocks,
			{ size = Vector3.new(0.35, 0.6, 0.35), position = Vector3.new(0.5 * side, 3.9, -2.5), color = dark }
		)
	end
	return blocks
end

local function removeRidden(target: Player)
	local current = ridden[target]
	if current then
		ridden[target] = nil
		current.model:Destroy()
	end
end

local function syncRidden(target: Player)
	local value = target:GetAttribute(ATTR.RIDING_MOUNT)
	local mount = if typeof(value) == "string" then MountConfig.MOUNTS[value] else nil
	local current = ridden[target]
	if current and mount and current.mountId == mount.id then
		return
	end
	removeRidden(target)
	if mount then
		local model = CompanionModel.build(MountConfig.MODELS_FOLDER, mount.id, placeholder(mount))
		local box, size = model:GetBoundingBox()
		ridden[target] = {
			mountId = mount.id,
			model = model,
			lift = model:GetPivot().Position.Y - (box.Position.Y - size.Y / 2),
			scale = 1,
			baseScale = model:GetScale(), -- un modèle importé peut avoir déjà été redimensionné
		}
	end
end

local function step()
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	for target, current in ridden do
		local character = target.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if
			root == nil
			or not root:IsA("BasePart")
			or humanoid == nil
			or (root.Position - camera.CFrame.Position).Magnitude > MountConfig.VIEW_DISTANCE
		then
			current.model.Parent = nil
			continue
		end
		-- R6 : HipHeight vaut 0, les jambes (2 studs) portent le corps
		local legs = if humanoid.RigType == Enum.HumanoidRigType.R6 then 2 else humanoid.HipHeight
		-- Monture à la taille du cavalier : un petit avatar disparaîtrait dedans
		local scale = math.clamp(legs / MountConfig.RIDER_LEGS, MountConfig.MIN_SCALE, MountConfig.MAX_SCALE)
		if math.abs(scale - current.scale) > 0.01 then
			current.scale = scale
			current.model:ScaleTo(scale * current.baseScale)
		end
		local ground = root.Position.Y - root.Size.Y / 2 - legs
		local velocity = root.AssemblyLinearVelocity
		local bob = if Vector3.new(velocity.X, 0, velocity.Z).Magnitude > MOVING_SPEED
			then math.abs(math.sin(os.clock() * MountConfig.BOB_SPEED)) * MountConfig.BOB_HEIGHT
			else 0
		local at = Vector3.new(root.Position.X, ground + current.lift * current.scale + bob, root.Position.Z)
		local look = root.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		current.model:PivotTo(if flat.Magnitude > 0.01 then CFrame.lookAt(at, at + flat) else CFrame.new(at))
		if current.model.Parent ~= folder then
			current.model.Parent = folder
		end
	end
end

local function onAction(_name: string, inputState: Enum.UserInputState): Enum.ContextActionResult
	if inputState == Enum.UserInputState.Begin then
		MountController.toggleRide()
	end
	return Enum.ContextActionResult.Sink
end

-- La touche et le bouton tactile n'existent que si une monture est choisie.
local function syncAction()
	local value = player:GetAttribute(ATTR.EQUIPPED_MOUNT)
	if typeof(value) == "string" and value ~= "" then
		ContextActionService:BindAction(ACTION_NAME, onAction, false, Enum.KeyCode.G, Enum.KeyCode.DPadUp)
		TouchActions.setShown("Mount", true)
	else
		ContextActionService:UnbindAction(ACTION_NAME)
		TouchActions.setShown("Mount", false)
	end
end

local function watch(target: Player)
	target:GetAttributeChangedSignal(ATTR.RIDING_MOUNT):Connect(function()
		syncRidden(target)
		if target == player then
			TouchActions.setActive("Mount", MountController.isRiding())
			SoundPlayer.play(if MountController.isRiding() then "MountUp" else "MountDown")
			MountController.Changed:Fire()
		end
	end)
	syncRidden(target)
end

function MountController.init()
	folder = Instance.new("Folder")
	folder.Name = "Mounts"
	folder.Parent = Workspace
end

function MountController.start()
	ProgressFeed.connect(function(section: unknown, payload: unknown)
		if section == "Mounts" and typeof(payload) == "table" then
			local data = payload :: any
			state = {
				owned = if typeof(data.owned) == "table" then data.owned else {},
				equipped = if typeof(data.equipped) == "string" then data.equipped else "",
			}
			MountController.Changed:Fire()
		end
	end)
	TouchActions.add("Mount", ":horse:", "Outer", MountController.toggleRide)
	player:GetAttributeChangedSignal(ATTR.EQUIPPED_MOUNT):Connect(syncAction)
	syncAction()
	for _, target in Players:GetPlayers() do
		watch(target)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(removeRidden)
	RunService.RenderStepped:Connect(step)
end

return MountController
