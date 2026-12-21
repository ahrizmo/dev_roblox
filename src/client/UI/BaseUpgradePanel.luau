--!strict
-- BaseUpgradePanel : fenêtre du mécanicien de la base (niveau, socles utilisables, prochain niveau et son prix).
-- Le bouton n'envoie qu'une demande sans argument (RequestBaseUpgrade) : BaseService retrouve la base du joueur,
-- vérifie la proximité du mécanicien et le solde, puis débite les pièces.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseConfig = require(ReplicatedStorage.Shared.Config.BaseConfig)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

local BaseUpgradePanel = {}

local ICON = EconomyConfig.CURRENCY_ICON

function BaseUpgradePanel.render(container: Instance, state: Remotes.BaseState, coins: number, upgrade: () -> ())
	if state.lane == 0 then
		Window.label(container, "Tu n'as pas de base sur ce serveur (toutes sont prises).", 16, Window.COLOR_MUTED)
		return
	end
	Window.label(container, `<b>BASE {state.lane}</b> · niveau {state.level} / {state.maxLevel}`, 20, nil, true)
	Window.progressBar(
		container,
		state.level / state.maxLevel,
		Theme.COLORS.GREEN,
		`Socles utilisables : {state.level} / {state.maxLevel}`
	)
	Window.label(container, `Décor actuel : {BaseConfig.LEVEL_DECOR[state.level] or ""}`, 15, Window.COLOR_MUTED)

	local cost = state.nextCost
	if cost == nil then
		Window.label(container, "🏆 Ta base est au niveau maximal. Bravo !", 17, Theme.COLORS.GREEN, true)
		return
	end
	local nextLevel = state.level + 1
	Window.label(
		container,
		`<b>Niveau {nextLevel}</b> : +1 socle (socle {nextLevel}) · {BaseConfig.LEVEL_DECOR[nextLevel] or ""}`,
		16
	)
	Window.label(container, `Solde : <b>{coins} {ICON}</b>`, 15, Window.COLOR_MUTED)
	local affordable = coins >= cost
	Window.button(container, {
		text = if affordable then `Améliorer : {cost} {ICON}` else `Il manque {cost - coins} {ICON}`,
		enabled = affordable,
		color = Theme.COLORS.GREEN,
		onClick = upgrade,
	})
	Window.label(
		container,
		"Pièces gagnées en jeu uniquement. Les monstres posés restent invincibles : améliorer ajoute des socles.",
		13,
		Window.COLOR_MUTED
	)
end

return BaseUpgradePanel
