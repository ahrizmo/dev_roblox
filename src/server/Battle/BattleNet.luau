--!strict
-- BattleNet : messages et versements du champ de bataille, partagés par BattleService et les modes.
-- Les récompenses passent uniquement par CurrencyService (pièces), côté serveur.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CurrencyService = require(script.Parent.Parent.Services.CurrencyService)
local PassService = require(script.Parent.Parent.Services.PassService)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)
local SoundConfig = require(ReplicatedStorage.Shared.Config.SoundConfig)

local BattleNet = {}

-- Vague de campagne validée (joueur, numéro de la vague) : exposé par BattleService.WaveCleared (missions)
BattleNet.WaveCleared = Signal.new() :: Signal.Signal<Player, number>
BattleNet.WorldUnlocked = Signal.new() :: Signal.Signal<Player> -- (player) : monde débloqué, ses vagues de Campagne sont ouvertes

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

-- Verse des pièces (entier >= 0), doublées par le Game Pass x2. Renvoie ce qui a réellement été versé. sku : voir CurrencyService.add. silent : sans bruit de pièces.
function BattleNet.grant(player: Player, coins: number, sku: string, reason: string, silent: boolean?): number
	coins = math.floor(coins) * PassService.multiplier(player, "Coins")
	return if coins > 0 and CurrencyService.add(player, coins, sku, reason, false, silent) then coins else 0
end

return BattleNet
