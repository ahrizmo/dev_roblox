--!strict
-- ShopAmbience : petits bruits de métier au comptoir le plus proche (enclume, pages, ciseaux…), pour ce client seulement.
-- Sons et rythme : SoundConfig.SHOP_CALLS. Appelé quelques fois par seconde par HubDecorController.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AmbiencePlayer = require(script.Parent.AmbiencePlayer)
local Constants = require(ReplicatedStorage.Shared.Constants)
local SoundConfig = require(ReplicatedStorage.Shared.Config.SoundConfig)

local HEAR_DISTANCE = 40 -- studs entre le joueur et le comptoir
local FIRST_DELAY = 1.5 -- s : pas de bruit à l'instant même où on approche

local ShopAmbience = {}

local random = Random.new()
local currentShop: string? = nil
local nextCall = 0

function ShopAmbience.update(position: Vector3?)
	local nearest: BasePart? = nil
	local best = HEAR_DISTANCE
	if position then
		for _, counter in CollectionService:GetTagged(Constants.TAGS.SHOP_COUNTER) do
			if counter:IsA("BasePart") then
				local distance = (counter.Position - position).Magnitude
				if distance < best then
					nearest, best = counter, distance
				end
			end
		end
	end
	local id = if nearest then nearest:GetAttribute("ShopId") else nil
	local def = if type(id) == "string" then SoundConfig.SHOP_CALLS[id] else nil
	if nearest == nil or type(id) ~= "string" or def == nil then
		currentShop = nil
		return
	end
	local now = os.clock()
	if currentShop ~= id then
		currentShop = id
		nextCall = math.max(nextCall, now + FIRST_DELAY)
	end
	if now < nextCall then
		return
	end
	nextCall = now + random:NextNumber(def.interval.min, def.interval.max)
	AmbiencePlayer.playAt(def.calls[random:NextInteger(1, #def.calls)], nearest.Position)
end

return table.freeze(ShopAmbience)
