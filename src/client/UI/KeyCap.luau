--!strict
-- KeyCap : touche de clavier ou bouton de manette en relief (reflet, tranche, contour), pour les QTE et les invites.

local Theme = require(script.Parent.Theme)

local KeyCap = {}

-- Tranche sombre sous une touche : prend toujours la couleur de la touche, assombrie.
-- Enfant de la touche : seulement dans un ScreenGui en ZIndexBehavior.Global (en Sibling, elle passerait devant).
function KeyCap.edge(key: GuiObject): (Frame, UIStroke)
	local edge = Instance.new("Frame")
	edge.Name = "Edge"
	edge.Size = UDim2.fromScale(1, 1)
	edge.ZIndex = -1 -- derrière la touche
	edge.Parent = key
	local own = key:FindFirstChildOfClass("UICorner")
	Theme.corner(edge).CornerRadius = if own then own.CornerRadius else UDim.new(0, 8)
	local function tint()
		edge.BackgroundColor3 = Theme.darken(key.BackgroundColor3, 0.45)
	end
	tint()
	key:GetPropertyChangedSignal("BackgroundColor3"):Connect(tint)
	return edge, Theme.outline(edge)
end

-- Touche complète, en couches séparées : tranche, face brillante, lettre (ou icône « :tap: »).
function KeyCap.new(parent: Instance, text: string, size: number): Frame
	local key = Instance.new("Frame")
	key.Name = "KeyCap"
	key.Size = UDim2.fromOffset(size, size)
	key.BackgroundTransparency = 1
	key.Parent = parent
	local function layer(name: string, color: Color3, offset: number, zIndex: number): Frame
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.Position = UDim2.fromOffset(0, offset)
		frame.Size = UDim2.fromScale(1, 1)
		frame.BackgroundColor3 = color
		frame.ZIndex = zIndex
		frame.Parent = key
		Theme.corner(frame, math.floor(size * 0.26))
		Theme.outline(frame)
		return frame
	end
	layer("Edge", Theme.darken(Theme.COLORS.BLUE, 0.45), math.floor(size * 0.12), 1)
	Theme.bevel(layer("Face", Theme.COLORS.BLUE, 0, 2))
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Theme.FONT_TITLE
	label.TextSize = math.floor(size * 0.6)
	label.TextColor3 = Theme.COLORS.TEXT
	label.Text = text
	label.ZIndex = 3
	label.Parent = key
	Theme.stroke(label, 2)
	return key
end

return table.freeze(KeyCap)
