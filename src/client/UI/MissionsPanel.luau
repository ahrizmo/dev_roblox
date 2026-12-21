--!strict
-- MissionsPanel : fenêtres du Bureau des missions (missions quotidiennes) et du Pavillon des événements
-- (événement de la semaine). Le client affiche l'état envoyé par le serveur ; les boutons ne font que demander.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local EventConfig = require(ReplicatedStorage.Shared.Config.EventConfig)
local MissionConfig = require(ReplicatedStorage.Shared.Config.MissionConfig)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

export type MissionsState = {
	list: { { id: string, progress: number, claimed: boolean } },
	bonusClaimed: boolean,
	resetAt: number, -- heure serveur du prochain changement
	clockOffset: number, -- heure serveur - heure client
	loaded: boolean,
}

export type EventState = {
	eventId: string,
	progress: number,
	claimedTiers: number,
	endsAt: number,
	clockOffset: number,
	loaded: boolean,
}

local MissionsPanel = {}

local COIN = EconomyConfig.CURRENCY_ICON
local MISSION_COLOR = Color3.fromRGB(90, 180, 255)
local EVENT_COLOR = Color3.fromRGB(255, 120, 200)

-- Durée réelle restante, lisible (« 5 h 12 min », « 3 j 4 h »)
local function remainingText(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local days = math.floor(s / 86400)
	local hours = math.floor((s % 86400) / 3600)
	local minutes = math.ceil((s % 3600) / 60)
	if days > 0 then
		return `{days} j {hours} h`
	elseif hours > 0 then
		return `{hours} h {minutes} min`
	end
	return `{minutes} min`
end

local function rewardText(coins: number, fragments: number): string
	local parts = {}
	if coins > 0 then
		table.insert(parts, `{coins} {COIN}`)
	end
	if fragments > 0 then
		table.insert(parts, `{fragments} fragments`)
	end
	return table.concat(parts, " + ")
end

function MissionsPanel.renderMissions(container: Instance, state: MissionsState, claim: (index: number) -> ())
	if not state.loaded then
		Window.label(container, "Chargement des missions…", 16, Window.COLOR_MUTED)
		return
	end
	local remaining = state.resetAt - (os.time() + state.clockOffset)
	Window.label(
		container,
		`Trois missions par jour, renouvelées à minuit UTC (dans <b>{remainingText(remaining)}</b>). Réclame chaque récompense ici.`,
		15,
		Window.COLOR_MUTED
	)

	local grid = Window.grid(container, 190)
	local claimedCount = 0
	for index, entry in state.list do
		local def = MissionConfig.BY_ID[entry.id]
		if def == nil then
			continue
		end
		local done = entry.progress >= def.target
		if entry.claimed then
			claimedCount += 1
		end
		local card = Window.card(grid, if done then Theme.COLORS.GREEN else MISSION_COLOR, 190, entry.claimed)
		card.LayoutOrder = index
		Window.label(card, `Mission {index}`, 14, MISSION_COLOR, true)
		local text = Window.label(card, def.text, 16, Window.COLOR_TEXT, true)
		text.Size = UDim2.new(1, 0, 0, 42) -- deux lignes
		Window.progressBar(
			card,
			entry.progress / def.target,
			if done then Theme.COLORS.GREEN else MISSION_COLOR,
			`{entry.progress}/{def.target}`
		)
		Window.label(card, `Récompense : {rewardText(def.reward, 0)}`, 14, Theme.COLORS.ACCENT)
		Window.button(card, {
			text = if entry.claimed then "Réclamée ✓" elseif done then "Réclamer" else "En cours",
			enabled = done and not entry.claimed,
			color = Theme.COLORS.GREEN,
			onClick = function()
				claim(index)
			end,
		})
	end

	-- Bonus des trois missions
	local total = MissionConfig.DAILY_COUNT
	local allClaimed = claimedCount >= total
	Window.label(container, "<b>Coffre du jour</b>", 17)
	Window.progressBar(
		container,
		claimedCount / total,
		Theme.COLORS.ACCENT,
		`{claimedCount}/{total} missions réclamées`
	)
	Window.button(container, {
		text = if state.bonusClaimed
			then "Coffre ouvert ✓ · reviens demain"
			else `Ouvrir le coffre · {rewardText(MissionConfig.BONUS_COINS, MissionConfig.BONUS_FRAGMENTS)}`,
		enabled = allClaimed and not state.bonusClaimed,
		color = Theme.COLORS.ORANGE,
		onClick = function()
			claim(0)
		end,
	})
end

function MissionsPanel.renderEvent(container: Instance, state: EventState, claim: () -> ())
	local event = EventConfig.BY_ID[state.eventId]
	if not state.loaded or event == nil then
		Window.label(container, "Chargement de l'événement…", 16, Window.COLOR_MUTED)
		return
	end
	local remaining = state.endsAt - (os.time() + state.clockOffset)
	Window.label(container, `{event.icon} <b>{event.displayName}</b>`, 22, EVENT_COLOR, true)
	Window.label(
		container,
		`{event.description} Bonus : <b>+{math.floor(event.coinBonus * 100 + 0.5)} %</b> de {EconomyConfig.CURRENCY_NAME} sur ces captures.`,
		15
	)
	Window.label(
		container,
		`Un événement différent chaque semaine (changement le lundi à 00:00 UTC, dans {remainingText(remaining)}).`,
		14,
		Window.COLOR_MUTED
	)
	local lastGoal = event.tiers[#event.tiers].goal
	Window.progressBar(
		container,
		state.progress / lastGoal,
		EVENT_COLOR,
		`{state.progress}/{lastGoal} captures comptées`
	)

	local grid = Window.grid(container, 150)
	for index, tier in event.tiers do
		local claimed = index <= state.claimedTiers
		local reached = state.progress >= tier.goal
		local isNext = index == state.claimedTiers + 1
		local card = Window.card(grid, if reached then Theme.COLORS.GREEN else EVENT_COLOR, 150, claimed)
		card.LayoutOrder = index
		Window.label(card, `Palier {index}`, 17, Window.COLOR_TEXT, true)
		Window.label(card, `{tier.goal} captures`, 14, EVENT_COLOR, true)
		Window.label(card, rewardText(tier.coins, tier.fragments), 14, Theme.COLORS.ACCENT)
		Window.button(card, {
			text = if claimed
				then "Réclamé ✓"
				elseif reached and isNext then "Réclamer"
				elseif reached then "Palier précédent d'abord"
				else "À atteindre",
			enabled = reached and isNext,
			color = Theme.COLORS.GREEN,
			onClick = claim,
		})
	end
end

return MissionsPanel
