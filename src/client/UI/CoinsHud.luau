--!strict
-- CoinsHud : compteurs d'Étoiles puis de pièces (en haut à droite) et gains qui s'envolent (« +60 💰 »).
-- Dessous, pastille du bonus d'amis (« 2 amis +20 % »), toujours visible : cadre bleu à « 0 ami +0 % ». La toucher = inviter un ami.
-- Affiche les soldes répliqués par le serveur (attributs Stars et Coins) : purement visuel.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Constants = require(ReplicatedStorage.Shared.Constants)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local Theme = require(script.Parent.Theme)
local TouchLayout = require(script.Parent.TouchLayout)

local CoinsHud = {}

local NARROW_WIDTH = 900 -- largeur (avant mise à l'échelle) sous laquelle le compteur descend

local STARS_HEIGHT = 34 -- compteur d'Étoiles, au-dessus des pièces
local STARS_GAP = 8
local FRIENDS_HEIGHT = 24
local FRIENDS_GAP = 6

local counter: TextLabel? = nil
local starLabel: TextLabel? = nil
local starScale: UIScale? = nil
local starIcon: GuiObject? = nil
local shownStars = -1 -- -1 : solde pas encore reçu
local friendsPill: Frame? = nil
local friendsLabel: TextLabel? = nil
local friendsRim: UIStroke? = nil
local inviteCallback: () -> () = function() end
local bottom = 0 -- bas du compteur, pastille comprise (unités du ScreenGui)
local STAR_COLOR = Color3.fromRGB(190, 120, 255) -- liseré violet, comme la Boutique
local movedListeners: { () -> () } = {}
local relayout: () -> () = function() end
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

	local starFrame = Instance.new("Frame")
	starFrame.Name = "Stars"
	starFrame.AnchorPoint = Vector2.new(1, 0)
	starFrame.Size = UDim2.fromOffset(156, STARS_HEIGHT)
	starFrame.Parent = screen
	local starInner = Theme.metal(starFrame, 12, STAR_COLOR)
	local star = Theme.icon(starFrame, ":star:", 42)
	star.AnchorPoint = Vector2.new(0.5, 0.5)
	star.Position = UDim2.new(0, 11, 0.5, 0)
	star.ZIndex = 3
	local starPop = Instance.new("UIScale")
	starPop.Parent = star
	starScale = starPop
	starIcon = star
	local starText = Instance.new("TextLabel")
	starText.Name = "Amount"
	starText.Size = UDim2.new(1, -44, 1, -4)
	starText.Position = UDim2.fromOffset(34, 2)
	starText.BackgroundTransparency = 1
	starText.Font = Theme.FONT_TITLE
	starText.TextScaled = true
	starText.TextColor3 = Theme.COLORS.TEXT
	starText.TextXAlignment = Enum.TextXAlignment.Right
	starText.Text = "0"
	starText.ZIndex = 3
	starText.Parent = starInner
	Theme.stroke(starText, 2)
	starLabel = starText

	-- En haut, à l'écart du bord droit. Tactile : tout en haut, à la hauteur des boutons de Roblox. Écran étroit (téléphone vertical) : plus bas, sous le bandeau de combat
	local function place()
		local camera = Workspace.CurrentCamera
		local width = (if camera then camera.ViewportSize.X else 1280) / screenScale.Scale
		local rise = TouchLayout.coinsRise(screenScale.Scale)
		local x, y = -56, 10 -- haut du compteur d'Étoiles ; les pièces sont juste dessous
		if rise > 0 then
			x, y = -16, 6 - rise / screenScale.Scale
		elseif width < NARROW_WIDTH then
			x, y = -16, 62
		end
		starFrame.Position = UDim2.new(1, x, 0, y)
		frame.Position = UDim2.new(1, x, 0, y + STARS_HEIGHT + STARS_GAP)
		local pill = friendsPill
		bottom = frame.Position.Y.Offset + frame.Size.Y.Offset + (if pill then FRIENDS_GAP + FRIENDS_HEIGHT else 0)
		for _, callback in movedListeners do
			callback()
		end
	end
	relayout = place

	local pill = Instance.new("Frame")
	pill.Name = "Friends"
	pill.AnchorPoint = Vector2.new(1, 0)
	pill.Position = UDim2.new(1, 0, 0, 4)
	pill.Size = UDim2.fromOffset(146, FRIENDS_HEIGHT)
	-- Bouton invisible un peu plus grand que la pastille : plus facile à toucher au doigt
	local invite = Instance.new("TextButton")
	invite.Name = "InviteButton"
	invite.AnchorPoint = Vector2.new(1, 0)
	invite.Position = UDim2.new(1, 0, 1, FRIENDS_GAP - 4)
	invite.Size = UDim2.fromOffset(160, FRIENDS_HEIGHT + 10)
	invite.BackgroundTransparency = 1
	invite.Text = ""
	invite.Selectable = false
	invite.Parent = frame
	Theme.pressEffect(invite)
	invite.Activated:Connect(function()
		inviteCallback()
	end)
	pill.Parent = invite
	friendsRim = Theme.panel(pill, Theme.COLORS.RIM, nil, 10)
	local pillLabel = Instance.new("TextLabel")
	pillLabel.Position = UDim2.fromOffset(20, 0)
	pillLabel.Size = UDim2.new(1, -42, 1, 0)
	pillLabel.BackgroundTransparency = 1
	pillLabel.Font = Theme.FONT_BOLD
	pillLabel.TextSize = 16
	pillLabel.TextColor3 = Theme.COLORS.TEXT
	pillLabel.Text = ""
	pillLabel.ZIndex = 2
	pillLabel.Parent = pill
	-- Icône des deux chasseurs, qui dépasse à gauche comme la pièce
	local friendsIcon = Theme.icon(pill, ":friends:", 34)
	friendsIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	friendsIcon.Position = UDim2.new(0, 6, 0.5, -1)
	friendsIcon.ZIndex = 3
	-- Petit « + » vert : la pastille se touche
	local plus = Instance.new("TextLabel")
	plus.Name = "Plus"
	plus.AnchorPoint = Vector2.new(1, 0.5)
	plus.Position = UDim2.new(1, -4, 0.5, 0)
	plus.Size = UDim2.fromOffset(17, 17)
	plus.BackgroundColor3 = Theme.COLORS.GREEN
	plus.Font = Theme.FONT_TITLE
	plus.TextSize = 17
	plus.TextColor3 = Theme.COLORS.TEXT
	plus.Text = "+"
	plus.ZIndex = 2
	plus.Parent = pill
	Theme.corner(plus, 9)
	friendsPill = pill
	friendsLabel = pillLabel

	screenScale:GetPropertyChangedSignal("Scale"):Connect(place)
	TouchLayout.onChanged(place)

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

	local function syncStars()
		local stars = player:GetAttribute(Constants.ATTRIBUTES.STARS)
		if typeof(stars) == "number" then
			CoinsHud.setStars(stars)
		end
	end
	player:GetAttributeChangedSignal(Constants.ATTRIBUTES.STARS):Connect(syncStars)
	syncStars()

	local function syncFriends()
		local count = player:GetAttribute(Constants.ATTRIBUTES.FRIEND_COUNT)
		CoinsHud.setFriends(if typeof(count) == "number" then count else 0)
	end
	player:GetAttributeChangedSignal(Constants.ATTRIBUTES.FRIEND_COUNT):Connect(syncFriends)
	syncFriends()

	-- Pendant une capture, un clic ne doit jamais ouvrir l'invitation
	local function syncCapture()
		invite.Interactable = player:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) ~= true
	end
	player:GetAttributeChangedSignal(Constants.ATTRIBUTES.IS_CAPTURING):Connect(syncCapture)
	syncCapture()
end

-- Solde d'Étoiles ; l'icône rebondit quand il monte (sauf au premier affichage)
function CoinsHud.setStars(total: number)
	local label, scale = starLabel, starScale
	if label == nil or total == shownStars then
		return
	end
	if scale and shownStars >= 0 and total > shownStars then
		scale.Scale = 1.4
		TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	shownStars = total
	label.Text = Theme.number(total)
end

-- Bonus d'amis affiché sous les pièces (0 ami = cadre bleu, pour faire connaître le bonus)
function CoinsHud.setFriends(count: number)
	local pill, label = friendsPill, friendsLabel
	if pill == nil or label == nil then
		return
	end
	local percent = math.round(EconomyConfig.getFriendBonus(count) * 100)
	label.Text = `{count} {if count == 1 then "friend" else "friends"}  +{percent}%`
	label.TextColor3 = if count > 0 then Theme.COLORS.TEXT else Theme.COLORS.MUTED
	if friendsRim then
		friendsRim.Color = if count > 0 then Theme.COLORS.GREEN else Theme.COLORS.RIM
	end
	relayout()
end

-- Appelé quand le joueur touche la pastille d'amis
function CoinsHud.onInvite(callback: () -> ())
	inviteCallback = callback
end

-- Bas du compteur, pastille d'amis comprise ; `callback` est appelé à chaque changement.
function CoinsHud.getBottom(): number
	return bottom
end

function CoinsHud.onMoved(callback: () -> ())
	table.insert(movedListeners, callback)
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
-- `icon` : autre monnaie (Étoiles), affichée un peu plus haut pour ne pas couvrir un gain de pièces simultané.
function CoinsHud.popGain(amount: number, reason: string, positive: boolean, icon: string?)
	local screen = gui
	if screen == nil then
		return
	end
	local pop = Instance.new("TextLabel")
	pop.AnchorPoint = Vector2.new(0.5, 0.5)
	pop.Position = UDim2.fromScale(0.5, if icon then 0.34 else 0.42)
	pop.Size = UDim2.new(0.5, 0, 0, 34)
	pop.BackgroundTransparency = 1
	pop.Font = Theme.FONT_BOLD
	pop.TextScaled = true
	Theme.textOutline(pop)
	pop.TextColor3 = if positive then Theme.COLORS.ACCENT else Theme.COLORS.RED
	pop.Text = `{if positive then "+" else "-"}{Theme.number(amount)} {icon or EconomyConfig.CURRENCY_ICON}  {reason}`
	pop.Parent = screen
	local info = TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(pop, info, {
		Position = UDim2.fromScale(0.5, if icon then 0.22 else 0.3),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
	task.delay(1.7, function()
		pop:Destroy()
	end)
end

-- Centre de l'icône d'Étoiles, en pixels (nil avant l'affichage)
function CoinsHud.getStarPoint(): Vector2?
	local icon = starIcon
	return if icon then icon.AbsolutePosition + icon.AbsoluteSize / 2 else nil
end

function CoinsHud.getCounter(): TextLabel?
	return counter
end

return CoinsHud
