--!strict
-- BaseUpgradePanel : fenêtres du mécanicien de la base. Quatre vues :
-- - dialog   : le mécanicien parle, accès aux autres vues ;
-- - upgrade  : aperçu 3D de la base, niveau, socles débloqués, prix du prochain niveau ;
-- - levels   : tableau des 8 niveaux ;
-- - training : niveau de chaque espèce capturée (RequestMonsterUpgrade avec le seul identifiant ; EXP, solde et
--   proximité revérifiés par BaseService avec les mêmes règles, MonsterLevelLogic).
-- « Améliorer la base » n'envoie qu'une demande sans argument (RequestBaseUpgrade) : BaseService retrouve la base du
-- joueur, vérifie la proximité du mécanicien et le solde, puis débite les pièces. « Libérer ma base »
-- (RequestBaseRelease, sans argument non plus) rend la base libre : niveau et monstres posés restent sauvegardés.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BaseConfig = require(ReplicatedStorage.Shared.Config.BaseConfig)
local BattleLogic = require(ReplicatedStorage.Shared.Modules.BattleLogic)
local ModelPreview = require(script.Parent.ModelPreview)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local MonsterLevelConfig = require(ReplicatedStorage.Shared.Config.MonsterLevelConfig)
local MonsterLevelLogic = require(ReplicatedStorage.Shared.Modules.MonsterLevelLogic)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

local BaseUpgradePanel = {}

local COLORS = Theme.COLORS
local DOT_LOCKED = Color3.fromRGB(92, 100, 128)

export type View = "dialog" | "upgrade" | "levels" | "training"

export type Actions = {
	upgrade: () -> (),
	upgradeMonster: (monsterId: string) -> (),
	release: () -> (),
	confirmingRelease: boolean,
	show: (view: View) -> (),
	talk: () -> (),
	talkIndex: number,
}

-- Répliques du bouton « Parler » (conseils vrais, tirés des règles du jeu)
local LINES = {
	"Salut !\nJe peux améliorer ta base pour que tu puisses placer plus de monstres !",
	"Tes monstres posés sont invincibles. Seule ta base peut tomber : arrête les boss avant qu'ils ne passent !",
	"Chaque capture te donne de l'EXP : apporte-la-moi, et j'entraîne le monstre de ton choix !",
	"Une même espèce ne se pose qu'une fois par voie. Varie tes captures !",
}

function BaseUpgradePanel.options(view: View): Window.Options
	if view == "upgrade" then
		return { title = "Amélioration de Base", icon = "🔧", size = Vector2.new(740, 590) }
	elseif view == "levels" then
		return { title = "Niveaux de Base", icon = "🏰", size = Vector2.new(560, 600) }
	elseif view == "training" then
		return { title = "Entraînement", icon = "💪", iconColor = COLORS.ORANGE, size = Vector2.new(780, 600) }
	end
	return {
		title = "Mécanicien",
		icon = "⚙",
		iconColor = Color3.fromRGB(150, 108, 40),
		size = Vector2.new(700, 470),
	}
end

local function findBase(lane: number): Instance?
	local map = Workspace:FindFirstChild("Map")
	local bases = map and map:FindFirstChild("Bases")
	return bases and bases:FindFirstChild(`Base{lane}`)
end

local function centered(
	parent: Instance,
	text: string,
	size: number,
	y: number,
	height: number,
	color: Color3?
): TextLabel
	local label = Window.label(parent, text, size, color, true)
	label.Position = UDim2.fromOffset(0, y)
	label.Size = UDim2.new(1, 0, 0, height)
	label.TextXAlignment = Enum.TextXAlignment.Center
	return label
end

-- Rangée de pastilles : vertes = socles débloqués, grises (cadenas en option) = à débloquer
local function dots(parent: Instance, unlocked: number, total: number, size: number, locks: boolean): Frame
	local row = Instance.new("Frame")
	row.Name = "Dots"
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromOffset(total * (size + 6) - 6, size)
	row.Parent = parent
	for index = 1, total do
		local open = index <= unlocked
		local dot = Instance.new("Frame")
		dot.Position = UDim2.fromOffset((index - 1) * (size + 6), 0)
		dot.Size = UDim2.fromOffset(size, size)
		dot.BackgroundColor3 = if open then COLORS.GREEN else DOT_LOCKED
		dot.Parent = row
		Theme.round(dot)
		Theme.outline(dot, nil, 1.5)
		Theme.bevel(dot)
		if locks and not open then
			local lock = Theme.icon(dot, "🔒", math.floor(size * 0.8))
			lock.AnchorPoint = Vector2.new(0.5, 0.5)
			lock.Position = UDim2.fromScale(0.5, 0.5)
			lock.ZIndex = 2
		end
	end
	return row
end

local function renderNoBase(container: Instance)
	Window.info(
		container,
		"Tu n'as pas encore de base. Va sous l'arche d'une base libre (enseigne « Libre ») et prends-la."
	)
end

-- Vue 1 : le mécanicien
local function renderDialog(container: Instance, state: Remotes.BaseState, actions: Actions)
	local row = Window.row(container, 372)
	local left = Instance.new("Frame")
	left.BackgroundTransparency = 1
	left.Position = UDim2.fromOffset(4, 4)
	left.Size = UDim2.new(0.4, -10, 1, -8)
	left.Parent = row
	-- Le modèle regarde vers le nord (-Z) : caméra devant lui, un peu de côté
	local base = findBase(state.lane)
	local workshop = base and base:FindFirstChild("Workshop")
	local mechanic = workshop and workshop:FindFirstChild("Mechanic")
	local anchor = mechanic and mechanic:FindFirstChild("PromptAnchor")
	local center = if anchor and anchor:IsA("BasePart") then anchor.Position else Vector3.zero
	ModelPreview.create(
		left,
		mechanic,
		center + Vector3.new(3.2, 1.6, -11),
		center + Vector3.new(0, 0.1, 0),
		36,
		"🔧"
	)

	local right = Instance.new("Frame")
	right.BackgroundTransparency = 1
	right.Position = UDim2.new(0.4, 12, 0, 4)
	right.Size = UDim2.new(0.6, -18, 1, -8)
	right.Parent = row

	-- Bulle de dialogue, pointe vers le mécanicien
	local tail = Instance.new("Frame")
	tail.AnchorPoint = Vector2.new(0.5, 0.5)
	tail.Position = UDim2.fromOffset(4, 56)
	tail.Rotation = 45
	tail.Size = UDim2.fromOffset(24, 24)
	tail.BackgroundColor3 = Color3.fromRGB(238, 242, 255)
	tail.BorderSizePixel = 0
	tail.Parent = right
	local bubble = Instance.new("TextLabel")
	bubble.Name = "Bubble"
	bubble.Size = UDim2.new(1, 0, 0, 136)
	bubble.BackgroundColor3 = Color3.fromRGB(238, 242, 255)
	bubble.Font = Theme.FONT_BOLD
	bubble.TextSize = 20
	bubble.TextColor3 = Color3.fromRGB(26, 32, 60)
	bubble.TextWrapped = true
	bubble.Text = LINES[(actions.talkIndex - 1) % #LINES + 1]
	bubble.ZIndex = 2
	bubble.Parent = right
	Theme.corner(bubble, 16)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 16)
	padding.PaddingRight = UDim.new(0, 16)
	padding.Parent = bubble

	local buttons: { { text: string, color: Color3, onClick: () -> () } } = {
		{
			text = "🔧  Voir les améliorations",
			color = COLORS.BLUE,
			onClick = function()
				actions.show("upgrade")
			end,
		},
		{
			text = "💪  Entraîner mes monstres",
			color = COLORS.ORANGE,
			onClick = function()
				actions.show("training")
			end,
		},
		{ text = "💬  Parler", color = COLORS.GREY, onClick = actions.talk },
		{
			text = if actions.confirmingRelease then "Confirmer : libérer ma base" else "Libérer ma base",
			color = COLORS.RED,
			onClick = actions.release,
		},
	}
	for index, spec in buttons do
		local button = Window.button(right, {
			text = spec.text,
			enabled = true,
			color = spec.color,
			onClick = spec.onClick,
		})
		button.Position = UDim2.fromOffset(0, 150 + (index - 1) * 56)
		button.Size = UDim2.new(1, 0, 0, if index == #buttons then 38 else 48)
		button.TextSize = if index == #buttons then 16 else 20
	end
end

-- Vue 2 : amélioration de la base
local function renderUpgrade(container: Instance, state: Remotes.BaseState, coins: number, actions: Actions)
	local row = Window.row(container, 346)
	local left = Instance.new("Frame")
	left.BackgroundTransparency = 1
	left.Position = UDim2.fromOffset(4, 4)
	left.Size = UDim2.new(0.48, -8, 1, -8)
	left.Parent = row
	-- Vue plongeante depuis le terrain : socles devant, cœur et atelier au fond
	local base = findBase(state.lane)
	local core = base and base:FindFirstChild("Workshop")
	local anchor = core and core:FindFirstChild("PromptAnchor", true)
	-- Le mécanicien est à u = -19, z = -255 du centre de sa parcelle (tools/studio/build_base.luau)
	local origin = if anchor and anchor:IsA("BasePart") then anchor.Position + Vector3.new(19, 0, 0) else Vector3.zero
	ModelPreview.create(left, base, origin + Vector3.new(46, 66, -124), origin + Vector3.new(0, -4, -30), 42, "🏰")

	local divider = Instance.new("Frame")
	divider.BackgroundColor3 = COLORS.MUTED
	divider.BackgroundTransparency = 0.6
	divider.BorderSizePixel = 0
	divider.Position = UDim2.new(0.48, 8, 0, 14)
	divider.Size = UDim2.new(0, 2, 1, -28)
	divider.Parent = row

	local right = Instance.new("Frame")
	right.BackgroundTransparency = 1
	right.Position = UDim2.new(0.48, 20, 0, 0)
	right.Size = UDim2.new(0.52, -26, 1, 0)
	right.Parent = row
	local function ratio(value: number): string
		return `<font color="#ffdc32">{value}</font> / {state.maxLevel}`
	end
	centered(right, "Niveau actuel", 18, 2, 24)
	centered(right, ratio(state.level), 32, 26, 38).Font = Theme.FONT_TITLE
	centered(right, "Socles débloqués", 18, 72, 24, COLORS.MUTED)
	centered(right, ratio(state.level), 32, 96, 38).Font = Theme.FONT_TITLE
	local dotRow = dots(right, state.level, state.maxLevel, 24, true)
	dotRow.AnchorPoint = Vector2.new(0.5, 0)
	dotRow.Position = UDim2.new(0.5, 0, 0, 142)
	local separator = Instance.new("Frame")
	separator.BackgroundColor3 = COLORS.MUTED
	separator.BackgroundTransparency = 0.6
	separator.BorderSizePixel = 0
	separator.Position = UDim2.fromOffset(0, 180)
	separator.Size = UDim2.new(1, 0, 0, 2)
	separator.Parent = right

	local cost = state.nextCost
	if cost == nil then
		centered(right, "🏆", 54, 200, 64)
		centered(right, "Ta base est au niveau maximal. Bravo !", 19, 270, 50, COLORS.GREEN)
	else
		local nextLevel = state.level + 1
		centered(right, `Prochain niveau : <font color="#ffdc32">Niveau {nextLevel}</font>`, 18, 190, 24)
		centered(right, `+1 socle · {BaseConfig.LEVEL_DECOR[nextLevel] or ""}`, 14, 214, 36)
		local price = Window.coins(right, cost, 48)
		price.AnchorPoint = Vector2.new(0.5, 0)
		price.Position = UDim2.new(0.5, 0, 0, 240)
		local affordable = coins >= cost
		local button = Window.button(right, {
			text = if affordable then "Améliorer la base" else `Il manque {Theme.number(cost - coins)} pièces`,
			enabled = affordable,
			color = COLORS.GREEN,
			onClick = actions.upgrade,
		})
		button.Position = UDim2.fromOffset(4, 292)
		button.Size = UDim2.new(1, -8, 0, 50)
		button.TextSize = 22
	end

	Window.info(
		container,
		"Améliore ta base pour placer plus de monstres ! Payé uniquement en pièces gagnées en jeu."
	)
	Window.coins(container, coins, 32, "Ton argent :")
	Window.buttonRow(container, {
		{
			text = "‹ Retour",
			enabled = true,
			color = COLORS.GREY,
			onClick = function()
				actions.show("dialog")
			end,
		},
		{
			text = "Voir les 8 niveaux",
			enabled = true,
			onClick = function()
				actions.show("levels")
			end,
		},
	}, 40)
end

-- Vue 3 : tableau des niveaux
local function renderLevels(container: Instance, state: Remotes.BaseState, actions: Actions)
	for level = 1, state.maxLevel do
		local current = level == state.level
		local row = Instance.new("Frame")
		row.Name = `Level{level}`
		row.Size = UDim2.new(1, 0, 0, 42)
		row.BackgroundColor3 = if current then Color3.fromRGB(36, 74, 96) else COLORS.PANEL_DARK
		row.BackgroundTransparency = if current then 0 else 0.35
		row.Parent = container
		Theme.corner(row, 8)
		Theme.outline(row, if current then COLORS.GREEN else Color3.fromRGB(62, 84, 146), if current then 2 else 1.5)
		local name = Window.label(row, `Niveau {level}`, 17, nil, true)
		name.Position = UDim2.fromOffset(14, 0)
		name.Size = UDim2.new(0, 90, 1, 0)
		local dotRow = dots(row, if level <= state.level then level else 0, level, 18, false)
		dotRow.AnchorPoint = Vector2.new(0, 0.5)
		dotRow.Position = UDim2.new(0, 116, 0.5, 0)

		local cost = BaseConfig.UPGRADE_COST[level]
		if level > state.level and cost then
			local price = Window.coins(row, cost, 32)
			price.BackgroundTransparency = 1
			price.AnchorPoint = Vector2.new(1, 0.5)
			price.Position = UDim2.new(1, -2, 0.5, 0)
		else
			local text = if not current
				then "✓ Débloqué"
				elseif level == state.maxLevel then "✓ Actuel (max)"
				else "✓ Actuel"
			local status = Window.label(row, text, 17, Color3.fromRGB(110, 235, 60), true)
			status.AnchorPoint = Vector2.new(1, 0)
			status.Position = UDim2.new(1, -14, 0, 0)
			status.Size = UDim2.new(0, 150, 1, 0)
			status.TextXAlignment = Enum.TextXAlignment.Right
		end
	end
	Window.buttonRow(container, {
		{
			text = "‹ Retour",
			enabled = true,
			color = COLORS.GREY,
			onClick = function()
				actions.show("upgrade")
			end,
		},
	}, 40)
end

local function statsText(rarity: string, level: number): string
	local stats = BattleLogic.defenderStats(rarity, level)
	return `{math.floor(stats.damage + 0.5)} dégâts / {string.format("%.2f", stats.cooldown)} s · portée {stats.range}`
end

-- Vue 4 : une carte par espèce capturée, de la plus rare à la plus commune
local function renderTraining(container: Instance, state: Remotes.BaseState, coins: number, actions: Actions)
	Window.info(
		container,
		"Chaque capture donne de l'EXP : plus le monstre est rare et l'île avancée, plus tu en gagnes."
	)
	local xp = state.monsterXp or 0
	Window.label(container, `✨ EXP de monstre : {Theme.number(xp)}`, 18, COLORS.GREEN, true)
	Window.coins(container, coins, 32, "Ton argent :")
	local monsters = table.clone(state.monsters or {})
	if #monsters == 0 then
		Window.label(container, "Capture des monstres pour pouvoir les entraîner.", 16, Window.COLOR_MUTED)
	end
	table.sort(monsters, function(a, b)
		local defA, defB = MonsterConfig.get(a.id), MonsterConfig.get(b.id)
		local orderA = if defA then RarityConfig.get(defA.rarity).order else 0
		local orderB = if defB then RarityConfig.get(defB.rarity).order else 0
		if orderA ~= orderB then
			return orderA > orderB
		end
		return a.id < b.id
	end)
	local grid = Window.grid(container, 196)
	for order, entry in monsters do
		local def = MonsterConfig.get(entry.id)
		if def then
			local rarity = RarityConfig.get(def.rarity)
			local level = MonsterLevelLogic.clampLevel(entry.level)
			local cost = MonsterLevelLogic.nextCost(def.rarity, level)
			local needed = MonsterLevelLogic.nextXp(def.rarity, level)
			local holder = Instance.new("Frame")
			holder.BackgroundTransparency = 1
			holder.LayoutOrder = order
			holder.Parent = grid
			local card = Window.card(holder, rarity.color, 196)
			card.Size = UDim2.fromScale(1, 1)
			ModelPreview.monsterThumb(holder, def.id, 54)
			Window.label(card, def.displayName, 18, nil, true)
			Window.label(card, rarity.displayName, 14, rarity.color, true)
			Window.progressBar(
				card,
				level / MonsterLevelConfig.LEVEL_MAX,
				COLORS.GREEN,
				`Niveau {level} / {MonsterLevelConfig.LEVEL_MAX}`
			)
			Window.label(card, statsText(def.rarity, level), 13, Window.COLOR_MUTED)
			if cost == nil or needed == nil then
				Window.label(card, "🏆 Niveau maximal", 16, COLORS.GREEN, true)
			else
				Window.label(card, `EXP : {Theme.number(xp)} / {Theme.number(needed)}`, 13, Window.COLOR_MUTED)
				Window.label(card, `→ {statsText(def.rarity, level + 1)}`, 13, Color3.fromRGB(130, 235, 110))
				local check = MonsterLevelLogic.canUpgrade(def.rarity, level, xp, coins)
				Window.button(card, {
					text = if check == "xp"
						then `Il manque {Theme.number(needed - xp)} EXP`
						elseif check == "coins" then `Il manque {Theme.number(cost - coins)} 💰`
						else `Entraîner · {Theme.number(cost)} 💰`,
					enabled = check == "ok",
					color = COLORS.GREEN,
					onClick = function()
						actions.upgradeMonster(entry.id)
					end,
				}).Size =
					UDim2.new(1, 0, 0, 36)
			end
		end
	end
	Window.buttonRow(container, {
		{
			text = "‹ Retour",
			enabled = true,
			color = COLORS.GREY,
			onClick = function()
				actions.show("dialog")
			end,
		},
	}, 40)
end

function BaseUpgradePanel.render(
	container: Instance,
	view: View,
	state: Remotes.BaseState,
	coins: number,
	actions: Actions
)
	if state.lane == 0 then
		renderNoBase(container)
	elseif view == "upgrade" then
		renderUpgrade(container, state, coins, actions)
	elseif view == "levels" then
		renderLevels(container, state, actions)
	elseif view == "training" then
		renderTraining(container, state, coins, actions)
	else
		renderDialog(container, state, actions)
	end
end

return BaseUpgradePanel
