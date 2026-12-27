--!strict
-- TouchActions : boutons ronds « Courir » et « Monture » (écrans tactiles), à la place de ceux de ContextActionService.
-- Affichage et appui seulement : la règle reste dans le contrôleur qui ajoute le bouton.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local Theme = require(script.Parent.Theme)
local TouchLayout = require(script.Parent.TouchLayout)

type Action = { button: TextButton, icon: ImageLabel, spot: TouchLayout.Spot, shown: boolean }

local TouchActions = {}

local COLOR_IDLE = Theme.lighten(Theme.COLORS.PANEL, 0.12)

local screen: ScreenGui? = nil
local actions: { [string]: Action } = {}

local function refresh()
	local gui = screen
	if gui == nil then
		return
	end
	gui.Enabled = TouchLayout.isTouch() and Players.LocalPlayer:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) ~= true
	for _, action in actions do
		TouchLayout.place(action.button, action.spot)
		local size = math.floor(action.button.Size.X.Offset * 0.6)
		action.icon.Size = UDim2.fromOffset(size, size)
		action.button.Visible = action.shown
	end
end

local function getScreen(): ScreenGui
	local existing = screen
	if existing then
		return existing
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "TouchActions"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 3
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen = gui
	TouchLayout.onChanged(refresh)
	Players.LocalPlayer:GetAttributeChangedSignal(Constants.ATTRIBUTES.IS_CAPTURING):Connect(refresh)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

function TouchActions.add(id: string, icon: string, spot: TouchLayout.Spot, onPress: () -> ())
	if actions[id] then
		return
	end
	local button = Instance.new("TextButton")
	button.Name = id
	button.AutoButtonColor = false
	button.Selectable = false
	button.BackgroundColor3 = COLOR_IDLE
	button.BackgroundTransparency = 0.15
	button.Text = ""
	button.Parent = getScreen()
	Theme.round(button)
	Theme.outline(button, nil, 3)
	Theme.pressEffect(button)
	local label = Theme.icon(button, icon, 32)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	-- Dès l'appui, comme le bouton de saut
	button.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			onPress()
		end
	end)
	actions[id] = { button = button, icon = label, spot = spot, shown = true }
	refresh()
end

function TouchActions.setShown(id: string, shown: boolean)
	local action = actions[id]
	if action then
		action.shown = shown
		action.button.Visible = shown
	end
end

-- Allumé (vert) tant que l'action est en cours.
function TouchActions.setActive(id: string, active: boolean)
	local action = actions[id]
	if action then
		action.button.BackgroundColor3 = if active then Theme.COLORS.GREEN else COLOR_IDLE
	end
end

return TouchActions
