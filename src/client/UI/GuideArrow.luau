--!strict
-- GuideArrow : flèche animée et cadre doré autour du bouton à toucher pour l'objectif en cours (tutoriel guidé).
-- Chaque interface déclare ses boutons avec `register` ; GuideConfig donne à un objectif la liste des boutons à montrer,
-- le plus précis d'abord : le premier visible à l'écran est retenu. Purement visuel, ne prend jamais les clics.

local Players = game:GetService("Players")

local Theme = require(script.Parent.Theme)
local TouchLayout = require(script.Parent.TouchLayout)

local GuideArrow = {}

-- "Window" : dans une fenêtre ; "Hud" : bouton toujours à l'écran, ignoré tant qu'une fenêtre est ouverte
export type Layer = "Window" | "Hud"
type Target = { object: GuiObject, layer: Layer, folded: boolean }

GuideArrow.MAIN_MENU = "mainMenu" -- bouton qui déplie la liste des menus (tactile)

local ARROW_SIZE = 46
local PHONE_ARROW_SIZE = 32 -- plus petite : elle cachait le nom de la tuile du dessous
local GAP = 6 -- entre le bouton et la flèche
local SWING = 9 -- va-et-vient, en pixels
local SPEED = 6 -- rad/s
local MIN_SIZE = 12 -- plus petit : bouton en train d'apparaître
local LEFT_SIDE = 0.4 -- bouton large de la partie gauche de l'écran : flèche à sa droite (liste des menus)

local targets: { [string]: Target } = {}
local layer: ScreenGui? = nil
local arrow: ImageLabel? = nil
local ring: Frame? = nil
local ringStroke: UIStroke? = nil

-- À rappeler à chaque reconstruction du bouton : le dernier déclaré remplace l'ancien.
-- folded = bouton de la liste repliable : s'il est caché, on montre d'abord le bouton qui la déplie.
function GuideArrow.register(id: string, object: GuiObject, where: Layer, folded: boolean?)
	targets[id] = { object = object, layer = where, folded = folded == true }
end

-- Réellement à l'écran : affiché, ainsi que tous ses parents, et pas défilé hors de sa liste
local function isShown(object: GuiObject): boolean
	local size = object.AbsoluteSize
	if not object.Visible or size.X < MIN_SIZE or size.Y < MIN_SIZE then
		return false
	end
	local center = object.AbsolutePosition + size / 2
	local parent = object.Parent
	while parent do
		if parent:IsA("GuiObject") then
			if not parent.Visible then
				return false
			end
			if parent:IsA("ScrollingFrame") then
				local from = parent.AbsolutePosition
				local to = from + parent.AbsoluteSize
				if center.X < from.X or center.X > to.X or center.Y < from.Y or center.Y > to.Y then
					return false
				end
			end
		elseif parent:IsA("ScreenGui") then
			return parent.Enabled and parent.Parent ~= nil
		end
		parent = parent.Parent
	end
	return false -- bouton détruit
end

local function find(ids: { string }, windowOpen: boolean): GuiObject?
	for _, id in ids do
		local target = targets[id]
		if target and (target.layer == "Window") == windowOpen then
			if isShown(target.object) then
				return target.object
			end
			local main = targets[GuideArrow.MAIN_MENU]
			if target.folded and main and isShown(main.object) then
				return main.object
			end
		end
	end
	return nil
end

local function build(): (ScreenGui, ImageLabel, Frame, UIStroke)
	local gui = Instance.new("ScreenGui")
	gui.Name = "GuideArrow"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 22 -- devant les fenêtres (20), sous l'ouverture d'un œuf (60)
	gui.Enabled = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local frame = Instance.new("Frame")
	frame.Name = "Ring"
	frame.BackgroundTransparency = 1
	frame.Parent = gui
	Theme.corner(frame, 12)
	local stroke = Theme.outline(frame, Theme.COLORS.ACCENT, 4)
	local image = Theme.icon(gui, ":up:", ARROW_SIZE) -- taille réglée à chaque image
	image.Name = "Arrow"
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.ZIndex = 2
	return gui, image, frame, stroke
end

-- Appelé à chaque image. ids = boutons de l'objectif (nil = rien à montrer).
function GuideArrow.update(ids: { string }?, windowOpen: boolean)
	local target = if ids then find(ids, windowOpen) else nil
	if target == nil then
		if layer then
			layer.Enabled = false
		end
		return
	end
	if layer == nil then
		layer, arrow, ring, ringStroke = build()
	end
	local gui, image, frame, stroke = layer, arrow, ring, ringStroke
	if gui == nil or image == nil or frame == nil or stroke == nil then
		return
	end
	gui.Enabled = true
	local wave = math.sin(os.clock() * SPEED)
	local size = target.AbsoluteSize
	local from = target.AbsolutePosition - gui.AbsolutePosition
	frame.Position = UDim2.fromOffset(from.X - 3, from.Y - 3)
	frame.Size = UDim2.fromOffset(size.X + 6, size.Y + 6)
	stroke.Transparency = 0.25 + 0.25 * wave

	local screenSize = gui.AbsoluteSize
	local center = from + size / 2
	local arrowSize = if TouchLayout.isPhone() then PHONE_ARROW_SIZE else ARROW_SIZE
	image.Size = UDim2.fromOffset(arrowSize, arrowSize)
	local distance = GAP + arrowSize / 2 + SWING * (wave + 1) / 2
	if size.X > size.Y * 1.5 and center.X < screenSize.X * LEFT_SIDE and not windowOpen then
		image.Position = UDim2.fromOffset(from.X + size.X + distance, center.Y)
		image.Rotation = -90 -- l'image pointe vers le haut
	elseif from.Y + size.Y + arrowSize + GAP + SWING < screenSize.Y then
		image.Position = UDim2.fromOffset(center.X, from.Y + size.Y + distance)
		image.Rotation = 0
	else
		image.Position = UDim2.fromOffset(center.X, from.Y - distance)
		image.Rotation = 180
	end
end

return GuideArrow
