--!strict
-- PassService : Game Passes (x2 pièces, x2 EXP). La possession est demandée à Roblox par le serveur, à l'arrivée, après un
-- achat et régulièrement ensuite ; elle n'est JAMAIS sauvegardée (un essai gratuit ou un remboursement la retire).
-- Aucun remote : le client ouvre l'invite d'achat de Roblox et lit les attributs écrits ici.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PassConfig = require(ReplicatedStorage.Shared.Config.PassConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local PURCHASE_CHECKS = 5 -- la possession peut mettre quelques secondes à être visible après l'achat

local PassService = {}

local simulated: { [Player]: { [string]: boolean } } = {} -- menu Test (Studio)
local progressEvent: RemoteEvent

local function isActive(player: Player, pass: PassConfig.Pass): boolean
	return player:GetAttribute(pass.attribute) == true
end

-- Demande à Roblox. En cas d'échec : rien ne change, la prochaine vérification réessaiera.
local function check(player: Player, pass: PassConfig.Pass)
	local fake = simulated[player]
	if fake and fake[pass.key] ~= nil then
		player:SetAttribute(pass.attribute, fake[pass.key])
		return
	end
	if pass.passId == 0 then
		player:SetAttribute(pass.attribute, false)
		return
	end
	local ok, owned = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.passId)
	end)
	if ok and player.Parent then
		player:SetAttribute(pass.attribute, owned == true)
	elseif not ok then
		warn(`[PassService] Possession de {pass.key} illisible pour {player.Name} : {owned}`)
	end
end

local function checkAll(player: Player)
	for _, pass in PassConfig.PASSES do
		check(player, pass)
	end
end

-- Multiplicateur actuel d'un gain (1 = aucun pass)
function PassService.multiplier(player: Player, gain: PassConfig.Gain): number
	return PassConfig.multiplier(gain, function(pass)
		return isActive(player, pass)
	end)
end

-- Fin de l'invite d'achat : seulement un signal pour revérifier, jamais une preuve d'achat
local function onPromptFinished(player: Player, passId: number, purchased: boolean)
	local pass = PassConfig.getById(passId)
	if pass == nil or not purchased or isActive(player, pass) then
		return
	end
	for _ = 1, PURCHASE_CHECKS do
		check(player, pass)
		if isActive(player, pass) then
			progressEvent:FireClient(
				player,
				"Notice",
				`{pass.icon} {pass.displayName} is active! Thank you!`,
				"Purchase"
			)
			return
		end
		task.wait(2)
		if player.Parent == nil then
			return
		end
	end
end

-- Menu Test (Studio) : active ou coupe un pass, sans achat
function PassService.debugToggle(player: Player, key: string)
	if not RunService:IsStudio() then
		return
	end
	for _, pass in PassConfig.PASSES do
		if pass.key == key then
			local fake = simulated[player] or {}
			fake[key] = not isActive(player, pass)
			simulated[player] = fake
			check(player, pass)
		end
	end
end

function PassService.init()
	progressEvent = Remotes.getEvent("ProgressEvent")
	local seen: { [number]: boolean } = {}
	for _, pass in PassConfig.PASSES do
		if pass.passId ~= 0 then
			assert(not seen[pass.passId], `[PassService] Id de pass en double : {pass.passId}`)
			seen[pass.passId] = true
		end
	end
end

function PassService.start()
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(onPromptFinished)
	Players.PlayerAdded:Connect(checkAll)
	Players.PlayerRemoving:Connect(function(player)
		simulated[player] = nil
	end)
	while true do
		for _, player in Players:GetPlayers() do
			task.spawn(checkAll, player)
		end
		task.wait(PassConfig.REFRESH)
	end
end

return PassService
