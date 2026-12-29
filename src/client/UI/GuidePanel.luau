--!strict
-- GuidePanel : carte de l'objectif en cours (à droite, sous les pièces) et repère vers l'endroit où aller.
-- Un clic sur la carte la réduit à son titre. Tactile : réduite d'office, dépliée quelques secondes à chaque nouvel objectif. Purement visuel : l'état vient de GuideService.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CoinsHud = require(script.Parent.CoinsHud)
local Constants = require(ReplicatedStorage.Shared.Constants)
local GuideArrow = require(script.Parent.GuideArrow)
local GuideConfig = require(ReplicatedStorage.Shared.Config.GuideConfig)
local GuideLogic = require(ReplicatedStorage.Shared.Modules.GuideLogic)
local Theme = require(script.Parent.Theme)
local TouchLayout = require(script.Parent.TouchLayout)
local Window = require(script.Parent.Window)

local WIDTH = 250
local TOUCH_WIDTH = 224
local NARROW_WIDTH = 900 -- comme CoinsHud : sous cette largeur, le compteur de pièces descend
local TOUCH_OPEN_TIME = 7 -- s, carte dépliée à chaque nouvel objectif
local MARKER_HEIGHT = 7 -- studs au-dessus de l'endroit
local MARKER_HIDE_DISTANCE = 14 -- arrivé : le repère s'efface

-- Bords à ne pas dépasser quand l'endroit est hors champ (menus à gauche, carte à droite, barre d'objets en bas)
local EDGE_LEFT, EDGE_RIGHT, EDGE_TOP, EDGE_BOTTOM = 0.17, 0.8, 0.2, 0.78 -- en proportion de l'écran
local TOUCH_EDGE_RIGHT, TOUCH_EDGE_BOTTOM, TOUCH_EDGE_TOP = 0.62, 0.64, 0.38 -- boutons du pouce et de combat, menu

local GuidePanel = {}

type Elements = {
	card: TextButton,
	header: TextLabel,
	title: TextLabel,
	hint: TextLabel,
	reward: Frame,
	rewardLabel: TextLabel,
	bar: Theme.Bar,
	marker: Frame,
	markerLabel: TextLabel,
	arrow: TextLabel,
}

local elements: Elements? = nil
local collapsed = false
local hidden = false
local active = false
local hasBar = false
local place: Vector3? = nil
local shownStep = "" -- objectif affiché (identifiant)
local openToken = 0
local inWave = false
local inLane = false -- partie ouverte sur sa base
local arrows: { string }? = nil -- boutons à montrer pour l'objectif affiché
local openLater = false -- nouvel objectif reçu pendant une vague : carte dépliée à la fin

local function text(parent: Instance, size: number, order: number, font: Enum.Font): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.LayoutOrder = order
	label.Size = UDim2.fromScale(1, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.Font = font
	label.TextSize = size
	label.TextColor3 = Theme.COLORS.TEXT
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = ""
	label.Parent = parent
	return label
end

-- Tactile : ni carte ni repère pendant une vague, l'écran est petit
local function isHidden(): boolean
	return hidden or (inWave and TouchLayout.isTouch())
end

local function applyVisibility()
	local e = elements
	if e == nil then
		return
	end
	e.card.Visible = active and not isHidden()
	e.header.Visible = not (collapsed and TouchLayout.isTouch())
	e.hint.Visible = not collapsed
	e.reward.Visible = not collapsed
	e.bar.frame.Visible = hasBar and not collapsed
end

function GuidePanel.mount(playerGui: PlayerGui)
	local screen = Instance.new("ScreenGui")
	screen.Name = "GuidePanel"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 3
	local screenScale = Theme.autoScale(screen)

	local card = Instance.new("TextButton")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(1, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.AutoButtonColor = false
	card.Text = ""
	card.Visible = false
	card.Parent = screen
	Theme.panel(card, Theme.COLORS.GOLD, nil, 12)
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 10)
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = card
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 5)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = card

	local header = text(card, 13, 1, Theme.FONT_BOLD)
	header.TextColor3 = Theme.COLORS.ACCENT
	local title = text(card, 19, 2, Theme.FONT_TITLE)
	Theme.stroke(title, 1.8)
	local hint = text(card, 15, 3, Theme.FONT_BODY)
	hint.TextColor3 = Theme.COLORS.MUTED
	local bar = Theme.bar(card, 18, Theme.COLORS.GREEN)
	bar.frame.LayoutOrder = 4

	local reward = Instance.new("Frame")
	reward.Name = "Reward"
	reward.BackgroundTransparency = 1
	reward.LayoutOrder = 5
	reward.Size = UDim2.new(1, 0, 0, 22)
	reward.Parent = card
	Theme.coin(reward, 18).Position = UDim2.fromOffset(2, 2)
	local rewardLabel = text(reward, 16, 1, Theme.FONT_TITLE)
	rewardLabel.AutomaticSize = Enum.AutomaticSize.None
	rewardLabel.Position = UDim2.fromOffset(28, 0)
	rewardLabel.Size = UDim2.new(1, -28, 1, 0)
	rewardLabel.TextColor3 = Theme.COLORS.ACCENT

	local function placeCard()
		local touch = TouchLayout.isTouch()
		local camera = Workspace.CurrentCamera
		local width = (if camera then camera.ViewportSize.X else 1280) / screenScale.Scale
		-- Tactile : collée sous les pièces, le pouce droit a besoin de la place. Pièces remontées dans la bande du haut :
		-- la carte aussi.
		local y = if touch and width >= NARROW_WIDTH then 64 else 116
		if TouchLayout.coinsRise(screenScale.Scale) > 0 then
			y = 6
		end
		-- La pastille du bonus d'amis peut allonger le compteur de pièces
		card.Position = UDim2.new(1, -16, 0, math.max(y, CoinsHud.getBottom() + 8))
		card.Size = UDim2.fromOffset(if touch then TOUCH_WIDTH else WIDTH, 0)
	end
	TouchLayout.onChanged(placeCard)
	CoinsHud.onMoved(placeCard)

	card.Activated:Connect(function()
		openToken += 1
		collapsed = not collapsed
		applyVisibility()
	end)
	screen.Parent = playerGui

	-- Repère : placé à l'écran d'après une position (et non une pièce, qui peut ne pas être chargée : streaming)
	local markerScreen = Instance.new("ScreenGui")
	markerScreen.Name = "GuideMarker"
	markerScreen.ResetOnSpawn = false
	markerScreen.IgnoreGuiInset = true -- mêmes coordonnées que WorldToViewportPoint
	markerScreen.DisplayOrder = 2
	markerScreen.Parent = playerGui
	local marker = Instance.new("Frame")
	marker.Name = "Marker"
	marker.AnchorPoint = Vector2.new(0.5, 0.5)
	marker.Size = UDim2.fromOffset(120, 60)
	marker.BackgroundTransparency = 1
	marker.Visible = false
	marker.Parent = markerScreen
	local function markerText(name: string, y: number, size: number): TextLabel
		local label = Instance.new("TextLabel")
		label.Name = name
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.new(0.5, 0, 0, y)
		label.Size = UDim2.fromOffset(size * 5, size)
		label.BackgroundTransparency = 1
		label.Font = Theme.FONT_TITLE
		label.TextSize = size
		label.TextColor3 = Theme.COLORS.ACCENT
		label.Text = ""
		label.Parent = marker
		Theme.stroke(label, 2.5)
		return label
	end
	local markerLabel = markerText("Distance", 12, 22)
	local arrow = markerText("Arrow", 42, 44)
	arrow.Size = UDim2.fromOffset(44, 44)
	arrow.Text = ">" -- pointe à droite à 0° (« ➤ » n'existe pas dans cette police, « ▼ » tourné est ambigu)
	arrow.Rotation = 90

	elements = {
		card = card,
		header = header,
		title = title,
		hint = hint,
		reward = reward,
		rewardLabel = rewardLabel,
		bar = bar,
		marker = marker,
		markerLabel = markerLabel,
		arrow = arrow,
	}
end

-- Tactile : carte dépliée quelques secondes, puis réduite à son titre
local function openForAWhile()
	collapsed = false
	openToken += 1
	local token = openToken
	task.delay(TOUCH_OPEN_TIME, function()
		if token == openToken then
			collapsed = true
			applyVisibility()
		end
	end)
end

-- done = objectifs terminés ; target = endroit où aller (nil = aucun repère) ; sideId = quête annexe affichée à la place
function GuidePanel.show(done: number, progress: number, target: Vector3?, sideId: string?)
	local e = elements
	if e == nil then
		return
	end
	local step: GuideConfig.StepDef? = GuideConfig.STEPS[done + 1]
	local sideHeader: string? = nil
	for _, side in GuideConfig.SIDE_QUESTS do
		if side.step.id == sideId then
			step, sideHeader = side.step, side.header or "BONUS"
		end
	end
	local stepId = if step then step.id else ""
	active = step ~= nil
	place = if step then target else nil
	arrows = if step then step.arrows else nil
	if stepId ~= shownStep then
		shownStep = stepId
		if TouchLayout.isTouch() then
			if inWave then
				openLater = true
			else
				openForAWhile()
			end
		end
	end
	if step then
		hasBar = step.target > 1
		local number, chapter, rank = GuideLogic.chapter(done)
		if sideHeader then
			e.header.Text = sideHeader
		elseif number and chapter then
			e.header.Text = `CHAPTER {number} · {chapter.title} · {rank} / {chapter.count}`
		end
		e.title.Text = step.title
		e.hint.Text = step.hint
		e.rewardLabel.Text = `+{Theme.number(step.reward)}`
		Theme.setBar(e.bar, progress / step.target, `{progress} / {step.target}`)
	end
	applyVisibility()
	GuidePanel.updateMarker()
end

-- Masque tout pendant le mini-jeu de capture (l'écran doit rester libre).
function GuidePanel.setHidden(value: boolean)
	hidden = value
	applyVisibility()
	GuidePanel.updateMarker()
end

-- Vague en cours sur sa base (BattleController)
function GuidePanel.setInWave(value: boolean)
	if value == inWave then
		return
	end
	inWave = value
	if not value and openLater then
		openLater = false
		openForAWhile()
	end
	applyVisibility()
	GuidePanel.updateMarker()
end

-- Partie rejointe : la flèche ne renvoie plus vers le menu Combat (BattleController)
function GuidePanel.setInLane(value: boolean)
	inLane = value
end

-- Boutons utiles là où se trouve le joueur
local function usefulArrows(): { string }?
	if arrows == nil or isHidden() then
		return nil
	end
	local inHub = Players.LocalPlayer:GetAttribute(Constants.ATTRIBUTES.IN_LOBBY) == true
	local useful = {}
	for _, id in arrows do
		if not (id == "returnToHub" and inHub) and not (id == "battle" and inLane) then
			table.insert(useful, id)
		end
	end
	return useful
end

-- Place le repère à l'écran (chaque image). Hors champ : au bord, la flèche tournée vers l'endroit.
function GuidePanel.updateMarker()
	local e = elements
	if e == nil then
		return
	end
	GuideArrow.update(usefulArrows(), Window.isAnyOpen())
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local camera = Workspace.CurrentCamera
	local goal = place
	if goal == nil or isHidden() or camera == nil or root == nil or not root:IsA("BasePart") then
		e.marker.Visible = false
		return
	end
	local distance = (root.Position - goal).Magnitude
	e.marker.Visible = distance > MARKER_HIDE_DISTANCE
	if not e.marker.Visible then
		return
	end
	local meters = `{math.floor(distance + 0.5)} m`
	if e.markerLabel.Text ~= meters then
		e.markerLabel.Text = meters
	end

	local view = camera.ViewportSize
	local point = camera:WorldToViewportPoint(goal + Vector3.new(0, MARKER_HEIGHT, 0))
	local x, y = point.X / view.X, point.Y / view.Y
	local touch = TouchLayout.isTouch()
	local edgeTop = if touch then TOUCH_EDGE_TOP else EDGE_TOP
	local leftHanded = touch and TouchLayout.isLeftHanded()
	local edgeRight = if touch and not leftHanded then TOUCH_EDGE_RIGHT else EDGE_RIGHT
	local edgeLeft = if leftHanded then 1 - TOUCH_EDGE_RIGHT else EDGE_LEFT
	local edgeBottom = if touch then TOUCH_EDGE_BOTTOM else EDGE_BOTTOM
	if point.Z > 0 and x > edgeLeft and x < edgeRight and y > edgeTop and y < edgeBottom then
		e.marker.Position = UDim2.fromScale(x, y)
		e.arrow.Rotation = 90
		return
	end
	-- Direction depuis le centre de l'écran, dans le repère de la caméra (valable aussi derrière elle)
	local offset = camera.CFrame:PointToObjectSpace(goal)
	local direction = Vector2.new(offset.X, if offset.Z < 0 then -offset.Y else math.abs(offset.Z))
	direction = if direction.Magnitude > 0.01 then direction.Unit else Vector2.new(0, 1)
	-- Du centre jusqu'au premier bord rencontré
	local reachX = if direction.X > 0 then (edgeRight - 0.5) * view.X else (0.5 - edgeLeft) * view.X
	local reachY = if direction.Y > 0 then (edgeBottom - 0.5) * view.Y else (0.5 - edgeTop) * view.Y
	local reach =
		math.min(reachX / math.max(math.abs(direction.X), 0.001), reachY / math.max(math.abs(direction.Y), 0.001))
	e.marker.Position = UDim2.fromScale(0.5 + direction.X * reach / view.X, 0.5 + direction.Y * reach / view.Y)
	e.arrow.Rotation = math.deg(math.atan2(direction.Y, direction.X))
end

return GuidePanel
