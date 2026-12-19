--!strict
-- BestiaryService : monstres découverts et nombre de captures, récompense de collection (tous les monstres
-- d'une zone découverts = bonus de pièces, une seule fois par zone).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CaptureService = require(script.Parent.CaptureService)
local Constants = require(ReplicatedStorage.Shared.Constants)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)

local BestiaryService = {}

local progressUpdated: RemoteEvent
local progressEvent: RemoteEvent

local function publish(player: Player, data: Types.PlayerData)
	progressUpdated:FireClient(player, "Bestiary", {
		entries = data.bestiary,
		claimed = data.claimedCollections,
	})
end

local function checkCollection(player: Player, data: Types.PlayerData, zoneId: string)
	local zone = ZoneConfig.get(zoneId)
	if zone == nil or data.claimedCollections[zoneId] then
		return
	end
	for _, def in MonsterConfig.getZoneMonsters(zoneId) do
		if data.bestiary[def.id] == nil then
			return
		end
	end
	data.claimedCollections[zoneId] = true
	CurrencyService.add(player, zone.collectionReward, `Collection complète : {zone.displayName}`)
	progressEvent:FireClient(player, "CollectionComplete", zoneId, zone.collectionReward)
end

local function onCaptured(player: Player, target: Model, _streak: number)
	local data = DataService.get(player)
	local monsterId = target:GetAttribute(Constants.TARGET_ATTRIBUTES.MONSTER_ID)
	if data == nil or typeof(monsterId) ~= "string" then
		return -- mannequin de test : pas d'entrée au bestiaire
	end
	local def = MonsterConfig.get(monsterId)
	if def == nil then
		return
	end
	local entry = data.bestiary[monsterId]
	if entry == nil then
		data.bestiary[monsterId] = { count = 1, firstCapturedAt = os.time() }
		progressEvent:FireClient(player, "Discovered", monsterId)
	else
		entry.count += 1
	end
	DataService.markDirty(player)
	checkCollection(player, data, def.zone)
	publish(player, data)
end

function BestiaryService.init()
	progressUpdated = Remotes.getEvent("ProgressUpdated")
	progressEvent = Remotes.getEvent("ProgressEvent")
end

function BestiaryService.start()
	CaptureService.Captured:Connect(onCaptured)
	DataService.onLoaded(publish)
end

return BestiaryService
