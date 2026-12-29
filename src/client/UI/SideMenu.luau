--!strict
-- SideMenu : navigation du HUD, à gauche de l'écran.
-- - PC et manette : la liste des menus est toujours affichée, sans bouton pour la déplier ;
-- - tactile : un bouton principal déplie ou replie la liste, une grille de grosses tuiles (icône au-dessus du nom) ;
--   toucher à côté la referme ;
-- - des boutons indépendants (« Hub », « Base », « Quêtes », et « Test » dans Studio) en haut, sans lien avec la liste.
-- - le bouton mis en valeur (`featured` : la Boutique) est doré, avec un reflet qui passe ; au doigt, il sort de la liste
--   repliée et rejoint la rangée du haut, toujours visible.
-- Ne fait qu'afficher : l'ouverture des fenêtres reste dans MenuController (`Callbacks`).

local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local GuideArrow = require(script.Parent.GuideArrow)
local QualityManager = require(script.Parent.Parent.Effects.QualityManager)
local Theme = require(script.Parent.Theme)
local TouchLayout = require(script.Parent.TouchLayout)

local SideMenu = {}

export type Item = {
	id: string,
	icon: string,
	name: string,
	color: Color3, -- fond de l'icône
	standalone: boolean, -- bouton à part, hors de la liste
	featured: boolean, -- bouton doré mis en valeur
	wip: boolean, -- en travaux : bouton grisé avec une étiquette, la liste reste ouverte au clic
}
export type Callbacks = {
	select: (id: string) -> (), -- bouton de la liste
	toggle: (id: string) -> (), -- bouton toujours visible : ouvre la fenêtre, ou la referme
	opening: () -> (), -- la liste va s'ouvrir
	click: () -> (), -- son de clic
}

type Row = { holder: Frame, scale: UIScale, glow: UIStroke, target: UDim2, token: number }

local LEFT, TOP = 16, 12
local ROW_GAP = 7
local COLUMN_GAP = 8
-- Tailles à la souris et au doigt (l'interface est réduite jusqu'à 70 % sur téléphone : Theme.autoScale)
local SIZES = table.freeze({
	mouse = table.freeze({ standalone = 46, row = 46, width = 162 }),
	touch = table.freeze({ standalone = 62, row = 92, width = 112 }),
})
local MAIN_SIZE = 68 -- bouton principal (tactile seulement)
local TOUCH_COLUMNS = 4
local BOTTOM_MARGIN = 76 -- PV de la base (champ de bataille), en bas à gauche
local SLIDE = 26 -- décalage de départ des boutons
local STAGGER = 0.03
local COLOR_GLOW = Color3.fromRGB(90, 190, 255)
-- Bouton mis en valeur
local FEATURED_TOP = Color3.fromRGB(255, 214, 64)
local FEATURED_BOTTOM = Color3.fromRGB(240, 128, 20)
local FEATURED_RIM = Color3.fromRGB(255, 246, 190)
local FEATURED_EXTRA = 14 -- un peu plus large que les autres
-- Largeur gardée à droite de la rangée du haut (pièces, carte d'objectif). Si la rangée n'y tient pas (téléphone tenu à la
-- verticale), le bouton mis en valeur passe sous le bouton principal, à gauche du bandeau de combat (x = 76, BattleHud).
local ROW_RESERVE = 270
local FEATURED_LEFT = 8
local SWEEP_PERIOD = 5 -- secondes entre deux reflets : visible sans harceler
local SWEEP_TIME = 0.8
local COLOR_TEST = Color3.fromRGB(110, 230, 170)

local screen: ScreenGui? = nil
local window: GuiObject? = nil
local callbacks: Callbacks? = nil
local mainButton: TextButton? = nil
local mainGlow: UIStroke? = nil
local catcher: TextButton? = nil -- tactile, liste ouverte : toucher ailleurs la referme
local bars: { Frame } = {}
local items: { Item } = {}
local rows: { Row } = {}
local standalones: { Frame } = {}
local badges: { [string]: number } = {} -- récompenses à réclamer, par bouton indépendant
local badgeLabels: { [string]: TextLabel } = {}
local tags: { [string]: string } = {} -- étiquette rouge (« −20% ») d'un bouton mis en valeur
local tagLabels: { [string]: TextLabel } = {}
local featured: { sweep: UIGradient, icon: ImageLabel }? = nil -- bouton mis en valeur actuellement construit
local opened = false
local pinned = false -- PC et manette : liste toujours affichée
local hidden = false -- capture en cours : aucun bouton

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
-- Le bouton principal (tactile), lui, reste visible, sauf sur téléphone.
local function refreshCovered()
	for _, holder in standalones do
		holder.Visible = not hidden and not covered(holder)
	end
	-- Téléphone : la fenêtre remplit l'écran, sa croix suffit
	local main = mainButton and mainButton.Parent
	if main and main:IsA("GuiObject") then
		main.Visible = not pinned and not hidden and not (TouchLayout.isPhone() and covered(main))
	end
	if pinned or opened then
		for _, row in rows do
			row.holder.Visible = not hidden and not covered(row.holder)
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
	if open == opened or (open and (hidden or pinned)) then
		return
	end
	opened = open
	if catcher then
		catcher.Visible = open and TouchLayout.isTouch()
	end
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

-- Masque tous les boutons pendant une capture (et replie la liste) ; ils reviennent ensuite, liste fermée.
function SideMenu.setHidden(hide: boolean)
	hidden = hide
	if hide then
		SideMenu.setOpen(false)
	end
	refreshCovered()
end

local function addIcon(parent: Frame, item: Item, size: number): ImageLabel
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
	return icon
end

-- Étiquette qui dépasse du coin haut droit du bouton
local function addCornerTag(button: GuiObject, text: string, color: Color3): TextLabel
	local badge = Instance.new("TextLabel")
	badge.Name = "CornerTag"
	badge.AnchorPoint = Vector2.new(1, 0)
	badge.Position = UDim2.new(1, 5, 0, -5)
	badge.Size = UDim2.fromOffset(40, 19)
	badge.Rotation = 6
	badge.BackgroundColor3 = color
	badge.Font = Theme.FONT_BOLD
	badge.TextSize = 14
	badge.TextColor3 = Theme.COLORS.TEXT
	badge.Text = text
	badge.ZIndex = 5
	badge.Parent = button
	Theme.corner(badge, 6)
	Theme.outline(badge, nil, 2)
	Theme.stroke(badge, 1.5)
	return badge
end

local function drawTag(id: string)
	local label = tagLabels[id]
	if label then
		label.Text = tags[id] or ""
		label.Visible = tags[id] ~= nil
	end
end

-- Étiquette rouge du bouton mis en valeur (nil = masquée)
function SideMenu.setTag(id: string, text: string?)
	tags[id] = text :: any
	drawTag(id)
end

-- Habillage doré, étiquette et reflet
local function decorateFeatured(item: Item, button: GuiObject, inner: Frame, glow: UIStroke, icon: ImageLabel)
	Theme.gradient(inner, FEATURED_TOP, FEATURED_BOTTOM)
	glow.Color = FEATURED_RIM
	local shine = inner:FindFirstChild("Shine")
	if shine and shine:IsA("Frame") then
		shine.BackgroundColor3 = FEATURED_RIM -- survol : bleu par défaut, qui ternirait l'or
	end
	local sweep = Instance.new("Frame")
	sweep.Name = "Sweep"
	sweep.Size = UDim2.fromScale(1, 1)
	sweep.BackgroundColor3 = Color3.new(1, 1, 1)
	sweep.BorderSizePixel = 0
	sweep.ZIndex = 4
	sweep.Parent = inner
	Theme.corner(sweep, 10)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 20
	gradient.Offset = Vector2.new(-1, 0)
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.38, 1),
		NumberSequenceKeypoint.new(0.5, 0.3),
		NumberSequenceKeypoint.new(0.62, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = sweep
	featured = { sweep = gradient, icon = icon }
	tagLabels[item.id] = addCornerTag(button, "", Theme.COLORS.RED)
	drawTag(item.id)
end

-- Un reflet traverse le bouton et l'icône se balance une fois. Rien en mode Performance ni pendant une capture.
local function playFeatured()
	local current = featured
	if current == nil or hidden or QualityManager.getLevel() == "minimal" then
		return
	end
	current.sweep.Offset = Vector2.new(-1, 0)
	tween(current.sweep, SWEEP_TIME, { Offset = Vector2.new(1, 0) })
	for _, angle in { 14, -10, 6, 0 } do
		tween(current.icon, 0.14, { Rotation = angle })
		task.wait(0.14)
	end
end

local function buildRow(item: Item, target: UDim2, width: number, height: number, tile: boolean)
	local holder = holderFrame(item.id, target, Vector2.new(width, height), 0)
	holder.Visible = opened
	GuideArrow.register(item.id, holder, "Hud", true)
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local button, inner, glow = metalButton(holder, 13, Theme.COLORS.RIM)
	local icon = addIcon(inner, item, if tile then 50 else height - 14)
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Position = UDim2.fromOffset(height - 2, 0)
	text.Size = UDim2.new(1, -(height + 2), 1, 0)
	text.Font = Theme.FONT_BOLD
	text.TextSize = if tile then 17 else 18
	text.TextColor3 = if item.wip then Theme.COLORS.MUTED else Theme.COLORS.TEXT
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.Text = item.name
	if tile then
		local iconTile = inner:FindFirstChild("Tile")
		if iconTile and iconTile:IsA("GuiObject") then
			iconTile.AnchorPoint = Vector2.new(0.5, 0)
			iconTile.Position = UDim2.new(0.5, 0, 0, 5)
		end
		text.Position = UDim2.new(0, 0, 1, -27)
		text.Size = UDim2.new(1, 0, 0, 24)
		text.TextXAlignment = Enum.TextXAlignment.Center
	end
	text.ZIndex = 3
	text.Parent = inner
	Theme.stroke(text, 1.8)
	if item.wip then
		addCornerTag(button, "WIP", Theme.COLORS.ORANGE)
	elseif item.featured then
		text.Font = Theme.FONT_TITLE
		text.TextSize = 23
		decorateFeatured(item, button, inner, glow, icon)
	end
	table.insert(rows, { holder = holder, scale = scale, glow = glow, target = target, token = 0 })
	button.Activated:Connect(function()
		local c = callbacks
		if c == nil or not (pinned or opened) then
			return -- second clic pendant la fermeture
		end
		c.click()
		if pinned then
			c.toggle(item.id)
			return
		end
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

local function drawBadge(id: string)
	local label = badgeLabels[id]
	if label then
		local count = badges[id] or 0
		label.Text = if count > 9 then "9+" else tostring(count)
		label.Visible = count > 0
	end
end

-- Pastille rouge d'un bouton indépendant : nombre de récompenses à réclamer (0 = masquée)
function SideMenu.setBadge(id: string, count: number)
	badges[id] = count
	drawBadge(id)
end

local function buildStandalone(item: Item, position: UDim2, size: number)
	local holder = holderFrame(item.id, position, Vector2.new(size, size), 0)
	GuideArrow.register(item.id, holder, "Hud")
	local button, inner, glow = metalButton(holder, 13, COLOR_TEST)
	-- Icône et nom dessous : sans le nom, « Hub » et « Base » se confondraient
	local icon = Theme.icon(inner, item.icon, math.floor(size * 0.58))
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Position = UDim2.new(0.5, 0, 0, 1)
	icon.ZIndex = 3
	local text = Instance.new("TextLabel")
	text.Name = "Label"
	text.BackgroundTransparency = 1
	text.AnchorPoint = Vector2.new(0, 1)
	text.Position = UDim2.fromScale(0, 1)
	text.Size = UDim2.new(1, 0, 0, math.floor(size * 0.36))
	text.Font = Theme.FONT_BOLD
	text.TextSize = math.floor(size * 0.3)
	text.TextColor3 = Theme.COLORS.TEXT
	text.Text = item.name
	text.ZIndex = 3
	text.Parent = inner
	Theme.stroke(text, 1.5)
	if item.featured then
		-- Fond violet derrière l'icône : une étoile jaune se perdrait sur l'or
		local tile = Instance.new("Frame")
		tile.Name = "Tile"
		tile.AnchorPoint = Vector2.new(0.5, 0)
		tile.Position = UDim2.new(0.5, 0, 0, 2)
		tile.Size = UDim2.fromOffset(size * 0.62, size * 0.56)
		tile.BackgroundColor3 = item.color
		tile.ZIndex = 2
		tile.Parent = inner
		Theme.corner(tile, 8)
		Theme.outline(tile, nil, 1.5)
		decorateFeatured(item, button, inner, glow, icon)
	end
	local badge = Instance.new("TextLabel")
	badge.Name = "Badge"
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.new(1, -4, 0, 4)
	badge.Size = UDim2.fromOffset(22, 22)
	badge.BackgroundColor3 = Theme.COLORS.RED
	badge.Font = Theme.FONT_TITLE
	badge.TextSize = 15
	badge.TextColor3 = Theme.COLORS.TEXT
	badge.ZIndex = 5
	badge.Parent = button
	Theme.round(badge)
	Theme.outline(badge, nil, 2)
	badgeLabels[item.id] = badge
	drawBadge(item.id)
	table.insert(standalones, holder)
	button.Activated:Connect(function()
		local c = callbacks
		if c then
			c.click()
			c.toggle(item.id)
		end
	end)
end

-- Reconstruit les boutons pour la taille d'écran et le type de commande actuels.
local function layout()
	local gui = screen
	if gui == nil then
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
	featured = nil

	local touch = TouchLayout.isTouch()
	if pinned == touch then
		-- Passage du tactile à la souris (ou l'inverse) : on repart d'une liste repliée
		pinned = not touch
		opened = false
		if catcher then
			catcher.Visible = false
		end
		drawMainIcon(false)
	end
	local size = if touch then SIZES.touch else SIZES.mouse
	local header = if touch then MAIN_SIZE else size.standalone -- hauteur de la rangée du haut

	local uiScale = gui:FindFirstChildOfClass("UIScale")
	local guiScale = if uiScale then uiScale.Scale else 1
	local camera = Workspace.CurrentCamera
	local viewport = if camera then camera.ViewportSize else Vector2.new(1280, 700)

	local listed: { Item } = {}
	local x = if touch then LEFT + MAIN_SIZE + 14 else LEFT
	local top = TOP + header + 12
	local buttons = 0
	for _, item in items do
		if item.standalone or item.featured then
			buttons += 1
		end
	end
	local rowFits = x + buttons * (size.standalone + 10) + ROW_RESERVE <= viewport.X / guiScale
	for _, item in items do
		-- Au doigt, la liste est repliée : le bouton mis en valeur en sort
		local isolated = touch and item.featured and not item.wip
		if isolated and not rowFits then
			buildStandalone(item, UDim2.fromOffset(FEATURED_LEFT, top - 4), size.standalone)
			top += size.standalone + 8
		elseif item.standalone or isolated then
			buildStandalone(item, UDim2.fromOffset(x, TOP + (header - size.standalone) / 2), size.standalone)
			x += size.standalone + 10
		else
			table.insert(listed, item)
		end
	end

	-- Souris : une colonne si la hauteur suffit, sinon deux
	local free = (viewport.Y - GuiService.TopbarInset.Height) / guiScale
	local step = size.row + ROW_GAP
	local perColumn = if top + #listed * step + BOTTOM_MARGIN <= free then #listed else math.ceil(#listed / 2)
	for index, item in listed do
		local column = if touch then (index - 1) % TOUCH_COLUMNS else (index - 1) // math.max(1, perColumn)
		local line = if touch then (index - 1) // TOUCH_COLUMNS else (index - 1) % math.max(1, perColumn)
		buildRow(
			item,
			UDim2.fromOffset(LEFT + column * (size.width + COLUMN_GAP), top + line * step),
			size.width + (if item.featured and not touch then FEATURED_EXTRA else 0),
			size.row,
			touch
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
	local back = Instance.new("TextButton")
	back.Name = "Catcher"
	back.Size = UDim2.fromScale(2, 2) -- l'échelle du ScreenGui (0,7 au moins) la réduirait sinon
	back.BackgroundTransparency = 1
	back.Text = ""
	back.AutoButtonColor = false
	back.Selectable = false
	back.Visible = false
	back.ZIndex = -1
	back.Parent = gui
	back.Activated:Connect(function()
		SideMenu.setOpen(false)
	end)
	catcher = back
	-- Au-dessus de la fenêtre (ZIndex 1) : jamais caché
	local holder = holderFrame("MainMenu", UDim2.fromOffset(LEFT, TOP), Vector2.new(MAIN_SIZE, MAIN_SIZE), 5)
	local button, inner, glow = metalButton(holder, 16, COLOR_GLOW)
	mainButton = button
	GuideArrow.register(GuideArrow.MAIN_MENU, holder, "Hud")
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
		local unseen = opened and #rows > 0 and covered(rows[1].holder)
		if unseen or not opened then
			c.opening()
		end
		SideMenu.setOpen(unseen or not opened)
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
	task.spawn(function()
		while true do
			task.wait(SWEEP_PERIOD)
			playFeatured()
		end
	end)
end

return SideMenu
