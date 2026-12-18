--!strict
-- CaptureController : entrées et affichage du mini-jeu de capture, côté client.
-- Envoie seulement « appuyé / relâché » au serveur, qui simule tout et décide du résultat.
-- Entrées : clic gauche (PC), bouton TIRER (mobile / tablette), R2 (manette).
-- Affichage : valeurs du serveur lissées ; le curseur est prédit localement pour rester réactif.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CaptureConfig = require(ReplicatedStorage.Shared.Config.CaptureConfig)
local CaptureGui = require(script.Parent.Parent.UI.CaptureGui)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local CaptureController = {}

local player = Players.LocalPlayer
local captureInput: RemoteEvent

local active = false
local holding = false

-- Dernier état reçu du serveur
local serverGauge = 0
local serverPhase = "Reel"
local serverZone = 0.5
local serverMarker = 0
local serverTimeLeft = 0

-- Valeurs affichées
local shownGauge = 0
local shownZone = 0.5
local predictedMarker = 0
local predictedVelocity = 0

local function setHolding(isDown: boolean)
	if not active or isDown == holding then
		return
	end
	holding = isDown
	captureInput:FireServer(isDown)
	if isDown and serverPhase == "Reel" then
		CaptureGui.pulse()
	end
end

local function isCaptureInput(input: InputObject): boolean
	-- Pas d'Espace : la touche sert déjà au saut.
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2
end

local function onStarted(info: unknown)
	if typeof(info) ~= "table" then
		return
	end
	local data = info :: Remotes.CaptureStartInfo
	active = true
	holding = false
	serverGauge = data.gauge
	serverPhase = "Reel"
	serverZone = 0.5
	serverMarker = 0
	serverTimeLeft = data.maxDuration
	shownGauge = data.gauge
	shownZone = 0.5
	predictedMarker = 0
	predictedVelocity = 0
	CaptureGui.show(data.displayName, data.rarity, data.zoneWidth, UserInputService.TouchEnabled)
end

local function onEnded(result: unknown, displayName: unknown, rarity: unknown)
	if not active then
		return
	end
	active = false
	holding = false
	CaptureGui.hide(
		if typeof(result) == "string" then result else "Cancelled",
		if typeof(displayName) == "string" then displayName else "",
		if typeof(rarity) == "string" then rarity else "Common"
	)
end

local function onSnapshot(snapshot: unknown)
	if not active or typeof(snapshot) ~= "table" then
		return
	end
	local data = snapshot :: Remotes.CaptureSnapshot
	if data.phase ~= serverPhase and data.phase == "Struggle" then
		-- Nouvelle phase de résistance : le curseur repart de la gauche, comme sur le serveur.
		predictedMarker = 0
		predictedVelocity = 0
		shownZone = data.zone
	end
	serverGauge = data.gauge
	serverPhase = data.phase
	serverZone = data.zone
	serverMarker = data.marker
	serverTimeLeft = data.timeLeft
end

local function onRenderStep(dt: number)
	if not active then
		return
	end
	local smoothing = 1 - math.exp(-15 * dt)
	shownGauge += (serverGauge - shownGauge) * smoothing
	shownZone += (serverZone - shownZone) * smoothing

	if serverPhase == "Struggle" then
		predictedMarker, predictedVelocity = CaptureConfig.stepMarker(predictedMarker, predictedVelocity, holding, dt)
		-- Correction douce vers la position du serveur (qui fait foi)
		predictedMarker += (serverMarker - predictedMarker) * (1 - math.exp(-4 * dt))
	end
	serverTimeLeft = math.max(0, serverTimeLeft - dt)
	CaptureGui.update(shownGauge, serverPhase, shownZone, predictedMarker, serverTimeLeft)
end

function CaptureController.init()
	captureInput = Remotes.getEvent("CaptureInput")
	CaptureGui.mount(player:WaitForChild("PlayerGui") :: PlayerGui)
end

function CaptureController.start()
	Remotes.getEvent("CaptureEvent").OnClientEvent:Connect(function(kind: unknown, ...: unknown)
		if kind == "Started" then
			onStarted(...)
		elseif kind == "Ended" then
			onEnded(...)
		end
	end)
	Remotes.getUnreliableEvent("CaptureSnapshot").OnClientEvent:Connect(onSnapshot)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if active and not gameProcessed and isCaptureInput(input) then
			setHolding(true)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if active and isCaptureInput(input) then
			setHolding(false)
		end
	end)

	local button = CaptureGui.getTouchButton()
	if button then
		button.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch then
				setHolding(true)
			end
		end)
		button.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch then
				setHolding(false)
			end
		end)
	end

	RunService.RenderStepped:Connect(onRenderStep)
end

return CaptureController
