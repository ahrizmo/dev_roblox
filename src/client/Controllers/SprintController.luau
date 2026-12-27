--!strict
-- SprintController : capte l'entrée de sprint (Shift, bouton tactile, L3 manette), envoie
-- l'intention au serveur, et gère les retours visuels (barre d'endurance, effet de FOV).
-- La vitesse réelle et l'endurance sont décidées par le serveur (SprintService).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Constants = require(ReplicatedStorage.Shared.Constants)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SprintConfig = require(ReplicatedStorage.Shared.Config.SprintConfig)
local StaminaBar = require(script.Parent.Parent.UI.StaminaBar)
local TouchActions = require(script.Parent.Parent.UI.TouchActions)

local ATTR = Constants.ATTRIBUTES
local ACTION_NAME = "HookHunters_Sprint"
local FOV_TWEEN_INFO = TweenInfo.new(SprintConfig.FOV_TWEEN_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local SprintController = {}

local player = Players.LocalPlayer
local requestSprint: RemoteEvent
local wantsSprint = false
local fovTween: Tween? = nil

local function setIntent(value: boolean)
	if value == wantsSprint then
		return
	end
	wantsSprint = value
	TouchActions.setActive("Sprint", value)
	requestSprint:FireServer(value)
end

local function tweenFov(target: number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	if fovTween then
		fovTween:Cancel()
	end
	local tween = TweenService:Create(camera, FOV_TWEEN_INFO, { FieldOfView = target })
	fovTween = tween
	tween:Play()
end

local function readStaminaRatio(): number
	local stamina = player:GetAttribute(ATTR.STAMINA)
	if typeof(stamina) ~= "number" then
		return 1
	end
	return math.clamp(stamina / SprintConfig.MAX_STAMINA, 0, 1)
end

local function refreshBar()
	StaminaBar.update(
		readStaminaRatio(),
		player:GetAttribute(ATTR.IS_SPRINTING) == true,
		player:GetAttribute(ATTR.IS_EXHAUSTED) == true
	)
end

local function onSprintingChanged()
	local isSprinting = player:GetAttribute(ATTR.IS_SPRINTING) == true
	tweenFov(if isSprinting then SprintConfig.FOV_SPRINT else SprintConfig.FOV_NORMAL)
	refreshBar()
end

local function handleAction(
	_actionName: string,
	inputState: Enum.UserInputState,
	inputObject: InputObject
): Enum.ContextActionResult
	if inputObject.KeyCode == Enum.KeyCode.ButtonL3 then
		if inputState == Enum.UserInputState.Begin then
			setIntent(not wantsSprint)
		end
	elseif inputState == Enum.UserInputState.Begin then
		setIntent(true)
	elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
		setIntent(false)
	end
	return Enum.ContextActionResult.Sink
end

function SprintController.init()
	requestSprint = Remotes.getEvent("RequestSprint")
	local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
	StaminaBar.mount(playerGui)
end

function SprintController.start()
	ContextActionService:BindAction(
		ACTION_NAME,
		handleAction,
		false, -- bouton tactile : UI/TouchActions
		Enum.KeyCode.LeftShift,
		Enum.KeyCode.RightShift,
		Enum.KeyCode.ButtonL3
	)
	-- Au doigt : un appui pour courir, un autre pour marcher
	TouchActions.add("Sprint", ":boot:", "Upper", function()
		setIntent(not wantsSprint)
	end)

	player:GetAttributeChangedSignal(ATTR.STAMINA):Connect(refreshBar)
	player:GetAttributeChangedSignal(ATTR.IS_EXHAUSTED):Connect(refreshBar)
	player:GetAttributeChangedSignal(ATTR.IS_SPRINTING):Connect(onSprintingChanged)

	-- À chaque réapparition, le serveur remet l'intention à zéro : on fait de même ici.
	player.CharacterAdded:Connect(function()
		wantsSprint = false
		TouchActions.setActive("Sprint", false)
		tweenFov(SprintConfig.FOV_NORMAL)
	end)

	refreshBar()
end

return SprintController
