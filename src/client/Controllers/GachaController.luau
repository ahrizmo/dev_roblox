--!strict
-- GachaController : menu « Invocation » (œufs des captures ou Étoiles), demandes de tirage, révélation des résultats.
-- Le client ne décide rien : il affiche l'état envoyé par le serveur et les probabilités de GachaLogic.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ChestOpening = require(script.Parent.Parent.Effects.ChestOpening)
local GachaPanel = require(script.Parent.Parent.UI.GachaPanel)
local MenuController = require(script.Parent.MenuController)
local MountController = require(script.Parent.MountController)
local PetController = require(script.Parent.PetController)
local ProgressFeed = require(script.Parent.Parent.ProgressFeed)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ShopController = require(script.Parent.ShopController)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)
local SummonCatalog = require(ReplicatedStorage.Shared.Modules.SummonCatalog)
local Window = require(script.Parent.Parent.UI.Window)

local MENU_ID = "gacha"
local OPTIONS: Window.Options = { icon = ":egg:", ribbon = Color3.fromRGB(236, 146, 20), size = Vector2.new(860, 640) }

local GachaController = {}

local state: GachaPanel.GachaState = {
	pity = {},
	eggGauge = 0,
	freeEggs = 0,
}
-- Étoiles et droit aux tirages payants (section « Premium », décidée par le serveur) ; refusé tant que rien n'est reçu
local wallet: GachaPanel.StarWallet = { stars = 0, allowed = false, known = false }
local waiting = false

local function render(container: Instance)
	-- Familiers et montures : identifiants uniques entre les deux listes
	local owned = table.clone(PetController.getOwned())
	for id, value in MountController.getState().owned do
		owned[id] = value
	end
	GachaPanel.render(container, state, owned, wallet, {
		refresh = function()
			SoundPlayer.play("UiClick")
			MenuController.refresh(MENU_ID)
		end,
		pull = function(bannerId, count, payment)
			if waiting then
				return
			end
			waiting = true
			GachaPanel.shakeEgg()
			SoundPlayer.play("GachaRoll")
			Remotes.getEvent("RequestGachaPull"):FireServer(bannerId, count, payment)
			task.delay(3, function()
				waiting = false -- le serveur peut refuser sans réponse de résultat (solde, délai)
			end)
		end,
		openShop = function()
			SoundPlayer.play("UiClick")
			ShopController.openStars()
		end,
	})
end

local function onResult(results: unknown)
	if typeof(results) ~= "table" then
		return
	end
	waiting = false
	local list = results :: { GachaPanel.Result }
	local cards: { ChestOpening.Card } = {}
	for _, result in list do
		local base = SummonCatalog.get(result.id)
		if base then
			table.insert(cards, {
				rarity = base.rarity,
				draw = function(card: Frame)
					GachaPanel.drawResult(card, result)
				end,
			})
		end
	end
	if Window.isOpen(MENU_ID) then
		local started = ChestOpening.play({
			kind = "Egg",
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
	-- Fenêtre fermée entre-temps (ou capture en cours) : simples notifications, le butin est déjà accordé
	for _, result in list do
		local base = SummonCatalog.get(result.id)
		if result.isNew and base then
			Window.toast(`:star: New: {base.displayName}!`, RarityConfig.get(base.rarity).color, 4)
		end
	end
end

function GachaController.init() end

function GachaController.start()
	ChestOpening.preload()
	MenuController.addEntry({
		id = MENU_ID,
		label = ":sparkle: Summon",
		title = "Summon",
		options = function()
			return OPTIONS
		end,
		order = 3,
		render = render,
	})
	Remotes.getEvent("GachaResult").OnClientEvent:Connect(onResult)
	ProgressFeed.connect(function(section: unknown, payload: unknown)
		if typeof(payload) ~= "table" then
			return
		end
		if section == "Gacha" then
			local data = payload :: any
			state = {
				pity = if typeof(data.pity) == "table" then data.pity else {},
				eggGauge = if typeof(data.eggGauge) == "number" then data.eggGauge else 0,
				freeEggs = if typeof(data.freeEggs) == "number" then data.freeEggs else 0,
			}
		elseif section == "Premium" then
			local data = payload :: any
			wallet = {
				stars = if typeof(data.stars) == "number" then data.stars else 0,
				allowed = data.randomAllowed == true,
				known = data.policyKnown == true,
			}
		elseif section ~= "Inventory" and section ~= "Pets" and section ~= "Mounts" then
			return
		end
		-- Après les autres écouteurs du même message (PetController, MenuController), qui mettent l'état à jour
		task.defer(function()
			MenuController.refresh(MENU_ID)
		end)
	end)
end

return GachaController
