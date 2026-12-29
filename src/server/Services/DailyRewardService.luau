--!strict
-- DailyRewardService : récompenses de connexion (DailyRewardConfig). Le client ne fait que DEMANDER la récompense du jour
-- (RequestDailyReward, sans argument) ; le jour, la place dans le calendrier et le contenu sont décidés ici.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattleService = require(script.Parent.BattleService)
local DailyRewardConfig = require(ReplicatedStorage.Shared.Config.DailyRewardConfig)
local DailyRewardLogic = require(ReplicatedStorage.Shared.Modules.DailyRewardLogic)
local DataService = require(script.Parent.DataService)
local GachaService = require(script.Parent.GachaService)
local MissionLogic = require(ReplicatedStorage.Shared.Modules.MissionLogic)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local PremiumGachaService = require(script.Parent.PremiumGachaService)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local DailyRewardService = {}

local ROLLOVER_CHECK = 30 -- secondes entre deux vérifications du changement de jour (joueurs connectés)

local progressUpdated: RemoteEvent
local progressEvent: RemoteEvent
local limiter = RateLimiter.new(1, 2)
local sentReady: { [Player]: boolean } = {}

local function publish(player: Player, data: Types.PlayerData)
	local now = os.time()
	local ready = DailyRewardLogic.canClaim(data.dailyReward, now)
	sentReady[player] = ready
	progressUpdated:FireClient(player, "DailyReward", {
		done = DailyRewardLogic.doneInCycle(data.dailyReward, now),
		ready = ready,
		ownsMonster = data.paidMonsters[DailyRewardConfig.MONSTER_ID] == true,
		resetAt = now + MissionLogic.secondsUntilReset("Daily", now),
		serverTime = now,
	})
end

-- Récompense du jour, si elle attend : œufs et monstre donnés ici, Étoiles renvoyées pour être versées par l'appelant
-- (aussi QuestClaimService, « Tout réclamer »)
function DailyRewardService.take(player: Player, data: Types.PlayerData): number
	local id = DailyRewardConfig.MONSTER_ID
	-- Noté dans le profil avant le versement : jamais payé deux fois
	local reward = DailyRewardLogic.claim(data.dailyReward, os.time(), data.paidMonsters[id] == true)
	if reward == nil then
		return 0
	end
	if reward.eggs > 0 then
		data.freeEggs += reward.eggs
	end
	if reward.monster then
		data.paidMonsters[id] = true
	end
	DataService.markDirty(player)
	if reward.eggs > 0 then
		GachaService.refresh(player)
		progressEvent:FireClient(player, "Notice", `:egg: +{reward.eggs} free pet egg! Open it in Summon.`, "QuestDone")
	end
	if reward.monster then
		local def = MonsterConfig.get(id)
		BattleService.refresh(player)
		progressEvent:FireClient(
			player,
			"Notice",
			`:crown: {if def then def.displayName else id} is yours! Place it on a slot of your base.`,
			"QuestDone"
		)
	end
	publish(player, data)
	return reward.stars
end

local function onClaim(player: Player)
	if not limiter:allow(player) then
		return
	end
	local data = DataService.get(player)
	if data then
		PremiumGachaService.grantStars(player, DailyRewardService.take(player, data), "Login", "Login reward")
	end
end

-- Menu Test (DebugCheatsService, Studio uniquement) : la récompense suivante peut être réclamée tout de suite
function DailyRewardService.debugNextDay(player: Player)
	local data = DataService.get(player)
	if data then
		data.dailyReward.day = 0
		DataService.markDirty(player)
		publish(player, data)
	end
end

function DailyRewardService.init()
	progressUpdated = Remotes.getEvent("ProgressUpdated")
	progressEvent = Remotes.getEvent("ProgressEvent")
end

function DailyRewardService.start()
	Remotes.getEvent("RequestDailyReward").OnServerEvent:Connect(onClaim)
	DataService.onLoaded(publish)
	Players.PlayerRemoving:Connect(function(player)
		limiter:remove(player)
		sentReady[player] = nil
	end)
	-- Minuit UTC pendant qu'un joueur est connecté
	while true do
		task.wait(ROLLOVER_CHECK)
		for _, player in Players:GetPlayers() do
			local data = DataService.get(player)
			if data and DailyRewardLogic.canClaim(data.dailyReward, os.time()) ~= sentReady[player] then
				publish(player, data)
			end
		end
	end
end

return DailyRewardService
