--!strict
-- GrappleStorePanel : fenêtre du Magasin de grappins (comptoir de la rue marchande).
-- Catalogue de tous les grappins : stats, moyen d'obtention, équiper (si possédé), échange contre des fragments
-- (achat direct, sans hasard). Aucun achat ici n'est aléatoire : les invocations restent dans la fenêtre Invocation.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GachaConfig = require(ReplicatedStorage.Shared.Config.GachaConfig)
local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local GrapplesPanel = require(script.Parent.GrapplesPanel)
local ModelPreview = require(script.Parent.ModelPreview)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

export type Actions = {
	equip: (string) -> (),
	exchange: (string) -> (),
	openSummoning: () -> (),
}

local GrappleStorePanel = {}

local CARD_HEIGHT = 192

local function fmt(value: number): string
	local text = string.format("%.1f", value):gsub("%.0$", "")
	return text
end

function GrappleStorePanel.render(container: Instance, inventory: GrapplesPanel.InventoryState, actions: Actions)
	local owned = 0
	for _ in inventory.grapples do
		owned += 1
	end
	Window.info(
		container,
		`Collection : <b>{owned}/{#GrappleConfig.GRAPPLE_ORDER}</b> · Fragments : <b>{inventory.fragments}</b> · Les fragments viennent des doublons d'invocation, des missions et des événements.`
	)
	Window.button(container, {
		text = "✨ Voir les invocations (probabilités exactes)",
		enabled = true,
		color = Theme.COLORS.PURPLE,
		onClick = actions.openSummoning,
	})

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

		local price = GachaConfig.FRAGMENT_PRICES[id]
		local origin = if id == GrappleConfig.DEFAULT_GRAPPLE
			then "Grappin de départ"
			elseif price then "Invocation ou échange de fragments"
			else "Invocation"
		Window.label(card, origin, 13, Theme.COLORS.ACCENT)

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
		elseif price then
			Window.button(card, {
				text = `Échanger · {price} fragments`,
				enabled = inventory.fragments >= price,
				color = Theme.COLORS.PURPLE,
				onClick = function()
					actions.exchange(id)
				end,
			})
		end
	end
end

return GrappleStorePanel
