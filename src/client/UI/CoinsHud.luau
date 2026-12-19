--!strict
-- CoinsHud : compteur de pièces (en haut à droite) et gains qui s'envolent (« +60 🪙 »).
-- Affiche le solde répliqué par le serveur (attribut Coins) : purement visuel.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Constants = require(ReplicatedStorage.Shared.Constants)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)

local CoinsHud = {}

local counter: TextLabel? = nil
local counterScale: UIScale? = nil
local gui: ScreenGui? = nil
local shown = 0
local countTween: Tween? = nil
local displayed = Instance.new("NumberValue") -- valeur animée du compteur

local function format(value: number): string
	local text = tostring(math.floor(value))
	local formatted = text:reverse():gsub("(%d%d%d)", "%1 "):reverse()
	return (formatted:gsub("^ ", ""))
end

function CoinsHud.mount(playerGui: PlayerGui)
	local screen = Instance.new("ScreenGui")
	screen.Name = "CoinsHud"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 5

	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(1, 0)
	frame.Position = UDim2.new(1, -16, 0, 56)
	frame.Size = UDim2.fromOffset(170, 40)
	frame.BackgroundColor3 = Color3.fromRGB(20, 22, 32)
	frame.BackgroundTransparency = 0.25
	frame.Parent = screen
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 205, 80)
	stroke.Thickness = 2
	stroke.Parent = frame

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -20, 1, 0)
	label.Position = UDim2.fromOffset(10, 0)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 225, 120)
	label.TextXAlignment = Enum.TextXAlignment.Right
	label.Text = `0 {EconomyConfig.CURRENCY_ICON}`
	label.Parent = frame
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 6)
	padding.PaddingBottom = UDim.new(0, 6)
	padding.Parent = label
	local scale = Instance.new("UIScale")
	scale.Parent = frame

	screen.Parent = playerGui
	gui = screen
	counter = label
	counterScale = scale

	displayed.Changed:Connect(function(value: number)
		label.Text = `{format(value)} {EconomyConfig.CURRENCY_ICON}`
	end)

	local player = Players.LocalPlayer
	local function sync()
		local coins = player:GetAttribute(Constants.ATTRIBUTES.COINS)
		CoinsHud.setTotal(if typeof(coins) == "number" then coins else 0)
	end
	player:GetAttributeChangedSignal(Constants.ATTRIBUTES.COINS):Connect(sync)
	sync()
end

-- Anime le compteur jusqu'au nouveau total.
function CoinsHud.setTotal(total: number)
	if total == shown then
		return
	end
	local gained = total > shown
	shown = total
	if countTween then
		countTween:Cancel()
	end
	local tween = TweenService:Create(displayed, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { Value = total })
	countTween = tween
	tween:Play()
	local scale = counterScale
	if scale and gained then
		scale.Scale = 1.15
		TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
end

-- Texte qui monte au centre de l'écran puis disparaît : « +60 🪙 Capture : Mousselin ».
function CoinsHud.popGain(amount: number, reason: string, positive: boolean)
	local screen = gui
	if screen == nil then
		return
	end
	local pop = Instance.new("TextLabel")
	pop.AnchorPoint = Vector2.new(0.5, 0.5)
	pop.Position = UDim2.fromScale(0.5, 0.42)
	pop.Size = UDim2.new(0.5, 0, 0, 34)
	pop.BackgroundTransparency = 1
	pop.Font = Enum.Font.GothamBlack
	pop.TextScaled = true
	pop.TextStrokeTransparency = 0.3
	pop.TextColor3 = if positive then Color3.fromRGB(255, 220, 90) else Color3.fromRGB(240, 120, 110)
	pop.Text = `{if positive then "+" else "-"}{format(amount)} {EconomyConfig.CURRENCY_ICON}  {reason}`
	pop.Parent = screen
	local info = TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService
		:Create(pop, info, { Position = UDim2.fromScale(0.5, 0.3), TextTransparency = 1, TextStrokeTransparency = 1 })
		:Play()
	task.delay(1.7, function()
		pop:Destroy()
	end)
end

function CoinsHud.getCounter(): TextLabel?
	return counter
end

return CoinsHud
