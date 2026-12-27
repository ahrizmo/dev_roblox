--!strict
-- CampaignEndingScreen : écran de fin de la Campagne, affiché quand la dernière vague est gagnée.
-- Titre, équipe victorieuse, bilan du joueur, puis « Endless Mode » ou « Keep playing ». Affichage seul : le bilan
-- vient du serveur (CampaignEnding) et les récompenses sont déjà versées. Essai : menu Test > « Écran de fin de Campagne ».
-- Tout apparaît dans l'ordre ; un clic montre tout de suite le reste. Une capture en cours passe devant : l'écran attend sa fin.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local BattleRewards = require(ReplicatedStorage.Shared.Modules.BattleRewards)
local CampaignConfig = require(ReplicatedStorage.Shared.Config.CampaignConfig)
local CampaignEnding = require(ReplicatedStorage.Shared.Modules.CampaignEnding)
local Constants = require(ReplicatedStorage.Shared.Constants)
local ModelPreview = require(script.Parent.ModelPreview)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local MutationLogic = require(ReplicatedStorage.Shared.Modules.MutationLogic)
local QualityManager = require(script.Parent.Parent.Effects.QualityManager)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)
local SummonArtConfig = require(ReplicatedStorage.Shared.Config.SummonArtConfig)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

export type Callbacks = {
	endless: () -> (),
	waitForCapture: () -> (), -- rend la main une fois la capture et sa scène terminées
}

type Piece = { frame: Frame, x: number, y: number, fall: number, sway: number, phase: number, spin: number }

local CampaignEndingScreen = {}

local CAPTURING = Constants.ATTRIBUTES.IS_CAPTURING
-- Dimensions avant mise à l'échelle ; tout est ensuite réduit ou agrandi pour tenir dans l'écran
local LANDSCAPE = Vector2.new(980, 560)
local PORTRAIT = Vector2.new(500, 860)
local TROPHY_HEIGHT = 84 -- masqué sur un écran bas : le reste y gagne en taille
local LOW_SCREEN = 480 -- pixels
local MAX_SCALE = 1.25
local CARD = Vector2.new(112, 150)
local LONG_NAME = 16 -- lettres qui tiennent sur une ligne de carte
local FIRST_DELAY = 0.5 -- secondes avant la première carte
local STEP_DELAY = 0.16 -- entre deux éléments
local COUNT_TIME = 0.8 -- secondes pour faire monter un nombre
local CONFETTI = 70
local CONFETTI_COLORS = {
	Theme.COLORS.ACCENT,
	Theme.COLORS.GREEN,
	Theme.COLORS.BLUE,
	Theme.COLORS.PURPLE,
	Theme.COLORS.RED,
	Theme.COLORS.ORANGE,
}

local open = false

local function text(parent: Instance, content: string, size: number, font: Enum.Font?): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = font or Theme.FONT_TITLE
	label.Text = content
	label.TextColor3 = Theme.COLORS.TEXT
	label.TextSize = size
	label.TextWrapped = true
	label.Parent = parent
	Theme.stroke(label, 2)
	return label
end

local function art(parent: Instance, id: string): ImageLabel
	local label = Instance.new("ImageLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.BackgroundTransparency = 1
	label.Image = id
	label.ImageColor3 = Theme.COLORS.GOLD
	label.Parent = parent
	return label
end

local function row(parent: Instance, name: string, order: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.LayoutOrder = order
	frame.Parent = parent
	return frame
end

local function grid(parent: Instance, cell: Vector2)
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(cell.X, cell.Y)
	layout.CellPadding = UDim2.fromOffset(10, 10)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = parent
end

-- Case d'une grille : son contenu grossit au moment d'apparaître, sans déplacer les autres
local function cell(parent: Instance, order: number): (Frame, UIScale)
	local holder = row(parent, "Cell", order)
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.AnchorPoint = Vector2.new(0.5, 0.5)
	body.Position = UDim2.fromScale(0.5, 0.5)
	body.Size = UDim2.fromScale(1, 1)
	body.Parent = holder
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = body
	return body, scale
end

local function drawMember(card: Frame, member: CampaignEnding.Member)
	local def = MonsterConfig.get(member.id)
	if def == nil then
		return
	end
	local color = Theme.readable(RarityConfig.get(def.rarity).color)
	Theme.panel(card, color, Theme.darken(color, 0.55), 12)
	ModelPreview.monsterThumb(card, member.id, CARD.X - 8)
	local mutation = MutationLogic.get(member.mutation)
	local species = def.displayName
	if #species > LONG_NAME then
		species = species:gsub("%-", "-\n", 1) -- coupé au trait d'union, jamais au milieu d'un mot
	end
	local name = text(card, if mutation then `{mutation.displayName} {species}` else species, 13)
	name.Position = UDim2.fromOffset(1, CARD.Y - 46)
	name.Size = UDim2.new(1, -2, 0, 42)
	name.ZIndex = 3
	if member.level > 0 then
		local level = text(card, `Lv. {member.level}`, 15)
		level.TextColor3 = Theme.COLORS.ACCENT
		level.TextXAlignment = Enum.TextXAlignment.Left
		level.Position = UDim2.fromOffset(8, 4)
		level.Size = UDim2.fromOffset(60, 20)
		level.ZIndex = 3
	end
end

function CampaignEndingScreen.show(summary: CampaignEnding.Summary, callbacks: Callbacks)
	if open then
		return
	end
	open = true
	local player = Players.LocalPlayer
	-- Le joueur peut avoir gagné pendant qu'il explore : ni capture ni ouverture d'œuf n'est interrompue
	callbacks.waitForCapture()
	if Window.isAnyOpen() then
		Window.close()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "CampaignEnding"
	gui.DisplayOrder = 58 -- sous la séquence d'ouverture (60)
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- Voile qui reçoit tous les clics : rien ne passe au jeu
	local veil = Instance.new("TextButton")
	veil.Name = "Veil"
	veil.Text = ""
	veil.AutoButtonColor = false
	veil.Modal = true
	veil.BackgroundColor3 = Color3.fromRGB(10, 10, 34)
	veil.BackgroundTransparency = 1
	veil.BorderSizePixel = 0
	veil.Size = UDim2.fromScale(1, 1)
	veil.Parent = gui

	local rays = art(gui, SummonArtConfig.RAYS)
	rays.ImageTransparency = 0.72
	local glow = art(gui, SummonArtConfig.GLOW)
	glow.ImageTransparency = 0.45
	local confetti = row(gui, "Confetti", 0)
	confetti.Size = UDim2.fromScale(1, 1)
	confetti.ZIndex = 2

	local canvas = row(gui, "Canvas", 0)
	canvas.AnchorPoint = Vector2.new(0.5, 0.5)
	canvas.Position = UDim2.fromScale(0.5, 0.5)
	canvas.ZIndex = 3
	local canvasScale = Instance.new("UIScale")
	canvasScale.Parent = canvas
	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 10)
	list.Parent = canvas

	local trophyRow = row(canvas, "Trophy", 1)
	trophyRow.Size = UDim2.new(1, 0, 0, TROPHY_HEIGHT)
	local trophy = Theme.icon(trophyRow, ":trophy:", TROPHY_HEIGHT)
	trophy.AnchorPoint = Vector2.new(0.5, 0.5)
	trophy.Position = UDim2.fromScale(0.5, 0.5)

	local titleRow = row(canvas, "Title", 2)
	titleRow.Size = UDim2.new(1, 0, 0, 56)
	local title = text(titleRow, "CAMPAIGN COMPLETE!", 54)
	title.TextColor3 = Theme.COLORS.ACCENT
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromScale(0.5, 0.5)
	title.Size = UDim2.fromScale(1, 1)
	local titleScale = Instance.new("UIScale")
	titleScale.Scale = 0
	titleScale.Parent = title

	local last = CampaignConfig.LAST_WAVE
	local headline = if summary.first
		then `Your base held through all {last} waves.`
		else `Wave {last} defeated once more!`
	local reward = if summary.reward > 0 then `Final reward: +{Theme.number(summary.reward)} :coin:` else ""
	local subtitle = text(canvas, "", 20, Theme.FONT_BOLD)
	subtitle.LayoutOrder = 3
	subtitle.Size = UDim2.new(1, 0, 0, 28)

	-- Éléments à révéler dans l'ordre
	local reveals: { () -> () } = {}
	local instant = false
	local function pop(scale: UIScale)
		if instant then
			scale.Scale = 1
			return
		end
		scale.Scale = 0.4
		TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end

	local team = row(canvas, "Team", 4)
	grid(team, CARD)
	for index, member in summary.team do
		local card, scale = cell(team, index)
		drawMember(card, member)
		table.insert(reveals, function()
			pop(scale)
			if not instant then
				SoundPlayer.play("OpeningCard")
			end
		end)
	end

	local stats = row(canvas, "Stats", 5)
	grid(stats, Vector2.new(232, 74))
	local values: { { icon: string, title: string, value: number, suffix: string } } = {
		{ icon = ":crown:", title = "Bosses defeated", value = summary.bosses, suffix = "" },
		{ icon = ":coin:", title = "Campaign Coins", value = summary.coins, suffix = "" },
		{ icon = ":paw:", title = "Captures", value = summary.captures, suffix = "" },
		{ icon = ":book:", title = "Bestiary", value = summary.species, suffix = ` / {summary.speciesTotal}` },
	}
	for index, spec in values do
		local tile, scale = cell(stats, index)
		Theme.panel(tile, nil, nil, 12)
		local icon = Theme.icon(tile, spec.icon, 46)
		icon.AnchorPoint = Vector2.new(0, 0.5)
		icon.Position = UDim2.new(0, 10, 0.5, 0)
		local caption = text(tile, spec.title, 15, Theme.FONT_BOLD)
		caption.TextColor3 = Theme.COLORS.MUTED
		caption.TextXAlignment = Enum.TextXAlignment.Left
		caption.Position = UDim2.fromOffset(66, 9)
		caption.Size = UDim2.new(1, -72, 0, 20)
		local value = text(tile, "0", 26)
		value.TextXAlignment = Enum.TextXAlignment.Left
		value.Position = UDim2.fromOffset(66, 32)
		value.Size = UDim2.new(1, -72, 0, 32)
		table.insert(reveals, function()
			pop(scale)
			task.spawn(function()
				local start = os.clock()
				while not instant and gui.Parent and os.clock() - start < COUNT_TIME do
					local k = (os.clock() - start) / COUNT_TIME
					value.Text = Theme.number(spec.value * (1 - (1 - k) ^ 3)) .. spec.suffix
					RunService.Heartbeat:Wait()
				end
				value.Text = Theme.number(spec.value) .. spec.suffix
			end)
		end)
	end

	local note = text(
		canvas,
		`Thank you for playing! Waves {BattleRewards.playableWave(last + 1)} to {last} can be replayed at any time.`,
		16,
		Theme.FONT_BOLD
	)
	note.TextColor3 = Theme.COLORS.MUTED
	note.LayoutOrder = 6
	note.Size = UDim2.new(1, 0, 0, 40)

	local buttons = row(canvas, "Buttons", 7)
	buttons.Visible = false
	grid(buttons, Vector2.new(230, 52))
	local buttonsHolder = row(canvas, "ButtonsSpace", 8) -- garde la place des boutons tant qu'ils sont cachés
	buttonsHolder.Size = UDim2.new(1, 0, 0, 52)

	local connections: { RBXScriptConnection } = {}
	local function close()
		if not open then
			return
		end
		open = false
		for _, connection in connections do
			connection:Disconnect()
		end
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
			GuiService.SelectedObject = nil
		end
		gui:Destroy()
	end
	local endless = Window.button(buttons, {
		text = ":infinity:  Endless Mode",
		enabled = true,
		color = Theme.COLORS.PURPLE,
		onClick = function()
			SoundPlayer.play("UiClick")
			close()
			callbacks.endless()
		end,
	})
	endless.LayoutOrder = 1
	local keep = Window.button(buttons, {
		text = "Keep playing",
		enabled = true,
		color = Theme.COLORS.GREEN,
		onClick = function()
			SoundPlayer.play("UiClick")
			close()
		end,
	})
	keep.LayoutOrder = 2

	local function layout()
		local screen = gui.AbsoluteSize
		if screen.X < 1 or screen.Y < 1 then
			return
		end
		local portrait = screen.Y > screen.X
		local low = screen.Y < LOW_SCREEN
		local size = if portrait then PORTRAIT else LANDSCAPE
		trophyRow.Visible = not low
		if low then
			size -= Vector2.new(0, TROPHY_HEIGHT)
		end
		title.TextSize = if portrait then 42 else 54
		subtitle.Text = if reward == "" then headline else `{headline}{if portrait then "\n" else " "}{reward}`
		subtitle.Size = UDim2.new(1, 0, 0, if portrait then 50 else 28)
		local columns = if portrait then 4 else 8
		local teamRows = math.ceil(#summary.team / columns)
		team.Visible = teamRows > 0
		team.Size = UDim2.new(1, 0, 0, teamRows * (CARD.Y + 10) - 10)
		stats.Size = UDim2.new(1, 0, 0, if portrait then 158 else 74)
		buttons.Size = UDim2.new(1, 0, 0, 52)
		canvas.Size = UDim2.fromOffset(size.X, size.Y)
		canvasScale.Scale = math.min(screen.X * 0.94 / size.X, screen.Y * 0.95 / size.Y, MAX_SCALE)
		local center = UDim2.fromScale(0.5, if portrait then 0.2 else 0.24)
		local reach = math.max(screen.X, screen.Y)
		rays.Position, glow.Position = center, center
		rays.Size = UDim2.fromOffset(reach * 1.3, reach * 1.3)
		glow.Size = UDim2.fromOffset(reach * 0.7, reach * 0.7)
	end

	-- Confettis en petits carrés (style en blocs), aucun en mode Performance
	local rng = Random.new()
	local pieces: { Piece } = {}
	if QualityManager.getLevel() ~= "minimal" then
		for index = 1, QualityManager.burstCount(CONFETTI) do
			local frame = Instance.new("Frame")
			frame.BorderSizePixel = 0
			frame.BackgroundColor3 = CONFETTI_COLORS[index % #CONFETTI_COLORS + 1]
			local side = rng:NextInteger(6, 13)
			frame.Size = UDim2.fromOffset(side, side)
			frame.Position = UDim2.fromScale(0, -1)
			frame.Parent = confetti
			table.insert(pieces, {
				frame = frame,
				x = rng:NextNumber(),
				y = rng:NextNumber(-1.1, -0.05),
				fall = rng:NextNumber(0.12, 0.28),
				sway = rng:NextNumber(0.005, 0.02),
				phase = rng:NextNumber(0, 6),
				spin = rng:NextNumber(-180, 180),
			})
		end
	end

	gui.Parent = player:WaitForChild("PlayerGui")
	layout()
	TweenService:Create(veil, TweenInfo.new(0.4), { BackgroundTransparency = 0.18 }):Play()
	SoundPlayer.play("OpeningChimeDivine")
	pop(titleScale)

	local clock = 0
	table.insert(
		connections,
		RunService.RenderStepped:Connect(function(dt)
			clock += dt
			rays.Rotation = clock * 8
			for _, piece in pieces do
				piece.y += piece.fall * dt
				if piece.y > 1.05 then
					piece.y = -0.05
					piece.x = rng:NextNumber()
				end
				piece.frame.Position =
					UDim2.fromScale(piece.x + piece.sway * math.sin(clock * 2 + piece.phase), piece.y)
				piece.frame.Rotation = piece.spin * clock
			end
		end)
	)
	table.insert(connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout))
	-- Un grappin déjà lancé peut accrocher : le mini-jeu passe devant, l'écran revient ensuite
	local function yieldToCapture()
		if player:GetAttribute(CAPTURING) == true then
			gui.Enabled = false
			return
		end
		callbacks.waitForCapture()
		gui.Enabled = true
	end
	table.insert(connections, player:GetAttributeChangedSignal(CAPTURING):Connect(yieldToCapture))
	table.insert(
		connections,
		veil.Activated:Connect(function()
			instant = true
		end)
	)

	task.spawn(function()
		local function pause(duration: number)
			local start = os.clock()
			while open and not instant and os.clock() - start < duration do
				RunService.Heartbeat:Wait()
			end
		end
		pause(FIRST_DELAY)
		for _, reveal in reveals do
			if gui.Parent == nil then
				return
			end
			reveal()
			pause(STEP_DELAY)
		end
		pause(COUNT_TIME)
		if gui.Parent == nil then
			return
		end
		buttonsHolder.Visible = false
		buttons.Visible = true
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = keep
		end
	end)
end

return CampaignEndingScreen
