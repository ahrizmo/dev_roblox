--!strict
-- StaminaBar : barre d'endurance en bas de l'écran, construite en code.
-- Se masque quand l'endurance est pleine, change de couleur quand elle est basse ou épuisée.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local SprintConfig = require(ReplicatedStorage.Shared.Config.SprintConfig)
local Theme = require(script.Parent.Theme)
local TouchLayout = require(script.Parent.TouchLayout)

local COLOR_NORMAL = Color3.fromRGB(90, 200, 255)
local COLOR_LOW = Color3.fromRGB(255, 170, 60)
local COLOR_EXHAUSTED = Color3.fromRGB(235, 70, 70)
local FILL_TWEEN = TweenInfo.new(0.12, Enum.EasingStyle.Linear)
local FADE_TWEEN = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local StaminaBar = {}

local container: CanvasGroup? = nil
local fill: Frame? = nil
local outline: UIStroke? = nil
local hideToken = 0
local visible = true

local function setVisible(value: boolean)
	local group = container
	if group == nil or value == visible then
		return
	end
	visible = value
	TweenService:Create(group, FADE_TWEEN, { GroupTransparency = if value then 0 else 1 }):Play()
	-- Le contour est dessiné hors du CanvasGroup : GroupTransparency ne le masque pas
	local stroke = outline
	if stroke then
		TweenService:Create(stroke, FADE_TWEEN, { Transparency = if value then 0 else 1 }):Play()
	end
end

function StaminaBar.mount(playerGui: PlayerGui)
	if container then
		return
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "StaminaGui"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local group = Instance.new("CanvasGroup")
	group.Name = "Container"
	group.AnchorPoint = Vector2.new(0.5, 1)
	group.Size = UDim2.new(0.28, 0, 0, 18)
	group.BackgroundColor3 = Theme.COLORS.PANEL_DARK
	group.BorderSizePixel = 0
	group.Parent = gui

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(160, 14)
	sizeConstraint.MaxSize = Vector2.new(360, 18)
	sizeConstraint.Parent = group

	Theme.corner(group, 8)
	outline = Theme.outline(group)

	local bar = Instance.new("Frame")
	bar.Name = "Fill"
	bar.Size = UDim2.fromScale(1, 1)
	bar.BackgroundColor3 = COLOR_NORMAL
	bar.BorderSizePixel = 0
	bar.Parent = group

	Theme.corner(bar, 8)
	Theme.bevel(bar) -- la couleur reste dans BackgroundColor3 (animée)

	-- Au-dessus de la case du grappin ; en tactile, la case est à droite : tout en bas
	TouchLayout.onChanged(function()
		group.Position = UDim2.new(
			0.5,
			0,
			1,
			if TouchLayout.isTouch() then -TouchLayout.bottomMargin(0.28, 0, { "Main", "Side" }) else -84
		)
	end)
	gui.Parent = playerGui
	container = group
	fill = bar
end

function StaminaBar.update(ratio: number, isSprinting: boolean, isExhausted: boolean)
	local bar = fill
	if container == nil or bar == nil then
		return
	end

	local color = if isExhausted
		then COLOR_EXHAUSTED
		elseif ratio <= SprintConfig.LOW_STAMINA_RATIO then COLOR_LOW
		else COLOR_NORMAL
	TweenService:Create(bar, FILL_TWEEN, { Size = UDim2.fromScale(ratio, 1), BackgroundColor3 = color }):Play()

	if ratio < 1 or isSprinting then
		hideToken += 1
		setVisible(true)
	else
		-- Pleine et au repos : masquer après un délai (annulé si l'endurance rebaisse entre-temps).
		hideToken += 1
		local token = hideToken
		task.delay(SprintConfig.STAMINA_BAR_HIDE_DELAY, function()
			if token == hideToken then
				setVisible(false)
			end
		end)
	end
end

return StaminaBar
