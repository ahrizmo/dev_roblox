--!strict
-- BattleNet : messages et versements du champ de bataille, partagés par BattleService et les modes.
-- Les récompenses passent uniquement par CurrencyService (pièces) et InventoryService (fragments), côté serveur.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CurrencyService = require(script.Parent.Parent.Services.CurrencyService)
local InventoryService = require(script.Parent.Parent.Services.InventoryService)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)
local SoundConfig = require(ReplicatedStorage.Shared.Config.SoundConfig)

local BattleNet = {}

-- Vague de campagne validée (joueur, numéro de la vague) : exposé par BattleService.WaveCleared (missions)
BattleNet.WaveCleared = Signal.new() :: Signal.Signal<Player, number>

local progressEvent: RemoteEvent? = nil
local battleEvent: RemoteEvent? = nil

function BattleNet.init()
	progressEvent = Remotes.getEvent("ProgressEvent")
	battleEvent = Remotes.getEvent("BattleEvent")
end

-- sound : bruitage joué avec le message (nil = aucun)
function BattleNet.notice(player: Player, text: string, sound: SoundConfig.SoundName?)
	local remote = progressEvent
	if remote and player.Parent then
		remote:FireClient(player, "Notice", text, sound)
	end
end

function BattleNet.event(player: Player, kind: string, ...: any)
	local remote = battleEvent
	if remote and player.Parent then
		remote:FireClient(player, kind, ...)
	end
end

function BattleNet.eventAll(kind: string, ...: any)
	local remote = battleEvent
	if remote then
		remote:FireAllClients(kind, ...)
	end
end

-- Verse des pièces et des fragments (entiers >= 0). Renvoie ce qui a réellement été versé.
function BattleNet.grant(player: Player, coins: number, fragments: number, reason: string): (number, number)
	local paidCoins, paidFragments = 0, 0
	coins = math.floor(coins)
	fragments = math.floor(fragments)
	if coins > 0 and CurrencyService.add(player, coins, reason) then
		paidCoins = coins
	end
	if fragments > 0 and InventoryService.addFragments(player, fragments) then
		paidFragments = fragments
	end
	return paidCoins, paidFragments
end

return BattleNet
