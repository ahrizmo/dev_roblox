--!strict
-- ShopController : menu « Boutique » (Premium). Le client ne fait qu'afficher et demander :
-- - achat d'Étoiles : invite d'achat Roblox (l'attribution passe UNIQUEMENT par ProcessReceipt côté serveur) ;
-- - tirages, achat direct, équipement : remotes vérifiés par PremiumGachaService.

local ContentProvider = game:GetService("ContentProvider")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BattleController = require(script.Parent.BattleController)
local ChestOpening = require(script.Parent.Parent.Effects.ChestOpening)
local Constants = require(ReplicatedStorage.Shared.Constants)
local MenuController = require(script.Parent.MenuController)
local PassConfig = require(ReplicatedStorage.Shared.Config.PassConfig)
local PremiumConfig = require(ReplicatedStorage.Shared.Config.PremiumConfig)
local ProgressFeed = require(script.Parent.Parent.ProgressFeed)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ShopLogic = require(ReplicatedStorage.Shared.Modules.ShopLogic)
local ShopPanel = require(script.Parent.Parent.UI.ShopPanel)
local SideMenu = require(script.Parent.Parent.UI.SideMenu)
local SkinConfig = require(ReplicatedStorage.Shared.Config.SkinConfig)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)
local Theme = require(script.Parent.Parent.UI.Theme)
local TouchLayout = require(script.Parent.Parent.UI.TouchLayout)
local Window = require(script.Parent.Parent.UI.Window)

local MENU_ID = "shop"
local WINDOW_SIZE = Vector2.new(860, 630)
local COSMETICS_MENU_ID = "cosmetics"
local TAG_REFRESH = 30 -- secondes : une offre peut commencer ou finir pendant la partie
local GRAPPLES_MENU_ID = "grapples" -- fenêtre de MenuController, onglets « Skins » et « Cordes »

local ShopController = {}

local player = Players.LocalPlayer
local state: ShopPanel.PremiumState = {
	stars = 0,
	styles = {},
	equippedStyle = "",
	skins = {},
	equippedSkin = "",
	paidMonsters = {},
	passes = {},
	endlessBest = 0,
	randomAllowed = false, -- bloqué tant que le serveur n'a pas confirmé la politique du joueur
	policyKnown = false,
}

local stateKnown = false -- aucun état reçu : on ne sait pas encore ce que le joueur possède

-- Barre de titre violette avec le solde d'Étoiles
local function windowOptions(): Window.Options
	return {
		bar = Color3.fromRGB(112, 40, 226),
		chip = `{PremiumConfig.CURRENCY_ICON} {Theme.number(state.stars)}`,
		size = WINDOW_SIZE,
	}
end

local prices: { [number]: number } = {}
local passPrices: { [number]: number } = {}

-- Game Passes actifs : attributs écrits par le serveur (PassService)
local function readPasses(): { [string]: boolean }
	local passes = {}
	for _, pass in PassConfig.PASSES do
		passes[pass.key] = player:GetAttribute(pass.attribute) == true
	end
	return passes
end

-- Section demandée par openStars, le temps de l'ouverture
local requestedSection: ShopPanel.Section? = nil

local function shopOptions(): Window.Options
	local options = windowOptions()
	local side = ShopPanel.sideWidth()
	options.side = side
	options.size = WINDOW_SIZE + Vector2.new(side, 0)
	return options
end

-- Ouvre la Boutique sur les packs d'Étoiles (liens « Get Stars » des autres fenêtres)
function ShopController.openStars()
	requestedSection = "Stars"
	MenuController.open(MENU_ID)
	requestedSection = nil
end

local function makeActions(menuId: string): ShopPanel.Actions
	return {
		buyProduct = function(productId)
			if productId ~= 0 then
				MarketplaceService:PromptProductPurchase(player, productId)
			end
		end,
		buyPass = function(passId)
			if passId ~= 0 then
				MarketplaceService:PromptGamePassPurchase(player, passId)
			end
		end,
		pull = function(bannerId, price)
			SoundPlayer.play("GachaRoll")
			Remotes.getEvent("RequestPremiumPull"):FireServer(bannerId, price)
		end,
		buyStyle = function(styleId, price)
			Remotes.getEvent("RequestStyleBuy"):FireServer(styleId, price)
		end,
		equipStyle = function(styleId)
			Remotes.getEvent("RequestEquipStyle"):FireServer(styleId)
		end,
		buySkin = function(skinId, price)
			Remotes.getEvent("RequestSkinBuy"):FireServer(skinId, price)
		end,
		equipSkin = function(skinId)
			Remotes.getEvent("RequestEquipSkin"):FireServer(skinId)
		end,
		buyMonster = function(monsterId, price)
			Remotes.getEvent("RequestMonsterBuy"):FireServer(monsterId, price)
		end,
		refresh = function()
			MenuController.refresh(menuId)
		end,
	}
end

local function render(container: Instance)
	local actions = makeActions(MENU_ID)
	ShopPanel.render(
		container :: ScrollingFrame,
		state,
		prices,
		passPrices,
		actions,
		BattleController.getState(),
		requestedSection,
		function()
			SoundPlayer.play("UiClick")
		end
	)
end

-- Fenêtre de la Boutique cosmétique (comptoir de la map) : styles en achat direct seulement
local function renderCosmetics(container: Instance)
	ShopPanel.renderCosmetics(container, state, makeActions(COSMETICS_MENU_ID), ShopController.openStars)
end

-- Onglet « Skins » de la fenêtre Grappins
local function renderSkins(container: Instance)
	ShopPanel.renderSkins(container, state, makeActions(GRAPPLES_MENU_ID), ShopController.openStars)
end

-- Onglet « Cordes » de la fenêtre Grappins
local function renderRopes(container: Instance)
	ShopPanel.renderRopes(
		container,
		state,
		makeActions(GRAPPLES_MENU_ID),
		MenuController.getCollection,
		ShopController.openStars
	)
end

-- Prix en Robux affichés depuis Roblox (le prix se règle dans le Creator Dashboard, pas dans le code).
local function loadPrice(id: number, infoType: Enum.InfoType, target: { [number]: number })
	if id == 0 then
		return
	end
	task.spawn(function()
		local ok, info = pcall(function()
			return MarketplaceService:GetProductInfoAsync(id, infoType)
		end)
		if ok and typeof(info) == "table" and typeof(info.PriceInRobux) == "number" then
			target[id] = info.PriceInRobux
			MenuController.refresh(MENU_ID)
		end
	end)
end

local function loadPrices()
	for _, product in PremiumConfig.PRODUCTS do
		loadPrice(product.productId, Enum.InfoType.Product, prices)
	end
	for _, pass in PassConfig.PASSES do
		loadPrice(pass.passId, Enum.InfoType.GamePass, passPrices)
	end
end

-- Textures des skins chargées à l'avance, en arrière-plan : sinon les cartes de la Boutique s'ouvrent en gris.
local function preloadSkins()
	local folder = ReplicatedStorage:WaitForChild(Constants.GRAPPLE_PREVIEWS, 120)
	if folder == nil then
		return
	end
	for _, id in SkinConfig.ORDER do
		local model = folder:WaitForChild(SkinConfig.PREVIEW_PREFIX .. id, 60)
		if model then
			ContentProvider:PreloadAsync(model:GetChildren())
		end
	end
end

local function onResult(results: unknown)
	if typeof(results) ~= "table" then
		return
	end
	local list = results :: { ShopPanel.Result }
	local cards: { ChestOpening.Card } = {}
	for _, result in list do
		local style = PremiumConfig.STYLES[result.id]
		if style then
			table.insert(cards, {
				rarity = style.rarity,
				draw = function(card: Frame)
					ShopPanel.drawResult(card, result)
				end,
			})
		end
	end
	if Window.isOpen(MENU_ID) then
		local started = ChestOpening.play({
			kind = "Chest",
			cards = cards,
			onDone = function()
				MenuController.open(MENU_ID)
			end,
		})
		if started then
			Window.close()
			return
		end
	end
	for _, result in list do
		local style = PremiumConfig.STYLES[result.id]
		if style then
			Window.toast(`:star: New: {style.displayName}!`, RarityConfig.get(style.rarity).color, 4)
		end
	end
end

-- Étiquette « −20% » du bouton : la vraie offre en cours, masquée si le joueur possède déjà l'article
local function refreshTag()
	local discount = ShopLogic.bestDiscount(state.paidMonsters, Workspace:GetServerTimeNow())
	SideMenu.setTag(MENU_ID, if discount > 0 then `−{discount}%` else nil)
end

function ShopController.init() end

function ShopController.start()
	MenuController.addEntry({
		id = MENU_ID,
		label = `{PremiumConfig.CURRENCY_ICON} Shop`,
		title = "Shop",
		options = shopOptions,
		order = 4,
		featured = true,
		render = render,
	})
	MenuController.addEntry({
		id = COSMETICS_MENU_ID,
		label = "Cosmetics",
		title = "Cosmetic Shop",
		options = windowOptions,
		order = 52,
		hidden = true,
		render = renderCosmetics,
	})
	MenuController.setCosmeticTabs(renderSkins, renderRopes)
	Remotes.getEvent("PremiumResult").OnClientEvent:Connect(onResult)
	ProgressFeed.connect(function(section: unknown, payload: unknown)
		if section ~= "Premium" or typeof(payload) ~= "table" then
			return
		end
		local data = payload :: any
		state = {
			stars = if typeof(data.stars) == "number" then data.stars else 0,
			styles = if typeof(data.styles) == "table" then data.styles else {},
			equippedStyle = if typeof(data.equippedStyle) == "string" then data.equippedStyle else "",
			skins = if typeof(data.skins) == "table" then data.skins else {},
			equippedSkin = if typeof(data.equippedSkin) == "string" then data.equippedSkin else "",
			paidMonsters = if typeof(data.paidMonsters) == "table" then data.paidMonsters else {},
			passes = readPasses(),
			endlessBest = if typeof(data.endlessBest) == "number" then data.endlessBest else 0,
			randomAllowed = data.randomAllowed == true,
			policyKnown = data.policyKnown == true,
		}
		stateKnown = true
		refreshTag()
		MenuController.refresh(MENU_ID)
		MenuController.refresh(COSMETICS_MENU_ID)
		MenuController.refresh(GRAPPLES_MENU_ID)
	end)
	for _, pass in PassConfig.PASSES do
		player:GetAttributeChangedSignal(pass.attribute):Connect(function()
			state.passes = readPasses()
			MenuController.refresh(MENU_ID)
		end)
	end
	state.passes = readPasses()
	-- Écran tourné : la colonne d'icônes change de forme
	TouchLayout.onChanged(function()
		MenuController.refresh(MENU_ID)
	end)
	loadPrices()
	task.spawn(function()
		while true do
			task.wait(TAG_REFRESH)
			if stateKnown then
				refreshTag()
			end
		end
	end)
	task.spawn(preloadSkins)
end

return ShopController
