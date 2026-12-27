--!strict
-- DifficultyBadge : pastille « FACILE / MOYEN / DIFFICILE / EXTRÊME / IMPOSSIBLE », jamais de pourcentage. Utilisée par la visée
-- (UI/GrappleHud) et le panneau de capture (UI/CaptureGui). Niveaux, textes et couleurs : CaptureConfig.DIFFICULTY_LEVELS.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local CaptureConfig = require(ReplicatedStorage.Shared.Config.CaptureConfig)
local Theme = require(script.Parent.Theme)

local APPEAR = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local BACKGROUND_TRANSPARENCY = 0.15

export type Badge = {
	frame: Frame,
	-- nil = masquée. L'apparition est rejouée si le niveau change, ou si `replay` est vrai (nouvelle cible).
	set: (level: CaptureConfig.DifficultyLevel?, replay: boolean?) -> (),
}

local DifficultyBadge = {}

-- zIndex : donné aussi au texte, sinon il passerait sous le fond dans un ScreenGui en ZIndexBehavior.Global.
function DifficultyBadge.new(parent: Instance, width: number, height: number, zIndex: number?): Badge
	local frame = Instance.new("Frame")
	frame.Name = "Difficulty"
	frame.Size = UDim2.fromOffset(width, height)
	frame.BackgroundColor3 = Theme.COLORS.PANEL_DARK
	frame.ZIndex = zIndex or 1
	frame.Visible = false
	frame.Parent = parent
	Theme.round(frame)
	local border = Theme.outline(frame, nil, 2)
	local scale = Instance.new("UIScale")
	scale.Parent = frame

	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.new(1, -16, 1, -4)
	label.BackgroundTransparency = 1
	label.Font = Theme.FONT_TITLE
	label.TextScaled = true
	label.ZIndex = frame.ZIndex
	label.Parent = frame

	local shown: CaptureConfig.DifficultyLevel? = nil
	local function set(level: CaptureConfig.DifficultyLevel?, replay: boolean?)
		if level == shown and not (replay and level) then
			return
		end
		shown = level
		frame.Visible = level ~= nil
		if level == nil then
			return
		end
		label.Text = level.label
		label.TextColor3 = level.color
		border.Color = level.color
		scale.Scale = 0.8
		frame.BackgroundTransparency = 1
		label.TextTransparency = 1
		border.Transparency = 1
		TweenService:Create(scale, APPEAR, { Scale = 1 }):Play()
		TweenService:Create(frame, APPEAR, { BackgroundTransparency = BACKGROUND_TRANSPARENCY }):Play()
		TweenService:Create(label, APPEAR, { TextTransparency = 0 }):Play()
		TweenService:Create(border, APPEAR, { Transparency = 0 }):Play()
	end
	return { frame = frame, set = set }
end

return DifficultyBadge
