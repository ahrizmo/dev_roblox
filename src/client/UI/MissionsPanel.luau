--!strict
-- MissionsPanel : fenêtre Quêtes (récompenses de connexion, missions du jour, de la semaine, succès). Le client affiche l'état envoyé par le serveur ; les boutons ne font que demander.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AchievementConfig = require(ReplicatedStorage.Shared.Config.AchievementConfig)
local AchievementLogic = require(ReplicatedStorage.Shared.Modules.AchievementLogic)
local DailyRewardConfig = require(ReplicatedStorage.Shared.Config.DailyRewardConfig)
local DailyRewardLogic = require(ReplicatedStorage.Shared.Modules.DailyRewardLogic)
local MissionConfig = require(ReplicatedStorage.Shared.Config.MissionConfig)
local MissionLogic = require(ReplicatedStorage.Shared.Modules.MissionLogic)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local PremiumConfig = require(ReplicatedStorage.Shared.Config.PremiumConfig)
local ShopArt = require(script.Parent.ShopArt)
local Theme = require(script.Parent.Theme)
local TouchLayout = require(script.Parent.TouchLayout)
local Window = require(script.Parent.Window)

export type PeriodState = {
	list: { { id: string, progress: number, claimed: boolean } },
	bonusClaimed: boolean,
	resetAt: number, -- heure serveur du prochain changement
	clockOffset: number, -- heure serveur - heure client
}

export type LoginState = {
	done: number, -- récompenses reçues dans le tour en cours du calendrier
	ready: boolean, -- celle d'aujourd'hui attend
	ownsMonster: boolean,
	resetAt: number,
	clockOffset: number,
}

export type Tab = MissionConfig.PeriodId | "Login" | "Achievements"

export type QuestState = {
	login: LoginState?, -- absent = pas encore reçu
	periods: { [string]: PeriodState }, -- absent = pas encore reçu
	achievements: { stats: AchievementLogic.Stats, claimed: AchievementLogic.Claimed }?,
}

export type QuestActions = {
	selectTab: (tab: Tab) -> (),
	claimMission: (period: MissionConfig.PeriodId, index: number) -> (), -- 0 = coffre
	claimAchievement: (id: string) -> (),
	claimLogin: () -> (),
	claimAll: () -> (),
}

local MissionsPanel = {}

local STAR = PremiumConfig.CURRENCY_ICON
local ACHIEVEMENT_COLOR = Color3.fromRGB(190, 120, 255)
local MISSION_COLOR = Color3.fromRGB(90, 180, 255)

local KIND_ICONS: { [MissionConfig.MissionKind]: string } = {
	Capture = ":hook:",
	CaptureRarity = ":gem:",
	Streak = ":fire:",
	Perfect = ":target:",
	PerfectStreak = ":sparkle:",
	Mutation = ":rainbow:",
	Pull = ":egg:",
	Wave = ":swords:",
	Upgrade = ":hammer:",
	LevelUp = ":up:",
}
local TABS: { { id: Tab, icon: string, text: string } } = {
	{ id = "Login", icon = ":gift:", text = "Login" },
	{ id = "Daily", icon = ":sun:", text = "Daily" },
	{ id = "Weekly", icon = ":scroll:", text = "Weekly" },
	{ id = "Achievements", icon = ":trophy:", text = "Achievements" },
}

-- Durée réelle restante, lisible (« 5 h 12 min », « 3 j 4 h »)
local function remainingText(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local days = math.floor(s / 86400)
	local hours = math.floor((s % 86400) / 3600)
	local minutes = math.ceil((s % 3600) / 60)
	if days > 0 then
		return `{days}d {hours}h`
	elseif hours > 0 then
		return `{hours}h {minutes}m`
	end
	return `{minutes}m`
end

-- Récompenses à réclamer dans un onglet
function MissionsPanel.countClaimable(state: QuestState, tab: Tab): number
	if tab == "Login" then
		return if state.login and state.login.ready then 1 else 0
	end
	if tab == "Achievements" then
		local achievements = state.achievements
		return if achievements then AchievementLogic.countClaimable(achievements.stats, achievements.claimed) else 0
	end
	local period = state.periods[tab]
	return if period
		then MissionLogic.countClaimable({ day = 0, list = period.list, bonusClaimed = period.bonusClaimed })
		else 0
end

local TAB_HEIGHT = 40
local BAR_ROW = TAB_HEIGHT + 6 -- hauteur d'une rangée de Window.buttonRow
local BAR_GAP = 6

local function countAll(state: QuestState): number
	local total = 0
	for _, item in TABS do
		total += MissionsPanel.countClaimable(state, item.id)
	end
	return total
end

-- Une seule récompense : son propre bouton suffit
local function showsClaimAll(state: QuestState): boolean
	return countAll(state) >= 2
end

-- Bandeau fixe de la fenêtre : onglets, puis « Claim all » s'il est utile
function MissionsPanel.headerHeight(state: QuestState): number
	return if showsClaimAll(state) then BAR_ROW * 2 + BAR_GAP else BAR_ROW
end

type Row = {
	icon: string,
	title: string,
	note: string?, -- petit texte après le titre
	progress: number,
	goal: number,
	reward: string,
	claimed: boolean,
	color: Color3,
	button: string?, -- texte du bouton « Réclamer »
	onClaim: () -> (),
}

local ROW_HEIGHT = 92
local ROW_SIDE = 186 -- colonne de droite : récompense et bouton

-- Une quête par ligne : icône, texte et jauge, puis récompense et bouton à droite
local function questRow(parent: Instance, spec: Row): Frame
	local done = spec.progress >= spec.goal
	local ready = done and not spec.claimed
	local color = if ready then Theme.COLORS.GREEN else spec.color
	local holder = Window.row(parent, ROW_HEIGHT + 4)
	local row = Instance.new("Frame")
	row.Name = "Quest"
	row.Position = UDim2.fromOffset(4, 2)
	row.Size = UDim2.new(1, -8, 1, -4)
	row.BackgroundTransparency = if spec.claimed then 0.45 else 0
	row.Parent = holder
	Theme.panel(row, if spec.claimed then Theme.darken(color, 0.5) else color, Theme.COLORS.PANEL:Lerp(color, 0.22), 12)

	local tile = Instance.new("Frame")
	tile.Name = "Tile"
	tile.AnchorPoint = Vector2.new(0, 0.5)
	tile.Position = UDim2.new(0, 12, 0.5, 0)
	tile.Size = UDim2.fromOffset(62, 62)
	tile.BackgroundColor3 = Theme.darken(color, 0.25)
	tile.Parent = row
	Theme.corner(tile, 12)
	Theme.outline(tile, nil, 2)
	Theme.bevel(tile)
	local icon = Theme.icon(tile, spec.icon, 50)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.ZIndex = 2

	local note = if spec.note then `  <font size="14" color="#bac8eb">{spec.note}</font>` else ""
	local title = Window.label(row, spec.title .. note, 18, nil, true)
	title.Position = UDim2.fromOffset(88, 8)
	title.Size = UDim2.new(1, -(88 + ROW_SIDE + 14), 0, 42)
	title.TextYAlignment = Enum.TextYAlignment.Center

	local shown = math.min(spec.progress, spec.goal)
	local bar = Window.progressBar(row, shown / spec.goal, color, `{Theme.number(shown)} / {Theme.number(spec.goal)}`)
	bar.Position = UDim2.fromOffset(88, 54)
	bar.Size = UDim2.new(1, -(88 + ROW_SIDE + 14), 0, 24)

	local reward = Window.label(row, spec.reward, 17, Theme.COLORS.ACCENT, true)
	reward.AnchorPoint = Vector2.new(1, 0)
	reward.Position = UDim2.new(1, -10, 0, 8)
	reward.Size = UDim2.fromOffset(ROW_SIDE - 10, 30)
	reward.TextXAlignment = Enum.TextXAlignment.Center
	local button = Window.button(row, {
		text = if spec.claimed then "Claimed :check:" elseif done then spec.button or "Claim" else "In progress",
		enabled = ready,
		color = Theme.COLORS.GREEN,
		onClick = spec.onClaim,
	})
	button.AnchorPoint = Vector2.new(1, 0)
	button.Position = UDim2.new(1, -10, 0, 42)
	button.Size = UDim2.fromOffset(ROW_SIDE - 10, 38)
	return holder
end

-- Réclamables d'abord, puis en cours, puis terminées ; l'ordre d'origine sinon
local function rank(progress: number, goal: number, claimed: boolean): number
	return if claimed then 2000 elseif progress >= goal then 0 else 1000
end

local function renderPeriod(
	container: Instance,
	periodId: MissionConfig.PeriodId,
	state: PeriodState,
	actions: QuestActions
)
	local period = MissionConfig.PERIODS[periodId]
	local remaining = state.resetAt - (os.time() + state.clockOffset)
	local daily = periodId == "Daily"
	Window.info(
		container,
		`{#state.list} missions per {if daily then "day" else "week"}. New missions in <b>{remainingText(remaining)}</b> ({if daily
			then "midnight UTC"
			else "Monday, 00:00 UTC"}). Paid in Stars.`
	)

	local claimedCount = 0
	for index, entry in state.list do
		local def = MissionConfig.BY_ID[entry.id]
		if def == nil then
			continue
		end
		claimedCount += if entry.claimed then 1 else 0
		questRow(container, {
			icon = KIND_ICONS[def.kind],
			title = def.text,
			progress = entry.progress,
			goal = def.target,
			reward = `{def.stars} {STAR}`,
			claimed = entry.claimed,
			color = MISSION_COLOR,
			onClaim = function()
				actions.claimMission(periodId, index)
			end,
		}).LayoutOrder = 10
			+ rank(entry.progress, def.target, entry.claimed)
			+ index
	end

	Window.section(container, if daily then ":gift: Daily chest" else ":gift: Weekly chest").LayoutOrder = 5000
	questRow(container, {
		icon = ":gift:",
		title = `Claim all {#state.list} missions to open the chest`,
		progress = claimedCount,
		goal = #state.list,
		reward = `{period.bonusStars} {STAR}`,
		claimed = state.bonusClaimed,
		color = Theme.COLORS.ORANGE,
		button = "Open",
		onClaim = function()
			actions.claimMission(periodId, 0)
		end,
	}).LayoutOrder =
		5001
end

local LOGIN_CELL = Vector2.new(96, 112) -- les 7 jours sur une ligne

-- Contenu d'une récompense, en petit (« 10 étoiles », « 1 œuf »)
local function loginText(reward: DailyRewardConfig.DailyReward): string
	local parts = {}
	if reward.stars > 0 then
		table.insert(parts, `{reward.stars} {STAR}`)
	end
	if reward.eggs > 0 then
		table.insert(parts, `{reward.eggs} :egg:`)
	end
	return table.concat(parts, " + ")
end

-- Calendrier de connexion : le monstre final en grand, puis une case par jour
local function renderLogin(container: Instance, state: LoginState, actions: QuestActions)
	local days = DailyRewardConfig.DAYS
	local last = #days
	local remaining = state.resetAt - (os.time() + state.clockOffset)
	Window.info(
		container,
		if state.ready
			then "One reward per day. Miss a day? You lose nothing: the calendar waits for you."
			else `Next reward in <b>{remainingText(remaining)}</b> (midnight UTC). Miss a day? You lose nothing.`
	)

	local def = MonsterConfig.get(DailyRewardConfig.MONSTER_ID)
	-- Monstre en grand à gauche, vivant ; texte et bouton à droite. Plus bas sur téléphone : les 7 jours restent visibles
	local phone = TouchLayout.isPhone()
	local height = if phone then 176 else 288
	local banner = Window.row(container, height)
	banner.Name = "Champion"
	local panel = Instance.new("Frame")
	panel.Position = UDim2.fromOffset(4, 2)
	panel.Size = UDim2.new(1, -8, 1, -4)
	panel.Parent = banner
	Theme.panel(panel, Theme.COLORS.ACCENT, Theme.COLORS.PANEL:Lerp(ACHIEVEMENT_COLOR, 0.3), 12)
	local split = if phone then 0.4 else 0.5
	local art = Instance.new("Frame")
	art.BackgroundTransparency = 1
	-- Cadre plus grand que le panneau : l'aperçu garde de la place autour du monstre pour ses gestes
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.Position = UDim2.fromScale(split / 2, 0.5)
	art.Size = UDim2.fromOffset(height * 1.55, height * 1.55)
	art.Parent = panel
	local viewport = ShopArt.liveMonster(art, DailyRewardConfig.MONSTER_ID)
	if viewport then
		viewport.Size = UDim2.fromScale(1, 1)
	end
	local top = if phone then 12 else 44
	local function place(object: GuiObject, y: number, tall: number)
		object.Position = UDim2.new(split, 10, 0, y)
		object.Size = UDim2.new(1 - split, -24, 0, tall)
	end
	place(Window.label(panel, `Day {last} reward`, 16, nil, true), top, 20)
	place(
		Window.label(panel, if def then def.displayName else "?", if phone then 24 else 32, Theme.COLORS.ACCENT, true),
		top + 20,
		38
	)
	place(
		Window.label(
			panel,
			if state.ownsMonster
				then `:check: Yours! Next time, day {last} gives {DailyRewardConfig.FINAL_REPEAT_STARS} {STAR} instead.`
				else `:swords: Always {DailyRewardConfig.MONSTER_POWER * 100}% of your best captured monster. Can't be bought or captured.`,
			15
		),
		top + 60,
		if phone then 40 else 62
	)
	local button = Window.button(panel, {
		text = if state.ready then `Claim day {state.done + 1}` else "Come back tomorrow",
		enabled = state.ready,
		color = Theme.COLORS.GREEN,
		onClick = actions.claimLogin,
	})
	place(button, if phone then 118 else top + 134, 44)

	local grid = Window.grid(container, LOGIN_CELL.Y)
	local layout = grid:FindFirstChildOfClass("UIGridLayout") :: UIGridLayout
	layout.CellSize = UDim2.fromOffset(LOGIN_CELL.X, LOGIN_CELL.Y)
	layout.CellPadding = UDim2.fromOffset(10, 10)
	for day = 1, last do
		local claimed = day <= state.done
		local today = state.ready and day == state.done + 1
		-- Le monstre qu'on vient de recevoir reste affiché ; possédé depuis un tour précédent, il est remplacé par des Étoiles
		local reward = DailyRewardLogic.rewardAt(day, state.ownsMonster and not claimed)
		local color = if today
			then Theme.COLORS.GREEN
			elseif reward.monster then Theme.COLORS.ACCENT
			elseif reward.eggs > 0 then ACHIEVEMENT_COLOR
			else MISSION_COLOR
		local cell = Instance.new("Frame")
		cell.Name = `Day{day}`
		cell.LayoutOrder = day
		cell.BackgroundTransparency = if claimed then 0.45 else 0
		cell.Parent = grid
		Theme.panel(cell, if claimed then Theme.darken(color, 0.5) else color, Theme.COLORS.PANEL:Lerp(color, 0.25), 12)
		local head = Window.label(cell, if today then "Today" else `Day {day}`, 15, nil, true)
		head.Position = UDim2.fromOffset(0, 5)
		head.TextXAlignment = Enum.TextXAlignment.Center
		local icon = Theme.icon(
			cell,
			if claimed then ":check:" elseif reward.monster then ":crown:" elseif reward.eggs > 0 then ":egg:" else STAR,
			44
		)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.new(0.5, 0, 0, 52)
		local text =
			Window.label(cell, if reward.monster then "Monster" else loginText(reward), 15, Theme.COLORS.ACCENT, true)
		text.Position = UDim2.fromOffset(0, 82)
		text.TextXAlignment = Enum.TextXAlignment.Center
	end
end

local function renderAchievements(
	container: Instance,
	stats: AchievementLogic.Stats,
	claimed: AchievementLogic.Claimed,
	actions: QuestActions
)
	local total, received = 0, 0
	for _, def in AchievementConfig.ACHIEVEMENTS do
		local tiersClaimed = AchievementLogic.claimedTiers(def, claimed)
		for index, tier in def.tiers do
			total += tier.stars
			received += if index <= tiersClaimed then tier.stars else 0
		end
	end
	Window.info(container, `Permanent goals, paid in Stars. Stars earned: <b>{received} / {total}</b> {STAR}`)
	for order, def in AchievementConfig.ACHIEVEMENTS do
		local tiersClaimed = AchievementLogic.claimedTiers(def, claimed)
		local finished = tiersClaimed >= #def.tiers
		local tier = def.tiers[math.min(tiersClaimed + 1, #def.tiers)]
		local value = stats[def.stat] or 0
		local text = string.gsub(def.text, "{n}", Theme.number(tier.goal))
		questRow(container, {
			icon = def.icon,
			title = text,
			note = `{def.title} · tier {math.min(tiersClaimed + 1, #def.tiers)}/{#def.tiers}`,
			progress = if finished then tier.goal else value,
			goal = tier.goal,
			reward = `{tier.stars} {STAR}`,
			claimed = finished,
			color = ACHIEVEMENT_COLOR,
			onClaim = function()
				actions.claimAchievement(def.id)
			end,
		}).LayoutOrder = 10
			+ rank(value, tier.goal, finished)
			+ order
	end
end

-- Fenêtre Quêtes : onglets Connexion, Jour, Semaine, Succès
function MissionsPanel.renderQuests(container: Instance, state: QuestState, tab: Tab, actions: QuestActions)
	local specs: { Window.Button } = {}
	for _, item in TABS do
		local count = MissionsPanel.countClaimable(state, item.id)
		table.insert(specs, {
			text = `{item.icon} {item.text}{if count > 0 then ` ({count})` else ""}`,
			enabled = true,
			color = if item.id == tab
				then Theme.COLORS.BLUE
				elseif count > 0 then Theme.darken(Theme.COLORS.GREEN, 0.35)
				else Theme.COLORS.PANEL_DARK,
			onClick = function()
				if item.id ~= tab then
					actions.selectTab(item.id)
				end
			end,
		})
	end
	local bar = Window.getHeader() or container
	Window.buttonRow(bar, specs, TAB_HEIGHT)
	if showsClaimAll(state) then
		local row = Window.buttonRow(bar, {
			{
				text = `:gift: Claim all ({countAll(state)})`,
				enabled = true,
				color = Theme.COLORS.GREEN,
				onClick = actions.claimAll,
			},
		}, TAB_HEIGHT)
		row.Position = UDim2.fromOffset(0, BAR_ROW + BAR_GAP)
	end
	if tab == "Login" then
		if state.login then
			renderLogin(container, state.login, actions)
			return
		end
	elseif tab == "Achievements" then
		local achievements = state.achievements
		if achievements then
			renderAchievements(container, achievements.stats, achievements.claimed, actions)
			return
		end
	else
		local period = state.periods[tab]
		if period then
			renderPeriod(container, tab, period, actions)
			return
		end
	end
	Window.label(container, "Loading quests…", 16, Window.COLOR_MUTED)
end

return MissionsPanel
