--!strict
-- Point d'entrée client (StarterPlayer.StarterPlayerScripts.Client).
-- Initialise tous les contrôleurs : init() de chacun, puis start() de chacun.

-- Écran de chargement affiché tout de suite, retiré quand la progression du joueur est chargée
require(script.UI.LoadingScreen).show()
-- Icônes dans les textes de l'interface (« :lock: »), avant la création des menus
require(script.UI.IconText).start()
-- État du joueur : écouté une seule fois, puis redonné à chaque contrôleur qui se branche
task.spawn(require(script.ProgressFeed).start)

type Controller = {
	init: () -> (),
	start: () -> (),
}

local controllers: { [string]: Controller } = {}
local order: { string } = {}

local function register(name: string, controller: Controller)
	controllers[name] = controller
	table.insert(order, name)
end

register("HudController", require(script.Controllers.HudController))
register("MenuController", require(script.Controllers.MenuController))
register("MountController", require(script.Controllers.MountController))
register("PetController", require(script.Controllers.PetController))
register("GachaController", require(script.Controllers.GachaController))
register("LobbyController", require(script.Controllers.LobbyController))
register("BattleController", require(script.Controllers.BattleController))
register("ShopController", require(script.Controllers.ShopController))
register("MissionsController", require(script.Controllers.MissionsController))
register("GuideController", require(script.Controllers.GuideController))
register("BaseController", require(script.Controllers.BaseController))
register("SettingsController", require(script.Controllers.SettingsController))
register("SprintController", require(script.Controllers.SprintController))
register("GrappleController", require(script.Controllers.GrappleController))
register("CaptureController", require(script.Controllers.CaptureController))
register("MonsterVisualsController", require(script.Controllers.MonsterVisualsController))
register("CaptureSceneController", require(script.Controllers.CaptureSceneController))
register("EnemyVisualsController", require(script.Controllers.EnemyVisualsController))
register("MonsterInspectController", require(script.Controllers.MonsterInspectController))
register("HubDecorController", require(script.Controllers.HubDecorController))
register("ParkourController", require(script.Controllers.ParkourController))
register("PromptController", require(script.Controllers.PromptController))
register("SkyController", require(script.Controllers.SkyController))
register("AdminController", require(script.Controllers.AdminController))
register("ThanksController", require(script.Controllers.ThanksController))
register("DebugController", require(script.Controllers.DebugController)) -- actif dans Studio uniquement

for _, name in order do
	controllers[name].init()
end
for _, name in order do
	task.spawn(controllers[name].start)
end

print(`[Client] {#order} contrôleur(s) démarré(s)`)
