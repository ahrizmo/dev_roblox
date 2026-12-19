--!strict
-- LobbyService : le camp des chasseurs (lobby de spawn).
-- - Construit le camp (LobbyBuilder) : les joueurs y apparaissent (SpawnLocation).
-- - Portails : voyage vers une zone (débloquée ; sinon le portail propose le déblocage), retour au camp.
--   Tout est décidé ici, à partir des ProximityPrompt déclenchés côté serveur (aucun remote client).
-- - Zone sûre : attribut InLobby (écrit par le serveur), grappin rangé ; GrappleService refuse les tirs.
-- - Tableau des meilleurs du serveur (captures totales, meilleure série), mis à jour régulièrement.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Constants = require(ReplicatedStorage.Shared.Constants)
local DataService = require(script.Parent.DataService)
local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local LobbyBuilder = require(script.Parent.Parent.World.LobbyBuilder)
local LobbyConfig = require(ReplicatedStorage.Shared.Config.LobbyConfig)
local MapMode = require(script.Parent.Parent.World.MapMode)
local SecurityService = require(script.Parent.SecurityService)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)
local ZoneService = require(script.Parent.ZoneService)

local SAFE_CHECK_INTERVAL = 0.3

local LobbyService = {}

local lastTravel: { [Player]: number } = {}
local board: LobbyBuilder.Leaderboard? = nil

local function getRoot(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function canTravel(player: Player): boolean
	if player:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) == true then
		return false -- pas de voyage en plein mini-jeu
	end
	local now = os.clock()
	if now - (lastTravel[player] or -math.huge) < LobbyConfig.TRAVEL_COOLDOWN then
		return false
	end
	lastTravel[player] = now
	return true
end

local function teleport(player: Player, position: Vector3, lookAt: Vector3)
	local character = player.Character
	local root = getRoot(player)
	if character == nil or root == nil then
		return
	end
	local target = position + Vector3.new(0, 3, 0)
	SecurityService.allowTeleport(player)
	root.AssemblyLinearVelocity = Vector3.zero
	character:PivotTo(CFrame.lookAt(target, Vector3.new(lookAt.X, target.Y, lookAt.Z)))
end

local PORTAL_REACH = 20 -- distance max au portail déclenché (portée du prompt + tolérance de latence)

local function travelToZone(player: Player, zoneId: unknown, portal: Instance?)
	if typeof(zoneId) ~= "string" then
		return
	end
	local zone = ZoneConfig.get(zoneId)
	local root = getRoot(player)
	-- Le joueur doit être près du portail qu'il a déclenché (pas seulement dans le camp)
	if
		root == nil
		or portal == nil
		or not portal:IsA("BasePart")
		or (root.Position - portal.Position).Magnitude > PORTAL_REACH
	then
		return
	end
	-- Le prompt n'est déclenchable que de près, mais on revérifie : le joueur doit être dans le camp
	if zone == nil or root == nil or not LobbyConfig.isInside(root.Position) or not canTravel(player) then
		return
	end
	-- Zone verrouillée : le portail tente le déblocage (mêmes conditions que le panneau de la zone)
	if not ZoneService.tryUnlock(player, zone) then
		return
	end
	local arrival = LobbyConfig.getZoneEntry(zone)
	teleport(player, arrival, zone.center)
end

local function returnToCamp(player: Player)
	local root = getRoot(player)
	if root == nil or LobbyConfig.isInside(root.Position) or not canTravel(player) then
		return
	end
	-- Le joueur doit être près d'un portail de retour (prompt de portée limitée, revérifié ici)
	local nearPortal = false
	for _, zone in ZoneConfig.ZONES do
		local _, portal = LobbyConfig.getZoneEntry(zone)
		if (root.Position - portal).Magnitude < PORTAL_REACH then
			nearPortal = true
			break
		end
	end
	if not nearPortal then
		return
	end
	local spawnPoint = LobbyConfig.CENTER + LobbyConfig.SPAWN_OFFSET
	teleport(player, spawnPoint, LobbyConfig.CENTER - Vector3.new(0, 0, LobbyConfig.RADIUS))
end

local function onPromptTriggered(prompt: ProximityPrompt, player: Player)
	local action = prompt:GetAttribute(Constants.LOBBY_ACTION)
	if action == "Portal" then
		travelToZone(player, prompt:GetAttribute(Constants.TARGET_ATTRIBUTES.ZONE_ID), prompt.Parent)
	elseif action == "Return" then
		returnToCamp(player)
	end
	-- "Gacha" : ouvre seulement la fenêtre côté client (le tirage passe par GachaService)
end

-- Zone sûre : attribut InLobby + grappin rangé dans le sac tant que le joueur est dans le camp.
local function updateSafeZone()
	for _, player in Players:GetPlayers() do
		local root = getRoot(player)
		local inside = root ~= nil and MapMode.isInSafeZone(root.Position)
		if player:GetAttribute(Constants.ATTRIBUTES.IN_LOBBY) ~= inside then
			player:SetAttribute(Constants.ATTRIBUTES.IN_LOBBY, inside)
		end
		local character = player.Character
		if inside and character and character:FindFirstChild(GrappleConfig.TOOL_NAME) then
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				humanoid:UnequipTools()
			end
		end
	end
end

type Row = { name: string, captures: number, streak: number }

local function formatColumn(rows: { Row }, valueOf: (Row) -> number): string
	table.sort(rows, function(a: Row, b: Row)
		if valueOf(a) ~= valueOf(b) then
			return valueOf(a) > valueOf(b)
		end
		return a.name < b.name
	end)
	local lines = {}
	for rank = 1, math.min(#rows, LobbyConfig.LEADERBOARD_SIZE) do
		local row = rows[rank]
		table.insert(lines, `{rank}. {row.name} — {valueOf(row)}`)
	end
	return if #lines > 0 then table.concat(lines, "\n") else "Aucun chasseur pour l'instant"
end

local function refreshBoard()
	local labels = board
	if labels == nil then
		return
	end
	local rows: { Row } = {}
	for _, player in Players:GetPlayers() do
		local data = DataService.get(player)
		if data then
			-- DisplayName : déjà modéré par Roblox (aucun texte libre saisi dans le jeu)
			table.insert(rows, { name = player.DisplayName, captures = data.totalCaptures, streak = data.bestStreak })
		end
	end
	labels.captures.Text = formatColumn(rows, function(row: Row): number
		return row.captures
	end)
	labels.streak.Text = formatColumn(rows, function(row: Row): number
		return row.streak
	end)
end

function LobbyService.init()
	-- Nouvelle map (Workspace.Map, construite à la main) : l'ancien camp n'est pas construit (même emplacement) ;
	-- seuls les SpawnLocation rangés dans Workspace.Map restent actifs.
	local mapFolder = MapMode.getMapFolder()
	if mapFolder == nil then
		board = LobbyBuilder.build()
	else
		print("[LobbyService] Nouvelle map détectée (Workspace.Map) : ancien camp non construit")
		MapMode.removeLegacyGround()
	end
	-- Une place peut contenir un SpawnLocation du modèle de départ de Studio : on le désactive (sans le supprimer)
	-- pour que tout le monde apparaisse au camp (ou au spawn de la nouvelle map).
	local keptSpawns = 0
	for _, instance in Workspace:GetDescendants() do
		if instance:IsA("SpawnLocation") then
			local kept = if mapFolder then instance:IsDescendantOf(mapFolder) else instance.Name == "CampSpawn"
			if kept then
				keptSpawns += if instance.Enabled then 1 else 0
			elseif instance.Enabled then
				instance.Enabled = false
				warn(`[LobbyService] SpawnLocation désactivé (hors du spawn du jeu) : {instance:GetFullName()}`)
			end
		end
	end
	if mapFolder and keptSpawns == 0 then
		warn("[LobbyService] Aucun SpawnLocation actif dans Workspace.Map : les joueurs apparaîtront au hasard")
	end
end

function LobbyService.start()
	ProximityPromptService.PromptTriggered:Connect(onPromptTriggered)
	Players.PlayerRemoving:Connect(function(player)
		lastTravel[player] = nil
		task.defer(refreshBoard)
	end)
	DataService.onLoaded(function()
		refreshBoard()
	end)
	task.spawn(function()
		while true do
			task.wait(SAFE_CHECK_INTERVAL)
			updateSafeZone()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(LobbyConfig.LEADERBOARD_REFRESH)
			refreshBoard()
		end
	end)
end

return LobbyService
