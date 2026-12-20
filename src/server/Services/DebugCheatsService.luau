--!strict
-- DebugCheatsService : outils de test, DANS STUDIO UNIQUEMENT (pièces, Étoiles, captures, zones, tirage gratuit,
-- apparition d'un monstre au choix).
-- En jeu publié, RunService:IsStudio() est faux : toute demande est ignorée (et le menu n'est pas créé).
-- Attention : avec « Studio Access to API Services », Studio utilise le VRAI DataStore de l'expérience :
-- ces bonus sont alors sauvegardés dans ta vraie progression.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local GachaService = require(script.Parent.GachaService)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local MonsterService = require(script.Parent.MonsterService)
local PremiumGachaService = require(script.Parent.PremiumGachaService)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SecurityService = require(script.Parent.SecurityService)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)
local ZoneService = require(script.Parent.ZoneService)

local DebugCheatsService = {}

local AREAS_FOLDER = "_DebugSpawnAreas"

-- Affiche / masque les aires d'apparition des monstres (disques ou rectangles translucides au ras du sol),
-- visibles par tous les joueurs du test. Aucune collision, ignorées par les raycasts (grappin, ligne de vue).
local function toggleAreas()
	local existing = Workspace:FindFirstChild(AREAS_FOLDER)
	if existing then
		existing:Destroy()
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = AREAS_FOLDER
	for _, area in MonsterService.getAreas() do
		local part = Instance.new("Part")
		part.Name = `{area.zoneId}_{area.id}`
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = Enum.Material.Neon
		part.Color = Color3.fromRGB(255, 80, 200)
		part.Transparency = 0.6
		if area.shape == "Disc" then
			part.Shape = Enum.PartType.Cylinder
			part.Size = Vector3.new(0.2, area.radius * 2, area.radius * 2)
			-- l'axe d'un cylindre est son X local : on le couche pour en faire un disque horizontal
			part.CFrame = CFrame.new(area.center + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90))
		else
			part.Size = Vector3.new(area.size.X, 0.2, area.size.Y)
			part.CFrame = CFrame.new(area.center + Vector3.new(0, 0.15, 0))
		end
		part.Parent = folder
	end
	folder.Parent = Workspace
end

-- Téléporte le joueur sur une aire (argument « ZoneId/AireId ») : à mi-rayon, du côté du hub (le centre d'une île
-- peut être occupé, ex. le tronc de l'Arbre-mère et sa zone secrète).
local function goToArea(player: Player, key: string): string
	for _, area in MonsterService.getAreas() do
		if `{area.zoneId}/{area.id}` == key then
			local character = player.Character
			if character == nil then
				return "personnage introuvable"
			end
			SecurityService.allowTeleport(player)
			local toHub = Vector3.new(-area.center.X, 0, -area.center.Z)
			local offset = if area.shape == "Disc" and toHub.Magnitude > 1
				then toHub.Unit * area.radius * 0.5
				else Vector3.zero
			local spot = area.center + offset
			character:PivotTo(CFrame.lookAt(spot + Vector3.new(0, 4, 0), area.center + Vector3.new(0, 4, 0)))
			return `téléporté sur « {area.label} »`
		end
	end
	return `aire « {key} » inconnue (pas encore mesurée ou absente de cette map)`
end

local ACTIONS: { [string]: (Player) -> () } = {
	Coins = function(player)
		CurrencyService.add(player, 1000, "Test Studio")
	end,
	Stars = function(player)
		local data = DataService.get(player)
		if data then
			data.stars += 1000
			DataService.markDirty(player)
			PremiumGachaService.refresh(player)
		end
	end,
	Captures = function(player)
		local data = DataService.get(player)
		if data then
			data.totalCaptures += 10
			DataService.markDirty(player)
		end
	end,
	UnlockZones = function(player)
		local data = DataService.get(player)
		if data then
			for id in ZoneConfig.ZONES do
				data.unlockedZones[id] = true
			end
			DataService.markDirty(player)
			ZoneService.refresh(player)
		end
	end,
	FreeSpin = function(player)
		local data = DataService.get(player)
		if data then
			data.freeSpinAt = 0
			DataService.markDirty(player)
			GachaService.refresh(player)
		end
	end,
}

local function onGrant(player: Player, action: unknown, argument: unknown)
	if not RunService:IsStudio() or typeof(action) ~= "string" then
		return
	end
	if action == "SpawnMonster" then
		local def = if typeof(argument) == "string" and #argument <= 32 then MonsterConfig.get(argument) else nil
		if def then
			print(`[DebugCheats] {player.Name} : {MonsterService.debugSpawn(player, def)}`)
		end
		return
	end
	if action == "ToggleAreas" then
		toggleAreas()
		print(`[DebugCheats] {player.Name} : affichage des aires d'apparition`)
		return
	end
	if action == "GoToArea" then
		if typeof(argument) == "string" and #argument <= 64 then
			print(`[DebugCheats] {player.Name} : {goToArea(player, argument)}`)
		end
		return
	end
	local handler = ACTIONS[action]
	if handler then
		handler(player)
		print(`[DebugCheats] {player.Name} : {action}`)
	end
end

function DebugCheatsService.init() end

function DebugCheatsService.start()
	if RunService:IsStudio() then
		Remotes.getEvent("DebugGrant").OnServerEvent:Connect(onGrant)
	end
end

return DebugCheatsService
