--!strict
-- LoadingScreen : écran de chargement affiché au lancement, retiré (fondu) quand le serveur a chargé la progression
-- du joueur (attribut DataLoaded), ou au bout de MAX_WAIT secondes pour ne jamais bloquer le joueur.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Constants = require(ReplicatedStorage.Shared.Constants)
local Theme = require(script.Parent.Theme)

local MAX_WAIT = 20

local LoadingScreen = {}

function LoadingScreen.show()
	local player = Players.LocalPlayer
	if player:GetAttribute(Constants.ATTRIBUTES.DATA_LOADED) == true then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "LoadingScreen"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 100

	local background = Instance.new("Frame")
	background.Size = UDim2.fromScale(1, 1)
	background.BackgroundColor3 = Theme.COLORS.PANEL_DARK
	background.Parent = gui

	local title = Instance.new("TextLabel")
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromScale(0.5, 0.45)
	title.Size = UDim2.fromScale(0.8, 0.12)
	title.BackgroundTransparency = 1
	title.Font = Theme.FONT_TITLE
	title.TextScaled = true
	title.TextColor3 = Theme.COLORS.ACCENT
	title.TextStrokeColor3 = Theme.COLORS.OUTLINE
	title.TextStrokeTransparency = 0
	title.Text = Constants.GAME_NAME
	title.Parent = background

	local status = Instance.new("TextLabel")
	status.AnchorPoint = Vector2.new(0.5, 0)
	status.Position = UDim2.fromScale(0.5, 0.56)
	status.Size = UDim2.fromScale(0.8, 0.05)
	status.BackgroundTransparency = 1
	status.Font = Theme.FONT_BOLD
	status.TextScaled = true
	status.TextColor3 = Theme.COLORS.MUTED
	status.Text = "Chargement de ta progression…"
	status.Parent = background

	-- Petits blocs qui s'allument tour à tour (chargement façon arcade)
	local dots = Instance.new("Frame")
	dots.AnchorPoint = Vector2.new(0.5, 0)
	dots.Position = UDim2.fromScale(0.5, 0.64)
	dots.Size = UDim2.fromOffset(5 * 26, 18)
	dots.BackgroundTransparency = 1
	dots.Parent = background
	local blocks: { Frame } = {}
	for i = 1, 5 do
		local block = Instance.new("Frame")
		block.Position = UDim2.fromOffset((i - 1) * 26 + 4, 0)
		block.Size = UDim2.fromOffset(18, 18)
		block.BackgroundColor3 = Theme.COLORS.PANEL
		block.BorderSizePixel = 0
		block.Parent = dots
		Theme.outline(block, nil, 2)
		table.insert(blocks, block)
	end

	gui.Parent = player:WaitForChild("PlayerGui")

	local closed = false
	task.spawn(function()
		local step = 0
		while not closed do
			step += 1
			for i, block in blocks do
				block.BackgroundColor3 = if i == (step - 1) % #blocks + 1
					then Theme.COLORS.ACCENT
					else Theme.COLORS.PANEL
			end
			task.wait(0.15)
		end
	end)
	local function close()
		if closed then
			return
		end
		closed = true
		local info = TweenInfo.new(0.5)
		TweenService:Create(background, info, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(title, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		dots.Visible = false
		local fade = TweenService:Create(status, info, { TextTransparency = 1 })
		fade:Play()
		fade.Completed:Wait()
		gui:Destroy()
	end
	player:GetAttributeChangedSignal(Constants.ATTRIBUTES.DATA_LOADED):Connect(function()
		if player:GetAttribute(Constants.ATTRIBUTES.DATA_LOADED) == true then
			close()
		end
	end)
	task.delay(MAX_WAIT, close)
end

return LoadingScreen
