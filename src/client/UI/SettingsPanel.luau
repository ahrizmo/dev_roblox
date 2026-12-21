--!strict
-- SettingsPanel : contenu de la fenêtre « Options » (volumes, qualité des effets, noms des monstres,
-- tremblement de caméra).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)
local Window = require(script.Parent.Window)

export type Actions = {
	set: (key: string, value: any) -> (),
}

local SettingsPanel = {}

local EFFECT_LABELS: { [string]: string } = {
	auto = "Auto",
	full = "Complets",
	low = "Réduits",
}

local function volumeRow(container: Instance, title: string, key: string, value: number, actions: Actions)
	Window.label(container, `{title} : <b>{math.floor(value * 100 + 0.5)} %</b>`, 16)
	local row = Window.grid(container, 40)
	local step = SettingsConfig.VOLUME_STEP
	Window.button(row, {
		text = "− 10 %",
		enabled = value > 0,
		onClick = function()
			actions.set(key, SettingsConfig.roundVolume(value - step))
		end,
	})
	Window.button(row, {
		text = "+ 10 %",
		enabled = value < 1,
		onClick = function()
			actions.set(key, SettingsConfig.roundVolume(value + step))
		end,
	})
	Window.button(row, {
		text = if value > 0 then "Couper" else "Rétablir",
		enabled = true,
		color = Color3.fromRGB(110, 115, 140),
		onClick = function()
			actions.set(key, if value > 0 then 0 else (SettingsConfig.DEFAULTS :: any)[key])
		end,
	})
end

function SettingsPanel.render(
	container: Instance,
	settings: SettingsConfig.Settings,
	isTouch: boolean,
	actions: Actions
)
	volumeRow(container, "Musique", "musicVolume", settings.musicVolume, actions)
	volumeRow(container, "Effets sonores", "sfxVolume", settings.sfxVolume, actions)

	Window.label(container, `Effets visuels : <b>{EFFECT_LABELS[settings.effects] or settings.effects}</b>`, 16)
	Window.label(
		container,
		"Réduits = moins de particules et de lumières, monstres animés de moins loin (plus fluide sur téléphone). "
			.. `Auto = {if isTouch then "réduits sur cet appareil" else "complets sur cet appareil"}.`,
		13,
		Window.COLOR_MUTED
	)
	local effects = Window.grid(container, 40)
	for _, mode in SettingsConfig.EFFECTS do
		Window.button(effects, {
			text = EFFECT_LABELS[mode],
			enabled = settings.effects ~= mode,
			color = Color3.fromRGB(80, 140, 255),
			onClick = function()
				actions.set("effects", mode)
			end,
		})
	end

	Window.label(container, "Noms des monstres", 16)
	local names = Window.grid(container, 40)
	Window.button(names, {
		text = if settings.showNames then "Affichés ✓ (masquer)" else "Masqués (afficher)",
		enabled = true,
		color = Color3.fromRGB(70, 170, 110),
		onClick = function()
			actions.set("showNames", not settings.showNames)
		end,
	})
	Window.label(container, "Tremblement de caméra", 16)
	Window.label(
		container,
		"Secousse brève quand un gros monstre frappe le sol près de toi. À couper en cas d'inconfort.",
		13,
		Window.COLOR_MUTED
	)
	local shake = Window.grid(container, 40)
	Window.button(shake, {
		text = if settings.cameraShake then "Activé ✓ (couper)" else "Coupé (activer)",
		enabled = true,
		color = Color3.fromRGB(70, 170, 110),
		onClick = function()
			actions.set("cameraShake", not settings.cameraShake)
		end,
	})
	Window.label(container, "Les options sont sauvegardées avec ta progression.", 13, Window.COLOR_MUTED)
end

return SettingsPanel
