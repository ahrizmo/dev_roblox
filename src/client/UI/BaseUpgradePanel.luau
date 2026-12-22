--!strict
-- BaseUpgradePanel : fenêtre du mécanicien de la base (niveau, socles utilisables, prochain niveau et son prix).
-- Le bouton n'envoie qu'une demande sans argument (RequestBaseUpgrade) : BaseService retrouve la base du joueur,
-- vérifie la proximité du mécanicien et le solde, puis débite les pièces. « Libérer ma base » (RequestBaseRelease,
-- sans argument non plus) rend la base libre : niveau et monstres posés restent sauvegardés.
-- Entraînement : niveau de chaque espèce capturée (RequestMonsterUpgrade avec le seul identifiant ; captures, solde et
-- proximité revérifiés par BaseService avec les mêmes règles, MonsterLevelLogic).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseConfig = require(ReplicatedStorage.Shared.Config.BaseConfig)
local BattleLogic = require(ReplicatedStorage.Shared.Modules.BattleLogic)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local MonsterLevelConfig = require(ReplicatedStorage.Shared.Config.MonsterLevelConfig)
local MonsterLevelLogic = require(ReplicatedStorage.Shared.Modules.MonsterLevelLogic)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

local BaseUpgradePanel = {}

local ICON = EconomyConfig.CURRENCY_ICON

export type Actions = {
	upgrade: () -> (),
	upgradeMonster: (monsterId: string) -> (),
	release: () -> (),
	confirmingRelease: boolean,
}

local function releaseButton(container: Instance, actions: Actions)
	Window.button(container, {
		text = if actions.confirmingRelease then "Confirmer : libérer ma base" else "Libérer ma base",
		enabled = true,
		color = Theme.COLORS.RED,
		onClick = actions.release,
	})
end

local function statsText(rarity: string, level: number): string
	local stats = BattleLogic.defenderStats(rarity, level)
	return `{math.floor(stats.damage + 0.5)} dégâts / {string.format("%.2f", stats.cooldown)} s · portée {stats.range}`
end

-- Une ligne par espèce capturée, de la plus rare à la plus commune
local function renderTraining(container: Instance, state: Remotes.BaseState, coins: number, actions: Actions)
	Window.label(container, "<b>ENTRAÎNEMENT DES MONSTRES</b>", 18, nil, true)
	local monsters = table.clone(state.monsters or {})
	if #monsters == 0 then
		Window.label(container, "Capture des monstres pour pouvoir les entraîner.", 14, Window.COLOR_MUTED)
		return
	end
	table.sort(monsters, function(a, b)
		local defA, defB = MonsterConfig.get(a.id), MonsterConfig.get(b.id)
		local orderA = if defA then RarityConfig.get(defA.rarity).order else 0
		local orderB = if defB then RarityConfig.get(defB.rarity).order else 0
		if orderA ~= orderB then
			return orderA > orderB
		end
		return a.id < b.id
	end)
	Window.label(
		container,
		"Chaque niveau demande des pièces et assez de captures de l'espèce (bestiaire).",
		13,
		Window.COLOR_MUTED
	)
	for _, entry in monsters do
		local def = MonsterConfig.get(entry.id)
		if def then
			local rarity = RarityConfig.get(def.rarity)
			local level = MonsterLevelLogic.clampLevel(entry.level)
			Window.label(
				container,
				`<b>{def.displayName}</b> niv. {level} / {MonsterLevelConfig.LEVEL_MAX} ({rarity.displayName}) · {statsText(
					def.rarity,
					level
				)}`,
				15,
				rarity.color,
				true
			)
			local cost = MonsterLevelLogic.nextCost(def.rarity, level)
			local needed = MonsterLevelLogic.nextCaptures(def.rarity, level)
			if cost == nil or needed == nil then
				Window.label(container, "🏆 Niveau maximal", 14, Theme.COLORS.GREEN)
			else
				local check = MonsterLevelLogic.canUpgrade(def.rarity, level, entry.captures, coins)
				local text = if check == "captures"
					then `Captures : {entry.captures} / {needed} (encore {needed - entry.captures})`
					elseif check == "coins" then `Il manque {cost - coins} {ICON}`
					else `Niveau {level + 1} : {cost} {ICON} → {statsText(def.rarity, level + 1)}`
				Window.button(container, {
					text = text,
					enabled = check == "ok",
					color = Theme.darken(rarity.color, 0.25),
					onClick = function()
						actions.upgradeMonster(entry.id)
					end,
				})
			end
		end
	end
end

function BaseUpgradePanel.render(container: Instance, state: Remotes.BaseState, coins: number, actions: Actions)
	if state.lane == 0 then
		Window.label(
			container,
			"Tu n'as pas encore de base. Va sous l'arche d'une base libre (enseigne « Libre ») et prends-la.",
			16,
			Window.COLOR_MUTED
		)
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
		renderTraining(container, state, coins, actions)
		releaseButton(container, actions)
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
		onClick = actions.upgrade,
	})
	Window.label(
		container,
		"Pièces gagnées en jeu uniquement. Les monstres posés restent invincibles : améliorer ajoute des socles.",
		13,
		Window.COLOR_MUTED
	)
	renderTraining(container, state, coins, actions)
	releaseButton(container, actions)
end

return BaseUpgradePanel
