--!strict
-- IconText : affiche les icônes de l'interface (IconConfig) au milieu d'un texte, à la place des emojis.
-- Un texte écrit « :lock: Vague 5 » garde une place vide de la bonne largeur, où l'image est posée.
-- - PlayerGui : tous les TextLabel et TextButton sont pris en charge automatiquement (`start`) ;
-- - monde (BillboardGui, SurfaceGui) : poser le tag Constants.TAGS.ICON_TEXT sur le TextLabel, serveur ou client.
-- Les invites (ProximityPrompt) passent aussi par ici : PromptController les affiche dans PlayerGui.

local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Constants = require(ReplicatedStorage.Shared.Constants)
local IconConfig = require(ReplicatedStorage.Shared.Config.IconConfig)

type Label = TextLabel | TextButton
type Placed = { image: ImageLabel, prefix: string, line: number, lineText: string }
type State = { raw: string, shown: string, images: { ImageLabel }, queued: boolean }

local IconText = {}

local TOKEN = ":([%l_%d]+):"
local BLANK = "\u{A0}" -- espace insécable : jamais coupé en fin de ligne
local MARK = "\u{1}" -- repère interne d'une icône pendant la mesure
local SLOT = 1.15 -- place réservée, en hauteurs de texte
local IMAGE = 1.25 -- l'image a une petite marge transparente
local INSET = 4 -- pixels de marge retirés autour de chaque case
local MAX_LINES = 8
local HUGE = Vector2.new(100000, 100000)

local states: { [Label]: State } = {}
local blanks: { [Enum.Font]: string } = {} -- place vide pour chaque police

function IconText.setImage(image: ImageLabel, token: string)
	local icon = IconConfig.ICONS[token:match(TOKEN) or token]
	if icon == nil then
		warn(`[IconText] Icône inconnue : {token}`)
		return
	end
	image.Image = IconConfig.SHEETS[icon.sheet]
	image.ImageRectOffset = Vector2.new(icon.x + INSET, icon.y + INSET)
	image.ImageRectSize = Vector2.one * (IconConfig.CELL - 2 * INSET)
end

local function measure(text: string, size: number, font: Enum.Font): number
	return TextService:GetTextSize(text, size, font, HUGE).X
end

local function blankFor(font: Enum.Font): string
	local known = blanks[font]
	if known then
		return known
	end
	local blank = BLANK:rep(math.max(1, math.ceil(100 * SLOT / math.max(1, measure(BLANK, 100, font)))))
	blanks[font] = blank
	return blank
end

-- Police choisie par FontFace sans équivalent dans Enum.Font : impossible à mesurer, on prend la plus proche
local function fontOf(label: Label): Enum.Font
	return if label.Font == Enum.Font.Unknown then Enum.Font.BuilderSansBold else label.Font
end

local function hasIcon(text: string): boolean
	for name in text:gmatch(TOKEN) do
		if IconConfig.ICONS[name] then
			return true
		end
	end
	return false
end

-- Produit des UIScale au-dessus du texte : TextBounds et AbsoluteSize sont en pixels d'écran
local function scaleOf(label: Label): number
	local scale = 1
	local at: Instance? = label
	while at and at:IsA("GuiBase2d") do
		local own = at:FindFirstChildOfClass("UIScale")
		if own then
			scale *= own.Scale
		end
		at = at.Parent
	end
	return scale
end

-- Lignes affichées, icônes représentées par MARK. Retour à la ligne entre les mots, comme Roblox.
local function wrap(plain: string, blank: string, size: number, font: Enum.Font, width: number): { string }
	local lines: { string } = {}
	for _, paragraph in plain:split("\n") do
		local current: string? = nil
		for _, word in paragraph:split(" ") do
			local candidate = if current then `{current} {word}` else word
			if current and measure(candidate:gsub(MARK, blank) :: any, size, font) > width + 0.5 then
				table.insert(lines, current)
				current = word
			else
				current = candidate
			end
		end
		table.insert(lines, current or "")
	end
	return lines
end

local function place(label: Label, state: State)
	state.queued = false
	local scale = scaleOf(label)
	-- Tout est calculé en pixels d'écran : Roblox écrit à la taille entière inférieure (vérifié en Play)
	local bounds = label.TextBounds
	if #state.images == 0 or bounds.Y <= 0 or label.AbsoluteSize.X <= 0 then
		return
	end
	-- Un UIPadding décale le texte et les enfants de la même façon : seule la taille utile change
	local area = label.AbsoluteSize
	local padding = label:FindFirstChildOfClass("UIPadding")
	if padding then
		local function pixels(value: UDim, side: number): number
			return value.Scale * side + value.Offset * scale
		end
		area -= Vector2.new(
			pixels(padding.PaddingLeft, area.X) + pixels(padding.PaddingRight, area.X),
			pixels(padding.PaddingTop, area.Y) + pixels(padding.PaddingBottom, area.Y)
		)
	end
	if area.X <= 0 or area.Y <= 0 then
		return
	end

	local font = fontOf(label)
	local blank = blankFor(font)
	local plain = state.raw:gsub(TOKEN, function(name: string): string
		return if IconConfig.ICONS[name] then MARK else `:{name}:`
	end)
	if label.RichText then
		plain = plain:gsub("<br%s*/>", "\n"):gsub("<[^>]*>", "")
		plain = plain:gsub("&lt;", "<"):gsub("&gt;", ">"):gsub("&quot;", '"'):gsub("&apos;", "'"):gsub("&amp;", "&")
	end
	local width = if label.TextWrapped or label.TextScaled then area.X else math.huge
	local size, lines = math.max(1, math.floor(label.TextSize * scale)), {} :: { string }
	if label.TextScaled then
		-- Taille réelle inconnue : celle dont le nombre de lignes explique la hauteur affichée
		for count = 1, MAX_LINES do
			size = math.max(1, math.floor(bounds.Y / count))
			lines = wrap(plain, blank, size, font, width)
			if #lines <= count then
				break
			end
		end
	else
		lines = wrap(plain, blank, size, font, width)
	end

	local height = bounds.Y / #lines
	local top = if label.TextYAlignment == Enum.TextYAlignment.Top
		then 0
		elseif label.TextYAlignment == Enum.TextYAlignment.Bottom then area.Y - bounds.Y
		else (area.Y - bounds.Y) / 2
	local slot = measure(blank, size, font)
	-- Label à taille automatique : une icône qui dépasse l'agrandirait, ce qui la replacerait, sans fin
	local automatic = label.AutomaticSize ~= Enum.AutomaticSize.None
	local side = if automatic then math.floor(math.min(size * SLOT, height)) else size * IMAGE
	local index = 0
	for number, line in lines do
		local lineWidth = measure((line:gsub(MARK, blank)), size, font)
		local left = if label.TextXAlignment == Enum.TextXAlignment.Left
			then 0
			elseif label.TextXAlignment == Enum.TextXAlignment.Right then area.X - lineWidth
			else (area.X - lineWidth) / 2
		local from = 1
		while true do
			local at = line:find(MARK, from, true)
			if at == nil then
				break
			end
			index += 1
			local image = state.images[index]
			if image == nil then
				return
			end
			local x = left + measure((line:sub(1, at - 1):gsub(MARK, blank)), size, font) + slot / 2
			local y = top + (number - 0.5) * height
			if automatic then
				image.Position = UDim2.fromOffset(math.max(x, side / 2) / scale, math.max(y, side / 2) / scale)
				image.Size = UDim2.fromOffset(side / scale, side / scale)
			else
				-- En proportions : reste juste quand un panneau du monde change de taille avec la distance
				image.Position = UDim2.fromScale(x / area.X, y / area.Y)
				image.Size = UDim2.fromScale(side / area.X, side / area.Y)
			end
			image.Visible = true
			from = at + 1
		end
	end
end

local function queue(label: Label, state: State)
	if not state.queued and #state.images > 0 then
		state.queued = true
		task.defer(place, label, state)
	end
end

local function refresh(label: Label, state: State)
	local text = label.Text
	if text == state.shown then
		return -- notre propre écriture
	end
	state.raw, state.shown = text, text
	local names: { string } = {}
	if text:find(":", 1, true) and hasIcon(text) then
		local blank = blankFor(fontOf(label))
		state.shown = text:gsub(TOKEN, function(name: string): string
			if IconConfig.ICONS[name] == nil then
				return `:{name}:`
			end
			table.insert(names, name)
			return blank
		end)
	end
	for index = #state.images, #names + 1, -1 do
		state.images[index]:Destroy()
		state.images[index] = nil
	end
	for index, name in names do
		local image = state.images[index]
		if image == nil then
			image = Instance.new("ImageLabel")
			image.Name = "InlineIcon"
			image.AnchorPoint = Vector2.new(0.5, 0.5)
			image.BackgroundTransparency = 1
			image.ImageTransparency = label.TextTransparency
			image.Visible = false -- jusqu'à la première mesure
			image.ZIndex = 2
			image.Parent = label
			state.images[index] = image
		end
		IconText.setImage(image, name)
	end
	if state.shown ~= text then
		label.Text = state.shown
	end
	queue(label, state)
end

function IconText.bind(instance: Instance)
	if not (instance:IsA("TextLabel") or instance:IsA("TextButton")) or states[instance] then
		return
	end
	local label = instance :: Label
	local state: State = { raw = "", shown = "", images = {}, queued = false }
	states[label] = state
	label:GetPropertyChangedSignal("Text"):Connect(function()
		refresh(label, state)
	end)
	for _, property in { "TextBounds", "AbsoluteSize", "TextSize", "TextXAlignment", "TextYAlignment" } do
		label:GetPropertyChangedSignal(property):Connect(function()
			queue(label, state)
		end)
	end
	label:GetPropertyChangedSignal("TextTransparency"):Connect(function()
		for _, image in state.images do
			image.ImageTransparency = label.TextTransparency
		end
	end)
	label.Destroying:Connect(function()
		states[label] = nil
	end)
	refresh(label, state)
end

function IconText.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	playerGui.DescendantAdded:Connect(IconText.bind)
	for _, instance in playerGui:GetDescendants() do
		IconText.bind(instance)
	end
	local tag = Constants.TAGS.ICON_TEXT
	CollectionService:GetInstanceAddedSignal(tag):Connect(IconText.bind)
	for _, instance in CollectionService:GetTagged(tag) do
		IconText.bind(instance)
	end
	task.spawn(function()
		local images = {}
		for _, sheet in IconConfig.SHEETS do
			local image = Instance.new("ImageLabel")
			image.Image = sheet
			table.insert(images, image)
		end
		ContentProvider:PreloadAsync(images)
	end)
end

return IconText
