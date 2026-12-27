--!strict
-- Logo : nom du jeu sur des planches de bois, avec une couronne (écran de chargement).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local Theme = require(script.Parent.Theme)

local Logo = {}

Logo.RATIO = 0.5 -- hauteur / largeur

local function plank(parent: Instance, y: number, width: number, height: number, rotation: number, shade: number)
	local board = Instance.new("Frame")
	board.AnchorPoint = Vector2.new(0.5, 0.5)
	board.Position = UDim2.fromScale(0.5, y)
	board.Size = UDim2.fromScale(width, height)
	board.Rotation = rotation
	board.Parent = parent
	Theme.gradient(board, Theme.lighten(Theme.COLORS.WOOD, 0.12), Theme.darken(Theme.COLORS.WOOD, shade))
	Theme.corner(board, 8)
	Theme.outline(board, Theme.darken(Theme.COLORS.WOOD, 0.7), 3)
end

local function word(
	parent: Instance,
	text: string,
	y: number,
	height: number,
	top: Color3,
	bottom: Color3,
	width: number
)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, y)
	label.Size = UDim2.fromScale(0.94, height)
	label.Font = Enum.Font.LuckiestGuy
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = text
	label.ZIndex = 3
	label.Parent = parent
	Theme.stroke(label, math.max(3, width / 50))
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(top, bottom)
	gradient.Parent = label
end

function Logo.create(parent: Instance, width: number): Frame
	local logo = Instance.new("Frame")
	logo.Name = "Logo"
	logo.BackgroundTransparency = 1
	logo.Size = UDim2.fromOffset(width, width * Logo.RATIO)
	logo.Parent = parent
	plank(logo, 0.42, 0.82, 0.4, -2, 0.25)
	plank(logo, 0.74, 0.94, 0.4, 1.5, 0.35)

	local crown = Theme.icon(logo, ":crown:", math.floor(width * 0.2))
	crown.AnchorPoint = Vector2.new(0.5, 0.5)
	crown.Position = UDim2.fromScale(0.5, 0.08)
	crown.ZIndex = 2

	-- Premier mot en blanc, le reste en violet (deux lignes)
	local first, rest = Constants.GAME_NAME:upper():match("^(%S+)%s+(.+)$")
	local purple = Theme.COLORS.PURPLE
	word(logo, first or Constants.GAME_NAME, 0.42, 0.46, Color3.new(1, 1, 1), Color3.fromRGB(190, 205, 235), width)
	word(logo, rest or "", 0.76, 0.46, Theme.lighten(purple, 0.55), purple, width)
	return logo
end

return Logo
