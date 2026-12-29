--!strict
-- ThanksService : cadeau de remerciement (ThanksConfig), une seule fois par joueur. Le client ne fait que DEMANDER
-- (RequestThanksGift, sans argument) ; les captures et le versement sont vérifiés ici.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CaptureService = require(script.Parent.CaptureService)
local DataService = require(script.Parent.DataService)
local PremiumGachaService = require(script.Parent.PremiumGachaService)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ThanksConfig = require(ReplicatedStorage.Shared.Config.ThanksConfig)

local ThanksService = {}

local progressUpdated: RemoteEvent
local limiter = RateLimiter.new(1, 2)
local announced: { [Player]: boolean } = {} -- annoncé une fois par session

local function check(player: Player)
	local data = DataService.get(player)
	if data and not announced[player] and ThanksConfig.isReady(data.totalCaptures, data.thanksGift) then
		announced[player] = true
		progressUpdated:FireClient(player, "Thanks", { ready = true })
	end
end

local function onClaim(player: Player)
	if not limiter:allow(player) then
		return
	end
	local data = DataService.get(player)
	if data == nil or not ThanksConfig.isReady(data.totalCaptures, data.thanksGift) then
		return
	end
	-- Noté avant le versement : jamais payé deux fois
	data.thanksGift = true
	DataService.markDirty(player)
	PremiumGachaService.grantStars(player, ThanksConfig.STARS, "ThanksGift", "Thank-you gift")
	progressUpdated:FireClient(player, "Thanks", { ready = false })
end

-- Menu Test (DebugCheatsService, Studio uniquement) : le pop-up revient, cadeau compris
function ThanksService.debugReset(player: Player)
	local data = DataService.get(player)
	if data then
		data.thanksGift = false
		data.totalCaptures = math.max(data.totalCaptures, ThanksConfig.CAPTURES)
		DataService.markDirty(player)
		announced[player] = nil
		check(player)
	end
end

function ThanksService.init()
	progressUpdated = Remotes.getEvent("ProgressUpdated")
end

function ThanksService.start()
	Remotes.getEvent("RequestThanksGift").OnServerEvent:Connect(onClaim)
	DataService.onLoaded(check)
	-- Différé : RewardService compte d'abord cette capture
	CaptureService.Captured:Connect(function(player: Player)
		task.defer(check, player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		limiter:remove(player)
		announced[player] = nil
	end)
end

return ThanksService
