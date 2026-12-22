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
register("LobbyService", require(script.Services.LobbyService))
register("SprintService", require(script.Services.SprintService))
register("DebugTuningService", require(script.Services.DebugTuningService))
register("CaptureService", require(script.Services.CaptureService))
register("GrappleService", require(script.Services.GrappleService))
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
register("MissionService", require(script.Services.MissionService))
register("EventService", require(script.Services.EventService))
register("GuideService", require(script.Services.GuideService)) -- après les services dont il lit l'état
register("SettingsService", require(script.Services.SettingsService))
register("DebugCheatsService", require(script.Services.DebugCheatsService))
register("MonsterService", require(script.Services.MonsterService))
register("TestTargetService", require(script.Services.TestTargetService))

for _, name in order do
	services[name].init()
end
for _, name in order do
	task.spawn(services[name].start)
end

print(`[Server] {#order} service(s) démarré(s)`)
