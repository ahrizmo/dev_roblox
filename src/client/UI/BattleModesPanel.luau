--!strict
-- BattleModesPanel : fenêtre du bouton « Combat » (aussi ouverte en arrivant à sa base), choix du mode du champ de bataille (Campagne / Infini) :
-- deux grandes cartes illustrées.
-- Les boutons ne font que demander : le serveur vérifie la base du joueur et décide.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattleDifficulty = require(ReplicatedStorage.Shared.Modules.BattleDifficulty)
local CampaignConfig = require(ReplicatedStorage.Shared.Config.CampaignConfig)
local GuideArrow = require(script.Parent.GuideArrow)
local InfiniteConfig = require(ReplicatedStorage.Shared.Config.InfiniteConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Theme = require(script.Parent.Theme)
local TouchLayout = require(script.Parent.TouchLayout)
local Window = require(script.Parent.Window)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)

export type Actions = {
	join: (mode: string) -> (),
	leave: () -> (),
}

local BattleModesPanel = {}

BattleModesPanel.OPTIONS = table.freeze({
	title = "Battle",
	icon = ":swords:",
	ribbon = Theme.COLORS.RED,
	size = Vector2.new(720, 540),
}) :: Window.Options

local CARD_HEIGHT = 380
local ART_HEIGHT = 168
-- Téléphone : illustration réduite, pour que les boutons JOUER soient visibles sans défiler
local PHONE_CARD_HEIGHT = 290
local PHONE_ART_HEIGHT = 92

local function timeText(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%dm %02ds", s // 60, s % 60)
end

-- Avancée dans le monde en cours : « Forêt enchantée 7/20 »
local function progressText(bestWave: number): string
	if bestWave >= CampaignConfig.LAST_WAVE then
		return " · Campaign complete!"
	end
	local zoneIndex, zoneWave = BattleDifficulty.campaignZone(bestWave + 1)
	local zone = ZoneConfig.getOrdered()[zoneIndex]
	return if zone then ` · {zone.displayName} {zoneWave - 1}/{CampaignConfig.WAVES_PER_ZONE}` else ""
end

type Mode = {
	id: string,
	icon: string,
	color: Color3, -- cadre de la carte
	button: Color3,
	skyTop: Color3,
	skyBottom: Color3,
	text: string,
	recordIcon: string,
	record: string,
	lockedText: string?, -- mode pas encore ouvert : condition affichée à la place de JOUER
}

local function centered(
	parent: Instance,
	text: string,
	size: number,
	y: number,
	height: number,
	color: Color3?
): TextLabel
	local label = Window.label(parent, text, size, color, true)
	label.Position = UDim2.fromOffset(10, y)
	label.Size = UDim2.new(1, -20, 0, height)
	label.TextXAlignment = Enum.TextXAlignment.Center
	return label
end

local function modeCard(row: Instance, index: number, mode: Mode, state: Remotes.BattleState, actions: Actions)
	local phone = TouchLayout.isPhone()
	local artHeight = if phone then PHONE_ART_HEIGHT else ART_HEIGHT
	local iconScale = if phone then 0.46 else 1
	local card = Instance.new("Frame")
	card.Name = mode.id
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Position = UDim2.new((index - 0.5) / 2, 0, 0, 4)
	card.Size = UDim2.new(0.5, -14, 1, -8)
	card.Parent = row
	Theme.panel(card, mode.color, Theme.COLORS.PANEL:Lerp(mode.color, 0.3), 14).Thickness = 4

	-- Illustration : ciel en dégradé, fondu vers le fond de la carte
	local art = Instance.new("Frame")
	art.Name = "Art"
	art.Size = UDim2.new(1, 0, 0, artHeight)
	art.Parent = card
	Theme.corner(art, 14)
	Theme.gradient(art, mode.skyTop, mode.skyBottom).Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.6, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	local icon = Theme.icon(art, mode.icon, 150 * iconScale)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.ImageTransparency = if mode.lockedText then 0.45 else 0

	local title =
		centered(card, if mode.id == "Campaign" then "Campaign Mode" else "Endless Mode", 28, artHeight - 4, 34)
	title.Font = Theme.FONT_TITLE
	centered(card, mode.text, 17, artHeight + 34, if phone then 40 else 62).TextYAlignment = Enum.TextYAlignment.Top
	centered(
		card,
		`{mode.recordIcon}  {mode.record}`,
		17,
		artHeight + (if phone then 76 else 100),
		if phone then 38 else 26
	)

	local current = state.lane ~= 0 and state.mode == mode.id
	local button = Window.button(card, {
		text = if current then "In progress" else mode.lockedText or ":play_light:  PLAY",
		enabled = state.lane == 0 and mode.lockedText == nil,
		color = mode.button,
		onClick = function()
			actions.join(mode.id)
		end,
	})
	button.AnchorPoint = Vector2.new(0.5, 1)
	button.Position = UDim2.new(0.5, 0, 1, -14)
	button.Size = UDim2.new(1, -40, 0, 52)
	button.TextSize = if mode.lockedText then 19 else 25
	if mode.id == "Campaign" and state.lane == 0 then
		GuideArrow.register("playCampaign", button, "Window")
	end
end

function BattleModesPanel.render(container: Instance, state: Remotes.BattleState, hasBase: boolean, actions: Actions)
	local phone = TouchLayout.isPhone()
	if not phone then
		local heading = Window.label(container, "Choose your game mode", 20, nil, true)
		heading.TextXAlignment = Enum.TextXAlignment.Center
	end

	local modes: { Mode } = {
		{
			id = "Campaign",
			icon = ":castle:",
			color = Color3.fromRGB(56, 172, 255),
			button = Theme.COLORS.GREEN,
			skyTop = Color3.fromRGB(64, 150, 240),
			skyBottom = Color3.fromRGB(150, 215, 255),
			text = `{CampaignConfig.WAVES_PER_ZONE} waves per world, with a boss in every wave!`,
			recordIcon = ":trophy:",
			record = `Best wave: {state.bestWave}{progressText(state.bestWave)}`,
		},
		{
			id = "Infinite",
			icon = ":infinity:",
			color = Color3.fromRGB(172, 84, 255),
			button = Theme.COLORS.PURPLE,
			skyTop = Color3.fromRGB(84, 34, 168),
			skyBottom = Color3.fromRGB(120, 60, 200),
			text = "Resume at your best level. Beat bosses to raise it! Win Stars every 20 levels!",
			recordIcon = ":clock:",
			record = `Best: level {state.infiniteBest.level} · {timeText(state.infiniteBest.time)}`,
			lockedText = if InfiniteConfig.isUnlocked(state.bestWave)
				then nil
				else `:lock: Campaign wave {InfiniteConfig.REQUIRED_WAVE}`,
		},
	}
	local row = Window.row(container, if phone then PHONE_CARD_HEIGHT else CARD_HEIGHT)
	for index, mode in modes do
		modeCard(row, index, mode, state, actions)
	end

	if state.lane ~= 0 then
		Window.button(container, {
			text = "Leave the current game",
			enabled = true,
			color = Theme.COLORS.RED,
			onClick = actions.leave,
		})
	elseif not hasBase then
		Window.info(container, "You need a base: claim a free one under its arch, north of the hub.")
	end
end

return BattleModesPanel
