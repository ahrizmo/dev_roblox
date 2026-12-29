--!strict
-- PremiumGachaService : Étoiles, styles de corde (cosmétiques), bannière Premium, achat direct, style équipé.
-- - Politique Roblox lue par joueur (PolicyService:GetPolicyInfoForPlayerAsync) : si ArePaidRandomItemsRestricted
--   est vrai OU si la politique n'a pas pu être lue, la bannière est BLOQUÉE pour ce joueur (refus côté serveur,
--   l'interface la masque). L'achat direct de chaque style reste disponible (alternative non aléatoire).
-- - Coffre étoilé : seulement les styles non possédés, chances et prix de ShopLogic.chest (les mêmes à l'écran), RNG
--   serveur, paiement en Étoiles vérifié avant le tirage. Jamais de doublon.

local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BestiaryService = require(script.Parent.BestiaryService)
local Constants = require(ReplicatedStorage.Shared.Constants)
local DataService = require(script.Parent.DataService)
local PremiumConfig = require(ReplicatedStorage.Shared.Config.PremiumConfig)
local PurchaseService = require(script.Parent.PurchaseService)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ShopLogic = require(ReplicatedStorage.Shared.Modules.ShopLogic)
local SkinConfig = require(ReplicatedStorage.Shared.Config.SkinConfig)
local TelemetryService = require(script.Parent.TelemetryService)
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
	player:SetAttribute(Constants.ATTRIBUTES.STARS, data.stars)
	player:SetAttribute(Constants.ATTRIBUTES.EQUIPPED_STYLE, data.equippedStyle)
	player:SetAttribute(Constants.ATTRIBUTES.EQUIPPED_SKIN, data.equippedSkin)
	progressUpdated:FireClient(player, "Premium", {
		stars = data.stars,
		styles = data.styles,
		equippedStyle = data.equippedStyle,
		skins = data.grappleSkins,
		equippedSkin = data.equippedSkin,
		paidMonsters = data.paidMonsters,
		endlessBest = data.infinite.bestLevel, -- avancée de la corde du mode Infini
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

-- Étoiles gagnées en jouant (succès, missions et coffres). Appelé uniquement par des services serveur, après avoir noté
-- la récompense comme reçue. sku : identifiant fixe pour les statistiques (AnalyticsConfig). quiet : ni texte ni son, l'appelant a sa propre annonce.
function PremiumGachaService.grantStars(player: Player, amount: number, sku: string, reason: string, quiet: boolean?)
	local data = DataService.get(player)
	if data == nil or amount <= 0 or amount % 1 ~= 0 then
		return
	end
	data.stars += amount
	DataService.markDirty(player)
	publish(player, data)
	progressEvent:FireClient(player, "StarsGained", amount, reason, quiet == true)
	TelemetryService.stars(player, "Source", amount, data.stars, sku)
end

-- Corde gagnée en jouant (sans achat ni hasard). Vrai si le joueur vient de la recevoir.
local function grantStyle(player: Player, data: Types.PlayerData, style: PremiumConfig.Style?, why: string): boolean
	if style == nil or data.styles[style.id] then
		return false
	end
	data.styles[style.id] = true
	DataService.markDirty(player)
	progressEvent:FireClient(
		player,
		"Notice",
		`:gift: {why}: "{style.displayName}" rope earned! Equip it in Grapples, Ropes tab.`,
		"Unlock"
	)
	return true
end

-- Corde d'un Bestiaire complet
local function grantEarned(player: Player, data: Types.PlayerData, zoneId: string): boolean
	return grantStyle(player, data, PremiumConfig.styleForZone(zoneId), "Bestiary complete")
end

-- Cordes des niveaux du mode Infini, jusqu'à `level`
local function grantLevels(player: Player, data: Types.PlayerData, level: number): boolean
	local granted = false
	for _, style in PremiumConfig.STYLES do
		local required = style.earnedLevel
		if required and level >= required and grantStyle(player, data, style, `Endless level {required}`) then
			granted = true
		end
	end
	return granted
end

-- Niveau atteint pendant une partie du mode Infini (InfiniteMode)
function PremiumGachaService.reachLevel(player: Player, level: number)
	local data = DataService.get(player)
	if data and grantLevels(player, data, level) then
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

-- Un achat d'Étoiles en cours d'enregistrement peut encore être annulé : on attend qu'il soit sauvegardé
-- avant toute dépense (sinon l'annulation pourrait rendre le solde négatif).
local function purchasePending(player: Player): boolean
	if PurchaseService.isPending(player) then
		progressEvent:FireClient(player, "Notice", "A purchase is being saved, try again in a moment.", "Denied")
		return true
	end
	return false
end

-- Débite des Étoiles pour un achat DIRECT (sans hasard, ouvert à tous). Faux = refusé, joueur prévenu.
-- L'appelant accorde l'objet puis appelle refresh.
function PremiumGachaService.spend(player: Player, price: number, sku: string): boolean
	local data = DataService.get(player)
	if data == nil or purchasePending(player) then
		return false
	end
	if data.stars < price then
		progressEvent:FireClient(player, "Notice", `Not enough {PremiumConfig.CURRENCY_NAME}.`, "Denied")
		return false
	end
	data.stars -= price
	DataService.markDirty(player)
	TelemetryService.stars(player, "Sink", price, data.stars, sku)
	return true
end

-- Débite des Étoiles pour un tirage ALÉATOIRE (bannière Premium, œuf de familier) : seul passage autorisé.
-- Politique Roblox vérifiée ici, à CHAQUE tirage (l'interface masque aussi le bouton). Faux = refusé, joueur prévenu.
function PremiumGachaService.spendOnRandom(player: Player, price: number, sku: string, alternative: string): boolean
	local data = DataService.get(player)
	if data == nil then
		return false
	end
	if not PremiumGachaService.canUseRandomItems(player) then
		progressEvent:FireClient(
			player,
			"Notice",
			`Paid random pulls aren't available for your account. {alternative}`,
			"Denied"
		)
		return false
	end
	if purchasePending(player) then
		return false
	end
	if data.stars < price then
		progressEvent:FireClient(player, "Notice", `Not enough {PremiumConfig.CURRENCY_NAME}.`, "Denied")
		return false
	end
	data.stars -= price
	DataService.markDirty(player)
	publish(player, data)
	TelemetryService.stars(player, "Sink", price, data.stars, sku)
	return true
end

-- `shownPrice` : prix affiché au joueur. Il ne sert qu'à refuser un coffre dont le prix (donc les chances) a changé depuis.
local function onPull(player: Player, bannerId: unknown, shownPrice: unknown)
	if not limiter:allow(player) or typeof(bannerId) ~= "string" or #bannerId > 32 then
		return
	end
	local banner = PremiumConfig.BANNERS[bannerId]
	local data = DataService.get(player)
	if banner == nil or data == nil then
		return
	end
	local chest = ShopLogic.chest(banner, data.styles)
	if chest == nil then
		progressEvent:FireClient(player, "Notice", "You already own every rope style.", "Denied")
		return
	end
	if shownPrice ~= chest.price then
		progressEvent:FireClient(player, "Notice", "The chest has changed: check its price and chances.", "Denied")
		publish(player, data)
		return
	end
	if
		not PremiumGachaService.spendOnRandom(player, chest.price, "RopeChest", "Styles can still be bought directly.")
	then
		return
	end
	local item = ShopLogic.openChest(chest, rng)
	data.styles[item.id] = true
	DataService.markDirty(player)
	publish(player, data)
	premiumResult:FireClient(player, { { id = item.id } })
end

-- `shownPrice` : prix affiché au joueur. Il ne sert qu'à refuser un achat plus cher que prévu (prix changé par une
-- mise à jour) ; le prix débité est toujours celui calculé ici.
local function onBuy(player: Player, styleId: unknown, shownPrice: unknown)
	if not limiter:allow(player) or typeof(styleId) ~= "string" or #styleId > 32 then
		return
	end
	local price = ShopLogic.priceOf(styleId)
	local data = DataService.get(player)
	if price == nil or data == nil or data.styles[styleId] or typeof(shownPrice) ~= "number" then
		return
	end
	if not (shownPrice >= price) then -- refuse aussi NaN
		progressEvent:FireClient(player, "Notice", "The price has changed.", "Denied")
		publish(player, data)
		return
	end
	if purchasePending(player) then
		return
	end
	if data.stars < price then
		progressEvent:FireClient(player, "Notice", `Not enough {PremiumConfig.CURRENCY_NAME}.`, "Denied")
		return
	end
	data.stars -= price
	data.styles[styleId] = true
	DataService.markDirty(player)
	TelemetryService.stars(player, "Sink", price, data.stars, `Rope_{styleId}`)
	publish(player, data)
	progressEvent:FireClient(
		player,
		"Notice",
		`:star: Style unlocked: {PremiumConfig.STYLES[styleId].displayName}! Thank you!`,
		"Purchase"
	)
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
	-- Garde-fous : chaque objet de bannière est un style connu de même rareté
	for _, banner in PremiumConfig.BANNERS do
		for _, item in banner.items do
			local style = PremiumConfig.STYLES[item.id]
			assert(style, `[PremiumGachaService] Style inconnu dans la bannière {banner.id} : {item.id}`)
			assert(style.rarity == item.rarity, `[PremiumGachaService] Rareté incohérente pour {item.id}`)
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
		if data.equippedSkin ~= "" and SkinConfig.SKINS[data.equippedSkin] == nil then
			data.equippedSkin = ""
		end
		-- Bestiaires complétés avant l'arrivée de cette récompense
		for zoneId in data.claimedCollections do
			grantEarned(player, data, zoneId)
		end
		grantLevels(player, data, data.infinite.bestLevel)
		publish(player, data)
	end)
	BestiaryService.CollectionCompleted:Connect(function(player: Player, zoneId: string)
		local data = DataService.get(player)
		if data and grantEarned(player, data, zoneId) then
			publish(player, data)
		end
	end)
	PurchaseService.Granted:Connect(function(player: Player, product: PremiumConfig.Product)
		local data = DataService.get(player)
		if data then
			publish(player, data)
		end
		progressEvent:FireClient(
			player,
			"PurchaseThanks",
			`You received {product.stars} {PremiumConfig.CURRENCY_ICON}`,
			true
		)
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
