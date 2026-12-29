--!strict
-- CaptureController : entrées et affichage du mini-jeu de capture, côté client.
-- Phase Reel : clic gauche (PC), bouton TIRER (tactile), R2 (manette) -> "Click".
-- Phases QTE (résistance) et Final (jauge pleine) : touche affichée (Q/E/R/F au clavier, écrites
--   selon le clavier du joueur : UI/KeyLabel ; X/Y/B/R1 à la manette) ou toucher la bulle -> "Qte".
-- Le serveur décide de tout ; le client lisse l'affichage et donne un retour immédiat.
-- Tutoriel : bulles d'aide à la première capture et au premier QTE de la session
-- (étape 5 : mémorisé dans la sauvegarde pour ne plus l'afficher).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CaptureConfig = require(ReplicatedStorage.Shared.Config.CaptureConfig)
local CaptureGui = require(script.Parent.Parent.UI.CaptureGui)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Haptics = require(script.Parent.Parent.Effects.Haptics)
local KeyLabel = require(script.Parent.Parent.UI.KeyLabel)
local MessageOrder = require(ReplicatedStorage.Shared.Modules.MessageOrder)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local PromptTimer = require(ReplicatedStorage.Shared.Modules.PromptTimer)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)
local Theme = require(script.Parent.Parent.UI.Theme)
local Window = require(script.Parent.Parent.UI.Window)

local CaptureController = {}

local player = Players.LocalPlayer
local captureInput: RemoteEvent

local active = false
local phase = "Reel"
local serverGauge = 0
local shownGauge = 0
local timeLeft = 0

local messageOrder = MessageOrder.new()

-- Touche du QTE en cours (nil = aucune, ou déjà répondue)
local currentPromptId: number? = nil
local currentKeyIndex = 0
local promptTimer: PromptTimer.PromptTimer? = nil -- cercle de la touche en cours

local tutorialReelShown = false
local tutorialQteShown = false
local tutorialFinalShown = false

local COLOR_PERFECT = Color3.fromRGB(255, 215, 80)
local COLOR_FAILED = Color3.fromRGB(235, 80, 80)

local WEAK_GRAPPLE_TEXT = "This monster is too hard to capture! Your grapple isn't powerful enough. "
	.. "Upgrade it to improve your chances."
local ESCAPE_MAX_EXTRA = 2 -- s : attente maximale d'une fuite plus longue que la panique (grands envols)

local hookedTarget: Model? = nil
local hookedRarity = "" -- rareté du monstre en cours de capture, donnée par le serveur
-- Message « grappin trop faible » : un nouveau numéro annule celui qui est en attente
local warningToken = 0
local warning: TextLabel? = nil

local function sendClick()
	if not active or phase ~= "Reel" then
		return
	end
	captureInput:FireServer("Click")
	CaptureGui.pulse()
	SoundPlayer.play("CaptureClick")
end

local function answerQte(keyIndex: number)
	local promptId = currentPromptId
	if not active or phase == "Reel" or promptId == nil then
		return
	end
	currentPromptId = nil -- une seule réponse par touche
	CaptureGui.promptAnswered() -- retour immédiat ; le serveur dit ensuite si c'est réussi
	captureInput:FireServer("Qte", promptId, keyIndex)
end

-- Index de la touche QTE correspondant à l'entrée, ou nil.
local function qteKeyIndexFor(input: InputObject): number?
	for index, key in CaptureConfig.QTE_KEYS do
		if input.KeyCode == key.keyboard or input.KeyCode == key.gamepad then
			return index
		end
	end
	return nil
end

local function usingGamepad(): boolean
	local last = UserInputService:GetLastInputType()
	return last.Name:sub(1, 7) == "Gamepad"
end

-- Doigt sur l'écran : téléphone et tablette, mais aussi un PC tactile utilisé au doigt.
local function isTouch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

local function clearWarning()
	warningToken += 1
	if warning then
		warning:Destroy()
		warning = nil
	end
end

local function isEscaping(target: Model?): boolean
	return target ~= nil and target:GetAttribute(Constants.TARGET_ATTRIBUTES.ESCAPE) ~= nil
end

-- Affiche le message quand le monstre a fini de s'enfuir. Annulé si une nouvelle capture commence.
local function warnAfterEscape(target: Model?)
	clearWarning()
	local token = warningToken
	task.delay(MonsterConfig.PANIC_DURATION, function()
		local limit = os.clock() + ESCAPE_MAX_EXTRA
		while token == warningToken and os.clock() < limit and isEscaping(target) do
			task.wait(0.1)
		end
		if token == warningToken then
			warning = Window.toast(WEAK_GRAPPLE_TEXT, Theme.COLORS.ORANGE, CaptureConfig.WEAK_GRAPPLE_DURATION)
		end
	end)
end

local function onStarted(info: unknown)
	if typeof(info) ~= "table" then
		return
	end
	clearWarning()
	local data = info :: Remotes.CaptureStartInfo
	messageOrder.mark(data.seq)
	active = true
	hookedRarity = data.rarity
	phase = "Reel"
	serverGauge = data.gauge
	shownGauge = data.gauge
	timeLeft = data.maxDuration
	currentPromptId = nil
	local touch = isTouch()
	CaptureGui.show(data.displayName, data.rarity, touch, data.streak, data.level)

	-- Tutoriel déjà terminé (sauvegardé côté serveur) : plus de bulles d'aide.
	if player:GetAttribute(Constants.ATTRIBUTES.TUTORIAL_DONE) == true then
		tutorialReelShown, tutorialQteShown, tutorialFinalShown = true, true, true
	end
	if not tutorialReelShown then
		tutorialReelShown = true
		CaptureGui.showTutorial(
			if touch
				then "Tap PULL fast to fill the gauge before the monster escapes!"
				else "Click fast to fill the gauge before the monster escapes!",
			4
		)
	end
end

local function onQtePrompt(promptData: unknown)
	if not active or typeof(promptData) ~= "table" then
		return
	end
	local prompt = promptData :: Remotes.QtePrompt
	messageOrder.mark(prompt.seq) -- même si la touche est inconnue : les états plus anciens sont périmés
	local key = CaptureConfig.QTE_KEYS[prompt.keyIndex]
	if key == nil then
		return
	end
	phase = if prompt.final then "Final" else "Qte"
	currentPromptId = prompt.id
	currentKeyIndex = prompt.keyIndex
	local touch = isTouch()
	local keyText = if touch then "!" elseif usingGamepad() then key.gamepadLabel else KeyLabel.of(key.keyboard)
	promptTimer = PromptTimer.new(prompt.window)
	CaptureGui.showPrompt(prompt.x, prompt.y, keyText, prompt.index, prompt.count, prompt.final, touch)
	SoundPlayer.play(if prompt.final and prompt.index == 1 then "QteFinal" else "QtePrompt")

	if prompt.final then
		if not tutorialFinalShown then
			tutorialFinalShown = true
			CaptureGui.showTutorial("Gauge full! Nail this last QTE to capture the monster.", 4)
		end
	elseif not tutorialQteShown then
		tutorialQteShown = true
		CaptureGui.showTutorial(
			if touch
				then "It's resisting! Tap the bubble before the circle closes. The gauge is paused."
				else "It's resisting! Press the key shown before the circle closes. The gauge is paused.",
			5
		)
	end
end

local function onQteResult(_promptId: unknown, success: unknown)
	if not active then
		return
	end
	currentPromptId = nil
	CaptureGui.promptResult(success == true)
	SoundPlayer.play(if success == true then "QteSuccess" else "QteFail")
	if success ~= true then
		Haptics.play("Miss")
	end
end

local function onQtePerfect()
	if not active then
		return
	end
	CaptureGui.flash("PERFECT! Combo", COLOR_PERFECT)
	SoundPlayer.play("QtePerfect")
end

local function onFinalFailed()
	if not active then
		return
	end
	phase = "Reel"
	currentPromptId = nil
	CaptureGui.flash("It's struggling! One more push", COLOR_FAILED)
	SoundPlayer.play(if hookedRarity == "Secret" then "DragonRoar" else "CaptureStruggle")
end

local function onEnded(
	result: unknown,
	displayName: unknown,
	rarity: unknown,
	streak: unknown,
	perfectStreak: unknown,
	weakGrapple: unknown
)
	if not active then
		return
	end
	active = false
	currentPromptId = nil
	local resultText = if typeof(result) == "string" then result else "Cancelled"
	CaptureGui.hide(
		resultText,
		if typeof(displayName) == "string" then displayName else "",
		if typeof(rarity) == "string" then rarity else "Common",
		if typeof(streak) == "number" then streak else 0,
		if typeof(perfectStreak) == "number" then perfectStreak else 0
	)
	if resultText == "Captured" then
		SoundPlayer.play("CaptureSuccess")
		if typeof(perfectStreak) == "number" and perfectStreak >= 1 then
			SoundPlayer.play("QtePerfect")
		end
	elseif resultText == "Escaped" then
		-- Le sifflet comique ne va pas à un grand monstre perdu
		local grand = RarityConfig.get(hookedRarity).order >= RarityConfig.RARITIES.Legendary.order
		SoundPlayer.play(if grand then "CaptureEscapeGrand" else "CaptureEscape")
		if weakGrapple == true then -- décidé par le serveur
			warnAfterEscape(hookedTarget)
		end
	end
	hookedTarget = nil
end

local function onSnapshot(snapshot: unknown)
	if not active or typeof(snapshot) ~= "table" then
		return
	end
	local data = snapshot :: Remotes.CaptureSnapshot
	if not messageOrder.accept(data.seq) then
		return -- envoyé avant le dernier message reçu : il effacerait la touche affichée
	end
	serverGauge = data.gauge
	timeLeft = data.timeLeft
	if data.phase ~= phase then
		phase = data.phase
		if phase == "Reel" then
			currentPromptId = nil
		end
	end
end

local function onRenderStep(dt: number)
	if not active then
		return
	end
	shownGauge += (serverGauge - shownGauge) * (1 - math.exp(-15 * dt))
	if phase == "Reel" then
		timeLeft = math.max(0, timeLeft - dt)
	end
	CaptureGui.update(shownGauge, phase, timeLeft)

	local promptId = currentPromptId
	if promptTimer and promptId then
		local progress, started = promptTimer.step(dt)
		CaptureGui.setRing(progress)
		if started then
			captureInput:FireServer("QteShown", promptId) -- le serveur compte le délai à partir d'ici
		end
	end
end

local function onInputBegan(input: InputObject, gameProcessed: boolean)
	if not active or gameProcessed then
		return
	end
	if phase == "Reel" then
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2 then
			sendClick()
		end
	else
		local keyIndex = qteKeyIndexFor(input)
		if keyIndex then
			answerQte(keyIndex) -- mauvaise touche = touche ratée (le serveur vérifie)
		end
	end
end

function CaptureController.init()
	captureInput = Remotes.getEvent("CaptureInput")
	CaptureGui.mount(player:WaitForChild("PlayerGui") :: PlayerGui)
end

function CaptureController.start()
	local function syncMusic()
		SoundPlayer.setCapturing(player:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) == true)
	end
	player:GetAttributeChangedSignal(Constants.ATTRIBUTES.IS_CAPTURING):Connect(syncMusic)
	syncMusic()
	Remotes.getEvent("CaptureEvent").OnClientEvent:Connect(function(kind: unknown, ...: unknown)
		if kind == "Started" then
			onStarted(...)
		elseif kind == "QtePrompt" then
			onQtePrompt(...)
		elseif kind == "QteResult" then
			onQteResult(...)
		elseif kind == "QtePerfect" then
			onQtePerfect()
		elseif kind == "FinalFailed" then
			onFinalFailed()
		elseif kind == "Ended" then
			onEnded(...)
		end
	end)
	Remotes.getEvent("GrappleEvent").OnClientEvent:Connect(function(kind: unknown, shooter: unknown, target: unknown)
		if kind == "Hooked" and shooter == player and typeof(target) == "Instance" and target:IsA("Model") then
			hookedTarget = target
			Haptics.play("Hook")
		end
	end)
	Remotes.getUnreliableEvent("CaptureSnapshot").OnClientEvent:Connect(onSnapshot)
	UserInputService.InputBegan:Connect(onInputBegan)

	local button = CaptureGui.getTouchButton()
	if button then
		button.Activated:Connect(sendClick)
	end
	-- En tactile, toucher la bulle = bonne réponse (la bulle n'est active qu'en tactile).
	local bubble = CaptureGui.getBubble()
	if bubble then
		-- La bulle représente la touche demandée ; le serveur revérifie l'identifiant et le délai.
		bubble.Activated:Connect(function()
			answerQte(currentKeyIndex)
		end)
		-- Dès que le doigt se pose : Activated attend qu'il se relève (~0,1 s perdu, ou rien s'il glisse)
		bubble.InputBegan:Connect(function(input: InputObject)
			if
				input.UserInputType == Enum.UserInputType.Touch
				and input.UserInputState == Enum.UserInputState.Begin
			then
				answerQte(currentKeyIndex)
			end
		end)
	end

	RunService.RenderStepped:Connect(onRenderStep)
end

return CaptureController
