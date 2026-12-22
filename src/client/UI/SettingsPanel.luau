--!strict
-- SettingsPanel : contenu de la fenêtre « Options » (volumes, qualité des effets, noms des monstres,
-- tremblement de caméra).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)
local Theme = require(script.Parent.Theme)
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
	Window.section(container, title)
	Window.progressBar(container, value, Theme.COLORS.BLUE, `{math.floor(value * 100 + 0.5)} %`)
	local step = SettingsConfig.VOLUME_STEP
	Window.buttonRow(container, {
		{
			text = "− 10 %",
			enabled = value > 0,
			onClick = function()
				actions.set(key, SettingsConfig.roundVolume(value - step))
			end,
		},
		{
			text = "+ 10 %",
			enabled = value < 1,
			onClick = function()
				actions.set(key, SettingsConfig.roundVolume(value + step))
			end,
		},
		{
			text = if value > 0 then "Couper" else "Rétablir",
			enabled = true,
			color = Theme.COLORS.GREY,
			onClick = function()
				actions.set(key, if value > 0 then 0 else (SettingsConfig.DEFAULTS :: any)[key])
			end,
		},
	}, 40)
end

function SettingsPanel.render(
	container: Instance,
	settings: SettingsConfig.Settings,
	isTouch: boolean,
	actions: Actions
)
	volumeRow(container, "Musique", "musicVolume", settings.musicVolume, actions)
	volumeRow(container, "Effets sonores", "sfxVolume", settings.sfxVolume, actions)

	Window.section(container, `Effets visuels : {EFFECT_LABELS[settings.effects] or settings.effects}`)
	Window.info(
		container,
		"Réduits = moins de particules et de lumières, monstres animés de moins loin (plus fluide sur téléphone). "
			.. `Auto = {if isTouch then "réduits sur cet appareil" else "complets sur cet appareil"}.`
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

	Window.section(container, "Noms des monstres")
	local names = Window.grid(container, 40)
	Window.button(names, {
		text = if settings.showNames then "Affichés ✓ (masquer)" else "Masqués (afficher)",
		enabled = true,
		color = Theme.COLORS.GREEN,
		onClick = function()
			actions.set("showNames", not settings.showNames)
		end,
	})
	Window.section(container, "Tremblement de caméra")
	Window.info(
		container,
		"Secousse brève quand un gros monstre frappe le sol près de toi. À couper en cas d'inconfort."
	)
	local shake = Window.grid(container, 40)
	Window.button(shake, {
		text = if settings.cameraShake then "Activé ✓ (couper)" else "Coupé (activer)",
		enabled = true,
		color = Theme.COLORS.GREEN,
		onClick = function()
			actions.set("cameraShake", not settings.cameraShake)
		end,
	})
	Window.info(container, "Les options sont sauvegardées avec ta progression.")
end

return SettingsPanel
