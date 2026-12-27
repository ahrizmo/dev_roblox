--!strict
-- PetsPanel : onglet « Familiers » de la fenêtre Compagnons (collection, bonus, flair, lien, familier actif).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ModelPreview = require(script.Parent.ModelPreview)
local PetConfig = require(ReplicatedStorage.Shared.Config.PetConfig)
local PetLogic = require(ReplicatedStorage.Shared.Modules.PetLogic)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

export type PetState = { owned: { [string]: boolean }, equipped: string, bonds: { [string]: number } }

local PetsPanel = {}

local CARD_HEIGHT = 186
local HERO_HEIGHT = 148
local HERO_THUMB = 134
local BOND_COLOR = Color3.fromRGB(255, 110, 160)

local function bondText(points: number?): (number, string)
	local into, needed = PetLogic.bondProgress(points)
	local level = PetLogic.bondLevel(points)
	if needed == nil then
		return 1, `:bond: Bond {level} · max`
	end
	return into / needed, `:bond: Bond {level} · {into} / {needed}`
end

-- Grande carte du familier actif : aperçu, bonus, flair, barre de lien et prochaine récompense.
local function hero(container: Instance, pet: PetConfig.PetDef, points: number?)
	local rarity = RarityConfig.get(pet.rarity)
	local level = PetLogic.bondLevel(points)
	local row = Window.row(container, HERO_HEIGHT + 8)
	local card = Window.card(row, rarity.color, HERO_HEIGHT)
	card.Position = UDim2.fromOffset(4, 4)
	card.Size = UDim2.new(1, -8, 0, HERO_HEIGHT)
	local padding = card:FindFirstChildOfClass("UIPadding")
	if padding then
		padding.PaddingRight = UDim.new(0, HERO_THUMB + 20)
	end
	ModelPreview.petThumb(row, pet.id, HERO_THUMB, 10)
	Window.label(card, `{pet.icon} {pet.displayName}`, 21, Window.COLOR_TEXT, true)
	Window.label(card, `{PetLogic.describe(pet)} per capture (at least +1)`, 15, Theme.COLORS.ACCENT)
	Window.label(
		card,
		`Scent <b>{pet.sense.title}</b>: {pet.sense.text} · {PetLogic.senseRange(pet, level)} studs`,
		15
	)
	local fraction, text = bondText(points)
	Window.progressBar(card, fraction, BOND_COLOR, text)
	local reward = PetLogic.nextReward(level)
	Window.label(
		card,
		if reward then `At bond {reward.level}: {reward.text}` else "All rewards earned!",
		14,
		Window.COLOR_MUTED
	)
end

function PetsPanel.render(container: Instance, state: PetState, equip: (string) -> (), openSummoning: () -> ())
	local active = PetLogic.active(state.owned, state.equipped)
	if active then
		hero(container, active, state.bonds[active.id])
		Window.info(
			container,
			`Capture together to strengthen your bond: +{PetConfig.BOND_CAPTURE}, or +{PetConfig.BOND_CAPTURE + PetConfig.BOND_SENSED_BONUS} if it was the monster your pet pointed out.`
		)
	else
		Window.info(
			container,
			"No active pet. Only one follows you at a time: it adds a small bonus to your captures and sniffs out monsters."
		)
	end
	Window.button(container, {
		text = ":sparkle: Summon a pet",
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
		local sense = Window.label(card, `<b>{pet.sense.title}</b>: {pet.sense.text}`, 13)
		sense.TextWrapped = true
		sense.Size = UDim2.new(1, 0, 0, 32)
		sense.AutomaticSize = Enum.AutomaticSize.None
		sense.TextYAlignment = Enum.TextYAlignment.Top
		local _, bond = bondText(state.bonds[id])
		Window.label(card, if owned then bond else ":bond: No bond yet", 13, Window.COLOR_MUTED)
		local isActive = active ~= nil and active.id == id
		Window.button(card, {
			text = if not owned then ":lock: Not owned" elseif isActive then "Put away" else "Activate",
			enabled = owned,
			color = if isActive then Theme.COLORS.ORANGE else Theme.COLORS.GREEN,
			onClick = function()
				equip(if isActive then "" else id)
			end,
		})
	end
end

return PetsPanel
