--!strict
-- SkinService : skins de grappin (cosmétiques). Achat direct en Étoiles à prix fixe, sans hasard, et choix du skin porté.
-- Le client n'envoie que des intentions ; possession, prix et solde sont vérifiés ici. Aucun effet sur les stats.
-- L'état part avec la section « Premium » (PremiumGachaService.refresh), qui écrit aussi l'attribut EquippedSkin.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local DataService = require(script.Parent.DataService)
local PremiumGachaService = require(script.Parent.PremiumGachaService)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SkinConfig = require(ReplicatedStorage.Shared.Config.SkinConfig)

local SkinService = {}

local limiter = RateLimiter.new(2, 3)
local progressEvent: RemoteEvent

-- `shownPrice` : prix affiché au joueur. Il ne sert qu'à refuser un achat plus cher que prévu (prix modifié entre-temps).
local function onBuy(player: Player, skinId: unknown, shownPrice: unknown)
	if not limiter:allow(player) or typeof(skinId) ~= "string" or #skinId > 32 then
		return
	end
	local skin = SkinConfig.SKINS[skinId]
	local data = DataService.get(player)
	if skin == nil or data == nil or data.grappleSkins[skinId] or typeof(shownPrice) ~= "number" then
		return
	end
	if not (shownPrice >= skin.price) then -- refuse aussi NaN
		progressEvent:FireClient(player, "Notice", "The price has changed.", "Denied")
		PremiumGachaService.refresh(player)
		return
	end
	if not PremiumGachaService.spend(player, skin.price, `Skin_{skinId}`) then
		return
	end
	data.grappleSkins[skinId] = true
	-- Porté tout de suite, sauf pendant une capture (l'outil serait reconstruit, la corde casserait)
	if player:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) ~= true then
		data.equippedSkin = skinId
	end
	DataService.markDirty(player)
	PremiumGachaService.refresh(player)
	progressEvent:FireClient(player, "Notice", `:star: New skin: {skin.displayName}! Thank you!`, "Purchase")
end

local function onEquip(player: Player, skinId: unknown)
	if not limiter:allow(player) or typeof(skinId) ~= "string" or #skinId > 32 then
		return
	end
	local data = DataService.get(player)
	if data == nil or (skinId ~= "" and not data.grappleSkins[skinId]) then
		return
	end
	if player:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) == true then
		progressEvent:FireClient(player, "Notice", "Finish your capture first.", "Denied")
		return
	end
	data.equippedSkin = skinId
	DataService.markDirty(player)
	PremiumGachaService.refresh(player)
end

function SkinService.init()
	progressEvent = Remotes.getEvent("ProgressEvent")
end

function SkinService.start()
	Remotes.getEvent("RequestSkinBuy").OnServerEvent:Connect(onBuy)
	Remotes.getEvent("RequestEquipSkin").OnServerEvent:Connect(onEquip)
	Players.PlayerRemoving:Connect(function(player)
		limiter:remove(player)
	end)
end

return SkinService
