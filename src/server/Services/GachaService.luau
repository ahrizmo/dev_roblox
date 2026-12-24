--!strict
-- GachaService : gacha GRATUIT de familiers et de montures (payé en pièces gagnées en jeu, un tirage offert par jour).
-- Tout est décidé ici : prix, tirage (RNG serveur, GachaLogic), pity, doublons -> fragments, échange de fragments.
-- Le client n'envoie que des demandes ; il affiche les probabilités calculées par la même GachaLogic.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local GachaConfig = require(ReplicatedStorage.Shared.Config.GachaConfig)
local GachaLogic = require(ReplicatedStorage.Shared.Modules.GachaLogic)
local InventoryService = require(script.Parent.InventoryService)
local MountService = require(script.Parent.MountService)
local PetService = require(script.Parent.PetService)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)
local SummonCatalog = require(ReplicatedStorage.Shared.Modules.SummonCatalog)
local Types = require(ReplicatedStorage.Shared.Types)

local GachaService = {}

-- Tirage effectué (joueur, nombre de tirages) : missions quotidiennes
GachaService.Pulled = Signal.new() :: Signal.Signal<Player, number>

-- Service qui range chaque sorte d'objet (même contrat : owns, add, refresh)
local holders = { Pet = PetService, Mount = MountService }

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
		if not banner.freeDaily or pulls ~= 1 or now < data.freeSpinAt then
			progressEvent:FireClient(player, "Notice", "Le tirage gratuit n'est pas encore disponible.", "Denied")
			return
		end
		data.freeSpinAt = now + GachaConfig.FREE_SPIN_COOLDOWN
	else
		local price = if pulls == 10 then banner.tenCostCoins else banner.costCoins
		if not CurrencyService.spend(player, price, `{banner.displayName} ×{pulls}`) then
			progressEvent:FireClient(player, "Notice", "Pas assez de pièces pour ce tirage.", "Denied")
			return
		end
	end

	local pity = data.gachaPity[banner.id] or 0
	local holder = holders[banner.kind]
	local results = {}
	for _ = 1, pulls do
		local item
		item, pity = GachaLogic.draw(banner, pity, rng)
		local duplicate = GachaConfig.getDuplicateFragments(banner, item.rarity)
		local isNew = holder.add(player, item.id, duplicate)
		table.insert(results, { id = item.id, isNew = isNew, fragments = if isNew then 0 else duplicate })
	end
	data.gachaPity[banner.id] = pity
	DataService.markDirty(player)
	holder.refresh(player) -- un seul envoi pour tout le tirage
	InventoryService.refresh(player) -- fragments des doublons
	publish(player, data)
	gachaResult:FireClient(player, results)
	GachaService.Pulled:Fire(player, pulls)
end

local function onExchange(player: Player, id: unknown)
	if not limiter:allow(player) or typeof(id) ~= "string" or #id > 32 then
		return
	end
	local price = GachaConfig.FRAGMENT_PRICES[id]
	local entry = SummonCatalog.get(id)
	if price == nil or entry == nil or DataService.get(player) == nil then
		return
	end
	local holder = holders[entry.kind]
	if holder.owns(player, id) then
		progressEvent:FireClient(player, "Notice", "Tu possèdes déjà cet objet.", "Denied")
		return
	end
	if not InventoryService.spendFragments(player, price) then
		progressEvent:FireClient(player, "Notice", "Pas assez de fragments.", "Denied")
		return
	end
	holder.add(player, id, 0)
	holder.refresh(player)
	gachaResult:FireClient(player, { { id = id, isNew = true, fragments = 0 } })
end

function GachaService.init()
	-- Garde-fou : chaque objet de bannière et chaque prix en fragments doit exister (SummonCatalog)
	for _, banner in GachaConfig.BANNERS do
		for _, item in banner.items do
			local entry = SummonCatalog.get(item.id)
			assert(
				entry and entry.kind == banner.kind,
				`[GachaService] Objet inconnu dans la bannière {banner.id} : {item.id}`
			)
			assert(entry.rarity == item.rarity, `[GachaService] Rareté incohérente pour {item.id}`)
		end
	end
	for id in GachaConfig.FRAGMENT_PRICES do
		assert(SummonCatalog.get(id), `[GachaService] Prix en fragments pour un objet inconnu : {id}`)
	end
	progressUpdated = Remotes.getEvent("ProgressUpdated")
	progressEvent = Remotes.getEvent("ProgressEvent")
	gachaResult = Remotes.getEvent("GachaResult")
end

function GachaService.start()
	Remotes.getEvent("RequestGachaPull").OnServerEvent:Connect(onPull)
	Remotes.getEvent("RequestSummonExchange").OnServerEvent:Connect(onExchange)
	DataService.onLoaded(publish)
	Players.PlayerRemoving:Connect(function(player)
		limiter:remove(player)
	end)
end

return GachaService
