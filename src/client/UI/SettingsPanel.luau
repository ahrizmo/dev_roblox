--!strict
-- SettingsPanel : contenu de la fenêtre « Options » (volumes, qualité des effets, noms des monstres,
-- tremblement de caméra ; boutons tactiles et vibrations sur les appareils concernés).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)
local Theme = require(script.Parent.Theme)
local TouchLayout = require(script.Parent.TouchLayout)
local Window = require(script.Parent.Window)

export type Actions = {
	set: (key: string, value: any) -> (),
}

local SettingsPanel = {}

local EFFECT_LABELS: { [string]: string } = {
	auto = "Auto",
	full = "Full",
	low = "Reduced",
	minimal = "Performance",
}

local function volumeRow(container: Instance, title: string, key: string, value: number, actions: Actions)
	Window.section(container, title)
	Window.progressBar(container, value, Theme.COLORS.BLUE, `{math.floor(value * 100 + 0.5)}%`)
	local step = SettingsConfig.VOLUME_STEP
	Window.buttonRow(container, {
		{
			text = "− 10%",
			enabled = value > 0,
			onClick = function()
				actions.set(key, SettingsConfig.roundVolume(value - step))
			end,
		},
		{
			text = "+ 10%",
			enabled = value < 1,
			onClick = function()
				actions.set(key, SettingsConfig.roundVolume(value + step))
			end,
		},
		{
			text = if value > 0 then "Mute" else "Unmute",
			enabled = true,
			color = Theme.COLORS.GREY,
			onClick = function()
				actions.set(key, if value > 0 then 0 else (SettingsConfig.DEFAULTS :: any)[key])
			end,
		},
	}, 40)
end

local TOUCH_SIZE_LABELS: { [string]: string } = {
	small = "Small",
	normal = "Normal",
	large = "Large",
}

local function touchRows(container: Instance, settings: SettingsConfig.Settings, actions: Actions)
	Window.section(container, `Button size: {TOUCH_SIZE_LABELS[settings.touchSize] or settings.touchSize}`)
	local sizes: { Window.Button } = {}
	for _, size in SettingsConfig.TOUCH_SIZES do
		table.insert(sizes, {
			text = TOUCH_SIZE_LABELS[size],
			enabled = settings.touchSize ~= size,
			color = Theme.COLORS.BLUE,
			onClick = function()
				actions.set("touchSize", size)
			end,
		})
	end
	Window.buttonRow(container, sizes, 40)
	Window.section(container, "Left-handed mode")
	Window.info(container, "Buttons on the left, joystick on the right.")
	Window.button(Window.grid(container, 40), {
		text = if settings.leftHanded then "On :check_light: (turn off)" else "Off (turn on)",
		enabled = true,
		color = Theme.COLORS.GREEN,
		onClick = function()
			actions.set("leftHanded", not settings.leftHanded)
		end,
	})
end

function SettingsPanel.render(
	container: Instance,
	settings: SettingsConfig.Settings,
	level: string, -- niveau réellement appliqué (QualityConfig.Level)
	actions: Actions
)
	if TouchLayout.isTouch() then
		touchRows(container, settings, actions)
	end
	volumeRow(container, "Music", "musicVolume", settings.musicVolume, actions)
	volumeRow(container, "Sound effects", "sfxVolume", settings.sfxVolume, actions)

	Window.section(container, `Visual effects: {EFFECT_LABELS[settings.effects] or settings.effects}`)
	Window.info(
		container,
		"Reduced = fewer particles and lights. Performance = also no shadows or glow "
			.. `(smoothest). Auto = depends on your device. Right now: {EFFECT_LABELS[level] or level}.`
	)
	local effects: { Window.Button } = {}
	for _, mode in SettingsConfig.EFFECTS do
		table.insert(effects, {
			text = EFFECT_LABELS[mode],
			enabled = settings.effects ~= mode,
			color = Theme.COLORS.BLUE,
			onClick = function()
				actions.set("effects", mode)
			end,
		})
	end
	Window.buttonRow(container, effects, 40)

	Window.section(container, "Monster names")
	local names = Window.grid(container, 40)
	Window.button(names, {
		text = if settings.showNames then "Shown :check_light: (hide)" else "Hidden (show)",
		enabled = true,
		color = Theme.COLORS.GREEN,
		onClick = function()
			actions.set("showNames", not settings.showNames)
		end,
	})
	Window.section(container, "Pet signals")
	Window.info(container, "Your active pet moves toward the monsters its scent picks up.")
	Window.button(Window.grid(container, 40), {
		text = if settings.petSignals then "On :check_light: (turn off)" else "Off (turn on)",
		enabled = true,
		color = Theme.COLORS.GREEN,
		onClick = function()
			actions.set("petSignals", not settings.petSignals)
		end,
	})
	Window.section(container, "Camera shake")
	Window.info(
		container,
		"A brief shake when a big monster hits the ground near you. Turn it off if it feels uncomfortable."
	)
	local shake = Window.grid(container, 40)
	Window.button(shake, {
		text = if settings.cameraShake then "On :check_light: (turn off)" else "Off (turn on)",
		enabled = true,
		color = Theme.COLORS.GREEN,
		onClick = function()
			actions.set("cameraShake", not settings.cameraShake)
		end,
	})
	if UserInputService.PreferredInput ~= Enum.PreferredInput.KeyboardAndMouse then
		Window.section(container, "Vibration")
		Window.info(container, "When your grapple hooks a monster and when you miss a key.")
		Window.button(Window.grid(container, 40), {
			text = if settings.vibration then "On :check_light: (turn off)" else "Off (turn on)",
			enabled = true,
			color = Theme.COLORS.GREEN,
			onClick = function()
				actions.set("vibration", not settings.vibration)
			end,
		})
	end
	Window.info(container, "Settings are saved with your progress.")
end

return SettingsPanel
