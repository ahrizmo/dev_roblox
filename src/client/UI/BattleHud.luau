--!strict
-- BattleHud : interface du champ de bataille (deux modes). Purement visuel : tout est décidé par BattleService.
-- - Bandeau en haut au centre quand le joueur défend une voie :
--   Campagne : vague, ennemis restants + barre de progression, record.
--   Infini : temps de survie, niveau, prochain boss, éliminations, boss vaincus, pièces gagnées.
-- - Barre de vie du boss en cours (nom, capacité, état « protégé »).
-- - Santé de la base : en bas à gauche (PC), dans le bandeau en tactile.
-- - Tactile : bandeau et boss dans la bande des boutons de Roblox (TouchLayout.headerPlace), l'écran reste libre.
-- - Annonces au centre de l'écran (boss en approche, vague validée, défaite).
-- - Écran de résultat du mode infini ; fenêtre de choix du monstre d'un emplacement.
-- Mise à l'échelle : le bandeau s'adapte à la largeur de l'écran (mobile, tablette).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local AttackConfig = require(ReplicatedStorage.Shared.Config.AttackConfig)
local BattleConfig = require(ReplicatedStorage.Shared.Config.BattleConfig)
local BattleDifficulty = require(ReplicatedStorage.Shared.Modules.BattleDifficulty)
local BattleLogic = require(ReplicatedStorage.Shared.Modules.BattleLogic)
local BattleRewards = require(ReplicatedStorage.Shared.Modules.BattleRewards)
local CampaignConfig = require(ReplicatedStorage.Shared.Config.CampaignConfig)
local DefenderRoster = require(ReplicatedStorage.Shared.Modules.DefenderRoster)
local ExclusiveMonsterConfig = require(ReplicatedStorage.Shared.Config.ExclusiveMonsterConfig)
local GuideArrow = require(script.Parent.GuideArrow)
local InfiniteConfig = require(ReplicatedStorage.Shared.Config.InfiniteConfig)
local ModelPreview = require(script.Parent.ModelPreview)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local MutationLogic = require(ReplicatedStorage.Shared.Modules.MutationLogic)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ShortNumber = require(ReplicatedStorage.Shared.Modules.ShortNumber)
local Theme = require(script.Parent.Theme)
local TouchLayout = require(script.Parent.TouchLayout)
local Window = require(script.Parent.Window)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)

export type Callbacks = {
	start: () -> (),
	nextWave: () -> (),
	restart: () -> (),
	leave: () -> (),
	setAutoRetry: (enabled: boolean) -> (),
	place: (slot: number, monsterId: string) -> (),
	remove: (slot: number) -> (),
	bestTeam: () -> (),
}

export type RunSummary = {
	time: number,
	kills: number,
	bosses: number,
	coins: number,
	level: number,
	startLevel: number,
	bestLevel: number,
	bestTime: number,
	bestKills: number,
	bestBosses: number,
	starMilestones: number, -- paliers déjà payés en Étoiles
}

local PANEL_WIDTH = 360 -- bandeau volontairement petit : la route doit rester visible
local HP_WIDTH = 330
local FOOTER_WIDTH = 446 -- tactile : « Commencer », « Meilleure équipe » et « Auto » sur une ligne (tient entre joystick et grappin)

local BattleHud = {}

-- Ligne d'un boss : nom et points de vie
type BossRow = { frame: Frame, name: TextLabel, bar: Theme.Bar }

type Elements = {
	column: Frame,
	header: Frame,
	title: TextLabel,
	side: TextLabel, -- à droite du titre (ennemis restants, niveau)
	progress: Theme.Bar,
	runRow: Frame, -- mode infini : compteurs de la partie
	kills: TextLabel,
	bosses: TextLabel,
	coins: TextLabel,
	bossRows: { BossRow },
	info: TextLabel,
	primary: TextButton,
	auto: TextButton,
	bestTeam: TextButton,
	health: Frame,
	healthLabel: TextLabel,
	healthBar: Theme.Bar,
	banner: TextLabel,
	bannerStroke: UIStroke,
}

local elements: Elements? = nil
local bannerToken = 0
local primaryAction: (() -> ())? = nil
local autoRetry = false -- dernier état reçu du serveur
local hudCallbacks: Callbacks? = nil

local function formatTime(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

-- « 1 h 24 min 37 s »
local function longTime(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local text = `{s % 60}s`
	if s >= 60 then
		text = `{s // 60 % 60}m {text}`
	end
	if s >= 3600 then
		text = `{s // 3600}h {text}`
	end
	return text
end

local function makeLabel(parent: Instance, size: number, font: Enum.Font?): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = font or Theme.FONT_BOLD
	label.TextSize = size
	label.TextColor3 = Theme.COLORS.TEXT
	label.TextWrapped = true
	label.RichText = true
	label.Text = ""
	label.Parent = parent
	Theme.stroke(label, if size >= 24 then 2.5 else 1.8)
	return label
end

local function block(parent: Instance, name: string, height: number, order: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.LayoutOrder = order
	f.Size = UDim2.new(1, 0, 0, height)
	f.Parent = parent
	return f
end

-- Compteur du mode infini : icône (ou pièce) + nombre
local function counter(parent: Instance, index: number, icon: string?): TextLabel
	local cell = Instance.new("Frame")
	cell.BackgroundTransparency = 1
	cell.Position = UDim2.fromScale((index - 1) / 3, 0)
	cell.Size = UDim2.fromScale(1 / 3, 1)
	cell.Parent = parent
	if icon then
		Theme.icon(cell, icon, 18).Position = UDim2.new(0, 6, 0.5, -9)
	else
		Theme.coin(cell, 16).Position = UDim2.new(0, 7, 0.5, -8)
	end
	local label = makeLabel(cell, 14, Theme.FONT_TITLE)
	label.Position = UDim2.fromOffset(28, 0)
	label.Size = UDim2.new(1, -28, 1, 0)
	label.TextXAlignment = Enum.TextXAlignment.Left
	return label
end

function BattleHud.mount(playerGui: PlayerGui, callbacks: Callbacks)
	local screen = Instance.new("ScreenGui")
	screen.Name = "BattleHud"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 4
	screen.IgnoreGuiInset = false
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local screenScale = Theme.autoScale(screen)

	-- Colonne en haut au centre : bandeau, compteurs, boss, (vie de la base en tactile), consigne, boutons
	local column = Instance.new("Frame")
	column.Name = "Column"
	column.AnchorPoint = Vector2.new(0.5, 0)
	column.Size = UDim2.fromScale(0.92, 0)
	column.AutomaticSize = Enum.AutomaticSize.Y
	column.BackgroundTransparency = 1
	column.Visible = false
	column.Parent = screen
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(PANEL_WIDTH, math.huge)
	limit.Parent = column
	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = column

	-- Bandeau : vague (ou chrono), ennemis restants, « Quitter », fine barre de progression
	local header = block(column, "Header", 46, 1)
	Theme.panel(header, Color3.fromRGB(104, 96, 214), Color3.fromRGB(66, 58, 160), 10)
	local title = makeLabel(header, 18, Theme.FONT_TITLE)
	title.Size = UDim2.fromOffset(120, 26)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextWrapped = false
	local side = makeLabel(header, 14)
	side.AnchorPoint = Vector2.new(1, 0)
	side.TextXAlignment = Enum.TextXAlignment.Right
	local progress = Theme.bar(header, 7, Theme.COLORS.GREEN)
	progress.frame.Position = UDim2.fromOffset(10, 34)
	progress.frame.Size = UDim2.new(1, -20, 0, 7)

	-- Compteurs de la partie infinie
	local runRow = block(column, "Run", 26, 2)
	Theme.panel(runRow, Color3.fromRGB(150, 92, 245), Color3.fromRGB(74, 44, 140), 12)
	local kills = counter(runRow, 1, ":skull:")
	local bosses = counter(runRow, 2, ":demon:")
	local coins = counter(runRow, 3, nil)

	-- Boss : nom et points de vie sur une ligne (sa capacité : annonce à l'arrivée et fiche au survol)
	-- Deux lignes : un duo de boss arrive parfois en mode Infini
	local bossRows: { BossRow } = {}
	for _ = 1, 2 do
		local frame = block(column, "Boss", 30, 3)
		Theme.panel(frame, Color3.fromRGB(150, 62, 200), Color3.fromRGB(86, 32, 122), 10)
		local name = makeLabel(frame, 13)
		name.Position = UDim2.fromOffset(8, 0)
		name.Size = UDim2.new(0.52, -10, 1, 0)
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.TextWrapped = false
		name.TextTruncate = Enum.TextTruncate.AtEnd
		local bar = Theme.bar(frame, 16, Theme.COLORS.RED)
		bar.frame.AnchorPoint = Vector2.new(1, 0.5)
		bar.frame.Position = UDim2.new(1, -8, 0.5, 0)
		bar.frame.Size = UDim2.new(0.48, -4, 0, 16)
		bar.label.TextSize = 12
		table.insert(bossRows, { frame = frame, name = name, bar = bar })
	end
	local function setBossHeight(height: number)
		for _, row in bossRows do
			row.frame.Size = UDim2.new(1, 0, 0, height)
		end
	end

	-- Vie de la base (place : applyLayout)
	local health = Instance.new("Frame")
	health.Name = "BaseHealth"
	health.LayoutOrder = 4
	health.BackgroundTransparency = 1
	health.Visible = false
	local healthLabel = makeLabel(health, 17)
	healthLabel.Position = UDim2.fromOffset(58, 2)
	healthLabel.Size = UDim2.new(1, -58, 0, 22)
	healthLabel.TextXAlignment = Enum.TextXAlignment.Left
	local healthBar = Theme.bar(health, 22, Theme.COLORS.GREEN)
	local shield = Theme.icon(health, ":shield:", 56)
	shield.ZIndex = 2

	-- Consigne et boutons
	local info = makeLabel(column, 14)
	info.Name = "Info"
	info.LayoutOrder = 5
	info.Size = UDim2.new(1, 0, 0, 16)
	info.AutomaticSize = Enum.AutomaticSize.Y
	local buttons = block(column, "Buttons", 38, 6)
	buttons.BackgroundTransparency = 1
	local buttonList = Instance.new("UIListLayout")
	buttonList.FillDirection = Enum.FillDirection.Horizontal
	buttonList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	buttonList.VerticalAlignment = Enum.VerticalAlignment.Center
	buttonList.SortOrder = Enum.SortOrder.LayoutOrder
	buttonList.Parent = buttons
	local primary = Window.button(buttons, {
		text = "Start",
		enabled = true,
		color = Theme.COLORS.GREEN,
		onClick = function()
			local action = primaryAction
			if action then
				action()
			end
		end,
	})
	primary.LayoutOrder = 1
	-- « Auto » (campagne) : relance toute seule après une défaite
	local auto = Window.button(buttons, {
		text = ":auto: Auto: off",
		enabled = true,
		color = Theme.COLORS.GREY,
		onClick = function()
			callbacks.setAutoRetry(not autoRetry)
		end,
	})
	-- « Meilleure équipe » : remplit les socles d'un coup, entre deux combats
	local bestTeam = Window.button(column, {
		text = ":star: Best team",
		enabled = true,
		color = Theme.COLORS.ORANGE,
		onClick = callbacks.bestTeam,
	})
	bestTeam.TextSize = 15
	GuideArrow.register("startBattle", primary, "Hud")
	GuideArrow.register("bestTeam", bestTeam, "Hud")
	-- Au doigt : boutons en bas au centre, au lieu de la colonne du haut
	local footer = Instance.new("Frame")
	footer.Name = "Footer"
	footer.AnchorPoint = Vector2.new(0.5, 1)
	footer.Size = UDim2.fromOffset(FOOTER_WIDTH, 48)
	footer.BackgroundTransparency = 1
	footer.Visible = false
	footer.Parent = screen
	column:GetPropertyChangedSignal("Visible"):Connect(function()
		footer.Visible = column.Visible
	end)
	-- « Quitter » : petit bouton dans le bandeau
	local leave = Window.button(header, {
		text = "Leave",
		enabled = true,
		color = Theme.COLORS.RED,
		onClick = callbacks.leave,
	})
	leave.AnchorPoint = Vector2.new(1, 0)
	leave.Position = UDim2.new(1, -7, 0, 6)

	-- Annonces
	local bannerLabel = makeLabel(screen, 30, Theme.FONT_TITLE)
	bannerLabel.Name = "Banner"
	bannerLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	bannerLabel.Position = UDim2.fromScale(0.5, 0.27) -- au-dessus du personnage et de la route
	bannerLabel.Size = UDim2.new(0.9, 0, 0, 90)
	bannerLabel.TextTransparency = 1
	bannerLabel.Visible = false
	local bannerStroke = bannerLabel:FindFirstChildOfClass("UIStroke") :: UIStroke
	bannerStroke.Thickness = 4

	-- Deux dispositions, choisies à tout moment : le type de commande n'est pas toujours connu au démarrage, et peut changer
	-- (manette branchée, simulateur de Studio).
	local function layoutDesktop()
		column.Position = UDim2.new(0.5, 0, 0, 10)
		list.Padding = UDim.new(0, 5)
		header.Size = UDim2.new(1, 0, 0, 46)
		title.Position = UDim2.fromOffset(12, 5)
		side.Position = UDim2.new(1, -80, 0, 5)
		side.Size = UDim2.new(1, -190, 0, 26)
		progress.frame.Visible = true
		leave.Size = UDim2.fromOffset(64, 24)
		leave.TextSize = 13
		setBossHeight(30)
		health.AnchorPoint = Vector2.new(0, 1)
		health.Position = UDim2.new(0, 16, 1, -14)
		health.Size = UDim2.fromOffset(HP_WIDTH, 56)
		health.Parent = screen
		healthLabel.Visible = true
		healthBar.frame.Position = UDim2.fromOffset(40, 27)
		healthBar.frame.Size = UDim2.new(1, -40, 0, 22)
		healthBar.label.TextSize = 16
		shield.Position = UDim2.new()
		shield.Size = UDim2.fromOffset(56, 56)
		buttons.Size = UDim2.new(1, 0, 0, 38)
		buttons.Parent = column
		buttonList.Padding = UDim.new(0, 14)
		primary.Size = UDim2.fromOffset(210, 34)
		auto.LayoutOrder = 2
		auto.Size = UDim2.fromOffset(124, 34)
		auto.TextSize = 15
		bestTeam.LayoutOrder = 7
		bestTeam.Size = UDim2.fromOffset(210, 30)
		bestTeam.Text = ":star: Best team"
		bestTeam.Parent = column
	end
	local function layoutTouch()
		local scale = screenScale.Scale
		local center, rise = TouchLayout.headerPlace(PANEL_WIDTH * scale, scale)
		column.Position = if center
			then UDim2.fromOffset(center / scale, 3 - rise / scale)
			else UDim2.new(0.5, 0, 0, 84) -- téléphone vertical : sous les boutons du menu
		list.Padding = UDim.new(0, 4)
		header.Size = UDim2.new(1, 0, 0, 50)
		title.Position = UDim2.fromOffset(12, 2)
		side.Position = UDim2.new(1, -88, 0, 3)
		side.Size = UDim2.new(1, -190, 0, 24)
		leave.Size = UDim2.fromOffset(72, 38)
		leave.TextSize = 16
		setBossHeight(24)
		-- Vie de la base : barre seule dans le bandeau, à la place de la progression (« Restants » dit la même chose)
		progress.frame.Visible = false
		health.AnchorPoint = Vector2.zero
		health.Position = UDim2.fromOffset(8, 29)
		health.Size = UDim2.new(1, -94, 0, 16)
		health.Parent = header
		healthLabel.Visible = false
		healthBar.frame.Position = UDim2.fromOffset(20, 0)
		healthBar.frame.Size = UDim2.new(1, -20, 1, 0)
		healthBar.label.TextSize = 13
		shield.Position = UDim2.fromOffset(0, -4)
		shield.Size = UDim2.fromOffset(24, 24)
		buttons.Size = UDim2.fromScale(1, 1)
		buttons.Parent = footer
		buttonList.Padding = UDim.new(0, 8)
		primary.Size = UDim2.fromOffset(190, 48)
		bestTeam.LayoutOrder = 2
		bestTeam.Size = UDim2.fromOffset(116, 48)
		bestTeam.Text = ":star: Best\nteam"
		bestTeam.Parent = buttons
		auto.LayoutOrder = 3
		auto.Size = UDim2.fromOffset(124, 48)
		auto.TextSize = 16
		-- Au-dessus de la barre d'endurance ; écran vertical : aussi au-dessus de « Courir »
		local camera = workspace.CurrentCamera
		local view = if camera then camera.ViewportSize else Vector2.new(800, 360)
		local spots: { TouchLayout.Spot } = if view.X < view.Y then { "Main", "Upper" } else { "Main" }
		local margin = TouchLayout.bottomMargin(0, FOOTER_WIDTH * scale, spots)
		footer.Position = UDim2.new(0.5, 0, 1, -(margin + 24) / scale)
	end
	TouchLayout.onChanged(function()
		if TouchLayout.isTouch() then
			layoutTouch()
		else
			layoutDesktop()
		end
	end)

	screen.Parent = playerGui
	elements = {
		column = column,
		header = header,
		title = title,
		side = side,
		progress = progress,
		runRow = runRow,
		kills = kills,
		bosses = bosses,
		coins = coins,
		bossRows = bossRows,
		info = info,
		primary = primary,
		auto = auto,
		bestTeam = bestTeam,
		health = health,
		healthLabel = healthLabel,
		healthBar = healthBar,
		banner = bannerLabel,
		bannerStroke = bannerStroke,
	}
	primaryAction = callbacks.start
	hudCallbacks = callbacks
end

-- Annonce au centre de l'écran pendant `duration` secondes
function BattleHud.announce(text: string, color: Color3?, duration: number?)
	local e = elements
	if e == nil then
		return
	end
	bannerToken += 1
	local token = bannerToken
	local label, stroke = e.banner, e.bannerStroke
	label.Text = text
	label.TextColor3 = Theme.lighten(color or Theme.COLORS.ACCENT, 0.25)
	label.Visible = true
	label.TextTransparency = 0
	stroke.Transparency = 0
	task.delay(duration or 3, function()
		if token ~= bannerToken then
			return
		end
		local info = TweenInfo.new(0.4)
		TweenService:Create(label, info, { TextTransparency = 1 }):Play()
		TweenService:Create(stroke, info, { Transparency = 1 }):Play()
	end)
end

local function setPrimary(text: string?, color: Color3?, action: (() -> ())?)
	local e = elements
	if e == nil then
		return
	end
	e.primary.Visible = text ~= nil
	if text then
		e.primary.Text = text
		e.primary.BackgroundColor3 = color or Theme.COLORS.GREEN
	end
	primaryAction = action
end

local function yellow(value: number): string
	return `<font color="#ffdc32" size="18">{value}</font>`
end

-- Bouton « Auto » : campagne seulement, entre deux combats. Ligne des boutons retirée du bandeau si elle est vide.
local function updateButtons(e: Elements, state: Remotes.BattleState)
	autoRetry = state.autoRetry
	e.auto.Visible = state.mode == "Campaign" and state.phase ~= "Wave"
	e.auto.Text = if autoRetry then ":auto: Auto: on" else ":auto: Auto: off"
	e.auto.BackgroundColor3 = if autoRetry then Theme.COLORS.PURPLE else Theme.COLORS.GREY
	e.bestTeam.Visible = state.unlockedSlots > 0
		and (state.phase == "Setup" or state.phase == "Pause" or state.phase == "Over")
	local buttons = e.primary.Parent
	if buttons and buttons:IsA("Frame") then
		buttons.Visible = e.primary.Visible or e.auto.Visible or (e.bestTeam.Parent == buttons and e.bestTeam.Visible)
	end
end

local function updateCampaign(e: Elements, state: Remotes.BattleState, callbacks: Callbacks)
	local zoneIndex, zoneWave = BattleDifficulty.campaignZone(state.wave)
	e.title.Text = `Wave {state.wave}`
	e.runRow.Visible = false
	e.info.Text = ""
	e.side.Text = ""
	setPrimary(nil)
	if state.phase == "Wave" then
		e.side.Text = `Remaining: {yellow(state.enemiesLeft)}`
		Theme.setBar(e.progress, 1 - state.enemiesLeft / math.max(1, state.waveTotal), "")
	elseif state.phase == "Pause" and state.retrying then
		e.side.Text = ":auto: Auto retry"
		Theme.setBar(e.progress, 0, "")
		setPrimary(`Retry ({state.pauseLeft}s)`, Theme.COLORS.BLUE, callbacks.nextWave)
	elseif state.phase == "Pause" then
		e.side.Text = `<font color="#8cf05a">Wave cleared!</font>`
		Theme.setBar(e.progress, 1, "")
		setPrimary(`Next wave ({state.pauseLeft}s)`, Theme.COLORS.BLUE, callbacks.nextWave)
	elseif state.phase == "Destroyed" then
		e.side.Text = `<font color="#ff7070">Base destroyed</font>`
		e.info.Text = "Rebuilding…"
		Theme.setBar(e.progress, 0, "")
	else
		e.side.Text = `Best: wave {yellow(state.bestWave)}`
		local zone = ZoneConfig.getOrdered()[zoneIndex]
		e.info.Text = if state.lockedZone ~= ""
			then `:lock: Unlock {state.lockedZone} to go further`
			elseif zone then `{zone.displayName} · {zoneWave}/{CampaignConfig.WAVES_PER_ZONE}`
			else "Beyond the worlds"
		Theme.setBar(e.progress, 0, "")
		setPrimary("Start", Theme.COLORS.GREEN, callbacks.start)
	end
end

-- Prochain palier d'Étoiles : les niveaux déjà payés ne le sont pas une seconde fois
local function starText(milestones: number): string
	local level, stars = BattleRewards.nextInfiniteStars(milestones)
	return `:star: +{stars} Stars: beat a boss at level {level} or higher`
end

-- Avant la partie : niveau de départ, celui du record du joueur
local function startText(state: Remotes.BattleState): string
	local level = BattleDifficulty.infiniteStart(state.infiniteBest.level)
	local placed = false
	for _, id in state.slots do
		placed = placed or id ~= ""
	end
	local text = if placed
		then `You start at level {level} · {BattleDifficulty.infiniteStage(level)}`
		else "Place your monsters, then start"
	return `{text}\n{starText(state.infiniteBest.starMilestones)}`
end

local function updateInfinite(e: Elements, state: Remotes.BattleState, callbacks: Callbacks)
	local run = state.run
	local best = state.infiniteBest
	e.info.Text = ""
	setPrimary(nil)
	if run and state.phase ~= "Setup" then
		e.title.Text = formatTime(run.elapsed)
		e.side.Text = `Lv. {yellow(run.level)} · :crown: {formatTime(run.nextBossIn)}`
		e.runRow.Visible = true
		e.kills.Text = Theme.number(run.kills)
		e.bosses.Text = Theme.number(run.bosses)
		e.coins.Text = Theme.number(run.coins)
		Theme.setBar(e.progress, 1 - run.nextBossIn / InfiniteConfig.BOSS_INTERVAL, "")
		if run.idle then
			e.info.Text = `<font color="#ff8080">Inactive: reduced earnings</font>`
		end
	else
		e.title.Text = "Endless Mode"
		e.side.Text = `Best: level {yellow(best.level)}`
		e.runRow.Visible = false
		e.info.Text = startText(state)
		Theme.setBar(e.progress, 0, "")
	end
	if state.phase == "Destroyed" then
		e.info.Text = "Base destroyed! Game over."
	elseif state.phase == "Setup" then
		setPrimary("Start", Theme.COLORS.GREEN, callbacks.start)
	elseif state.phase == "Over" then
		e.info.Text = startText(state)
		setPrimary("Play again", Theme.COLORS.GREEN, callbacks.restart)
	end
end

function BattleHud.update(state: Remotes.BattleState)
	local e, callbacks = elements, hudCallbacks
	if e == nil or callbacks == nil then
		return
	end
	local active = state.lane ~= 0
	e.column.Visible = active
	e.health.Visible = active
	if not active then
		return
	end

	local hp = state.baseHp / math.max(1, state.maxHp)
	e.healthLabel.Text = `Base health: {math.floor(hp * 100 + 0.5)}%`
	e.healthBar.fill.BackgroundColor3 = if hp > 0.5
		then Theme.COLORS.GREEN
		elseif hp > 0.25 then Theme.COLORS.ORANGE
		else Theme.COLORS.RED
	Theme.setBar(e.healthBar, hp, `{state.baseHp} / {state.maxHp}`)

	if state.mode == "Infinite" then
		updateInfinite(e, state, callbacks)
	else
		updateCampaign(e, state, callbacks)
	end
	updateButtons(e, state)
	e.info.Visible = e.info.Text ~= ""

	for index, row in e.bossRows do
		local boss = state.bosses[index]
		row.frame.Visible = boss ~= nil
		if boss then
			row.name.Text = `:crown: {boss.name}{if boss.shielded then "  :shield:" else ""}`
			Theme.setBar(
				row.bar,
				boss.hp / math.max(1, boss.maxHp),
				`{ShortNumber.format(boss.hp)} / {ShortNumber.format(boss.maxHp)}`
			)
		end
	end
end

-- Écran de résultat d'une partie en mode infini ; `closed` : appelée à la fermeture, quelle qu'en soit la cause
function BattleHud.showRunSummary(summary: RunSummary, callbacks: Callbacks, closed: () -> ())
	local container = Window.open("battleResults", "Endless Mode", closed, {
		icon = ":infinity:",
		iconColor = Theme.COLORS.PURPLE,
		purple = true,
		size = Vector2.new(660, 530),
	})
	if container == nil then
		return
	end
	local function record(value: number, best: number): string?
		return if value >= best and value > 0 then "Record!" else nil
	end

	local row = Window.row(container, 184)
	local function columnAt(x: number): Frame
		local column = Instance.new("Frame")
		column.BackgroundTransparency = 1
		column.Position = UDim2.new(x, 12, 0, 0)
		column.Size = UDim2.new(0.5, -20, 1, 0)
		column.Parent = row
		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, 8)
		list.Parent = column
		return column
	end
	local left, right = columnAt(0), columnAt(0.5)
	local divider = Instance.new("Frame")
	divider.BackgroundColor3 = Color3.fromRGB(200, 188, 255)
	divider.BackgroundTransparency = 0.4
	divider.BorderSizePixel = 0
	divider.Position = UDim2.new(0.5, 0, 0, 8)
	divider.Size = UDim2.new(0, 3, 1, -16)
	divider.Parent = row
	Window.stat(left, ":clock:", "Survival time", longTime(summary.time), record(summary.time, summary.bestTime))
	Window.stat(
		left,
		":skull:",
		"Enemies defeated",
		Theme.number(summary.kills),
		record(summary.kills, summary.bestKills)
	)
	Window.stat(
		left,
		":demon:",
		"Bosses defeated",
		Theme.number(summary.bosses),
		record(summary.bosses, summary.bestBosses)
	)
	Window.stat(
		right,
		":infinity:",
		"Level reached",
		Theme.number(summary.level),
		-- La partie commence au record, que seul un boss battu améliore
		if summary.bestLevel > summary.startLevel then "Record!" else nil
	)
	Window.stat(right, nil, "Coins earned", Theme.number(summary.coins))

	-- Meilleures parties (valeurs réelles, sauvegardées)
	Window.section(container, "Your records")
	local tiles = Window.row(container, 92)
	local records = {
		{ icon = ":infinity:", text = `Level {Theme.number(summary.bestLevel)}` },
		{ icon = ":clock:", text = longTime(summary.bestTime) },
		{ icon = ":skull:", text = Theme.number(summary.bestKills) },
		{ icon = ":demon:", text = Theme.number(summary.bestBosses) },
	}
	for index, spec in records do
		local tile = Instance.new("Frame")
		tile.AnchorPoint = Vector2.new(0.5, 0)
		tile.Position = UDim2.new(0.5, (index - 2.5) * 146, 0, 4)
		tile.Size = UDim2.fromOffset(132, 82)
		tile.Parent = tiles
		Theme.panel(tile, Color3.fromRGB(150, 92, 245), Color3.fromRGB(84, 50, 160), 12)
		local icon = Theme.icon(tile, spec.icon, 50)
		icon.AnchorPoint = Vector2.new(0.5, 0)
		icon.Position = UDim2.new(0.5, 0, 0, 2)
		local text = makeLabel(tile, 17)
		text.Position = UDim2.fromOffset(2, 52)
		text.Size = UDim2.new(1, -4, 0, 26)
		text.Text = spec.text
	end

	Window.info(container, `Next: {starText(summary.starMilestones)}`)
	Window.buttonRow(container, {
		{
			text = ":home:  Return to hub",
			enabled = true,
			color = Theme.COLORS.PURPLE,
			onClick = function()
				Window.close()
				callbacks.leave()
			end,
		},
		{
			text = ":auto:  Play again",
			enabled = true,
			color = Theme.COLORS.GREEN,
			onClick = function()
				Window.close()
				callbacks.restart()
			end,
		},
	}, 52)
end

-- Fenêtre de choix du monstre de l'emplacement `slot`.
local sortByPower = true -- choix du joueur, gardé tant que le jeu est ouvert (faux = par rareté)

function BattleHud.openSlotPicker(state: Remotes.BattleState, slot: number, callbacks: Callbacks)
	local container = Window.open("battleSlot", `Slot {slot}`, nil, {
		icon = ":paw:",
		iconColor = Theme.COLORS.GREEN,
	})
	if container == nil then
		return
	end
	local current = state.slots[slot] or ""
	if #state.owned == 0 then
		Window.info(container, "Capture monsters in the worlds to place them here.")
		return
	end
	Window.info(
		container,
		"Each species only once per lane. Your monsters are invulnerable. Strength depends on world (×3 each), rarity, level (mechanic) and active mutation (Bestiary)."
	)
	local placedElsewhere: { [string]: boolean } = {}
	for index, id in state.slots do
		if id ~= "" and index ~= slot then
			placedElsewhere[id] = true
		end
	end
	-- Niveau, mutation active et stats de chaque monstre, avant le tri
	local function describe(def: MonsterConfig.MonsterDef): (number, string, BattleConfig.DefenderStats)
		local level = (state.levels and state.levels[def.id]) or 1
		local mutation = (state.mutations and state.mutations[def.id]) or ""
		return level, mutation, DefenderRoster.stats(def, state)
	end
	local ids = state.owned -- rangés par rareté par le serveur
	if sortByPower then
		local powers: { [string]: number } = {}
		for _, id in ids do
			local def = MonsterConfig.get(id)
			if def then
				local _, _, stats = describe(def)
				powers[id] = BattleLogic.power(stats)
			end
		end
		ids = BattleLogic.sortByPower(ids, powers)
	end
	Window.buttonRow(container, {
		{
			text = if sortByPower then ":sort: Sort: power" else ":sort: Sort: rarity",
			enabled = true,
			color = Theme.COLORS.BLUE,
			onClick = function()
				sortByPower = not sortByPower
				BattleHud.openSlotPicker(state, slot, callbacks)
			end,
		},
		{
			text = ":star: Best team",
			enabled = true,
			color = Theme.COLORS.ORANGE,
			onClick = function()
				Window.close()
				callbacks.bestTeam()
			end,
		},
	}, 38)
	local grid = Window.grid(container, 164)
	for order, id in ids do
		local def = MonsterConfig.get(id)
		if def then
			local rarity = RarityConfig.get(def.rarity)
			local level, mutation, stats = describe(def)
			local info = MutationLogic.get(mutation)
			local power = ExclusiveMonsterConfig.POWER[id] -- monstre exclusif : ni niveau, ni mutation
			local here = id == current
			local busy = placedElsewhere[id] == true
			local holder = Instance.new("Frame")
			holder.BackgroundTransparency = 1
			holder.LayoutOrder = if here then 0 else order -- monstre de ce socle en premier
			holder.Parent = grid
			local card = Window.card(holder, rarity.color, 164, busy)
			card.Size = UDim2.fromScale(1, 1)
			ModelPreview.monsterThumb(holder, id, 58)
			Window.label(card, def.displayName, 18, nil, true)
			Window.label(
				card,
				if power then `{rarity.displayName} · {power * 100}%` else `{rarity.displayName} · Lv. {level}`,
				14,
				rarity.color,
				true
			)
			Window.label(
				card,
				`:swords: {Theme.number(math.floor(BattleLogic.power(stats) + 0.5))} / s · {if info
					then `{info.icon} {info.displayName}`
					elseif power then "Never mutates"
					else "No mutation"}`,
				13,
				Window.COLOR_MUTED
			)
			Window.label(
				card,
				`{Theme.number(math.floor(stats.damage + 0.5))} damage / {string.format("%.2f", stats.cooldown)}s · range {stats.range}{if AttackConfig.areaOf(
						id
					) > 0
					then " · :portal: area"
					else ""}`,
				13,
				Window.COLOR_MUTED
			)
			Window.button(card, {
				text = if here then "Remove" elseif busy then "Already placed" else "Place",
				enabled = not busy,
				color = if here then Theme.COLORS.RED else Theme.COLORS.GREEN,
				onClick = function()
					if here then
						callbacks.remove(slot)
					else
						callbacks.place(slot, id)
					end
					Window.close()
				end,
			})
		end
	end
end

return BattleHud
