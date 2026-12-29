--!strict
-- InventoryService : grappins possédés, grappin équipé, améliorations (payées en pièces).
-- Le client ne fait que DEMANDER (équiper, améliorer) ; le serveur vérifie possession, niveau et solde.
-- Le grappin équipé est répliqué en attributs (EquippedGrapple, GrappleLevel) lus par GrappleService.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)
local Types = require(ReplicatedStorage.Shared.Types)

local InventoryService = {}

-- Amélioration réussie (joueur, id du grappin, nouveau niveau) : missions quotidiennes
InventoryService.Upgraded = Signal.new() :: Signal.Signal<Player, string, number>

local progressUpdated: RemoteEvent
local progressEvent: RemoteEvent
local requestLimiter = RateLimiter.new(4, 6)

local function publish(player: Player, data: Types.PlayerData)
	local equipped = data.grapples[data.equippedGrapple]
	if equipped == nil or GrappleConfig.GRAPPLES[data.equippedGrapple] == nil then
		-- Grappin équipé inconnu (config modifiée) : retour au grappin de départ
		data.equippedGrapple = GrappleConfig.DEFAULT_GRAPPLE
		data.grapples[GrappleConfig.DEFAULT_GRAPPLE] = data.grapples[GrappleConfig.DEFAULT_GRAPPLE] or { level = 1 }
		equipped = data.grapples[GrappleConfig.DEFAULT_GRAPPLE]
	end
	player:SetAttribute(Constants.ATTRIBUTES.EQUIPPED_GRAPPLE, data.equippedGrapple)
	player:SetAttribute(Constants.ATTRIBUTES.GRAPPLE_LEVEL, equipped.level)
	progressUpdated:FireClient(player, "Inventory", {
		grapples = data.grapples,
		equipped = data.equippedGrapple,
	})
end

local function isKnownGrapple(id: unknown): boolean
	return typeof(id) == "string" and #id <= 32 and GrappleConfig.GRAPPLES[id] ~= nil
end

local function onEquip(player: Player, grappleId: unknown)
	if not requestLimiter:allow(player) or not isKnownGrapple(grappleId) then
		return
	end
	local data = DataService.get(player)
	local id = grappleId :: string
	if data == nil or data.grapples[id] == nil then
		return
	end
	-- Changer de grappin casserait la corde en pleine capture
	if player:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) == true then
		progressEvent:FireClient(player, "Notice", "Finish your capture first.", "Denied")
		return
	end
	data.equippedGrapple = id
	DataService.markDirty(player)
	publish(player, data)
end

local function onUpgrade(player: Player, grappleId: unknown)
	if not requestLimiter:allow(player) or not isKnownGrapple(grappleId) then
		return
	end
	local data = DataService.get(player)
	local id = grappleId :: string
	local owned = if data then data.grapples[id] else nil
	if data == nil or owned == nil then
		return
	end
	local cost = GrappleConfig.getUpgradeCost(id, owned.level)
	if cost == nil then
		return -- niveau maximum
	end
	local name = GrappleConfig.GRAPPLES[id].displayName
	if not CurrencyService.spend(player, cost, `GrappleUpgrade_{id}`, `Upgrade: {name}`) then
		progressEvent:FireClient(player, "Notice", "Not enough Coins for this upgrade.", "Denied")
		return
	end
	owned.level += 1
	DataService.markDirty(player)
	publish(player, data)
	progressEvent:FireClient(player, "Upgraded", id, owned.level)
	InventoryService.Upgraded:Fire(player, id, owned.level)
end

-- Ajoute un grappin acheté et l'équipe tout de suite (rien ne change s'il est déjà possédé).
-- Renvoie vrai s'il est équipé : jamais en pleine capture, changer de grappin casserait la corde.
function InventoryService.addGrapple(player: Player, grappleId: string): boolean
	local data = DataService.get(player)
	if data == nil or GrappleConfig.GRAPPLES[grappleId] == nil or data.grapples[grappleId] then
		return false
	end
	data.grapples[grappleId] = { level = 1 }
	local canEquip = player:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) ~= true
	if canEquip then
		data.equippedGrapple = grappleId
	end
	DataService.markDirty(player)
	publish(player, data)
	return canEquip
end

function InventoryService.init()
	progressUpdated = Remotes.getEvent("ProgressUpdated")
	progressEvent = Remotes.getEvent("ProgressEvent")
end

function InventoryService.start()
	Remotes.getEvent("RequestEquipGrapple").OnServerEvent:Connect(onEquip)
	Remotes.getEvent("RequestUpgradeGrapple").OnServerEvent:Connect(onUpgrade)
	DataService.onLoaded(publish)
	Players.PlayerRemoving:Connect(function(player)
		requestLimiter:remove(player)
	end)
end

return InventoryService
