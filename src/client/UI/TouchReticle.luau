--!strict
-- TouchReticle : viseur « Griffes » et bouton LANCER du grappin (écrans tactiles uniquement).
-- Trois griffes ouvertes et discrètes au repos ; elles se referment en vert sur une cible accrochable, passent au rouge
-- avec une croix si elle est trop loin ou verrouillée. Un anneau montre la recharge. Affichage seul : GrappleController décide.

local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local GrappleConfig = require(game:GetService("ReplicatedStorage").Shared.Config.GrappleConfig)
local Theme = require(script.Parent.Theme)

export type State = "Idle" | "Ready" | "Blocked"

local COLORS: { [State]: Color3 } = {
	Idle = Color3.new(1, 1, 1),
	Ready = Color3.fromRGB(90, 230, 120),
	Blocked = Color3.fromRGB(255, 122, 114),
}
local COLOR_COOLDOWN = Color3.fromRGB(120, 200, 255)
local COLOR_BUTTON = Theme.lighten(Theme.COLORS.PANEL, 0.12)
local IDLE_TRANSPARENCY = 0.25
local OPEN, CLOSED = 19, 13 -- distance des griffes au centre (pixels)
local THICKNESS, SHADOW = 3, 1.5
local TWEEN = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
-- Bouton de saut de Roblox : 70 px sur téléphone, 120 px sur tablette (seuil : 500 px sur le petit côté)
local SMALL_SCREEN = 500

type Ring = (ratio: number) -> ()

local TouchReticle = {}

local reticleGui: ScreenGui? = nil
local buttonGui: ScreenGui? = nil
local fireButton: TextButton? = nil
local claws: { Frame } = {}
local strokes: { Frame } = {} -- traits colorés
local shadows: { Frame } = {} -- mêmes traits, plus larges et sombres (lisibles sur un fond clair)
local cross: { Frame } = {}
local rings: { Ring } = {}
local shownState: State? = nil
local shownRatio = -1

-- Trait arrondi centré en (x, y) par rapport au milieu du parent, avec son ombre.
local function bar(parent: Instance, x: number, y: number, length: number, rotation: number): { Frame }
	local parts = {}
	for index, extra in { SHADOW, 0 } do
		local frame = Instance.new("Frame")
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.new(0.5, x, 0.5, y)
		frame.Size = UDim2.fromOffset(length + extra * 2, THICKNESS + extra * 2)
		frame.Rotation = rotation
		frame.BorderSizePixel = 0
		frame.ZIndex = index
		frame.Parent = parent
		Theme.round(frame)
		if extra > 0 then
			frame.BackgroundColor3 = Theme.COLORS.OUTLINE
			table.insert(shadows, frame)
		else
			table.insert(strokes, frame)
		end
		table.insert(parts, frame)
	end
	return parts
end

-- Anneau de progression (sens horaire depuis le haut) : deux moitiés découpées, dont le dégradé tourne.
local function ring(parent: Instance, size: number): Ring
	local gradients = {}
	local holder = Instance.new("Frame")
	holder.Name = "Cooldown"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromOffset(size, size)
	holder.BackgroundTransparency = 1
	holder.ZIndex = 3
	holder.Parent = parent
	for side = 0, 1 do -- 0 = moitié droite, 1 = moitié gauche
		local half = Instance.new("Frame")
		half.Position = UDim2.fromScale(if side == 0 then 0.5 else 0, 0)
		half.Size = UDim2.fromScale(0.5, 1)
		half.BackgroundTransparency = 1
		half.ClipsDescendants = true
		half.Parent = holder
		local circle = Instance.new("Frame")
		circle.AnchorPoint = Vector2.new(0.5, 0.5)
		circle.Position = UDim2.fromScale(if side == 0 then 0 else 1, 0.5)
		circle.Size = UDim2.fromOffset(size - 8, size - 8)
		circle.BackgroundTransparency = 1
		circle.Parent = half
		Theme.round(circle)
		local stroke = Theme.outline(circle, COLOR_COOLDOWN, THICKNESS)
		local gradient = Instance.new("UIGradient")
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.499, 0),
			NumberSequenceKeypoint.new(0.5, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		gradient.Parent = stroke
		gradients[side] = gradient
	end
	return function(ratio: number)
		holder.Visible = ratio < 1
		local degrees = math.clamp(ratio, 0, 1) * 360
		gradients[0].Rotation = math.min(degrees, 180)
		gradients[1].Rotation = 180 + math.max(degrees - 180, 0)
	end
end

local function buildReticle(gui: ScreenGui): UIScale
	local root = Instance.new("Frame")
	root.Name = "Reticle"
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, GrappleConfig.TOUCH_AIM.HEIGHT)
	root.Size = UDim2.fromOffset(64, 64)
	root.BackgroundTransparency = 1
	root.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = root

	for _, angle in { 0, 120, 240 } do
		local arm = Instance.new("Frame")
		arm.Name = "Arm"
		arm.Size = UDim2.fromScale(1, 1)
		arm.BackgroundTransparency = 1
		arm.Rotation = angle
		arm.Parent = root
		local claw = Instance.new("Frame")
		claw.Name = "Claw"
		claw.AnchorPoint = Vector2.new(0.5, 0.5)
		claw.Position = UDim2.new(0.5, 0, 0.5, -OPEN)
		claw.Size = UDim2.fromOffset(20, 16)
		claw.BackgroundTransparency = 1
		claw.Parent = arm
		bar(claw, -4, 0, 11, -37)
		bar(claw, 4, 0, 11, 37)
		bar(claw, 0, 2, 8, 90)
		table.insert(claws, claw)
	end
	bar(root, 0, 0, THICKNESS, 0) -- point central
	for _, rotation in { 45, -45 } do
		for _, frame in bar(root, 0, 0, 13, rotation) do
			frame.Visible = false
			table.insert(cross, frame)
		end
	end
	table.insert(rings, ring(root, 64))
	return scale
end

local function buildButton(gui: ScreenGui, onFire: () -> ()): TextButton
	local button = Instance.new("TextButton")
	button.Name = "FireButton"
	button.AnchorPoint = Vector2.new(0.5, 1)
	button.AutoButtonColor = false
	button.Selectable = false
	button.BackgroundColor3 = COLOR_BUTTON
	button.BackgroundTransparency = 0.15
	button.Font = Theme.FONT_TITLE
	button.Text = "LANCER"
	button.TextColor3 = Theme.COLORS.TEXT
	button.Parent = gui
	Theme.round(button)
	Theme.outline(button, nil, 3)
	Theme.stroke(button, 2)
	Theme.pressEffect(button)
	-- Dès l'appui (pas au relâchement) : le monstre visé bouge
	button.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			onFire()
		end
	end)
	return button
end

function TouchReticle.mount(playerGui: PlayerGui, onFire: () -> ())
	if reticleGui then
		return
	end
	local aimGui = Instance.new("ScreenGui")
	aimGui.Name = "GrappleReticle"
	aimGui.ResetOnSpawn = false
	-- Zone sûre de l'appareil (sans l'encoche) : même repère que Camera.ViewportSize et ViewportPointToRay
	aimGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	aimGui.DisplayOrder = 3
	aimGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	aimGui.Enabled = false
	local scale = buildReticle(aimGui)

	local touchGui = Instance.new("ScreenGui")
	touchGui.Name = "GrappleFire"
	touchGui.ResetOnSpawn = false
	touchGui.DisplayOrder = 3
	touchGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	touchGui.Enabled = false
	local button = buildButton(touchGui, onFire)

	local camera = Workspace.CurrentCamera
	local function layout()
		local view = if camera then camera.ViewportSize else Vector2.new(800, 360)
		local short = math.min(view.X, view.Y)
		scale.Scale = math.clamp(short / 380, 0.9, 1.5)
		-- Téléphone : à gauche de « Courir » (au-dessus du saut, la carte d'objectif prend la place). Tablette : au-dessus du saut
		if short <= SMALL_SCREEN then
			button.Size = UDim2.fromOffset(74, 74)
			button.Position = UDim2.new(1, -146, 1, -30)
			button.TextSize = 16
		else
			button.Size = UDim2.fromOffset(104, 104)
			button.Position = UDim2.new(1, -110, 1, -224)
			button.TextSize = 22
		end
	end
	layout()
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)
	end

	aimGui.Parent = playerGui
	touchGui.Parent = playerGui
	reticleGui, buttonGui, fireButton = aimGui, touchGui, button
	TouchReticle.setState("Idle")
	TouchReticle.setCooldown(1)
end

function TouchReticle.setVisible(visible: boolean)
	if reticleGui and buttonGui and reticleGui.Enabled ~= visible then
		reticleGui.Enabled = visible
		buttonGui.Enabled = visible
	end
end

function TouchReticle.setState(state: State)
	local button = fireButton
	if button == nil or state == shownState then
		return
	end
	shownState = state
	local transparency = if state == "Idle" then IDLE_TRANSPARENCY else 0
	for _, frame in strokes do
		frame.BackgroundColor3 = COLORS[state]
		frame.BackgroundTransparency = transparency
	end
	for _, frame in shadows do
		frame.BackgroundTransparency = 0.45 + transparency
	end
	for _, frame in cross do
		frame.Visible = state == "Blocked"
	end
	local offset = if state == "Ready" then CLOSED else OPEN
	for _, claw in claws do
		TweenService:Create(claw, TWEEN, { Position = UDim2.new(0.5, 0, 0.5, -offset) }):Play()
	end
	button.BackgroundColor3 = if state == "Ready" then Theme.COLORS.GREEN else COLOR_BUTTON
end

-- 0 = vient de tirer, 1 = prêt.
function TouchReticle.setCooldown(ratio: number)
	local value = math.clamp(ratio, 0, 1)
	if value == shownRatio then
		return
	end
	shownRatio = value
	for _, set in rings do
		set(value)
	end
end

return TouchReticle
