--!strict
-- PodiumStars : avatars des trois meilleurs chasseurs du monde sur le podium du hub, pour ce client seulement.
-- Le serveur (LobbyService) écrit qui est où : attributs PodiumUserId (0 = personne) et PodiumName de chaque PodiumSpot.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Constants = require(ReplicatedStorage.Shared.Constants)
local QualityManager = require(script.Parent.QualityManager)

local USER_ATTRIBUTE = "PodiumUserId"
local NAME_ATTRIBUTE = "PodiumName"
local NAME_DISTANCE = 70 -- studs
local LOAD_ATTEMPTS = 3
local FALLBACK_USER = 1 -- joueurs fictifs des tests Studio (identifiants négatifs)
-- Animations par défaut de Roblox (R15) : le premier acclame, les deux autres patientent
local ANIMATIONS = { "rbxassetid://507770677", "rbxassetid://507766388", "rbxassetid://507766388" }
local MEDALS = { ":medal_1:", ":medal_2:", ":medal_3:" }

type Spot = { part: BasePart, model: Model?, request: number, connection: RBXScriptConnection? }

local PodiumStars = {}

local spots: { [Instance]: Spot } = {}

local function clear(spot: Spot)
	if spot.model then
		spot.model:Destroy()
		spot.model = nil
	end
end

local function loadAvatar(userId: number): Model?
	for attempt = 1, LOAD_ATTEMPTS do
		local ok, result = pcall(function()
			local description = Players:GetHumanoidDescriptionFromUserId(if userId > 0 then userId else FALLBACK_USER)
			return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
		end)
		if ok then
			return result
		elseif attempt == LOAD_ATTEMPTS then
			warn(`[PodiumStars] Avatar {userId} indisponible : {result}`)
		else
			task.wait(attempt * 2)
		end
	end
	return nil
end

local function addName(head: BasePart, text: string)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PodiumName"
	gui.Size = UDim2.fromOffset(180, 30)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2, 0)
	gui.MaxDistance = NAME_DISTANCE
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.BuilderSansBold
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 226, 140)
	label.TextStrokeTransparency = 0.3
	label.Text = text
	CollectionService:AddTag(label, Constants.TAGS.ICON_TEXT)
	label.Parent = gui
	gui.Parent = head
end

local function refresh(spot: Spot)
	spot.request += 1
	local request = spot.request
	clear(spot)
	local userId = spot.part:GetAttribute(USER_ATTRIBUTE)
	if type(userId) ~= "number" or userId == 0 or QualityManager.getLevel() == "minimal" then
		return
	end
	local model = loadAvatar(userId)
	if model == nil then
		return
	end
	-- Le classement a pu changer, ou le podium être déchargé, pendant le téléchargement
	if request ~= spot.request or spots[spot.part] ~= spot then
		model:Destroy()
		return
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart") and humanoid) then
		model:Destroy()
		return
	end
	model.Name = "PodiumStar"
	root.Anchored = true
	humanoid.EvaluateStateMachine = false -- statue animée : aucune physique
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
		elseif descendant:IsA("LuaSourceContainer") then
			descendant:Destroy()
		end
	end
	model.Parent = Workspace
	root.CFrame = spot.part.CFrame * CFrame.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
	spot.model = model
	local rankValue = spot.part:GetAttribute("Rank")
	local rank = if type(rankValue) == "number" then math.clamp(rankValue, 1, 3) else 3
	local name = spot.part:GetAttribute(NAME_ATTRIBUTE)
	local head = model:FindFirstChild("Head")
	if typeof(name) == "string" and name ~= "" and head and head:IsA("BasePart") then
		addName(head, `{MEDALS[rank]} {name}`)
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator == nil then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = ANIMATIONS[rank]
	local track = (animator :: Animator):LoadAnimation(animation)
	track.Looped = true
	track:Play()
end

function PodiumStars.add(instance: Instance)
	if not instance:IsA("BasePart") or spots[instance] then
		return
	end
	local spot: Spot = { part = instance, model = nil, request = 0, connection = nil }
	spots[instance] = spot
	spot.connection = instance:GetAttributeChangedSignal(USER_ATTRIBUTE):Connect(function()
		refresh(spot)
	end)
	task.spawn(refresh, spot)
end

function PodiumStars.remove(instance: Instance)
	local spot = spots[instance]
	if spot == nil then
		return
	end
	spots[instance] = nil
	if spot.connection then
		spot.connection:Disconnect()
	end
	clear(spot)
end

return table.freeze(PodiumStars)
