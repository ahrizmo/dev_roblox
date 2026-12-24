--!strict
-- GuideService : tutoriel guidé. Une fois par seconde, le serveur compare le profil de chaque joueur à l'objectif en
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
local ParkourService = require(script.Parent.ParkourService)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)

local GuideService = {}

local progressUpdated: RemoteEvent
local progressEvent: RemoteEvent
-- Dernier état envoyé : on n'envoie que les changements
local sent: { [Player]: { done: number, progress: number, place: Vector3? } } = {}

local function factsOf(player: Player, data: Types.PlayerData): GuideLogic.Facts
	local placed = 0
	for _ in data.basePlacements do
		placed += 1
	end
	local monsterLevel = 1
	for _, level in data.monsterLevels do
		monsterLevel = math.max(monsterLevel, level)
	end
	return {
		captures = data.totalCaptures,
		hasBase = BaseService.laneOf(player) ~= nil,
		placed = placed,
		bestWave = data.bestWave,
		baseLevel = data.baseLevel,
		monsterLevel = monsterLevel,
		grapples = data.grapples,
	}
end

local function storePosition(): Vector3?
	for _, counter in CollectionService:GetTagged(Constants.TAGS.SHOP_COUNTER) do
		if counter:IsA("BasePart") and counter:GetAttribute("ShopId") == "GrappleStore" then
			return counter.Position
		end
	end
	return nil
end

-- Où le repère doit envoyer le joueur (nil = pas de repère)
local function placeOf(player: Player, place: GuideConfig.Place?): Vector3?
	if place == "Parkour" then
		return ParkourService.getGuidePoint(player, ZoneConfig.DEFAULT_ZONE)
	elseif place == "Base" then
		return BaseService.getGuidePoint(player)
	elseif place == "GrappleStore" then
		return storePosition()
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
		data.guideStep = result.done -- avant la prime : jamais versée deux fois
		DataService.markDirty(player)
		CurrencyService.add(player, result.reward, "Objectif accompli")
		progressEvent:FireClient(player, "GuideDone", result.completed[#result.completed].title, #result.completed)
	end
	local step = GuideLogic.current(result.done)
	local progress = if step then GuideLogic.progress(step, facts) else 0
	local place = if step then placeOf(player, step.place) else nil
	local last = sent[player]
	if last == nil or last.done ~= result.done or last.progress ~= progress or last.place ~= place then
		sent[player] = { done = result.done, progress = progress, place = place }
		progressUpdated:FireClient(player, "Guide", { done = result.done, progress = progress, place = place })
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
