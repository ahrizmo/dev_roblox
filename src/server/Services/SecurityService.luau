--!strict
-- SecurityService : garde-fou de déplacement (anti-téléportation / anti-vitesse côté serveur).
-- Le personnage est simulé par le client : un exploiteur peut se déplacer instantanément, puis viser un monstre
-- « à portée ». Toutes les 0,5 s, le serveur mesure la vitesse HORIZONTALE réelle de chaque joueur ; au-delà d'une
-- limite généreuse (vitesse autorisée × marge + tolérance de latence) deux fois de suite, le joueur est ramené à
-- sa dernière position valide. Les chutes et sauts ne sont pas contrôlés (pas de faux positifs).
-- Les téléportations décidées par le serveur (portails, sortie de zone) appellent allowTeleport avant de déplacer,
-- avec leur destination. Règles pures : Modules/MoveGuard.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local MoveGuard = require(ReplicatedStorage.Shared.Modules.MoveGuard)
local SprintConfig = require(ReplicatedStorage.Shared.Config.SprintConfig)

local CHECK_INTERVAL = 0.5
local SPEED_MARGIN = 1.6 -- × la vitesse autorisée (latence, pentes, poussées physiques)
local SPEED_TOLERANCE = 10 -- studs/s en plus

local SecurityService = {}

local tracks: { [Player]: MoveGuard.Track } = {}
local spawns: { SpawnLocation } = {}

local function toPoint(position: Vector3): MoveGuard.Point
	return { x = position.X, y = position.Y, z = position.Z }
end

local function getRoot(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") then
		return root, humanoid
	end
	return nil, humanoid
end

-- À appeler juste avant une téléportation décidée par le serveur, avec le point d'arrivée : la prochaine mesure part de là.
function SecurityService.allowTeleport(player: Player, destination: Vector3)
	local track = tracks[player]
	if track then
		MoveGuard.expect(track, toPoint(destination))
	end
end

-- Point d'apparition actif le plus proche (nil si la map n'en a aucun)
local function nearestSpawn(position: Vector3): MoveGuard.Point?
	local best: MoveGuard.Point? = nil
	local bestDistance = math.huge
	for _, spawnLocation in spawns do
		local distance = (spawnLocation.Position - position).Magnitude
		if spawnLocation.Enabled and distance < bestDistance then
			bestDistance = distance
			best = toPoint(spawnLocation.Position + Vector3.new(0, spawnLocation.Size.Y / 2 + 3, 0))
		end
	end
	return best
end

local function check(player: Player, track: MoveGuard.Track, now: number)
	local root, humanoid = getRoot(player)
	if root == nil or humanoid == nil or humanoid.Health <= 0 then
		MoveGuard.forget(track)
		return
	end
	-- WalkSpeed lu côté serveur (écrit par SprintService) : un exploiteur ne peut pas le modifier ici
	local allowed = math.max(humanoid.WalkSpeed, SprintConfig.SPRINT_SPEED) * SPEED_MARGIN + SPEED_TOLERANCE
	local spawnPoint = if track.valid == nil then nearestSpawn(root.Position) else nil
	local back = MoveGuard.step(track, toPoint(root.Position), allowed, now, spawnPoint)
	if back then
		warn(`[SecurityService] {player.Name} : déplacement impossible, position corrigée`)
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = CFrame.new(back.x, back.y, back.z) * root.CFrame.Rotation
	end
end

local function addPlayer(player: Player)
	local track = MoveGuard.new(os.clock())
	tracks[player] = track
	player.CharacterAdded:Connect(function()
		MoveGuard.forget(track) -- apparition : la première position doit être près d'un point d'apparition
	end)
end

function SecurityService.init() end

function SecurityService.start()
	-- Après tous les init : LobbyService a déjà désactivé les points d'apparition hors du jeu
	for _, instance in Workspace:GetDescendants() do
		if instance:IsA("SpawnLocation") then
			table.insert(spawns, instance)
		end
	end
	Players.PlayerAdded:Connect(addPlayer)
	for _, player in Players:GetPlayers() do
		addPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		tracks[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(CHECK_INTERVAL)
			local now = os.clock()
			for player, track in tracks do
				check(player, track, now)
			end
		end
	end)
end

return SecurityService
