--!strict
-- UpgradesPanel : fenêtre de l'Atelier d'améliorations (comptoir de la rue marchande).
-- Grappins possédés seulement, le grappin équipé en premier : stats du niveau actuel -> niveau suivant, coût.
-- Le bouton n'envoie qu'une demande (RequestUpgradeGrapple) ; InventoryService vérifie possession et solde.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local GrapplesPanel = require(script.Parent.GrapplesPanel)
local GuideArrow = require(script.Parent.GuideArrow)
local ModelPreview = require(script.Parent.ModelPreview)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

export type Actions = {
	upgrade: (string) -> (),
}

local UpgradesPanel = {}

local CARD_HEIGHT = 198

local function fmt(value: number): string
	local text = string.format("%.2f", value):gsub("0+$", ""):gsub("%.$", "")
	return text
end

-- « Portée 60 → 61.8 » (flèche seulement s'il y a un niveau suivant)
local function statLine(label: string, now: number, nextValue: number?, suffix: string?): string
	local unit = suffix or ""
	if nextValue == nil then
		return `{label} {fmt(now)}{unit}`
	end
	return `{label} {fmt(now)}{unit} → <font color="#7CE07C">{fmt(nextValue)}{unit}</font>`
end

function UpgradesPanel.render(
	container: Instance,
	inventory: GrapplesPanel.InventoryState,
	coins: number,
	actions: Actions
)
	Window.info(
		container,
		`Each level improves range, speed, cooldown, power and QTE window (max level {GrappleConfig.UPGRADE.MAX_LEVEL}).`
	)

	Window.coins(container, coins, 32, "Your money:")

	-- Grappin équipé d'abord, puis ordre du catalogue
	local ids: { string } = {}
	for _, id in GrappleConfig.GRAPPLE_ORDER do
		if inventory.grapples[id] and id ~= inventory.equipped then
			table.insert(ids, id)
		end
	end
	if inventory.grapples[inventory.equipped] then
		table.insert(ids, 1, inventory.equipped)
	end

	local grid = Window.grid(container, CARD_HEIGHT)
	for order, id in ids do
		local base = GrappleConfig.GRAPPLES[id]
		local level = inventory.grapples[id].level
		local rarity = RarityConfig.get(base.rarity)
		local cost = GrappleConfig.getUpgradeCost(id, level)
		local now = GrappleConfig.getStats(id, level)
		local nextStats = if cost then GrappleConfig.getStats(id, level + 1) else nil
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.LayoutOrder = order
		holder.Parent = grid
		local card = Window.card(holder, rarity.color, CARD_HEIGHT)
		card.Size = UDim2.fromScale(1, 1)
		ModelPreview.grappleThumbLate(holder, id, 74, 64)

		Window.label(
			card,
			`{base.displayName}{if id == inventory.equipped then " (equipped)" else ""}`,
			16,
			Window.COLOR_TEXT,
			true
		)
		Window.progressBar(
			card,
			level / GrappleConfig.UPGRADE.MAX_LEVEL,
			rarity.color,
			`Level {level}/{GrappleConfig.UPGRADE.MAX_LEVEL}`
		)
		Window.label(card, statLine("Range", now.range, nextStats and nextStats.range), 13, Window.COLOR_MUTED)
		Window.label(
			card,
			statLine("Cooldown", now.cooldown, nextStats and nextStats.cooldown, "s"),
			13,
			Window.COLOR_MUTED
		)
		Window.label(
			card,
			statLine("Click ×", now.clickPower, nextStats and nextStats.clickPower),
			13,
			Window.COLOR_MUTED
		)
		Window.label(card, statLine("QTE ×", now.fillSpeed, nextStats and nextStats.fillSpeed), 13, Window.COLOR_MUTED)
		local affordable = cost ~= nil and coins >= cost
		local upgrade = Window.button(card, {
			text = if cost
				then `Upgrade · {Theme.number(cost)} {EconomyConfig.CURRENCY_ICON}`
				else "Max level :check:",
			enabled = affordable,
			color = Theme.COLORS.ORANGE,
			onClick = function()
				actions.upgrade(id)
			end,
		})
		if affordable and id == inventory.equipped then
			GuideArrow.register("upgrade", upgrade, "Window")
		end
	end
end

return UpgradesPanel
