--!strict
-- MissionService : missions du jour et de la semaine (fenêtre Quêtes). Le serveur les tire (RNG serveur),
-- les fait avancer à partir des signaux des autres services (captures, vagues, améliorations, niveaux) et
-- verse les récompenses, en Étoiles. Le client ne fait que DEMANDER à réclamer une mission accomplie (RequestMissionClaim).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseService = require(script.Parent.BaseService)
local BattleService = require(script.Parent.BattleService)
local CaptureService = require(script.Parent.CaptureService)
local Constants = require(ReplicatedStorage.Shared.Constants)
local DataService = require(script.Parent.DataService)
local GachaService = require(script.Parent.GachaService)
local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local InventoryService = require(script.Parent.InventoryService)
local MissionConfig = require(ReplicatedStorage.Shared.Config.MissionConfig)
local MissionLogic = require(ReplicatedStorage.Shared.Modules.MissionLogic)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local MonsterLevelConfig = require(ReplicatedStorage.Shared.Config.MonsterLevelConfig)
local PremiumGachaService = require(script.Parent.PremiumGachaService)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local MissionService = {}

local ROLLOVER_CHECK = 30 -- secondes entre deux vérifications du changement de jour (joueurs connectés)

local rng = Random.new()
local progressUpdated: RemoteEvent
local progressEvent: RemoteEvent
local limiter = RateLimiter.new(4, 8)

local function stateOf(data: Types.PlayerData, periodId: MissionConfig.PeriodId): MissionLogic.MissionState
	return if periodId == "Daily" then data.missions else data.weeklyMissions
end

local function publish(player: Player, data: Types.PlayerData, periodId: MissionConfig.PeriodId)
	local now = os.time()
	local state = stateOf(data, periodId)
	progressUpdated:FireClient(player, "Missions", {
		period = periodId,
		list = state.list,
		bonusClaimed = state.bonusClaimed,
		resetAt = now + MissionLogic.secondsUntilReset(periodId, now),
		serverTime = now,
	})
end

-- Améliorations et niveaux qu'il reste à gagner avec ce que le joueur possède : jamais de mission impossible au maximum
local function limitsOf(data: Types.PlayerData): MissionLogic.Limits
	local upgrades = 0
	for id, owned in data.grapples do
		if GrappleConfig.GRAPPLES[id] then
			upgrades += math.max(0, GrappleConfig.UPGRADE.MAX_LEVEL - owned.level)
		end
	end
	local species, levels = 0, 0
	for id in data.bestiary do
		if MonsterConfig.get(id) then
			species += 1
			levels += math.max(0, MonsterLevelConfig.LEVEL_MAX - (data.monsterLevels[id] or 1))
		end
	end
	-- Nouveau joueur : tout est à capturer, donc sans limite
	return { Upgrade = upgrades, LevelUp = if species > 0 then levels else math.huge }
end

-- Missions de la période en cours (nouveau jour, nouvelle semaine = nouvelles missions). Renvoie l'état du profil.
local function current(
	player: Player,
	data: Types.PlayerData,
	periodId: MissionConfig.PeriodId
): MissionLogic.MissionState
	local state, replaced =
		MissionLogic.ensureCurrent(periodId, stateOf(data, periodId), os.time(), rng, limitsOf(data))
	if replaced then
		if periodId == "Daily" then
			data.missions = state
		else
			data.weeklyMissions = state
		end
		DataService.markDirty(player)
		publish(player, data, periodId)
	end
	return state
end

local function onGameEvent(player: Player, event: MissionLogic.GameEvent)
	local data = DataService.get(player)
	if data == nil then
		return
	end
	for _, periodId in MissionConfig.PERIOD_ORDER do
		local completed, changed = MissionLogic.apply(current(player, data, periodId), event)
		if changed then
			DataService.markDirty(player)
			publish(player, data, periodId)
		end
		for _, id in completed do
			progressEvent:FireClient(player, "MissionDone", MissionConfig.BY_ID[id].text)
		end
	end
end

local function claimBonus(player: Player, data: Types.PlayerData, periodId: MissionConfig.PeriodId)
	local state = current(player, data, periodId)
	if MissionLogic.canClaimBonus(state) ~= "ok" then
		return
	end
	local period = MissionConfig.PERIODS[periodId]
	local reason = if periodId == "Daily" then "Daily chest" else "Weekly chest"
	state.bonusClaimed = true -- avant le versement : jamais payé deux fois
	DataService.markDirty(player)
	PremiumGachaService.grantStars(player, period.bonusStars, `{periodId}Chest`, reason)
	publish(player, data, periodId)
end

local function onClaim(player: Player, periodId: unknown, index: unknown)
	if not limiter:allow(player) or (periodId ~= "Daily" and periodId ~= "Weekly") then
		return
	end
	local id = periodId :: MissionConfig.PeriodId
	local data = DataService.get(player)
	if data == nil then
		return
	end
	if index == 0 then
		claimBonus(player, data, id)
		return
	end
	local state = current(player, data, id)
	if MissionLogic.canClaim(state, index) ~= "ok" then
		return
	end
	local entry = state.list[index :: number]
	local def = MissionConfig.BY_ID[entry.id]
	entry.claimed = true
	DataService.markDirty(player)
	PremiumGachaService.grantStars(player, def.stars, `{id}Mission`, `Mission: {def.text}`)
	publish(player, data, id)
end

-- Tout réclamer (QuestClaimService) : note les récompenses comme reçues, renvoie les Étoiles que l'appelant doit verser
function MissionService.takeAll(player: Player, data: Types.PlayerData): number
	local total = 0
	for _, periodId in MissionConfig.PERIOD_ORDER do
		local stars = MissionLogic.claimAll(periodId, current(player, data, periodId))
		if stars > 0 then
			total += stars
			DataService.markDirty(player)
			publish(player, data, periodId)
		end
	end
	return total
end

-- Menu Test (DebugCheatsService, Studio uniquement) : toutes les missions en cours accomplies, rien n'est réclamé
function MissionService.debugFill(player: Player)
	local data = DataService.get(player)
	if data == nil then
		return
	end
	for _, periodId in MissionConfig.PERIOD_ORDER do
		for _, entry in current(player, data, periodId).list do
			entry.progress = MissionConfig.BY_ID[entry.id].target
		end
		publish(player, data, periodId)
	end
	DataService.markDirty(player)
end

function MissionService.init()
	progressUpdated = Remotes.getEvent("ProgressUpdated")
	progressEvent = Remotes.getEvent("ProgressEvent")
end

function MissionService.start()
	Remotes.getEvent("RequestMissionClaim").OnServerEvent:Connect(onClaim)
	DataService.onLoaded(function(player, data)
		for _, periodId in MissionConfig.PERIOD_ORDER do
			current(player, data, periodId)
			publish(player, data, periodId)
		end
	end)
	CaptureService.Captured:Connect(function(player: Player, target: Model, streak: number, perfectStreak: number)
		local rarity = target:GetAttribute(Constants.TARGET_ATTRIBUTES.RARITY)
		onGameEvent(player, {
			kind = "Capture",
			rarity = if typeof(rarity) == "string" then rarity else "Common",
			streak = streak,
			perfect = perfectStreak > 0,
			perfectStreak = perfectStreak,
			mutated = target:GetAttribute(Constants.TARGET_ATTRIBUTES.MUTATION) ~= nil,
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
	BaseService.MonsterUpgraded:Connect(function(player: Player)
		onGameEvent(player, { kind = "LevelUp" })
	end)
	Players.PlayerRemoving:Connect(function(player)
		limiter:remove(player)
	end)
	-- Minuit UTC (ou lundi 00:00) pendant qu'un joueur est connecté : nouvelles missions sans attendre une action
	task.spawn(function()
		while true do
			task.wait(ROLLOVER_CHECK)
			for _, player in Players:GetPlayers() do
				local data = DataService.get(player)
				if data then
					for _, periodId in MissionConfig.PERIOD_ORDER do
						current(player, data, periodId)
					end
				end
			end
		end
	end)
end

return MissionService
