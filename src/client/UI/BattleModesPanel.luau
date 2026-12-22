--!strict
-- BattleModesPanel : fenêtre du bouton « Combat », choix du mode du champ de bataille (Campagne / Infini).
-- Les boutons ne font que demander : le serveur vérifie la base du joueur et décide.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattleConfig = require(ReplicatedStorage.Shared.Config.BattleConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

export type Actions = {
	join: (mode: string) -> (),
	leave: () -> (),
}

local BattleModesPanel = {}

local CARD_HEIGHT = 190

local function timeText(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%d min %02d s", s // 60, s % 60)
end

function BattleModesPanel.render(container: Instance, state: Remotes.BattleState, actions: Actions)
	Window.label(
		container,
		"Pose tes monstres capturés sur ta base et repousse les ennemis. Il te faut une base : prends-en une libre sous son arche, au nord du hub.",
		15,
		Window.COLOR_MUTED
	).Size =
		UDim2.new(1, 0, 0, 42) -- deux lignes

	local grid = Window.grid(container, CARD_HEIGHT)
	local best = state.infiniteBest
	local modes = {
		{
			id = "Campaign",
			icon = "🚩",
			color = Theme.COLORS.RED,
			text = "Vague après vague, un boss à la fin de chacune.",
			record = `Record : vague {state.bestWave}`,
		},
		{
			id = "Infinite",
			icon = "♾",
			color = Theme.COLORS.PURPLE,
			text = "Tiens le plus longtemps possible, sans pause.",
			record = `Record : {timeText(best.time)}`,
		},
	}
	for index, mode in modes do
		local current = state.lane ~= 0 and state.mode == mode.id
		local card = Window.card(grid, mode.color, CARD_HEIGHT)
		card.LayoutOrder = index
		Window.label(card, `{mode.icon} {BattleConfig.MODE_NAMES[mode.id]}`, 19, Window.COLOR_TEXT, true)
		Window.label(card, mode.text, 14, Window.COLOR_MUTED).Size = UDim2.new(1, 0, 0, 54)
		Window.label(card, mode.record, 15, Theme.COLORS.ACCENT, true)
		Window.button(card, {
			text = if current then "En cours" else "Rejoindre",
			enabled = state.lane == 0,
			color = Theme.COLORS.GREEN,
			onClick = function()
				actions.join(mode.id)
			end,
		})
	end

	if state.lane ~= 0 then
		Window.button(container, {
			text = "Quitter la partie en cours",
			enabled = true,
			color = Theme.COLORS.RED,
			onClick = actions.leave,
		})
	end
end

return BattleModesPanel
