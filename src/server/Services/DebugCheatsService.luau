--!strict
-- DebugCheatsService : outils de test, DANS STUDIO UNIQUEMENT (pièces, Étoiles, captures, zones, tirage gratuit,
-- apparition d'un monstre au choix).
-- En jeu publié, RunService:IsStudio() est faux : toute demande est ignorée (et le menu n'est pas créé).
-- Attention : avec « Studio Access to API Services », Studio utilise le VRAI DataStore de l'expérience :
-- ces bonus sont alors sauvegardés dans ta vraie progression.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local GachaService = require(script.Parent.GachaService)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local MonsterService = require(script.Parent.MonsterService)
local PremiumGachaService = require(script.Parent.PremiumGachaService)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)
local ZoneService = require(script.Parent.ZoneService)

local DebugCheatsService = {}

local ACTIONS: { [string]: (Player) -> () } = {
	Coins = function(player)
		CurrencyService.add(player, 1000, "Test Studio")
	end,
	Stars = function(player)
		local data = DataService.get(player)
		if data then
			data.stars += 1000
			DataService.markDirty(player)
			PremiumGachaService.refresh(player)
		end
	end,
	Captures = function(player)
		local data = DataService.get(player)
		if data then
			data.totalCaptures += 10
			DataService.markDirty(player)
		end
	end,
	UnlockZones = function(player)
		local data = DataService.get(player)
		if data then
			for id in ZoneConfig.ZONES do
				data.unlockedZones[id] = true
			end
			DataService.markDirty(player)
			ZoneService.refresh(player)
		end
	end,
	FreeSpin = function(player)
		local data = DataService.get(player)
		if data then
			data.freeSpinAt = 0
			DataService.markDirty(player)
			GachaService.refresh(player)
		end
	end,
}

local function onGrant(player: Player, action: unknown, argument: unknown)
	if not RunService:IsStudio() or typeof(action) ~= "string" then
		return
	end
	if action == "SpawnMonster" then
		local def = if typeof(argument) == "string" and #argument <= 32 then MonsterConfig.get(argument) else nil
		if def then
			print(`[DebugCheats] {player.Name} : {MonsterService.debugSpawn(player, def)}`)
		end
		return
	end
	local handler = ACTIONS[action]
	if handler then
		handler(player)
		print(`[DebugCheats] {player.Name} : {action}`)
	end
end

function DebugCheatsService.init() end

function DebugCheatsService.start()
	if RunService:IsStudio() then
		Remotes.getEvent("DebugGrant").OnServerEvent:Connect(onGrant)
	end
end

return DebugCheatsService
