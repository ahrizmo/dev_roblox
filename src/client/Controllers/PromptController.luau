--!strict
-- PromptController : invites du monde (« appuie sur E ») au style du jeu, à la place de l'affichage de Roblox.
-- Affichage seul : l'invite reste un ProximityPrompt, déclenché et vérifié par le serveur comme avant.
-- Les textes acceptent les icônes (« :lock: »), comme toute l'interface.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local KeyCap = require(script.Parent.Parent.UI.KeyCap)
local KeyLabel = require(script.Parent.Parent.UI.KeyLabel)
local Theme = require(script.Parent.Parent.UI.Theme)

type Card = { gui: BillboardGui, scale: UIScale, connections: { RBXScriptConnection } }

local HEIGHT = 62
local KEY_SIZE = 38
local TEXT_X = 62 -- début des textes, après la touche
local MIN_WIDTH, MAX_WIDTH = 170, 380
local ACTION_SIZE, OBJECT_SIZE = 20, 14

local PromptController = {}

local folder: ScreenGui
local cards: { [ProximityPrompt]: Card } = {}

local function keyText(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): string
	if inputType == Enum.ProximityPromptInputType.Touch then
		return ":tap:"
	elseif inputType == Enum.ProximityPromptInputType.Gamepad then
		return (prompt.GamepadKeyCode.Name:gsub("^Button", ""))
	end
	return KeyLabel.of(prompt.KeyboardKeyCode)
end

local function textLabel(parent: Instance, font: Enum.Font, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = font
	label.TextSize = size
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.ZIndex = 3
	label.Parent = parent
	Theme.stroke(label, 1.8)
	return label
end

local function hide(prompt: ProximityPrompt)
	local card = cards[prompt]
	if card == nil then
		return
	end
	cards[prompt] = nil
	for _, connection in card.connections do
		connection:Disconnect()
	end
	TweenService:Create(card.scale, TweenInfo.new(0.1), { Scale = 0 }):Play()
	task.delay(0.12, function()
		card.gui:Destroy()
	end)
end

local function show(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
	hide(prompt)
	local adornee = prompt.Parent
	if not (adornee and (adornee:IsA("PVInstance") or adornee:IsA("Attachment"))) then
		return
	end

	local gui = Instance.new("BillboardGui")
	gui.Name = "Prompt"
	gui.Adornee = adornee :: any
	gui.AlwaysOnTop = true
	gui.Active = true
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.SizeOffset = Vector2.new(prompt.UIOffset.X / MIN_WIDTH, prompt.UIOffset.Y / HEIGHT)

	-- Toute la carte se touche ou se clique
	local button = Instance.new("TextButton")
	button.Name = "Card"
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.fromScale(0.5, 0.5)
	button.Size = UDim2.new(1, -12, 0, HEIGHT)
	button.Text = ""
	button.AutoButtonColor = false
	button.Parent = gui
	Theme.panel(button, nil, nil, 16)
	local scale = Instance.new("UIScale")
	scale.Scale = 0.6
	scale.Parent = button

	local key = KeyCap.new(button, keyText(prompt, inputType), KEY_SIZE)
	key.Position = UDim2.fromOffset(12, 10)
	key.ZIndex = 3
	local object = textLabel(button, Theme.FONT_BOLD, OBJECT_SIZE, Theme.COLORS.MUTED)
	local action = textLabel(button, Theme.FONT_TITLE, ACTION_SIZE, Theme.COLORS.TEXT)

	-- Maintien : le fond de la carte se remplit de gauche à droite
	local hold = Instance.new("Frame")
	hold.Name = "Hold"
	hold.Size = UDim2.fromScale(0, 1)
	hold.BackgroundColor3 = Theme.COLORS.GREEN
	hold.BackgroundTransparency = 0.25
	hold.Visible = false
	hold.Parent = button
	Theme.corner(hold, 16)

	local function layout()
		object.Text, action.Text = prompt.ObjectText, prompt.ActionText
		local bounds = Vector2.new(MAX_WIDTH, HEIGHT)
		local width = math.max(
			TextService:GetTextSize(prompt.ActionText, ACTION_SIZE, Theme.FONT_TITLE, bounds).X,
			TextService:GetTextSize(prompt.ObjectText, OBJECT_SIZE, Theme.FONT_BOLD, bounds).X
		)
		local total = math.clamp(TEXT_X + width + 22, MIN_WIDTH, MAX_WIDTH)
		gui.Size = UDim2.fromOffset(total + 12, HEIGHT + 16)
		object.Visible = prompt.ObjectText ~= ""
		object.Position = UDim2.fromOffset(TEXT_X, 9)
		object.Size = UDim2.new(1, -TEXT_X - 12, 0, 18)
		action.Position = UDim2.fromOffset(TEXT_X, if object.Visible then 28 else 18)
		action.Size = UDim2.new(1, -TEXT_X - 12, 0, 26)
	end
	layout()

	local filling: Tween? = nil
	local pressed = false
	local function release()
		if pressed then
			pressed = false
			prompt:InputHoldEnd()
		end
	end
	local function isPress(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
	end
	local connections = {
		prompt:GetPropertyChangedSignal("ActionText"):Connect(layout),
		prompt:GetPropertyChangedSignal("ObjectText"):Connect(layout),
		prompt.PromptButtonHoldBegan:Connect(function()
			hold.Size = UDim2.fromScale(0, 1)
			hold.Visible = true
			local info = TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear)
			filling = TweenService:Create(hold, info, { Size = UDim2.fromScale(1, 1) });
			(filling :: Tween):Play()
		end),
		prompt.PromptButtonHoldEnded:Connect(function()
			if filling then
				filling:Cancel()
			end
			hold.Visible = false
		end),
		prompt.Triggered:Connect(function()
			scale.Scale = 0.9
			TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end),
		button.InputBegan:Connect(function(input)
			if isPress(input) and input.UserInputState ~= Enum.UserInputState.Change then
				pressed = true
				prompt:InputHoldBegin()
			end
		end),
		button.InputEnded:Connect(function(input)
			if isPress(input) then
				release()
			end
		end),
	}
	button.Destroying:Connect(release)

	gui.Parent = folder
	cards[prompt] = { gui = gui, scale = scale, connections = connections }
	TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

local function restyle(instance: Instance)
	if instance:IsA("ProximityPrompt") then
		instance.Style = Enum.ProximityPromptStyle.Custom
	end
end

function PromptController.init()
	folder = Instance.new("ScreenGui")
	folder.Name = "Prompts"
	folder.ResetOnSpawn = false
	folder.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
		if prompt.Style == Enum.ProximityPromptStyle.Custom then
			show(prompt, inputType)
		end
	end)
	ProximityPromptService.PromptHidden:Connect(hide)
	Workspace.DescendantAdded:Connect(restyle)
	for _, instance in Workspace:GetDescendants() do
		restyle(instance)
	end
end

function PromptController.start() end

return PromptController
