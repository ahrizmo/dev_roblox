--!strict
-- HudController : affichage permanent (Étoiles, pièces) et retours des gains / dépenses envoyés par le serveur.
-- La pastille d'amis ouvre la fenêtre d'invitation de Roblox.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local CaptureGainsHud = require(script.Parent.Parent.UI.CaptureGainsHud)
local CoinsHud = require(script.Parent.Parent.UI.CoinsHud)
local Constants = require(ReplicatedStorage.Shared.Constants)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local PremiumConfig = require(ReplicatedStorage.Shared.Config.PremiumConfig)
local PurchaseThanksCard = require(script.Parent.Parent.UI.PurchaseThanksCard)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)
local StarBurst = require(script.Parent.Parent.Effects.StarBurst)
local Window = require(script.Parent.Parent.UI.Window)

local HudController = {}

local inviting = false -- demande en cours : un double clic n'ouvre qu'une fenêtre

-- Ouvre l'invitation d'amis de Roblox, si ce joueur y a droit (âge, appareil, réglages du compte)
local function inviteFriends()
	if inviting then
		return
	end
	inviting = true
	SoundPlayer.play("UiClick")
	local player = Players.LocalPlayer
	local ok, allowed = pcall(function()
		return SocialService:CanSendGameInviteAsync(player)
	end)
	local opened = false
	if ok and allowed then
		local options = Instance.new("ExperienceInviteOptions")
		local percent = math.round(EconomyConfig.FRIEND_BONUS_PER_FRIEND * 100)
		options.PromptMessage = `Each friend playing with you: +{percent}% Coins and EXP!`
		opened = pcall(function()
			SocialService:PromptGameInvite(player, options)
		end)
	end
	if not opened then
		Window.toast(":friends: Invites aren't available right now on this account or device.")
	end
	inviting = false
end

-- Remerciement d'un achat en Robux. Il attend la fin du chargement (reçu représenté à la connexion) et d'une capture.
local function thankForPurchase(received: string, withStars: boolean)
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	while
		playerGui:FindFirstChild("LoadingScreen") ~= nil
		or player:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) == true
	do
		task.wait(0.5)
	end
	PurchaseThanksCard.show(received)
	SoundPlayer.play("Purchase")
	if withStars then
		StarBurst.play(CoinsHud.getStarPoint())
	end
end

function HudController.init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	CoinsHud.mount(playerGui)
	CaptureGainsHud.mount(playerGui)
	PurchaseThanksCard.mount(playerGui)
	CoinsHud.onInvite(inviteFriends)
end

function HudController.start()
	Remotes.getEvent("CurrencyEvent").OnClientEvent
		:Connect(
			function(kind: unknown, amount: unknown, reason: unknown, total: unknown, quiet: unknown, silent: unknown)
				if typeof(amount) ~= "number" or typeof(total) ~= "number" then
					return
				end
				local text = if typeof(reason) == "string" then reason else ""
				CoinsHud.setTotal(total)
				if kind == "Gained" and quiet ~= true then
					-- Petit délai : laisse le bandeau « Capturé ! » s'afficher d'abord
					task.delay(0.5, function()
						CoinsHud.popGain(amount, text, true)
						if silent ~= true then
							SoundPlayer.play("CoinGain")
						end
					end)
				elseif kind == "Spent" then
					CoinsHud.popGain(amount, text, false)
				end
			end
		)
	Remotes.getEvent("ProgressEvent").OnClientEvent
		:Connect(function(kind: unknown, gains: unknown, reason: unknown, quiet: unknown)
			if kind == "CaptureGains" and typeof(gains) == "table" then
				-- Laisse le bandeau « Capturé ! » s'afficher d'abord
				task.delay(0.5, function()
					CaptureGainsHud.show(gains :: any)
					SoundPlayer.play("CoinGain")
				end)
			elseif kind == "StarsGained" and typeof(gains) == "number" and quiet ~= true then
				CoinsHud.popGain(
					gains,
					if typeof(reason) == "string" then reason else "",
					true,
					PremiumConfig.CURRENCY_ICON
				)
				SoundPlayer.play("Discovery")
			elseif kind == "PurchaseThanks" and typeof(gains) == "string" then
				thankForPurchase(gains, reason == true)
			elseif kind == "AllQuestsClaimed" and typeof(gains) == "number" then
				CoinsHud.popGain(gains, "All quest rewards", true, PremiumConfig.CURRENCY_ICON)
				SoundPlayer.play("Discovery")
				StarBurst.play(CoinsHud.getStarPoint())
			end
		end)
end

return HudController
