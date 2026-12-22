--!strict
-- GrappleStorePanel : fenêtre du Magasin de grappins (comptoir de la rue marchande).
-- Catalogue de tous les grappins (un par zone) : stats, zone, équiper (si possédé), achat en pièces ou en fragments
-- (achat direct, sans hasard). Aucun achat ici n'est aléatoire.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local GrappleStoreConfig = require(ReplicatedStorage.Shared.Config.GrappleStoreConfig)
local GrapplesPanel = require(script.Parent.GrapplesPanel)
local ModelPreview = require(script.Parent.ModelPreview)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

export type Actions = {
	equip: (string) -> (),
	buy: (string) -> (),
	exchange: (string) -> (),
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
		`Collection : <b>{owned}/{#GrappleConfig.GRAPPLE_ORDER}</b> · Fragments : <b>{inventory.fragments}</b> · Un grappin par zone : les monstres d'une zone résistent aux grappins des zones précédentes.`
	)
	Window.coins(container, coins, 32, "Ton argent :")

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
		ModelPreview.grappleThumb(holder, id, 66, 30)

		Window.label(card, `{base.displayName}{if ownedEntry then " ✓" else ""}`, 17, Window.COLOR_TEXT, true)
		Window.label(
			card,
			`{rarity.displayName}{if ownedEntry then ` · niv. {level}` else ""}`,
			14,
			rarity.color,
			true
		)
		Window.label(card, `Portée {fmt(stats.range)} · Vitesse {fmt(stats.projectileSpeed)}`, 13, Window.COLOR_MUTED)
		Window.label(
			card,
			`Recharge {fmt(stats.cooldown)} s · Corde ×{fmt(stats.ropeStrength)}`,
			13,
			Window.COLOR_MUTED
		)
		Window.label(
			card,
			`Clic ×{fmt(stats.clickPower)} · QTE ×{fmt(stats.fillSpeed)} · Attr. ×{fmt(stats.pullPower)}`,
			13,
			Window.COLOR_MUTED
		)

		local offer = GrappleStoreConfig.getOffer(id)
		Window.label(card, if offer then offer.zoneName else "Grappin de départ", 13, Theme.COLORS.ACCENT)

		if ownedEntry then
			local equipped = inventory.equipped == id
			Window.button(card, {
				text = if equipped then "Équipé ✓" else "Équiper",
				enabled = not equipped,
				color = Theme.COLORS.GREEN,
				onClick = function()
					actions.equip(id)
				end,
			})
		elseif offer and not actions.isZoneOpen(id) then
			Window.button(card, { text = "🔒 Zone à débloquer", enabled = false, onClick = function() end })
		elseif offer then
			Window.button(card, {
				text = `Acheter · {Theme.number(offer.price)} pièces`,
				enabled = coins >= offer.price,
				color = Theme.COLORS.GREEN,
				onClick = function()
					actions.buy(id)
				end,
			})
			Window.button(card, {
				text = `Échanger · {offer.fragments} fragments`,
				enabled = inventory.fragments >= offer.fragments,
				color = Theme.COLORS.PURPLE,
				onClick = function()
					actions.exchange(id)
				end,
			})
		end
	end
end

return GrappleStorePanel
