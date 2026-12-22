--!strict
-- GrappleHud : retours visuels de visée et de recharge du grappin (client uniquement).
-- - Surbrillance de la cible survolée : verte si à portée, rouge sinon (+ « Hors de portée » ou « 🔒 N captures »).
-- - Petite barre de recharge près du curseur (PC) ou au-dessus de la barre d'endurance (tactile).

local Workspace = game:GetService("Workspace")

local Theme = require(script.Parent.Theme)

local COLOR_IN_RANGE = Color3.fromRGB(90, 230, 120)
local COLOR_OUT_OF_RANGE = Color3.fromRGB(235, 80, 80)
local CURSOR_OFFSET = Vector2.new(0, 26)

local GrappleHud = {}

local highlight: Highlight? = nil
local rangeLabel: BillboardGui? = nil
local cooldownFrame: Frame? = nil
local cooldownFill: Frame? = nil

function GrappleHud.mount(playerGui: PlayerGui)
	if cooldownFrame then
		return
	end

	local newHighlight = Instance.new("Highlight")
	newHighlight.Name = "AimHighlight"
	newHighlight.FillTransparency = 0.8
	newHighlight.OutlineTransparency = 0
	newHighlight.DepthMode = Enum.HighlightDepthMode.Occluded
	newHighlight.Enabled = false
	newHighlight.Parent = Workspace -- instance créée côté client : reste locale
	highlight = newHighlight

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "AimRangeLabel"
	billboard.Size = UDim2.fromOffset(140, 24)
	billboard.StudsOffset = Vector3.new(0, 5.5, 0)
	billboard.AlwaysOnTop = true
	billboard.Enabled = false
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "Hors de portée"
	label.TextColor3 = COLOR_OUT_OF_RANGE
	Theme.textOutline(label)
	label.Font = Theme.FONT_BOLD
	label.TextScaled = true
	label.Parent = billboard
	billboard.Parent = playerGui
	rangeLabel = billboard

	local gui = Instance.new("ScreenGui")
	gui.Name = "GrappleHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true -- les coordonnées de la souris sont en pixels du viewport
	gui.DisplayOrder = 5

	local frame = Instance.new("Frame")
	frame.Name = "Cooldown"
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Size = UDim2.fromOffset(60, 10)
	frame.BackgroundColor3 = Theme.COLORS.PANEL_DARK
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Parent = gui
	Theme.round(frame)
	Theme.outline(frame, nil, 2)

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.fromRGB(120, 200, 255)
	fill.BorderSizePixel = 0
	fill.Parent = frame
	Theme.round(fill)
	Theme.bevel(fill)

	gui.Parent = playerGui
	cooldownFrame = frame
	cooldownFill = fill
end

-- target = nil pour ne rien surligner. lockText : raison pour laquelle la cible est verrouillée (nil = accrochable).
function GrappleHud.setAimTarget(target: Model?, inRange: boolean, lockText: string?)
	local hl = highlight
	local billboard = rangeLabel
	if hl == nil or billboard == nil then
		return
	end
	if target == nil then
		hl.Enabled = false
		hl.Adornee = nil
		billboard.Enabled = false
		billboard.Adornee = nil :: any -- les définitions de type n'acceptent pas nil, l'API si
		return
	end
	local ready = inRange and lockText == nil
	local color = if ready then COLOR_IN_RANGE else COLOR_OUT_OF_RANGE
	hl.Adornee = target
	hl.OutlineColor = color
	hl.FillColor = color
	hl.Enabled = true
	local part = target.PrimaryPart
	billboard.Adornee = part :: any
	billboard.Enabled = part ~= nil and not ready
	local label = billboard:FindFirstChildOfClass("TextLabel")
	if label then
		label.Text = lockText or "Hors de portée"
	end
end

-- readyRatio : 0 = vient de tirer, 1 = prêt. screenPosition : position du curseur, ou nil (tactile).
function GrappleHud.setCooldown(readyRatio: number, screenPosition: Vector2?)
	local frame = cooldownFrame
	local fill = cooldownFill
	if frame == nil or fill == nil then
		return
	end
	if readyRatio >= 1 then
		frame.Visible = false
		return
	end
	frame.Visible = true
	fill.Size = UDim2.fromScale(math.clamp(readyRatio, 0, 1), 1)
	if screenPosition then
		local position = screenPosition + CURSOR_OFFSET
		frame.Position = UDim2.fromOffset(position.X, position.Y)
	else
		frame.Position = UDim2.new(0.5, 0, 1, -108) -- au-dessus de la barre d'endurance (StaminaBar : 1, -84)
	end
end

return GrappleHud
