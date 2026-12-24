--!strict
-- PetService : familiers possédés, familier actif et son bonus. Le client demande seulement lequel activer.
-- Le familier actif est répliqué en attribut (EquippedPet) : chaque client affiche ceux de tous les joueurs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local DataService = require(script.Parent.DataService)
local PetConfig = require(ReplicatedStorage.Shared.Config.PetConfig)
local PetLogic = require(ReplicatedStorage.Shared.Modules.PetLogic)
local PetModelBuilder = require(script.Parent.Parent.World.PetModelBuilder)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local PetService = {}

local limiter = RateLimiter.new(4, 6)
local progressUpdated: RemoteEvent

local function publish(player: Player, data: Types.PlayerData)
	local active = PetLogic.active(data.pets, data.equippedPet)
	local equipped = if active then active.id else ""
	player:SetAttribute(Constants.ATTRIBUTES.EQUIPPED_PET, equipped)
	progressUpdated:FireClient(player, "Pets", { owned = data.pets, equipped = equipped })
end

function PetService.refresh(player: Player)
	local data = DataService.get(player)
	if data then
		publish(player, data)
	end
end

function PetService.owns(player: Player, petId: string): boolean
	local data = DataService.get(player)
	return data ~= nil and data.pets[petId] == true
end

-- Ajoute un familier (Invocation, échange) sans l'envoyer au joueur : appeler refresh ensuite. Renvoie vrai s'il est
-- nouveau ; en double, le joueur reçoit duplicateFragments. Le tout premier familier devient actif.
function PetService.add(player: Player, petId: string, duplicateFragments: number): boolean
	local data = DataService.get(player)
	if data == nil or PetConfig.PETS[petId] == nil then
		return false
	end
	local isNew = not data.pets[petId]
	if isNew then
		if next(data.pets) == nil then
			data.equippedPet = petId
		end
		data.pets[petId] = true
	else
		data.fragments += math.max(0, math.floor(duplicateFragments))
	end
	DataService.markDirty(player)
	return isNew
end

-- Gain d'une capture après le bonus du familier actif.
function PetService.applyBonus(player: Player, kind: PetConfig.BonusKind, amount: number): number
	local data = DataService.get(player)
	return if data then PetLogic.apply(amount, PetLogic.bonus(data.pets, data.equippedPet, kind)) else amount
end

-- petId = "" : ranger le familier
local function onEquip(player: Player, petId: unknown)
	if not limiter:allow(player) or typeof(petId) ~= "string" or #petId > 32 then
		return
	end
	local data = DataService.get(player)
	if data == nil or (petId ~= "" and PetLogic.active(data.pets, petId) == nil) then
		return
	end
	if data.equippedPet ~= petId then
		data.equippedPet = petId
		DataService.markDirty(player)
		publish(player, data)
	end
end

function PetService.init()
	progressUpdated = Remotes.getEvent("ProgressUpdated")
end

function PetService.start()
	PetModelBuilder.publishAll()
	Remotes.getEvent("RequestEquipPet").OnServerEvent:Connect(onEquip)
	DataService.onLoaded(publish)
	Players.PlayerRemoving:Connect(function(player)
		limiter:remove(player)
	end)
end

return PetService
