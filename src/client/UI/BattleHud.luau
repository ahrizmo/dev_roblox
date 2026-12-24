--!strict
-- BattleHud : interface du champ de bataille (deux modes). Purement visuel : tout est décidé par BattleService.
-- - Bandeau en haut au centre quand le joueur défend une voie :
--   Campagne : vague, ennemis restants + barre de progression, record.
--   Infini : temps de survie, niveau, prochain boss, éliminations, boss vaincus, pièces et fragments gagnés.
-- - Barre de vie du boss en cours (nom, capacité, état « protégé »).
-- - Santé de la base : en bas à gauche (PC), dans la colonne du haut en tactile.
-- - Annonces au centre de l'écran (boss en approche, vague validée, défaite).
-- - Écran de résultat du mode infini ; fenêtre de choix du monstre d'un emplacement.
-- Mise à l'échelle : le bandeau s'adapte à la largeur de l'écran (mobile, tablette).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local AttackConfig = require(ReplicatedStorage.Shared.Config.AttackConfig)
local BattleDifficulty = require(ReplicatedStorage.Shared.Modules.BattleDifficulty)
local BattleLogic = require(ReplicatedStorage.Shared.Modules.BattleLogic)
local BattleRewards = require(ReplicatedStorage.Shared.Modules.BattleRewards)
local CampaignConfig = require(ReplicatedStorage.Shared.Config.CampaignConfig)
local InfiniteConfig = require(ReplicatedStorage.Shared.Config.InfiniteConfig)
local ModelPreview = require(script.Parent.ModelPreview)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local MutationLogic = require(ReplicatedStorage.Shared.Modules.MutationLogic)
local QualityManager = require(script.Parent.Parent.Effects.QualityManager)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)
local ZonePower = require(ReplicatedStorage.Shared.Modules.ZonePower)

export type Callbacks = {
	start: () -> (),
	nextWave: () -> (),
	restart: () -> (),
	leave: () -> (),
	setAutoRetry: (enabled: boolean) -> (),
	place: (slot: number, monsterId: string) -> (),
	remove: (slot: number) -> (),
}

export type RunSummary = {
	time: number,
	kills: number,
	bosses: number,
	coins: number,
	fragments: number,
	bestTime: number,
	bestKills: number,
	bestBosses: number,
}

local PANEL_WIDTH = 360 -- bandeau volontairement petit : la route doit rester visible
local HP_WIDTH = 330

local BattleHud = {}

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
	fragments: TextLabel,
	boss: Frame,
	bossName: TextLabel,
	bossBar: Theme.Bar,
	info: TextLabel,
	primary: TextButton,
	auto: TextButton,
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
	local text = `{s % 60} s`
	if s >= 60 then
		text = `{s // 60 % 60} min {text}`
	end
	if s >= 3600 then
		text = `{s // 3600} h {text}`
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
	cell.Position = UDim2.fromScale((index - 1) / 4, 0)
	cell.Size = UDim2.fromScale(0.25, 1)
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
	Theme.autoScale(screen)

	-- Colonne en haut au centre : bandeau, compteurs, boss, (vie de la base en tactile), consigne, boutons
	local column = Instance.new("Frame")
	column.Name = "Column"
	column.AnchorPoint = Vector2.new(0.5, 0)
	column.Position = UDim2.new(0.5, 0, 0, 10)
	column.Size = UDim2.fromScale(0.92, 0)
	column.AutomaticSize = Enum.AutomaticSize.Y
	column.BackgroundTransparency = 1
	column.Visible = false
	column.Parent = screen
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(PANEL_WIDTH, math.huge)
	limit.Parent = column
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 5)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = column

	-- Bandeau : vague (ou chrono), ennemis restants, « Quitter », fine barre de progression
	local header = block(column, "Header", 46, 1)
	Theme.panel(header, Color3.fromRGB(104, 96, 214), Color3.fromRGB(66, 58, 160), 10)
	local title = makeLabel(header, 18, Theme.FONT_TITLE)
	title.Position = UDim2.fromOffset(12, 5)
	title.Size = UDim2.fromOffset(120, 26)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextWrapped = false
	local side = makeLabel(header, 14)
	side.AnchorPoint = Vector2.new(1, 0)
	side.Position = UDim2.new(1, -80, 0, 5)
	side.Size = UDim2.new(1, -190, 0, 26)
	side.TextXAlignment = Enum.TextXAlignment.Right
	local progress = Theme.bar(header, 7, Theme.COLORS.GREEN)
	progress.frame.Position = UDim2.fromOffset(10, 34)
	progress.frame.Size = UDim2.new(1, -20, 0, 7)

	-- Compteurs de la partie infinie
	local runRow = block(column, "Run", 26, 2)
	Theme.panel(runRow, Color3.fromRGB(150, 92, 245), Color3.fromRGB(74, 44, 140), 12)
	local kills = counter(runRow, 1, "💀")
	local bosses = counter(runRow, 2, "👹")
	local coins = counter(runRow, 3, nil)
	local fragments = counter(runRow, 4, "💎")

	-- Boss : nom et points de vie sur une ligne (sa capacité : annonce à l'arrivée et fiche au survol)
	local boss = block(column, "Boss", 30, 3)
	Theme.panel(boss, Color3.fromRGB(150, 62, 200), Color3.fromRGB(86, 32, 122), 10)
	local bossName = makeLabel(boss, 13)
	bossName.Position = UDim2.fromOffset(8, 0)
	bossName.Size = UDim2.new(0.52, -10, 1, 0)
	bossName.TextXAlignment = Enum.TextXAlignment.Left
	bossName.TextWrapped = false
	bossName.TextTruncate = Enum.TextTruncate.AtEnd
	local bossBar = Theme.bar(boss, 16, Theme.COLORS.RED)
	bossBar.frame.AnchorPoint = Vector2.new(1, 0.5)
	bossBar.frame.Position = UDim2.new(1, -8, 0.5, 0)
	bossBar.frame.Size = UDim2.new(0.48, -4, 0, 16)
	bossBar.label.TextSize = 12

	-- Vie de la base : en bas à gauche (PC) ; dans la colonne en tactile (le joystick occupe le bas gauche)
	local health = Instance.new("Frame")
	health.Name = "BaseHealth"
	health.LayoutOrder = 4
	health.BackgroundTransparency = 1
	health.Size = UDim2.fromOffset(HP_WIDTH, 56)
	health.Visible = false
	if QualityManager.isTouchDevice() then
		health.Parent = column
	else
		health.AnchorPoint = Vector2.new(0, 1)
		health.Position = UDim2.new(0, 16, 1, -14)
		health.Parent = screen
	end
	local healthLabel = makeLabel(health, 17)
	healthLabel.Position = UDim2.fromOffset(58, 2)
	healthLabel.Size = UDim2.new(1, -58, 0, 22)
	healthLabel.TextXAlignment = Enum.TextXAlignment.Left
	local healthBar = Theme.bar(health, 22, Theme.COLORS.GREEN)
	healthBar.frame.Position = UDim2.fromOffset(40, 27)
	healthBar.frame.Size = UDim2.new(1, -40, 0, 22)
	local shield = Theme.icon(health, "🛡", 56)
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
	buttonList.Padding = UDim.new(0, 14)
	buttonList.SortOrder = Enum.SortOrder.LayoutOrder
	buttonList.Parent = buttons
	local primary = Window.button(buttons, {
		text = "Commencer",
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
	primary.Size = UDim2.fromOffset(210, 34)
	-- « Auto » (campagne) : relance toute seule après une défaite
	local auto = Window.button(buttons, {
		text = "🔁 Auto : non",
		enabled = true,
		color = Theme.COLORS.GREY,
		onClick = function()
			callbacks.setAutoRetry(not autoRetry)
		end,
	})
	auto.LayoutOrder = 2
	auto.Size = UDim2.fromOffset(124, 34)
	auto.TextSize = 15
	-- « Quitter » : petit bouton dans le bandeau
	local leave = Window.button(header, {
		text = "Quitter",
		enabled = true,
		color = Theme.COLORS.RED,
		onClick = callbacks.leave,
	})
	leave.AnchorPoint = Vector2.new(1, 0)
	leave.Position = UDim2.new(1, -7, 0, 6)
	leave.Size = UDim2.fromOffset(64, 24)
	leave.TextSize = 13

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
		fragments = fragments,
		boss = boss,
		bossName = bossName,
		bossBar = bossBar,
		info = info,
		primary = primary,
		auto = auto,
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
	e.auto.Text = if autoRetry then "🔁 Auto : oui" else "🔁 Auto : non"
	e.auto.BackgroundColor3 = if autoRetry then Theme.COLORS.PURPLE else Theme.COLORS.GREY
	local buttons = e.primary.Parent
	if buttons and buttons:IsA("Frame") then
		buttons.Visible = e.primary.Visible or e.auto.Visible
	end
end

local function updateCampaign(e: Elements, state: Remotes.BattleState, callbacks: Callbacks)
	local zoneIndex, zoneWave = BattleDifficulty.campaignZone(state.wave)
	e.title.Text = `Vague {state.wave}`
	e.runRow.Visible = false
	e.info.Text = ""
	e.side.Text = ""
	setPrimary(nil)
	if state.phase == "Wave" then
		e.side.Text = `Restants : {yellow(state.enemiesLeft)}`
		Theme.setBar(e.progress, 1 - state.enemiesLeft / math.max(1, state.waveTotal), "")
	elseif state.phase == "Pause" and state.retrying then
		e.side.Text = "🔁 Relance automatique"
		Theme.setBar(e.progress, 0, "")
		setPrimary(`Relancer ({state.pauseLeft} s)`, Theme.COLORS.BLUE, callbacks.nextWave)
	elseif state.phase == "Pause" then
		e.side.Text = `<font color="#8cf05a">Vague validée !</font>`
		Theme.setBar(e.progress, 1, "")
		setPrimary(`Vague suivante ({state.pauseLeft} s)`, Theme.COLORS.BLUE, callbacks.nextWave)
	elseif state.phase == "Destroyed" then
		e.side.Text = `<font color="#ff7070">Base détruite</font>`
		e.info.Text = "Reconstruction en cours…"
		Theme.setBar(e.progress, 0, "")
	else
		local rare = math.floor(BattleRewards.campaignRareChance(state.wave) * 1000 + 0.5) / 10
		e.side.Text = `Record : vague {yellow(state.bestWave)}`
		local zone = ZoneConfig.getOrdered()[zoneIndex]
		local place = if zone
			then `{zone.displayName} · {zoneWave}/{CampaignConfig.WAVES_PER_ZONE}`
			else "Au-delà des mondes"
		e.info.Text = `{place} · Butin rare du boss : {rare} %`
		Theme.setBar(e.progress, 0, "")
		setPrimary("Commencer", Theme.COLORS.GREEN, callbacks.start)
	end
end

local function updateInfinite(e: Elements, state: Remotes.BattleState, callbacks: Callbacks)
	local run = state.run
	local best = state.infiniteBest
	e.info.Text = ""
	setPrimary(nil)
	if run and state.phase ~= "Setup" then
		e.title.Text = formatTime(run.elapsed)
		e.side.Text = `Niv. {yellow(run.level)} · 👑 {formatTime(run.nextBossIn)}`
		e.runRow.Visible = true
		e.kills.Text = Theme.number(run.kills)
		e.bosses.Text = Theme.number(run.bosses)
		e.coins.Text = Theme.number(run.coins)
		e.fragments.Text = Theme.number(run.fragments)
		Theme.setBar(e.progress, 1 - run.nextBossIn / InfiniteConfig.BOSS_INTERVAL, "")
		if run.idle then
			e.info.Text = `<font color="#ff8080">Inactif : gains réduits</font>`
		end
	else
		e.title.Text = "Mode Infini"
		e.side.Text = `Record : {yellow(best.kills)} 💀`
		e.runRow.Visible = false
		e.info.Text = `Pose tes monstres, puis commence · Meilleure survie : {longTime(best.time)}`
		Theme.setBar(e.progress, 0, "")
	end
	if state.phase == "Destroyed" then
		e.info.Text = "Base détruite ! Fin de la partie."
	elseif state.phase == "Setup" then
		setPrimary("Commencer", Theme.COLORS.GREEN, callbacks.start)
	elseif state.phase == "Over" then
		setPrimary("Rejouer", Theme.COLORS.GREEN, callbacks.restart)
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
	e.healthLabel.Text = `Santé de la base : {math.floor(hp * 100 + 0.5)} %`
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

	local boss = state.boss
	e.boss.Visible = boss ~= nil
	if boss then
		e.bossName.Text = `👑 {boss.name}{if boss.shielded then "  🛡" else ""}`
		Theme.setBar(
			e.bossBar,
			boss.hp / math.max(1, boss.maxHp),
			`{Theme.number(boss.hp)} / {Theme.number(boss.maxHp)}`
		)
	end
end

-- Écran de résultat d'une partie en mode infini
function BattleHud.showRunSummary(summary: RunSummary, callbacks: Callbacks)
	local container = Window.open("battleResults", "Mode Infini", nil, {
		icon = "♾",
		iconColor = Theme.COLORS.PURPLE,
		purple = true,
		size = Vector2.new(660, 530),
	})
	if container == nil then
		return
	end
	local function record(value: number, best: number): string?
		return if value >= best and value > 0 then "★ record" else nil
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
	Window.stat(left, "⏱", "Temps de survie", longTime(summary.time), record(summary.time, summary.bestTime))
	Window.stat(
		left,
		"💀",
		"Ennemis éliminés",
		Theme.number(summary.kills),
		record(summary.kills, summary.bestKills)
	)
	Window.stat(left, "👹", "Boss vaincus", Theme.number(summary.bosses), record(summary.bosses, summary.bestBosses))
	Window.stat(right, nil, "Pièces gagnées", Theme.number(summary.coins))
	Window.stat(right, "💎", "Fragments obtenus", Theme.number(summary.fragments))

	-- Meilleures parties (valeurs réelles, sauvegardées)
	Window.section(container, "Tes records")
	local tiles = Window.row(container, 92)
	local records = {
		{ icon = "⏱", text = longTime(summary.bestTime) },
		{ icon = "💀", text = Theme.number(summary.bestKills) },
		{ icon = "👹", text = Theme.number(summary.bestBosses) },
	}
	for index, spec in records do
		local tile = Instance.new("Frame")
		tile.AnchorPoint = Vector2.new(0.5, 0)
		tile.Position = UDim2.new(0.5, (index - 2) * 150, 0, 4)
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

	Window.info(container, "Tout ce que tu as gagné est conservé. Tes monstres ne sont jamais touchés.")
	Window.buttonRow(container, {
		{
			text = "🏠  Retour au hub",
			enabled = true,
			color = Theme.COLORS.PURPLE,
			onClick = function()
				Window.close()
				callbacks.leave()
			end,
		},
		{
			text = "🔄  Rejouer",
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
function BattleHud.openSlotPicker(state: Remotes.BattleState, slot: number, callbacks: Callbacks)
	local container = Window.open("battleSlot", `Socle {slot}`, nil, {
		icon = "🐾",
		iconColor = Theme.COLORS.GREEN,
	})
	if container == nil then
		return
	end
	local current = state.slots[slot] or ""
	if #state.owned == 0 then
		Window.info(container, "Capture des monstres dans les mondes pour pouvoir les poser ici.")
		return
	end
	Window.info(
		container,
		"Une même espèce une seule fois par voie. Tes monstres sont invulnérables. Force selon la zone (×3 par monde), la rareté, le niveau (mécanicien) et la mutation active (Bestiaire)."
	)
	local placedElsewhere: { [string]: boolean } = {}
	for index, id in state.slots do
		if id ~= "" and index ~= slot then
			placedElsewhere[id] = true
		end
	end
	local grid = Window.grid(container, 164)
	for order, id in state.owned do
		local def = MonsterConfig.get(id)
		if def then
			local rarity = RarityConfig.get(def.rarity)
			local level = (state.levels and state.levels[id]) or 1
			local mutation = (state.mutations and state.mutations[id]) or ""
			local info = MutationLogic.get(mutation)
			local stats =
				BattleLogic.defenderStats(def.rarity, level, mutation, ZonePower.rank(def.zone, state.collections))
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
			Window.label(card, `{rarity.displayName} · niv. {level}`, 14, rarity.color, true)
			Window.label(
				card,
				if info then `{info.icon} {info.displayName}` else "Sans mutation",
				13,
				Window.COLOR_MUTED
			)
			Window.label(
				card,
				`{Theme.number(math.floor(stats.damage + 0.5))} dégâts / {string.format("%.2f", stats.cooldown)} s · portée {stats.range}{if AttackConfig.areaOf(
						id
					) > 0
					then " · 🌀 zone"
					else ""}`,
				13,
				Window.COLOR_MUTED
			)
			Window.button(card, {
				text = if here then "Retirer" elseif busy then "Déjà posé" else "Poser",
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
