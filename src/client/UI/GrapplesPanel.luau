--!strict
-- GrapplesPanel : contenu de la fenêtre « Grappins » (inventaire, équiper, améliorer).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Window = require(script.Parent.Window)

export type InventoryState = {
	grapples: { [string]: { level: number } },
	equipped: string,
	fragments: number,
}

export type Actions = {
	equip: (string) -> (),
	upgrade: (string) -> (),
}

local GrapplesPanel = {}

local function fmt(value: number): string
	local text = string.format("%.1f", value):gsub("%.0$", "")
	return text
end

function GrapplesPanel.render(container: Instance, inventory: InventoryState, coins: number, actions: Actions)
	Window.label(
		container,
		`Fragments : <b>{inventory.fragments}</b> · Améliore ton grappin avec des {EconomyConfig.CURRENCY_NAME} ; les autres grappins s'obtiennent par invocation.`,
		15,
		Window.COLOR_MUTED
	)
	local grid = Window.grid(container, 250)
	for order, id in GrappleConfig.GRAPPLE_ORDER do
		local base = GrappleConfig.GRAPPLES[id]
		local rarity = RarityConfig.get(base.rarity)
		local owned = inventory.grapples[id]
		local card = Window.card(grid, rarity.color, 250, owned == nil)
		card.LayoutOrder = order

		Window.label(card, base.displayName, 17, Window.COLOR_TEXT, true)
		Window.label(card, rarity.displayName, 14, rarity.color, true)
		if owned == nil then
			Window.label(card, "Non possédé", 14, Window.COLOR_MUTED)
			Window.label(card, "À obtenir par invocation", 13, Window.COLOR_MUTED)
			continue
		end
		local stats = GrappleConfig.getStats(id, owned.level)
		Window.label(card, `Niveau {owned.level}/{GrappleConfig.UPGRADE.MAX_LEVEL}`, 14)
		Window.label(card, `Portée {fmt(stats.range)} · Recharge {fmt(stats.cooldown)} s`, 13, Window.COLOR_MUTED)
		Window.label(
			card,
			`Puissance ×{fmt(stats.clickPower)} · QTE ×{fmt(stats.fillSpeed)}`,
			13,
			Window.COLOR_MUTED
		)

		local equipped = inventory.equipped == id
		Window.button(card, {
			text = if equipped then "Équipé ✓" else "Équiper",
			enabled = not equipped,
			color = Color3.fromRGB(70, 170, 110),
			onClick = function()
				actions.equip(id)
			end,
		})
		local cost = GrappleConfig.getUpgradeCost(id, owned.level)
		Window.button(card, {
			text = if cost then `Améliorer · {cost} {EconomyConfig.CURRENCY_ICON}` else "Niveau max",
			enabled = cost ~= nil and coins >= cost,
			color = Color3.fromRGB(230, 160, 50),
			onClick = function()
				actions.upgrade(id)
			end,
		})
	end
end

return GrapplesPanel
