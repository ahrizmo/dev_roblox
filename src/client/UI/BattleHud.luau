--!strict
-- BattleHud : interface minimale du champ de bataille (version fonctionnelle, sans finition).
-- - Bandeau en haut au centre quand le joueur défend une voie : vague, PV de la base, ennemis restants, record,
--   boutons « Lancer la vague » et « Quitter ».
-- - Fenêtre de choix du monstre d'un emplacement (espèces capturées, force selon la rareté).
-- Purement visuel : tout est décidé par BattleService.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattleLogic = require(ReplicatedStorage.Shared.Modules.BattleLogic)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

export type Callbacks = {
	start: () -> (),
	leave: () -> (),
	place: (slot: number, monsterId: string) -> (),
	remove: (slot: number) -> (),
}

local BattleHud = {}

local frame: Frame? = nil
local infoLabel: TextLabel? = nil
local startButton: TextButton? = nil

local function makeButton(parent: Instance, text: string, color: Color3, position: UDim2, onClick: () -> ()): TextButton
	local button = Instance.new("TextButton")
	button.AnchorPoint = Vector2.new(0.5, 0)
	button.Position = position
	button.Size = UDim2.fromOffset(190, 36)
	button.BackgroundColor3 = color
	button.Font = Theme.FONT_BOLD
	button.TextSize = 17
	button.TextColor3 = Theme.COLORS.TEXT
	button.Text = text
	button.Parent = parent
	Theme.corner(button)
	Theme.outline(button)
	Theme.textOutline(button, 0.4)
	button.Activated:Connect(function()
		onClick()
	end)
	return button
end

function BattleHud.mount(playerGui: PlayerGui, callbacks: Callbacks)
	local screen = Instance.new("ScreenGui")
	screen.Name = "BattleHud"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 4

	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0)
	f.Position = UDim2.new(0.5, 0, 0, 56)
	f.Size = UDim2.fromOffset(420, 96)
	f.BackgroundColor3 = Theme.COLORS.BG
	f.Visible = false
	f.Parent = screen
	Theme.corner(f)
	Theme.outline(f)

	local label = Instance.new("TextLabel")
	label.Position = UDim2.fromOffset(10, 6)
	label.Size = UDim2.new(1, -20, 0, 40)
	label.BackgroundTransparency = 1
	label.Font = Theme.FONT_BOLD
	label.TextSize = 17
	label.TextColor3 = Theme.COLORS.TEXT
	label.TextWrapped = true
	label.RichText = true
	label.Text = ""
	label.Parent = f

	startButton = makeButton(f, "▶ Lancer la vague", Theme.COLORS.GREEN, UDim2.new(0.27, 0, 0, 52), callbacks.start)
	makeButton(f, "Quitter", Theme.COLORS.RED, UDim2.new(0.73, 0, 0, 52), callbacks.leave)

	screen.Parent = playerGui
	frame = f
	infoLabel = label
end

function BattleHud.update(state: Remotes.BattleState)
	local f, label, start = frame, infoLabel, startButton
	if f == nil or label == nil or start == nil then
		return
	end
	f.Visible = state.lane ~= 0
	if state.lane == 0 then
		return
	end
	local status = if state.running
		then `Vague {state.wave} en cours · {state.enemiesLeft} ennemi(s)`
		else `Prêt · vague {state.wave + 1} ensuite`
	label.Text =
		`⚔ Voie {state.lane} · {status}\n❤ Base {state.baseHp}/{state.maxHp} · Record : vague {state.bestWave}`
	start.Visible = not state.running
	start.Text = `▶ Lancer la vague {state.wave + 1}`
end

-- Fenêtre de choix du monstre de l'emplacement `slot`.
function BattleHud.openSlotPicker(state: Remotes.BattleState, slot: number, callbacks: Callbacks)
	local container = Window.open("battleSlot", `Emplacement {slot}`)
	if container == nil then
		return
	end
	local current = state.slots[slot] or ""
	if current ~= "" then
		local def = MonsterConfig.get(current)
		Window.label(container, `Posé : <b>{if def then def.displayName else current}</b>`, 16)
		Window.button(container, {
			text = "Retirer ce monstre",
			enabled = true,
			color = Theme.COLORS.RED,
			onClick = function()
				callbacks.remove(slot)
				Window.close()
			end,
		})
	end
	if #state.owned == 0 then
		Window.label(
			container,
			"Capture des monstres dans les mondes pour pouvoir les poser ici.",
			16,
			Window.COLOR_MUTED
		)
		return
	end
	Window.label(
		container,
		"Une même espèce une seule fois par voie. Force selon la rareté :",
		15,
		Window.COLOR_MUTED
	)
	local placedElsewhere: { [string]: boolean } = {}
	for index, id in state.slots do
		if id ~= "" and index ~= slot then
			placedElsewhere[id] = true
		end
	end
	for _, id in state.owned do
		local def = MonsterConfig.get(id)
		if def then
			local rarity = RarityConfig.get(def.rarity)
			local stats = BattleLogic.defenderStats(def.rarity)
			local busy = placedElsewhere[id] == true or id == current
			Window.button(container, {
				text = `{def.displayName} ({rarity.displayName}) · {stats.damage} dégâts / {stats.cooldown} s · portée {stats.range}`
					.. (if busy then " · déjà posé" else ""),
				enabled = not busy,
				color = Theme.darken(rarity.color, 0.25),
				onClick = function()
					callbacks.place(slot, id)
					Window.close()
				end,
			})
		end
	end
end

return BattleHud
