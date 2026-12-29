--!strict
-- ThanksPopup : petite carte de remerciement en bas de l'écran (cadeau d'Étoiles, invitation à mettre un like).
-- Elle ne bloque rien : ni fond sombre, ni clic hors de ses deux boutons. Purement visuel.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local PremiumConfig = require(ReplicatedStorage.Shared.Config.PremiumConfig)
local ThanksConfig = require(ReplicatedStorage.Shared.Config.ThanksConfig)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

local ThanksPopup = {}

local WIDTH, HEIGHT = 400, 92
local BOTTOM = 124 -- même place que la carte des gains d'une capture

local screen: ScreenGui? = nil
local card: Frame? = nil

function ThanksPopup.mount(playerGui: PlayerGui)
	local gui = Instance.new("ScreenGui")
	gui.Name = "Thanks"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 6
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	Theme.autoScale(gui)
	gui.Parent = playerGui
	screen = gui
end

function ThanksPopup.isShown(): boolean
	return card ~= nil
end

function ThanksPopup.hide()
	local old = card
	card = nil
	if old then
		local leave = TweenService:Create(
			old,
			TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Position = UDim2.new(0.5, 0, 1, HEIGHT + 20) }
		)
		leave.Completed:Once(function()
			old:Destroy()
		end)
		leave:Play()
	end
end

function ThanksPopup.show(onClaim: () -> (), onClose: () -> ())
	local gui = screen
	if gui == nil or card then
		return
	end
	local frame = Instance.new("Frame")
	frame.Name = "Card"
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(0.5, 0, 1, HEIGHT + 20)
	frame.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	frame.Active = true -- un clic sur la carte ne tire pas le grappin derrière elle
	frame.Parent = gui
	card = frame
	Theme.panel(frame, Theme.COLORS.GOLD, nil, 14)

	local icon = Theme.icon(frame, ":heart:", 40)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, 12, 0.5, 0)

	local title = Window.label(frame, "Thanks for playing!", 17, Theme.COLORS.ACCENT, true)
	title.Position = UDim2.fromOffset(62, 9)
	title.Size = UDim2.new(1, -62 - 36, 0, 22)
	local body = Window.label(
		frame,
		"This gift is yours. If you enjoy the game, a like and a favorite help a lot!",
		14,
		Theme.COLORS.TEXT
	)
	body.Position = UDim2.fromOffset(62, 32)
	body.Size = UDim2.new(1, -62 - 122, 0, 52)
	body.TextYAlignment = Enum.TextYAlignment.Top

	local claim = Window.button(frame, {
		text = `+{ThanksConfig.STARS} {PremiumConfig.CURRENCY_ICON}`,
		enabled = true,
		color = Theme.COLORS.GREEN,
		onClick = onClaim,
	})
	claim.Name = "Claim"
	claim.AnchorPoint = Vector2.new(1, 1)
	claim.Position = UDim2.new(1, -12, 1, -10)
	claim.Size = UDim2.fromOffset(100, 40)

	local close = Instance.new("TextButton")
	close.Name = "Close"
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -4, 0, 2)
	close.Size = UDim2.fromOffset(36, 34)
	close.BackgroundTransparency = 1
	close.Text = ""
	close.Parent = frame
	local cross = Theme.icon(close, ":cross_light:", 16)
	cross.AnchorPoint = Vector2.new(0.5, 0.5)
	cross.Position = UDim2.fromScale(0.5, 0.5)
	close.Activated:Connect(function()
		onClose()
	end)

	TweenService:Create(
		frame,
		TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.5, 0, 1, -BOTTOM) }
	):Play()
end

return ThanksPopup
