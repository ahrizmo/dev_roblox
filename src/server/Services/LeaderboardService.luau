--!strict
-- LeaderboardService : classements mondiaux (tous les serveurs), un OrderedDataStore par statistique.
-- Écriture : à l'arrivée, toutes les 2 minutes si la valeur a changé, et au départ. Lecture : toutes les 2 minutes.
-- Aucun remote : LobbyService affiche le résultat sur les panneaux du hub.
-- Studio lit le vrai classement mais n'y écrit JAMAIS : les gains du menu Test le fausseraient pour tout le monde.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserService = game:GetService("UserService")

local DataService = require(script.Parent.DataService)
local LeaderboardConfig = require(ReplicatedStorage.Shared.Config.LeaderboardConfig)
local LeaderboardLogic = require(ReplicatedStorage.Shared.Modules.LeaderboardLogic)
local Types = require(ReplicatedStorage.Shared.Types)

type Stat = LeaderboardConfig.Stat
type Tracked = {
	data: Types.PlayerData,
	written: { [string]: number }, -- dernière valeur enregistrée par statistique
}

export type Row = { userId: number, name: string, value: number }

local UNKNOWN_NAME = "Hunter" -- compte supprimé, ou nom pas encore reçu

local LeaderboardService = {}

local stores: { [string]: OrderedDataStore } = {}
local worldTop: { [string]: { LeaderboardLogic.Entry } } = {}
local names: { [number]: string } = {}
local tracked: { [Player]: Tracked } = {}
local pendingWrites = 0

local function hasBudget(kind: Enum.DataStoreRequestType): boolean
	local ok, budget = pcall(function()
		return DataStoreService:GetRequestBudgetForRequestType(kind)
	end)
	return ok and budget > 0
end

local function writeScores(userId: number, entry: Tracked)
	if RunService:IsStudio() or userId <= 0 then
		return
	end
	pendingWrites += 1
	for _, stat in LeaderboardConfig.STATS do
		local store = stores[stat]
		local value = LeaderboardLogic.valueOf(entry.data, stat)
		if store == nil or entry.written[stat] == value then
			continue
		end
		local ok, message = pcall(function()
			-- Le profil fait foi (verrou de session) : SetAsync suffit, et les pièces peuvent baisser
			store:SetAsync(tostring(userId), value)
		end)
		if ok then
			entry.written[stat] = value
		else
			warn(`[LeaderboardService] {stat} de {userId} non enregistré : {message}`)
		end
	end
	pendingWrites -= 1
end

-- Lecture d'une statistique ; en cas d'échec, la précédente est gardée
local function readStat(stat: Stat): { LeaderboardLogic.Entry }
	local previous = worldTop[stat] or {}
	local store = stores[stat]
	if store == nil or not hasBudget(Enum.DataStoreRequestType.GetSortedAsync) then
		return previous
	end
	local ok, result = pcall(function(): { any }
		return store:GetSortedAsync(false, LeaderboardConfig.FETCH_COUNT):GetCurrentPage() :: any
	end)
	if not ok then
		warn(`[LeaderboardService] classement {stat} illisible : {result}`)
		return previous
	end
	local entries: { LeaderboardLogic.Entry } = {}
	for _, item in result do
		local userId = tonumber(item.key)
		if userId and typeof(item.value) == "number" then
			table.insert(entries, { userId = userId, value = item.value })
		end
	end
	return entries
end

-- Noms affichés (déjà modérés par Roblox) des joueurs classés, en une seule demande
local function readNames(tops: { [string]: { LeaderboardLogic.Entry } })
	local missing: { number } = {}
	local asked: { [number]: boolean } = {}
	for _, entries in tops do
		for _, entry in entries do
			if entry.userId > 0 and names[entry.userId] == nil and not asked[entry.userId] then
				asked[entry.userId] = true
				table.insert(missing, entry.userId)
			end
		end
	end
	if #missing == 0 then
		return
	end
	local ok, infos = pcall(function(): { any }
		return UserService:GetUserInfosByUserIdsAsync(missing) :: any
	end)
	if not ok then
		warn(`[LeaderboardService] noms indisponibles : {infos}`)
		return
	end
	for _, info in infos do
		names[info.Id] = info.DisplayName
	end
end

-- Les `count` meilleurs du monde pour une statistique (premier d'abord)
function LeaderboardService.getTop(stat: Stat, count: number): { Row }
	local live: { [number]: number } = {}
	for player, entry in tracked do
		live[player.UserId] = LeaderboardLogic.valueOf(entry.data, stat)
	end
	local rows: { Row } = {}
	for _, entry in LeaderboardLogic.top(worldTop[stat] or {}, live, LeaderboardConfig.HIDDEN_USERS, count) do
		table.insert(rows, { userId = entry.userId, name = names[entry.userId] or UNKNOWN_NAME, value = entry.value })
	end
	return rows
end

function LeaderboardService.init()
	for _, stat in LeaderboardConfig.STATS do
		local ok, result = pcall(function()
			return DataStoreService:GetOrderedDataStore(
				`{LeaderboardConfig.STORE_PREFIX}{stat}{LeaderboardConfig.STORE_SUFFIX}`
			)
		end)
		if ok then
			stores[stat] = result
		end
	end
	if next(stores) == nil then
		warn("[LeaderboardService] DataStore indisponible : classements limités aux joueurs présents")
	end
end

function LeaderboardService.start()
	DataService.onLoaded(function(player, data)
		local entry: Tracked = { data = data, written = {} }
		tracked[player] = entry
		names[player.UserId] = player.DisplayName
		writeScores(player.UserId, entry)
	end)
	Players.PlayerRemoving:Connect(function(player)
		local entry = tracked[player]
		tracked[player] = nil
		if entry then
			-- Après les autres services : une partie Infini en cours vient d'enregistrer son niveau
			task.defer(writeScores, player.UserId, entry)
		end
	end)
	task.spawn(function()
		while true do
			local tops: { [string]: { LeaderboardLogic.Entry } } = {}
			for _, stat in LeaderboardConfig.STATS do
				tops[stat] = readStat(stat)
			end
			-- Noms d'abord : le podium écrit le nom une seule fois, en posant l'avatar
			readNames(tops)
			worldTop = tops
			task.wait(LeaderboardConfig.WORLD_REFRESH)
			for player, entry in table.clone(tracked) do
				task.spawn(writeScores, player.UserId, entry)
			end
		end
	end)
	game:BindToClose(function()
		for player, entry in table.clone(tracked) do
			tracked[player] = nil
			task.spawn(writeScores, player.UserId, entry)
		end
		local deadline = os.clock() + LeaderboardConfig.SHUTDOWN_WAIT
		task.wait() -- départs différés
		while pendingWrites > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return LeaderboardService
