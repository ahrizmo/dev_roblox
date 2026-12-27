--!strict
-- MonsterCard : petite fiche de stats qui suit le curseur (monstres posés et ennemis du champ de bataille).
-- Purement visuel : le contenu est préparé par MonsterInspectController.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ShortNumber = require(ReplicatedStorage.Shared.Modules.ShortNumber)
local Theme = require(script.Parent.Theme)

export type Content = {
	title: string,
	subtitle: string,
	color: Color3,
	hp: { current: number, max: number }?, -- barre de vie (ennemis)
	rows: { { label: string, value: string } },
	note: string, -- capacité ou effet ("" = aucun)
}

local WIDTH = 230
local ROW_HEIGHT = 18
local CURSOR_OFFSET = Vector2.new(20, 16)
local MARGIN = 8

local MonsterCard = {}

local card: Frame? = nil
local scale: UIScale? = nil
local title: TextLabel
local subtitle: TextLabel
local hpBar: Theme.Bar
local note: TextLabel
local rim: UIStroke
local rows: { { frame: Frame, label: TextLabel, value: TextLabel } } = {}

local function text(parent: Instance, size: number, order: number, bold: boolean): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = if bold then Theme.FONT_BOLD else Theme.FONT_BODY
	label.TextSize = size
	label.TextColor3 = Theme.COLORS.TEXT
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextWrapped = true
	label.LayoutOrder = order
	label.Size = UDim2.new(1, 0, 0, size + 4)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.Parent = parent
	return label
end

function MonsterCard.mount(playerGui: PlayerGui)
	local gui = Instance.new("ScreenGui")
	gui.Name = "MonsterCard"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true -- la position du curseur est en pixels du viewport
	gui.DisplayOrder = 6

	local frame = Instance.new("Frame")
	frame.Name = "Card"
	frame.Size = UDim2.fromOffset(WIDTH, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.Visible = false
	frame.Parent = gui
	rim = Theme.panel(frame, nil, nil, 10)
	local newScale = Instance.new("UIScale")
	newScale.Parent = frame

	local content = Instance.new("Frame")
	content.BackgroundTransparency = 1
	content.Size = UDim2.fromScale(1, 0)
	content.AutomaticSize = Enum.AutomaticSize.Y
	content.Parent = frame
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.Parent = content
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 3)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = content

	title = text(content, 17, 1, true)
	subtitle = text(content, 13, 2, true)
	hpBar = Theme.bar(content, 16, Theme.COLORS.RED)
	hpBar.frame.LayoutOrder = 3
	hpBar.label.TextSize = 12
	for i = 1, 5 do
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.LayoutOrder = 3 + i
		row.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
		row.Parent = content
		local label = text(row, 14, 1, false)
		label.TextColor3 = Theme.COLORS.MUTED
		local value = text(row, 14, 2, true)
		value.TextXAlignment = Enum.TextXAlignment.Right
		rows[i] = { frame = row, label = label, value = value }
	end
	note = text(content, 13, 20, false)
	note.TextColor3 = Theme.COLORS.ACCENT

	gui.Parent = playerGui
	card = frame
	scale = newScale
end

function MonsterCard.show(content: Content)
	local frame = card
	if frame == nil then
		return
	end
	title.Text = content.title
	subtitle.Text = content.subtitle
	subtitle.TextColor3 = Theme.readable(content.color)
	rim.Color = content.color
	hpBar.frame.Visible = content.hp ~= nil
	if content.hp then
		local hp = content.hp
		Theme.setBar(
			hpBar,
			hp.current / math.max(1, hp.max),
			`{ShortNumber.format(hp.current)} / {ShortNumber.format(hp.max)} HP`
		)
	end
	for i, row in rows do
		local data = content.rows[i]
		row.frame.Visible = data ~= nil
		if data then
			row.label.Text = data.label
			row.value.Text = data.value
		end
	end
	note.Visible = content.note ~= ""
	note.Text = content.note
	frame.Visible = true
end

-- Place la fiche à côté du point désigné, toujours entière à l'écran
function MonsterCard.moveTo(point: Vector2)
	local frame, uiScale, camera = card, scale, Workspace.CurrentCamera
	if frame == nil or uiScale == nil or camera == nil then
		return
	end
	local viewport = camera.ViewportSize
	uiScale.Scale = math.clamp(math.min(viewport.X / 1100, viewport.Y / 620), 0.75, 1)
	local size = frame.AbsoluteSize
	local x, y = point.X + CURSOR_OFFSET.X, point.Y + CURSOR_OFFSET.Y
	if x + size.X + MARGIN > viewport.X then
		x = point.X - CURSOR_OFFSET.X - size.X
	end
	y = math.clamp(y, MARGIN, math.max(MARGIN, viewport.Y - size.Y - MARGIN))
	frame.Position = UDim2.fromOffset(math.max(MARGIN, x), y)
end

function MonsterCard.hide()
	if card then
		card.Visible = false
	end
end

return MonsterCard
