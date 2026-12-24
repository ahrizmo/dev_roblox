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
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)
local SprintConfig = require(ReplicatedStorage.Shared.Config.SprintConfig)
local StaminaBar = require(script.Parent.Parent.UI.StaminaBar)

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
	local isToggleInput = inputObject.UserInputType == Enum.UserInputType.Touch
		or inputObject.KeyCode == Enum.KeyCode.ButtonL3

	if isToggleInput and (SprintConfig.TOUCH_TOGGLE or inputObject.KeyCode == Enum.KeyCode.ButtonL3) then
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
	-- Le 3e argument (true) crée automatiquement un bouton tactile sur mobile / tablette.
	ContextActionService:BindAction(
		ACTION_NAME,
		handleAction,
		true,
		Enum.KeyCode.LeftShift,
		Enum.KeyCode.RightShift,
		Enum.KeyCode.ButtonL3
	)
	ContextActionService:SetTitle(ACTION_NAME, "Courir")
	ContextActionService:SetPosition(ACTION_NAME, UDim2.new(1, -170, 1, -90))

	player:GetAttributeChangedSignal(ATTR.STAMINA):Connect(refreshBar)
	player:GetAttributeChangedSignal(ATTR.IS_EXHAUSTED):Connect(function()
		refreshBar()
		if player:GetAttribute(ATTR.IS_EXHAUSTED) == true then
			SoundPlayer.play("Exhausted")
		end
	end)
	player:GetAttributeChangedSignal(ATTR.IS_SPRINTING):Connect(onSprintingChanged)

	-- À chaque réapparition, le serveur remet l'intention à zéro : on fait de même ici.
	player.CharacterAdded:Connect(function()
		wantsSprint = false
		tweenFov(SprintConfig.FOV_NORMAL)
	end)

	refreshBar()
end

return SprintController
