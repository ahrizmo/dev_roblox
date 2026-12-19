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

register("SprintService", require(script.Services.SprintService))
register("DebugTuningService", require(script.Services.DebugTuningService))
register("CaptureService", require(script.Services.CaptureService))
register("GrappleService", require(script.Services.GrappleService))
register("MonsterService", require(script.Services.MonsterService))
register("TestTargetService", require(script.Services.TestTargetService))

for _, name in order do
	services[name].init()
end
for _, name in order do
	task.spawn(services[name].start)
end

print(`[Server] {#order} service(s) démarré(s)`)
