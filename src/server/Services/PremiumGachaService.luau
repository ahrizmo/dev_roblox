--!strict
-- PremiumGachaService : Étoiles, styles de corde (cosmétiques), bannière Premium, achat direct, style équipé.
-- - Politique Roblox lue par joueur (PolicyService:GetPolicyInfoForPlayerAsync) : si ArePaidRandomItemsRestricted
--   est vrai OU si la politique n'a pas pu être lue, la bannière est BLOQUÉE pour ce joueur (refus côté serveur,
--   l'interface la masque). L'achat direct de chaque style reste disponible (alternative non aléatoire).
-- - Tirages : même logique que le gacha gratuit (GachaLogic : probabilités affichées = appliquées), RNG serveur,
--   paiement en Étoiles vérifié avant le tirage, doublon remboursé en Étoiles.

local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local DataService = require(script.Parent.DataService)
local GachaLogic = require(ReplicatedStorage.Shared.Modules.GachaLogic)
local PremiumConfig = require(ReplicatedStorage.Shared.Config.PremiumConfig)
local PurchaseService = require(script.Parent.PurchaseService)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ShopLogic = require(ReplicatedStorage.Shared.Modules.ShopLogic)
local Types = require(ReplicatedStorage.Shared.Types)

type Policy = {
	known: boolean, -- faux tant que la politique n'a pas été lue (ou en cas d'échec)
	randomRestricted: boolean,
	tradingAllowed: boolean,
}

local POLICY_ATTEMPTS = 3
local POLICY_RETRY_DELAY = 4

local PremiumGachaService = {}

local rng = Random.new()
local limiter = RateLimiter.new(2, 3)
local policies: { [Player]: Policy } = {}
local progressUpdated: RemoteEvent
local progressEvent: RemoteEvent
local premiumResult: RemoteEvent

local function getPolicy(player: Player): Policy
	return policies[player] or { known = false, randomRestricted = true, tradingAllowed = false }
end

-- Vrai si le joueur peut utiliser la bannière Premium (politique lue ET non restreinte).
function PremiumGachaService.canUseRandomItems(player: Player): boolean
	local policy = getPolicy(player)
	return policy.known and not policy.randomRestricted
end

local function publish(player: Player, data: Types.PlayerData)
	player:SetAttribute(Constants.ATTRIBUTES.EQUIPPED_STYLE, data.equippedStyle)
	progressUpdated:FireClient(player, "Premium", {
		stars = data.stars,
		styles = data.styles,
		equippedStyle = data.equippedStyle,
		pity = data.premiumPity,
		randomAllowed = PremiumGachaService.canUseRandomItems(player),
		policyKnown = getPolicy(player).known,
	})
end

-- Renvoie l'état Premium au joueur (après une modification par un autre service).
function PremiumGachaService.refresh(player: Player)
	local data = DataService.get(player)
	if data then
		publish(player, data)
	end
end

local function loadPolicy(player: Player)
	for attempt = 1, POLICY_ATTEMPTS do
		local ok, info = pcall(function()
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		if not player.Parent then
			return
		end
		if ok and typeof(info) == "table" then
			policies[player] = {
				known = true,
				-- Champ absent = prudence : considéré comme restreint
				randomRestricted = info.ArePaidRandomItemsRestricted ~= false,
				tradingAllowed = info.IsPaidItemTradingAllowed == true,
			}
			break
		end
		warn(`[PremiumGachaService] Politique de {player.Name} illisible (essai {attempt}) : {info}`)
		if attempt < POLICY_ATTEMPTS then
			task.wait(POLICY_RETRY_DELAY)
		end
	end
	local data = DataService.get(player)
	if data then
		publish(player, data)
	end
end

local function grantStyle(data: Types.PlayerData, styleId: string): (boolean, number)
	local style = PremiumConfig.STYLES[styleId]
	if data.styles[styleId] then
		local refund = PremiumConfig.DUPLICATE_REFUND[style.rarity] or 0
		data.stars += refund
		return false, refund
	end
	data.styles[styleId] = true
	return true, 0
end

-- Un achat d'Étoiles en cours d'enregistrement peut encore être annulé : on attend qu'il soit sauvegardé
-- avant toute dépense (sinon l'annulation pourrait rendre le solde négatif).
local function purchasePending(player: Player): boolean
	if PurchaseService.isPending(player) then
		progressEvent:FireClient(
			player,
			"Notice",
			"Achat en cours d'enregistrement, réessaie dans un instant.",
			"Denied"
		)
		return true
	end
	return false
end

local function onPull(player: Player, bannerId: unknown, count: unknown)
	if not limiter:allow(player) or typeof(bannerId) ~= "string" or #bannerId > 32 or (count ~= 1 and count ~= 10) then
		return
	end
	local banner = PremiumConfig.BANNERS[bannerId]
	local data = DataService.get(player)
	if banner == nil or data == nil then
		return
	end
	-- Politique Roblox : vérifiée côté serveur à CHAQUE tirage (l'interface masque aussi la bannière)
	if not PremiumGachaService.canUseRandomItems(player) then
		progressEvent:FireClient(
			player,
			"Notice",
			"Les tirages aléatoires payants ne sont pas disponibles pour ton compte. Les styles restent achetables directement.",
			"Denied"
		)
		return
	end
	if purchasePending(player) then
		return
	end
	local pulls = count :: number
	local price = if pulls == 10 then banner.tenCostStars else banner.costStars
	if data.stars < price then
		progressEvent:FireClient(player, "Notice", `Pas assez de {PremiumConfig.CURRENCY_NAME}.`, "Denied")
		return
	end
	data.stars -= price

	local pity = data.premiumPity[banner.id] or 0
	local results = {}
	for _ = 1, pulls do
		local item
		item, pity = GachaLogic.draw(banner, pity, rng)
		local isNew, refund = grantStyle(data, item.id)
		table.insert(results, { id = item.id, isNew = isNew, refund = refund })
	end
	data.premiumPity[banner.id] = pity
	DataService.markDirty(player)
	publish(player, data)
	premiumResult:FireClient(player, results)
end

-- `shownPrice` : prix affiché au joueur. Il ne sert qu'à refuser un achat plus cher que prévu (offre de la semaine
-- terminée entre-temps) ; le prix débité est toujours celui calculé ici.
local function onBuy(player: Player, styleId: unknown, shownPrice: unknown)
	if not limiter:allow(player) or typeof(styleId) ~= "string" or #styleId > 32 then
		return
	end
	local price = ShopLogic.priceOf(styleId, os.time())
	local data = DataService.get(player)
	if price == nil or data == nil or data.styles[styleId] or typeof(shownPrice) ~= "number" then
		return
	end
	if not (shownPrice >= price) then -- refuse aussi NaN
		progressEvent:FireClient(player, "Notice", "L'offre est terminée : le prix a changé.", "Denied")
		publish(player, data)
		return
	end
	if purchasePending(player) then
		return
	end
	if data.stars < price then
		progressEvent:FireClient(player, "Notice", `Pas assez de {PremiumConfig.CURRENCY_NAME}.`, "Denied")
		return
	end
	data.stars -= price
	data.styles[styleId] = true
	DataService.markDirty(player)
	publish(player, data)
	premiumResult:FireClient(player, { { id = styleId, isNew = true, refund = 0 } })
end

local function onEquip(player: Player, styleId: unknown)
	if not limiter:allow(player) or typeof(styleId) ~= "string" or #styleId > 32 then
		return
	end
	local data = DataService.get(player)
	if data == nil or (styleId ~= "" and not data.styles[styleId]) then
		return
	end
	data.equippedStyle = styleId
	DataService.markDirty(player)
	publish(player, data)
end

function PremiumGachaService.init()
	-- Garde-fous : chaque objet de bannière est un style connu de même rareté, chaque rareté a un remboursement
	for _, banner in PremiumConfig.BANNERS do
		for _, item in banner.items do
			local style = PremiumConfig.STYLES[item.id]
			assert(style, `[PremiumGachaService] Style inconnu dans la bannière {banner.id} : {item.id}`)
			assert(style.rarity == item.rarity, `[PremiumGachaService] Rareté incohérente pour {item.id}`)
			assert(
				(PremiumConfig.DUPLICATE_REFUND[item.rarity] or 0) > 0,
				`[PremiumGachaService] Remboursement nul : {item.id}`
			)
		end
	end
	progressUpdated = Remotes.getEvent("ProgressUpdated")
	progressEvent = Remotes.getEvent("ProgressEvent")
	premiumResult = Remotes.getEvent("PremiumResult")
end

function PremiumGachaService.start()
	Remotes.getEvent("RequestPremiumPull").OnServerEvent:Connect(onPull)
	Remotes.getEvent("RequestStyleBuy").OnServerEvent:Connect(onBuy)
	Remotes.getEvent("RequestEquipStyle").OnServerEvent:Connect(onEquip)
	DataService.onLoaded(function(player, data)
		-- Style équipé qui n'existe plus (config modifiée) : retiré
		if data.equippedStyle ~= "" and PremiumConfig.STYLES[data.equippedStyle] == nil then
			data.equippedStyle = ""
		end
		publish(player, data)
	end)
	PurchaseService.Granted:Connect(function(player: Player, product: PremiumConfig.Product)
		local data = DataService.get(player)
		if data then
			publish(player, data)
		end
		progressEvent:FireClient(player, "Notice", `Merci ! +{product.stars} {PremiumConfig.CURRENCY_ICON}`, "Purchase")
	end)
	Players.PlayerAdded:Connect(loadPolicy)
	for _, player in Players:GetPlayers() do
		task.spawn(loadPolicy, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		policies[player] = nil
		limiter:remove(player)
	end)
end

return PremiumGachaService
