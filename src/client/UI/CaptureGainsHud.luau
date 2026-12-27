--!strict
-- CaptureGainsHud : carte des gains d'une capture, en bas de l'écran : pièces, EXP de monstre, bonus obtenus, et barre
-- d'EXP qui monte vers le prochain niveau de l'espèce capturée.
-- Les niveaux montent tout seuls : barre pleine = niveau suivant. Les monstres posés sur la base reçoivent aussi de l'EXP.
-- Purement visuel : tous les montants viennent du serveur (RewardService).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local EggGauge = require(ReplicatedStorage.Shared.Modules.EggGauge)
local GachaConfig = require(ReplicatedStorage.Shared.Config.GachaConfig)
local MonsterLevelLogic = require(ReplicatedStorage.Shared.Modules.MonsterLevelLogic)
local MutationLogic = require(ReplicatedStorage.Shared.Modules.MutationLogic)
local PremiumConfig = require(ReplicatedStorage.Shared.Config.PremiumConfig)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)
local Theme = require(script.Parent.Theme)

local CaptureGainsHud = {}

local WIDTH = 400
local BOTTOM = 124 -- au-dessus de la barre d'endurance et de la barre d'objets
local BAR_DELAY = 0.35
local BAR_TIME = 1.1
local HOLD = 4.2 -- s à l'écran
local COLOR_XP = Color3.fromRGB(96, 190, 255)
local COLOR_EGG = Color3.fromRGB(255, 176, 60)
local COLOR_LEVEL = Color3.fromRGB(140, 240, 90)
local COLOR_FIRST = Color3.fromRGB(255, 220, 50)

local screen: ScreenGui? = nil
local current: Frame? = nil

function CaptureGainsHud.mount(playerGui: PlayerGui)
	local gui = Instance.new("ScreenGui")
	gui.Name = "CaptureGains"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 6
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	Theme.autoScale(gui)
	gui.Parent = playerGui
	screen = gui
end

local function text(parent: Instance, content: string, size: number, color: Color3, order: number, font: Enum.Font?)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, 0, 0, size + 4)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.Font = font or Theme.FONT_BOLD
	label.TextSize = size
	label.TextColor3 = color
	label.TextWrapped = true
	label.RichText = true
	label.LayoutOrder = order
	label.Text = content
	label.Parent = parent
	Theme.stroke(label, 1.6)
	return label
end

local function bonusPercent(value: number): string
	return `+{math.round(value * 100)}%`
end

local function bonusText(gains: Remotes.CaptureGains): string
	local parts = {}
	if gains.streak >= 2 then
		local bonus =
			math.min(EconomyConfig.STREAK_BONUS_MAX, (gains.streak - 1) * EconomyConfig.STREAK_BONUS_PER_LEVEL)
		table.insert(parts, `:fire: Streak x{gains.streak} {bonusPercent(bonus)}`)
	end
	if gains.perfectStreak >= 1 then
		table.insert(parts, `:sparkle: Perfect {bonusPercent(EconomyConfig.getPerfectBonus(gains.perfectStreak))}`)
	end
	if gains.friendBonus > 0 then
		table.insert(parts, `:friends: Friends {bonusPercent(gains.friendBonus)}`)
	end
	if gains.coinBoost > 1 and gains.xpBoost == gains.coinBoost then
		table.insert(parts, `:bolt: {gains.coinBoost}x all`) -- court : tient sur une ligne avec les autres bonus
	elseif gains.coinBoost > 1 then
		table.insert(parts, `:coin: {gains.coinBoost}x`)
	elseif gains.xpBoost > 1 then
		table.insert(parts, `:up: {gains.xpBoost}x EXP`)
	end
	local mutation = MutationLogic.get(gains.mutation)
	if mutation then
		table.insert(parts, `{mutation.icon} {mutation.displayName} ×{mutation.coinMultiplier}`)
	end
	return table.concat(parts, "   ")
end

local function firstText(gains: Remotes.CaptureGains): string?
	local what = if gains.newSpecies and gains.newMutation
		then "New species and new mutation"
		elseif gains.newSpecies then "First capture"
		elseif gains.newMutation then "New mutation"
		else nil
	return if what
		then `:star: {what}: +{Theme.number(gains.firstCoins)} {EconomyConfig.CURRENCY_ICON}  +{Theme.number(
			gains.firstXp
		)} EXP`
		else nil
end

function CaptureGainsHud.show(gains: Remotes.CaptureGains)
	local gui = screen
	if gui == nil then
		return
	end
	if current then
		current:Destroy()
	end
	local color = Theme.readable(RarityConfig.get(gains.rarity).color)
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.Position = UDim2.new(0.5, 0, 1, -BOTTOM + 40)
	card.Size = UDim2.fromOffset(WIDTH, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.Active = false
	card.Parent = gui
	current = card
	Theme.panel(card, color, nil, 14)
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 12)
	padding.PaddingLeft = UDim.new(0, 14)
	padding.PaddingRight = UDim.new(0, 14)
	padding.Parent = card
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 4)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = card

	text(card, gains.displayName, 18, color, 1)
	local amounts = text(card, "", 26, Theme.COLORS.TEXT, 2, Theme.FONT_TITLE)
	local bonus = bonusText(gains)
	if bonus ~= "" then
		text(card, bonus, 15, Theme.COLORS.MUTED, 3)
	end
	local first = firstText(gains)
	if first then
		text(card, first, 16, COLOR_FIRST, 4)
	end

	local bar = Theme.bar(card, 22, COLOR_XP)
	bar.frame.LayoutOrder = 5
	local caption = text(card, "", 14, Theme.COLORS.MUTED, 6)
	if gains.teamXp > 0 then
		text(card, `:shield: Placed monsters: +{Theme.number(gains.teamXp)} EXP each`, 14, Theme.COLORS.MUTED, 7)
	end
	for _, up in gains.levelUps do
		text(card, `:up: {up.name} reached level {up.level}!`, 15, COLOR_LEVEL, 8)
	end
	-- Jauge d'œuf : une ligne, pour rester lisible sur téléphone
	local goal = GachaConfig.EGG_GAUGE.goal
	text(
		card,
		if gains.eggsWon > 0
			then ":egg: Free egg earned! Open it in Summon."
			else `:egg: Free egg: {gains.eggGauge} / {goal}  (+{EggGauge.pointsFor(gains.rarity)})`,
		if gains.eggsWon > 0 then 16 else 14,
		COLOR_EGG,
		9
	)
	-- Étoiles des captures : gagnée, ou temps restant (rythme limité par le serveur)
	local star = PremiumConfig.CURRENCY_ICON
	text(
		card,
		if gains.starsWon > 0 then `{star} +{gains.starsWon} Star` else `{star} Next Star in {gains.nextStarIn}s`,
		if gains.starsWon > 0 then 16 else 14,
		if gains.starsWon > 0 then COLOR_FIRST else Theme.COLORS.MUTED,
		10
	)
	local shownLevel = gains.level

	-- t : avancée de l'animation, de 0 à 1 (montants et barre montent ensemble)
	local function render(t: number)
		local coins, xp = math.floor(gains.coins * t + 0.5), math.floor(gains.xp * t + 0.5)
		amounts.Text =
			`<font color="#ffdc32">+{Theme.number(coins)} {EconomyConfig.CURRENCY_ICON}</font>     <font color="#60beff">+{Theme.number(
				xp
			)} EXP</font>`
		-- Mêmes règles que le serveur : la barre se remplit, le niveau monte, elle repart
		local level, inLevel = MonsterLevelLogic.addXp(gains.rarity, gains.level, gains.xpBefore, xp)
		local needed = MonsterLevelLogic.nextXp(gains.rarity, level)
		if level > shownLevel then
			shownLevel = level
			SoundPlayer.play("Upgrade")
		end
		if needed then
			Theme.setBar(bar, inLevel / needed, `{Theme.number(inLevel)} / {Theme.number(needed)} EXP`)
		else
			Theme.setBar(bar, 1, "Max level")
		end
		caption.Text = if level > gains.level
			then `<font color="#8cf05a">:up: Level {level}!</font>`
			elseif needed then `Level {level} → {level + 1}`
			else `Level {level} (max)`
	end
	render(0)

	local progress = Instance.new("NumberValue")
	progress.Parent = card
	progress.Changed:Connect(render)
	TweenService:Create(card, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 1, -BOTTOM) })
		:Play()
	TweenService:Create(
		progress,
		TweenInfo.new(BAR_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, BAR_DELAY),
		{ Value = 1 }
	):Play()
	task.delay(HOLD, function()
		if current ~= card then
			return
		end
		current = nil
		local leave = TweenService:Create(
			card,
			TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Position = UDim2.new(0.5, 0, 1, card.AbsoluteSize.Y + 60) }
		)
		leave:Play()
		leave.Completed:Wait()
		card:Destroy()
	end)
end

return CaptureGainsHud
