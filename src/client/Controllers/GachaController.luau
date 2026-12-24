--!strict
-- GachaController : menu « Invocation » (gacha gratuit), demandes de tirage / d'échange, révélation des résultats.
-- Le client ne décide rien : il affiche l'état envoyé par le serveur et les probabilités de GachaLogic.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local GachaPanel = require(script.Parent.Parent.UI.GachaPanel)
local MenuController = require(script.Parent.MenuController)
local MountController = require(script.Parent.MountController)
local PetController = require(script.Parent.PetController)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)
local SummonCatalog = require(ReplicatedStorage.Shared.Modules.SummonCatalog)
local Window = require(script.Parent.Parent.UI.Window)

local MENU_ID = "gacha"
local OPTIONS: Window.Options = { icon = "🥚", ribbon = Color3.fromRGB(236, 146, 20), size = Vector2.new(820, 610) }
local REVEAL_DELAY = 0.8

local GachaController = {}

local player = Players.LocalPlayer
local state: GachaPanel.GachaState = { pity = {}, freeSpinAt = 0, clockOffset = 0 }
local showingResults = false
local waiting = false

local function coins(): number
	local value = player:GetAttribute(Constants.ATTRIBUTES.COINS)
	return if typeof(value) == "number" then value else 0
end

local function render(container: Instance)
	showingResults = false
	local inventory = MenuController.getInventory()
	-- Familiers et montures : identifiants uniques entre les deux listes
	local owned = table.clone(PetController.getOwned())
	for id, value in MountController.getState().owned do
		owned[id] = value
	end
	GachaPanel.render(container, state, owned, inventory.fragments, coins(), {
		refresh = function()
			SoundPlayer.play("UiClick")
			MenuController.refresh(MENU_ID)
		end,
		pull = function(bannerId, count, free)
			if waiting then
				return
			end
			waiting = true
			SoundPlayer.play("GachaRoll")
			Remotes.getEvent("RequestGachaPull"):FireServer(bannerId, count, free)
			task.delay(3, function()
				waiting = false -- le serveur peut refuser sans réponse de résultat (solde, délai)
			end)
		end,
		exchange = function(id)
			Remotes.getEvent("RequestSummonExchange"):FireServer(id)
		end,
	})
end

local function onResult(results: unknown)
	if typeof(results) ~= "table" then
		return
	end
	waiting = false
	local list = results :: { GachaPanel.Result }
	task.delay(REVEAL_DELAY, function()
		SoundPlayer.play("GachaReveal")
		local best: string? = nil
		local bestOrder = 0
		for _, result in list do
			local base = SummonCatalog.get(result.id)
			local order = if base then RarityConfig.get(base.rarity).order else 0
			if base and order > bestOrder then
				best, bestOrder = base.rarity, order
			end
		end
		if best and bestOrder >= RarityConfig.get("Legendary").order then
			Window.toast(`✨ {RarityConfig.get(best).displayName} obtenu !`, RarityConfig.get(best).color, 5)
		end
		if not Window.isOpen(MENU_ID) then
			-- Fenêtre fermée entre-temps : simple notification
			for _, result in list do
				local base = SummonCatalog.get(result.id)
				if result.isNew and base then
					Window.toast(`★ Nouveau : {base.displayName} !`, RarityConfig.get(base.rarity).color, 4)
				end
			end
		end
		if Window.isOpen(MENU_ID) then
			Window.clear()
			local container = Window.open(MENU_ID, "Invocation", nil, OPTIONS)
			if container then
				showingResults = true
				GachaPanel.renderResults(container, list, function()
					MenuController.open(MENU_ID)
				end)
			end
		end
	end)
end

function GachaController.init() end

function GachaController.start()
	MenuController.addEntry({
		id = MENU_ID,
		label = "✨ Invocation",
		title = "Invocation",
		options = function()
			return OPTIONS
		end,
		order = 3,
		render = render,
	})
	Remotes.getEvent("GachaResult").OnClientEvent:Connect(onResult)
	Remotes.getEvent("ProgressUpdated").OnClientEvent:Connect(function(section: unknown, payload: unknown)
		if typeof(payload) ~= "table" then
			return
		end
		if section == "Gacha" then
			local data = payload :: any
			state = {
				pity = if typeof(data.pity) == "table" then data.pity else {},
				freeSpinAt = if typeof(data.freeSpinAt) == "number" then data.freeSpinAt else 0,
				clockOffset = if typeof(data.serverTime) == "number" then data.serverTime - os.time() else 0,
			}
		elseif section ~= "Inventory" and section ~= "Pets" and section ~= "Mounts" then
			return
		end
		-- Après les autres écouteurs du même message (PetController, MenuController), qui mettent l'état à jour
		task.defer(function()
			if not showingResults then
				MenuController.refresh(MENU_ID)
			end
		end)
	end)
	player:GetAttributeChangedSignal(Constants.ATTRIBUTES.COINS):Connect(function()
		if not showingResults then
			MenuController.refresh(MENU_ID)
		end
	end)
end

return GachaController
