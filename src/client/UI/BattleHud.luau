--!strict
-- BattleHud : interface du champ de bataille (deux modes). Purement visuel : tout est décidé par BattleService.
-- - Bandeau en haut au centre quand le joueur défend une voie :
--   Campagne : vague, ennemis restants + barre de progression, PV de la base, record.
--   Infini : temps de survie, éliminations, boss vaincus, pièces et fragments gagnés, niveau, prochain boss, PV.
-- - Barre de vie du boss en cours (nom, capacité, état « protégé »).
-- - Annonces au centre de l'écran (boss en approche, vague validée, défaite).
-- - Écran de résultat du mode infini ; fenêtre de choix du monstre d'un emplacement.
-- Mise à l'échelle : le bandeau s'adapte à la largeur de l'écran (mobile, tablette).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BattleLogic = require(ReplicatedStorage.Shared.Modules.BattleLogic)
local BattleRewards = require(ReplicatedStorage.Shared.Modules.BattleRewards)
local InfiniteConfig = require(ReplicatedStorage.Shared.Config.InfiniteConfig)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local MutationLogic = require(ReplicatedStorage.Shared.Modules.MutationLogic)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

export type Callbacks = {
	start: () -> (),
	nextWave: () -> (),
	restart: () -> (),
	leave: () -> (),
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

local PANEL_WIDTH = 460

local BattleHud = {}

type Bar = { frame: Frame, fill: Frame, label: TextLabel }

local frame: Frame? = nil
local titleLabel: TextLabel? = nil
local infoLabel: TextLabel? = nil
local progressBar: Bar? = nil
local baseBar: Bar? = nil
local primaryButton: TextButton? = nil
local bossFrame: Frame? = nil
local bossBar: Bar? = nil
local bossInfo: TextLabel? = nil
local banner: TextLabel? = nil
local bannerToken = 0
local primaryAction: (() -> ())? = nil
local hudCallbacks: Callbacks? = nil

local function formatTime(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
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
	return label
end

local function makeBar(parent: Instance, position: UDim2, size: UDim2, color: Color3): Bar
	local back = Instance.new("Frame")
	back.Position = position
	back.Size = size
	back.BackgroundColor3 = Theme.COLORS.PANEL_DARK
	back.Parent = parent
	Theme.corner(back, 4)
	Theme.outline(back)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Parent = back
	Theme.corner(fill, 4)
	local label = makeLabel(back, 14)
	label.Size = UDim2.fromScale(1, 1)
	label.ZIndex = 2
	Theme.textOutline(label, 0.3)
	return { frame = back, fill = fill, label = label }
end

local function setBar(bar: Bar?, ratio: number, text: string)
	if bar == nil then
		return
	end
	bar.fill.Size = UDim2.fromScale(math.clamp(ratio, 0, 1), 1)
	bar.label.Text = text
end

local function makeButton(parent: Instance, text: string, color: Color3, position: UDim2, onClick: () -> ()): TextButton
	local button = Instance.new("TextButton")
	button.AnchorPoint = Vector2.new(0.5, 0)
	button.Position = position
	button.Size = UDim2.new(0.44, 0, 0, 34)
	button.BackgroundColor3 = color
	button.Font = Theme.FONT_BOLD
	button.TextSize = 16
	button.TextColor3 = Theme.COLORS.TEXT
	button.Text = text
	button.Parent = parent
	Theme.corner(button)
	Theme.outline(button)
	Theme.textOutline(button, 0.4)
	button.Activated:Connect(function()
		onClick()
	end)
	return button
end

function BattleHud.mount(playerGui: PlayerGui, callbacks: Callbacks)
	local screen = Instance.new("ScreenGui")
	screen.Name = "BattleHud"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 4
	screen.IgnoreGuiInset = false

	-- Bandeau principal
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0)
	f.Position = UDim2.new(0.5, 0, 0, 56)
	f.Size = UDim2.new(0.92, 0, 0, 152)
	f.BackgroundColor3 = Theme.COLORS.BG
	f.Visible = false
	f.Parent = screen
	Theme.corner(f)
	Theme.outline(f)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(PANEL_WIDTH, math.huge)
	limit.Parent = f

	local title = makeLabel(f, 18, Theme.FONT_BOLD)
	title.Position = UDim2.fromOffset(10, 4)
	title.Size = UDim2.new(1, -20, 0, 22)
	title.TextColor3 = Theme.COLORS.ACCENT
	Theme.textOutline(title, 0.4)

	local info = makeLabel(f, 15, Theme.FONT_BODY)
	info.Position = UDim2.fromOffset(10, 26)
	info.Size = UDim2.new(1, -20, 0, 36)

	progressBar = makeBar(f, UDim2.fromOffset(10, 64), UDim2.new(1, -20, 0, 16), Theme.COLORS.ORANGE)
	baseBar = makeBar(f, UDim2.fromOffset(10, 84), UDim2.new(1, -20, 0, 18), Theme.COLORS.GREEN)

	primaryButton = makeButton(f, "▶ Commencer", Theme.COLORS.GREEN, UDim2.new(0.26, 0, 0, 110), function()
		local action = primaryAction
		if action then
			action()
		end
	end)
	makeButton(f, "Quitter", Theme.COLORS.RED, UDim2.new(0.74, 0, 0, 110), callbacks.leave)

	-- Barre du boss
	local b = Instance.new("Frame")
	b.AnchorPoint = Vector2.new(0.5, 0)
	b.Position = UDim2.new(0.5, 0, 0, 216)
	b.Size = UDim2.new(0.92, 0, 0, 62)
	b.BackgroundColor3 = Theme.darken(Theme.COLORS.PURPLE, 0.55)
	b.Visible = false
	b.Parent = screen
	Theme.corner(b)
	Theme.outline(b)
	local bossLimit = Instance.new("UISizeConstraint")
	bossLimit.MaxSize = Vector2.new(PANEL_WIDTH, math.huge)
	bossLimit.Parent = b
	bossBar = makeBar(b, UDim2.fromOffset(10, 6), UDim2.new(1, -20, 0, 24), Theme.COLORS.RED)
	local bInfo = makeLabel(b, 13, Theme.FONT_BODY)
	bInfo.Position = UDim2.fromOffset(10, 32)
	bInfo.Size = UDim2.new(1, -20, 0, 28)
	bInfo.TextColor3 = Theme.COLORS.MUTED

	-- Annonces
	local bannerLabel = makeLabel(screen, 30, Theme.FONT_TITLE)
	bannerLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	bannerLabel.Position = UDim2.fromScale(0.5, 0.42)
	bannerLabel.Size = UDim2.new(0.9, 0, 0, 120)
	bannerLabel.TextScaled = false
	bannerLabel.TextColor3 = Theme.COLORS.ACCENT
	bannerLabel.TextTransparency = 1
	bannerLabel.Visible = false
	Theme.textOutline(bannerLabel, 0)

	screen.Parent = playerGui
	frame = f
	titleLabel = title
	infoLabel = info
	bossFrame = b
	bossInfo = bInfo
	banner = bannerLabel
	primaryAction = callbacks.start
	hudCallbacks = callbacks
end

-- Annonce au centre de l'écran pendant `duration` secondes
function BattleHud.announce(text: string, color: Color3?, duration: number?)
	local label = banner
	if label == nil then
		return
	end
	bannerToken += 1
	local token = bannerToken
	label.Text = text
	label.TextColor3 = color or Theme.COLORS.ACCENT
	label.Visible = true
	label.TextTransparency = 0
	local stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Transparency = 0
	end
	task.delay(duration or 3, function()
		if token ~= bannerToken then
			return
		end
		local info = TweenInfo.new(0.4)
		TweenService:Create(label, info, { TextTransparency = 1 }):Play()
		if stroke then
			TweenService:Create(stroke, info, { Transparency = 1 }):Play()
		end
	end)
end

local function setPrimary(text: string?, color: Color3?, action: (() -> ())?)
	local button = primaryButton
	if button == nil then
		return
	end
	button.Visible = text ~= nil
	if text then
		button.Text = text
		button.BackgroundColor3 = color or Theme.COLORS.GREEN
	end
	primaryAction = action
end

function BattleHud.update(state: Remotes.BattleState)
	local f, title, info = frame, titleLabel, infoLabel
	local callbacks = hudCallbacks
	if f == nil or title == nil or info == nil or callbacks == nil then
		return
	end
	f.Visible = state.lane ~= 0
	local bFrame = bossFrame
	if state.lane == 0 then
		if bFrame then
			bFrame.Visible = false
		end
		return
	end

	setBar(baseBar, state.baseHp / math.max(1, state.maxHp), `🏰 Base {state.baseHp} / {state.maxHp}`)
	local progress = progressBar

	if state.mode == "Campaign" then
		title.Text = `⚔ CAMPAGNE · Voie {state.lane} · Vague {state.wave}`
		local killed = state.waveTotal - state.enemiesLeft
		if state.phase == "Wave" then
			info.Text = `Ennemis restants : <b>{state.enemiesLeft}</b> / {state.waveTotal}, puis le boss`
			setBar(progress, killed / math.max(1, state.waveTotal), `Vague {state.wave}`)
		elseif state.phase == "Boss" then
			info.Text = "👑 <b>Boss de fin de vague</b> : élimine-le pour valider la vague !"
			setBar(progress, 1, "Boss")
		elseif state.phase == "Pause" then
			info.Text = `✅ Vague validée · la suivante dans {state.pauseLeft} s`
			setBar(progress, 1, "Vague validée")
		elseif state.phase == "Destroyed" then
			info.Text = "💥 Base détruite… reconstruction en cours"
			setBar(progress, 0, "")
		else
			local rare = math.floor(BattleRewards.campaignRareChance(state.wave) * 1000 + 0.5) / 10
			info.Text = `Pose tes monstres, puis commence. Record : vague {state.bestWave} · `
				.. `butin rare du boss : {rare} %`
			setBar(progress, 0, `Vague {state.wave}`)
		end
		if progress then
			progress.frame.Visible = true
		end
		if state.phase == "Setup" then
			setPrimary(`▶ Commencer (vague {state.wave})`, Theme.COLORS.GREEN, callbacks.start)
		elseif state.phase == "Pause" then
			setPrimary(`▶ Vague suivante ({state.pauseLeft} s)`, Theme.COLORS.BLUE, callbacks.nextWave)
		else
			setPrimary(nil)
		end
	elseif state.mode == "Infinite" then
		local run = state.run
		local best = state.infiniteBest
		if run and state.phase ~= "Setup" then
			title.Text = `♾ MODE INFINI · Voie {state.lane} · ⏱ {formatTime(run.elapsed)}`
			info.Text = `💀 {run.kills} · 👑 {run.bosses} · 🪙 {run.coins} · 💎 {run.fragments} · Niveau {run.level}`
				.. (if run.idle then " · <font color='#ff8080'>inactif : gains réduits</font>" else "")
			if progress then
				progress.frame.Visible = state.phase == "Running"
			end
			setBar(
				progress,
				1 - run.nextBossIn / InfiniteConfig.BOSS_INTERVAL,
				`Prochain boss dans {formatTime(run.nextBossIn)}`
			)
		else
			title.Text = `♾ MODE INFINI · Voie {state.lane}`
			info.Text = `Pose tes monstres, puis commence. Records : ⏱ {formatTime(best.time)} · `
				.. `💀 {best.kills} · 👑 {best.bosses}`
			if progress then
				progress.frame.Visible = false
			end
		end
		if state.phase == "Destroyed" then
			info.Text = "💥 Base détruite ! Fin de la partie."
		end
		if state.phase == "Setup" then
			setPrimary("▶ Commencer", Theme.COLORS.GREEN, callbacks.start)
		elseif state.phase == "Over" then
			setPrimary("↻ Rejouer", Theme.COLORS.GREEN, callbacks.restart)
		else
			setPrimary(nil)
		end
	end

	-- Boss
	local boss = state.boss
	if bFrame then
		bFrame.Visible = boss ~= nil
	end
	if boss then
		setBar(
			bossBar,
			boss.hp / math.max(1, boss.maxHp),
			`👑 {boss.name} · {boss.hp} / {boss.maxHp}` .. (if boss.shielded then " · 🛡" else "")
		)
		local label = bossInfo
		if label then
			label.Text = boss.ability
		end
	end
end

-- Écran de résultat d'une partie en mode infini
function BattleHud.showRunSummary(summary: RunSummary, onRestart: () -> ())
	local container = Window.open("battleResults", "♾ Fin de la partie")
	if container == nil then
		return
	end
	local function record(value: number, best: number): string
		return if value >= best and value > 0 then " <font color='#ffc428'>★ record</font>" else ""
	end
	Window.label(container, "💥 Ta base a été détruite.", 18, nil, true)
	Window.label(
		container,
		`⏱ Survie : <b>{formatTime(summary.time)}</b>{record(summary.time, summary.bestTime)}`,
		17
	)
	Window.label(
		container,
		`💀 Ennemis éliminés : <b>{summary.kills}</b>{record(summary.kills, summary.bestKills)}`,
		17
	)
	Window.label(
		container,
		`👑 Boss vaincus : <b>{summary.bosses}</b>{record(summary.bosses, summary.bestBosses)}`,
		17
	)
	Window.label(container, `🪙 Pièces gagnées : <b>{summary.coins}</b>`, 17)
	Window.label(container, `💎 Fragments gagnés : <b>{summary.fragments}</b>`, 17)
	Window.label(
		container,
		"Tout ce que tu as gagné est conservé. Tes monstres et ton inventaire ne sont jamais touchés.",
		15,
		Window.COLOR_MUTED
	)
	Window.button(container, {
		text = "↻ Rejouer",
		enabled = true,
		color = Theme.COLORS.GREEN,
		onClick = function()
			Window.close()
			onRestart()
		end,
	})
end

-- Fenêtre de choix du monstre de l'emplacement `slot`.
function BattleHud.openSlotPicker(state: Remotes.BattleState, slot: number, callbacks: Callbacks)
	local container = Window.open("battleSlot", `Emplacement {slot}`)
	if container == nil then
		return
	end
	local current = state.slots[slot] or ""
	if current ~= "" then
		local def = MonsterConfig.get(current)
		Window.label(container, `Posé : <b>{if def then def.displayName else current}</b>`, 16)
		Window.button(container, {
			text = "Retirer ce monstre",
			enabled = true,
			color = Theme.COLORS.RED,
			onClick = function()
				callbacks.remove(slot)
				Window.close()
			end,
		})
	end
	if #state.owned == 0 then
		Window.label(
			container,
			"Capture des monstres dans les mondes pour pouvoir les poser ici.",
			16,
			Window.COLOR_MUTED
		)
		return
	end
	Window.label(
		container,
		"Une même espèce une seule fois par voie. Tes monstres sont invulnérables. Force selon la rareté, le niveau (mécanicien) et la mutation active (Bestiaire) :",
		15,
		Window.COLOR_MUTED
	)
	local placedElsewhere: { [string]: boolean } = {}
	for index, id in state.slots do
		if id ~= "" and index ~= slot then
			placedElsewhere[id] = true
		end
	end
	for _, id in state.owned do
		local def = MonsterConfig.get(id)
		if def then
			local rarity = RarityConfig.get(def.rarity)
			local level = (state.levels and state.levels[id]) or 1
			local mutation = (state.mutations and state.mutations[id]) or ""
			local info = MutationLogic.get(mutation)
			local name = if info then `{info.icon} {def.displayName} {info.displayName}` else def.displayName
			local stats = BattleLogic.defenderStats(def.rarity, level, mutation)
			local busy = placedElsewhere[id] == true or id == current
			Window.button(container, {
				text = `{name} niv. {level} ({rarity.displayName}) · {math.floor(stats.damage + 0.5)} dégâts / {string.format(
					"%.2f",
					stats.cooldown
				)} s · portée {stats.range}` .. (if busy then " · déjà posé" else ""),
				enabled = not busy,
				color = Theme.darken(rarity.color, 0.25),
				onClick = function()
					callbacks.place(slot, id)
					Window.close()
				end,
			})
		end
	end
end

return BattleHud
