--!strict
-- GrappleStorePanel : fenêtre du Magasin de grappins (comptoir de la rue marchande).
-- Catalogue de tous les grappins (un par zone) : stats, zone, équiper (si possédé), achat en pièces
-- (achat direct, sans hasard).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local GrappleStoreConfig = require(ReplicatedStorage.Shared.Config.GrappleStoreConfig)
local GrapplesPanel = require(script.Parent.GrapplesPanel)
local GuideArrow = require(script.Parent.GuideArrow)
local ModelPreview = require(script.Parent.ModelPreview)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

export type Actions = {
	equip: (string) -> (),
	buy: (string) -> (),
	isZoneOpen: (string) -> boolean, -- zone du grappin existante et débloquée
}

local GrappleStorePanel = {}

local CARD_HEIGHT = 240

local function fmt(value: number): string
	local text = string.format("%.1f", value):gsub("%.0$", "")
	return text
end

function GrappleStorePanel.render(
	container: Instance,
	inventory: GrapplesPanel.InventoryState,
	coins: number,
	actions: Actions
)
	local owned = 0
	for _ in inventory.grapples do
		owned += 1
	end
	Window.info(
		container,
		`Collection: <b>{owned}/{#GrappleConfig.GRAPPLE_ORDER}</b> · One grapple per world: a world's monsters resist the grapples of earlier worlds.`
	)
	Window.coins(container, coins, 32, "Your money:")

	local grid = Window.grid(container, CARD_HEIGHT)
	for order, id in GrappleConfig.GRAPPLE_ORDER do
		local base = GrappleConfig.GRAPPLES[id]
		local rarity = RarityConfig.get(base.rarity)
		local ownedEntry = inventory.grapples[id]
		local level = if ownedEntry then ownedEntry.level else 1
		local stats = GrappleConfig.getStats(id, level)
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.LayoutOrder = order
		holder.Parent = grid
		local card = Window.card(holder, rarity.color, CARD_HEIGHT, ownedEntry == nil)
		card.Size = UDim2.fromScale(1, 1)
		ModelPreview.grappleThumbLate(holder, id, 66, 30)

		Window.label(card, `{base.displayName}{if ownedEntry then " :check:" else ""}`, 17, Window.COLOR_TEXT, true)
		Window.label(card, `{rarity.displayName}{if ownedEntry then ` · Lv. {level}` else ""}`, 14, rarity.color, true)
		Window.label(card, `Range {fmt(stats.range)} · Speed {fmt(stats.projectileSpeed)}`, 13, Window.COLOR_MUTED)
		Window.label(
			card,
			`Cooldown {fmt(stats.cooldown)}s · Rope ×{fmt(stats.ropeStrength)}`,
			13,
			Window.COLOR_MUTED
		)
		Window.label(
			card,
			`Click ×{fmt(stats.clickPower)} · QTE ×{fmt(stats.fillSpeed)} · Pull ×{fmt(stats.pullPower)}`,
			13,
			Window.COLOR_MUTED
		)

		local offer = GrappleStoreConfig.getOffer(id)
		Window.label(card, if offer then offer.zoneName else "Starter grapple", 13, Theme.COLORS.ACCENT)

		if ownedEntry then
			local equipped = inventory.equipped == id
			Window.button(card, {
				text = if equipped then "Equipped :check:" else "Equip",
				enabled = not equipped,
				color = Theme.COLORS.GREEN,
				onClick = function()
					actions.equip(id)
				end,
			})
		elseif offer and not actions.isZoneOpen(id) then
			Window.button(card, { text = ":lock: World locked", enabled = false, onClick = function() end })
		elseif offer then
			local buy = Window.button(card, {
				text = `Buy · {Theme.number(offer.price)} Coins`,
				enabled = coins >= offer.price,
				color = Theme.COLORS.GREEN,
				onClick = function()
					actions.buy(id)
				end,
			})
			if coins >= offer.price then
				GuideArrow.register(`buy_{id}`, buy, "Window")
			end
		end
	end
end

return GrappleStorePanel
