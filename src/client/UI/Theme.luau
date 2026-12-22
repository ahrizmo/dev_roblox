--!strict
-- Theme : identité visuelle « cartoon fantasy » de toute l'interface (planche du porteur du projet, 22/12/2026).
-- Panneaux bleu nuit à cadre lumineux arrondi, boutons brillants (vert, bleu, violet, rouge), médaillons d'icônes,
-- titres blancs et nombres jaunes à contour sombre épais.
-- Toute couleur ou police d'interface doit venir d'ici : changer le style = changer ce fichier.

local Workspace = game:GetService("Workspace")

local Theme = {}

Theme.COLORS = table.freeze({
	BG = Color3.fromRGB(22, 33, 66), -- fond des fenêtres
	PANEL = Color3.fromRGB(38, 54, 102), -- cartes, lignes, haut des fenêtres
	PANEL_DARK = Color3.fromRGB(11, 17, 40), -- creux (fond de jauge, pastille de prix)
	OUTLINE = Color3.fromRGB(7, 11, 30), -- contours et ombres
	RIM = Color3.fromRGB(84, 128, 224), -- cadre lumineux des fenêtres
	TEXT = Color3.fromRGB(255, 255, 255),
	MUTED = Color3.fromRGB(186, 200, 235),
	ACCENT = Color3.fromRGB(255, 220, 50), -- jaune (nombres, prix, sections)
	BLUE = Color3.fromRGB(28, 134, 232), -- bouton par défaut
	GREEN = Color3.fromRGB(74, 196, 28), -- action principale, jauges
	RED = Color3.fromRGB(218, 38, 44),
	ORANGE = Color3.fromRGB(245, 146, 30),
	PURPLE = Color3.fromRGB(134, 62, 226),
	GREY = Color3.fromRGB(88, 96, 130), -- action secondaire
	DISABLED = Color3.fromRGB(62, 70, 102),
	WOOD = Color3.fromRGB(120, 72, 38), -- logo
	GOLD = Color3.fromRGB(255, 196, 36), -- pièces, médaillons
	LIME = Color3.fromRGB(104, 214, 30), -- boutons de prix de la Boutique
	SHEET = Color3.fromRGB(20, 21, 36), -- fond sombre des fenêtres à barre de titre
})

-- Police ronde et épaisse : titres, nombres, bandeaux.
Theme.FONT_TITLE = Enum.Font.FredokaOne
-- Police grasse lisible (téléphones) : boutons et texte courant.
Theme.FONT_BOLD = Enum.Font.BuilderSansExtraBold
Theme.FONT_BODY = Enum.Font.BuilderSansBold

Theme.CORNER = 10 -- rayon des coins
Theme.OUTLINE = 2.5 -- épaisseur du contour

-- Couleur plus claire / plus sombre (mélange vers le blanc / le noir).
function Theme.lighten(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), amount)
end

function Theme.darken(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

-- Couleur lisible sur le fond bleu nuit (la rareté « Secret » est presque noire).
function Theme.readable(color: Color3): Color3
	local luminance = 0.3 * color.R + 0.59 * color.G + 0.11 * color.B
	return if luminance < 0.2 then Theme.lighten(color, 0.65) else color
end

-- « 12500 » -> « 12 500 » (espace insécable : jamais coupé en fin de ligne)
function Theme.number(value: number): string
	local grouped = tostring(math.floor(value + 0.5)):reverse():gsub("(%d%d%d)", "%1 "):reverse():gsub("^ ", "")
	return (grouped:gsub(" ", "\u{A0}"))
end

function Theme.corner(parent: Instance, radius: number?): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or Theme.CORNER)
	c.Parent = parent
	return c
end

function Theme.round(parent: Instance): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = parent
	return c
end

-- Contour du bloc (pas du texte).
function Theme.outline(parent: Instance, color: Color3?, thickness: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Name = "Outline"
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = color or Theme.COLORS.OUTLINE
	s.Thickness = thickness or Theme.OUTLINE
	s.Parent = parent
	return s
end

-- Contour fin du texte (propriété native, animable avec TextStrokeTransparency).
function Theme.textOutline(label: TextLabel | TextButton, transparency: number?)
	label.TextStrokeColor3 = Theme.COLORS.OUTLINE
	label.TextStrokeTransparency = transparency or 0
end

-- Contour épais du texte (titres, nombres, boutons). Animer `Transparency` du UIStroke renvoyé pour un fondu.
function Theme.stroke(label: TextLabel | TextButton, thickness: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Name = "TextOutline"
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Color = Theme.COLORS.OUTLINE
	s.Thickness = thickness or 2
	s.Parent = label
	return s
end

-- Dégradé vertical d'un fond (la couleur du Frame passe en blanc, les vraies couleurs sont dans le dégradé).
function Theme.gradient(frame: GuiObject, top: Color3, bottom: Color3): UIGradient
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	local existing = frame:FindFirstChild("Fill")
	local gradient = if existing and existing:IsA("UIGradient") then existing else Instance.new("UIGradient")
	gradient.Name = "Fill"
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(top, bottom)
	gradient.Parent = frame
	return gradient
end

-- Panneau : fond bleu nuit en dégradé + contour lumineux.
function Theme.panel(frame: GuiObject, rim: Color3?, tint: Color3?, radius: number?): UIStroke
	local base = tint or Theme.COLORS.PANEL
	Theme.gradient(frame, base, Theme.COLORS.BG)
	Theme.corner(frame, radius)
	return Theme.outline(frame, rim or Theme.COLORS.RIM)
end

-- Cadre métallique du HUD : bord acier, fond bleu nuit, liseré lumineux et ombre portée.
-- Renvoie l'intérieur (où mettre le contenu, ZIndex >= 2) et le liseré. Le ScreenGui doit être en ZIndexBehavior.Sibling.
function Theme.metal(frame: GuiObject, radius: number, glowColor: Color3?): (Frame, UIStroke)
	Theme.gradient(frame, Color3.fromRGB(214, 224, 244), Color3.fromRGB(92, 104, 142))
	Theme.corner(frame, radius)
	Theme.outline(frame)
	local shadow = Instance.new("Frame")
	shadow.Name = "Shadow"
	shadow.Position = UDim2.fromOffset(-2, 3)
	shadow.Size = UDim2.new(1, 4, 1, 4)
	shadow.BackgroundColor3 = Theme.COLORS.OUTLINE
	shadow.BackgroundTransparency = 0.55
	shadow.ZIndex = -1
	shadow.Parent = frame
	Theme.corner(shadow, radius + 2)
	local inner = Instance.new("Frame")
	inner.Name = "Inner"
	inner.Position = UDim2.fromOffset(3, 3)
	inner.Size = UDim2.new(1, -6, 1, -6)
	inner.Parent = frame
	Theme.gradient(inner, Theme.COLORS.PANEL, Theme.COLORS.BG)
	Theme.corner(inner, radius - 3)
	return inner, Theme.outline(inner, glowColor or Theme.COLORS.RIM, 1.5)
end

-- Aspect brillant (boutons, médaillons, jauges) : un calque enfant, clair en haut et sombre en bas, transparent au
-- milieu. La couleur du bouton reste dans BackgroundColor3. Incompatible avec un UIPadding sur le même objet.
function Theme.bevel(button: GuiObject, radius: number?)
	if button:FindFirstChild("Gloss") then
		return
	end
	local gloss = Instance.new("Frame")
	gloss.Name = "Gloss"
	gloss.BackgroundColor3 = Color3.new(1, 1, 1)
	gloss.BorderSizePixel = 0
	gloss.Size = UDim2.fromScale(1, 1)
	gloss.Parent = button
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.501, Color3.new(0, 0, 0)),
		ColorSequenceKeypoint.new(1, Color3.new(0, 0, 0)),
	})
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(0.12, 0.72),
		NumberSequenceKeypoint.new(0.45, 1),
		NumberSequenceKeypoint.new(0.6, 1),
		NumberSequenceKeypoint.new(1, 0.62),
	})
	gradient.Parent = gloss
	if radius then
		Theme.corner(gloss, radius)
	else
		local own = button:FindFirstChildOfClass("UICorner")
		local corner = Theme.corner(gloss)
		if own then
			corner.CornerRadius = own.CornerRadius
		end
	end
end

-- Bouton enfoncé au clic, légèrement agrandi au survol.
function Theme.pressEffect(button: GuiButton)
	local scale = Instance.new("UIScale")
	scale.Parent = button
	button.MouseEnter:Connect(function()
		scale.Scale = 1.03
	end)
	button.MouseButton1Down:Connect(function()
		scale.Scale = 0.94
	end)
	button.MouseButton1Up:Connect(function()
		scale.Scale = 1
	end)
	button.MouseLeave:Connect(function()
		scale.Scale = 1
	end)
end

-- Icône seule (émoji), centrée dans un carré de `size` pixels.
function Theme.icon(parent: Instance, icon: string, size: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = "Icon"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromOffset(size, size)
	label.Font = Theme.FONT_BOLD
	label.TextSize = math.floor(size * 0.82)
	label.TextColor3 = Theme.COLORS.TEXT
	label.Text = icon
	label.Parent = parent
	return label
end

-- Pièce dorée dessinée (l'émoji « pièce » s'affiche comme un logo Robux dans Roblox : ne pas l'utiliser).
function Theme.coin(parent: Instance, size: number): Frame
	local coin = Instance.new("Frame")
	coin.Name = "Coin"
	coin.Size = UDim2.fromOffset(size, size)
	coin.BackgroundColor3 = Theme.COLORS.GOLD
	coin.Parent = parent
	Theme.round(coin)
	Theme.outline(coin, Theme.darken(Theme.COLORS.GOLD, 0.6), math.max(1.5, size / 16))
	local inner = Instance.new("TextLabel")
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.Size = UDim2.fromScale(0.7, 0.7)
	inner.BackgroundColor3 = Theme.darken(Theme.COLORS.GOLD, 0.16)
	inner.Font = Theme.FONT_BOLD
	inner.TextSize = math.floor(size * 0.52)
	inner.TextColor3 = Theme.lighten(Theme.COLORS.GOLD, 0.65)
	inner.Text = "★"
	inner.Parent = coin
	Theme.round(inner)
	Theme.bevel(coin)
	return coin
end

-- Médaillon rond à cadre doré ou coloré (coin des fenêtres, bandeaux du champ de bataille).
-- `parent` reçoit un Frame centré sur `position`.
function Theme.medallion(parent: Instance, icon: string, size: number, position: UDim2, color: Color3?): Frame
	local disc = Instance.new("Frame")
	disc.Name = "Medallion"
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = position
	disc.Size = UDim2.fromOffset(size, size)
	disc.BackgroundColor3 = color or Theme.COLORS.BLUE
	disc.Parent = parent
	Theme.round(disc)
	Theme.outline(disc, Theme.COLORS.OUTLINE, 3)
	Theme.bevel(disc)
	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.new(1, -8, 1, -8)
	ring.BackgroundTransparency = 1
	ring.ZIndex = 2
	ring.Parent = disc
	Theme.round(ring)
	Theme.outline(ring, Theme.lighten(color or Theme.COLORS.BLUE, 0.45), 3)
	local label = Theme.icon(disc, icon, math.floor(size * 0.66))
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.ZIndex = 3
	return disc
end

export type Bar = { frame: Frame, fill: Frame, label: TextLabel }

-- Jauge arrondie : creux sombre, remplissage brillant, texte centré.
function Theme.bar(parent: Instance, height: number, color: Color3): Bar
	local back = Instance.new("Frame")
	back.Name = "Bar"
	back.Size = UDim2.new(1, 0, 0, height)
	back.BackgroundColor3 = Theme.COLORS.PANEL_DARK
	back.Parent = parent
	Theme.corner(back, math.floor(height / 3))
	Theme.outline(back, nil, 2)
	local fill = Instance.new("Frame")
	fill.Name = "BarFill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Parent = back
	Theme.corner(fill, math.floor(height / 3))
	Theme.bevel(fill)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Theme.FONT_BOLD
	label.TextSize = math.max(13, height - 6)
	label.TextColor3 = Theme.COLORS.TEXT
	label.Text = ""
	label.ZIndex = 3
	label.Parent = back
	Theme.stroke(label, 1.5)
	return { frame = back, fill = fill, label = label }
end

function Theme.setBar(bar: Bar, ratio: number, text: string?)
	bar.fill.Size = UDim2.fromScale(math.clamp(ratio, 0, 1), 1)
	bar.fill.Visible = ratio > 0.005
	if text then
		bar.label.Text = text
	end
end

-- Petits écrans (téléphones) : toute l'interface d'un ScreenGui est réduite, sans descendre sous 70 %.
function Theme.autoScale(gui: ScreenGui): UIScale
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = gui
	local camera = Workspace.CurrentCamera
	if camera then
		local function rescale()
			local viewport = camera.ViewportSize
			uiScale.Scale = math.clamp(math.min(viewport.X / 1100, viewport.Y / 620), 0.7, 1)
		end
		rescale()
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	end
	return uiScale
end

return table.freeze(Theme)
