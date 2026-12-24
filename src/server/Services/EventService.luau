--!strict
-- EventService : événement hebdomadaire (Pavillon des événements). L'événement en cours se déduit de l'heure du
-- serveur (EventLogic.current, rotation de EventConfig.EVENTS) : rien à configurer pour en changer chaque semaine.
-- Une capture qui correspond rapporte un bonus de pièces et fait avancer les paliers ; le client ne fait que
-- DEMANDER à réclamer le palier suivant (RequestEventClaim), le serveur vérifie la progression.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CaptureService = require(script.Parent.CaptureService)
local Constants = require(ReplicatedStorage.Shared.Constants)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local EventLogic = require(ReplicatedStorage.Shared.Modules.EventLogic)
local InventoryService = require(script.Parent.InventoryService)
local MutationLogic = require(ReplicatedStorage.Shared.Modules.MutationLogic)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)

local EventService = {}

local ROLLOVER_CHECK = 60 -- secondes entre deux vérifications du changement de semaine

local progressUpdated: RemoteEvent
local progressEvent: RemoteEvent
local limiter = RateLimiter.new(3, 5)

local function publish(player: Player, data: Types.PlayerData)
	local event, _, endsAt = EventLogic.current(os.time())
	progressUpdated:FireClient(player, "Event", {
		eventId = event.id,
		progress = data.event.progress,
		claimedTiers = data.event.claimedTiers,
		endsAt = endsAt,
		serverTime = os.time(),
	})
end

local function refresh(player: Player, data: Types.PlayerData)
	if EventLogic.ensureCurrent(data.event, os.time()) then
		DataService.markDirty(player)
		publish(player, data)
	end
end

local function onCaptured(player: Player, target: Model, streak: number)
	local data = DataService.get(player)
	if data == nil then
		return
	end
	refresh(player, data)
	local rarityValue = target:GetAttribute(Constants.TARGET_ATTRIBUTES.RARITY)
	local rarity = if typeof(rarityValue) == "string" then rarityValue else "Common"
	local event = EventLogic.current(os.time())
	if not EventLogic.matches(event, rarity, streak) then
		return
	end
	-- Progression bornée au dernier palier (inutile de compter au-delà)
	local lastGoal = event.tiers[#event.tiers].goal
	if data.event.progress < lastGoal then
		data.event.progress += 1
		DataService.markDirty(player)
		publish(player, data)
		local tier = event.tiers[data.event.claimedTiers + 1]
		if tier and data.event.progress == tier.goal then
			progressEvent:FireClient(player, "EventTier", event.displayName)
		end
	end
	local multiplier = ZoneConfig.getCoinMultiplier(target:GetAttribute(Constants.TARGET_ATTRIBUTES.ZONE_ID))
		* MutationLogic.coinMultiplier(target:GetAttribute(Constants.TARGET_ATTRIBUTES.MUTATION))
	local bonus = EventLogic.bonusCoins(event, EconomyConfig.getCaptureReward(rarity, streak, multiplier))
	if bonus > 0 then
		CurrencyService.add(player, bonus, `Bonus : {event.displayName}`)
	end
end

local function onClaim(player: Player)
	if not limiter:allow(player) then
		return
	end
	local data = DataService.get(player)
	if data == nil then
		return
	end
	refresh(player, data)
	local event = EventLogic.current(os.time())
	local index = EventLogic.claimableTier(event, data.event)
	if index == nil then
		return
	end
	local tier = event.tiers[index]
	data.event.claimedTiers = index
	DataService.markDirty(player)
	if tier.coins > 0 then
		CurrencyService.add(
			player,
			ZoneConfig.scaleReward(tier.coins, data.unlockedZones),
			`{event.displayName} : palier {index}`
		)
	end
	if tier.fragments > 0 then
		InventoryService.addFragments(player, tier.fragments)
	end
	publish(player, data)
end

function EventService.init()
	progressUpdated = Remotes.getEvent("ProgressUpdated")
	progressEvent = Remotes.getEvent("ProgressEvent")
end

function EventService.start()
	Remotes.getEvent("RequestEventClaim").OnServerEvent:Connect(onClaim)
	CaptureService.Captured:Connect(onCaptured)
	DataService.onLoaded(function(player, data)
		refresh(player, data)
		publish(player, data)
	end)
	Players.PlayerRemoving:Connect(function(player)
		limiter:remove(player)
	end)
	task.spawn(function()
		while true do
			task.wait(ROLLOVER_CHECK)
			for _, player in Players:GetPlayers() do
				local data = DataService.get(player)
				if data then
					refresh(player, data)
				end
			end
		end
	end)
end

return EventService
