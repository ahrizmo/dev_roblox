--!strict
-- SecurityService : garde-fou de déplacement (anti-téléportation / anti-vitesse côté serveur).
-- Le personnage est simulé par le client : un exploiteur peut se déplacer instantanément, puis viser un monstre
-- « à portée ». Toutes les 0,5 s, le serveur mesure la vitesse HORIZONTALE réelle de chaque joueur ; au-delà d'une
-- limite généreuse (vitesse autorisée × marge + tolérance de latence) deux fois de suite, le joueur est ramené à
-- sa dernière position valide. Les chutes et sauts ne sont pas contrôlés (pas de faux positifs).
-- Les téléportations décidées par le serveur (portails, sortie de zone) appellent allowTeleport avant de déplacer.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SprintConfig = require(ReplicatedStorage.Shared.Config.SprintConfig)

local CHECK_INTERVAL = 0.5
local SPEED_MARGIN = 1.6 -- × la vitesse autorisée (latence, pentes, poussées physiques)
local SPEED_TOLERANCE = 10 -- studs/s en plus
local STRIKES_TO_CORRECT = 2 -- mesures fautives d'affilée avant correction

type Track = {
	lastValid: Vector3?,
	lastCheck: number,
	strikes: number,
	corrections: number,
}

local SecurityService = {}

local tracks: { [Player]: Track } = {}

local function getRoot(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") then
		return root, humanoid
	end
	return nil, humanoid
end

-- À appeler juste avant une téléportation décidée par le serveur : la prochaine mesure repart de zéro.
function SecurityService.allowTeleport(player: Player)
	local track = tracks[player]
	if track then
		track.lastValid = nil
		track.strikes = 0
	end
end

local function check(player: Player, track: Track, now: number)
	local root, humanoid = getRoot(player)
	if root == nil or humanoid == nil or humanoid.Health <= 0 then
		track.lastValid = nil
		return
	end
	local position = root.Position
	local lastValid = track.lastValid
	local dt = now - track.lastCheck
	track.lastCheck = now
	if lastValid == nil or dt <= 0 then
		track.lastValid = position
		return
	end
	local horizontal = Vector3.new(position.X - lastValid.X, 0, position.Z - lastValid.Z).Magnitude
	-- WalkSpeed lu côté serveur (écrit par SprintService) : un exploiteur ne peut pas le modifier ici
	local allowed = math.max(humanoid.WalkSpeed, SprintConfig.SPRINT_SPEED) * SPEED_MARGIN + SPEED_TOLERANCE
	if horizontal / dt > allowed then
		track.strikes += 1
		if track.strikes >= STRIKES_TO_CORRECT then
			track.strikes = 0
			track.corrections += 1
			warn(
				`[SecurityService] {player.Name} : déplacement impossible ({math.floor(horizontal / dt)} studs/s), position corrigée`
			)
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = CFrame.new(lastValid) * root.CFrame.Rotation
		end
		return -- la dernière position valide reste celle d'avant
	end
	track.strikes = 0
	track.lastValid = position
end

local function addPlayer(player: Player)
	local track: Track = { lastValid = nil, lastCheck = os.clock(), strikes = 0, corrections = 0 }
	tracks[player] = track
	player.CharacterAdded:Connect(function()
		track.lastValid = nil -- apparition : nouvelle position de référence
		track.strikes = 0
	end)
end

function SecurityService.init() end

function SecurityService.start()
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
