--!strict
-- PetsPanel : onglet « Familiers » de la fenêtre Compagnons (collection, bonus, familier actif).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ModelPreview = require(script.Parent.ModelPreview)
local PetConfig = require(ReplicatedStorage.Shared.Config.PetConfig)
local PetLogic = require(ReplicatedStorage.Shared.Modules.PetLogic)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

export type PetState = { owned: { [string]: boolean }, equipped: string }

local PetsPanel = {}

local CARD_HEIGHT = 136

function PetsPanel.render(container: Instance, state: PetState, equip: (string) -> (), openSummoning: () -> ())
	local active = PetLogic.active(state.owned, state.equipped)
	Window.info(
		container,
		if active
			then `Familier actif : <b>{active.displayName}</b> · {PetLogic.describe(active)} par capture (au moins +1)`
			else "Aucun familier actif. Un seul te suit à la fois ; il ajoute un petit bonus à chaque capture."
	)
	Window.button(container, {
		text = "✨ Invoquer un familier",
		enabled = true,
		color = Theme.COLORS.PURPLE,
		onClick = openSummoning,
	})
	local grid = Window.grid(container, CARD_HEIGHT)
	for order, id in PetConfig.PET_ORDER do
		local pet = PetConfig.PETS[id]
		local rarity = RarityConfig.get(pet.rarity)
		local owned = state.owned[id] == true
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.LayoutOrder = order
		holder.Parent = grid
		local card = Window.card(holder, rarity.color, CARD_HEIGHT, not owned)
		card.Size = UDim2.fromScale(1, 1)
		ModelPreview.petThumb(holder, id, 74)
		Window.label(card, `{pet.icon} {pet.displayName}`, 17, Window.COLOR_TEXT, true)
		Window.label(card, rarity.displayName, 14, rarity.color, true)
		Window.label(card, PetLogic.describe(pet), 14, Theme.COLORS.ACCENT)
		local isActive = active ~= nil and active.id == id
		Window.button(card, {
			text = if not owned then "🔒 Non possédé" elseif isActive then "Ranger" else "Activer",
			enabled = owned,
			color = if isActive then Theme.COLORS.ORANGE else Theme.COLORS.GREEN,
			onClick = function()
				equip(if isActive then "" else id)
			end,
		})
	end
end

return PetsPanel
