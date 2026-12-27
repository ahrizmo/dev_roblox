--!strict
-- Window : boîte à outils d'interface construite en code (fenêtre modale, cartes, boutons, sections, notifications).
-- Une seule fenêtre ouverte à la fois. Pensé pour PC et tactile (grandes cibles, défilement).
-- Style « cartoon fantasy » (UI/Theme) : cadre lumineux, médaillon d'icône en haut à gauche, croix rouge.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ModelPreview = require(script.Parent.ModelPreview)
local ShopArt = require(script.Parent.ShopArt)
local Theme = require(script.Parent.Theme)
local TouchLayout = require(script.Parent.TouchLayout)

local Window = {}

export type Button = {
	text: string,
	enabled: boolean,
	color: Color3?,
	onClick: (() -> ())?,
}

export type Options = {
	title: string?, -- remplace le titre donné à open()
	icon: string?, -- médaillon en haut à gauche
	iconColor: Color3?,
	size: Vector2?, -- taille maximale (DEFAULT_SIZE par défaut)
	purple: boolean?, -- habillage violet (mode infini)
	ribbon: Color3?, -- cadre de pierre et ruban de titre de cette couleur (menus principaux)
	bar: Color3?, -- barre de titre pleine largeur de cette couleur, contenu sur fond sombre (Boutique)
	chip: string?, -- pastille à droite de la barre de titre (solde) ; avec `bar` uniquement
	header: number?, -- hauteur d'un bandeau fixe au-dessus du contenu (ne défile pas), à remplir par Window.getHeader()
	side: number?, -- largeur d'une colonne fixe à gauche du contenu, à remplir par Window.getSide()
}

local COLORS = Theme.COLORS
local COLOR_TEXT = COLORS.TEXT
local COLOR_MUTED = COLORS.MUTED

Window.COLOR_MUTED = COLOR_MUTED
Window.COLOR_TEXT = COLOR_TEXT

local HEADER_HEIGHT = 58
local BAR_HEIGHT = 66 -- barre de titre pleine largeur
local RIBBON_SIZE = Vector2.new(400, 62)
local RIBBON_OVERFLOW = 32 -- le ruban dépasse du haut de la fenêtre
local DEFAULT_SIZE = Vector2.new(820, 600)
local MIN_FIT = 0.8 -- réduction maximale des fenêtres sur petit écran
local HEADER_WIDTH = 360 -- bandeau de combat (BattleHud)
local HEADER_BOTTOM = 87 -- tactile : bas de la barre du boss, depuis le haut de l'écran
local TOAST_Y = -50 -- messages : tout en haut, dans la bande des boutons Roblox
local TOAST_QUEUED_TIME = 2 -- s, tactile : durée d'un message quand d'autres attendent
local TOAST_Y_PORTRAIT = 168 -- téléphone vertical : sous les boutons et le bandeau de combat
-- Téléphone : la fenêtre remplit l'écran et son échelle totale reste lisible (0,56 avant : textes de 8 px)
local PHONE_MIN_SCALE, PHONE_MAX_SCALE = 0.58, 0.68
local PHONE_FULL_WIDTH = 800 -- à partir de cette largeur voulue, la fenêtre prend toute la largeur du téléphone
local RIM = 4 -- largeur du cadre lumineux
local STONE_RIM = 14 -- largeur du cadre de pierre
local STONE = Color3.fromRGB(104, 104, 142)

type Elements = {
	gui: ScreenGui,
	frame: Frame,
	limit: UISizeConstraint,
	want: Vector2, -- taille voulue par la fenêtre ouverte
	scale: UIScale, -- ouverture animée et petits écrans
	body: Frame,
	bodyCorner: UICorner,
	inner: Frame,
	stones: Frame, -- blocs du cadre de pierre
	bar: Frame, -- reflets de la barre de titre et fond sombre du contenu
	close: TextButton,
	title: TextLabel,
	content: ScrollingFrame,
	side: Frame,
	header: Frame, -- colonne fixe à gauche du contenu (Options.side)
	decor: Frame, -- médaillon ou logo de la fenêtre ouverte
	toasts: Frame,
}

local elements: Elements? = nil
local currentId: string? = nil
local onClose: (() -> ())? = nil

function Window.label(parent: Instance, text: string, size: number, color: Color3?, bold: boolean?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.new(1, 0, 0, size + 4)
	-- Directement dans la fenêtre : la hauteur suit le nombre de lignes. Dans une carte (hauteur fixe) : non.
	if parent:IsA("ScrollingFrame") then
		l.AutomaticSize = Enum.AutomaticSize.Y
	end
	l.Font = if bold then Theme.FONT_BOLD else Theme.FONT_BODY
	l.TextSize = size + 1
	l.TextColor3 = Theme.readable(color or COLOR_TEXT)
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextWrapped = true
	l.RichText = true
	l.Text = text
	l.Parent = parent
	if bold then
		Theme.stroke(l, 1.5)
	end
	return l
end

function Window.button(parent: Instance, spec: Button): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, 0, 0, 40)
	b.BackgroundColor3 = if spec.enabled then (spec.color or COLORS.BLUE) else COLORS.DISABLED
	b.AutoButtonColor = spec.enabled
	b.Font = Theme.FONT_BOLD
	b.TextSize = 18
	b.TextColor3 = if spec.enabled then COLOR_TEXT else COLOR_MUTED
	b.Text = spec.text
	b.Parent = parent
	Theme.corner(b)
	Theme.outline(b)
	Theme.stroke(b, 1.8)
	if spec.enabled then
		Theme.bevel(b)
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

-- Titre de section : texte jaune centré entre deux filets.
function Window.section(parent: Instance, text: string): Frame
	local row = Instance.new("Frame")
	row.Name = "Section"
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 28)
	row.Parent = parent
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 12)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = row
	for order = 1, 3, 2 do
		local line = Instance.new("Frame")
		line.LayoutOrder = order
		line.Size = UDim2.fromOffset(20, 2)
		line.BackgroundColor3 = COLORS.MUTED
		line.BackgroundTransparency = 0.35
		line.BorderSizePixel = 0
		line.Parent = row
		local flex = Instance.new("UIFlexItem")
		flex.FlexMode = Enum.UIFlexMode.Fill
		flex.Parent = line
	end
	local label = Instance.new("TextLabel")
	label.LayoutOrder = 2
	label.BackgroundTransparency = 1
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromScale(0, 1)
	label.Font = Theme.FONT_BOLD
	label.TextSize = 20
	label.TextColor3 = COLORS.ACCENT
	label.RichText = true
	label.Text = text
	label.Parent = row
	Theme.stroke(label, 1.8)
	return row
end

-- Ligne d'aide : pastille bleue « i » + texte (hauteur automatique).
function Window.info(parent: Instance, text: string, color: Color3?): Frame
	local row = Instance.new("Frame")
	row.Name = "Info"
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 30)
	row.AutomaticSize = Enum.AutomaticSize.Y
	row.Parent = parent
	local badge = Instance.new("TextLabel")
	badge.Position = UDim2.fromOffset(4, 3)
	badge.Size = UDim2.fromOffset(24, 24)
	badge.BackgroundColor3 = COLORS.BLUE
	badge.Font = Theme.FONT_TITLE
	badge.TextSize = 17
	badge.TextColor3 = COLOR_TEXT
	badge.Text = "i"
	badge.Parent = row
	Theme.round(badge)
	Theme.outline(badge, Theme.lighten(COLORS.BLUE, 0.45), 2)
	local label = Window.label(row, text, 14, color or COLOR_MUTED)
	label.Position = UDim2.fromOffset(40, 0)
	label.Size = UDim2.new(1, -44, 0, 30)
	label.AutomaticSize = Enum.AutomaticSize.Y
	return row
end

-- Prix ou solde : pastille sombre avec la pièce dorée et le nombre en jaune.
function Window.coins(parent: Instance, amount: number, height: number, prefix: string?): Frame
	local chip = Instance.new("Frame")
	chip.Name = "Coins"
	chip.BackgroundColor3 = COLORS.PANEL_DARK
	chip.BackgroundTransparency = 0.25
	chip.AutomaticSize = Enum.AutomaticSize.X
	chip.Size = UDim2.fromOffset(0, height)
	chip.Parent = parent
	Theme.corner(chip)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = chip
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 8)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = chip
	local function text(value: string, color: Color3, order: number)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.AutomaticSize = Enum.AutomaticSize.X
		l.Size = UDim2.fromScale(0, 1)
		l.Font = if order == 1 then Theme.FONT_BOLD else Theme.FONT_TITLE
		l.TextSize = math.floor(height * (if order == 1 then 0.5 else 0.66))
		l.TextColor3 = color
		l.Text = value
		l.LayoutOrder = order
		l.Parent = chip
		Theme.stroke(l, 1.8)
	end
	if prefix then
		text(prefix, COLOR_TEXT, 1)
	end
	Theme.coin(chip, math.floor(height * 0.68)).LayoutOrder = 2
	text(Theme.number(amount), COLORS.ACCENT, 3)
	return chip
end

-- Statistique illustrée : icône, intitulé, valeur en gros (écran de résultat).
function Window.stat(parent: Instance, icon: string?, title: string, value: string, note: string?): Frame
	local row = Instance.new("Frame")
	row.Name = "Stat"
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 54)
	row.Parent = parent
	if icon then
		Theme.icon(row, icon, 48).Position = UDim2.fromOffset(2, 3)
	else
		Theme.coin(row, 42).Position = UDim2.fromOffset(5, 6)
	end
	local name = Window.label(row, title, 15, Color3.fromRGB(200, 188, 255), true)
	name.Position = UDim2.fromOffset(60, 4)
	name.Size = UDim2.new(1, -60, 0, 20)
	local number = Window.label(
		row,
		value .. (if note then `  <font color="#ffdc32" size="15">{note}</font>` else ""),
		22,
		nil,
		true
	)
	number.Position = UDim2.fromOffset(60, 24)
	number.Size = UDim2.new(1, -60, 0, 26)
	return row
end

-- Pastille de rareté (fond coloré, texte blanc)
function Window.badge(parent: Instance, text: string, color: Color3): TextLabel
	local badge = Instance.new("TextLabel")
	badge.Name = "Badge"
	badge.AutomaticSize = Enum.AutomaticSize.X
	badge.Size = UDim2.fromOffset(110, 28)
	badge.BackgroundColor3 = Theme.darken(Theme.readable(color), 0.2)
	badge.Font = Theme.FONT_BOLD
	badge.TextSize = 18
	badge.TextColor3 = COLOR_TEXT
	badge.Text = text
	badge.Parent = parent
	Theme.corner(badge, 8)
	Theme.outline(badge, nil, 2)
	Theme.stroke(badge, 1.8)
	return badge
end

-- Statistique sur une ligne : icône, « intitulé : », valeur
function Window.statLine(parent: Instance, icon: string, title: string, value: string, y: number): Frame
	local row = Instance.new("Frame")
	row.Name = "StatLine"
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromOffset(0, y)
	row.Size = UDim2.new(1, 0, 0, 30)
	row.Parent = parent
	Theme.icon(row, icon, 28).Position = UDim2.fromOffset(2, 1)
	local label = Window.label(row, `{title}: <font size="19">{value}</font>`, 16, nil, true)
	label.Position = UDim2.fromOffset(38, 0)
	label.Size = UDim2.new(1, -38, 1, 0)
	return row
end

-- Panneau sombre interne (colonnes d'une fenêtre)
function Window.pane(parent: Instance, position: UDim2, size: UDim2): Frame
	local pane = Instance.new("Frame")
	pane.Name = "Pane"
	pane.Position = position
	pane.Size = size
	pane.Parent = parent
	Theme.panel(pane, Color3.fromRGB(62, 72, 132), Color3.fromRGB(32, 42, 88), 12)
	return pane
end

-- Barre de progression (missions, paliers d'événement) : creux sombre, remplissage brillant, texte centré.
function Window.progressBar(parent: Instance, fraction: number, color: Color3, text: string): Frame
	local bar = Theme.bar(parent, 24, Theme.readable(color))
	bar.label.TextSize = 15
	Theme.setBar(bar, fraction, text)
	return bar.frame
end

-- Carte de taille fixe à cadre coloré (rareté) ; ses enfants s'empilent verticalement.
function Window.card(parent: Instance, accent: Color3, height: number, dimmed: boolean?): Frame
	local rim = Theme.readable(accent)
	local c = Instance.new("Frame")
	c.Size = UDim2.fromOffset(230, height)
	c.BackgroundTransparency = if dimmed then 0.4 else 0
	c.Parent = parent
	Theme.gradient(c, COLORS.PANEL:Lerp(rim, if dimmed then 0.1 else 0.38), COLORS.PANEL_DARK:Lerp(COLORS.PANEL, 0.35))
	Theme.corner(c, 12)
	Theme.outline(c, if dimmed then Theme.darken(rim, 0.5) else rim)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.PaddingTop = UDim.new(0, 10)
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
	layout.CellPadding = UDim2.fromOffset(14, 14)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = g
	-- Marge pour que le contour des cartes ne soit pas coupé par le défilement
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 4)
	padding.PaddingRight = UDim.new(0, 4)
	padding.PaddingTop = UDim.new(0, 4)
	padding.PaddingBottom = UDim.new(0, 4)
	padding.Parent = g
	return g
end

-- Rangée de hauteur fixe pour une mise en page libre (colonnes placées par l'appelant).
function Window.row(parent: Instance, height: number): Frame
	local row = Instance.new("Frame")
	row.Name = "Row"
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, height)
	row.Parent = parent
	return row
end

-- Boutons côte à côte, de même largeur.
function Window.buttonRow(parent: Instance, specs: { Button }, height: number?): Frame
	local h = height or 44
	local row = Window.row(parent, h + 6)
	local gap = 14
	for index, spec in specs do
		local b = Window.button(row, spec)
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = UDim2.fromScale((index - 0.5) / #specs, 0.5)
		b.Size = UDim2.new(1 / #specs, -gap, 0, h)
	end
	return row
end

-- Blocs de pierre posés sur le bord de la fenêtre : tailles et teintes irrégulières, coins coupés en biais.
local function buildStones(parent: Instance): Frame
	local stones = Instance.new("Frame")
	stones.Name = "Stones"
	stones.BackgroundTransparency = 1
	stones.Size = UDim2.fromScale(1, 1)
	stones.ZIndex = 2
	stones.Visible = false
	stones.Parent = parent
	local count = 0
	local function stone(position: UDim2, size: UDim2, rotation: number)
		count += 1
		local block = Instance.new("Frame")
		block.AnchorPoint = Vector2.new(0.5, 0.5)
		block.Position = position
		block.Size = size
		block.Rotation = rotation
		block.Parent = stones
		local shade = Theme.darken(STONE, (count * 7 % 5) * 0.06)
		Theme.gradient(block, Theme.lighten(shade, 0.28), Theme.darken(shade, 0.25))
		Theme.corner(block, 5)
		Theme.outline(block, nil, 2)
	end
	local middle = STONE_RIM / 2
	local function edge(widths: { number }, place: (center: number, width: number, thickness: number) -> ())
		local total = 0
		for _, width in widths do
			total += width
		end
		local at = 0
		for index, width in widths do
			place((at + width / 2) / total, width / total, STONE_RIM + 3 + index % 3 * 3)
			at += width
		end
	end
	edge({ 3, 5, 4, 6, 3, 5, 4, 3 }, function(center, width, thickness)
		stone(UDim2.new(center, 0, 0, middle), UDim2.new(width, -4, 0, thickness), 0)
	end)
	edge({ 4, 3, 6, 4, 5, 3, 5 }, function(center, width, thickness)
		stone(UDim2.new(center, 0, 1, -middle), UDim2.new(width, -4, 0, thickness), 0)
	end)
	edge({ 4, 5, 3, 5, 4 }, function(center, width, thickness)
		stone(UDim2.new(0, middle, center, 0), UDim2.new(0, thickness, width, -4), 0)
	end)
	edge({ 5, 3, 5, 4, 4 }, function(center, width, thickness)
		stone(UDim2.new(1, -middle, center, 0), UDim2.new(0, thickness, width, -4), 0)
	end)
	for _, corner in { { 0, 0, -45 }, { 1, 0, 45 }, { 0, 1, 45 }, { 1, 1, -45 } } do
		local inset = 15
		stone(
			UDim2.new(
				corner[1],
				if corner[1] == 0 then inset else -inset,
				corner[2],
				if corner[2] == 0 then inset else -inset
			),
			UDim2.fromOffset(66, 26),
			corner[3]
		)
	end
	return stones
end

-- Ruban de titre centré, à cheval sur le bord du haut : bande, pans repliés pointus, grande icône à gauche.
local function buildRibbon(parent: Instance, text: string, icon: string?, color: Color3)
	local ribbon = Instance.new("Frame")
	ribbon.Name = "Ribbon"
	ribbon.BackgroundTransparency = 1
	ribbon.AnchorPoint = Vector2.new(0.5, 0)
	ribbon.Position = UDim2.new(0.5, 0, 0, -RIBBON_OVERFLOW)
	ribbon.Size = UDim2.fromOffset(RIBBON_SIZE.X, RIBBON_SIZE.Y)
	ribbon.Parent = parent
	local dark = Theme.darken(color, 0.32)
	for _, side in { -1, 1 } do
		local tip = Instance.new("Frame")
		tip.AnchorPoint = Vector2.new(0.5, 0.5)
		tip.Position = UDim2.new(0.5, side * (RIBBON_SIZE.X / 2 + 30), 0.5, 10)
		tip.Size = UDim2.fromOffset(34, 34)
		tip.Rotation = 45
		tip.BackgroundColor3 = dark
		tip.Parent = ribbon
		Theme.outline(tip)
		local tail = Instance.new("Frame")
		tail.AnchorPoint = Vector2.new(0.5, 0.5)
		tail.Position = UDim2.new(0.5, side * (RIBBON_SIZE.X / 2), 0.5, 10)
		tail.Size = UDim2.fromOffset(62, RIBBON_SIZE.Y - 12)
		tail.ZIndex = 2
		tail.Parent = ribbon
		Theme.gradient(tail, dark, Theme.darken(color, 0.5))
		Theme.corner(tail, 4)
		Theme.outline(tail)
	end
	local band = Instance.new("Frame")
	band.Name = "Band"
	band.Size = UDim2.fromScale(1, 1)
	band.BackgroundColor3 = color
	band.ZIndex = 3
	band.Parent = ribbon
	Theme.corner(band, 8)
	Theme.outline(band, nil, 3)
	Theme.bevel(band)
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromOffset(if icon then 84 else 16, 5)
	title.Size = UDim2.new(1, if icon then -104 else -32, 1, -12)
	title.Font = Theme.FONT_TITLE
	title.TextScaled = true
	title.TextColor3 = COLOR_TEXT
	title.Text = text
	title.ZIndex = 4
	title.Parent = ribbon
	Theme.stroke(title, 3)
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 40
	limit.Parent = title
	if icon then
		local label = Theme.icon(ribbon, icon, 90)
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.new(0, 40, 0.5, 0)
		label.ZIndex = 5
	end
end

-- Barre de titre pleine largeur : l'intérieur de la fenêtre porte la couleur, ce calque ajoute les reflets en haut et
-- le fond sombre du contenu en dessous.
local function buildBar(parent: Instance): Frame
	local bar = Instance.new("Frame")
	bar.Name = "TitleBar"
	bar.BackgroundTransparency = 1
	bar.Size = UDim2.fromScale(1, 1)
	bar.Visible = false
	bar.Parent = parent
	local top = Instance.new("Frame")
	top.BackgroundTransparency = 1
	top.Size = UDim2.new(1, 0, 0, BAR_HEIGHT)
	top.Parent = bar
	ShopArt.shine(top, 14, 0.16)
	local sheet = Instance.new("Frame")
	sheet.Name = "Sheet"
	sheet.Position = UDim2.fromOffset(0, BAR_HEIGHT)
	sheet.Size = UDim2.new(1, 0, 1, -BAR_HEIGHT)
	sheet.BackgroundColor3 = COLORS.SHEET
	sheet.Parent = bar
	Theme.corner(sheet, 14)
	-- Coins du haut carrés, sous un trait sombre
	local square = Instance.new("Frame")
	square.Position = UDim2.fromOffset(0, BAR_HEIGHT)
	square.Size = UDim2.new(1, 0, 0, 20)
	square.BackgroundColor3 = COLORS.SHEET
	square.BorderSizePixel = 0
	square.Parent = bar
	local line = Instance.new("Frame")
	line.Position = UDim2.fromOffset(0, BAR_HEIGHT - 1)
	line.Size = UDim2.new(1, 0, 0, 4)
	line.BackgroundColor3 = COLORS.OUTLINE
	line.BorderSizePixel = 0
	line.Parent = bar
	return bar
end

-- Pastille du solde, à gauche de la croix
local function buildChip(parent: Instance, text: string)
	local chip = Instance.new("TextLabel")
	chip.Name = "Chip"
	chip.AnchorPoint = Vector2.new(1, 0.5)
	chip.Position = UDim2.new(1, -76, 0, RIM + BAR_HEIGHT / 2)
	chip.AutomaticSize = Enum.AutomaticSize.X
	chip.Size = UDim2.fromOffset(0, 42)
	chip.BackgroundColor3 = COLORS.PANEL_DARK
	chip.BackgroundTransparency = 0.25
	chip.Font = Theme.FONT_TITLE
	chip.TextSize = 24
	chip.TextColor3 = COLORS.ACCENT
	chip.Text = text
	chip.Parent = parent
	Theme.corner(chip, 12)
	Theme.outline(chip)
	Theme.stroke(chip, 2)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 14)
	padding.PaddingRight = UDim.new(0, 14)
	padding.Parent = chip
end

-- Petits écrans : la fenêtre est réduite (jusqu'à 80 %, en plus de Theme.autoScale) pour montrer un maximum de
-- contenu sans défiler. Renvoie l'échelle à appliquer.
local function fit(e: Elements): number
	local want = e.want
	e.limit.MaxSize = want
	local screenScale = e.gui:FindFirstChildOfClass("UIScale")
	local guiScale = if screenScale then screenScale.Scale else 1
	local free = e.gui.AbsoluteSize / guiScale
	if TouchLayout.isPhone() then
		local space = Vector2.new(free.X * 0.97, free.Y * 0.98)
		local phone = math.clamp(space.X * guiScale / want.X, PHONE_MIN_SCALE, PHONE_MAX_SCALE) / guiScale
		local width = if want.X >= PHONE_FULL_WIDTH then space.X / phone else math.min(want.X, space.X / phone)
		local size = Vector2.new(width, math.min(want.Y, space.Y / phone))
		e.limit.MaxSize = size
		e.frame.Size = UDim2.fromOffset(size.X, size.Y)
		return phone
	end
	local available = Vector2.new(free.X * 0.86, free.Y * 0.86)
	local scale = math.clamp(math.min(available.X / want.X, available.Y / want.Y), MIN_FIT, 1)
	e.frame.Size = UDim2.fromOffset(math.min(want.X, available.X / scale), math.min(want.Y, available.Y / scale))
	return scale
end

function Window.mount(playerGui: PlayerGui)
	local gui = Instance.new("ScreenGui")
	gui.Name = "Menus"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- Conteneur transparent : porte la taille et l'animation d'ouverture
	local f = Instance.new("Frame")
	f.Name = "Window"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(0.86, 0.84)
	f.BackgroundTransparency = 1
	f.Visible = false
	f.Parent = gui
	local constraint = Instance.new("UISizeConstraint")
	constraint.MaxSize = DEFAULT_SIZE
	constraint.Parent = f
	local scale = Instance.new("UIScale")
	scale.Parent = f

	-- Cadre lumineux (corps) puis fond bleu nuit (intérieur)
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.Size = UDim2.fromScale(1, 1)
	body.Active = true -- les clics ne traversent pas la fenêtre
	body.Parent = f
	local bodyCorner = Theme.corner(body, 18)
	local stones = buildStones(f)
	Theme.outline(body, nil, 3)
	local inner = Instance.new("Frame")
	inner.Name = "Inner"
	inner.Parent = body
	Theme.corner(inner, 14)
	Theme.outline(inner, nil, 1.5)
	local bar = buildBar(inner)

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Font = Theme.FONT_TITLE
	title.TextSize = 28
	title.TextColor3 = COLOR_TEXT
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.Text = ""
	title.Parent = inner
	Theme.stroke(title, 2.5)

	local decor = Instance.new("Frame")
	decor.Name = "Decor"
	decor.BackgroundTransparency = 1
	decor.Size = UDim2.fromScale(1, 1)
	decor.ZIndex = 3
	decor.Parent = f

	local close = Instance.new("TextButton")
	close.Name = "Close"
	close.AnchorPoint = Vector2.new(0.5, 0.5)
	close.Position = UDim2.new(1, -28, 0, 28)
	close.Size = UDim2.fromOffset(46, 46)
	close.BackgroundColor3 = COLORS.RED
	close.Text = "X"
	close.Font = Theme.FONT_TITLE
	close.TextSize = 28
	close.TextColor3 = COLOR_TEXT
	close.ZIndex = 4
	close.Parent = f
	Theme.corner(close)
	Theme.outline(close, nil, 3)
	Theme.stroke(close, 2)
	Theme.bevel(close)
	Theme.pressEffect(close)
	close.Activated:Connect(function()
		Window.close()
	end)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Content"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 8
	scroll.ScrollBarImageColor3 = COLORS.RIM
	scroll.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.Parent = inner
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 10)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = scroll
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 4)
	padding.PaddingBottom = UDim.new(0, 6)
	padding.PaddingLeft = UDim.new(0, 4)
	padding.PaddingRight = UDim.new(0, 4)
	padding.Parent = scroll

	local side = Instance.new("Frame")
	side.Name = "Side"
	side.BackgroundTransparency = 1
	side.Visible = false
	side.Parent = inner

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.BackgroundTransparency = 1
	header.Visible = false
	header.Parent = inner

	local toasts = Instance.new("Frame")
	toasts.Name = "Toasts"
	toasts.AnchorPoint = Vector2.new(0.5, 0)
	-- Tout en haut (dans la bande des boutons Roblox) : ni le ruban des fenêtres ni le bandeau de combat ne sont cachés
	toasts.Position = UDim2.new(0.5, 0, 0, TOAST_Y)
	toasts.Size = UDim2.new(0.5, 0, 0, 200)
	toasts.BackgroundTransparency = 1
	toasts.ZIndex = 10
	toasts.Parent = gui
	local toastList = Instance.new("UIListLayout")
	toastList.Padding = UDim.new(0, 10)
	toastList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	toastList.Parent = toasts

	Theme.autoScale(gui)

	gui.Parent = playerGui
	elements = {
		gui = gui,
		frame = f,
		limit = constraint,
		want = DEFAULT_SIZE,
		scale = scale,
		body = body,
		bodyCorner = bodyCorner,
		inner = inner,
		stones = stones,
		bar = bar,
		close = close,
		title = title,
		content = scroll,
		side = side,
		header = header,
		decor = decor,
		toasts = toasts,
	}
	-- Écran tourné ou redimensionné pendant qu'une fenêtre est ouverte
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		local e = elements
		if e and e.frame.Visible then
			e.scale.Scale = fit(e)
		end
	end)
end

local function applyOptions(e: Elements, title: string, options: Options)
	local ribbon = options.ribbon
	local bar = options.bar
	local purple = options.purple == true
	local frameColor = if ribbon
		then STONE
		elseif bar then Theme.lighten(COLORS.SHEET, 0.18)
		elseif purple then Color3.fromRGB(150, 92, 245)
		else COLORS.RIM
	Theme.gradient(e.body, Theme.lighten(frameColor, 0.25), Theme.darken(frameColor, 0.25))
	e.bodyCorner.CornerRadius = UDim.new(0, if ribbon then 30 else 18)
	e.stones.Visible = ribbon ~= nil
	e.bar.Visible = bar ~= nil
	local rim = if ribbon then STONE_RIM else RIM
	e.inner.Position = UDim2.fromOffset(rim, rim)
	e.inner.Size = UDim2.new(1, -rim * 2, 1, -rim * 2)
	if purple then
		Theme.gradient(e.inner, Color3.fromRGB(74, 44, 140), Color3.fromRGB(30, 20, 66))
	elseif bar then
		-- Tout le dégradé tient dans la barre : le reste est caché par le fond sombre
		Theme.gradient(e.inner, Theme.lighten(bar, 0.12), Theme.darken(bar, 0.12))
	elseif ribbon then
		Theme.gradient(e.inner, Color3.fromRGB(30, 38, 86), Color3.fromRGB(17, 22, 54))
	else
		Theme.gradient(e.inner, Color3.fromRGB(40, 58, 112), Color3.fromRGB(18, 27, 56))
	end
	e.want = options.size or DEFAULT_SIZE
	e.close.Position = if ribbon
		then UDim2.new(1, -18, 0, 18)
		elseif bar then UDim2.new(1, -40, 0, RIM + BAR_HEIGHT / 2)
		else UDim2.new(1, -28, 0, 28)
	local closeSize = if TouchLayout.isPhone() then 58 else 46
	e.close.Size = UDim2.fromOffset(closeSize, closeSize)
	e.close.BackgroundColor3 = if bar then Color3.fromRGB(238, 72, 34) else COLORS.RED

	for _, child in e.decor:GetChildren() do
		child:Destroy()
	end
	local shownTitle = options.title or title
	local top = HEADER_HEIGHT
	e.title.Visible = ribbon == nil
	if ribbon then
		buildRibbon(e.decor, shownTitle, options.icon, ribbon)
		top = RIBBON_SIZE.Y - RIBBON_OVERFLOW
	elseif bar then
		top = BAR_HEIGHT + 4
		if options.chip then
			buildChip(e.decor, options.chip)
		end
	elseif options.icon then
		Theme.medallion(e.decor, options.icon, 78, UDim2.fromOffset(34, 26), options.iconColor)
	end
	e.title.Text = shownTitle
	e.title.TextSize = if bar then 36 else 28
	if bar then
		e.title.Position = UDim2.fromOffset(20, 0)
		e.title.Size = UDim2.new(1, -230, 0, BAR_HEIGHT - 4)
	else
		e.title.Position = UDim2.fromOffset(if options.icon then 84 else 22, 4)
		e.title.Size = UDim2.new(1, -(if options.icon then 144 else 82), 0, HEADER_HEIGHT - 8)
	end
	local sideWidth = options.side or 0
	e.side.Visible = sideWidth > 0
	e.side.Position = UDim2.fromOffset(10, top + 8)
	e.side.Size = UDim2.new(0, sideWidth, 1, -(top + 18))
	local headerHeight = options.header or 0
	e.header.Visible = headerHeight > 0
	-- Mêmes marges que le contenu, barre de défilement comprise à droite
	e.header.Position = UDim2.fromOffset(16 + sideWidth, top + 8)
	e.header.Size = UDim2.new(1, -40 - sideWidth, 0, headerHeight)
	local contentTop = top + 4 + (if headerHeight > 0 then headerHeight + 8 else 0)
	e.content.Position = UDim2.fromOffset(12 + sideWidth, contentTop)
	e.content.Size = UDim2.new(1, -24 - sideWidth, 1, -(contentTop + 10))
end

-- Ouvre (ou remplace) la fenêtre `id` et renvoie la zone de contenu vidée.
function Window.open(id: string, title: string, closed: (() -> ())?, options: Options?): ScrollingFrame?
	local e = elements
	if e == nil then
		return nil
	end
	if currentId ~= id and onClose then
		onClose()
	end
	if currentId ~= id then
		e.content.CanvasPosition = Vector2.zero
	end
	currentId = id
	onClose = closed
	applyOptions(e, title, options or {})
	Window.clear()
	local fitted = fit(e)
	local f = e.frame
	if not f.Visible then
		f.Visible = true
		e.scale.Scale = fitted * 0.85
		TweenService:Create(e.scale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = fitted }):Play()
	else
		e.scale.Scale = fitted
	end
	return e.content
end

function Window.clear()
	local e = elements
	if e == nil then
		return
	end
	-- Aperçus 3D gardés en mémoire : détachés avant la destruction de leur cadre
	for _, instance in e.content:GetDescendants() do
		if instance:GetAttribute(ModelPreview.CACHED) then
			instance.Parent = nil
		end
	end
	for _, child in e.content:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	e.side:ClearAllChildren()
	e.header:ClearAllChildren()
end

-- Bandeau fixe de la fenêtre ouverte (Options.header), vidé à chaque ouverture comme le contenu
function Window.getHeader(): Frame?
	local e = elements
	return if e and e.header.Visible then e.header else nil
end

-- Colonne fixe de la fenêtre ouverte (Options.side), vidée à chaque ouverture comme le contenu
function Window.getSide(): Frame?
	local e = elements
	return if e and e.side.Visible then e.side else nil
end

-- Garde la position de défilement pendant qu'une fenêtre est redessinée : vider son contenu la ramène en haut.
-- Renvoie la fonction à appeler une fois le contenu redessiné.
function Window.keepScroll(): () -> ()
	local e = elements
	if e == nil then
		return function() end
	end
	local id, position = currentId, e.content.CanvasPosition
	return function()
		task.spawn(function()
			RunService.Heartbeat:Wait() -- la hauteur du nouveau contenu est connue après sa mise en page
			if currentId == id then
				e.content.CanvasPosition = position
			end
		end)
	end
end

function Window.isOpen(id: string): boolean
	local e = elements
	return e ~= nil and e.frame.Visible and currentId == id
end

-- Une fenêtre, quelle qu'elle soit, est-elle ouverte ?
function Window.isAnyOpen(): boolean
	local e = elements
	return e ~= nil and e.frame.Visible
end

function Window.close()
	local e = elements
	if e then
		e.frame.Visible = false
	end
	local callback = onClose
	currentId = nil
	onClose = nil
	if callback then
		callback()
	end
end

function Window.getScreen(): ScreenGui?
	local e = elements
	return if e then e.gui else nil
end

-- Affiche une notification déjà construite : place, arrivée avec un petit rebond
local function showToast(e: Elements, t: TextLabel)
	-- Tactile : le bandeau de combat occupe la bande du haut ; message dessous, sauf s'il cachait le ruban d'une fenêtre
	local scale = (e.gui:FindFirstChildOfClass("UIScale") :: UIScale).Scale
	local header, rise = TouchLayout.headerPlace(HEADER_WIDTH * scale, scale)
	local y = TOAST_Y
	if TouchLayout.isTouch() and not e.frame.Visible then
		y = if header then math.max(6, HEADER_BOTTOM - rise / scale) else TOAST_Y_PORTRAIT
	end
	e.toasts.Position = UDim2.new(0.5, 0, 0, y)
	t.Parent = e.toasts
	local pop = Instance.new("UIScale")
	pop.Scale = 0.6
	pop.Parent = t
	TweenService:Create(pop, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

local function fadeToast(t: TextLabel, duration: number)
	local info = TweenInfo.new(duration)
	for _, stroke in t:GetChildren() do
		if stroke:IsA("UIStroke") then
			TweenService:Create(stroke, info, { Transparency = 1 }):Play()
		end
	end
	TweenService:Create(t, info, { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
	task.wait(duration)
	t:Destroy()
end

-- Tactile : un seul message à la fois, l'écran est petit. Les suivants attendent leur tour.
type Waiting = { label: TextLabel, text: string, duration: number, gone: boolean }
local waiting: { Waiting } = {}
local current: Waiting? = nil

local function playToasts(e: Elements)
	while #waiting > 0 do
		local item = table.remove(waiting, 1) :: Waiting
		if item.gone then
			continue
		end
		current = item
		showToast(e, item.label)
		local start = os.clock()
		repeat
			task.wait(0.1)
			local limit = if #waiting > 0 then math.min(item.duration, TOAST_QUEUED_TIME) else item.duration
		until item.gone or os.clock() - start >= limit
		if not item.gone then
			fadeToast(item.label, 0.2)
		end
	end
	current = nil
end

-- Notification en haut de l'écran pendant `duration` secondes (moins si d'autres attendent, en tactile).
-- Renvoie le bloc affiché (à détruire pour l'écourter, même s'il attend encore).
function Window.toast(text: string, color: Color3?, duration: number?): TextLabel?
	local e = elements
	if e == nil then
		return nil
	end
	local touch = TouchLayout.isTouch()
	if touch then
		-- Même message répété (bouton refusé plusieurs fois) : une seule fois dans la file
		if current and not current.gone and current.text == text then
			return current.label
		end
		for _, item in waiting do
			if not item.gone and item.text == text then
				return item.label
			end
		end
	end
	local phone = TouchLayout.isPhone()
	local t = Instance.new("TextLabel")
	t.Size = UDim2.new(1, 0, 0, if phone then 32 else 46)
	t.AutomaticSize = Enum.AutomaticSize.Y
	t.BackgroundColor3 = COLORS.BG
	t.Font = Theme.FONT_BOLD
	t.TextSize = if phone then 17 else 19
	t.TextColor3 = COLOR_TEXT
	t.TextWrapped = true
	t.Text = text
	Theme.corner(t, 14)
	Theme.outline(t, Theme.readable(color or COLORS.ACCENT), 3)
	Theme.stroke(t, 1.8)
	local time = duration or 3.5
	if touch then
		local item: Waiting = { label = t, text = text, duration = time, gone = false }
		t.Destroying:Connect(function()
			item.gone = true
		end)
		table.insert(waiting, item)
		if current == nil then
			task.spawn(playToasts, e)
		end
	else
		showToast(e, t)
		task.delay(time, fadeToast, t, 0.4)
	end
	return t
end

return Window
