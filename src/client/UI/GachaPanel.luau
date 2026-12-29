--!strict
-- GachaPanel : contenu de la fenêtre « Invocation » (œufs des captures ou Étoiles).
-- Affiche AVANT tout tirage : prix, probabilité exacte de chaque objet (GachaLogic.odds, la même fonction que
-- le serveur), compteur de pity et règle des doublons.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local FeatureConfig = require(ReplicatedStorage.Shared.Config.FeatureConfig)
local GachaConfig = require(ReplicatedStorage.Shared.Config.GachaConfig)
local GachaLogic = require(ReplicatedStorage.Shared.Modules.GachaLogic)
local GuideArrow = require(script.Parent.GuideArrow)
local ModelPreview = require(script.Parent.ModelPreview)
local PetConfig = require(ReplicatedStorage.Shared.Config.PetConfig)
local PremiumConfig = require(ReplicatedStorage.Shared.Config.PremiumConfig)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local SummonArtConfig = require(ReplicatedStorage.Shared.Config.SummonArtConfig)
local SummonCatalog = require(ReplicatedStorage.Shared.Modules.SummonCatalog)
local Theme = require(script.Parent.Theme)
local TouchLayout = require(script.Parent.TouchLayout)
local Window = require(script.Parent.Window)

export type GachaState = {
	pity: { [string]: number },
	eggGauge: number,
	freeEggs: number,
}

export type StarWallet = {
	stars: number,
	allowed: boolean, -- tirages payants permis à ce joueur (PolicyService, lu par le serveur)
	known: boolean, -- politique lue
}

export type Actions = {
	refresh: () -> (),
	pull: (bannerId: string, count: number, payment: GachaConfig.Payment) -> (),
	openShop: () -> (),
}

export type Result = { id: string, isNew: boolean, bond: number }

local COLOR_STARS = Color3.fromRGB(112, 40, 226) -- violet de la Boutique

local GachaPanel = {}

local selectedBanner = GachaConfig.DEFAULT_BANNER -- œuf affiché
local eggImage: ImageLabel? = nil -- œuf affiché, pour le secouer pendant un tirage

-- Œuf à afficher à la prochaine ouverture (boutons « Invoquer » de la fenêtre Compagnons).
function GachaPanel.selectBanner(bannerId: string)
	local banner = GachaConfig.BANNERS[bannerId]
	if banner and FeatureConfig.isSummonOpen(banner.kind) then
		selectedBanner = bannerId
	end
end

local function percent(p: number): string
	local text = string.format("%.2f", p * 100):gsub("0+$", ""):gsub("%.$", "")
	return text .. "%"
end

-- Place une image au milieu de la scène, en proportion de sa hauteur : même composition sur tous les écrans.
local function centered(view: GuiObject, y: number, height: number, ratio: number)
	view.AnchorPoint = Vector2.new(0.5, 0.5)
	view.Position = UDim2.fromScale(0.5, y)
	view.Size = UDim2.fromScale(height * ratio, height)
	view.SizeConstraint = Enum.SizeConstraint.RelativeYY
end

local function image(parent: Instance, name: string, id: string, zIndex: number): ImageLabel
	local label = Instance.new("ImageLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Image = id
	label.ZIndex = zIndex
	label.Parent = parent
	return label
end

-- Grotte de cristal et nid ; l'appelant pose l'œuf ou le familier (ZIndex 2) entre les deux.
local function cave(parent: Instance, position: UDim2, size: UDim2): Frame
	local frame = Instance.new("Frame")
	frame.Name = "Stage"
	frame.BackgroundColor3 = Color3.fromRGB(44, 40, 112)
	frame.ClipsDescendants = true
	frame.Position = position
	frame.Size = size
	frame.Parent = parent
	Theme.corner(frame, 14)
	Theme.outline(frame, Color3.fromRGB(150, 110, 255), 3)

	local back = image(frame, "Cave", SummonArtConfig.STAGE, 1)
	back.Size = UDim2.fromScale(1, 1)
	back.ScaleType = Enum.ScaleType.Crop
	Theme.corner(back, 14)
	centered(image(frame, "Nest", SummonArtConfig.NEST, 3), 0.7, 0.55, 2)
	return frame
end

-- Œuf dans son nid et garantie
local function stage(parent: Instance, position: UDim2, size: UDim2, pity: number, banner: GachaConfig.Banner)
	local frame = cave(parent, position, size)
	local egg = image(frame, "Egg", SummonArtConfig.EGG, 2)
	centered(egg, 0.41, 0.8, 0.75)
	eggImage = egg
	-- Léger balancement ; s'arrête tout seul quand la fenêtre détruit l'image
	egg.Rotation = -2.5
	TweenService
		:Create(
			egg,
			TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Rotation = 2.5 }
		)
		:Play()

	-- Garantie : toujours visible avant de payer (politique Roblox)
	local guaranteed = GachaLogic.isPityDraw(banner, pity)
	local bar = Theme.bar(frame, 24, Theme.COLORS.GOLD)
	bar.frame.AnchorPoint = Vector2.new(0.5, 1)
	bar.frame.Position = UDim2.new(0.5, 0, 1, -8)
	bar.frame.Size = UDim2.new(1, -20, 0, 24)
	bar.frame.ZIndex = 4
	Theme.setBar(
		bar,
		if guaranteed then 1 else pity / banner.pity.threshold,
		if guaranteed
			then "Next pull: Legendary or better GUARANTEED!"
			else `Legendary or better guaranteed by pull {banner.pity.threshold}: {pity} / {banner.pity.threshold}`
	)
end

-- Secoue l'œuf pendant que le serveur tire
function GachaPanel.shakeEgg()
	local egg = eggImage
	if egg == nil or egg.Parent == nil then
		return
	end
	TweenService
		:Create(egg, TweenInfo.new(0.06, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 12, true), { Rotation = 9 })
		:Play()
end

-- Chance exacte de chaque familier au prochain tirage, visible avant de payer (politique Roblox)
local function oddsStrip(
	container: Instance,
	banner: GachaConfig.Banner,
	odds: { [string]: number },
	owned: { [string]: boolean },
	height: number
)
	local row = Window.row(container, height)
	local count = #banner.items
	for index, item in banner.items do
		local entry = SummonCatalog.get(item.id) :: SummonCatalog.Entry
		local rarity = RarityConfig.get(item.rarity)
		local cell = Instance.new("Frame")
		cell.Name = item.id
		cell.Position = UDim2.new((index - 1) / count, 4, 0, 3)
		cell.Size = UDim2.new(1 / count, -8, 1, -6)
		cell.BackgroundColor3 = Theme.darken(rarity.color, 0.5)
		cell.Parent = row
		Theme.corner(cell, 10)
		Theme.outline(cell, rarity.color, 2.5)
		local thumbSize = height - 58
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.AnchorPoint = Vector2.new(0.5, 0)
		holder.Position = UDim2.fromScale(0.5, 0)
		holder.Size = UDim2.fromOffset(thumbSize + 8, thumbSize)
		holder.Parent = cell
		if entry.kind ~= "Pet" or not ModelPreview.petThumb(holder, item.id, thumbSize, 2) then
			Theme.icon(holder, entry.icon, thumbSize - 8).Position = UDim2.fromOffset(8, 4)
		end
		local function line(text: string, size: number, y: number, color: Color3)
			local label = Window.label(cell, text, size, color, true)
			label.TextXAlignment = Enum.TextXAlignment.Center
			label.TextWrapped = false
			label.Position = UDim2.new(0, 0, 1, y)
			label.Size = UDim2.new(1, 0, 0, size + 4)
			label.ZIndex = 2
		end
		line(entry.displayName .. (if owned[item.id] then " :check:" else ""), 14, -48, Theme.COLORS.TEXT)
		line(percent(odds[item.id]), 20, -28, Theme.lighten(rarity.color, 0.45))
	end
end

-- Carte d'une façon d'obtenir l'œuf : icône, titre, note ; le bas est rempli par l'appelant
local function wayCard(parent: Instance, color: Color3, icon: string, title: string, note: string): Frame
	local card = Instance.new("Frame")
	card.BackgroundColor3 = Theme.darken(color, 0.55)
	card.Parent = parent
	Theme.corner(card, 12)
	Theme.outline(card, color, 3)
	Theme.icon(card, icon, 40).Position = UDim2.fromOffset(8, 5)
	local heading = Window.label(card, title, 18, nil, true)
	heading.Position = UDim2.fromOffset(56, 4)
	heading.Size = UDim2.new(1, -62, 0, 22)
	heading.TextWrapped = false
	local text = Window.label(card, note, 14, Theme.COLORS.ACCENT, true)
	text.Position = UDim2.fromOffset(56, 26)
	text.Size = UDim2.new(1, -62, 0, 18)
	text.TextWrapped = false
	return card
end

function GachaPanel.render(
	container: Instance,
	state: GachaState,
	owned: { [string]: boolean },
	wallet: StarWallet,
	actions: Actions
)
	local banner = GachaConfig.BANNERS[selectedBanner]
	local pity = state.pity[banner.id] or 0
	local odds = GachaLogic.odds(banner, pity)

	local tabs: { Window.Button } = {}
	for _, id in GachaConfig.BANNER_ORDER do
		if not FeatureConfig.isSummonOpen(GachaConfig.BANNERS[id].kind) then
			continue
		end
		table.insert(tabs, {
			text = `{if GachaConfig.BANNERS[id].kind == "Mount" then ":horse:" else ":paw:"} {GachaConfig.BANNERS[id].displayName}`,
			enabled = true,
			color = if id == banner.id then Theme.COLORS.BLUE else Theme.COLORS.PANEL_DARK,
			onClick = function()
				selectedBanner = id
				actions.refresh()
			end,
		})
	end
	if #tabs > 1 then
		Window.buttonRow(container, tabs)
	end

	-- PC, tablette : scène, chances, façons de payer, de haut en bas. Téléphone : scène à gauche, paiement à droite.
	local phone = TouchLayout.isPhone()
	local ways: Frame
	if phone then
		local top = Window.row(container, 202)
		stage(top, UDim2.fromOffset(4, 4), UDim2.new(0.48, -8, 1, -8), pity, banner)
		ways = Instance.new("Frame")
		ways.BackgroundTransparency = 1
		ways.Position = UDim2.new(0.48, 4, 0, 4)
		ways.Size = UDim2.new(0.52, -8, 1, -8)
		ways.Parent = top
		oddsStrip(container, banner, odds, owned, 104)
	else
		stage(Window.row(container, 232), UDim2.fromOffset(4, 4), UDim2.new(1, -8, 1, -8), pity, banner)
		oddsStrip(container, banner, odds, owned, 132)
		ways = Window.row(container, 108)
	end

	-- Étoiles = achetées en Robux : proposées seulement si la politique Roblox du joueur l'autorise (le serveur revérifie)
	local sellsStars = banner.costStars ~= nil and wallet.allowed
	local cards: { Frame } = {}
	if banner.captureEggs then
		local goal = GachaConfig.EGG_GAUGE.goal
		local ready = state.freeEggs > 0
		local card = wayCard(
			ways,
			Theme.COLORS.GREEN,
			":egg:",
			"With your captures",
			if ready
				then `{state.freeEggs} egg{if state.freeEggs > 1 then "s" else ""} to open!`
				else "Free: full gauge = 1 egg"
		)
		local bar = Theme.bar(card, 40, Theme.COLORS.GOLD)
		bar.frame.Position = UDim2.new(0, 10, 1, -44)
		bar.frame.Size = UDim2.new(if ready then 0.42 else 1, if ready then -10 else -20, 0, 38)
		bar.label.TextSize = 18
		Theme.setBar(bar, state.eggGauge / goal, `{state.eggGauge} / {goal}`)
		if ready then
			local open = Window.button(card, {
				text = ":sparkle: Open",
				enabled = true,
				color = Theme.COLORS.GREEN,
				onClick = function()
					actions.pull(banner.id, 1, "Egg")
				end,
			})
			open.Position = UDim2.new(0.42, 10, 1, -44)
			open.Size = UDim2.new(0.58, -20, 0, 38)
			open.TextSize = 20
			GuideArrow.register("openEgg", open, "Window")
		end
		table.insert(cards, card)
	end
	if sellsStars then
		local card = wayCard(
			ways,
			COLOR_STARS,
			PremiumConfig.CURRENCY_ICON,
			`With {PremiumConfig.CURRENCY_NAME}`,
			`You have {Theme.number(wallet.stars)}   ·   ×1: {banner.costStars}   ·   ×10: {banner.tenCostStars}`
		)
		local specs: { Window.Button } = {}
		-- ×1 et ×10 toujours visibles ; gris quand il manque des Étoiles
		for _, count in { 1, 10 } do
			local price = GachaConfig.getStarPrice(banner, count) :: number
			local affordable = wallet.stars >= price
			table.insert(specs, {
				text = `×{count}   {PremiumConfig.CURRENCY_ICON} {Theme.number(price)}`,
				enabled = true,
				color = if affordable then COLOR_STARS else Theme.COLORS.GREY,
				-- Pas assez d'Étoiles : la Boutique s'ouvre, rien n'est acheté d'ici
				onClick = if affordable
					then function()
						actions.pull(banner.id, count, "Stars")
					end
					else actions.openShop,
			})
		end
		for index, spec in specs do
			local button = Window.button(card, spec)
			button.Position = UDim2.new((index - 1) / #specs, if index == 1 then 10 else 5, 1, -44)
			button.Size = UDim2.new(1 / #specs, -15, 0, 38)
			button.TextSize = 20
		end
		table.insert(cards, card)
	end
	for index, card in cards do
		if phone then
			card.Position = UDim2.new(0, 0, (index - 1) / #cards, if index > 1 then 4 else 0)
			card.Size = UDim2.new(1, 0, 1 / #cards, -4)
		else
			card.Position = UDim2.new((index - 1) / #cards, 4, 0, 4)
			card.Size = UDim2.new(1 / #cards, -8, 1, -8)
		end
	end
	if banner.costStars ~= nil and wallet.known and not wallet.allowed then
		Window.info(
			container,
			"Pulls paid with Stars aren't available for your account. You still get free eggs from captures."
		)
	end

	-- Probabilités exactes, objet par objet
	Window.section(container, "Pets")
	if banner.kind == "Pet" then
		Window.info(
			container,
			`Duplicate: +{PetConfig.BOND_DUPLICATE} bond with your pet. A pull paid with Stars gives no Stars back.`
		)
	end
	local grid = Window.grid(container, 108)
	for order, item in banner.items do
		local base = SummonCatalog.get(item.id) :: SummonCatalog.Entry -- vérifié au démarrage (GachaService)
		local rarity = RarityConfig.get(item.rarity)
		local isOwned = owned[item.id] == true
		-- L'aperçu 3D est posé par-dessus la carte (dedans, sa mise en liste le décalerait)
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.LayoutOrder = order
		holder.Parent = grid
		local card = Window.card(holder, rarity.color, 108)
		card.Size = UDim2.fromScale(1, 1)
		if base.kind == "Pet" then
			ModelPreview.petThumb(holder, item.id, 62, 6)
		end
		Window.label(
			card,
			`{base.icon} {base.displayName}{if isOwned then " :check:" else ""}`,
			16,
			Window.COLOR_TEXT,
			true
		)
		Window.label(card, base.effect, 13, Theme.COLORS.ACCENT)
		Window.label(card, `{rarity.displayName} · <b>{percent(odds[item.id])}</b>`, 14, rarity.color)
	end
end

-- Affiche les résultats d'un tirage (dans la fenêtre déjà ouverte), du plus rare au plus commun.
local function gainText(result: Result): string
	if result.isNew then
		return ":star: NEW!"
	end
	return if result.bond > 0 then `+{result.bond} bond` else "Duplicate"
end

local function centerLabel(parent: Instance, text: string, size: number, color: Color3, y: UDim): TextLabel
	local label = Window.label(parent, text, size, color, true)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextWrapped = false
	label.Position = UDim2.new(UDim.new(0, 0), y)
	label.Size = UDim2.new(1, 0, 0, size + 6)
	label.ZIndex = 5
	return label
end

-- Dessine un résultat dans une carte de la séquence d'ouverture (ChestOpening.CARD_SIZE)
function GachaPanel.drawResult(card: Frame, result: Result)
	local base = SummonCatalog.get(result.id)
	if base == nil then
		return
	end
	local rarity = RarityConfig.get(base.rarity)
	local size = 118
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = UDim2.new(0.5, 0, 0, 6)
	holder.Size = UDim2.fromOffset(size, size)
	holder.Parent = card
	if base.kind ~= "Pet" or not ModelPreview.petThumb(holder, result.id, size, 0) then
		Theme.icon(holder, base.icon, size - 8).Position = UDim2.fromOffset(4, 4)
	end
	centerLabel(card, base.displayName, 18, Theme.COLORS.TEXT, UDim.new(1, -74))
	centerLabel(card, rarity.displayName, 14, Theme.lighten(rarity.color, 0.4), UDim.new(1, -50))
	centerLabel(card, gainText(result), 13, Theme.COLORS.ACCENT, UDim.new(1, -27))
end

return GachaPanel
