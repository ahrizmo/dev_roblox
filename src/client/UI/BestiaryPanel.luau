--!strict
-- BestiaryPanel : contenu de la fenêtre « Bestiaire » (monstres découverts par zone, captures, chances d'apparition).
-- Mutations : cases des mutations capturées (cliquer = activer / désactiver), chances et bonus exacts en tête.
-- Les chances affichées sont calculées par la MÊME fonction que le serveur (WeightedRandom.odds sur MonsterConfig, MutationLogic.odds).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local MutationConfig = require(ReplicatedStorage.Shared.Config.MutationConfig)
local MutationFx = require(script.Parent.Parent.Effects.MutationFx)
local MutationLogic = require(ReplicatedStorage.Shared.Modules.MutationLogic)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Theme = require(script.Parent.Theme)
local WeightedRandom = require(ReplicatedStorage.Shared.Modules.WeightedRandom)
local Window = require(script.Parent.Window)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)

export type BestiaryState = {
	entries: { [string]: { count: number, firstCapturedAt: number } },
	claimed: { [string]: boolean },
}

export type MutationState = {
	owned: MutationLogic.Collection,
	active: { [string]: string },
}

type SetMutation = (monsterId: string, mutation: string) -> ()

local CARD_HEIGHT = 212
local CHIP_SIZE = Vector2.new(66, 30)

local BestiaryPanel = {}

local function weightOf(def: MonsterConfig.MonsterDef): number
	return def.spawnWeight
end

-- Règles des mutations : chance exacte, bonus de pièces, effet au combat
local function renderRules(container: Instance)
	local odds = MutationLogic.odds()
	Window.label(container, "Mutations (tirées à l'apparition de chaque monstre)", 17, nil, true)
	for _, def in MutationConfig.MUTATIONS do
		Window.label(
			container,
			`{def.icon} {def.displayName} : {string.format("%.1f", odds[def.id] * 100)} % · pièces ×{def.coinMultiplier} · au combat : {def.effectText}`,
			14,
			MutationFx.color(def.id)
		)
	end
	Window.label(
		container,
		"Une mutation capturée reste à toi. Touche une case pour l'activer sur ton monstre du champ de bataille.",
		14,
		Window.COLOR_MUTED
	)
end

local function renderChips(card: Instance, monsterId: string, state: MutationState, setMutation: SetMutation)
	local active = MutationLogic.active(state.owned, state.active, monsterId)
	local activeDef = MutationLogic.get(active)
	Window.label(
		card,
		`Active : {if activeDef then activeDef.displayName else "aucune mutation"}`,
		13,
		Window.COLOR_MUTED
	)
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, CHIP_SIZE.Y * 2 + 6)
	row.Parent = card
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(CHIP_SIZE.X, CHIP_SIZE.Y)
	layout.CellPadding = UDim2.fromOffset(6, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row
	for index, def in MutationConfig.MUTATIONS do
		local owned = MutationLogic.owns(state.owned, monsterId, def.id)
		local isActive = def.id == active
		local chip = Window.button(row, {
			text = if owned then `{def.icon}{if isActive then " ✓" else ""}` else "?",
			enabled = owned,
			color = Theme.darken(MutationFx.color(def.id), if isActive then 0.25 else 0.5),
			onClick = function()
				setMutation(monsterId, if isActive then "" else def.id)
			end,
		})
		chip.LayoutOrder = index
	end
end

function BestiaryPanel.render(
	container: Instance,
	bestiary: BestiaryState,
	unlocked: { [string]: boolean },
	mutations: MutationState,
	setMutation: SetMutation
)
	renderRules(container)
	for order, zone in ZoneConfig.getOrdered() do
		local monsters = MonsterConfig.getZoneMonsters(zone.id)
		local odds = WeightedRandom.odds(monsters, weightOf)
		local found = 0
		local mutationsFound = 0
		for _, def in monsters do
			if bestiary.entries[def.id] then
				found += 1
			end
			mutationsFound += MutationLogic.countOwned(mutations.owned, def.id)
		end
		local isOpen = zone.unlock == nil or unlocked[zone.id] == true
		local reward = if bestiary.claimed[zone.id]
			then "Collection reçue ✓"
			else `Collection complète : +{zone.collectionReward} {EconomyConfig.CURRENCY_ICON}`
		local header = Window.label(
			container,
			`<b>{zone.displayName}</b>{if isOpen then "" else " 🔒"}   {found}/{#monsters} découverts · {mutationsFound}/{#monsters * #MutationConfig.MUTATIONS} mutations · {reward}`,
			17
		)
		header.LayoutOrder = order * 2 - 1

		local grid = Window.grid(container, CARD_HEIGHT)
		grid.LayoutOrder = order * 2
		for index, def in monsters do
			local rarity = RarityConfig.get(def.rarity)
			local entry = bestiary.entries[def.id]
			local card = Window.card(grid, rarity.color, CARD_HEIGHT, entry == nil)
			card.LayoutOrder = index
			Window.label(card, if entry then def.displayName else "???", 17, Window.COLOR_TEXT, true)
			Window.label(card, rarity.displayName, 14, rarity.color, true)
			Window.label(
				card,
				if entry then `Capturé ×{entry.count}` else "Pas encore capturé",
				13,
				Window.COLOR_MUTED
			)
			Window.label(card, `Apparition : {string.format("%.1f", odds[index] * 100)} %`, 13, Window.COLOR_MUTED)
			if entry then
				renderChips(card, def.id, mutations, setMutation)
			end
		end
	end
end

return BestiaryPanel
