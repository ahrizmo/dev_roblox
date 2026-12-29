--!strict
-- PurchaseService : SEUL point d'entrée des achats Robux (MarketplaceService.ProcessReceipt, défini une seule fois).
-- Idempotent : chaque PurchaseId accordé est enregistré dans le profil et SAUVEGARDÉ avant de répondre
-- PurchaseGranted. En cas de doute (joueur absent, profil non chargé, sauvegarde ratée) : NotProcessedYet,
-- Roblox représentera le reçu plus tard (au plus tard à la prochaine connexion du joueur).
-- Jamais de PromptProductPurchaseFinished comme preuve d'achat.
-- Verrou de session (DataService, étape 9) : seul le serveur qui détient le profil peut sauvegarder, donc accorder
-- un reçu ; un serveur qui a perdu le verrou répond NotProcessedYet et le reçu sera traité par le bon serveur.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local DataService = require(script.Parent.DataService)
local PremiumConfig = require(ReplicatedStorage.Shared.Config.PremiumConfig)
local ReceiptLedger = require(ReplicatedStorage.Shared.Modules.ReceiptLedger)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)
local TelemetryService = require(script.Parent.TelemetryService)
local Types = require(ReplicatedStorage.Shared.Types)

local PurchaseService = {}

-- (player, product) après un achat accordé et sauvegardé
PurchaseService.Granted = Signal.new()

-- Reçus en cours de traitement (sauvegarde en attente) : un reçu représenté pendant ce temps attend
local ledger = ReceiptLedger.new()

-- Vrai si un achat de ce joueur est en cours d'enregistrement (les dépenses d'Étoiles doivent attendre).
function PurchaseService.isPending(player: Player): boolean
	return ReceiptLedger.hasPending(ledger, player.UserId)
end

-- Garde les reçus les plus récents si la liste devient trop longue (taille du profil DataStore).
local function trimReceipts(data: Types.PlayerData)
	type Entry = { id: string, at: number }
	local entries: { Entry } = {}
	for id, at in data.processedReceipts do
		table.insert(entries, { id = id, at = at })
	end
	if #entries <= PremiumConfig.MAX_RECEIPTS_KEPT then
		return
	end
	table.sort(entries, function(a: Entry, b: Entry)
		return a.at > b.at
	end)
	for index = PremiumConfig.MAX_RECEIPTS_KEPT + 1, #entries do
		data.processedReceipts[entries[index].id] = nil
	end
end

local function processReceipt(receiptInfo: { [string]: any }): Enum.ProductPurchaseDecision
	local playerId = receiptInfo.PlayerId
	local productId = receiptInfo.ProductId
	local purchaseId = receiptInfo.PurchaseId
	if typeof(playerId) ~= "number" or typeof(productId) ~= "number" or purchaseId == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local player = Players:GetPlayerByUserId(playerId)
	local data = if player then DataService.get(player) else nil
	if player == nil or data == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- reviendra quand le joueur sera chargé
	end
	local receiptKey = tostring(purchaseId)
	local product = PremiumConfig.getProductById(productId)
	if product == nil and data.processedReceipts[receiptKey] == nil then
		warn(`[PurchaseService] Produit inconnu {productId} (reçu {receiptKey}) : à déclarer dans PremiumConfig`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local decision = ReceiptLedger.check(ledger, data.processedReceipts, playerId, receiptKey)
	if decision == "pending" then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- même reçu déjà en cours : sa sauvegarde peut échouer
	elseif decision == "granted" or product == nil then
		return Enum.ProductPurchaseDecision.PurchaseGranted -- déjà accordé et sauvegardé (reçu représenté)
	end

	-- Accorder + enregistrer le reçu, puis sauvegarder tout de suite
	data.stars += product.stars
	data.processedReceipts[receiptKey] = os.time()
	trimReceipts(data)
	DataService.markDirty(player)
	local saved = DataService.saveNow(player)
	ReceiptLedger.finish(ledger, receiptKey)
	-- Studio sans accès aux API : achats de test gratuits, rien à sauvegarder
	if not saved and RunService:IsStudio() and not DataService.canSave(player) then
		saved = true
	end
	if not saved then
		-- Annuler : Roblox représentera le reçu, qui sera alors accordé une seule fois
		data.stars -= product.stars
		data.processedReceipts[receiptKey] = nil
		warn(`[PurchaseService] Sauvegarde impossible, reçu {receiptKey} remis à plus tard`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	print(`[PurchaseService] {player.Name} : +{product.stars} {PremiumConfig.CURRENCY_NAME} (reçu {receiptKey})`)
	TelemetryService.stars(player, "Source", product.stars, data.stars, `StarPack_{product.key}`)
	PurchaseService.Granted:Fire(player, product)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function PurchaseService.init()
	-- Garde-fou : ids de produits uniques
	local seen: { [number]: boolean } = {}
	for _, product in PremiumConfig.PRODUCTS do
		if product.productId ~= 0 then
			assert(not seen[product.productId], `[PurchaseService] Id de produit en double : {product.productId}`)
			seen[product.productId] = true
		end
	end
end

function PurchaseService.start()
	-- Après DataService.start : un reçu arrivé avant le chargement du profil répond NotProcessedYet
	MarketplaceService.ProcessReceipt = processReceipt
end

return PurchaseService
