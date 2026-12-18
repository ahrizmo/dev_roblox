--!strict
-- CaptureGui : interface du mini-jeu de capture (construite en code).
-- Affiche le nom et la rareté du monstre, la jauge, la barre de résistance (zone + curseur),
-- le temps restant, une consigne adaptée à l'appareil, un bouton tactile, et le résultat final.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)

local COLOR_PANEL = Color3.fromRGB(18, 20, 30)
local COLOR_GAUGE = Color3.fromRGB(90, 220, 140)
local COLOR_GAUGE_LOW = Color3.fromRGB(240, 90, 80)
local COLOR_ZONE = Color3.fromRGB(90, 220, 140)
local COLOR_STRUGGLE = Color3.fromRGB(255, 120, 70)
local COLOR_ESCAPED = Color3.fromRGB(235, 80, 80)

local CaptureGui = {}

type Elements = {
	gui: ScreenGui,
	panel: Frame,
	panelScale: UIScale,
	panelStroke: UIStroke,
	nameLabel: TextLabel,
	rarityLabel: TextLabel,
	timerLabel: TextLabel,
	gaugeFill: Frame,
	gaugeScale: UIScale,
	struggleBar: Frame,
	zone: Frame,
	marker: Frame,
	hintLabel: TextLabel,
	touchButton: TextButton,
	banner: TextLabel,
	bannerScale: UIScale,
}

local elements: Elements? = nil
local isTouch = false
local currentPhase = ""
local bannerToken = 0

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
	gui.Enabled = true

	-- Panneau principal
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Position = UDim2.new(0.5, 0, 1, -70)
	panel.Size = UDim2.new(0.42, 0, 0, 150)
	panel.BackgroundColor3 = COLOR_PANEL
	panel.BackgroundTransparency = 0.15
	panel.Visible = false
	panel.Parent = gui
	corner(panel, UDim.new(0, 14))
	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(280, 150)
	sizeConstraint.MaxSize = Vector2.new(520, 150)
	sizeConstraint.Parent = panel
	local panelStroke = Instance.new("UIStroke")
	panelStroke.Thickness = 2
	panelStroke.Color = Color3.new(1, 1, 1)
	panelStroke.Transparency = 0.6
	panelStroke.Parent = panel
	local panelScale = Instance.new("UIScale")
	panelScale.Parent = panel
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 14)
	padding.PaddingRight = UDim.new(0, 14)
	padding.PaddingTop = UDim.new(0, 10)
	padding.PaddingBottom = UDim.new(0, 10)
	padding.Parent = panel

	local nameLabel = label(panel, "MonsterName", Enum.Font.GothamBlack)
	nameLabel.Size = UDim2.new(0.7, 0, 0, 24)
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left

	local rarityLabel = label(panel, "Rarity", Enum.Font.GothamBold)
	rarityLabel.Position = UDim2.fromOffset(0, 24)
	rarityLabel.Size = UDim2.new(0.7, 0, 0, 16)
	rarityLabel.TextXAlignment = Enum.TextXAlignment.Left

	local timerLabel = label(panel, "Timer", Enum.Font.GothamBold)
	timerLabel.AnchorPoint = Vector2.new(1, 0)
	timerLabel.Position = UDim2.fromScale(1, 0)
	timerLabel.Size = UDim2.new(0.3, 0, 0, 22)
	timerLabel.TextXAlignment = Enum.TextXAlignment.Right

	-- Jauge de capture
	local gauge = Instance.new("Frame")
	gauge.Name = "Gauge"
	gauge.Position = UDim2.fromOffset(0, 48)
	gauge.Size = UDim2.new(1, 0, 0, 22)
	gauge.BackgroundColor3 = Color3.fromRGB(40, 44, 60)
	gauge.Parent = panel
	corner(gauge, UDim.new(1, 0))
	local gaugeScale = Instance.new("UIScale")
	gaugeScale.Parent = gauge
	local gaugeFill = Instance.new("Frame")
	gaugeFill.Name = "Fill"
	gaugeFill.Size = UDim2.fromScale(0.3, 1)
	gaugeFill.BackgroundColor3 = COLOR_GAUGE
	gaugeFill.Parent = gauge
	corner(gaugeFill, UDim.new(1, 0))
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 200))
	gradient.Rotation = 90
	gradient.Parent = gaugeFill

	-- Barre de résistance (visible seulement pendant la phase Struggle)
	local struggleBar = Instance.new("Frame")
	struggleBar.Name = "StruggleBar"
	struggleBar.Position = UDim2.fromOffset(0, 80)
	struggleBar.Size = UDim2.new(1, 0, 0, 22)
	struggleBar.BackgroundColor3 = Color3.fromRGB(40, 44, 60)
	struggleBar.Visible = false
	struggleBar.ClipsDescendants = true
	struggleBar.Parent = panel
	corner(struggleBar, UDim.new(0, 6))
	local zone = Instance.new("Frame")
	zone.Name = "Zone"
	zone.Size = UDim2.fromScale(0.3, 1)
	zone.BackgroundColor3 = COLOR_ZONE
	zone.BackgroundTransparency = 0.35
	zone.Parent = struggleBar
	corner(zone, UDim.new(0, 6))
	local marker = Instance.new("Frame")
	marker.Name = "Marker"
	marker.AnchorPoint = Vector2.new(0.5, 0)
	marker.Size = UDim2.new(0, 6, 1, 0)
	marker.BackgroundColor3 = Color3.new(1, 1, 1)
	marker.ZIndex = 2
	marker.Parent = struggleBar
	corner(marker, UDim.new(1, 0))

	local hintLabel = label(panel, "Hint", Enum.Font.GothamMedium)
	hintLabel.Position = UDim2.fromOffset(0, 108)
	hintLabel.Size = UDim2.new(1, 0, 0, 20)
	hintLabel.TextColor3 = Color3.fromRGB(220, 225, 235)

	-- Bouton tactile (mobile / tablette)
	local touchButton = Instance.new("TextButton")
	touchButton.Name = "PullButton"
	touchButton.AnchorPoint = Vector2.new(1, 1)
	touchButton.Position = UDim2.new(1, -30, 1, -170)
	touchButton.Size = UDim2.fromOffset(110, 110)
	touchButton.BackgroundColor3 = COLOR_GAUGE
	touchButton.Text = "TIRER"
	touchButton.Font = Enum.Font.GothamBlack
	touchButton.TextScaled = true
	touchButton.TextColor3 = Color3.new(1, 1, 1)
	touchButton.AutoButtonColor = true
	touchButton.Visible = false
	touchButton.Parent = gui
	corner(touchButton, UDim.new(1, 0))
	local buttonPadding = Instance.new("UIPadding")
	buttonPadding.PaddingLeft = UDim.new(0, 18)
	buttonPadding.PaddingRight = UDim.new(0, 18)
	buttonPadding.Parent = touchButton

	-- Bandeau de résultat
	local banner = label(gui, "ResultBanner", Enum.Font.GothamBlack)
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.Position = UDim2.fromScale(0.5, 0.35)
	banner.Size = UDim2.new(0.6, 0, 0, 70)
	banner.TextStrokeTransparency = 0.2
	banner.Visible = false
	local bannerScale = Instance.new("UIScale")
	bannerScale.Parent = banner

	gui.Parent = playerGui
	elements = {
		gui = gui,
		panel = panel,
		panelScale = panelScale,
		panelStroke = panelStroke,
		nameLabel = nameLabel,
		rarityLabel = rarityLabel,
		timerLabel = timerLabel,
		gaugeFill = gaugeFill,
		gaugeScale = gaugeScale,
		struggleBar = struggleBar,
		zone = zone,
		marker = marker,
		hintLabel = hintLabel,
		touchButton = touchButton,
		banner = banner,
		bannerScale = bannerScale,
	}
end

function CaptureGui.getTouchButton(): TextButton?
	local e = elements
	return if e then e.touchButton else nil
end

local function setHint(phase: string)
	local e = elements
	if e == nil then
		return
	end
	if phase == "Struggle" then
		e.hintLabel.Text = if isTouch
			then "Il résiste ! Maintiens TIRER pour garder le curseur dans la zone"
			else "Il résiste ! Maintiens le clic pour garder le curseur dans la zone"
	else
		e.hintLabel.Text = if isTouch then "Appuie vite sur TIRER !" else "Clique vite pour remplir la jauge !"
	end
end

function CaptureGui.show(displayName: string, rarityId: string, zoneWidth: number, touch: boolean)
	local e = elements
	if e == nil then
		return
	end
	isTouch = touch
	currentPhase = "Reel"
	local rarity = RarityConfig.get(rarityId)
	e.nameLabel.Text = displayName
	e.rarityLabel.Text = rarity.displayName
	e.rarityLabel.TextColor3 = rarity.color
	e.zone.Size = UDim2.fromScale(zoneWidth, 1)
	e.struggleBar.Visible = false
	e.panelStroke.Color = rarity.color
	e.panelStroke.Transparency = 0.2
	e.touchButton.Visible = touch
	setHint("Reel")

	e.panel.Visible = true
	e.panelScale.Scale = 0.6
	TweenService
		:Create(e.panelScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
end

function CaptureGui.update(gauge: number, phase: string, zone: number, marker: number, timeLeft: number)
	local e = elements
	if e == nil then
		return
	end
	e.gaugeFill.Size = UDim2.fromScale(math.clamp(gauge, 0, 1), 1)
	e.gaugeFill.BackgroundColor3 = if gauge < 0.2 then COLOR_GAUGE_LOW else COLOR_GAUGE
	e.timerLabel.Text = `{math.ceil(timeLeft)} s`

	local width = e.zone.Size.X.Scale
	e.zone.Position = UDim2.fromScale(math.clamp(zone - width / 2, 0, 1 - width), 0)
	e.marker.Position = UDim2.fromScale(math.clamp(marker, 0, 1), 0)
	local inside = math.abs(marker - zone) <= width / 2
	e.zone.BackgroundColor3 = if inside then COLOR_ZONE else COLOR_STRUGGLE

	if phase ~= currentPhase then
		currentPhase = phase
		local struggling = phase == "Struggle"
		e.struggleBar.Visible = struggling
		setHint(phase)
		if struggling then
			-- Effet de résistance : le panneau tressaille
			e.panelScale.Scale = 1.08
			TweenService:Create(e.panelScale, TweenInfo.new(0.3, Enum.EasingStyle.Elastic), { Scale = 1 }):Play()
		end
	end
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

function CaptureGui.hide(result: string, displayName: string, rarityId: string)
	local e = elements
	if e == nil then
		return
	end
	e.panel.Visible = false
	e.touchButton.Visible = false
	if result == "Cancelled" then
		return
	end

	local rarity = RarityConfig.get(rarityId)
	local captured = result == "Captured"
	e.banner.Text = if captured then `Capturé : {displayName} !` else `{displayName} s'est échappé…`
	e.banner.TextColor3 = if captured then rarity.color else COLOR_ESCAPED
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
