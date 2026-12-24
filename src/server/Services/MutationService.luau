--!strict
-- MutationService : mutations capturées par espèce et mutation active choisie par le joueur.
-- - Le tirage est fait à l'apparition du monstre par MonsterService (attribut Mutation du Model).
-- - Capture d'un monstre muté : ajoutée à la collection ; la toute première d'une espèce devient active.
-- - RequestSetMutation(monsterId, mutationId) : le joueur choisit parmi celles qu'il POSSÈDE ("" = aucune).
-- Règles pures : Modules/MutationLogic.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local DataService = require(script.Parent.DataService)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local MutationConfig = require(ReplicatedStorage.Shared.Config.MutationConfig)
local MutationLogic = require(ReplicatedStorage.Shared.Modules.MutationLogic)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)
local Types = require(ReplicatedStorage.Shared.Types)

local MAX_ID_LENGTH = 32

local MutationService = {}

-- Mutation active d'une espèce changée (joueur, espèce) : le champ de bataille met à jour le monstre posé
MutationService.ActiveChanged = Signal.new() :: Signal.Signal<Player, string>

local limiter = RateLimiter.new(4, 6)
local progressUpdated: RemoteEvent
local progressEvent: RemoteEvent

local function publish(player: Player, data: Types.PlayerData)
	progressUpdated:FireClient(player, "Mutations", { owned = data.mutations, active = data.activeMutations })
end

-- Mutation active d'une espèce pour ce joueur ("" = aucune)
function MutationService.active(player: Player, monsterId: string): string
	local data = DataService.get(player)
	return if data then MutationLogic.active(data.mutations, data.activeMutations, monsterId) else ""
end

-- Mutations actives de toutes les espèces (affichage du champ de bataille)
function MutationService.activeAll(player: Player): { [string]: string }
	local result = {}
	local data = DataService.get(player)
	if data then
		for monsterId in data.activeMutations do
			local id = MutationLogic.active(data.mutations, data.activeMutations, monsterId)
			if id ~= "" then
				result[monsterId] = id
			end
		end
	end
	return result
end

-- Enregistre la mutation d'un monstre capturé (appelé par RewardService). Renvoie vrai si elle est nouvelle sur cette espèce.
function MutationService.record(player: Player, target: Model): boolean
	local data = DataService.get(player)
	local monsterId = target:GetAttribute(Constants.TARGET_ATTRIBUTES.MONSTER_ID)
	local mutation = target:GetAttribute(Constants.TARGET_ATTRIBUTES.MUTATION)
	if data == nil or typeof(monsterId) ~= "string" or typeof(mutation) ~= "string" then
		return false
	end
	if MonsterConfig.get(monsterId) == nil or MutationLogic.get(mutation) == nil then
		return false -- monstre normal
	end
	local isNew, first = MutationLogic.record(data.mutations, monsterId, mutation)
	if first then
		data.activeMutations[monsterId] = mutation
	end
	DataService.markDirty(player)
	publish(player, data)
	if isNew then
		progressEvent:FireClient(player, "MutationFound", monsterId, mutation)
	end
	if first then
		MutationService.ActiveChanged:Fire(player, monsterId)
	end
	return isNew
end

local function onSetMutation(player: Player, monsterId: unknown, mutation: unknown)
	if not limiter:allow(player) then
		return
	end
	if typeof(monsterId) ~= "string" or #monsterId > MAX_ID_LENGTH or MonsterConfig.get(monsterId) == nil then
		return
	end
	if typeof(mutation) ~= "string" or #mutation > MAX_ID_LENGTH then
		return
	end
	local data = DataService.get(player)
	if data == nil then
		return
	end
	if mutation ~= "" and not MutationLogic.owns(data.mutations, monsterId, mutation) then
		return
	end
	if MutationLogic.active(data.mutations, data.activeMutations, monsterId) == mutation then
		return
	end
	data.activeMutations[monsterId] = if mutation ~= "" then mutation else nil
	DataService.markDirty(player)
	publish(player, data)
	MutationService.ActiveChanged:Fire(player, monsterId)
end

-- Menu Test (DebugCheatsService, Studio uniquement) : toutes les mutations des espèces déjà capturées
function MutationService.debugGrantAll(player: Player)
	local data = DataService.get(player)
	if data == nil then
		return
	end
	for monsterId in data.bestiary do
		for _, def in MutationConfig.MUTATIONS do
			MutationLogic.record(data.mutations, monsterId, def.id)
		end
	end
	DataService.markDirty(player)
	publish(player, data)
end

function MutationService.init()
	progressUpdated = Remotes.getEvent("ProgressUpdated")
	progressEvent = Remotes.getEvent("ProgressEvent")
end

function MutationService.start()
	Remotes.getEvent("RequestSetMutation").OnServerEvent:Connect(onSetMutation)
	DataService.onLoaded(publish)
	Players.PlayerRemoving:Connect(function(player)
		limiter:remove(player)
	end)
end

return MutationService
