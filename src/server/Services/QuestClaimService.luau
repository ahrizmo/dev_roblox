--!strict
-- QuestClaimService : bouton « Claim all » de la fenêtre Quêtes. Le client ne fait que DEMANDER (RequestClaimAllQuests,
-- sans argument) ; chaque service décide de ce qui est dû. Un seul versement d'Étoiles, donc une seule annonce.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AchievementService = require(script.Parent.AchievementService)
local DailyRewardService = require(script.Parent.DailyRewardService)
local DataService = require(script.Parent.DataService)
local MissionService = require(script.Parent.MissionService)
local PremiumGachaService = require(script.Parent.PremiumGachaService)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local QuestClaimService = {}

local progressEvent: RemoteEvent
local limiter = RateLimiter.new(1, 2)

local function onClaimAll(player: Player)
	if not limiter:allow(player) then
		return
	end
	local data = DataService.get(player)
	if data == nil then
		return
	end
	local stars = DailyRewardService.take(player, data)
		+ MissionService.takeAll(player, data)
		+ AchievementService.takeAll(player, data)
	if stars > 0 then
		PremiumGachaService.grantStars(player, stars, "QuestClaimAll", "All quest rewards", true)
		progressEvent:FireClient(player, "AllQuestsClaimed", stars) -- annonce et étoiles qui volent (HudController)
	end
end

function QuestClaimService.init()
	progressEvent = Remotes.getEvent("ProgressEvent")
end

function QuestClaimService.start()
	Remotes.getEvent("RequestClaimAllQuests").OnServerEvent:Connect(onClaimAll)
	Players.PlayerRemoving:Connect(function(player)
		limiter:remove(player)
	end)
end

return QuestClaimService
