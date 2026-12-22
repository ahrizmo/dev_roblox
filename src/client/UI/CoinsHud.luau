--!strict
-- CoinsHud : compteur de pièces (en haut à droite) et gains qui s'envolent (« +60 💰 »).
-- Affiche le solde répliqué par le serveur (attribut Coins) : purement visuel.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Constants = require(ReplicatedStorage.Shared.Constants)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local Theme = require(script.Parent.Theme)

local CoinsHud = {}

local counter: TextLabel? = nil
local counterScale: UIScale? = nil
local gui: ScreenGui? = nil
local shown = 0
local countTween: Tween? = nil
local displayed = Instance.new("NumberValue") -- valeur animée du compteur

function CoinsHud.mount(playerGui: PlayerGui)
	local screen = Instance.new("ScreenGui")
	screen.Name = "CoinsHud"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 5

	Theme.autoScale(screen)

	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(1, 0)
	frame.Position = UDim2.new(1, -16, 0, 56)
	frame.Size = UDim2.fromOffset(180, 46)
	frame.Parent = screen
	Theme.panel(frame, nil, nil, 14)

	-- Grosse pièce dorée qui dépasse à gauche du compteur
	local coin = Theme.coin(frame, 54)
	coin.AnchorPoint = Vector2.new(0.5, 0.5)
	coin.Position = UDim2.new(0, 14, 0.5, 0)

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -60, 1, -14)
	label.Position = UDim2.fromOffset(46, 7)
	label.BackgroundTransparency = 1
	label.Font = Theme.FONT_TITLE
	label.TextScaled = true
	label.TextColor3 = Theme.COLORS.ACCENT
	label.TextXAlignment = Enum.TextXAlignment.Right
	label.Text = "0"
	label.Parent = frame
	Theme.stroke(label, 2)
	local scale = Instance.new("UIScale")
	scale.Parent = frame

	screen.Parent = playerGui
	gui = screen
	counter = label
	counterScale = scale

	displayed.Changed:Connect(function(value: number)
		label.Text = Theme.number(value)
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

-- Texte qui monte au centre de l'écran puis disparaît : « +60 💰 Capture : Mousselin ».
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
	pop.Font = Theme.FONT_BOLD
	pop.TextScaled = true
	Theme.textOutline(pop)
	pop.TextColor3 = if positive then Theme.COLORS.ACCENT else Theme.COLORS.RED
	pop.Text = `{if positive then "+" else "-"}{Theme.number(amount)} {EconomyConfig.CURRENCY_ICON}  {reason}`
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
