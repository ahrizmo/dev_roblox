--!strict
-- ShopPanel : contenu de la fenêtre « Boutique » (Premium, cosmétique uniquement).
-- Affiche AVANT tout achat : packs d'Étoiles (quantités fixes), et pour la bannière Premium la probabilité exacte
-- de chaque style (GachaLogic.odds, la même fonction que le serveur), le pity et le compteur.
-- Joueur restreint (politique Roblox) : la bannière est masquée, seul l'achat direct est proposé.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GachaLogic = require(ReplicatedStorage.Shared.Modules.GachaLogic)
local PremiumConfig = require(ReplicatedStorage.Shared.Config.PremiumConfig)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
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
	buyStyle: (styleId: string) -> (),
	equipStyle: (styleId: string) -> (),
}

export type Result = { id: string, isNew: boolean, refund: number }

local ShopPanel = {}

local ICON = PremiumConfig.CURRENCY_ICON

local function percentText(p: number): (string, boolean)
	local exact = p * 100
	local rounded = math.floor(exact * 100 + 0.5) / 100
	local text = string.format("%.2f", rounded):gsub("0+$", ""):gsub("%.$", "")
	return text .. " %", math.abs(rounded - exact) > 1e-9
end

local function swatch(parent: Instance, rgb: { number })
	local box = Instance.new("Frame")
	box.Size = UDim2.new(1, 0, 0, 8)
	box.BackgroundColor3 = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	box.BorderSizePixel = 0
	box.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = box
end

-- Cartes des styles : probabilité exacte si `odds` est donné (bannière disponible), achat direct, équiper.
-- Renvoie vrai si une probabilité affichée est arrondie.
local function renderStyleCards(
	container: Instance,
	state: PremiumState,
	actions: Actions,
	odds: { [string]: number }?
): boolean
	local anyRounded = false
	local grid = Window.grid(container, 175)
	for order, styleId in PremiumConfig.STYLE_ORDER do
		local style = PremiumConfig.STYLES[styleId]
		local rarity = RarityConfig.get(style.rarity)
		local owned = state.styles[styleId] == true
		local card = Window.card(grid, rarity.color, 175)
		card.LayoutOrder = order
		Window.label(card, `{style.displayName}{if owned then " ✓" else ""}`, 16, Window.COLOR_TEXT, true)
		swatch(card, style.rope)
		local oddsText = ""
		if odds then
			local text, rounded = percentText(odds[styleId] or 0)
			anyRounded = anyRounded or rounded
			oddsText = ` · <b>{text}</b>`
		end
		Window.label(
			card,
			`{rarity.displayName}{oddsText}{if style.trail then " · ✨ traînée" else ""}`,
			14,
			rarity.color
		)
		if owned then
			local equipped = state.equippedStyle == styleId
			Window.button(card, {
				text = if equipped then "Retirer" else "Équiper",
				enabled = true,
				color = Color3.fromRGB(70, 170, 110),
				onClick = function()
					actions.equipStyle(if equipped then "" else styleId)
				end,
			})
		else
			Window.button(card, {
				text = `Acheter · {style.directPrice} {ICON}`,
				enabled = state.stars >= style.directPrice,
				color = Color3.fromRGB(230, 160, 50),
				onClick = function()
					actions.buyStyle(styleId)
				end,
			})
		end
	end
	return anyRounded
end

function ShopPanel.render(container: Instance, state: PremiumState, prices: { [number]: number }, actions: Actions)
	Window.label(
		container,
		`Solde : <b>{state.stars} {ICON}</b> · Styles de corde : <b>cosmétiques uniquement</b> (aucun effet sur les stats).`,
		16
	)

	-- Packs d'Étoiles (Developer Products, quantités fixes)
	Window.label(container, `<b>{PremiumConfig.CURRENCY_NAME}</b> (achat en Robux, quantité fixe, sans hasard)`, 16)
	local packs = Window.grid(container, 46)
	for _, product in PremiumConfig.PRODUCTS do
		local price = prices[product.productId]
		Window.button(packs, {
			text = if product.productId == 0
				then `{product.stars} {ICON} · bientôt`
				else `{product.stars} {ICON} · {if price then `R$ {price}` else "…"}`,
			enabled = product.productId ~= 0,
			color = Color3.fromRGB(0, 160, 90),
			onClick = function()
				actions.buyProduct(product.productId)
			end,
		})
	end

	-- Bannière Premium (objet aléatoire payant) : seulement si la politique Roblox du joueur le permet
	local banner = PremiumConfig.BANNERS[PremiumConfig.DEFAULT_BANNER]
	local pity = state.pity[banner.id] or 0
	local odds = GachaLogic.odds(banner, pity)
	if state.randomAllowed then
		local guaranteed = GachaLogic.isPityDraw(banner, pity)
		Window.label(
			container,
			`<b>{banner.displayName}</b> · objet aléatoire payé en {PremiumConfig.CURRENCY_NAME}`,
			16
		)
		Window.label(
			container,
			if guaranteed
				then "★ Prochain tirage GARANTI Légendaire ou mieux (probabilités ci-dessous) ★"
				else `Garantie : Légendaire ou mieux au plus tard au {banner.pity.threshold}e tirage. Compteur : {pity}/{banner.pity.threshold}`,
			14,
			if guaranteed then Color3.fromRGB(255, 215, 90) else Window.COLOR_MUTED
		)
		local row = Window.grid(container, 46)
		Window.button(row, {
			text = `×1 · {banner.costStars} {ICON}`,
			enabled = state.stars >= banner.costStars,
			color = Color3.fromRGB(150, 100, 230),
			onClick = function()
				actions.pull(banner.id, 1)
			end,
		})
		Window.button(row, {
			text = `×10 · {banner.tenCostStars} {ICON}`,
			enabled = state.stars >= banner.tenCostStars,
			color = Color3.fromRGB(150, 100, 230),
			onClick = function()
				actions.pull(banner.id, 10)
			end,
		})
	else
		Window.label(
			container,
			if state.policyKnown
				then "Les tirages aléatoires payants ne sont pas disponibles pour ton compte. Chaque style s'achète directement ci-dessous."
				else "Vérification de ton compte en cours : les tirages aléatoires payants sont indisponibles pour l'instant. Chaque style s'achète directement ci-dessous.",
			14,
			Color3.fromRGB(240, 200, 120)
		)
	end

	-- Styles : probabilité exacte (si bannière disponible), achat direct, équiper
	local anyRounded = renderStyleCards(container, state, actions, if state.randomAllowed then odds else nil)
	if state.randomAllowed then
		Window.label(
			container,
			`Doublon : remboursé en {PremiumConfig.CURRENCY_NAME}.`
				.. if anyRounded
					then " Probabilités arrondies : le total affiché peut ne pas faire exactement 100 %."
					else " Total des probabilités : 100 %.",
			13,
			Window.COLOR_MUTED
		)
	end
end

-- Fenêtre de la Boutique cosmétique (comptoir de la rue marchande) : styles de corde en achat direct seulement
-- (aucun objet aléatoire ici, donc aucune probabilité à afficher), équiper / retirer.
function ShopPanel.renderCosmetics(container: Instance, state: PremiumState, actions: Actions, openShop: () -> ())
	Window.label(
		container,
		`Solde : <b>{state.stars} {ICON}</b> · Styles de corde <b>cosmétiques uniquement</b> (aucun effet sur les stats), achetés directement, sans hasard.`,
		15,
		Window.COLOR_MUTED
	)
	Window.button(container, {
		text = `{ICON} Obtenir des {PremiumConfig.CURRENCY_NAME}`,
		enabled = true,
		color = Color3.fromRGB(0, 160, 90),
		onClick = openShop,
	})
	renderStyleCards(container, state, actions, nil)
end

function ShopPanel.renderResults(container: Instance, results: { Result }, onBack: () -> ())
	Window.label(container, "Résultats", 20, Window.COLOR_TEXT, true)
	local grid = Window.grid(container, 110)
	for order, result in results do
		local style = PremiumConfig.STYLES[result.id]
		if style then
			local rarity = RarityConfig.get(style.rarity)
			local card = Window.card(grid, rarity.color, 110)
			card.LayoutOrder = order
			Window.label(card, style.displayName, 16, Window.COLOR_TEXT, true)
			swatch(card, style.rope)
			Window.label(
				card,
				if result.isNew then "★ NOUVEAU !" else `Doublon : +{result.refund} {ICON}`,
				14,
				if result.isNew then Color3.fromRGB(255, 215, 90) else Window.COLOR_MUTED
			)
		end
	end
	local row = Window.grid(container, 46)
	Window.button(row, { text = "Retour", enabled = true, onClick = onBack })
end

return ShopPanel
