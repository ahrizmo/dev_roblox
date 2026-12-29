--!strict
-- Point d'entrée serveur (ServerScriptService.Server).
-- Crée les remotes, puis initialise tous les services : init() de chacun (préparation, sans
-- dépendre des autres), puis start() de chacun (connexions aux événements, boucles).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

type Service = {
	init: () -> (),
	start: () -> (),
}

Remotes.setup()

-- Ordre explicite : un service listé avant un autre est initialisé avant lui.
local services: { [string]: Service } = {}
local order: { string } = {}

local function register(name: string, service: Service)
	services[name] = service
	table.insert(order, name)
end

register("DataService", require(script.Services.DataService))
register("CurrencyService", require(script.Services.CurrencyService))
register("SecurityService", require(script.Services.SecurityService))
register("InventoryService", require(script.Services.InventoryService))
register("ZoneService", require(script.Services.ZoneService))
register("ParkourService", require(script.Services.ParkourService))
register("LeaderboardService", require(script.Services.LeaderboardService))
register("LobbyService", require(script.Services.LobbyService))
register("SprintService", require(script.Services.SprintService))
register("DebugTuningService", require(script.Services.DebugTuningService))
register("CaptureService", require(script.Services.CaptureService))
register("GrappleService", require(script.Services.GrappleService))
register("FriendService", require(script.Services.FriendService))
register("PassService", require(script.Services.PassService))
register("RewardService", require(script.Services.RewardService))
register("BestiaryService", require(script.Services.BestiaryService))
register("MutationService", require(script.Services.MutationService))
register("SecretService", require(script.Services.SecretService))
register("BattleService", require(script.Services.BattleService))
register("BaseService", require(script.Services.BaseService)) -- après BattleService (bases = voies)
register("PetService", require(script.Services.PetService))
register("MountService", require(script.Services.MountService))
register("GrappleStoreService", require(script.Services.GrappleStoreService))
register("GachaService", require(script.Services.GachaService))
register("PurchaseService", require(script.Services.PurchaseService))
register("PremiumGachaService", require(script.Services.PremiumGachaService))
register("SkinService", require(script.Services.SkinService)) -- après PremiumGachaService (solde d'Étoiles)
register("PaidMonsterService", require(script.Services.PaidMonsterService)) -- après BattleService et PremiumGachaService
register("MissionService", require(script.Services.MissionService))
register("DailyRewardService", require(script.Services.DailyRewardService)) -- après BattleService et PremiumGachaService
register("AchievementService", require(script.Services.AchievementService))
register("QuestClaimService", require(script.Services.QuestClaimService)) -- après les trois services de quêtes
register("ThanksService", require(script.Services.ThanksService)) -- après PremiumGachaService (Étoiles)
register("AdminService", require(script.Services.AdminService)) -- après PurchaseService et PremiumGachaService
register("GuideService", require(script.Services.GuideService)) -- après les services dont il lit l'état
register("SettingsService", require(script.Services.SettingsService))
register("DebugCheatsService", require(script.Services.DebugCheatsService))
register("MonsterService", require(script.Services.MonsterService))
register("PetSenseService", require(script.Services.PetSenseService)) -- lit MonsterService, SecretService, BattleService
register("TestTargetService", require(script.Services.TestTargetService))
register("TelemetryService", require(script.Services.TelemetryService)) -- en dernier : ses envois groupés partent après la fin des parties

for _, name in order do
	services[name].init()
end
for _, name in order do
	task.spawn(services[name].start)
end
-- Toutes les publications de modèles 3D sont lancées : les écrans de chargement attendent leur fin
require(script.World.ModelPublisher).seal()

print(`[Server] {#order} service(s) démarré(s)`)
