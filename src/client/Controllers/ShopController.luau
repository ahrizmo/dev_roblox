--!strict
-- ShopController : menu « Boutique » (Premium). Le client ne fait qu'afficher et demander :
-- - achat d'Étoiles : invite d'achat Roblox (l'attribution passe UNIQUEMENT par ProcessReceipt côté serveur) ;
-- - tirages, achat direct, équipement : remotes vérifiés par PremiumGachaService.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MenuController = require(script.Parent.MenuController)
local PremiumConfig = require(ReplicatedStorage.Shared.Config.PremiumConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ShopPanel = require(script.Parent.Parent.UI.ShopPanel)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)
local Window = require(script.Parent.Parent.UI.Window)

local MENU_ID = "shop"
local OPTIONS: Window.Options = { icon = "⭐", ribbon = Color3.fromRGB(62, 160, 40) }
local COSMETICS_MENU_ID = "cosmetics"

local ShopController = {}

local player = Players.LocalPlayer
local state: ShopPanel.PremiumState = {
	stars = 0,
	styles = {},
	equippedStyle = "",
	pity = {},
	randomAllowed = false, -- bloqué tant que le serveur n'a pas confirmé la politique du joueur
	policyKnown = false,
}
local prices: { [number]: number } = {}
local showingResults = false

local function makeActions(): ShopPanel.Actions
	return {
		buyProduct = function(productId)
			if productId ~= 0 then
				MarketplaceService:PromptProductPurchase(player, productId)
			end
		end,
		pull = function(bannerId, count)
			SoundPlayer.play("GachaRoll")
			Remotes.getEvent("RequestPremiumPull"):FireServer(bannerId, count)
		end,
		buyStyle = function(styleId)
			Remotes.getEvent("RequestStyleBuy"):FireServer(styleId)
		end,
		equipStyle = function(styleId)
			Remotes.getEvent("RequestEquipStyle"):FireServer(styleId)
		end,
	}
end

local function render(container: Instance)
	showingResults = false
	ShopPanel.render(container, state, prices, makeActions())
end

-- Fenêtre de la Boutique cosmétique (comptoir de la map) : styles en achat direct seulement
local function renderCosmetics(container: Instance)
	ShopPanel.renderCosmetics(container, state, makeActions(), function()
		MenuController.open(MENU_ID)
	end)
end

-- Prix en Robux affichés depuis Roblox (le prix se règle dans le Creator Dashboard, pas dans le code).
local function loadPrices()
	for _, product in PremiumConfig.PRODUCTS do
		if product.productId ~= 0 then
			task.spawn(function()
				local ok, info = pcall(function()
					return MarketplaceService:GetProductInfoAsync(product.productId, Enum.InfoType.Product)
				end)
				if ok and typeof(info) == "table" and typeof(info.PriceInRobux) == "number" then
					prices[product.productId] = info.PriceInRobux
					if not showingResults then
						MenuController.refresh(MENU_ID)
					end
				end
			end)
		end
	end
end

local function onResult(results: unknown)
	if typeof(results) ~= "table" then
		return
	end
	local list = results :: { ShopPanel.Result }
	task.delay(0.6, function()
		SoundPlayer.play("GachaReveal")
		if Window.isOpen(MENU_ID) then
			local container = Window.open(MENU_ID, "Boutique", nil, OPTIONS)
			if container then
				showingResults = true
				ShopPanel.renderResults(container, list, function()
					MenuController.open(MENU_ID)
				end)
			end
		end
	end)
end

function ShopController.init() end

function ShopController.start()
	MenuController.addEntry({
		id = MENU_ID,
		label = `{PremiumConfig.CURRENCY_ICON} Boutique`,
		title = "Boutique",
		options = function()
			return OPTIONS
		end,
		order = 4,
		render = render,
	})
	MenuController.addEntry({
		id = COSMETICS_MENU_ID,
		label = "Cosmétiques",
		title = "Boutique cosmétique",
		options = function()
			return { icon = "🎨", ribbon = Color3.fromRGB(134, 62, 226) }
		end,
		order = 52,
		hidden = true,
		render = renderCosmetics,
	})
	Remotes.getEvent("PremiumResult").OnClientEvent:Connect(onResult)
	Remotes.getEvent("ProgressUpdated").OnClientEvent:Connect(function(section: unknown, payload: unknown)
		if section ~= "Premium" or typeof(payload) ~= "table" then
			return
		end
		local data = payload :: any
		state = {
			stars = if typeof(data.stars) == "number" then data.stars else 0,
			styles = if typeof(data.styles) == "table" then data.styles else {},
			equippedStyle = if typeof(data.equippedStyle) == "string" then data.equippedStyle else "",
			pity = if typeof(data.pity) == "table" then data.pity else {},
			randomAllowed = data.randomAllowed == true,
			policyKnown = data.policyKnown == true,
		}
		if not showingResults then
			MenuController.refresh(MENU_ID)
		end
		MenuController.refresh(COSMETICS_MENU_ID)
	end)
	loadPrices()
end

return ShopController
