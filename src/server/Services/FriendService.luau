--!strict
-- FriendService : nombre d'amis Roblox de chaque joueur présents sur ce serveur (attribut FriendCount), et bonus de capture
-- qui en découle (EconomyConfig.getFriendBonus). Aucun remote client : l'amitié est demandée à Roblox par le serveur.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Constants = require(ReplicatedStorage.Shared.Constants)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local PetLogic = require(ReplicatedStorage.Shared.Modules.PetLogic)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local REFRESH = 120 -- s : nouvelle amitié pendant la partie, ou demande qui avait échoué

local FriendService = {}

local friends: { [Player]: { [Player]: boolean } } = {} -- joueurs chargés seulement
local simulated: { [Player]: number } = {} -- menu Test (Studio) : amis simulés
local progressEvent: RemoteEvent

local function countOf(player: Player): number
	local count = simulated[player] or 0
	for _ in friends[player] or {} do
		count += 1
	end
	return count
end

local function publish(player: Player)
	player:SetAttribute(Constants.ATTRIBUTES.FRIEND_COUNT, countOf(player))
end

local function announce(player: Player, name: string)
	local percent = math.round(EconomyConfig.getFriendBonus(countOf(player)) * 100)
	progressEvent:FireClient(player, "Notice", `:friends: {name} is playing with you: +{percent}% Coins and EXP!`)
end

-- Vérifie un couple de joueurs. Demande en échec : rien ne change, la prochaine vérification réessaiera.
local function checkPair(a: Player, b: Player)
	local ok, areFriends = pcall(function()
		return a:IsFriendsWithAsync(b.UserId)
	end)
	-- L'appel a pu durer : l'un des deux est peut-être parti
	local friendsOfA, friendsOfB = friends[a], friends[b]
	if not ok or friendsOfA == nil or friendsOfB == nil then
		return
	end
	local known = friendsOfA[b] == true
	if areFriends == known then
		return
	end
	friendsOfA[b] = if areFriends then true else nil
	friendsOfB[a] = if areFriends then true else nil
	publish(a)
	publish(b)
	if areFriends then
		announce(a, b.DisplayName)
		announce(b, a.DisplayName)
	end
end

local function onPlayerAdded(player: Player)
	-- Attend la fin du chargement : le message ne doit pas passer derrière l'écran de chargement
	while player.Parent and player:GetAttribute(Constants.ATTRIBUTES.DATA_LOADED) ~= true do
		task.wait(0.5)
	end
	if player.Parent == nil or friends[player] then
		return
	end
	friends[player] = {}
	publish(player)
	for _, other in Players:GetPlayers() do
		if other ~= player and friends[other] then
			checkPair(player, other)
		end
	end
end

local function onPlayerRemoving(player: Player)
	friends[player] = nil
	simulated[player] = nil
	for other, list in friends do
		if list[player] then
			list[player] = nil
			publish(other)
		end
	end
end

-- Bonus actuel du joueur (0,1 = +10 %)
function FriendService.getBonus(player: Player): number
	return EconomyConfig.getFriendBonus(countOf(player))
end

-- Gain entier après bonus
function FriendService.applyBonus(player: Player, amount: number): number
	return PetLogic.apply(amount, FriendService.getBonus(player))
end

-- Menu Test (Studio) : 0 -> 1 -> 2 -> 3 -> 4 amis simulés, puis 0
function FriendService.debugCycle(player: Player)
	if not RunService:IsStudio() or friends[player] == nil then
		return
	end
	simulated[player] = ((simulated[player] or 0) + 1) % 5
	publish(player)
	if simulated[player] > 0 then
		announce(player, `Ami {simulated[player]}`)
	end
end

function FriendService.init()
	progressEvent = Remotes.getEvent("ProgressEvent")
end

function FriendService.start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	while true do
		task.wait(REFRESH)
		local list = Players:GetPlayers()
		for i, a in list do
			for j = i + 1, #list do
				if friends[a] and friends[list[j]] then
					checkPair(a, list[j])
				end
			end
		end
	end
end

return FriendService
