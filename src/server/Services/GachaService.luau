--!strict
-- GachaService : gacha GRATUIT de grappins (payé en pièces gagnées en jeu, un tirage offert par jour).
-- Tout est décidé ici : prix, tirage (RNG serveur, GachaLogic), pity, doublons -> fragments, échange de fragments.
-- Le client n'envoie que des demandes ; il affiche les probabilités calculées par la même GachaLogic.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local GachaConfig = require(ReplicatedStorage.Shared.Config.GachaConfig)
local GachaLogic = require(ReplicatedStorage.Shared.Modules.GachaLogic)
local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local InventoryService = require(script.Parent.InventoryService)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)
local Types = require(ReplicatedStorage.Shared.Types)

local GachaService = {}

-- Tirage effectué (joueur, nombre de tirages) : missions quotidiennes
GachaService.Pulled = Signal.new() :: Signal.Signal<Player, number>

local rng = Random.new()
local limiter = RateLimiter.new(2, 3)
local progressUpdated: RemoteEvent
local progressEvent: RemoteEvent
local gachaResult: RemoteEvent

local function publish(player: Player, data: Types.PlayerData)
	progressUpdated:FireClient(player, "Gacha", {
		pity = data.gachaPity,
		freeSpinAt = data.freeSpinAt,
		serverTime = os.time(), -- le client corrige l'écart d'horloge pour afficher le délai réel
	})
end

-- Renvoie l'état du gacha au joueur (après une modification par un autre service).
function GachaService.refresh(player: Player)
	local data = DataService.get(player)
	if data then
		publish(player, data)
	end
end

local function onPull(player: Player, bannerId: unknown, count: unknown, free: unknown)
	if not limiter:allow(player) then
		return
	end
	if typeof(bannerId) ~= "string" or #bannerId > 32 or (count ~= 1 and count ~= 10) or typeof(free) ~= "boolean" then
		return
	end
	local banner = GachaConfig.BANNERS[bannerId]
	local data = DataService.get(player)
	if banner == nil or data == nil then
		return
	end
	local pulls = count :: number
	local now = os.time()

	-- Paiement (ou tirage gratuit quotidien), AVANT tout tirage
	if free then
		if pulls ~= 1 or now < data.freeSpinAt then
			progressEvent:FireClient(player, "Notice", "Le tirage gratuit n'est pas encore disponible.")
			return
		end
		data.freeSpinAt = now + GachaConfig.FREE_SPIN_COOLDOWN
	else
		local price = if pulls == 10 then banner.tenCostCoins else banner.costCoins
		if not CurrencyService.spend(player, price, `{banner.displayName} ×{pulls}`) then
			progressEvent:FireClient(player, "Notice", "Pas assez de pièces pour ce tirage.")
			return
		end
	end

	local pity = data.gachaPity[banner.id] or 0
	local results = {}
	for _ = 1, pulls do
		local item
		item, pity = GachaLogic.draw(banner, pity, rng)
		local duplicate = GachaConfig.DUPLICATE_FRAGMENTS[item.rarity] or 0
		local isNew = InventoryService.addGrapple(player, item.id, duplicate, true)
		table.insert(results, { id = item.id, isNew = isNew, fragments = if isNew then 0 else duplicate })
	end
	data.gachaPity[banner.id] = pity
	DataService.markDirty(player)
	InventoryService.refresh(player) -- un seul envoi de l'inventaire pour tout le tirage
	publish(player, data)
	gachaResult:FireClient(player, results)
	GachaService.Pulled:Fire(player, pulls)
end

local function onExchange(player: Player, grappleId: unknown)
	if not limiter:allow(player) or typeof(grappleId) ~= "string" or #grappleId > 32 then
		return
	end
	local price = GachaConfig.FRAGMENT_PRICES[grappleId]
	local data = DataService.get(player)
	if price == nil or data == nil then
		return
	end
	if data.grapples[grappleId] then
		progressEvent:FireClient(player, "Notice", "Tu possèdes déjà ce grappin.")
		return
	end
	if not InventoryService.spendFragments(player, price) then
		progressEvent:FireClient(player, "Notice", "Pas assez de fragments.")
		return
	end
	InventoryService.addGrapple(player, grappleId, 0)
	gachaResult:FireClient(player, { { id = grappleId, isNew = true, fragments = 0 } })
end

function GachaService.init()
	-- Garde-fou : chaque objet de bannière et chaque prix en fragments doit exister dans GrappleConfig
	for _, banner in GachaConfig.BANNERS do
		for _, item in banner.items do
			local grapple = GrappleConfig.GRAPPLES[item.id]
			assert(grapple, `[GachaService] Grappin inconnu dans la bannière {banner.id} : {item.id}`)
			assert(grapple.rarity == item.rarity, `[GachaService] Rareté incohérente pour {item.id}`)
		end
	end
	for id in GachaConfig.FRAGMENT_PRICES do
		assert(GrappleConfig.GRAPPLES[id], `[GachaService] Prix en fragments pour un grappin inconnu : {id}`)
	end
	progressUpdated = Remotes.getEvent("ProgressUpdated")
	progressEvent = Remotes.getEvent("ProgressEvent")
	gachaResult = Remotes.getEvent("GachaResult")
end

function GachaService.start()
	Remotes.getEvent("RequestGachaPull").OnServerEvent:Connect(onPull)
	Remotes.getEvent("RequestFragmentExchange").OnServerEvent:Connect(onExchange)
	DataService.onLoaded(publish)
	Players.PlayerRemoving:Connect(function(player)
		limiter:remove(player)
	end)
end

return GachaService
