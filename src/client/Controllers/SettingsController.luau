--!strict
-- SettingsController : menu « Options ». Applique les réglages tout de suite (sons, effets, noms) et les envoie
-- au serveur, qui les valide et les sauvegarde dans le profil. Au chargement, le serveur renvoie les réglages.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraShake = require(script.Parent.Parent.Effects.CameraShake)
local Constants = require(ReplicatedStorage.Shared.Constants)
local MenuController = require(script.Parent.MenuController)
local QualityConfig = require(ReplicatedStorage.Shared.Config.QualityConfig)
local QualityManager = require(script.Parent.Parent.Effects.QualityManager)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)
local SettingsPanel = require(script.Parent.Parent.UI.SettingsPanel)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)
local Window = require(script.Parent.Parent.UI.Window)

local MENU_ID = "settings"

local SettingsController = {}

local player = Players.LocalPlayer

local settings: SettingsConfig.Settings = table.clone(SettingsConfig.DEFAULTS) :: any

local function apply()
	SoundPlayer.setVolumes(settings.sfxVolume, settings.musicVolume)
	QualityManager.setEffects(settings.effects)
	QualityManager.setShowNames(settings.showNames)
	CameraShake.setEnabled(settings.cameraShake)
end

local function set(key: string, value: any)
	if not SettingsConfig.validate(key, value) then
		return
	end
	local editable = settings :: { [string]: any }
	editable[key] = value
	apply()
	Remotes.getEvent("RequestSaveSetting"):FireServer(key, value)
	MenuController.refresh(MENU_ID)
end

-- Fluidité mesurée une fois la partie chargée : les images du chargement sont lentes sur tous les téléphones
local function watchFrameRate()
	while player:GetAttribute(Constants.ATTRIBUTES.DATA_LOADED) ~= true do
		player:GetAttributeChangedSignal(Constants.ATTRIBUTES.DATA_LOADED):Wait()
	end
	task.wait(QualityConfig.WATCH_DELAY)
	QualityManager.watchFrameRate(function()
		Window.toast("📱 Mode Performance activé pour plus de fluidité (modifiable dans Options)")
		MenuController.refresh(MENU_ID)
	end)
end

function SettingsController.init()
	apply() -- valeurs par défaut en attendant le profil (effets réduits d'office sur téléphone)
end

function SettingsController.start()
	MenuController.addEntry({
		id = MENU_ID,
		label = "⚙ Options",
		title = "Options",
		options = function()
			return { icon = "⚙", ribbon = Color3.fromRGB(28, 134, 232), size = Vector2.new(640, 600) }
		end,
		order = 5,
		render = function(container)
			SettingsPanel.render(container, settings, QualityManager.getLevel(), { set = set })
		end,
	})
	Remotes.getEvent("ProgressUpdated").OnClientEvent:Connect(function(section: unknown, payload: unknown)
		if section ~= "Settings" or typeof(payload) ~= "table" then
			return
		end
		local incoming = payload :: { [string]: any }
		local editable = settings :: { [string]: any }
		for key in SettingsConfig.DEFAULTS :: any do
			if SettingsConfig.validate(key, incoming[key]) then
				editable[key] = incoming[key]
			end
		end
		apply()
		MenuController.refresh(MENU_ID)
	end)
	task.spawn(watchFrameRate)
end

return SettingsController
