--!strict
-- MountService : montures possédées, monture choisie, et qui est en selle. Le client envoie seulement son intention
-- (« monter » / « descendre ») : le serveur décide. L'attribut RidingMount (écrit ici) donne la vitesse à SprintService et
-- permet à chaque client d'afficher les montures de tous les joueurs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local DataService = require(script.Parent.DataService)
local FeatureConfig = require(ReplicatedStorage.Shared.Config.FeatureConfig)
local MountConfig = require(ReplicatedStorage.Shared.Config.MountConfig)
local MountLogic = require(ReplicatedStorage.Shared.Modules.MountLogic)
local ParkourService = require(script.Parent.ParkourService)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTR = Constants.ATTRIBUTES
local CHECK_INTERVAL = 0.1

local MountService = {}

local limiter = RateLimiter.new(4, 6)
local wantsRide: { [Player]: boolean } = {}
local progressUpdated: RemoteEvent
local progressEvent: RemoteEvent

-- Met à jour la selle selon la demande du joueur et sa situation. La demande est gardée pendant une capture ou un
-- parcours : le joueur remonte tout seul après.
local function updateRiding(player: Player)
	local riding = ""
	local data = DataService.get(player)
	local mount = if data then MountLogic.active(data.mounts, data.equippedMount) else nil
	if mount and wantsRide[player] then
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if
			humanoid
			and MountLogic.canRide({
				wantsRide = true,
				alive = humanoid.Health > 0,
				sitting = humanoid.Sit,
				capturing = player:GetAttribute(ATTR.IS_CAPTURING) == true,
				onParkour = ParkourService.isOnCourse(player),
			})
		then
			riding = mount.id
		end
	end
	player:SetAttribute(ATTR.RIDING_MOUNT, riding) -- ne réplique rien si la valeur ne change pas
end

local function publish(player: Player, data: Types.PlayerData)
	-- Montures fermées : aucune n'est choisie (ni touche, ni bouton chez le client)
	local active = if FeatureConfig.MOUNTS_OPEN then MountLogic.active(data.mounts, data.equippedMount) else nil
	local equipped = if active then active.id else ""
	player:SetAttribute(ATTR.EQUIPPED_MOUNT, equipped)
	progressUpdated:FireClient(player, "Mounts", { owned = data.mounts, equipped = equipped })
	updateRiding(player)
end

function MountService.refresh(player: Player)
	local data = DataService.get(player)
	if data then
		publish(player, data)
	end
end

function MountService.owns(player: Player, mountId: string): boolean
	local data = DataService.get(player)
	return data ~= nil and data.mounts[mountId] == true
end

-- Même contrat que PetService.add : appeler refresh ensuite. La toute première monture est choisie d'office.
function MountService.add(player: Player, mountId: string): (boolean, number)
	local data = DataService.get(player)
	if data == nil or MountConfig.MOUNTS[mountId] == nil then
		return false, 0
	end
	local isNew = not data.mounts[mountId]
	if isNew then
		if next(data.mounts) == nil then
			data.equippedMount = mountId
		end
		data.mounts[mountId] = true
	end
	DataService.markDirty(player)
	return isNew, 0 -- pas de lien pour une monture
end

-- mountId = "" : aucune monture choisie
local function onEquip(player: Player, mountId: unknown)
	if not FeatureConfig.MOUNTS_OPEN or not limiter:allow(player) or typeof(mountId) ~= "string" or #mountId > 32 then
		return
	end
	local data = DataService.get(player)
	if data == nil or (mountId ~= "" and MountLogic.active(data.mounts, mountId) == nil) then
		return
	end
	if data.equippedMount ~= mountId then
		data.equippedMount = mountId
		if mountId == "" then
			wantsRide[player] = nil
		end
		DataService.markDirty(player)
		publish(player, data)
	end
end

local function onRide(player: Player, wants: unknown)
	if not FeatureConfig.MOUNTS_OPEN or not limiter:allow(player) or typeof(wants) ~= "boolean" then
		return
	end
	local data = DataService.get(player)
	if data == nil or MountLogic.active(data.mounts, data.equippedMount) == nil then
		return
	end
	if wants and ParkourService.isOnCourse(player) then
		progressEvent:FireClient(player, "Notice", "No mounts on a parkour!", "Denied")
		return
	end
	wantsRide[player] = if wants then true else nil
	updateRiding(player)
end

local function onPlayerAdded(player: Player)
	-- Nouveau personnage : à pied
	player.CharacterAdded:Connect(function()
		wantsRide[player] = nil
		updateRiding(player)
	end)
	player:GetAttributeChangedSignal(ATTR.IS_CAPTURING):Connect(function()
		updateRiding(player)
	end)
end

function MountService.init()
	progressUpdated = Remotes.getEvent("ProgressUpdated")
	progressEvent = Remotes.getEvent("ProgressEvent")
end

function MountService.start()
	Remotes.getEvent("RequestEquipMount").OnServerEvent:Connect(onEquip)
	Remotes.getEvent("RequestRide").OnServerEvent:Connect(onRide)
	DataService.onLoaded(publish)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		wantsRide[player] = nil
		limiter:remove(player)
	end)
	task.spawn(function()
		while true do
			task.wait(CHECK_INTERVAL)
			for player in wantsRide do
				updateRiding(player)
			end
		end
	end)
end

return MountService
