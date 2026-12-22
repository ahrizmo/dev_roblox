--!strict
-- ShopPanel : contenu des fenêtres « Boutique » (Premium) et « Boutique cosmétique ». Cosmétique uniquement.
-- Affiche AVANT tout achat : packs d'Étoiles (quantités fixes), et pour la bannière Premium la probabilité exacte
-- de chaque style (GachaLogic.odds, la même fonction que le serveur), le pity et le compteur.
-- Joueur restreint (politique Roblox) : la bannière est masquée, seul l'achat direct est proposé.
-- Urgence : uniquement vraie. L'offre de la semaine (ShopLogic) finit réellement à l'heure affichée, côté serveur aussi ;
-- les étiquettes « meilleure offre » et « −10 % » sont calculées sur les vrais prix.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GachaLogic = require(ReplicatedStorage.Shared.Modules.GachaLogic)
local PremiumConfig = require(ReplicatedStorage.Shared.Config.PremiumConfig)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local ShopArt = require(script.Parent.ShopArt)
local ShopLogic = require(ReplicatedStorage.Shared.Modules.ShopLogic)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

export type PremiumState = {
	stars: number,
	styles: { [string]: boolean },
	equippedStyle: string,
	pity: { [string]: number },
	randomAllowed: boolean,
	policyKnown: boolean,
}

export type Actions = {
	buyProduct: (productId: number) -> (),
	pull: (bannerId: string, count: number) -> (),
	buyStyle: (styleId: string, price: number) -> (), -- price : prix affiché, jamais dépassé par le serveur
	equipStyle: (styleId: string) -> (),
	refresh: () -> (), -- redessine la fenêtre (fin de l'offre)
}

export type Result = { id: string, isNew: boolean, refund: number }

local ShopPanel = {}

local ICON = PremiumConfig.CURRENCY_ICON
local ROBUX = utf8.char(0xE002) -- logo Robux de Roblox
local COLORS = Theme.COLORS
local NIGHT_TOP = Color3.fromRGB(58, 34, 158)
local NIGHT_BOTTOM = Color3.fromRGB(26, 104, 214)
local CARD_SIZE = Vector2.new(244, 206)

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function percentText(p: number): (string, boolean)
	local exact = p * 100
	local rounded = math.floor(exact * 100 + 0.5) / 100
	local text = string.format("%.2f", rounded):gsub("0+$", ""):gsub("%.$", "")
	return text .. " %", math.abs(rounded - exact) > 1e-9
end

local function text(
	parent: Instance,
	value: string,
	size: number,
	position: UDim2,
	box: UDim2,
	align: Enum.TextXAlignment?
): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = position
	l.Size = box
	l.Font = Theme.FONT_TITLE
	l.TextScaled = true -- réduit si la place manque (téléphone en portrait), jamais agrandi au-delà de `size`
	l.TextColor3 = COLORS.TEXT
	l.TextXAlignment = align or Enum.TextXAlignment.Center
	l.RichText = true
	l.Text = value
	l.ZIndex = 6
	l.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = size
	limit.Parent = l
	Theme.stroke(l, math.clamp(size / 10, 1.5, 3))
	return l
end

-- Section : pastille sombre centrée entre deux filets
local function section(parent: Instance, title: string)
	local row = Window.row(parent, 40)
	for _, side in { 0, 1 } do
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(side, 0.5)
		line.Position = UDim2.fromScale(side, 0.5)
		line.Size = UDim2.new(0.5, -170, 0, 2)
		line.BackgroundColor3 = COLORS.MUTED
		line.BorderSizePixel = 0
		line.Parent = row
		local fade = Instance.new("UIGradient")
		fade.Transparency = NumberSequence.new(if side == 0 then 1 else 0.3, if side == 0 then 0.3 else 1)
		fade.Parent = line
	end
	local pill = Instance.new("Frame")
	pill.AnchorPoint = Vector2.new(0.5, 0.5)
	pill.Position = UDim2.fromScale(0.5, 0.5)
	pill.Size = UDim2.fromOffset(300, 34)
	pill.Parent = row
	Theme.gradient(pill, Color3.fromRGB(78, 86, 124), Color3.fromRGB(48, 54, 84))
	Theme.corner(pill, 17)
	Theme.outline(pill)
	ShopArt.shine(pill, 17, 0.12)
	text(pill, title, 20, UDim2.fromOffset(12, 4), UDim2.new(1, -24, 1, -8))
end

-- Fond coloré à rayons d'une carte ou d'une bannière (contenu placé librement par l'appelant)
local function backdrop(parent: Instance, color: Color3, bottom: Color3?, rays: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = "Card"
	frame.ClipsDescendants = false
	frame.Parent = parent
	Theme.gradient(frame, Theme.lighten(color, 0.12), bottom or Theme.darken(color, 0.38))
	Theme.corner(frame, 14)
	ShopArt.sunburst(frame, rays, 14)
	-- Liseré clair à l'intérieur du contour sombre
	local rim = Instance.new("Frame")
	rim.Name = "Rim"
	rim.BackgroundTransparency = 1
	rim.Position = UDim2.fromOffset(2, 2)
	rim.Size = UDim2.new(1, -4, 1, -4)
	rim.Parent = frame
	Theme.corner(rim, 12)
	Theme.outline(rim, Theme.lighten(color, 0.4), 2)
	Theme.outline(frame, nil, 3)
	return frame
end

-- Gros bouton de prix
local function priceButton(parent: Instance, spec: Window.Button, position: UDim2, size: UDim2): TextButton
	local b = Window.button(parent, spec)
	b.Position = position
	b.Size = size
	b.Font = Theme.FONT_TITLE
	b.TextSize = 23
	b.ZIndex = 7
	return b
end

-- Étiquette à cheval sur le haut d'une carte
local function tag(parent: Instance, value: string, color: Color3)
	local t = Instance.new("Frame")
	t.Name = "Tag"
	t.AnchorPoint = Vector2.new(0.5, 0)
	t.Position = UDim2.new(0.5, 0, 0, -8)
	t.Size = UDim2.new(0.82, 0, 0, 28)
	t.BackgroundColor3 = color
	t.ZIndex = 8
	t.Parent = parent
	Theme.corner(t, 14)
	Theme.outline(t)
	Theme.bevel(t)
	text(t, value, 18, UDim2.fromOffset(8, 3), UDim2.new(1, -16, 1, -6))
end

local function cardGrid(parent: Instance): Frame
	local grid = Window.grid(parent, CARD_SIZE.Y)
	local layout = grid:FindFirstChildOfClass("UIGridLayout") :: UIGridLayout
	layout.CellSize = UDim2.fromOffset(CARD_SIZE.X, CARD_SIZE.Y)
	layout.CellPadding = UDim2.fromOffset(14, 18)
	local padding = grid:FindFirstChildOfClass("UIPadding") :: UIPadding
	padding.PaddingTop = UDim.new(0, 10) -- place des étiquettes
	return grid
end

-- Pastille sombre en bas de carte (quantité, rareté et chance)
local function chip(parent: Instance, value: string)
	local c = Instance.new("Frame")
	c.AnchorPoint = Vector2.new(0.5, 1)
	c.Position = UDim2.new(0.5, 0, 1, -60)
	c.Size = UDim2.new(1, -28, 0, 26)
	c.BackgroundColor3 = COLORS.OUTLINE
	c.BackgroundTransparency = 0.5
	c.ZIndex = 6
	c.Parent = parent
	Theme.corner(c, 13)
	text(c, value, 17, UDim2.fromOffset(8, 2), UDim2.new(1, -16, 1, -4))
end

local function artBox(parent: Instance, position: UDim2, size: UDim2): Frame
	local box = Instance.new("Frame")
	box.Name = "Art"
	box.BackgroundTransparency = 1
	box.Position = position
	box.Size = size
	box.ZIndex = 4
	box.Parent = parent
	return box
end

-- Offre de la semaine : style réduit, prix normal barré, vraie heure de fin.
local function renderOffer(container: Instance, state: PremiumState, actions: Actions, offer: ShopLogic.Offer)
	local style = PremiumConfig.STYLES[offer.styleId]
	local owned = state.styles[offer.styleId] == true
	local banner = backdrop(container, Color3.fromRGB(240, 92, 40), Color3.fromRGB(170, 20, 60), 0.16)
	banner.Name = "WeeklyOffer"
	banner.Size = UDim2.new(1, -8, 0, 168)
	ShopArt.rope(artBox(banner, UDim2.fromScale(0.01, 0.08), UDim2.fromScale(0.3, 0.84)), style, 44)

	local left = Enum.TextXAlignment.Left
	local title = text(banner, "OFFRE DE LA SEMAINE", 32, UDim2.new(0.32, 0, 0, 10), UDim2.new(0.4, 0, 0, 38), left)
	ShopArt.textGradient(title, Color3.fromRGB(255, 244, 120), Color3.fromRGB(255, 170, 30))
	local timer =
		text(banner, "", 20, UDim2.new(0.73, 0, 0, 14), UDim2.new(0.27, -14, 0, 28), Enum.TextXAlignment.Right)
	text(banner, style.displayName, 28, UDim2.new(0.32, 0, 0, 52), UDim2.new(0.4, 0, 0, 34), left)
	text(
		banner,
		`Corde {RarityConfig.get(style.rarity).displayName}{if style.trail then " · ✨ traînée" else ""}`,
		17,
		UDim2.new(0.32, 0, 0, 88),
		UDim2.new(0.4, 0, 0, 22),
		left
	)
	text(
		banner,
		`Ensuite : retour à {Theme.number(style.directPrice)} {ICON}`,
		15,
		UDim2.new(0.32, 0, 1, -40),
		UDim2.new(0.4, 0, 0, 20),
		left
	)

	local position, size = UDim2.new(0.73, 0, 1, -64), UDim2.new(0.27, -16, 0, 48)
	if owned then
		local equipped = state.equippedStyle == offer.styleId
		text(banner, "✓ Déjà à toi", 20, UDim2.new(0.73, 0, 1, -98), UDim2.new(0.27, -16, 0, 26))
		priceButton(banner, {
			text = if equipped then "Retirer" else "Équiper",
			enabled = true,
			color = if equipped then COLORS.GREY else COLORS.BLUE,
			onClick = function()
				actions.equipStyle(if equipped then "" else offer.styleId)
			end,
		}, position, size)
	else
		text(
			banner,
			`<s>{Theme.number(style.directPrice)}</s>  <font color="#ffdc32">−{PremiumConfig.OFFER_DISCOUNT} %</font>`,
			24,
			UDim2.new(0.73, 0, 1, -98),
			UDim2.new(0.27, -16, 0, 28)
		)
		priceButton(banner, {
			text = `{ICON} {Theme.number(offer.price)}`,
			enabled = state.stars >= offer.price,
			color = COLORS.LIME,
			onClick = function()
				actions.buyStyle(offer.styleId, offer.price)
			end,
		}, position, size)
	end

	task.spawn(function()
		-- S'arrête quand la fenêtre est redessinée ou fermée
		while timer:IsDescendantOf(game) do
			local remaining = offer.endsAt - serverNow()
			if remaining <= 0 then
				actions.refresh()
				return
			end
			timer.Text = `⏰ Fin dans {ShopLogic.remainingText(remaining)}`
			task.wait(1)
		end
	end)
end

-- Bannière Premium (objet aléatoire payant) : chance exacte de chaque style, garantie, tirages.
-- Renvoie vrai si une probabilité affichée est arrondie.
local function renderBanner(
	container: Instance,
	state: PremiumState,
	actions: Actions,
	odds: { [string]: number }
): boolean
	local banner = PremiumConfig.BANNERS[PremiumConfig.DEFAULT_BANNER]
	local pity = state.pity[banner.id] or 0
	local hero = backdrop(container, NIGHT_TOP, NIGHT_BOTTOM, 0.1)
	hero.Name = "Banner"
	hero.Size = UDim2.new(1, -8, 0, 312)
	for _, spot in
		{ { 0.33, 0.24, 16 }, { 0.42, 0.33, 10 }, { 0.62, 0.22, 12 }, { 0.03, 0.12, 14 }, { 0.26, 0.09, 10 } }
	do
		local spark = Theme.icon(hero, "★", spot[3] * 1.4)
		spark.Position = UDim2.fromScale(spot[1], spot[2])
		spark.TextTransparency = 0.35
	end
	ShopArt.stars(artBox(hero, UDim2.fromOffset(6, 26), UDim2.new(0.29, 0, 0, 176)), 3)

	local title = text(hero, banner.displayName:upper(), 36, UDim2.new(0.3, 0, 0, 10), UDim2.new(0.68, 0, 0, 40))
	-- string.upper ne traite pas les lettres accentuées
	title.Text = title.Text:gsub("é", "É")
	ShopArt.textGradient(title, Color3.fromRGB(255, 244, 120), Color3.fromRGB(255, 160, 30))

	-- Vignettes de plus en plus grandes, de la plus courante à la plus rare
	local anyRounded = false
	local count = #banner.items
	local gap = 0.008
	local first, total = 0.3, 0.685
	local unit = (total - gap * (count - 1)) / (count + 0.07 * count * (count - 1) / 2)
	local x = first
	for index, item in banner.items do
		local style = PremiumConfig.STYLES[item.id]
		local rarity = RarityConfig.get(item.rarity)
		local width = unit * (1 + 0.07 * (index - 1))
		local height = 98 + (index - 1) * 10
		local tile = backdrop(hero, Theme.readable(rarity.color), nil, 0.12)
		tile.AnchorPoint = Vector2.new(0, 1)
		tile.Position = UDim2.new(x, 0, 0, 206)
		tile.Size = UDim2.new(width, 0, 0, height)
		tile.ZIndex = 3
		x += width + gap
		text(tile, style.displayName, 14, UDim2.fromOffset(4, 5), UDim2.new(1, -8, 0, 18))
		ShopArt.rope(artBox(tile, UDim2.fromOffset(2, 18), UDim2.new(1, -4, 1, -44)), style, 18 + index * 2)
		local chance, rounded = percentText(odds[item.id] or 0)
		anyRounded = anyRounded or rounded
		local label = text(tile, chance, 17 + index, UDim2.new(0, 4, 1, -31), UDim2.new(1, -8, 0, 27))
		if banner.pity.rarities[item.rarity] then
			label.TextColor3 = COLORS.ACCENT
		end
	end

	local guaranteed = GachaLogic.isPityDraw(banner, pity)
	local left = banner.pity.threshold - pity
	local holder = Window.row(hero, 24)
	holder.Position = UDim2.fromOffset(14, 218)
	holder.Size = UDim2.new(1, -28, 0, 24)
	holder.ZIndex = 5
	local bar = Theme.bar(holder, 24, if guaranteed then COLORS.ORANGE else COLORS.PURPLE)
	bar.label.TextScaled = true
	Theme.setBar(
		bar,
		if guaranteed then 1 else pity / banner.pity.threshold,
		if guaranteed
			then "★ Prochain tirage GARANTI Légendaire ou mieux ★"
			else `Légendaire ou mieux garanti dans {left} tirages au plus ({pity}/{banner.pity.threshold})`
	)

	local pulls = {
		{ count = 1, price = banner.costStars },
		{ count = 10, price = banner.tenCostStars },
	}
	for index, pull in pulls do
		local button = priceButton(hero, {
			text = `×{pull.count}  ·  {ICON} {Theme.number(pull.price)}`,
			enabled = state.stars >= pull.price,
			color = COLORS.LIME,
			onClick = function()
				actions.pull(banner.id, pull.count)
			end,
		}, UDim2.new((index - 1) / 2, if index == 1 then 14 else 7, 1, -60), UDim2.new(0.5, -21, 0, 48))
		local saved = math.floor((1 - pull.price / (pull.count * banner.costStars)) * 100 + 1e-6)
		if saved > 0 then
			local badge = Window.badge(button, `−{saved} %`, COLORS.RED)
			-- Sur le bord du bouton : ne cache jamais le prix, même sur un écran étroit
			badge.AnchorPoint = Vector2.new(1, 0.5)
			badge.Position = UDim2.new(1, 4, 0, 1)
			badge.AutomaticSize = Enum.AutomaticSize.None
			badge.Size = UDim2.fromOffset(58, 24)
			badge.TextSize = 16
			badge.ZIndex = 8
		end
	end
	return anyRounded
end

-- Cartes des styles : achat direct (sans hasard), équiper
local function renderStyleCards(container: Instance, state: PremiumState, actions: Actions, offer: ShopLogic.Offer)
	local grid = cardGrid(container)
	for order, styleId in PremiumConfig.STYLE_ORDER do
		local style = PremiumConfig.STYLES[styleId]
		local rarity = RarityConfig.get(style.rarity)
		local owned = state.styles[styleId] == true
		local onOffer = offer.styleId == styleId
		local price = if onOffer then offer.price else style.directPrice
		local card = backdrop(grid, Theme.readable(rarity.color), nil, 0.16)
		card.LayoutOrder = order
		ShopArt.rope(artBox(card, UDim2.fromOffset(10, 44), UDim2.new(1, -20, 0, 76)), style, 32)
		text(card, style.displayName, 23, UDim2.fromOffset(10, if onOffer then 22 else 10), UDim2.new(1, -20, 0, 28))
		chip(card, `{rarity.displayName}{if style.trail then " · ✨ traînée" else ""}`)
		if onOffer and not owned then
			tag(card, `−{PremiumConfig.OFFER_DISCOUNT} % cette semaine`, COLORS.RED)
		end
		local position, size = UDim2.new(0, 12, 1, -54), UDim2.new(1, -24, 0, 42)
		if owned then
			local equipped = state.equippedStyle == styleId
			priceButton(card, {
				text = if equipped then "✓ Retirer" else "Équiper",
				enabled = true,
				color = if equipped then COLORS.GREY else COLORS.BLUE,
				onClick = function()
					actions.equipStyle(if equipped then "" else styleId)
				end,
			}, position, size)
		else
			priceButton(card, {
				text = `{ICON} {Theme.number(price)}`,
				enabled = state.stars >= price,
				color = COLORS.LIME,
				onClick = function()
					actions.buyStyle(styleId, price)
				end,
			}, position, size)
		end
	end
end

-- Packs d'Étoiles (Developer Products, quantités fixes, sans hasard)
local function renderPacks(container: Instance, prices: { [number]: number }, actions: Actions)
	local bonuses = PremiumConfig.getPackBonuses(prices)
	local best = 0
	for _, bonus in bonuses do
		best = math.max(best, bonus)
	end
	local colors = { Color3.fromRGB(40, 150, 235), COLORS.PURPLE, Color3.fromRGB(245, 150, 20) }
	local grid = cardGrid(container)
	for index, product in PremiumConfig.PRODUCTS do
		local card = backdrop(grid, colors[math.min(index, #colors)], nil, 0.18)
		card.LayoutOrder = index
		ShopArt.stars(artBox(card, UDim2.fromOffset(10, 12), UDim2.new(1, -20, 0, 112)), index)
		chip(card, `+{Theme.number(product.stars)} {PremiumConfig.CURRENCY_NAME}`)
		local bonus = bonuses[product.key] or 0
		if bonus > 0 then
			tag(
				card,
				if bonus == best then `Meilleure offre · +{bonus} %` else `+{bonus} % d'Étoiles`,
				if bonus == best then COLORS.RED else COLORS.BLUE
			)
		end
		local price = prices[product.productId]
		priceButton(card, {
			text = if product.productId == 0
				then "Bientôt"
				elseif price then `{ROBUX} {Theme.number(price)}`
				else "…",
			enabled = product.productId ~= 0,
			color = COLORS.LIME,
			onClick = function()
				actions.buyProduct(product.productId)
			end,
		}, UDim2.new(0, 12, 1, -54), UDim2.new(1, -24, 0, 42))
	end
end

function ShopPanel.render(container: Instance, state: PremiumState, prices: { [number]: number }, actions: Actions)
	local offer = ShopLogic.weeklyOffer(serverNow())
	renderOffer(container, state, actions, offer)

	-- Bannière : seulement si la politique Roblox du joueur le permet
	if state.randomAllowed then
		local banner = PremiumConfig.BANNERS[PremiumConfig.DEFAULT_BANNER]
		local odds = GachaLogic.odds(banner, state.pity[banner.id] or 0)
		local anyRounded = renderBanner(container, state, actions, odds)
		Window.info(
			container,
			`Styles de corde tirés au hasard, chances exactes ci-dessus. Doublon : remboursé en {PremiumConfig.CURRENCY_NAME}.`
				.. if anyRounded
					then " Probabilités arrondies : le total affiché peut ne pas faire exactement 100 %."
					else " Total des probabilités : 100 %."
		)
	else
		Window.info(
			container,
			if state.policyKnown
				then "Les tirages aléatoires payants ne sont pas disponibles pour ton compte. Chaque style s'achète directement ci-dessous."
				else "Vérification de ton compte en cours : les tirages aléatoires payants sont indisponibles pour l'instant. Chaque style s'achète directement ci-dessous.",
			Color3.fromRGB(240, 200, 120)
		)
	end

	section(container, PremiumConfig.CURRENCY_NAME)
	renderPacks(container, prices, actions)
	section(container, "Styles de corde")
	renderStyleCards(container, state, actions, offer)
	Window.info(container, "Achat direct, sans hasard. Cosmétique uniquement : aucun effet sur les stats.")
end

-- Fenêtre de la Boutique cosmétique (comptoir de la rue marchande) : styles de corde en achat direct seulement
-- (aucun objet aléatoire ici, donc aucune probabilité à afficher), équiper / retirer.
function ShopPanel.renderCosmetics(container: Instance, state: PremiumState, actions: Actions, openShop: () -> ())
	local offer = ShopLogic.weeklyOffer(serverNow())
	renderOffer(container, state, actions, offer)
	section(container, "Styles de corde")
	renderStyleCards(container, state, actions, offer)
	Window.info(container, "Achat direct, sans hasard. Cosmétique uniquement : aucun effet sur les stats.")
	Window.button(container, {
		text = `{ICON} Obtenir des {PremiumConfig.CURRENCY_NAME}`,
		enabled = true,
		color = COLORS.LIME,
		onClick = openShop,
	})
end

function ShopPanel.renderResults(container: Instance, results: { Result }, onBack: () -> ())
	section(container, "Résultats")
	local grid = cardGrid(container)
	local layout = grid:FindFirstChildOfClass("UIGridLayout") :: UIGridLayout
	layout.CellSize = UDim2.fromOffset(CARD_SIZE.X, 160)
	for order, result in results do
		local style = PremiumConfig.STYLES[result.id]
		if style then
			local rarity = RarityConfig.get(style.rarity)
			local card = backdrop(grid, Theme.readable(rarity.color), nil, if result.isNew then 0.24 else 0.1)
			card.LayoutOrder = order
			ShopArt.rope(artBox(card, UDim2.fromOffset(10, 44), UDim2.new(1, -20, 0, 74)), style, 32)
			text(card, style.displayName, 22, UDim2.fromOffset(10, 20), UDim2.new(1, -20, 0, 26))
			if result.isNew then
				tag(card, "★ NOUVEAU !", COLORS.ORANGE)
			end
			text(
				card,
				if result.isNew then rarity.displayName else `Doublon : +{result.refund} {ICON}`,
				18,
				UDim2.new(0, 10, 1, -36),
				UDim2.new(1, -20, 0, 24)
			)
		end
	end
	Window.button(container, { text = "Retour", enabled = true, onClick = onBack })
end

return ShopPanel
