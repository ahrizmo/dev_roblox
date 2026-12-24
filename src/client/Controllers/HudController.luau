--!strict
-- HudController : affichage permanent (pièces) et retours des gains / dépenses envoyés par le serveur.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CaptureGainsHud = require(script.Parent.Parent.UI.CaptureGainsHud)
local CoinsHud = require(script.Parent.Parent.UI.CoinsHud)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)

local HudController = {}

function HudController.init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	CoinsHud.mount(playerGui)
	CaptureGainsHud.mount(playerGui)
end

function HudController.start()
	Remotes.getEvent("CurrencyEvent").OnClientEvent
		:Connect(function(kind: unknown, amount: unknown, reason: unknown, total: unknown, quiet: unknown)
			if typeof(amount) ~= "number" or typeof(total) ~= "number" then
				return
			end
			local text = if typeof(reason) == "string" then reason else ""
			CoinsHud.setTotal(total)
			if kind == "Gained" and quiet ~= true then
				-- Petit délai : laisse le bandeau « Capturé ! » s'afficher d'abord
				task.delay(0.5, function()
					CoinsHud.popGain(amount, text, true)
					SoundPlayer.play("CoinGain")
				end)
			elseif kind == "Spent" then
				CoinsHud.popGain(amount, text, false)
			end
		end)
	Remotes.getEvent("ProgressEvent").OnClientEvent:Connect(function(kind: unknown, gains: unknown)
		if kind == "CaptureGains" and typeof(gains) == "table" then
			-- Laisse le bandeau « Capturé ! » s'afficher d'abord
			task.delay(0.5, function()
				CaptureGainsHud.show(gains :: any)
				SoundPlayer.play("CoinGain")
			end)
		end
	end)
end

return HudController
