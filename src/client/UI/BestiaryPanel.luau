--!strict
-- BestiaryPanel : contenu de la fenêtre « Bestiaire » (monstres découverts par zone, captures, chances d'apparition).
-- Classé par zone (un onglet chacune, ou toutes à la suite) ou par puissance (bouton de tri), filtres par rareté, niveau de chaque monstre capturé.
-- Grille de vignettes 3D à gauche, fiche du monstre choisi à droite (sur son socle).
-- Mutations : cases des mutations capturées (cliquer = activer / désactiver), chances et bonus exacts en bas.
-- Les chances affichées sont calculées par la MÊME fonction que le serveur (SpawnLogic.odds par île, MutationLogic.odds).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattleConfig = require(ReplicatedStorage.Shared.Config.BattleConfig)
local BattleLogic = require(ReplicatedStorage.Shared.Modules.BattleLogic)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local ModelPreview = require(script.Parent.ModelPreview)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local MonsterLevelConfig = require(ReplicatedStorage.Shared.Config.MonsterLevelConfig)
local MonsterLevelLogic = require(ReplicatedStorage.Shared.Modules.MonsterLevelLogic)
local MutationConfig = require(ReplicatedStorage.Shared.Config.MutationConfig)
local MutationFx = require(script.Parent.Parent.Effects.MutationFx)
local MutationLogic = require(ReplicatedStorage.Shared.Modules.MutationLogic)
local PremiumConfig = require(ReplicatedStorage.Shared.Config.PremiumConfig)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local SpawnConfig = require(ReplicatedStorage.Shared.Config.SpawnConfig)
local SpawnLogic = require(ReplicatedStorage.Shared.Modules.SpawnLogic)
local Theme = require(script.Parent.Theme)
local WeightedRandom = require(ReplicatedStorage.Shared.Modules.WeightedRandom)
local Window = require(script.Parent.Window)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)
local ZonePower = require(ReplicatedStorage.Shared.Modules.ZonePower)

export type BestiaryState = {
	entries: { [string]: { count: number, firstCapturedAt: number } },
	claimed: { [string]: boolean },
	levels: { [string]: number }?, -- niveau des espèces (absente = niveau 1)
	xp: { [string]: number }?, -- EXP gagnée dans le niveau en cours (absente = 0)
}

export type MutationState = {
	owned: MutationLogic.Collection,
	active: { [string]: string },
}

type SetMutation = (monsterId: string, mutation: string) -> ()
type Listed = { def: MonsterConfig.MonsterDef, oddsMin: number, oddsMax: number, zone: ZoneConfig.ZoneDef }

local COLORS = Theme.COLORS
local MAIN_HEIGHT = 400
local TILE_SIZE = Vector2.new(94, 112)
local CHIP_SIZE = Vector2.new(58, 32)

-- Choix du joueur, gardés tant que le jeu est ouvert
local filter = "" -- "" = toutes les raretés
local zoneFilter: string? = nil -- "" = toutes les zones ; nil = pas encore choisi (première zone)
local selectedId: string? = nil
local sortByPower = false -- faux = par zone puis rareté

local BestiaryPanel = {}

local function levelOf(bestiary: BestiaryState, monsterId: string): number
	local levels = bestiary.levels
	return MonsterLevelLogic.clampLevel(if levels then levels[monsterId] else 1)
end

-- Dégâts par seconde au champ de bataille : niveau, mutation active et rang de zone compris
local function powerOf(def: MonsterConfig.MonsterDef, bestiary: BestiaryState, mutations: MutationState): number
	local active = MutationLogic.active(mutations.owned, mutations.active, def.id)
	local rank = ZonePower.rank(def.zone, bestiary.claimed)
	return BattleLogic.power(BattleLogic.defenderStats(def.rarity, levelOf(bestiary, def.id), active, rank))
end

local function weightOf(def: MonsterConfig.MonsterDef): number
	return def.spawnWeight
end

-- Chance en %, sans zéros inutiles : 50 %, 4.5 %, 0.05 %
local function percentValue(chance: number): string
	local text = string.gsub(string.gsub(string.format("%.2f", chance * 100), "0+$", ""), "%.$", "")
	return text
end

local function percent(chance: number): string
	return `{percentValue(chance)}%`
end

-- Chance la plus basse et la plus haute d'un monstre selon l'île (identiques sans île : une seule aire)
local function oddsRange(
	zone: ZoneConfig.ZoneDef,
	monsters: { MonsterConfig.MonsterDef }
): { { min: number, max: number } }
	local result = {}
	local base = WeightedRandom.odds(monsters, weightOf)
	for index in monsters do
		result[index] = { min = base[index], max = base[index] }
	end
	local world = zone.world
	if world then
		for areaIndex, area in world.areas do
			local odds = SpawnLogic.odds(monsters :: any, SpawnConfig.TIERS[area.tier])
			for index, def in monsters do
				local chance = odds[def.id]
				local range = result[index]
				range.min = if areaIndex == 1 then chance else math.min(range.min, chance)
				range.max = if areaIndex == 1 then chance else math.max(range.max, chance)
			end
		end
	end
	return result
end

-- Chances exactes par rareté et EXP sur chaque île des mondes
local function renderIslands(container: Instance)
	for _, zone in ZoneConfig.getOrdered() do
		local world = zone.world
		local monsters = MonsterConfig.getZoneMonsters(zone.id)
		if world == nil or #world.areas == 0 or #monsters == 0 then
			continue
		end
		Window.section(container, `Chances by island: {zone.displayName}`)
		for _, area in world.areas do
			local tier = SpawnConfig.TIERS[area.tier]
			local odds = SpawnLogic.odds(monsters :: any, tier)
			local pieces = {}
			for _, rarityId in RarityConfig.MONSTER_RARITIES do
				local total = 0
				for _, def in monsters do
					if def.rarity == rarityId then
						total += odds[def.id]
					end
				end
				if total > 0 then
					local rarity = RarityConfig.get(rarityId)
					table.insert(
						pieces,
						`<font color="#{Theme.readable(rarity.color):ToHex()}">{rarity.displayName} {percent(total)}</font>`
					)
				end
			end
			local lock = if area.unlock then ` · :lock: Campaign wave {area.unlock.requiredWave}` else ""
			Window.label(
				container,
				`<font color="#ffffff">{area.displayName}</font> · EXP ×{tier.xpMultiplier}{lock}\n{table.concat(
					pieces,
					" · "
				)}`,
				14,
				Window.COLOR_MUTED
			)
		end
	end
end

-- Règles des mutations : chance exacte, bonus de pièces, effet au combat
local function renderRules(container: Instance)
	local odds = MutationLogic.odds()
	Window.section(container, "Mutations (rolled when each monster spawns)")
	for _, def in MutationConfig.MUTATIONS do
		Window.label(
			container,
			`{def.icon} {def.displayName}: {string.format("%.1f", odds[def.id] * 100)}% · Coins ×{def.coinMultiplier} · in battle: {def.effectText}`,
			14,
			MutationFx.color(def.id)
		)
	end
	Window.info(
		container,
		"A captured mutation is yours to keep. Tap a tile to activate it on your battlefield monster."
	)
end

type Tab = { id: string, text: string }

-- Rangée d'onglets de même largeur
local function renderTabs(
	container: Instance,
	tabs: { Tab },
	selected: string,
	color: Color3,
	choose: (id: string) -> ()
)
	local row = Window.row(container, 40)
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 7)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = row
	for index, info in tabs do
		local tab = Window.button(row, {
			text = info.text,
			enabled = true,
			color = if info.id == selected then color else COLORS.PANEL,
			onClick = function()
				choose(info.id)
			end,
		})
		tab.LayoutOrder = index
		tab.Size = UDim2.new(1 / #tabs, -8, 0, 36)
		tab.TextSize = 16
		tab.TextScaled = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 16
		limit.Parent = tab
	end
end

-- caption : texte du bandeau (la rareté si absent)
local function renderTile(
	grid: Instance,
	item: Listed,
	order: number,
	level: number?,
	caption: string?,
	refresh: () -> ()
)
	local rarity = RarityConfig.get(item.def.rarity)
	local color = Theme.readable(rarity.color)
	local tile = Instance.new("TextButton")
	tile.Name = item.def.id
	tile.LayoutOrder = order
	tile.Text = ""
	tile.Parent = grid
	Theme.gradient(tile, COLORS.PANEL:Lerp(color, 0.45), COLORS.PANEL_DARK:Lerp(color, 0.15))
	Theme.corner(tile, 10)
	local chosen = selectedId == item.def.id
	Theme.outline(tile, if chosen then Color3.new(1, 1, 1) else color, if chosen then 4 else 2)
	Theme.pressEffect(tile)
	local art = Instance.new("Frame")
	art.BackgroundTransparency = 1
	art.Position = UDim2.fromOffset(3, 3)
	art.Size = UDim2.new(1, -6, 1, -30)
	art.Parent = tile
	ModelPreview.monster(art, item.def.id, level == nil)
	local strip = Instance.new("TextLabel")
	strip.AnchorPoint = Vector2.new(0, 1)
	strip.Position = UDim2.fromScale(0, 1)
	strip.Size = UDim2.new(1, 0, 0, 26)
	strip.BackgroundColor3 = Theme.darken(color, 0.62)
	strip.Font = Theme.FONT_BOLD
	strip.TextSize = 15
	strip.TextColor3 = COLORS.TEXT
	strip.Text = caption or rarity.displayName
	strip.Parent = tile
	Theme.corner(strip, 10)
	Theme.stroke(strip, 1.5)
	if level then
		local tag = Instance.new("TextLabel")
		tag.Name = "Level"
		tag.Position = UDim2.fromOffset(4, 4)
		tag.Size = UDim2.fromOffset(50, 20)
		tag.BackgroundColor3 = COLORS.PANEL_DARK
		tag.BackgroundTransparency = 0.2
		tag.Font = Theme.FONT_BOLD
		tag.TextSize = 14
		tag.TextColor3 = if level >= MonsterLevelConfig.LEVEL_MAX then COLORS.GOLD else COLORS.TEXT
		tag.Text = `Lv. {level}`
		tag.ZIndex = 4
		tag.Parent = tile
		Theme.corner(tag, 7)
	end
	tile.Activated:Connect(function()
		selectedId = item.def.id
		refresh()
	end)
end

local function renderChips(pane: Instance, monsterId: string, state: MutationState, setMutation: SetMutation, y: number)
	local active = MutationLogic.active(state.owned, state.active, monsterId)
	local activeDef = MutationLogic.get(active)
	local title =
		Window.label(pane, `Active mutation: {if activeDef then activeDef.displayName else "none"}`, 14, nil, true)
	title.Position = UDim2.fromOffset(14, y)
	title.Size = UDim2.new(1, -28, 0, 20)
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromOffset(14, y + 24)
	row.Size = UDim2.new(1, -28, 0, CHIP_SIZE.Y * 2 + 6)
	row.Parent = pane
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(CHIP_SIZE.X, CHIP_SIZE.Y)
	layout.CellPadding = UDim2.fromOffset(6, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row
	for index, def in MutationConfig.MUTATIONS do
		local owned = MutationLogic.owns(state.owned, monsterId, def.id)
		local isActive = def.id == active
		local chip = Window.button(row, {
			text = if owned then `{def.icon}{if isActive then " :check:" else ""}` else "?",
			enabled = owned,
			color = Theme.darken(MutationFx.color(def.id), if isActive then 0.1 else 0.5),
			onClick = function()
				setMutation(monsterId, if isActive then "" else def.id)
			end,
		})
		chip.LayoutOrder = index
	end
end

-- Fiche du monstre choisi
local function renderDetail(
	pane: Frame,
	item: Listed,
	bestiary: BestiaryState,
	mutations: MutationState,
	setMutation: SetMutation
)
	local def = item.def
	local entry = bestiary.entries[def.id]
	local rarity = RarityConfig.get(def.rarity)
	local color = Theme.readable(rarity.color)
	local level = levelOf(bestiary, def.id)
	local art = Instance.new("Frame")
	art.BackgroundTransparency = 1
	art.Position = UDim2.fromOffset(6, 40)
	art.Size = UDim2.new(0.5, -6, 0, 214)
	art.Parent = pane
	ModelPreview.monster(art, def.id, entry == nil, color)

	local name = Window.label(
		pane,
		if entry then `{def.displayName}  <font color="#ffdc32" size="19">Level {level}</font>` else "???",
		25,
		nil,
		true
	)
	name.Font = Theme.FONT_TITLE
	name.TextXAlignment = Enum.TextXAlignment.Center
	name.Position = UDim2.fromOffset(8, 8)
	name.Size = UDim2.new(1, -16, 0, 32)

	local right = Instance.new("Frame")
	right.BackgroundTransparency = 1
	right.Position = UDim2.new(0.5, 4, 0, 48)
	right.Size = UDim2.new(0.5, -12, 0, 230)
	right.Parent = pane
	Window.badge(right, rarity.displayName, rarity.color)
	-- Statistiques au champ de bataille (niveau actuel, avec la mutation active)
	local active = MutationLogic.active(mutations.owned, mutations.active, def.id)
	local rank = ZonePower.rank(def.zone, bestiary.claimed)
	local stats = BattleLogic.defenderStats(def.rarity, level, active, rank)
	local function known(text: string): string
		return if entry then text else "?"
	end
	Window.statLine(right, ":swords:", "Damage", known(Theme.number(math.floor(stats.damage + 0.5))), 42)
	Window.statLine(right, ":bolt:", "Fire rate", known(string.format("%.2fs", stats.cooldown)), 76)
	Window.statLine(right, ":target:", "Range", known(tostring(stats.range)), 110)
	Window.statLine(
		right,
		":globe:",
		"Chance",
		if item.oddsMin == item.oddsMax
			then percent(item.oddsMax)
			else `{percentValue(item.oddsMin)}–{percent(item.oddsMax)}`,
		144
	)
	Window.statLine(right, ":gift:", "Captures", `<font color="#ffdc32">{if entry then entry.count else 0}</font>`, 178)

	if entry then
		-- Prochain niveau : monte tout seul avec l'EXP des captures
		local needed = MonsterLevelLogic.nextXp(def.rarity, level)
		local nextText = ":trophy: Max level"
		if needed then
			local xp = MonsterLevelLogic.clampProgress(if bestiary.xp then bestiary.xp[def.id] else 0)
			local after = BattleLogic.defenderStats(def.rarity, level + 1, active, rank)
			nextText =
				`<font color="#82eb6e">Level {level + 1}: {Theme.number(math.floor(after.damage + 0.5))} damage</font> · {Theme.number(
					xp
				)} / {Theme.number(needed)} EXP`
		end
		local upgrade = Window.label(pane, nextText, 15, nil, true)
		upgrade.TextXAlignment = Enum.TextXAlignment.Center
		upgrade.Position = UDim2.fromOffset(8, 260)
		upgrade.Size = UDim2.new(1, -16, 0, 22)
		renderChips(pane, def.id, mutations, setMutation, 288)
	else
		local hint = Window.label(pane, `Capture it in: {item.zone.displayName}`, 16, Window.COLOR_MUTED)
		hint.TextXAlignment = Enum.TextXAlignment.Center
		hint.Position = UDim2.fromOffset(14, 300)
		hint.Size = UDim2.new(1, -28, 0, 40)
	end
end

function BestiaryPanel.render(
	container: Instance,
	bestiary: BestiaryState,
	unlocked: { [string]: boolean },
	mutations: MutationState,
	setMutation: SetMutation,
	refresh: () -> ()
)
	-- Monstres du plus commun au plus rare, zone par zone, avec leur chance d'apparition exacte
	local listed: { Listed } = {}
	local zones: { { title: string, detail: string } } = {}
	local zoneTabs: { Tab } = { { id = "", text = "All" } }
	for _, zone in ZoneConfig.getOrdered() do
		local monsters = MonsterConfig.getZoneMonsters(zone.id)
		local ranges = oddsRange(zone, monsters)
		local found, mutationsFound = 0, 0
		for index, def in monsters do
			if bestiary.entries[def.id] then
				found += 1
			end
			mutationsFound += MutationLogic.countOwned(mutations.owned, def.id)
			table.insert(listed, {
				def = def,
				oddsMin = ranges[index].min,
				oddsMax = ranges[index].max,
				zone = zone,
			})
		end
		if #monsters > 0 then
			table.insert(zoneTabs, { id = zone.id, text = `{zone.displayName} {found}/{#monsters}` })
			zoneFilter = zoneFilter or zone.id
		end
		local isOpen = zone.unlock == nil or unlocked[zone.id] == true
		local power = BattleLogic.zoneMultiplier(ZonePower.rank(zone.id, bestiary.claimed))
		local rope = PremiumConfig.styleForZone(zone.id)
		local reward = if bestiary.claimed[zone.id]
			then `Collection claimed :check: · power ×{power}`
			else `Full collection: +{Theme.number(zone.collectionReward)} {EconomyConfig.CURRENCY_ICON}`
				.. (if zone.order < #ZoneConfig.getOrdered()
					then ` and its monsters ×{BattleConfig.ZONE_POWER} stronger`
					else "")
				.. (if rope then ` + "{rope.displayName}" rope` else "")
		table.insert(zones, {
			title = `{zone.displayName}{if isOpen then "" else " :lock:"}`,
			detail = if #monsters == 0
				then "monsters coming soon"
				else `{found}/{#monsters} discovered · {mutationsFound}/{#monsters * #MutationConfig.MUTATIONS} mutations · {reward}`,
		})
	end

	local zoneId = zoneFilter or ""
	renderTabs(container, zoneTabs, zoneId, COLORS.PURPLE, function(id)
		zoneFilter = id
		refresh()
	end)
	local rarityTabs: { Tab } = { { id = "", text = "All" } }
	for _, id in RarityConfig.MONSTER_RARITIES do
		table.insert(rarityTabs, { id = id, text = RarityConfig.get(id).displayName })
	end
	renderTabs(container, rarityTabs, filter, COLORS.BLUE, function(id)
		filter = id
		refresh()
	end)

	local shown: { Listed } = {}
	local chosen: Listed? = nil
	for _, item in listed do
		if (filter == "" or item.def.rarity == filter) and (zoneId == "" or item.zone.id == zoneId) then
			table.insert(shown, item)
			if item.def.id == selectedId then
				chosen = item
			end
		end
	end
	-- Tri par puissance : monstres capturés d'abord, du plus fort au plus faible ; les inconnus gardent leur ordre
	local powers: { [string]: number } = {}
	if sortByPower then
		local ids: { string }, byId: { [string]: Listed } = {}, {}
		for _, item in shown do
			local id = item.def.id
			table.insert(ids, id)
			byId[id] = item
			if bestiary.entries[id] then
				powers[id] = powerOf(item.def, bestiary, mutations)
			end
		end
		table.clear(shown)
		for _, id in BattleLogic.sortByPower(ids, powers) do
			table.insert(shown, byId[id])
		end
	end
	if chosen == nil then
		chosen = shown[1]
		selectedId = if chosen then chosen.def.id else nil
	end

	local main = Window.row(container, MAIN_HEIGHT)
	local left = Window.pane(main, UDim2.fromOffset(4, 3), UDim2.new(0.54, -10, 1, -6))
	local right = Window.pane(main, UDim2.new(0.54, 4, 0, 3), UDim2.new(0.46, -8, 1, -6))

	local scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Position = UDim2.fromOffset(6, 6)
	scroll.Size = UDim2.new(1, -12, 1, -54)
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = COLORS.RIM
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.Parent = left
	local sections = Instance.new("UIListLayout")
	sections.Padding = UDim.new(0, 8)
	sections.SortOrder = Enum.SortOrder.LayoutOrder
	sections.Parent = scroll
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 4)
	padding.PaddingBottom = UDim.new(0, 4)
	padding.Parent = scroll
	-- Une grille par zone, sous son nom quand plusieurs zones se suivent (la liste est déjà rangée par zone) ; une seule
	-- grille, zones mélangées, si le tri est par puissance
	local grid: Frame? = nil
	local gridZone = ""
	for order, item in shown do
		if grid == nil or (item.zone.id ~= gridZone and not sortByPower) then
			gridZone = item.zone.id
			if zoneId == "" and not sortByPower then
				local heading = Window.label(scroll, item.zone.displayName, 17, COLORS.ACCENT, true)
				heading.TextXAlignment = Enum.TextXAlignment.Center
				heading.LayoutOrder = order * 2 - 1
			end
			local created = Instance.new("Frame")
			created.BackgroundTransparency = 1
			created.Size = UDim2.fromScale(1, 0)
			created.AutomaticSize = Enum.AutomaticSize.Y
			created.LayoutOrder = order * 2
			created.Parent = scroll
			local layout = Instance.new("UIGridLayout")
			layout.CellSize = UDim2.fromOffset(TILE_SIZE.X, TILE_SIZE.Y)
			layout.CellPadding = UDim2.fromOffset(8, 8)
			layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			layout.SortOrder = Enum.SortOrder.LayoutOrder
			layout.Parent = created
			grid = created
		end
		local known = bestiary.entries[item.def.id] ~= nil
		local power = powers[item.def.id]
		renderTile(
			grid :: Frame,
			item,
			order,
			if known then levelOf(bestiary, item.def.id) else nil,
			if power then `:swords: {Theme.number(math.floor(power + 0.5))} / s` else nil,
			refresh
		)
	end
	if #shown == 0 then
		Window.label(left, "No monster of this rarity in this world.", 16, Window.COLOR_MUTED).Position =
			UDim2.fromOffset(16, 16)
	end
	local sort = Window.button(left, {
		text = if sortByPower then ":sort: Sort: power (damage / s)" else ":sort: Sort: rarity",
		enabled = true,
		color = COLORS.BLUE,
		onClick = function()
			sortByPower = not sortByPower
			refresh()
		end,
	})
	sort.Position = UDim2.new(0, 10, 1, -44)
	sort.Size = UDim2.new(1, -20, 0, 36)
	sort.TextSize = 16

	if chosen then
		renderDetail(right, chosen, bestiary, mutations, setMutation)
	end

	Window.section(container, "Collections")
	for _, zone in zones do
		local label =
			Window.label(container, `<font color="#ffffff">{zone.title}</font>: {zone.detail}`, 15, Window.COLOR_MUTED)
		label.TextXAlignment = Enum.TextXAlignment.Center
	end
	renderIslands(container)
	renderRules(container)
end

return BestiaryPanel
