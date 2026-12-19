--!strict
-- SettingsService : enregistre les réglages du joueur (volumes, effets, noms) dans son profil.
-- Valeurs validées par SettingsConfig.validate (liste blanche de clés, bornes) et débit limité.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)
local Types = require(ReplicatedStorage.Shared.Types)

local SettingsService = {}

local limiter = RateLimiter.new(5, 10)
local progressUpdated: RemoteEvent

local function publish(player: Player, data: Types.PlayerData)
	progressUpdated:FireClient(player, "Settings", data.settings)
end

local function onSave(player: Player, key: unknown, value: unknown)
	if not limiter:allow(player) or not SettingsConfig.validate(key, value) then
		return
	end
	local data = DataService.get(player)
	if data == nil then
		return
	end
	local settings = data.settings :: { [string]: any }
	settings[key :: string] = if typeof(value) == "number" then SettingsConfig.roundVolume(value) else value
	DataService.markDirty(player)
end

function SettingsService.init()
	progressUpdated = Remotes.getEvent("ProgressUpdated")
end

function SettingsService.start()
	Remotes.getEvent("RequestSaveSetting").OnServerEvent:Connect(onSave)
	DataService.onLoaded(publish)
	Players.PlayerRemoving:Connect(function(player)
		limiter:remove(player)
	end)
end

return SettingsService
