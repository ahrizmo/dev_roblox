--!strict
-- LoadingScreen : écran de chargement affiché au lancement, retiré (fondu) quand le serveur a chargé la progression
-- du joueur (attribut DataLoaded), ou au bout de MAX_WAIT secondes pour ne jamais bloquer le joueur.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Constants = require(ReplicatedStorage.Shared.Constants)
local Logo = require(script.Parent.Logo)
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

	-- CanvasGroup : tout l'écran s'efface d'un seul fondu
	local background = Instance.new("CanvasGroup")
	background.Size = UDim2.fromScale(1, 1)
	background.BorderSizePixel = 0
	background.Parent = gui
	Theme.gradient(background, Color3.fromRGB(58, 74, 170), Color3.fromRGB(22, 18, 58))

	local camera = Workspace.CurrentCamera
	local viewport = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	local logo = Logo.create(background, math.clamp(math.min(viewport.X * 0.6, viewport.Y * 0.75), 240, 560))
	logo.AnchorPoint = Vector2.new(0.5, 0.5)
	logo.Position = UDim2.fromScale(0.5, 0.38)

	local status = Instance.new("TextLabel")
	status.AnchorPoint = Vector2.new(0.5, 0)
	status.Position = UDim2.fromScale(0.5, 0.64)
	status.Size = UDim2.fromScale(0.8, 0.05)
	status.BackgroundTransparency = 1
	status.Font = Theme.FONT_BOLD
	status.TextScaled = true
	status.TextColor3 = Theme.COLORS.MUTED
	status.Text = "Chargement de ta progression…"
	status.Parent = background
	Theme.stroke(status, 2)

	-- Pastilles qui s'allument tour à tour
	local dots = Instance.new("Frame")
	dots.AnchorPoint = Vector2.new(0.5, 0)
	dots.Position = UDim2.fromScale(0.5, 0.73)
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
		Theme.round(block)
		Theme.outline(block, nil, 2)
		Theme.bevel(block)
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
		local fade = TweenService:Create(background, info, { GroupTransparency = 1 })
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
