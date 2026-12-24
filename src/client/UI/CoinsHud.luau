--!strict
-- CoinsHud : compteur de pièces (en haut à droite) et gains qui s'envolent (« +60 💰 »).
-- Affiche le solde répliqué par le serveur (attribut Coins) : purement visuel.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Constants = require(ReplicatedStorage.Shared.Constants)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local Theme = require(script.Parent.Theme)

local CoinsHud = {}

local NARROW_WIDTH = 900 -- largeur (avant mise à l'échelle) sous laquelle le compteur descend

local counter: TextLabel? = nil
local coinScale: UIScale? = nil
local gui: ScreenGui? = nil
local shown = 0
local countTween: Tween? = nil
local displayed = Instance.new("NumberValue") -- valeur animée du compteur

function CoinsHud.mount(playerGui: PlayerGui)
	local screen = Instance.new("ScreenGui")
	screen.Name = "CoinsHud"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 5
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local screenScale = Theme.autoScale(screen)

	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(1, 0)
	frame.Size = UDim2.fromOffset(156, 40)
	frame.Parent = screen
	local inner = Theme.metal(frame, 13)

	-- En haut, à l'écart du bord droit. Écran étroit (téléphone vertical) : plus bas, sous le bandeau de combat
	local function place()
		local camera = Workspace.CurrentCamera
		local width = (if camera then camera.ViewportSize.X else 1280) / screenScale.Scale
		frame.Position = if width < NARROW_WIDTH then UDim2.new(1, -16, 0, 66) else UDim2.new(1, -56, 0, 14)
	end
	place()
	screenScale:GetPropertyChangedSignal("Scale"):Connect(place)
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			task.defer(place) -- après la mise à jour de l'échelle
		end)
	end

	-- Grosse pièce dorée qui dépasse à gauche du compteur
	local coin = Theme.coin(frame, 46)
	coin.AnchorPoint = Vector2.new(0.5, 0.5)
	coin.Position = UDim2.new(0, 11, 0.5, 0)
	coin.ZIndex = 3

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -44, 1, -6)
	label.Position = UDim2.fromOffset(34, 3)
	label.BackgroundTransparency = 1
	label.Font = Theme.FONT_TITLE
	label.TextScaled = true
	label.TextColor3 = Theme.COLORS.ACCENT
	label.TextXAlignment = Enum.TextXAlignment.Right
	label.Text = "0"
	label.ZIndex = 3
	label.Parent = inner
	Theme.stroke(label, 2)
	local scale = Instance.new("UIScale")
	scale.Parent = coin

	screen.Parent = playerGui
	gui = screen
	counter = label
	coinScale = scale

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
		countTween = nil
	end
	-- Dépense : le nouveau solde s'affiche tout de suite
	if not gained then
		displayed.Value = total
		return
	end
	local tween = TweenService:Create(displayed, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { Value = total })
	countTween = tween
	tween:Play()
	local scale = coinScale
	if scale then
		scale.Scale = 1.3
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
