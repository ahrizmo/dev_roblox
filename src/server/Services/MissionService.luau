--!strict
-- MissionService : missions quotidiennes (Bureau des missions). Le serveur tire les missions du jour (RNG serveur),
-- les fait avancer à partir des signaux des autres services (captures, invocations, vagues, améliorations) et
-- verse les récompenses. Le client ne fait que DEMANDER à réclamer une mission accomplie (RequestMissionClaim).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattleService = require(script.Parent.BattleService)
local CaptureService = require(script.Parent.CaptureService)
local Constants = require(ReplicatedStorage.Shared.Constants)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local GachaService = require(script.Parent.GachaService)
local InventoryService = require(script.Parent.InventoryService)
local MissionConfig = require(ReplicatedStorage.Shared.Config.MissionConfig)
local MissionLogic = require(ReplicatedStorage.Shared.Modules.MissionLogic)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)

local MissionService = {}

local ROLLOVER_CHECK = 30 -- secondes entre deux vérifications du changement de jour (joueurs connectés)

local rng = Random.new()
local progressUpdated: RemoteEvent
local progressEvent: RemoteEvent
local limiter = RateLimiter.new(3, 5)

local function publish(player: Player, data: Types.PlayerData)
	local now = os.time()
	progressUpdated:FireClient(player, "Missions", {
		list = data.missions.list,
		bonusClaimed = data.missions.bonusClaimed,
		resetAt = now + MissionLogic.secondsUntilReset(now),
		serverTime = now,
	})
end

-- Missions du jour à jour (nouveau jour = nouvelles missions). Renvoie l'état du profil.
local function current(player: Player, data: Types.PlayerData): MissionLogic.MissionState
	local state, replaced = MissionLogic.ensureCurrent(data.missions, os.time(), rng)
	if replaced then
		data.missions = state
		DataService.markDirty(player)
		publish(player, data)
	end
	return state
end

local function onGameEvent(player: Player, event: MissionLogic.GameEvent)
	local data = DataService.get(player)
	if data == nil then
		return
	end
	local completed, changed = MissionLogic.apply(current(player, data), event)
	if not changed then
		return
	end
	DataService.markDirty(player)
	publish(player, data)
	for _, id in completed do
		local def = MissionConfig.BY_ID[id]
		progressEvent:FireClient(player, "MissionDone", def.text)
	end
end

local function onClaim(player: Player, index: unknown)
	if not limiter:allow(player) then
		return
	end
	local data = DataService.get(player)
	if data == nil then
		return
	end
	local state = current(player, data)
	if index == 0 then
		if MissionLogic.canClaimBonus(state) ~= "ok" then
			return
		end
		state.bonusClaimed = true
		DataService.markDirty(player)
		CurrencyService.add(
			player,
			ZoneConfig.scaleReward(MissionConfig.BONUS_COINS, data.unlockedZones),
			"Missions du jour terminées"
		)
		InventoryService.addFragments(player, MissionConfig.BONUS_FRAGMENTS)
		publish(player, data)
		return
	end
	if MissionLogic.canClaim(state, index) ~= "ok" then
		return
	end
	local entry = state.list[index :: number]
	local def = MissionConfig.BY_ID[entry.id]
	entry.claimed = true
	DataService.markDirty(player)
	CurrencyService.add(player, ZoneConfig.scaleReward(def.reward, data.unlockedZones), `Mission : {def.text}`)
	publish(player, data)
end

function MissionService.init()
	progressUpdated = Remotes.getEvent("ProgressUpdated")
	progressEvent = Remotes.getEvent("ProgressEvent")
end

function MissionService.start()
	Remotes.getEvent("RequestMissionClaim").OnServerEvent:Connect(onClaim)
	DataService.onLoaded(function(player, data)
		current(player, data)
		publish(player, data)
	end)
	CaptureService.Captured:Connect(function(player: Player, target: Model, streak: number)
		local rarity = target:GetAttribute(Constants.TARGET_ATTRIBUTES.RARITY)
		onGameEvent(player, {
			kind = "Capture",
			rarity = if typeof(rarity) == "string" then rarity else "Common",
			streak = streak,
		})
	end)
	GachaService.Pulled:Connect(function(player: Player, count: number)
		onGameEvent(player, { kind = "Pull", amount = count })
	end)
	-- Le champ de bataille est en refonte : sans le signal, la mission « vagues » n'avance plus (signalé dans l'Output)
	local waveCleared = (BattleService :: any).WaveCleared
	if waveCleared then
		waveCleared:Connect(function(player: Player)
			onGameEvent(player, { kind = "Wave" })
		end)
	else
		warn(
			"[MissionService] BattleService.WaveCleared absent : la mission « Repousser des vagues » ne peut pas avancer"
		)
	end
	InventoryService.Upgraded:Connect(function(player: Player)
		onGameEvent(player, { kind = "Upgrade" })
	end)
	Players.PlayerRemoving:Connect(function(player)
		limiter:remove(player)
	end)
	-- Minuit UTC pendant qu'un joueur est connecté : nouvelles missions sans attendre une action
	task.spawn(function()
		while true do
			task.wait(ROLLOVER_CHECK)
			for _, player in Players:GetPlayers() do
				local data = DataService.get(player)
				if data then
					current(player, data)
				end
			end
		end
	end)
end

return MissionService
