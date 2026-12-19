--!strict
-- BestiaryPanel : contenu de la fenêtre « Bestiaire » (monstres découverts par zone, captures, chances d'apparition).
-- Les chances affichées sont calculées par la MÊME fonction que le serveur (WeightedRandom.odds sur MonsterConfig).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local WeightedRandom = require(ReplicatedStorage.Shared.Modules.WeightedRandom)
local Window = require(script.Parent.Window)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)

export type BestiaryState = {
	entries: { [string]: { count: number, firstCapturedAt: number } },
	claimed: { [string]: boolean },
}

local BestiaryPanel = {}

local function weightOf(def: MonsterConfig.MonsterDef): number
	return def.spawnWeight
end

function BestiaryPanel.render(container: Instance, bestiary: BestiaryState, unlocked: { [string]: boolean })
	for order, zone in ZoneConfig.getOrdered() do
		local monsters = MonsterConfig.getZoneMonsters(zone.id)
		local odds = WeightedRandom.odds(monsters, weightOf)
		local found = 0
		for _, def in monsters do
			if bestiary.entries[def.id] then
				found += 1
			end
		end
		local isOpen = zone.unlock == nil or unlocked[zone.id] == true
		local reward = if bestiary.claimed[zone.id]
			then "Collection reçue ✓"
			else `Collection complète : +{zone.collectionReward} {EconomyConfig.CURRENCY_ICON}`
		local header = Window.label(
			container,
			`<b>{zone.displayName}</b>{if isOpen then "" else " 🔒"}   {found}/{#monsters} découverts · {reward}`,
			17
		)
		header.LayoutOrder = order * 2 - 1

		local grid = Window.grid(container, 120)
		grid.LayoutOrder = order * 2
		for index, def in monsters do
			local rarity = RarityConfig.get(def.rarity)
			local entry = bestiary.entries[def.id]
			local card = Window.card(grid, rarity.color, 120, entry == nil)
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
		end
	end
end

return BestiaryPanel
