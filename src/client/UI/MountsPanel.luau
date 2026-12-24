--!strict
-- MountsPanel : onglet « Montures » de la fenêtre Compagnons (collection, vitesse, monture choisie).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MountConfig = require(ReplicatedStorage.Shared.Config.MountConfig)
local MountLogic = require(ReplicatedStorage.Shared.Modules.MountLogic)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

export type MountState = { owned: { [string]: boolean }, equipped: string }
export type Actions = {
	equip: (mountId: string) -> (),
	toggleRide: () -> (),
	openSummoning: () -> (),
}

local MountsPanel = {}

local CARD_HEIGHT = 136

function MountsPanel.render(container: Instance, state: MountState, riding: boolean, actions: Actions)
	local active = MountLogic.active(state.owned, state.equipped)
	Window.info(
		container,
		if active
			then `Monture choisie : <b>{active.displayName}</b> · touche G (ou bouton « Monture »). Pas sur les parcours.`
			else "Une monture te fait avancer plus vite, sans utiliser d'endurance."
	)
	Window.buttonRow(container, {
		{
			text = if riding then "Descendre" else "🏇 Monter",
			enabled = active ~= nil,
			color = Theme.COLORS.GREEN,
			onClick = actions.toggleRide,
		},
		{
			text = "✨ Invoquer une monture",
			enabled = true,
			color = Theme.COLORS.PURPLE,
			onClick = actions.openSummoning,
		},
	})
	local grid = Window.grid(container, CARD_HEIGHT)
	for order, id in MountConfig.MOUNT_ORDER do
		local mount = MountConfig.MOUNTS[id]
		local rarity = RarityConfig.get(mount.rarity)
		local owned = state.owned[id] == true
		local isActive = active ~= nil and active.id == id
		local card = Window.card(grid, rarity.color, CARD_HEIGHT, not owned)
		card.LayoutOrder = order
		Window.label(card, `{mount.icon} {mount.displayName}`, 17, Window.COLOR_TEXT, true)
		Window.label(card, rarity.displayName, 14, rarity.color, true)
		Window.label(card, MountLogic.describe(mount), 13, Theme.COLORS.ACCENT)
		Window.button(card, {
			text = if not owned then "🔒 Non possédée" elseif isActive then "Ranger" else "Choisir",
			enabled = owned,
			color = if isActive then Theme.COLORS.ORANGE else Theme.COLORS.GREEN,
			onClick = function()
				actions.equip(if isActive then "" else id)
			end,
		})
	end
end

return MountsPanel
