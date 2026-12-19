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

local COLOR_BG = Color3.fromRGB(22, 24, 36)
local COLOR_CARD = Color3.fromRGB(34, 37, 54)
local COLOR_TEXT = Color3.fromRGB(235, 238, 245)
local COLOR_MUTED = Color3.fromRGB(150, 155, 175)
local COLOR_BUTTON = Color3.fromRGB(80, 140, 255)

Window.COLOR_MUTED = COLOR_MUTED
Window.COLOR_TEXT = COLOR_TEXT

local screen: ScreenGui? = nil
local frame: Frame? = nil
local titleLabel: TextLabel? = nil
local content: ScrollingFrame? = nil
local toastHolder: Frame? = nil
local currentId: string? = nil
local onClose: (() -> ())? = nil

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

function Window.label(parent: Instance, text: string, size: number, color: Color3?, bold: boolean?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.new(1, 0, 0, size + 4)
	l.Font = if bold then Enum.Font.GothamBold else Enum.Font.GothamMedium
	l.TextSize = size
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
	b.Size = UDim2.new(1, 0, 0, 34)
	b.BackgroundColor3 = if spec.enabled then (spec.color or COLOR_BUTTON) else Color3.fromRGB(60, 63, 80)
	b.AutoButtonColor = spec.enabled
	b.Font = Enum.Font.GothamBold
	b.TextSize = 15
	b.TextColor3 = if spec.enabled then Color3.new(1, 1, 1) else COLOR_MUTED
	b.Text = spec.text
	b.Parent = parent
	corner(b, 8)
	local callback = spec.onClick
	if spec.enabled and callback then
		b.Activated:Connect(function()
			callback()
		end)
	end
	return b
end

-- Carte de taille fixe avec liseré de couleur ; ses enfants s'empilent verticalement.
function Window.card(parent: Instance, accent: Color3, height: number, dimmed: boolean?): Frame
	local c = Instance.new("Frame")
	c.Size = UDim2.fromOffset(230, height)
	c.BackgroundColor3 = COLOR_CARD
	c.BackgroundTransparency = if dimmed then 0.4 else 0
	c.Parent = parent
	corner(c, 12)
	local stroke = Instance.new("UIStroke")
	stroke.Color = accent
	stroke.Thickness = 2
	stroke.Transparency = if dimmed then 0.6 else 0
	stroke.Parent = c
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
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
	layout.CellPadding = UDim2.fromOffset(10, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = g
	return g
end

function Window.mount(playerGui: PlayerGui)
	local gui = Instance.new("ScreenGui")
	gui.Name = "Menus"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	gui.IgnoreGuiInset = false

	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(0.8, 0.78)
	f.BackgroundColor3 = COLOR_BG
	f.Visible = false
	f.Parent = gui
	corner(f, 16)
	local constraint = Instance.new("UISizeConstraint")
	constraint.MaxSize = Vector2.new(820, 600)
	constraint.Parent = f
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(90, 95, 130)
	stroke.Thickness = 2
	stroke.Parent = f

	local title = Window.label(f, "", 22, COLOR_TEXT, true)
	title.Position = UDim2.fromOffset(18, 12)
	title.Size = UDim2.new(1, -80, 0, 30)

	local close = Instance.new("TextButton")
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -10, 0, 10)
	close.Size = UDim2.fromOffset(40, 40)
	close.BackgroundColor3 = Color3.fromRGB(200, 70, 80)
	close.Text = "✕"
	close.Font = Enum.Font.GothamBlack
	close.TextSize = 20
	close.TextColor3 = Color3.new(1, 1, 1)
	close.Parent = f
	corner(close, 10)
	close.Activated:Connect(function()
		Window.close()
	end)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Position = UDim2.fromOffset(14, 58)
	scroll.Size = UDim2.new(1, -28, 1, -70)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 8
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.Parent = f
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
	toastList.Padding = UDim.new(0, 6)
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
	local t = Instance.new("TextLabel")
	t.Size = UDim2.new(1, 0, 0, 38)
	t.BackgroundColor3 = COLOR_BG
	t.BackgroundTransparency = 0.1
	t.Font = Enum.Font.GothamBold
	t.TextSize = 17
	t.TextColor3 = color or COLOR_TEXT
	t.TextWrapped = true
	t.Text = text
	t.Parent = holder
	corner(t, 10)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or COLOR_MUTED
	stroke.Thickness = 2
	stroke.Parent = t
	task.delay(duration or 3.5, function()
		local fade = TweenService:Create(t, TweenInfo.new(0.4), { TextTransparency = 1, BackgroundTransparency = 1 })
		fade:Play()
		stroke.Transparency = 1
		fade.Completed:Wait()
		t:Destroy()
	end)
end

return Window
