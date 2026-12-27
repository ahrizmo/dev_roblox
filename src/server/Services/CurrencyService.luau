--!strict
-- CurrencyService : solde de pièces des joueurs. Appelé UNIQUEMENT par d'autres services serveur
-- (aucun remote ne permet au client de demander des pièces). Le solde est répliqué en attribut « Coins »
-- et dans le classement (leaderstats).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local DataService = require(script.Parent.DataService)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local CurrencyService = {}

local currencyEvent: RemoteEvent

local function publish(player: Player, coins: number)
	player:SetAttribute(Constants.ATTRIBUTES.COINS, coins)
	local leaderstats = player:FindFirstChild("leaderstats")
	local stat = leaderstats and leaderstats:FindFirstChild(EconomyConfig.CURRENCY_NAME)
	if stat and stat:IsA("IntValue") then
		stat.Value = coins
	end
end

local function isValidAmount(amount: number): boolean
	return amount == amount and amount > 0 and amount <= EconomyConfig.MAX_SINGLE_GAIN and amount % 1 == 0
end

function CurrencyService.getCoins(player: Player): number
	local data = DataService.get(player)
	return if data then data.coins else 0
end

-- Ajoute des pièces. reason : texte court affiché au joueur (« Capture : Mousselin »). Renvoie vrai si appliqué.
-- quiet : pas de texte volant (le gain est affiché ailleurs, comme la carte d'une capture).
-- silent : texte volant sans bruit de pièces (versements répétés du mode Infini).
function CurrencyService.add(player: Player, amount: number, reason: string, quiet: boolean?, silent: boolean?): boolean
	local data = DataService.get(player)
	if data == nil or not isValidAmount(amount) then
		return false
	end
	data.coins += amount
	DataService.markDirty(player)
	publish(player, data.coins)
	currencyEvent:FireClient(player, "Gained", amount, reason, data.coins, quiet == true, silent == true)
	return true
end

-- Retire des pièces si le solde suffit. Renvoie vrai si la dépense a eu lieu.
function CurrencyService.spend(player: Player, amount: number, reason: string): boolean
	local data = DataService.get(player)
	if data == nil or not isValidAmount(amount) or data.coins < amount then
		return false
	end
	data.coins -= amount
	DataService.markDirty(player)
	publish(player, data.coins)
	currencyEvent:FireClient(player, "Spent", amount, reason, data.coins)
	return true
end

function CurrencyService.init()
	currencyEvent = Remotes.getEvent("CurrencyEvent")
end

function CurrencyService.start()
	DataService.onLoaded(function(player, data)
		local leaderstats = Instance.new("Folder")
		leaderstats.Name = "leaderstats"
		local stat = Instance.new("IntValue")
		stat.Name = EconomyConfig.CURRENCY_NAME
		stat.Parent = leaderstats
		leaderstats.Parent = player
		publish(player, data.coins)
	end)
end

return CurrencyService
