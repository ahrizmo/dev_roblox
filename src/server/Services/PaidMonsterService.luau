--!strict
-- PaidMonsterService : achat du monstre payant (PaidMonsterConfig) en Étoiles, à prix fixe, sans hasard.
-- Le client n'envoie qu'une intention ; possession, prix, fin de l'offre et solde sont vérifiés ici.
-- L'état part avec la section « Premium » ; la puissance est calculée par BattleService (DefenderRoster).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattleService = require(script.Parent.BattleService)
local DataService = require(script.Parent.DataService)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local PaidMonster = require(ReplicatedStorage.Shared.Modules.PaidMonster)
local PaidMonsterConfig = require(ReplicatedStorage.Shared.Config.PaidMonsterConfig)
local PremiumGachaService = require(script.Parent.PremiumGachaService)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local PaidMonsterService = {}

local limiter = RateLimiter.new(1, 2)
local progressEvent: RemoteEvent

-- `shownPrice` : prix affiché. Il ne sert qu'à refuser un achat plus cher que prévu (offre finie entre-temps).
local function onBuy(player: Player, monsterId: unknown, shownPrice: unknown)
	if not limiter:allow(player) or monsterId ~= PaidMonsterConfig.ID or typeof(shownPrice) ~= "number" then
		return
	end
	local def = MonsterConfig.get(PaidMonsterConfig.ID)
	local data = DataService.get(player)
	if def == nil or data == nil or data.paidMonsters[def.id] then
		return
	end
	local price = PaidMonster.priceAt(os.time())
	if not (shownPrice >= price) then -- refuse aussi NaN
		progressEvent:FireClient(player, "Notice", "The price has changed.", "Denied")
		PremiumGachaService.refresh(player)
		return
	end
	if not PremiumGachaService.spend(player, price) then
		return
	end
	data.paidMonsters[def.id] = true
	DataService.markDirty(player)
	PremiumGachaService.refresh(player)
	BattleService.refresh(player)
	progressEvent:FireClient(
		player,
		"Notice",
		`:star: {def.displayName} is yours! Place it on a slot of your base.`,
		"Purchase"
	)
end

function PaidMonsterService.init()
	progressEvent = Remotes.getEvent("ProgressEvent")
end

function PaidMonsterService.start()
	Remotes.getEvent("RequestMonsterBuy").OnServerEvent:Connect(onBuy)
	Players.PlayerRemoving:Connect(function(player)
		limiter:remove(player)
	end)
end

return PaidMonsterService
