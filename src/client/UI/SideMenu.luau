--!strict
-- SideMenu : navigation du HUD, à gauche de l'écran.
-- - un bouton principal, toujours visible, qui déplie ou replie la liste des menus ;
-- - des boutons indépendants (« Test », Studio uniquement) à sa droite, sans lien avec la liste.
-- Ne fait qu'afficher : l'ouverture des fenêtres reste dans MenuController (`Callbacks`).

local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Theme = require(script.Parent.Theme)

local SideMenu = {}

export type Item = {
	id: string,
	icon: string,
	name: string,
	color: Color3, -- fond de l'icône
	standalone: boolean, -- bouton à part, hors de la liste
	wip: boolean, -- en travaux : bouton grisé avec une étiquette, la liste reste ouverte au clic
}
export type Callbacks = {
	select: (id: string) -> (), -- bouton de la liste
	toggleStandalone: (id: string) -> (), -- bouton indépendant
	opening: () -> (), -- la liste va s'ouvrir
	click: () -> (), -- son de clic
}

type Row = { holder: Frame, scale: UIScale, glow: UIStroke, target: UDim2, token: number }

local LEFT, TOP = 16, 12
local ROW_GAP = 7
local COLUMN_GAP = 8
-- Tailles à la souris et au doigt (l'interface est réduite jusqu'à 70 % sur téléphone : Theme.autoScale)
local SIZES = table.freeze({
	mouse = table.freeze({ main = 62, standalone = 46, row = 46, width = 162 }),
	touch = table.freeze({ main = 68, standalone = 62, row = 60, width = 180 }),
})
local BOTTOM_MARGIN = 76 -- PV de la base (champ de bataille), en bas à gauche
local SLIDE = 26 -- décalage de départ des boutons
local STAGGER = 0.03
local COLOR_GLOW = Color3.fromRGB(90, 190, 255)
local COLOR_TEST = Color3.fromRGB(110, 230, 170)

local screen: ScreenGui? = nil
local window: GuiObject? = nil
local callbacks: Callbacks? = nil
local mainButton: TextButton? = nil
local mainGlow: UIStroke? = nil
local bars: { Frame } = {}
local items: { Item } = {}
local rows: { Row } = {}
local standalones: { Frame } = {}
local opened = false

local function tween(instance: Instance, duration: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(instance, TweenInfo.new(duration, style or Enum.EasingStyle.Quad), goal):Play()
end

-- Bouton à cadre métallique : grossit et s'éclaire au survol (ou à la sélection à la manette), s'enfonce au clic.
local function metalButton(holder: Frame, radius: number, glowColor: Color3): (TextButton, Frame, UIStroke)
	local button = Instance.new("TextButton")
	button.Name = "Button"
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.fromScale(0.5, 0.5)
	button.Size = UDim2.fromScale(1, 1)
	button.AutoButtonColor = false
	button.Text = ""
	button.Parent = holder
	local inner, glow = Theme.metal(button, radius, glowColor)
	local shine = Instance.new("Frame")
	shine.Name = "Shine"
	shine.Size = UDim2.fromScale(1, 1)
	shine.BackgroundColor3 = glowColor
	shine.BackgroundTransparency = 1
	shine.Parent = inner
	Theme.corner(shine, radius - 3)

	local scale = Instance.new("UIScale")
	scale.Parent = button
	local function highlight(on: boolean)
		tween(scale, 0.12, { Scale = if on then 1.05 else 1 })
		tween(shine, 0.12, { BackgroundTransparency = if on then 0.78 else 1 })
		tween(glow, 0.12, { Thickness = if on then 3 else 1.5 })
	end
	button.MouseEnter:Connect(function()
		highlight(true)
	end)
	button.MouseLeave:Connect(function()
		highlight(false)
	end)
	button.SelectionGained:Connect(function()
		highlight(true)
	end)
	button.SelectionLost:Connect(function()
		highlight(false)
	end)
	button.MouseButton1Down:Connect(function()
		tween(scale, 0.06, { Scale = 0.92 })
	end)
	button.MouseButton1Up:Connect(function()
		-- Au doigt, MouseLeave peut ne jamais arriver : retour à la taille normale ici
		tween(scale, 0.12, { Scale = 1 })
	end)
	return button, inner, glow
end

local function holderFrame(name: string, position: UDim2, size: Vector2, zIndex: number): Frame
	local holder = Instance.new("Frame")
	holder.Name = name
	holder.BackgroundTransparency = 1
	holder.Position = position
	holder.Size = UDim2.fromOffset(size.X, size.Y)
	holder.ZIndex = zIndex
	holder.Parent = screen
	return holder
end

local function covered(object: GuiObject): boolean
	local w = window
	if w == nil or not w.Visible then
		return false
	end
	local a, b = object.AbsolutePosition, w.AbsolutePosition
	local aEnd, bEnd = a + object.AbsoluteSize, b + w.AbsoluteSize
	return a.X < bEnd.X and aEnd.X > b.X and a.Y < bEnd.Y and aEnd.Y > b.Y
end

-- Petit écran : ce qui passerait sous la fenêtre ouverte s'efface, puis revient (l'état de la liste ne change pas).
-- Le bouton principal, lui, reste toujours visible.
local function refreshCovered()
	for _, holder in standalones do
		holder.Visible = not covered(holder)
	end
	if opened then
		for _, row in rows do
			row.holder.Visible = not covered(row.holder)
		end
	end
end

local function drawMainIcon(animated: boolean)
	local duration = if animated then 0.18 else 0
	for index, bar in bars do
		local middle = index == 2
		tween(bar, duration, {
			Position = UDim2.new(0.5, 0, 0.5, if opened then 0 else (index - 2) * 12),
			Rotation = if not opened or middle then 0 elseif index == 1 then 45 else -45,
			Size = UDim2.fromOffset(if opened and middle then 0 else 32, 7),
		})
		local outline = bar:FindFirstChild("Outline")
		if middle and outline and outline:IsA("UIStroke") then
			outline.Enabled = not opened -- sinon un point reste visible au centre de la croix
		end
	end
	if mainGlow then
		tween(mainGlow, duration, { Color = if opened then Theme.COLORS.ACCENT else COLOR_GLOW })
	end
end

local function showRow(row: Row, index: number)
	row.token += 1
	local token = row.token
	row.scale.Scale = 0
	row.holder.Position = row.target - UDim2.fromOffset(SLIDE, 0)
	row.holder.Visible = true
	task.delay((index - 1) * STAGGER, function()
		if row.token == token then
			tween(row.scale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
			tween(row.holder, 0.2, { Position = row.target })
		end
	end)
end

local function hideRow(row: Row, index: number)
	row.token += 1
	local token = row.token
	task.delay((#rows - index) * STAGGER * 0.6, function()
		if row.token ~= token then
			return
		end
		tween(row.scale, 0.12, { Scale = 0 })
		tween(row.holder, 0.12, { Position = row.target - UDim2.fromOffset(SLIDE, 0) })
		task.wait(0.13)
		if row.token == token then
			row.holder.Visible = false
		end
	end)
end

function SideMenu.isOpen(): boolean
	return opened
end

function SideMenu.setOpen(open: boolean)
	if open == opened then
		return
	end
	opened = open
	drawMainIcon(true)
	for index, row in rows do
		if open then
			showRow(row, index)
		else
			hideRow(row, index)
		end
	end
	if open then
		refreshCovered()
	end
end

local function addIcon(parent: Frame, item: Item, size: number)
	local tile = Instance.new("Frame")
	tile.Name = "Tile"
	tile.AnchorPoint = Vector2.new(0, 0.5)
	tile.Position = UDim2.new(0, 4, 0.5, 0)
	tile.Size = UDim2.fromOffset(size, size)
	tile.BackgroundColor3 = if item.wip then item.color:Lerp(Theme.COLORS.DISABLED, 0.65) else item.color
	tile.ZIndex = 2
	tile.Parent = parent
	Theme.corner(tile, 8)
	Theme.outline(tile, nil, 1.5)
	Theme.bevel(tile)
	local icon = Theme.icon(tile, item.icon, size - 4)
	icon.Position = UDim2.fromOffset(2, 2)
	icon.ZIndex = 3
end

-- Étiquette orange qui dépasse du coin haut droit du bouton
local function addWipBadge(button: GuiObject)
	local badge = Instance.new("TextLabel")
	badge.Name = "WipBadge"
	badge.AnchorPoint = Vector2.new(1, 0)
	badge.Position = UDim2.new(1, 5, 0, -5)
	badge.Size = UDim2.fromOffset(40, 19)
	badge.Rotation = 6
	badge.BackgroundColor3 = Theme.COLORS.ORANGE
	badge.Font = Theme.FONT_BOLD
	badge.TextSize = 14
	badge.TextColor3 = Theme.COLORS.TEXT
	badge.Text = "WIP"
	badge.ZIndex = 5
	badge.Parent = button
	Theme.corner(badge, 6)
	Theme.outline(badge, nil, 2)
	Theme.stroke(badge, 1.5)
end

local function buildRow(item: Item, target: UDim2, width: number, height: number)
	local holder = holderFrame(item.id, target, Vector2.new(width, height), 0)
	holder.Visible = opened
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local button, inner, glow = metalButton(holder, 13, Theme.COLORS.RIM)
	addIcon(inner, item, height - 14)
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Position = UDim2.fromOffset(height - 2, 0)
	text.Size = UDim2.new(1, -(height + 2), 1, 0)
	text.Font = Theme.FONT_BOLD
	text.TextSize = 18
	text.TextColor3 = if item.wip then Theme.COLORS.MUTED else Theme.COLORS.TEXT
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.Text = item.name
	text.ZIndex = 3
	text.Parent = inner
	Theme.stroke(text, 1.8)
	if item.wip then
		addWipBadge(button)
	end
	table.insert(rows, { holder = holder, scale = scale, glow = glow, target = target, token = 0 })
	button.Activated:Connect(function()
		local c = callbacks
		if c == nil or not opened then
			return -- second clic pendant la fermeture
		end
		c.click()
		if item.wip then
			c.select(item.id)
			return
		end
		-- Éclat doré du bouton choisi pendant que la liste se replie
		glow.Color = Theme.COLORS.ACCENT
		glow.Thickness = 4
		task.delay(0.35, function()
			glow.Color = Theme.COLORS.RIM
			glow.Thickness = 1.5
		end)
		SideMenu.setOpen(false)
		c.select(item.id)
	end)
end

local function buildStandalone(item: Item, position: UDim2, size: number)
	local holder = holderFrame(item.id, position, Vector2.new(size, size), 0)
	local button, inner = metalButton(holder, 13, COLOR_TEST)
	local icon = Theme.icon(inner, item.icon, math.floor(size * 0.74))
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.ZIndex = 3
	table.insert(standalones, holder)
	button.Activated:Connect(function()
		local c = callbacks
		if c then
			c.click()
			c.toggleStandalone(item.id)
		end
	end)
end

-- Reconstruit les boutons pour la taille d'écran et le type de commande actuels.
local function layout()
	local gui, main = screen, mainButton
	if gui == nil or main == nil then
		return
	end
	for _, row in rows do
		row.token += 1
		row.holder:Destroy()
	end
	for _, holder in standalones do
		holder:Destroy()
	end
	table.clear(rows)
	table.clear(standalones)

	local size = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then SIZES.touch else SIZES.mouse
	local holder = main.Parent :: Frame
	holder.Size = UDim2.fromOffset(size.main, size.main)

	local listed: { Item } = {}
	local x = LEFT + size.main + 14
	for _, item in items do
		if item.standalone then
			buildStandalone(item, UDim2.fromOffset(x, TOP + (size.main - size.standalone) / 2), size.standalone)
			x += size.standalone + 10
		else
			table.insert(listed, item)
		end
	end

	-- Une colonne si la hauteur suffit, sinon deux (téléphone tenu à l'horizontale)
	local uiScale = gui:FindFirstChildOfClass("UIScale")
	local camera = Workspace.CurrentCamera
	local viewportHeight = if camera then camera.ViewportSize.Y else 700
	local free = (viewportHeight - GuiService.TopbarInset.Height) / (if uiScale then uiScale.Scale else 1)
	local top = TOP + size.main + 12
	local step = size.row + ROW_GAP
	local perColumn = if top + #listed * step + BOTTOM_MARGIN <= free then #listed else math.ceil(#listed / 2)
	for index, item in listed do
		local column = (index - 1) // math.max(1, perColumn)
		local line = (index - 1) % math.max(1, perColumn)
		buildRow(
			item,
			UDim2.fromOffset(LEFT + column * (size.width + COLUMN_GAP), top + line * step),
			size.width,
			size.row
		)
	end
	refreshCovered()
end

-- Boutons à afficher, déjà triés.
function SideMenu.setItems(newItems: { Item })
	items = newItems
	layout()
end

function SideMenu.mount(gui: ScreenGui, c: Callbacks)
	screen = gui
	callbacks = c
	-- Au-dessus de la fenêtre (ZIndex 1) : jamais caché
	local holder = holderFrame("MainMenu", UDim2.fromOffset(LEFT, TOP), Vector2.new(62, 62), 5)
	local button, inner, glow = metalButton(holder, 16, COLOR_GLOW)
	mainButton = button
	mainGlow = glow
	for _ = 1, 3 do
		local bar = Instance.new("Frame")
		bar.Name = "Bar"
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.BackgroundColor3 = Theme.COLORS.ACCENT
		bar.ZIndex = 3
		bar.Parent = inner
		Theme.round(bar)
		Theme.outline(bar, nil, 2)
		table.insert(bars, bar)
	end
	drawMainIcon(false)
	button.Activated:Connect(function()
		c.click()
		-- Liste ouverte mais cachée par une fenêtre (petit écran) : la montrer, au lieu de fermer une liste invisible
		local hidden = opened and #rows > 0 and covered(rows[1].holder)
		if hidden or not opened then
			c.opening()
		end
		SideMenu.setOpen(hidden or not opened)
	end)

	local found = gui:FindFirstChild("Window")
	if found and found:IsA("GuiObject") then
		window = found
		for _, property in { "Visible", "AbsolutePosition", "AbsoluteSize" } do
			found:GetPropertyChangedSignal(property):Connect(refreshCovered)
		end
	end
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			task.defer(layout) -- après la mise à jour de Theme.autoScale
		end)
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout)
end

return SideMenu
