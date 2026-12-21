--!strict
-- Window : petite boîte à outils d'interface construite en code (fenêtre modale, cartes, boutons, notifications).
-- Une seule fenêtre ouverte à la fois. Pensé pour PC et tactile (grandes cibles, défilement).

local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Window = {}

export type Button = {
	text: string,
	enabled: boolean,
	color: Color3?,
	onClick: (() -> ())?,
}

local Theme = require(script.Parent.Theme)

local COLORS = Theme.COLORS
local COLOR_TEXT = COLORS.TEXT
local COLOR_MUTED = COLORS.MUTED

Window.COLOR_MUTED = COLOR_MUTED
Window.COLOR_TEXT = COLOR_TEXT

local HEADER_HEIGHT = 54

local screen: ScreenGui? = nil
local frame: Frame? = nil
local titleLabel: TextLabel? = nil
local content: ScrollingFrame? = nil
local toastHolder: Frame? = nil
local currentId: string? = nil
local onClose: (() -> ())? = nil

function Window.label(parent: Instance, text: string, size: number, color: Color3?, bold: boolean?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.new(1, 0, 0, size + 4)
	l.Font = if bold then Theme.FONT_BOLD else Theme.FONT_BODY
	l.TextSize = size + 1 -- Builder Sans est un peu plus petite que Gotham à taille égale
	l.TextColor3 = color or COLOR_TEXT
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextWrapped = true
	l.RichText = true
	l.Text = text
	l.Parent = parent
	return l
end

function Window.button(parent: Instance, spec: Button): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, 0, 0, 36)
	b.BackgroundColor3 = if spec.enabled then (spec.color or COLORS.BLUE) else COLORS.DISABLED
	b.AutoButtonColor = spec.enabled
	b.Font = Theme.FONT_BOLD
	b.TextSize = 17
	b.TextColor3 = if spec.enabled then COLOR_TEXT else COLOR_MUTED
	b.Text = spec.text
	b.Parent = parent
	Theme.corner(b)
	Theme.outline(b)
	Theme.bevel(b)
	if spec.enabled then
		Theme.textOutline(b, 0.4)
		Theme.pressEffect(b)
	end
	local callback = spec.onClick
	if spec.enabled and callback then
		b.Activated:Connect(function()
			callback()
		end)
	end
	return b
end

-- Barre de progression graduée (missions, paliers d'événement) : creux sombre, remplissage coloré, texte centré.
function Window.progressBar(parent: Instance, fraction: number, color: Color3, text: string): Frame
	local back = Instance.new("Frame")
	back.Size = UDim2.new(1, 0, 0, 22)
	back.BackgroundColor3 = COLORS.PANEL_DARK
	back.Parent = parent
	Theme.corner(back)
	Theme.outline(back, nil, 2)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Parent = back
	Theme.corner(fill)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Theme.FONT_BOLD
	label.TextSize = 15
	label.TextColor3 = COLOR_TEXT
	label.Text = text
	label.ZIndex = 2
	label.Parent = back
	Theme.textOutline(label, 0.2)
	return back
end

-- Carte de taille fixe : bloc avec bandeau de couleur (rareté) en haut ; ses enfants s'empilent verticalement.
function Window.card(parent: Instance, accent: Color3, height: number, dimmed: boolean?): Frame
	local c = Instance.new("Frame")
	c.Size = UDim2.fromOffset(230, height)
	c.BackgroundTransparency = if dimmed then 0.45 else 0
	c.Parent = parent
	Theme.paintBlock(c, COLORS.PANEL, height, if dimmed then Theme.darken(accent, 0.4) else accent, 8)
	Theme.corner(c)
	local stroke = Theme.outline(c)
	stroke.Transparency = if dimmed then 0.5 else 0
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.PaddingTop = UDim.new(0, 14)
	padding.PaddingBottom = UDim.new(0, 10)
	padding.Parent = c
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 3)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = c
	return c
end

-- Grille de cartes (hauteur automatique), à placer dans le contenu de la fenêtre.
function Window.grid(parent: Instance, cardHeight: number): Frame
	local g = Instance.new("Frame")
	g.BackgroundTransparency = 1
	g.Size = UDim2.fromScale(1, 0)
	g.AutomaticSize = Enum.AutomaticSize.Y
	g.Parent = parent
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(230, cardHeight)
	layout.CellPadding = UDim2.fromOffset(12, 12)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = g
	-- Marge pour que le contour épais des blocs ne soit pas coupé par le défilement
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 4)
	padding.PaddingTop = UDim.new(0, 4)
	padding.PaddingBottom = UDim.new(0, 4)
	padding.Parent = g
	return g
end

function Window.mount(playerGui: PlayerGui)
	local gui = Instance.new("ScreenGui")
	gui.Name = "Menus"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- Conteneur transparent : porte la taille, l'animation d'ouverture, l'ombre et le corps de la fenêtre
	local f = Instance.new("Frame")
	f.Name = "Window"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(0.8, 0.78)
	f.BackgroundTransparency = 1
	f.Visible = false
	f.Parent = gui
	local constraint = Instance.new("UISizeConstraint")
	constraint.MaxSize = Vector2.new(820, 600)
	constraint.Parent = f

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.Size = UDim2.new(1, -Theme.SHADOW, 1, -Theme.SHADOW)
	body.BackgroundColor3 = COLORS.BG
	body.ZIndex = 2
	body.Parent = f
	Theme.corner(body)
	Theme.outline(body, nil, 4)
	Theme.shadowFor(body)

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, HEADER_HEIGHT)
	header.Parent = body
	Theme.paintBlock(header, COLORS.PANEL, HEADER_HEIGHT)
	Theme.corner(header)

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromOffset(18, 0)
	title.Size = UDim2.new(1, -90, 1, -Theme.LIP)
	title.Font = Theme.FONT_TITLE
	title.TextSize = 22
	title.TextColor3 = COLORS.ACCENT
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.Text = ""
	title.Parent = header
	Theme.textOutline(title)

	local close = Instance.new("TextButton")
	close.AnchorPoint = Vector2.new(1, 0.5)
	close.Position = UDim2.new(1, -10, 0.5, -2)
	close.Size = UDim2.fromOffset(38, 38)
	close.BackgroundColor3 = COLORS.RED
	close.Text = "X"
	close.Font = Theme.FONT_TITLE
	close.TextSize = 16
	close.TextColor3 = COLOR_TEXT
	close.Parent = header
	Theme.corner(close)
	Theme.outline(close)
	Theme.bevel(close)
	Theme.textOutline(close)
	Theme.pressEffect(close)
	close.Activated:Connect(function()
		Window.close()
	end)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Position = UDim2.fromOffset(14, HEADER_HEIGHT + 10)
	scroll.Size = UDim2.new(1, -28, 1, -(HEADER_HEIGHT + 20))
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 10
	scroll.ScrollBarImageColor3 = COLORS.ACCENT
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.Parent = body
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 10)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = scroll

	local toasts = Instance.new("Frame")
	toasts.AnchorPoint = Vector2.new(0.5, 0)
	toasts.Position = UDim2.new(0.5, 0, 0, 60)
	toasts.Size = UDim2.new(0.5, 0, 0, 200)
	toasts.BackgroundTransparency = 1
	toasts.Parent = gui
	local toastList = Instance.new("UIListLayout")
	toastList.Padding = UDim.new(0, 8)
	toastList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	toastList.Parent = toasts

	-- Petits écrans (téléphones) : tout le menu est réduit proportionnellement, sans descendre sous 70 %
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = gui
	local function rescale()
		local camera = Workspace.CurrentCamera
		if camera == nil then
			return
		end
		local viewport = camera.ViewportSize
		uiScale.Scale = math.clamp(math.min(viewport.X / 1100, viewport.Y / 620), 0.7, 1)
	end
	rescale()
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	end

	gui.Parent = playerGui
	screen = gui
	frame = f
	titleLabel = title
	content = scroll
	toastHolder = toasts
end

-- Ouvre (ou remplace) la fenêtre `id` et renvoie la zone de contenu vidée.
function Window.open(id: string, title: string, closed: (() -> ())?): ScrollingFrame?
	local f, scroll, t = frame, content, titleLabel
	if f == nil or scroll == nil or t == nil then
		return nil
	end
	if currentId ~= id and onClose then
		onClose()
	end
	currentId = id
	onClose = closed
	t.Text = title
	Window.clear()
	if not f.Visible then
		f.Visible = true
		local scale = f:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
		scale.Parent = f
		scale.Scale = 0.85
		TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	return scroll
end

function Window.clear()
	local scroll = content
	if scroll == nil then
		return
	end
	for _, child in scroll:GetChildren() do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
end

function Window.isOpen(id: string): boolean
	local f = frame
	return f ~= nil and f.Visible and currentId == id
end

function Window.close()
	local f = frame
	if f then
		f.Visible = false
	end
	local callback = onClose
	currentId = nil
	onClose = nil
	if callback then
		callback()
	end
end

function Window.getScreen(): ScreenGui?
	return screen
end

-- Notification en haut de l'écran pendant `duration` secondes.
function Window.toast(text: string, color: Color3?, duration: number?)
	local holder = toastHolder
	if holder == nil then
		return
	end
	local accent = color or COLORS.ACCENT
	local t = Instance.new("TextLabel")
	t.Size = UDim2.new(1, 0, 0, 42)
	t.BackgroundColor3 = COLORS.BG
	t.Font = Theme.FONT_BOLD
	t.TextSize = 19
	t.TextColor3 = accent
	t.TextWrapped = true
	t.Text = text
	t.Parent = holder
	Theme.corner(t)
	local stroke = Theme.outline(t)
	Theme.bevel(t)
	Theme.textOutline(t, 0.3)
	-- Liseré de couleur à gauche (même couleur que le texte)
	local strip = Instance.new("Frame")
	strip.Name = "Strip"
	strip.BackgroundColor3 = accent
	strip.BorderSizePixel = 0
	strip.Size = UDim2.new(0, 8, 1, 0)
	strip.Parent = t
	Theme.corner(strip)
	-- Arrivée : petit rebond
	local pop = Instance.new("UIScale")
	pop.Scale = 0.6
	pop.Parent = t
	TweenService:Create(pop, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(duration or 3.5, function()
		local fade = TweenService:Create(t, TweenInfo.new(0.4), { TextTransparency = 1, BackgroundTransparency = 1 })
		fade:Play()
		stroke.Transparency = 1
		t.TextStrokeTransparency = 1
		for _, child in t:GetChildren() do
			if child:IsA("Frame") then
				child.Visible = false
			end
		end
		fade.Completed:Wait()
		t:Destroy()
	end)
end

return Window
