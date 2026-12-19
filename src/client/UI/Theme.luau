--!strict
-- Theme : identité visuelle « voxel / arcade » de toute l'interface (choisie le 19/12/2026).
-- Blocs aux coins presque carrés, contour sombre épais, relief dur (reflet en haut, rebord sombre en bas),
-- ombre portée décalée, police pixel pour les titres et les nombres, police grasse lisible pour le texte.
-- Toute couleur ou police d'interface doit venir d'ici : changer le style = changer ce fichier.

local Theme = {}

Theme.COLORS = table.freeze({
	BG = Color3.fromRGB(34, 38, 60), -- fond des fenêtres
	PANEL = Color3.fromRGB(52, 58, 88), -- cartes, cases, barres vides
	PANEL_DARK = Color3.fromRGB(22, 25, 40), -- creux (fond de jauge, ombres internes)
	OUTLINE = Color3.fromRGB(10, 11, 20), -- contours et ombres portées
	TEXT = Color3.fromRGB(248, 248, 252),
	MUTED = Color3.fromRGB(170, 177, 205),
	ACCENT = Color3.fromRGB(255, 196, 40), -- jaune arcade (titres, pièces)
	BLUE = Color3.fromRGB(64, 144, 255), -- bouton par défaut
	GREEN = Color3.fromRGB(86, 200, 92),
	RED = Color3.fromRGB(232, 72, 72),
	ORANGE = Color3.fromRGB(255, 150, 50),
	PURPLE = Color3.fromRGB(165, 110, 255),
	DISABLED = Color3.fromRGB(72, 76, 100),
})

-- Police pixel : titres, nombres, bandeaux courts. Trop large pour les longs textes.
Theme.FONT_TITLE = Enum.Font.Arcade
-- Police grasse lisible (téléphones) : boutons et texte courant.
Theme.FONT_BOLD = Enum.Font.BuilderSansExtraBold
Theme.FONT_BODY = Enum.Font.BuilderSansBold

Theme.CORNER = 4 -- rayon des coins (presque carré = voxel)
Theme.OUTLINE = 3 -- épaisseur du contour
Theme.LIP = 5 -- hauteur du rebord sombre en bas des blocs
Theme.SHADOW = 6 -- décalage de l'ombre portée

-- Couleur plus claire / plus sombre (mélange vers le blanc / le noir).
function Theme.lighten(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), amount)
end

function Theme.darken(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

function Theme.corner(parent: Instance, radius: number?): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or Theme.CORNER)
	c.Parent = parent
	return c
end

-- Contour du bloc (pas du texte).
function Theme.outline(parent: Instance, color: Color3?, thickness: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.LineJoinMode = Enum.LineJoinMode.Miter
	s.Color = color or Theme.COLORS.OUTLINE
	s.Thickness = thickness or Theme.OUTLINE
	s.Parent = parent
	return s
end

-- Contour du texte (lisible sur le décor du jeu).
function Theme.textOutline(label: TextLabel | TextButton, transparency: number?)
	label.TextStrokeColor3 = Theme.COLORS.OUTLINE
	label.TextStrokeTransparency = transparency or 0
end

-- Relief d'un Frame par dégradé à paliers nets : reflet clair en haut, rebord sombre en bas.
-- Le dégradé ne touche que le fond du Frame (pas ses enfants) : sans risque dans une liste ou une grille.
-- `heightPx` = hauteur approximative du bloc, pour garder des paliers de taille constante en pixels.
function Theme.paintBlock(frame: Frame, color: Color3, heightPx: number, topColor: Color3?, topPx: number?): UIGradient
	frame.BackgroundColor3 = Color3.new(1, 1, 1) -- les vraies couleurs sont dans le dégradé
	local existing = frame:FindFirstChild("BlockGradient")
	local gradient: UIGradient
	if existing and existing:IsA("UIGradient") then
		gradient = existing
	else
		gradient = Instance.new("UIGradient")
		gradient.Name = "BlockGradient"
		gradient.Rotation = 90
		gradient.Parent = frame
	end
	local h = math.max(heightPx, 20)
	local top = math.clamp((topPx or 3) / h, 0.01, 0.4)
	local lip = math.clamp(1 - Theme.LIP / h, top + 0.02, 0.99)
	local epsilon = 0.001
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, topColor or Theme.lighten(color, 0.25)),
		ColorSequenceKeypoint.new(top, topColor or Theme.lighten(color, 0.25)),
		ColorSequenceKeypoint.new(top + epsilon, color),
		ColorSequenceKeypoint.new(lip, color),
		ColorSequenceKeypoint.new(lip + epsilon, Theme.darken(color, 0.35)),
		ColorSequenceKeypoint.new(1, Theme.darken(color, 0.35)),
	})
	return gradient
end

-- Relief d'un bouton (TextButton / TextLabel) : un dégradé assombrirait aussi le texte, on ajoute donc
-- deux fines bandes enfants (reflet, rebord). Le texte reste centré, hors des bandes.
function Theme.bevel(button: GuiObject)
	if button:FindFirstChild("Lip") then
		return
	end
	local shine = Instance.new("Frame")
	shine.Name = "Shine"
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BackgroundTransparency = 0.72
	shine.BorderSizePixel = 0
	shine.Position = UDim2.fromOffset(0, 0)
	shine.Size = UDim2.new(1, 0, 0, 3)
	shine.Parent = button
	local lip = Instance.new("Frame")
	lip.Name = "Lip"
	lip.BackgroundColor3 = Color3.new(0, 0, 0)
	lip.BackgroundTransparency = 0.6
	lip.BorderSizePixel = 0
	lip.AnchorPoint = Vector2.new(0, 1)
	lip.Position = UDim2.fromScale(0, 1)
	lip.Size = UDim2.new(1, 0, 0, Theme.LIP)
	lip.Parent = button
	Theme.corner(lip, math.max(Theme.CORNER - 1, 0))
end

-- Bouton enfoncé de quelques pixels au clic (sensation « bloc »).
function Theme.pressEffect(button: GuiButton)
	local scale = Instance.new("UIScale")
	scale.Parent = button
	button.MouseButton1Down:Connect(function()
		scale.Scale = 0.94
	end)
	local function release()
		scale.Scale = 1
	end
	button.MouseButton1Up:Connect(release)
	button.MouseLeave:Connect(release)
end

-- Ombre portée dure : un Frame sombre derrière `target`, à placer dans le même parent.
-- `target` doit être positionné / dimensionné comme l'ombre (même Position, Size, AnchorPoint).
function Theme.shadowFor(target: GuiObject): Frame
	local shadow = Instance.new("Frame")
	shadow.Name = target.Name .. "Shadow"
	shadow.BackgroundColor3 = Theme.COLORS.OUTLINE
	shadow.BackgroundTransparency = 0.25
	shadow.BorderSizePixel = 0
	shadow.AnchorPoint = target.AnchorPoint
	shadow.Position = target.Position + UDim2.fromOffset(Theme.SHADOW, Theme.SHADOW)
	shadow.Size = target.Size
	shadow.ZIndex = target.ZIndex - 1
	shadow.Parent = target.Parent
	Theme.corner(shadow)
	return shadow
end

return table.freeze(Theme)
