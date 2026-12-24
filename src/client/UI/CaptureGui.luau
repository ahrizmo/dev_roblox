--!strict
-- CaptureGui : interface du mini-jeu de capture (construite en code).
-- - Panneau : nom et rareté du monstre, jauge, temps restant, consigne, série en cours.
-- - QTE : bulle avec la touche à presser et un cercle qui se referme ; retour réussi / raté.
-- - Bouton TIRER (tactile, phase Reel), bandeau de résultat, bulles de tutoriel.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Theme = require(script.Parent.Theme)

local COLOR_PANEL = Theme.COLORS.BG
local COLOR_GAUGE = Color3.fromRGB(90, 220, 140)
local COLOR_GAUGE_LOW = Color3.fromRGB(240, 90, 80)
local COLOR_QTE = Color3.fromRGB(255, 200, 60)
local COLOR_SUCCESS = Color3.fromRGB(90, 230, 120)
local COLOR_FAIL = Color3.fromRGB(235, 80, 80)
local COLOR_FINAL = Color3.fromRGB(255, 120, 230)
local BUBBLE_SIZE = 96

local CaptureGui = {}

type Elements = {
	gui: ScreenGui,
	panel: Frame,
	panelScale: UIScale,
	panelStroke: UIStroke,
	nameLabel: TextLabel,
	rarityLabel: TextLabel,
	timerLabel: TextLabel,
	streakLabel: TextLabel,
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
	tutorial: TextLabel,
}

local elements: Elements? = nil
local isTouch = false
local bannerToken = 0
local tutorialToken = 0
local ringTween: Tween? = nil
local shownPhase = "Reel"
local flashLabel: TextLabel? = nil
local flashToken = 0

local function corner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

local function label(parent: Instance, name: string, font: Enum.Font): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Font = font
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextScaled = true
	Theme.textOutline(l, 0.15)
	l.Parent = parent
	return l
end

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
	panel.BackgroundColor3 = COLOR_PANEL
	panel.BackgroundTransparency = 0.05
	panel.Visible = false
	panel.Parent = gui
	corner(panel, UDim.new(0, Theme.CORNER))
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

	-- Jauge de capture
	local gauge = Instance.new("Frame")
	gauge.Name = "Gauge"
	gauge.Position = UDim2.fromOffset(0, 48)
	gauge.Size = UDim2.new(1, 0, 0, 22)
	gauge.BackgroundColor3 = Theme.COLORS.PANEL_DARK
	gauge.Parent = panel
	corner(gauge, UDim.new(0, 2))
	Theme.outline(gauge)
	local gaugeScale = Instance.new("UIScale")
	gaugeScale.Parent = gauge
	local gaugeFill = Instance.new("Frame")
	gaugeFill.Name = "Fill"
	gaugeFill.Size = UDim2.fromScale(0.3, 1)
	gaugeFill.BackgroundColor3 = COLOR_GAUGE
	gaugeFill.BorderSizePixel = 0
	gaugeFill.Parent = gauge
	-- Relief dur : reflet en haut, ombre en bas
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.25, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.251, Color3.fromRGB(215, 215, 215)),
		ColorSequenceKeypoint.new(0.75, Color3.fromRGB(215, 215, 215)),
		ColorSequenceKeypoint.new(0.751, Color3.fromRGB(150, 150, 150)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 150, 150)),
	})
	gradient.Rotation = 90
	gradient.Parent = gaugeFill
	-- Graduations : jauge découpée en blocs (style voxel)
	for i = 1, 9 do
		local tick = Instance.new("Frame")
		tick.BackgroundColor3 = Theme.COLORS.OUTLINE
		tick.BackgroundTransparency = 0.35
		tick.BorderSizePixel = 0
		tick.AnchorPoint = Vector2.new(0.5, 0)
		tick.Position = UDim2.fromScale(i / 10, 0)
		tick.Size = UDim2.new(0, 2, 1, 0)
		tick.Parent = gauge
	end
	local pausedLabel = label(gauge, "Paused", Theme.FONT_TITLE)
	pausedLabel.Size = UDim2.fromScale(1, 1)
	pausedLabel.Text = "⏸ EN PAUSE"
	pausedLabel.ZIndex = 2
	pausedLabel.Visible = false

	local hintLabel = label(panel, "Hint", Theme.FONT_BOLD)
	hintLabel.Position = UDim2.fromOffset(0, 80)
	hintLabel.Size = UDim2.new(1, 0, 0, 20)
	hintLabel.TextColor3 = Theme.COLORS.MUTED

	-- Bouton tactile (mobile / tablette, phase Reel)
	local touchButton = Instance.new("TextButton")
	touchButton.Name = "PullButton"
	touchButton.AnchorPoint = Vector2.new(1, 1)
	touchButton.Position = UDim2.new(1, -30, 1, -170)
	touchButton.Size = UDim2.fromOffset(110, 110)
	touchButton.BackgroundColor3 = COLOR_GAUGE
	touchButton.Text = "TIRER"
	touchButton.Font = Theme.FONT_TITLE
	touchButton.TextScaled = true
	touchButton.TextColor3 = Color3.new(1, 1, 1)
	touchButton.Visible = false
	touchButton.Parent = gui
	corner(touchButton, UDim.new(0, Theme.CORNER + 2))
	Theme.outline(touchButton, nil, 4)
	Theme.textOutline(touchButton)
	Theme.pressEffect(touchButton)
	local buttonPadding = Instance.new("UIPadding")
	buttonPadding.PaddingLeft = UDim.new(0, 18)
	buttonPadding.PaddingRight = UDim.new(0, 18)
	buttonPadding.Parent = touchButton

	-- QTE : en-tête, bulle et cercle de temps
	local qteHeader = label(gui, "QteHeader", Theme.FONT_TITLE)
	qteHeader.AnchorPoint = Vector2.new(0.5, 0)
	qteHeader.Position = UDim2.fromScale(0.5, 0.12)
	qteHeader.Size = UDim2.new(0.5, 0, 0, 40)
	qteHeader.TextColor3 = COLOR_QTE
	qteHeader.Visible = false

	local bubble = Instance.new("TextButton")
	bubble.Name = "QteBubble"
	bubble.AnchorPoint = Vector2.new(0.5, 0.5)
	bubble.Size = UDim2.fromOffset(BUBBLE_SIZE, BUBBLE_SIZE)
	bubble.BackgroundColor3 = Theme.COLORS.BG
	bubble.Font = Theme.FONT_TITLE
	bubble.TextScaled = true
	bubble.TextColor3 = Color3.new(1, 1, 1)
	bubble.AutoButtonColor = false
	bubble.Visible = false
	bubble.Parent = gui
	-- Bulle carrée (voxel) ; le contour prend la couleur du QTE
	corner(bubble, UDim.new(0, Theme.CORNER + 2))
	Theme.textOutline(bubble)
	local bubbleStroke = Instance.new("UIStroke")
	bubbleStroke.Color = COLOR_QTE
	bubbleStroke.Thickness = 5
	bubbleStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	bubbleStroke.LineJoinMode = Enum.LineJoinMode.Miter
	bubbleStroke.Parent = bubble
	local bubbleScale = Instance.new("UIScale")
	bubbleScale.Parent = bubble
	local bubblePadding = Instance.new("UIPadding")
	bubblePadding.PaddingTop = UDim.new(0, 20)
	bubblePadding.PaddingBottom = UDim.new(0, 20)
	bubblePadding.Parent = bubble

	-- Cadre qui se referme autour de la bulle : quand il touche la bulle, c'est trop tard.
	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.BackgroundTransparency = 1
	ring.Visible = false
	ring.Parent = gui
	corner(ring, UDim.new(0, Theme.CORNER))
	local ringStroke = Instance.new("UIStroke")
	ringStroke.Color = COLOR_QTE
	ringStroke.Thickness = 4
	ringStroke.LineJoinMode = Enum.LineJoinMode.Miter
	ringStroke.Parent = ring

	-- Bandeau de résultat
	local banner = label(gui, "ResultBanner", Theme.FONT_TITLE)
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.Position = UDim2.fromScale(0.5, 0.32)
	banner.Size = UDim2.new(0.6, 0, 0, 70)
	banner.Visible = false
	local bannerScale = Instance.new("UIScale")
	bannerScale.Parent = banner

	-- Bulle de tutoriel (première capture / premier QTE de la session)
	local tutorial = label(gui, "Tutorial", Theme.FONT_BOLD)
	tutorial.AnchorPoint = Vector2.new(0.5, 1)
	tutorial.Position = UDim2.new(0.5, 0, 1, -210)
	tutorial.Size = UDim2.new(0.5, 0, 0, 56)
	tutorial.BackgroundColor3 = Color3.fromRGB(255, 245, 210)
	tutorial.BackgroundTransparency = 0.05
	tutorial.TextColor3 = Color3.fromRGB(40, 35, 20)
	tutorial.TextStrokeTransparency = 1 -- texte sombre sur fond clair
	tutorial.Visible = false
	corner(tutorial, UDim.new(0, Theme.CORNER))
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
		panelScale = panelScale,
		panelStroke = panelStroke,
		nameLabel = nameLabel,
		rarityLabel = rarityLabel,
		timerLabel = timerLabel,
		streakLabel = streakLabel,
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
		tutorial = tutorial,
	}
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
	if ringTween then
		ringTween:Cancel()
		ringTween = nil
	end
end

function CaptureGui.show(displayName: string, rarityId: string, touch: boolean, streak: number)
	local e = elements
	if e == nil then
		return
	end
	isTouch = touch
	shownPhase = "Reel"
	local rarity = RarityConfig.get(rarityId)
	e.nameLabel.Text = displayName
	e.rarityLabel.Text = rarity.displayName
	e.rarityLabel.TextColor3 = rarity.color
	e.streakLabel.Text = if streak > 0 then `Série : {streak}` else ""
	e.panelStroke.Color = rarity.color
	e.panelStroke.Transparency = 0.2
	e.pausedLabel.Visible = false
	e.touchButton.Visible = touch
	e.hintLabel.Text = if touch then "Appuie vite sur TIRER !" else "Clique vite pour remplir la jauge !"
	hideQte(e)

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
	e.timerLabel.Text = `{math.ceil(timeLeft)} s`

	if phase ~= shownPhase then
		shownPhase = phase
		local paused = phase ~= "Reel"
		e.pausedLabel.Visible = paused
		e.touchButton.Visible = isTouch and not paused
		if phase == "Final" then
			e.pausedLabel.Text = "★ JAUGE PLEINE ★"
			e.gaugeFill.BackgroundColor3 = COLOR_FINAL
			e.hintLabel.Text = "Dernier effort ! Réussis le QTE final pour le capturer"
		elseif phase == "Qte" then
			e.pausedLabel.Text = "⏸ EN PAUSE"
			e.hintLabel.Text = if isTouch
				then "Il résiste ! Touche les bulles à temps"
				else "Il résiste ! Appuie sur les touches à temps"
		else
			hideQte(e)
			e.hintLabel.Text = if isTouch then "Appuie vite sur TIRER !" else "Clique vite pour remplir la jauge !"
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
		l.TextStrokeTransparency = 0.2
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
	window: number,
	keyText: string,
	index: number,
	count: number,
	final: boolean
)
	local e = elements
	if e == nil then
		return
	end
	local accent = if final then COLOR_FINAL else COLOR_QTE
	e.qteHeader.Text = if final then `DERNIER EFFORT ! {index}/{count}` else `RÉSISTANCE ! {index}/{count}`
	e.qteHeader.TextColor3 = accent
	local bubbleStroke = e.bubble:FindFirstChildOfClass("UIStroke")
	if bubbleStroke then
		bubbleStroke.Color = accent
	end
	e.qteHeader.Visible = true

	e.bubble.Position = UDim2.fromScale(x, y)
	e.bubble.Text = keyText
	e.bubble.BackgroundColor3 = Theme.COLORS.BG
	e.bubble.Active = isTouch -- en tactile, on touche la bulle ; au clavier / manette, on presse la touche
	e.bubble.Visible = true
	e.bubbleScale.Scale = 0.4
	TweenService
		:Create(e.bubbleScale, TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()

	if ringTween then
		ringTween:Cancel()
	end
	e.ring.Position = UDim2.fromScale(x, y)
	e.ring.Size = UDim2.fromOffset(BUBBLE_SIZE * 2.2, BUBBLE_SIZE * 2.2)
	e.ringStroke.Color = accent
	e.ring.Visible = true
	local tween = TweenService:Create(
		e.ring,
		TweenInfo.new(window, Enum.EasingStyle.Linear),
		{ Size = UDim2.fromOffset(BUBBLE_SIZE, BUBBLE_SIZE) }
	)
	ringTween = tween
	tween:Play()
end

-- Retour visuel d'une touche : vert = réussie, rouge = ratée.
function CaptureGui.promptResult(success: boolean)
	local e = elements
	if e == nil then
		return
	end
	if ringTween then
		ringTween:Cancel()
		ringTween = nil
	end
	e.ring.Visible = false
	e.bubble.Active = false
	e.bubble.BackgroundColor3 = if success then COLOR_SUCCESS else COLOR_FAIL
	e.bubble.Text = if success then "✓" else "✗"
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

function CaptureGui.hide(result: string, displayName: string, rarityId: string, streak: number)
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
	local text = if captured then `Capturé : {displayName} !` else `{displayName} s'est échappé…`
	if captured and streak >= 2 then
		text ..= `\nSérie x{streak} !`
	end
	e.banner.Text = text
	e.banner.Size = UDim2.new(0.6, 0, 0, if captured and streak >= 2 then 110 else 70)
	e.banner.TextColor3 = if captured then rarity.color else COLOR_FAIL
	e.banner.TextTransparency = 0
	e.banner.TextStrokeTransparency = 0.2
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
		local fade =
			TweenService:Create(e.banner, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 })
		fade:Play()
		fade.Completed:Wait()
		if token == bannerToken then
			e.banner.Visible = false
		end
	end)
end

return CaptureGui
