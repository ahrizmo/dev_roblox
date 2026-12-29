--!strict
-- ThanksController : montre le cadeau de remerciement (ThanksPopup) quand le joueur est tranquille : ni capture, ni combat, ni
-- fenêtre ouverte. Une seule fois par session ; ignoré ou fermé, il revient à la session suivante.

local AvatarEditorService = game:GetService("AvatarEditorService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattleController = require(script.Parent.BattleController)
local CaptureSceneController = require(script.Parent.CaptureSceneController)
local ChestOpening = require(script.Parent.Parent.Effects.ChestOpening)
local Constants = require(ReplicatedStorage.Shared.Constants)
local ProgressFeed = require(script.Parent.Parent.ProgressFeed)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)
local ThanksPopup = require(script.Parent.Parent.UI.ThanksPopup)
local Window = require(script.Parent.Parent.UI.Window)

local ThanksController = {}

local CALM_TIME = 6 -- s de tranquillité avant de l'afficher : la carte des gains a eu le temps de partir
local SHOWN_TIME = 25 -- s à l'écran sans réponse
local STEP = 0.25

local player = Players.LocalPlayer
local token = 0

local function isCalm(): boolean
	return player:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) ~= true
		and not CaptureSceneController.isActive()
		and not ChestOpening.isPlaying()
		and not Window.isAnyOpen()
		and BattleController.getState().lane == 0
end

-- Fenêtre de Roblox « ajouter aux favoris » (aucune fenêtre équivalente n'existe pour le like). Le cadeau est déjà
-- demandé : la réponse du joueur n'y change rien, elle n'est ni lue ni envoyée au serveur.
local function promptFavorite()
	local ok, message = pcall(function()
		AvatarEditorService:PromptSetFavorite(game.PlaceId, Enum.AvatarItemType.Asset, true)
	end)
	if not ok then
		warn(`[ThanksController] favori indisponible : {message}`)
	end
end

local function stop()
	token += 1
	ThanksPopup.hide()
end

-- Attend un moment calme, affiche ; s'efface dès que le joueur fait autre chose, puis revient pour le temps restant
local function run()
	token += 1
	local mine = token
	local calm, left = 0, SHOWN_TIME
	while token == mine and left > 0 do
		if not isCalm() then
			calm = 0
			ThanksPopup.hide()
		elseif ThanksPopup.isShown() then
			left -= STEP
		else
			calm += STEP
			if calm >= CALM_TIME then
				ThanksPopup.show(function()
					stop()
					Remotes.getEvent("RequestThanksGift"):FireServer()
					promptFavorite()
				end, function()
					SoundPlayer.play("UiClick")
					stop()
				end)
			end
		end
		task.wait(STEP)
	end
	if token == mine then
		stop()
	end
end

function ThanksController.init()
	ThanksPopup.mount(player:WaitForChild("PlayerGui") :: PlayerGui)
end

function ThanksController.start()
	ProgressFeed.connect(function(section: unknown, payload: unknown)
		if section ~= "Thanks" or typeof(payload) ~= "table" then
			return
		end
		if (payload :: any).ready == true then
			task.spawn(run)
		else
			stop()
		end
	end)
end

return ThanksController
