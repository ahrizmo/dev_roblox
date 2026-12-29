--!strict
-- GachaService : Invocation de familiers et de montures. Un tirage se paie avec un œuf gagné par les captures ou
-- des Étoiles (achetées en Robux : politique vérifiée par PremiumGachaService.spendOnRandom).
-- Tout est décidé ici : prix, tirage (RNG serveur, GachaLogic), pity, doublons -> lien du familier.
-- Le client n'envoie que des demandes ; il affiche les probabilités calculées par la même GachaLogic.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local EggGauge = require(ReplicatedStorage.Shared.Modules.EggGauge)
local FeatureConfig = require(ReplicatedStorage.Shared.Config.FeatureConfig)
local GachaConfig = require(ReplicatedStorage.Shared.Config.GachaConfig)
local GachaLogic = require(ReplicatedStorage.Shared.Modules.GachaLogic)
local MountService = require(script.Parent.MountService)
local PetConfig = require(ReplicatedStorage.Shared.Config.PetConfig)
local PetLogic = require(ReplicatedStorage.Shared.Modules.PetLogic)
local PetService = require(script.Parent.PetService)
local PremiumGachaService = require(script.Parent.PremiumGachaService)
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
		eggGauge = data.eggGauge,
		freeEggs = data.freeEggs,
	})
end

-- Renvoie l'état du gacha au joueur (après une modification par un autre service).
function GachaService.refresh(player: Player)
	local data = DataService.get(player)
	if data then
		publish(player, data)
	end
end

-- Capture réussie (RewardService) : remplit la jauge d'œuf. Renvoie la jauge et les œufs gagnés.
function GachaService.addCapture(player: Player, rarity: string): (number, number)
	local data = DataService.get(player)
	if data == nil then
		return 0, 0
	end
	local gauge, eggs = EggGauge.add(data.eggGauge, rarity)
	data.eggGauge = gauge
	data.freeEggs += eggs
	DataService.markDirty(player)
	publish(player, data)
	return gauge, eggs
end

-- Fait payer le tirage. Faux = refusé, joueur prévenu, rien n'est débité.
local function pay(
	player: Player,
	data: Types.PlayerData,
	banner: GachaConfig.Banner,
	pulls: number,
	payment: unknown
): boolean
	local function refuse(message: string): boolean
		progressEvent:FireClient(player, "Notice", message, "Denied")
		return false
	end
	if payment == "Egg" then
		if not banner.captureEggs or pulls ~= 1 or data.freeEggs < 1 then
			return refuse("No free egg yet: capture monsters to fill the gauge.")
		end
		data.freeEggs -= 1
		return true
	elseif payment == "Stars" then
		local price = GachaConfig.getStarPrice(banner, pulls)
		-- Un doublon payé ne rapporte que du lien : refusé si les familiers n'ont plus la place d'en recevoir
		-- (politique Roblox : tout achat apporte un bénéfice non nul)
		if
			banner.kind == "Pet"
			and next(data.pets) ~= nil
			and PetLogic.bondRoom(data.pets, data.petBonds) < pulls * PetConfig.BOND_DUPLICATE
		then
			return refuse("Your pets' bonds are maxed out: a duplicate would give you nothing. No Stars were spent.")
		end
		return price ~= nil
			and PremiumGachaService.spendOnRandom(
				player,
				price,
				`Egg_{banner.id}_x{pulls}`,
				"Your captures still give free eggs."
			)
	end
	return false
end

local function onPull(player: Player, bannerId: unknown, count: unknown, payment: unknown)
	if not limiter:allow(player) then
		return
	end
	if typeof(bannerId) ~= "string" or #bannerId > 32 or (count ~= 1 and count ~= 10) then
		return
	end
	local banner = GachaConfig.BANNERS[bannerId]
	local data = DataService.get(player)
	if banner == nil or data == nil or not FeatureConfig.isSummonOpen(banner.kind) then
		return
	end
	local pulls = count :: number
	if not pay(player, data, banner, pulls, payment) then -- AVANT tout tirage
		return
	end

	local pity = data.gachaPity[banner.id] or 0
	local holder = holders[banner.kind]
	local results = {}
	for _ = 1, pulls do
		local item
		item, pity = GachaLogic.draw(banner, pity, rng)
		local isNew, bond = holder.add(player, item.id)
		table.insert(results, {
			id = item.id,
			isNew = isNew,
			bond = bond,
		})
	end
	data.gachaPity[banner.id] = pity
	DataService.markDirty(player)
	holder.refresh(player) -- un seul envoi pour tout le tirage
	publish(player, data)
	gachaResult:FireClient(player, results)
	GachaService.Pulled:Fire(player, pulls)
end

function GachaService.init()
	-- Garde-fou : chaque objet de bannière doit exister (SummonCatalog)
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
	progressUpdated = Remotes.getEvent("ProgressUpdated")
	progressEvent = Remotes.getEvent("ProgressEvent")
	gachaResult = Remotes.getEvent("GachaResult")
end

function GachaService.start()
	Remotes.getEvent("RequestGachaPull").OnServerEvent:Connect(onPull)
	DataService.onLoaded(publish)
	Players.PlayerRemoving:Connect(function(player)
		limiter:remove(player)
	end)
end

return GachaService
