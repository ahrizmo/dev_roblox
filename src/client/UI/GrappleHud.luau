--!strict
-- GrappleHud : retours visuels de visée et de recharge du grappin (client uniquement).
-- - Surbrillance de la cible survolée : verte si à portée, rouge sinon (+ « Hors de portée » ou « 🔒 N captures »).
-- - Pastille de difficulté de capture au-dessus du nom du monstre visé (UI/DifficultyBadge).
-- - Petite barre de recharge près du curseur (PC) ou au-dessus de la barre d'endurance (tactile).

local Workspace = game:GetService("Workspace")

local CaptureConfig = require(game:GetService("ReplicatedStorage").Shared.Config.CaptureConfig)
local DifficultyBadge = require(script.Parent.DifficultyBadge)
local Theme = require(script.Parent.Theme)

local COLOR_IN_RANGE = Color3.fromRGB(90, 230, 120)
local COLOR_OUT_OF_RANGE = Color3.fromRGB(235, 80, 80)
local CURSOR_OFFSET = Vector2.new(0, 26)
-- Étiquette de visée : posée juste au-dessus du nom du monstre (NameTag, 36 px de haut, même décalage en studs)
local LABEL_SIZE = Vector2.new(260, 76)
local LINE_BOTTOM = -28 -- pixels : première ligne de texte, juste au-dessus de la pastille
local LINE_HEIGHT = 22
local LABEL_LIFT = 20 -- pixels entre le centre du nom et le bas de l'étiquette
local LABEL_MAX_HEIGHT = 9 -- studs : reste à l'écran au-dessus d'un monstre géant

local GrappleHud = {}

local highlight: Highlight? = nil
local aimLabel: BillboardGui? = nil
local rangeText: TextLabel? = nil
local adviceLabel: TextLabel? = nil
local badge: DifficultyBadge.Badge? = nil
local aimedTarget: Model? = nil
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
	billboard.Name = "AimLabel"
	billboard.Size = UDim2.fromOffset(LABEL_SIZE.X, LABEL_SIZE.Y)
	billboard.SizeOffset = Vector2.new(0, 0.5 + LABEL_LIFT / LABEL_SIZE.Y)
	billboard.LightInfluence = 0
	billboard.AlwaysOnTop = true
	billboard.ResetOnSpawn = false -- sinon détruit à la première réapparition
	billboard.Enabled = false
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.new(0.5, 0, 1, LINE_BOTTOM)
	label.Size = UDim2.new(1, 0, 0, LINE_HEIGHT)
	label.BackgroundTransparency = 1
	label.Text = "Out of range"
	label.TextColor3 = COLOR_OUT_OF_RANGE
	Theme.textOutline(label)
	label.Font = Theme.FONT_BOLD
	label.TextScaled = true
	label.Parent = billboard
	-- Grappin conseillé : même style que la ligne du dessus, en or
	local advice = label:Clone()
	advice.Name = "Advice"
	advice.TextColor3 = Theme.COLORS.GOLD
	advice.Size = UDim2.new(1, 0, 0, 18)
	advice.Visible = false
	advice.Parent = billboard
	local newBadge = DifficultyBadge.new(billboard, 116, 24)
	newBadge.frame.AnchorPoint = Vector2.new(0.5, 1)
	newBadge.frame.Position = UDim2.new(0.5, 0, 1, -2)
	billboard.Parent = playerGui
	aimLabel, rangeText, adviceLabel, badge = billboard, label, advice, newBadge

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
-- level : difficulté de capture avec le grappin actuel ; advice : grappin conseillé (masqués si la cible est verrouillée).
function GrappleHud.setAimTarget(
	target: Model?,
	inRange: boolean,
	lockText: string?,
	level: CaptureConfig.DifficultyLevel?,
	advice: string?
)
	local hl, billboard, label, difficulty, tip = highlight, aimLabel, rangeText, badge, adviceLabel
	if hl == nil or billboard == nil or label == nil or difficulty == nil or tip == nil then
		return
	end
	local changed = target ~= aimedTarget
	aimedTarget = target
	if target == nil then
		difficulty.set(nil)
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
	billboard.Enabled = part ~= nil
	if part then
		billboard.StudsOffset = Vector3.new(0, math.min(part.Size.Y / 2 + 1.2, LABEL_MAX_HEIGHT), 0)
	end
	label.Visible = not ready
	label.Text = lockText or "Out of range"
	local showAdvice = advice ~= nil and lockText == nil
	tip.Visible = showAdvice
	tip.Text = advice or ""
	label.Position = UDim2.new(0.5, 0, 1, if showAdvice then LINE_BOTTOM - LINE_HEIGHT else LINE_BOTTOM)
	difficulty.set(if lockText then nil else level, changed)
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
