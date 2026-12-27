--!strict
-- SettingsController : menu « Options ». Applique les réglages tout de suite (sons, effets, noms) et les envoie
-- au serveur, qui les valide et les sauvegarde dans le profil. Au chargement, le serveur renvoie les réglages.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraShake = require(script.Parent.Parent.Effects.CameraShake)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Haptics = require(script.Parent.Parent.Effects.Haptics)
local MenuController = require(script.Parent.MenuController)
local ProgressFeed = require(script.Parent.Parent.ProgressFeed)
local QualityConfig = require(ReplicatedStorage.Shared.Config.QualityConfig)
local QualityManager = require(script.Parent.Parent.Effects.QualityManager)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local RobloxTouchControls = require(script.Parent.Parent.UI.RobloxTouchControls)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)
local SettingsPanel = require(script.Parent.Parent.UI.SettingsPanel)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)
local TouchLayout = require(script.Parent.Parent.UI.TouchLayout)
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
	Haptics.setEnabled(settings.vibration)
	local touchScale = SettingsConfig.TOUCH_SCALES[settings.touchSize]
	TouchLayout.configure(settings.leftHanded, touchScale)
	RobloxTouchControls.configure(settings.leftHanded, touchScale)
end

local function set(key: string, value: any)
	if not SettingsConfig.validate(key, value) then
		return
	end
	local editable = settings :: { [string]: any }
	editable[key] = value
	apply()
	Remotes.getEvent("RequestSaveSetting"):FireServer(key, value)
	if key == "vibration" and value == true then
		Haptics.play("Hook") -- exemple tout de suite
	end
	MenuController.refresh(MENU_ID)
end

-- Fluidité mesurée une fois la partie chargée : les images du chargement sont lentes sur tous les téléphones
local function watchFrameRate()
	while player:GetAttribute(Constants.ATTRIBUTES.DATA_LOADED) ~= true do
		player:GetAttributeChangedSignal(Constants.ATTRIBUTES.DATA_LOADED):Wait()
	end
	task.wait(QualityConfig.WATCH_DELAY)
	QualityManager.watchFrameRate(function()
		Window.toast(":phone: Performance mode enabled for smoother play (change it in Settings)")
		MenuController.refresh(MENU_ID)
	end)
end

function SettingsController.init()
	apply() -- valeurs par défaut en attendant le profil (effets réduits d'office sur téléphone)
end

function SettingsController.start()
	MenuController.addEntry({
		id = MENU_ID,
		label = ":gear: Settings",
		title = "Settings",
		options = function()
			return { icon = ":gear:", ribbon = Color3.fromRGB(28, 134, 232), size = Vector2.new(640, 600) }
		end,
		order = 5,
		render = function(container)
			SettingsPanel.render(container, settings, QualityManager.getLevel(), { set = set })
		end,
	})
	ProgressFeed.connect(function(section: unknown, payload: unknown)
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
	task.spawn(RobloxTouchControls.start)
	task.spawn(watchFrameRate)
end

return SettingsController
