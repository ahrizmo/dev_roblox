--!strict
-- GrappleStoreService : achat des grappins en pièces ou en fragments (Magasin de grappins), un par zone, sans hasard.
-- Le client n'envoie que l'identifiant voulu ; le serveur vérifie zone débloquée, possession et solde.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local GrappleStoreConfig = require(ReplicatedStorage.Shared.Config.GrappleStoreConfig)
local InventoryService = require(script.Parent.InventoryService)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)
local ZoneService = require(script.Parent.ZoneService)

local GrappleStoreService = {}

local limiter = RateLimiter.new(2, 3)
local progressEvent: RemoteEvent

-- Vrai si la zone du grappin existe et est débloquée ; sinon, l'explique au joueur.
local function checkZone(player: Player, offer: GrappleStoreConfig.Offer): boolean
	-- isUnlocked répond « vrai » pour une zone inconnue : vérifier d'abord qu'elle existe
	if ZoneConfig.get(offer.zone) == nil then
		progressEvent:FireClient(player, "Notice", `{offer.zoneName} : zone bientôt disponible.`, "Denied")
		return false
	end
	if not ZoneService.isUnlocked(player, offer.zone) then
		progressEvent:FireClient(player, "Notice", `Débloque d'abord la zone {offer.zoneName}.`, "Denied")
		return false
	end
	return true
end

-- Achat en pièces, ou contre des fragments (useFragments)
local function purchase(player: Player, grappleId: unknown, useFragments: boolean)
	if not limiter:allow(player) or typeof(grappleId) ~= "string" or #grappleId > 32 then
		return
	end
	local offer = GrappleStoreConfig.getOffer(grappleId)
	local data = DataService.get(player)
	if offer == nil or data == nil then
		return
	end
	if data.grapples[grappleId] then
		progressEvent:FireClient(player, "Notice", "Tu possèdes déjà ce grappin.", "Denied")
		return
	end
	if not checkZone(player, offer) then
		return
	end
	local paid = if useFragments
		then InventoryService.spendFragments(player, offer.fragments)
		else CurrencyService.spend(player, offer.price, `Achat : {GrappleConfig.GRAPPLES[grappleId].displayName}`)
	if not paid then
		progressEvent:FireClient(
			player,
			"Notice",
			`Pas assez de {if useFragments then "fragments" else "pièces"}.`,
			"Denied"
		)
		return
	end
	InventoryService.addGrapple(player, grappleId, 0)
	progressEvent:FireClient(player, "GrappleBought", grappleId)
end

function GrappleStoreService.init()
	for _, offer in GrappleStoreConfig.OFFERS do
		assert(GrappleConfig.GRAPPLES[offer.id], `[GrappleStoreService] Grappin inconnu : {offer.id}`)
	end
	progressEvent = Remotes.getEvent("ProgressEvent")
end

function GrappleStoreService.start()
	Remotes.getEvent("RequestGrappleBuy").OnServerEvent:Connect(function(player: Player, grappleId: unknown)
		purchase(player, grappleId, false)
	end)
	Remotes.getEvent("RequestFragmentExchange").OnServerEvent:Connect(function(player: Player, grappleId: unknown)
		purchase(player, grappleId, true)
	end)
	Players.PlayerRemoving:Connect(function(player)
		limiter:remove(player)
	end)
end

return GrappleStoreService
