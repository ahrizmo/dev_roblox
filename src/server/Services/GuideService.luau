--!strict
-- GuideService : tutoriel guidé puis quêtes de progression. Une fois par seconde, le serveur compare le profil de chaque joueur à l'objectif en
-- cours (GuideLogic), verse la prime des objectifs remplis et envoie l'état à afficher. Aucun remote client : rien à
-- demander, donc rien à falsifier.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseService = require(script.Parent.BaseService)
local Constants = require(ReplicatedStorage.Shared.Constants)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local GuideConfig = require(ReplicatedStorage.Shared.Config.GuideConfig)
local GuideLogic = require(ReplicatedStorage.Shared.Modules.GuideLogic)
local LobbyService = require(script.Parent.LobbyService)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local ParkourService = require(script.Parent.ParkourService)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local TelemetryService = require(script.Parent.TelemetryService)
local Types = require(ReplicatedStorage.Shared.Types)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)

local GuideService = {}

local progressUpdated: RemoteEvent
local progressEvent: RemoteEvent
-- Dernier état envoyé : on n'envoie que les changements
local sent: { [Player]: { done: number, progress: number, place: Vector3?, side: string? } } = {}

local function count(map: { [any]: any }): number
	local total = 0
	for _, value in map do
		total += if value then 1 else 0
	end
	return total
end

local function factsOf(player: Player, data: Types.PlayerData): GuideLogic.Facts
	local species: { [string]: number } = {}
	local rarities: { [string]: number } = {}
	for id in data.bestiary do
		local def = MonsterConfig.get(id) -- nil : espèce retirée du jeu, ignorée
		if def then
			species[def.zone] = (species[def.zone] or 0) + 1
			for _, key in { def.rarity, `{def.zone}/{def.rarity}` } do
				rarities[key] = (rarities[key] or 0) + 1
			end
		end
	end
	local secrets, collections = 0, 0
	for id, zone in ZoneConfig.ZONES do
		collections += if data.claimedCollections[id] then 1 else 0
		for _, secret in if zone.world then zone.world.secrets else {} do
			secrets += if data.secretsFound[secret.id] then 1 else 0
		end
	end
	local monsterLevel = 1
	for _, level in data.monsterLevels do
		monsterLevel = math.max(monsterLevel, level)
	end
	return {
		captures = data.totalCaptures,
		hasBase = BaseService.laneOf(player) ~= nil,
		placed = count(data.basePlacements),
		bestWave = data.bestWave,
		baseLevel = data.baseLevel,
		monsterLevel = monsterLevel,
		grapples = data.grapples,
		zones = data.unlockedZones,
		parkours = data.parkoursDone,
		species = species,
		rarities = rarities,
		secrets = secrets,
		collections = collections,
		pets = count(data.pets),
		freeEggs = data.freeEggs,
		usedPortal = LobbyService.hasUsedPortal(player),
	}
end

local function counterPosition(shopId: string): Vector3?
	for _, counter in CollectionService:GetTagged(Constants.TAGS.SHOP_COUNTER) do
		if counter:IsA("BasePart") and counter:GetAttribute("ShopId") == shopId then
			return counter.Position
		end
	end
	return nil
end

-- Où le repère doit envoyer le joueur (nil = pas de repère)
local function placeOf(player: Player, step: GuideConfig.StepDef): Vector3?
	local place = step.place
	local zoneId = step.zoneId or ZoneConfig.DEFAULT_ZONE
	if place == "Parkour" then
		return ParkourService.getGuidePoint(player, zoneId)
	elseif place == "World" then
		return LobbyService.getGuidePoint(player, zoneId)
	elseif place == "Base" then
		return LobbyService.getReturnPoint(player) or BaseService.getGuidePoint(player)
	elseif place == "GrappleStore" or place == "Upgrades" then
		return LobbyService.getReturnPoint(player) or counterPosition(place)
	end
	return nil
end

local function update(player: Player)
	local data = DataService.get(player)
	if data == nil then
		return
	end
	local facts = factsOf(player, data)
	local result = GuideLogic.advance(data.guideStep, facts)
	if #result.completed > 0 then
		TelemetryService.guide(player, data.guideStep, result.done)
		data.guideStep = result.done -- avant la prime : jamais versée deux fois
		DataService.markDirty(player)
		CurrencyService.add(player, result.reward, "Guide", "Objective complete")
		progressEvent:FireClient(player, "GuideDone", result.completed[#result.completed].title, #result.completed)
		if result.chapter then
			progressEvent:FireClient(player, "GuideChapter", result.chapter.title)
		end
	end
	local side = GuideLogic.side(result.done, data.sideQuests, facts)
	if side and GuideLogic.progress(side, facts) >= side.target then
		data.sideQuests[side.id] = true -- avant la prime : jamais versée deux fois
		DataService.markDirty(player)
		CurrencyService.add(player, side.reward, "SideQuest", "Objective complete")
		TelemetryService.sideQuest(player, side.id)
		progressEvent:FireClient(player, "GuideDone", side.title, 1)
		side = GuideLogic.side(result.done, data.sideQuests, facts)
	end
	local step = side or GuideLogic.current(result.done)
	local sideId = if side then side.id else nil
	local progress = if step then GuideLogic.progress(step, facts) else 0
	local place = if step then placeOf(player, step) else nil
	local last = sent[player]
	if
		last == nil
		or last.done ~= result.done
		or last.side ~= sideId
		or last.progress ~= progress
		or last.place ~= place
	then
		sent[player] = { done = result.done, progress = progress, place = place, side = sideId }
		progressUpdated:FireClient(player, "Guide", sent[player])
	end
end

local function checkConfig()
	local desert = ZoneConfig.get("DesertMystery")
	local wave = desert and desert.unlock and desert.unlock.requiredWave
	if wave ~= GuideConfig.ZONE_WAVES.DESERT then
		warn(`[GuideService] le tutoriel annonce le Désert à la vague {GuideConfig.ZONE_WAVES.DESERT}, pas {wave}`)
	end
end

function GuideService.init()
	progressUpdated = Remotes.getEvent("ProgressUpdated")
	progressEvent = Remotes.getEvent("ProgressEvent")
	checkConfig()
end

function GuideService.start()
	Players.PlayerRemoving:Connect(function(player)
		sent[player] = nil
	end)
	while true do
		for _, player in Players:GetPlayers() do
			update(player)
		end
		task.wait(GuideConfig.CHECK_INTERVAL)
	end
end

return GuideService
