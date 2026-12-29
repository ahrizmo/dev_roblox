--!strict
-- PurchaseThanksCard : grande carte de remerciement après un achat en Robux (pack d'Étoiles, Game Pass).
-- Affichage seul : l'achat est déjà accordé par le serveur. Elle ne bloque aucun clic et part toute seule.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

local PurchaseThanksCard = {}

local WIDTH, HEIGHT = 440, 150
local SHOWN_TIME = 6 -- s à l'écran

local screen: ScreenGui? = nil
local card: Frame? = nil

function PurchaseThanksCard.mount(playerGui: PlayerGui)
	local gui = Instance.new("ScreenGui")
	gui.Name = "PurchaseThanks"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 22 -- devant la Boutique (20) et les étoiles qui jaillissent (21)
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	Theme.autoScale(gui)
	gui.Parent = playerGui
	screen = gui
end

local function centered(parent: Instance, text: string, size: number, color: Color3, y: number, bold: boolean)
	local label = Window.label(parent, text, size, color, bold)
	label.Position = UDim2.fromOffset(16, y)
	label.Size = UDim2.new(1, -32, 0, size + 8)
	label.TextXAlignment = Enum.TextXAlignment.Center
	return label
end

-- received : ce que le joueur vient de recevoir (icônes acceptées)
function PurchaseThanksCard.show(received: string)
	local gui = screen
	if gui == nil then
		return
	end
	if card then
		card:Destroy() -- deux achats d'affilée : la nouvelle carte remplace l'ancienne
	end
	local frame = Instance.new("Frame")
	frame.Name = "Card"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.36)
	frame.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	Theme.panel(frame, Theme.COLORS.GOLD, nil, 16)
	local scale = Instance.new("UIScale")
	scale.Scale = 0.3
	scale.Parent = frame
	frame.Parent = gui
	card = frame

	local icon = Theme.icon(frame, ":heart:", 52)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0)

	-- Texte brut : un nom affiché ne doit jamais être lu comme du texte enrichi
	local title = centered(frame, `Thank you, {Players.LocalPlayer.DisplayName}!`, 23, Theme.COLORS.ACCENT, 34, true)
	title.RichText = false
	title.TextWrapped = false
	title.TextTruncate = Enum.TextTruncate.AtEnd
	centered(frame, received, 19, Theme.COLORS.TEXT, 72, true)
	centered(frame, "Your support helps us make the game even better.", 14, Theme.COLORS.TEXT, 110, false)

	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
	task.delay(SHOWN_TIME, function()
		if card ~= frame then
			return
		end
		card = nil
		local leave = TweenService:Create(
			scale,
			TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Scale = 0 }
		)
		leave.Completed:Once(function()
			frame:Destroy()
		end)
		leave:Play()
	end)
end

return PurchaseThanksCard
