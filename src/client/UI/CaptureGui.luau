--!strict
-- CaptureGui : interface du mini-jeu de capture (construite en code).
-- - Panneau : nom, rareté et difficulté du monstre, jauge, temps restant, consigne, série en cours.
-- - QTE : bulle avec la touche à presser et un cercle qui se referme ; retour réussi / raté.
-- - Bouton TIRER (tactile, phase Reel), bandeau de résultat, bulles de tutoriel.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local CaptureConfig = require(ReplicatedStorage.Shared.Config.CaptureConfig)
local DifficultyBadge = require(script.Parent.DifficultyBadge)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local KeyCap = require(script.Parent.KeyCap)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Theme = require(script.Parent.Theme)
local TouchLayout = require(script.Parent.TouchLayout)

local COLOR_GAUGE = Color3.fromRGB(90, 220, 140)
local COLOR_GAUGE_LOW = Color3.fromRGB(240, 90, 80)
local COLOR_QTE = Color3.fromRGB(255, 200, 60)
local COLOR_SUCCESS = Color3.fromRGB(90, 230, 120)
local COLOR_FAIL = Color3.fromRGB(235, 80, 80)
local COLOR_FINAL = Color3.fromRGB(255, 120, 230)
local BUBBLE_SIZE = 96 -- touche du QTE (pixels)
local RING_OPEN = 2.2 -- cercle de temps ouvert, en tailles de bulle
local PHONE_BUBBLE_SIZE = 61 -- téléphone : un tiers plus petite, encore facile à toucher
local PHONE_TIP_SIZE = Vector2.new(310, 46) -- texte d'aide sur téléphone

local CaptureGui = {}

type Elements = {
	gui: ScreenGui,
	panel: Frame,
	panelSize: UISizeConstraint,
	gauge: Frame,
	panelScale: UIScale,
	panelStroke: UIStroke,
	nameLabel: TextLabel,
	rarityLabel: TextLabel,
	timerLabel: TextLabel,
	streakLabel: TextLabel,
	difficulty: DifficultyBadge.Badge,
	gaugeFill: Frame,
	gaugeScale: UIScale,
	pausedLabel: TextLabel,
	hintLabel: TextLabel,
	touchButton: TextButton,
	bubble: TextButton,
	bubbleScale: UIScale,
	ring: Frame,
	ringStroke: UIStroke,
	qteHeader: TextLabel,
	banner: TextLabel,
	bannerScale: UIScale,
	bannerStroke: UIStroke,
	tutorial: TextLabel,
	tutorialSize: UISizeConstraint,
}

local elements: Elements? = nil
local isTouch = false
local bannerToken = 0
local tutorialToken = 0
local shownPhase = "Reel"
local flashLabel: TextLabel? = nil
local flashToken = 0

local function corner(parent: Instance, radius: UDim): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
	return c
end

local function bubbleSize(): number
	return if TouchLayout.isPhone() then PHONE_BUBBLE_SIZE else BUBBLE_SIZE
end

local function label(parent: Instance, name: string, font: Enum.Font): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Font = font
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextScaled = true
	Theme.stroke(l, 2)
	l.Parent = parent
	return l
end

local isCompact = false

function CaptureGui.mount(playerGui: PlayerGui)
	if elements then
		return
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "CaptureGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10

	-- Panneau principal
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Position = UDim2.new(0.5, 0, 1, -70)
	panel.Size = UDim2.new(0.42, 0, 0, 124)
	panel.Visible = false
	panel.Parent = gui
	corner(panel, UDim.new(0, 16))
	Theme.gradient(panel, Theme.COLORS.PANEL, Theme.COLORS.BG)
	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(280, 124)
	sizeConstraint.MaxSize = Vector2.new(520, 124)
	sizeConstraint.Parent = panel
	-- Contour épais à la couleur de la rareté (couleur réglée à chaque capture)
	local panelStroke = Theme.outline(panel, nil, 4)
	local panelScale = Instance.new("UIScale")
	panelScale.Parent = panel
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 14)
	padding.PaddingRight = UDim.new(0, 14)
	padding.PaddingTop = UDim.new(0, 10)
	padding.PaddingBottom = UDim.new(0, 10)
	padding.Parent = panel

	local nameLabel = label(panel, "MonsterName", Theme.FONT_TITLE)
	nameLabel.Size = UDim2.new(0.65, 0, 0, 24)
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left

	local rarityLabel = label(panel, "Rarity", Theme.FONT_BOLD)
	rarityLabel.Position = UDim2.fromOffset(0, 24)
	rarityLabel.Size = UDim2.new(0.65, 0, 0, 16)
	rarityLabel.TextXAlignment = Enum.TextXAlignment.Left

	local timerLabel = label(panel, "Timer", Theme.FONT_TITLE)
	timerLabel.AnchorPoint = Vector2.new(1, 0)
	timerLabel.Position = UDim2.fromScale(1, 0)
	timerLabel.Size = UDim2.new(0.35, 0, 0, 22)
	timerLabel.TextXAlignment = Enum.TextXAlignment.Right

	local streakLabel = label(panel, "Streak", Theme.FONT_BOLD)
	streakLabel.AnchorPoint = Vector2.new(1, 0)
	streakLabel.Position = UDim2.new(1, 0, 0, 24)
	streakLabel.Size = UDim2.new(0.35, 0, 0, 16)
	streakLabel.TextXAlignment = Enum.TextXAlignment.Right
	streakLabel.TextColor3 = COLOR_QTE

	-- Difficulté : à cheval sur le bord haut du panneau (visible aussi en mode réduit)
	local difficulty = DifficultyBadge.new(panel, 104, 22, 4)
	difficulty.frame.AnchorPoint = Vector2.new(0.5, 0.5)
	difficulty.frame.Position = UDim2.new(0.5, 0, 0, -10) -- annule la marge intérieure

	-- Jauge de capture
	local gauge = Instance.new("Frame")
	gauge.Name = "Gauge"
	gauge.Position = UDim2.fromOffset(0, 48)
	gauge.Size = UDim2.new(1, 0, 0, 22)
	gauge.BackgroundColor3 = Theme.COLORS.PANEL_DARK
	gauge.Parent = panel
	corner(gauge, UDim.new(0, 8))
	Theme.outline(gauge)
	local gaugeScale = Instance.new("UIScale")
	gaugeScale.Parent = gauge
	local gaugeFill = Instance.new("Frame")
	gaugeFill.Name = "Fill"
	gaugeFill.Size = UDim2.fromScale(0.3, 1)
	gaugeFill.BackgroundColor3 = COLOR_GAUGE
	gaugeFill.BorderSizePixel = 0
	gaugeFill.Parent = gauge
	corner(gaugeFill, UDim.new(0, 8))
	Theme.bevel(gaugeFill) -- la couleur reste dans BackgroundColor3
	local pausedLabel = label(gauge, "Paused", Theme.FONT_TITLE)
	pausedLabel.Size = UDim2.fromScale(1, 1)
	pausedLabel.Text = ":pause: PAUSED"
	pausedLabel.ZIndex = 3
	pausedLabel.Visible = false

	local hintLabel = label(panel, "Hint", Theme.FONT_BOLD)
	hintLabel.Position = UDim2.fromOffset(0, 80)
	hintLabel.Size = UDim2.new(1, 0, 0, 20)
	hintLabel.TextColor3 = Theme.COLORS.MUTED

	-- Bouton tactile (mobile / tablette, phase Reel)
	local touchButton = Instance.new("TextButton")
	touchButton.Name = "PullButton"
	touchButton.BackgroundColor3 = COLOR_GAUGE
	touchButton.Text = "PULL"
	touchButton.Font = Theme.FONT_TITLE
	touchButton.TextSize = 28
	touchButton.TextColor3 = Color3.new(1, 1, 1)
	touchButton.Visible = false
	touchButton.Parent = gui
	Theme.round(touchButton)
	Theme.outline(touchButton, nil, 4)
	Theme.stroke(touchButton, 2.5)
	Theme.bevel(touchButton) -- calque à taille fixe : pas de UIPadding, le texte a sa propre taille
	Theme.pressEffect(touchButton)
	-- Sous le pouce, à la place de LANCER
	TouchLayout.onChanged(function()
		TouchLayout.place(touchButton, "Pull")
		touchButton.TextSize = if TouchLayout.isPhone() then 26 else 34
	end)
	-- QTE : en-tête, bulle et cercle de temps
	local qteHeader = label(gui, "QteHeader", Theme.FONT_TITLE)
	qteHeader.AnchorPoint = Vector2.new(0.5, 0)
	qteHeader.Position = UDim2.fromScale(0.5, 0.12)
	qteHeader.TextColor3 = COLOR_QTE
	qteHeader.Visible = false

	local bubble = Instance.new("TextButton")
	bubble.Name = "QteBubble"
	bubble.AnchorPoint = Vector2.new(0.5, 0.5)
	bubble.BackgroundColor3 = Theme.COLORS.PANEL
	bubble.Font = Theme.FONT_TITLE
	bubble.TextScaled = true
	bubble.TextColor3 = Color3.new(1, 1, 1)
	bubble.AutoButtonColor = false
	bubble.Visible = false
	bubble.Parent = gui
	-- Bulle arrondie ; le contour prend la couleur du QTE
	local bubbleCorner = corner(bubble, UDim.new(0, 22))
	Theme.textOutline(bubble)
	local bubbleStroke = Instance.new("UIStroke")
	bubbleStroke.Color = COLOR_QTE
	bubbleStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	bubbleStroke.Parent = bubble
	local bubbleScale = Instance.new("UIScale")
	bubbleScale.Parent = bubble
	-- Touche en relief : reflet et tranche, comme les autres boutons (KeyCap)
	local bubbleText = Instance.new("UITextSizeConstraint")
	bubbleText.Parent = bubble
	Theme.bevel(bubble)
	local bubbleEdge, bubbleEdgeStroke = KeyCap.edge(bubble)

	-- Cadre qui se referme autour de la bulle : quand il touche la bulle, c'est trop tard.
	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.BackgroundTransparency = 1
	ring.Visible = false
	ring.Parent = gui
	local ringCorner = corner(ring, UDim.new(0, 22))
	local ringStroke = Instance.new("UIStroke")
	ringStroke.Color = COLOR_QTE
	ringStroke.Parent = ring
	-- Tout suit la taille de la bulle
	TouchLayout.onChanged(function()
		local size = bubbleSize()
		local ratio = size / BUBBLE_SIZE
		bubble.Size = UDim2.fromOffset(size, size)
		bubbleText.MaxTextSize = math.floor(56 * ratio)
		bubbleEdge.Position = UDim2.fromOffset(0, 9 * ratio)
		bubbleEdgeStroke.Thickness = 5 * ratio
		bubbleCorner.CornerRadius = UDim.new(0, 22 * ratio)
		for _, layer in { bubbleEdge, bubble:FindFirstChild("Gloss") } do
			local layerCorner = layer:FindFirstChildOfClass("UICorner")
			if layerCorner then
				layerCorner.CornerRadius = UDim.new(0, 22 * ratio)
			end
		end
		ringCorner.CornerRadius = UDim.new(0, 22 * ratio)
		bubbleStroke.Thickness = 5 * ratio
		ringStroke.Thickness = 4 * ratio
		qteHeader.Size = UDim2.new(0.5, 0, 0, 40 * ratio)
	end)

	-- Bandeau de résultat
	local banner = label(gui, "ResultBanner", Theme.FONT_TITLE)
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.Position = UDim2.fromScale(0.5, 0.32)
	banner.Size = UDim2.new(0.6, 0, 0, 70)
	banner.Visible = false
	local bannerScale = Instance.new("UIScale")
	bannerScale.Parent = banner
	local bannerStroke = banner:FindFirstChildOfClass("UIStroke") :: UIStroke
	bannerStroke.Thickness = 4

	-- Bulle de tutoriel (première capture / premier QTE de la session)
	local tutorial = label(gui, "Tutorial", Theme.FONT_BOLD)
	tutorial.AnchorPoint = Vector2.new(0.5, 1)
	tutorial.Position = UDim2.new(0.5, 0, 1, -210)
	tutorial.Size = UDim2.new(0.5, 0, 0, 56)
	tutorial.BackgroundColor3 = Color3.fromRGB(238, 242, 255)
	tutorial.BackgroundTransparency = 0.05
	tutorial.TextColor3 = Color3.fromRGB(26, 32, 60)
	local tutorialStroke = tutorial:FindFirstChild("TextOutline")
	if tutorialStroke then
		tutorialStroke:Destroy() -- texte sombre sur fond clair
	end
	tutorial.Visible = false
	corner(tutorial, UDim.new(0, 16))
	Theme.outline(tutorial)
	local tutorialPadding = Instance.new("UIPadding")
	tutorialPadding.PaddingLeft = UDim.new(0, 12)
	tutorialPadding.PaddingRight = UDim.new(0, 12)
	tutorialPadding.PaddingTop = UDim.new(0, 8)
	tutorialPadding.PaddingBottom = UDim.new(0, 8)
	tutorialPadding.Parent = tutorial
	local tutorialConstraint = Instance.new("UISizeConstraint")
	tutorialConstraint.MinSize = Vector2.new(280, 56)
	tutorialConstraint.Parent = tutorial

	gui.Parent = playerGui
	elements = {
		gui = gui,
		panel = panel,
		panelSize = sizeConstraint,
		gauge = gauge,
		panelScale = panelScale,
		panelStroke = panelStroke,
		nameLabel = nameLabel,
		rarityLabel = rarityLabel,
		timerLabel = timerLabel,
		streakLabel = streakLabel,
		difficulty = difficulty,
		gaugeFill = gaugeFill,
		gaugeScale = gaugeScale,
		pausedLabel = pausedLabel,
		hintLabel = hintLabel,
		touchButton = touchButton,
		bubble = bubble,
		bubbleScale = bubbleScale,
		ring = ring,
		ringStroke = ringStroke,
		qteHeader = qteHeader,
		banner = banner,
		bannerScale = bannerScale,
		bannerStroke = bannerStroke,
		tutorial = tutorial,
		tutorialSize = tutorialConstraint,
	}
	TouchLayout.onChanged(function()
		CaptureGui.setCompact(isCompact)
	end)
end

-- Panneau réduit (nom, temps, jauge) au bord de l'écran, pour laisser voir la scène de capture. L'en-tête des QTE et le
-- tutoriel donnent alors la consigne ; la rareté reste lisible sur le contour.
function CaptureGui.setCompact(compact: boolean)
	isCompact = compact
	local e = elements
	if e == nil then
		return
	end
	local height = if compact then 62 else 124
	-- En tactile, la case du grappin n'est pas dessous : le panneau descend au bord (ou au-dessus de TIRER)
	local touch = TouchLayout.isTouch()
	local margin = if touch then TouchLayout.bottomMargin(0, 270, { "Pull" }) elseif compact then 14 else 70
	e.panel.Position = UDim2.new(0.5, 0, 1, -margin)
	e.panel.Size = UDim2.new(if compact then 0.26 elseif touch then 0.38 else 0.42, 0, 0, height)
	e.panelSize.MinSize = Vector2.new(if compact then 230 else 280, height)
	e.panelSize.MaxSize = Vector2.new(if compact then 340 else 520, height)
	e.gauge.Position = UDim2.fromOffset(0, if compact then 26 else 48)
	e.gauge.Size = UDim2.new(1, 0, 0, if compact then 16 else 22)
	e.nameLabel.Size = UDim2.new(0.65, 0, 0, if compact then 20 else 24)
	e.timerLabel.Size = UDim2.new(0.35, 0, 0, if compact then 20 else 22)
	e.rarityLabel.Visible = not compact
	e.streakLabel.Visible = not compact
	e.hintLabel.Visible = not compact
	e.tutorial.Position = UDim2.new(0.5, 0, 1, -margin - (if compact then 76 else 140))
	e.tutorial.Size = UDim2.new(if compact then 0.4 else 0.5, 0, 0, if compact then 40 else 56)
	e.tutorialSize.MinSize = Vector2.new(280, if compact then 40 else 56)
	-- Téléphone : dans la bande des boutons de Roblox, sinon l'aide cache la touche du QTE
	local center, rise = TouchLayout.headerPlace(PHONE_TIP_SIZE.X, 0.7)
	if center and TouchLayout.isPhone() then
		e.tutorial.Position = UDim2.fromOffset(center, 6 - rise + PHONE_TIP_SIZE.Y)
		e.tutorial.Size = UDim2.fromOffset(PHONE_TIP_SIZE.X, PHONE_TIP_SIZE.Y)
		e.tutorialSize.MinSize = Vector2.zero
	end
end

function CaptureGui.getTouchButton(): TextButton?
	local e = elements
	return if e then e.touchButton else nil
end

function CaptureGui.getBubble(): TextButton?
	local e = elements
	return if e then e.bubble else nil
end

local function hideQte(e: Elements)
	e.bubble.Visible = false
	e.ring.Visible = false
	e.qteHeader.Visible = false
end

function CaptureGui.show(displayName: string, rarityId: string, touch: boolean, streak: number, levelId: string)
	local e = elements
	if e == nil then
		return
	end
	isTouch = touch
	shownPhase = "Reel"
	local rarity = RarityConfig.get(rarityId)
	e.nameLabel.Text = displayName
	e.rarityLabel.Text = rarity.displayName
	e.rarityLabel.TextColor3 = Theme.readable(rarity.color)
	e.streakLabel.Text = if streak > 0 then `Streak: {streak}` else ""
	e.panelStroke.Color = Theme.readable(rarity.color)
	e.pausedLabel.Visible = false
	e.touchButton.Visible = touch
	e.hintLabel.Text = if touch then "Tap PULL fast!" else "Click fast to fill the gauge!"
	hideQte(e)

	e.difficulty.set(CaptureConfig.getLevel(levelId), true)
	e.panel.Visible = true
	e.panelScale.Scale = 0.6
	TweenService
		:Create(e.panelScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
end

function CaptureGui.update(gauge: number, phase: string, timeLeft: number)
	local e = elements
	if e == nil then
		return
	end
	e.gaugeFill.Size = UDim2.fromScale(math.clamp(gauge, 0, 1), 1)
	e.gaugeFill.BackgroundColor3 = if gauge < 0.2 then COLOR_GAUGE_LOW else COLOR_GAUGE
	e.timerLabel.Text = `{math.ceil(timeLeft)}s`

	if phase ~= shownPhase then
		shownPhase = phase
		local paused = phase ~= "Reel"
		e.pausedLabel.Visible = paused
		e.touchButton.Visible = isTouch and not paused
		if phase == "Final" then
			e.pausedLabel.Text = ":star: GAUGE FULL :star:"
			e.gaugeFill.BackgroundColor3 = COLOR_FINAL
			e.hintLabel.Text = "Final push! Nail the last QTE to capture it"
		elseif phase == "Qte" then
			e.pausedLabel.Text = ":pause: PAUSED"
			e.hintLabel.Text = if isTouch
				then "It's resisting! Tap the bubbles in time"
				else "It's resisting! Press the keys in time"
		else
			hideQte(e)
			e.hintLabel.Text = if isTouch then "Tap PULL fast!" else "Click fast to fill the gauge!"
		end
		if paused then
			e.panelScale.Scale = 1.08
			TweenService:Create(e.panelScale, TweenInfo.new(0.3, Enum.EasingStyle.Elastic), { Scale = 1 }):Play()
		end
	end
	if phase == "Final" then
		e.gaugeFill.BackgroundColor3 = COLOR_FINAL
	end
end

-- Grand texte bref au centre (« PARFAIT ! », « Raté… »).
function CaptureGui.flash(text: string, color: Color3)
	local e = elements
	if e == nil then
		return
	end
	local l = flashLabel
	if l == nil then
		l = label(e.gui, "Flash", Theme.FONT_TITLE)
		assert(l, "Flash label")
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Position = UDim2.fromScale(0.5, 0.22)
		l.Size = UDim2.new(0.4, 0, 0, 56)
		local scaleObject = Instance.new("UIScale")
		scaleObject.Parent = l
		flashLabel = l
	end
	local flash = l :: TextLabel
	local scaleObject = flash:FindFirstChildOfClass("UIScale")
	flash.Text = text
	flash.TextColor3 = color
	flash.TextTransparency = 0
	flash.Visible = true
	if scaleObject then
		scaleObject.Scale = 0.5
		TweenService
			:Create(scaleObject, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
			:Play()
	end
	flashToken += 1
	local token = flashToken
	task.delay(0.9, function()
		if token == flashToken then
			flash.Visible = false
		end
	end)
end

-- Retour immédiat à chaque clic (avant même la réponse du serveur).
function CaptureGui.pulse()
	local e = elements
	if e == nil then
		return
	end
	e.gaugeScale.Scale = 1.06
	TweenService:Create(e.gaugeScale, TweenInfo.new(0.12), { Scale = 1 }):Play()
end

-- Affiche une touche du QTE. keyText : touche à afficher (« Q », « X »…) ou « ! » en tactile.
function CaptureGui.showPrompt(
	x: number,
	y: number,
	keyText: string,
	index: number,
	count: number,
	final: boolean,
	touch: boolean
)
	local e = elements
	if e == nil then
		return
	end
	isTouch = touch -- l'appareil a pu changer depuis l'accroche (souris puis doigt)
	local accent = if final then COLOR_FINAL else COLOR_QTE
	e.qteHeader.Text = if final then `FINAL PUSH! {index}/{count}` else `RESISTANCE! {index}/{count}`
	e.qteHeader.TextColor3 = accent
	local bubbleStroke = e.bubble:FindFirstChildOfClass("UIStroke")
	if bubbleStroke then
		bubbleStroke.Color = accent
	end
	e.qteHeader.Visible = true

	e.bubble.Position = UDim2.fromScale(x, y)
	e.bubble.Text = keyText
	e.bubble.BackgroundColor3 = Theme.COLORS.PANEL
	e.bubble.Active = isTouch -- en tactile, on touche la bulle ; au clavier / manette, on presse la touche
	e.bubble.Visible = true
	e.bubbleScale.Scale = 0.4
	TweenService
		:Create(e.bubbleScale, TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()

	e.ring.Position = UDim2.fromScale(x, y)
	CaptureGui.setRing(0)
	e.ringStroke.Color = accent
	e.ring.Visible = true
end

-- Cercle de temps : 0 = grand ouvert, 1 = refermé sur la bulle. Piloté image par image (Modules/PromptTimer), pas par un
-- tween : un tween lancé pendant une image figée arrive directement à la fin.
function CaptureGui.setRing(progress: number)
	local e = elements
	if e == nil then
		return
	end
	local size = bubbleSize() * (RING_OPEN + (1 - RING_OPEN) * progress)
	e.ring.Size = UDim2.fromOffset(size, size)
end

-- Réponse envoyée : le cercle s'arrête et la bulle réagit sans attendre le serveur (sinon la touche semble ignorée).
function CaptureGui.promptAnswered()
	local e = elements
	if e == nil then
		return
	end
	e.ring.Visible = false
	e.bubbleScale.Scale = 0.88
end

-- Retour visuel d'une touche : vert = réussie, rouge = ratée.
function CaptureGui.promptResult(success: boolean)
	local e = elements
	if e == nil then
		return
	end
	e.ring.Visible = false
	e.bubble.Active = false
	e.bubble.BackgroundColor3 = if success then COLOR_SUCCESS else COLOR_FAIL
	e.bubble.Text = if success then ":check_light:" else ":cross_light:"
	e.bubbleScale.Scale = if success then 1.25 else 0.85
	TweenService:Create(e.bubbleScale, TweenInfo.new(0.2), { Scale = 1 }):Play()
	if not success then
		e.panelScale.Scale = 0.95
		TweenService:Create(e.panelScale, TweenInfo.new(0.25, Enum.EasingStyle.Elastic), { Scale = 1 }):Play()
	end
end

function CaptureGui.showTutorial(text: string, duration: number)
	local e = elements
	if e == nil then
		return
	end
	tutorialToken += 1
	local token = tutorialToken
	e.tutorial.Text = text
	e.tutorial.Visible = true
	task.delay(duration, function()
		if token == tutorialToken then
			e.tutorial.Visible = false
		end
	end)
end

function CaptureGui.hide(result: string, displayName: string, rarityId: string, streak: number, perfectStreak: number)
	local e = elements
	if e == nil then
		return
	end
	e.panel.Visible = false
	e.touchButton.Visible = false
	e.tutorial.Visible = false
	hideQte(e)
	if result == "Cancelled" then
		return
	end

	local rarity = RarityConfig.get(rarityId)
	local captured = result == "Captured"
	local text = if captured then `Captured: {displayName}!` else `{displayName} escaped…`
	local lines = 1
	if captured and perfectStreak >= 1 then
		local percent = math.round(EconomyConfig.getPerfectBonus(perfectStreak) * 100)
		text ..= `\nPerfect capture! +{percent}%`
		lines += 1
	end
	if captured and streak >= 2 then
		text ..= `\nStreak x{streak}!`
		lines += 1
	end
	e.banner.Text = text
	e.banner.Size = UDim2.new(0.6, 0, 0, 30 + 40 * lines)
	e.banner.TextColor3 = if captured then Theme.readable(rarity.color) else COLOR_FAIL
	e.banner.TextTransparency = 0
	e.bannerStroke.Transparency = 0
	e.banner.Visible = true
	e.bannerScale.Scale = if captured then 0.3 else 1.2
	TweenService:Create(
		e.bannerScale,
		TweenInfo.new(0.35, if captured then Enum.EasingStyle.Back else Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Scale = 1 }
	):Play()

	bannerToken += 1
	local token = bannerToken
	task.delay(1.8, function()
		if token ~= bannerToken then
			return
		end
		local info = TweenInfo.new(0.4)
		TweenService:Create(e.bannerStroke, info, { Transparency = 1 }):Play()
		local fade = TweenService:Create(e.banner, info, { TextTransparency = 1 })
		fade:Play()
		fade.Completed:Wait()
		if token == bannerToken then
			e.banner.Visible = false
		end
	end)
end

return CaptureGui
