--!strict
-- ShopPanel : contenu des fenêtres « Boutique » (Premium) et « Boutique cosmétique ». Cosmétique uniquement, sauf le
-- monstres payants (PaidMonsterConfig), toujours en haut de la Boutique, et les Game Passes x2 (PassConfig).
-- Affiche AVANT tout achat : packs d'Étoiles (quantités fixes), et pour la bannière Premium la probabilité exacte
-- de chaque style et le prix du coffre (ShopLogic.chest, la même fonction que le serveur). Jamais de doublon.
-- Joueur restreint (politique Roblox) : la bannière est masquée, seul l'achat direct est proposé.
-- Urgence : uniquement vraie. La rotation des monstres payants (PaidMonster.offer) change réellement à l'heure affichée, serveur compris ;
-- l'étiquette « meilleure offre » est calculée sur les vrais prix.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local AttackConfig = require(ReplicatedStorage.Shared.Config.AttackConfig)
local BattleLogic = require(ReplicatedStorage.Shared.Modules.BattleLogic)
local DefenderRoster = require(ReplicatedStorage.Shared.Modules.DefenderRoster)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local ModelPreview = require(script.Parent.ModelPreview)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local PaidMonster = require(ReplicatedStorage.Shared.Modules.PaidMonster)
local PaidMonsterConfig = require(ReplicatedStorage.Shared.Config.PaidMonsterConfig)
local PassConfig = require(ReplicatedStorage.Shared.Config.PassConfig)
local PremiumConfig = require(ReplicatedStorage.Shared.Config.PremiumConfig)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local ShopArt = require(script.Parent.ShopArt)
local ShopLogic = require(ReplicatedStorage.Shared.Modules.ShopLogic)
local SkinConfig = require(ReplicatedStorage.Shared.Config.SkinConfig)
local Theme = require(script.Parent.Theme)
local TouchLayout = require(script.Parent.TouchLayout)
local Window = require(script.Parent.Window)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)

export type PremiumState = {
	stars: number,
	styles: { [string]: boolean },
	equippedStyle: string,
	skins: { [string]: boolean }, -- skins de grappin possédés (SkinConfig)
	equippedSkin: string,
	paidMonsters: { [string]: boolean }, -- monstres payants possédés (PaidMonsterConfig)
	passes: { [string]: boolean }, -- Game Passes actifs (PassConfig)
	endlessBest: number, -- meilleur niveau du mode Infini
	randomAllowed: boolean,
	policyKnown: boolean,
}

export type Actions = {
	buyProduct: (productId: number) -> (),
	buyPass: (passId: number) -> (),
	pull: (bannerId: string, price: number) -> (), -- price : prix affiché du coffre
	buyStyle: (styleId: string, price: number) -> (), -- price : prix affiché, jamais dépassé par le serveur
	equipStyle: (styleId: string) -> (),
	buySkin: (skinId: string, price: number) -> (), -- price : prix affiché
	equipSkin: (skinId: string) -> (),
	buyMonster: (monsterId: string, price: number) -> (), -- price : prix affiché
	refresh: () -> (), -- redessine la fenêtre (fin de l'offre)
}

export type Result = { id: string }

-- Sections de la Boutique, dans l'ordre de la page : une icône chacune dans la colonne de gauche
export type Section = "Monster" | "Boosts" | "Chest" | "Skins" | "Stars" | "Ropes"

local ShopPanel = {}

local ICON = PremiumConfig.CURRENCY_ICON
local ROBUX = utf8.char(0xE002) -- logo Robux de Roblox
local COLORS = Theme.COLORS
local NIGHT_TOP = Color3.fromRGB(58, 34, 158)
local NIGHT_BOTTOM = Color3.fromRGB(26, 104, 214)
local EARNED_TOP, EARNED_BOTTOM = Color3.fromRGB(38, 44, 92), Color3.fromRGB(16, 18, 46)
local CARD_SIZE = Vector2.new(244, 206)
local NARROW_CARD_WIDTH = 228 -- téléphone en portrait, à côté de la colonne d'icônes : garde deux cartes par ligne
local SKIN_CARD_HEIGHT = 282 -- plus haute : aperçu 3D de l'objet

local function isPhoneLandscape(): boolean
	local camera = Workspace.CurrentCamera
	return TouchLayout.isPhone() and camera ~= nil and camera.ViewportSize.X > camera.ViewportSize.Y
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function percentText(p: number): (string, boolean)
	local exact = p * 100
	-- Politique Roblox : au moins quatre chiffres après le premier non nul
	local decimals = math.max(1, 4 - math.floor(math.log10(math.max(exact, 1e-9)) + 1e-9))
	local shown = string.format(`%.{decimals}f`, exact)
	return shown:gsub("0+$", ""):gsub("%.$", "") .. "%", math.abs((tonumber(shown) or 0) - exact) > 1e-9
end

local function text(
	parent: Instance,
	value: string,
	size: number,
	position: UDim2,
	box: UDim2,
	align: Enum.TextXAlignment?
): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = position
	l.Size = box
	l.Font = Theme.FONT_TITLE
	l.TextScaled = true -- réduit si la place manque (téléphone en portrait), jamais agrandi au-delà de `size`
	l.TextColor3 = COLORS.TEXT
	l.TextXAlignment = align or Enum.TextXAlignment.Center
	l.RichText = true
	l.Text = value
	l.ZIndex = 6
	l.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = size
	limit.Parent = l
	Theme.stroke(l, math.clamp(size / 10, 1.5, 3))
	return l
end

-- Section : pastille sombre centrée entre deux filets
local function section(parent: Instance, title: string): Frame
	local row = Window.row(parent, 40)
	for _, side in { 0, 1 } do
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(side, 0.5)
		line.Position = UDim2.fromScale(side, 0.5)
		line.Size = UDim2.new(0.5, -170, 0, 2)
		line.BackgroundColor3 = COLORS.MUTED
		line.BorderSizePixel = 0
		line.Parent = row
		local fade = Instance.new("UIGradient")
		fade.Transparency = NumberSequence.new(if side == 0 then 1 else 0.3, if side == 0 then 0.3 else 1)
		fade.Parent = line
	end
	local pill = Instance.new("Frame")
	pill.AnchorPoint = Vector2.new(0.5, 0.5)
	pill.Position = UDim2.fromScale(0.5, 0.5)
	pill.Size = UDim2.fromOffset(300, 34)
	pill.Parent = row
	Theme.gradient(pill, Color3.fromRGB(78, 86, 124), Color3.fromRGB(48, 54, 84))
	Theme.corner(pill, 17)
	Theme.outline(pill)
	ShopArt.shine(pill, 17, 0.12)
	text(pill, title, 20, UDim2.fromOffset(12, 4), UDim2.new(1, -24, 1, -8))
	return row
end

-- Fond coloré à rayons d'une carte ou d'une bannière (contenu placé librement par l'appelant)
local function backdrop(parent: Instance, color: Color3, bottom: Color3?, rays: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = "Card"
	frame.ClipsDescendants = false
	frame.Parent = parent
	Theme.gradient(frame, Theme.lighten(color, 0.12), bottom or Theme.darken(color, 0.38))
	Theme.corner(frame, 14)
	ShopArt.sunburst(frame, rays, 14)
	-- Liseré clair à l'intérieur du contour sombre
	local rim = Instance.new("Frame")
	rim.Name = "Rim"
	rim.BackgroundTransparency = 1
	rim.Position = UDim2.fromOffset(2, 2)
	rim.Size = UDim2.new(1, -4, 1, -4)
	rim.Parent = frame
	Theme.corner(rim, 12)
	Theme.outline(rim, Theme.lighten(color, 0.4), 2)
	Theme.outline(frame, nil, 3)
	return frame
end

-- Gros bouton de prix
local function priceButton(parent: Instance, spec: Window.Button, position: UDim2, size: UDim2): TextButton
	local b = Window.button(parent, spec)
	b.Position = position
	b.Size = size
	b.Font = Theme.FONT_TITLE
	b.TextSize = 23
	b.ZIndex = 7
	return b
end

-- Étiquette à cheval sur le haut d'une carte
local function tag(parent: Instance, value: string, color: Color3)
	local t = Instance.new("Frame")
	t.Name = "Tag"
	t.AnchorPoint = Vector2.new(0.5, 0)
	t.Position = UDim2.new(0.5, 0, 0, -8)
	t.Size = UDim2.new(0.82, 0, 0, 28)
	t.BackgroundColor3 = color
	t.ZIndex = 8
	t.Parent = parent
	Theme.corner(t, 14)
	Theme.outline(t)
	Theme.bevel(t)
	text(t, value, 18, UDim2.fromOffset(8, 3), UDim2.new(1, -16, 1, -6))
end

local function cardGrid(parent: Instance, cardHeight: number?): Frame
	local height = cardHeight or CARD_SIZE.Y
	local grid = Window.grid(parent, height)
	local layout = grid:FindFirstChildOfClass("UIGridLayout") :: UIGridLayout
	local narrow = Window.getSide() ~= nil and TouchLayout.isPhone() and not isPhoneLandscape()
	layout.CellSize = UDim2.fromOffset(if narrow then NARROW_CARD_WIDTH else CARD_SIZE.X, height)
	layout.CellPadding = UDim2.fromOffset(14, 18)
	local padding = grid:FindFirstChildOfClass("UIPadding") :: UIPadding
	padding.PaddingTop = UDim.new(0, 10) -- place des étiquettes
	return grid
end

-- Pastille sombre en bas de carte (quantité, rareté et chance)
local function chip(parent: Instance, value: string)
	local c = Instance.new("Frame")
	c.AnchorPoint = Vector2.new(0.5, 1)
	c.Position = UDim2.new(0.5, 0, 1, -60)
	c.Size = UDim2.new(1, -28, 0, 26)
	c.BackgroundColor3 = COLORS.OUTLINE
	c.BackgroundTransparency = 0.5
	c.ZIndex = 6
	c.Parent = parent
	Theme.corner(c, 13)
	text(c, value, 17, UDim2.fromOffset(8, 2), UDim2.new(1, -16, 1, -4))
end

local function artBox(parent: Instance, position: UDim2, size: UDim2): Frame
	local box = Instance.new("Frame")
	box.Name = "Art"
	box.BackgroundTransparency = 1
	box.Position = position
	box.Size = size
	box.ZIndex = 4
	box.Parent = parent
	return box
end

-- Temps restant avant la vraie fin d'une offre ; la fenêtre est redessinée à la fin
local function countdown(timer: TextLabel, endsAt: number, actions: Actions)
	task.spawn(function()
		-- S'arrête quand la fenêtre est redessinée ou fermée
		while timer:IsDescendantOf(game) do
			local remaining = endsAt - serverNow()
			if remaining <= 0 then
				actions.refresh()
				return
			end
			timer.Text = `:clock: Ends in {ShopLogic.remainingText(remaining)}`
			task.wait(1)
		end
	end)
end

-- Fond de la bannière et de la carte d'un monstre payant, à ses couleurs (haut, bas)
local PAID_COLORS: { [string]: { Color3 } } = {
	AstralNexus = { Color3.fromRGB(150, 34, 140), Color3.fromRGB(26, 10, 46) },
	SporeSovereign = { Color3.fromRGB(64, 128, 34), Color3.fromRGB(24, 14, 66) },
	AegisCore = { Color3.fromRGB(18, 118, 168), Color3.fromRGB(12, 14, 30) },
	MirageSeraph = { Color3.fromRGB(28, 138, 142), Color3.fromRGB(58, 34, 10) },
	GlacierWyrm = { Color3.fromRGB(28, 104, 176), Color3.fromRGB(14, 12, 48) },
	KintsuRevenant = { Color3.fromRGB(178, 40, 30), Color3.fromRGB(30, 8, 16) },
	SylvanSovereign = { Color3.fromRGB(204, 86, 104), Color3.fromRGB(12, 52, 36) },
}

local function paidBackdrop(parent: Instance, id: string, rays: number): Frame
	local colors = PAID_COLORS[id] or PAID_COLORS.AstralNexus
	return backdrop(parent, colors[1], colors[2], rays)
end

local function paidArt(parent: Instance, id: string, position: UDim2, size: UDim2)
	local preview = ShopArt.liveMonster(artBox(parent, position, size), id)
	if preview then
		preview.ZIndex = 5
		preview.Ambient = Color3.fromRGB(215, 200, 215) -- monstre sombre sur fond sombre : plus éclairé que les autres aperçus
		preview.LightColor = Color3.new(1, 1, 1)
	end
end

-- Monstre payant en offre, toujours en haut de la Boutique : puissance réelle pour CE joueur, prix normal barré et temps
-- restant avant la vraie fin (rotation appliquée aussi par le serveur).
local function renderPaidOffer(
	container: Instance,
	state: PremiumState,
	actions: Actions,
	roster: DefenderRoster.Roster
)
	local now = serverNow()
	local offer = PaidMonster.offer(now)
	local paid, def, price = PaidMonster.get(offer.id), MonsterConfig.get(offer.id), PaidMonster.priceAt(offer.id, now)
	if paid == nil or def == nil or price == nil then
		return
	end
	local rarity = RarityConfig.get(def.rarity)
	local banner = paidBackdrop(container, def.id, 0.14)
	banner.Name = "PaidMonster"
	banner.Size = UDim2.new(1, -8, 0, 236)
	paidArt(banner, def.id, UDim2.fromScale(-0.05, -0.19), UDim2.fromScale(0.44, 1.38))

	local left = Enum.TextXAlignment.Left
	local column, width = 0.35, 0.37
	local title =
		text(banner, def.displayName:upper(), 36, UDim2.new(column, 0, 0, 10), UDim2.new(width, 0, 0, 42), left)
	ShopArt.textGradient(title, Color3.fromRGB(255, 244, 150), Color3.fromRGB(255, 170, 40))
	local kind =
		text(banner, `{rarity.displayName} monster`, 20, UDim2.new(column, 0, 0, 52), UDim2.new(width, 0, 0, 24), left)
	kind.TextColor3 = rarity.color
	text(
		banner,
		`:swords: Always {PaidMonsterConfig.POWER * 100}% of your best monster`,
		18,
		UDim2.new(column, 0, 0, 84),
		UDim2.new(width, 0, 0, 24),
		left
	)
	local best, bestStats = DefenderRoster.best(roster)
	local function perSecond(stats): string
		return Theme.number(math.floor(BattleLogic.power(stats) + 0.5))
	end
	text(
		banner,
		if best and bestStats
			then `{best.displayName}: {perSecond(bestStats)} / s  →  {perSecond(PaidMonster.statsFrom(bestStats))} / s`
			else "Capture monsters: it grows with your best one",
		16,
		UDim2.new(column, 0, 0, 112),
		UDim2.new(width, 0, 0, 22),
		left
	)
	text(
		banner,
		`Hits nearby enemies too ({AttackConfig.AREA_SHARE * 100}%). Battlefield only.`,
		15,
		UDim2.new(column, 0, 0, 138),
		UDim2.new(width, 0, 0, 20),
		left
	)
	local following = if offer.nextId ~= def.id then MonsterConfig.get(offer.nextId) else nil
	text(
		banner,
		if following then `No randomness. Next offer: {following.displayName}` else "Direct purchase, no randomness.",
		14,
		UDim2.new(column, 0, 1, -34),
		UDim2.new(width, 0, 0, 20),
		left
	)

	local position, size = UDim2.new(0.73, 0, 1, -68), UDim2.new(0.27, -16, 0, 52)
	local timer =
		text(banner, "", 20, UDim2.new(0.73, 0, 0, 14), UDim2.new(0.27, -14, 0, 26), Enum.TextXAlignment.Right)
	countdown(timer, offer.endsAt, actions)
	if state.paidMonsters[def.id] then
		text(banner, ":check: Already yours", 22, UDim2.new(0.73, 0, 1, -100), UDim2.new(0.27, -16, 0, 28))
		text(banner, "Place it on a slot of your base", 16, position, size)
		return
	end
	text(banner, "2-DAY OFFER", 24, UDim2.new(0.73, 0, 0, 62), UDim2.new(0.27, -16, 0, 30))
	text(
		banner,
		`<s>{Theme.number(paid.price)}</s>  <font color="#ffdc32">−{PaidMonsterConfig.OFFER_DISCOUNT}%</font>`,
		30,
		UDim2.new(0.73, 0, 0, 96),
		UDim2.new(0.27, -16, 0, 36)
	)
	priceButton(banner, {
		text = `{ICON} {Theme.number(price)}`,
		enabled = state.stars >= price,
		color = COLORS.LIME,
		onClick = function()
			actions.buyMonster(def.id, price)
		end,
	}, position, size)
end

-- Les autres monstres payants, au prix normal : deux par ligne, le dernier seul prend toute la largeur
local function renderPaidOthers(container: Instance, state: PremiumState, actions: Actions)
	local now = serverNow()
	local onOffer = PaidMonster.offer(now).id
	local others: { { id: string, displayName: string } } = {}
	for _, paid in PaidMonsterConfig.MONSTERS do
		local def = MonsterConfig.get(paid.id)
		if def and paid.id ~= onOffer then
			table.insert(others, { id = def.id, displayName = def.displayName })
		end
	end
	for index = 1, #others, 2 do
		local row = Window.row(container, 132)
		local pair = { others[index], others[index + 1] }
		for place, def in pair do
			local price = PaidMonster.priceAt(def.id, now) or 0
			local card = paidBackdrop(row, def.id, 0.12)
			card.Name = def.id
			card.Position = UDim2.new((place - 1) / #pair, 4, 0, 4)
			card.Size = UDim2.new(1 / #pair, -12, 1, -8)
			paidArt(card, def.id, UDim2.fromScale(0, -0.22), UDim2.fromScale(0.38, 1.44))
			local left = Enum.TextXAlignment.Left
			text(card, def.displayName, 24, UDim2.new(0.38, 0, 0, 12), UDim2.new(0.6, 0, 0, 28), left)
			text(
				card,
				`:swords: {PaidMonsterConfig.POWER * 100}% of your best monster`,
				15,
				UDim2.new(0.38, 0, 0, 42),
				UDim2.new(0.6, 0, 0, 20),
				left
			)
			local position, size = UDim2.new(0.38, 0, 1, -54), UDim2.new(0.6, -4, 0, 42)
			if state.paidMonsters[def.id] then
				text(card, ":check: Already yours", 20, position, size, left)
			else
				priceButton(card, {
					text = `{ICON} {Theme.number(price)}`,
					enabled = state.stars >= price,
					color = COLORS.LIME,
					onClick = function()
						actions.buyMonster(def.id, price)
					end,
				}, position, size)
			end
		end
	end
end

-- Coffre étoilé (objet aléatoire payant) : chance exacte de chaque style restant, prix de ce coffre.
-- Renvoie vrai si une probabilité affichée est arrondie.
local function renderBanner(
	container: Instance,
	state: PremiumState,
	actions: Actions,
	chest: ShopLogic.Chest?
): boolean
	local banner = PremiumConfig.BANNERS[PremiumConfig.DEFAULT_BANNER]
	local hero = backdrop(container, NIGHT_TOP, NIGHT_BOTTOM, 0.1)
	hero.Name = "Banner"
	hero.Size = UDim2.new(1, -8, 0, 312)
	for _, spot in
		{ { 0.33, 0.24, 16 }, { 0.42, 0.33, 10 }, { 0.62, 0.22, 12 }, { 0.03, 0.12, 14 }, { 0.26, 0.09, 10 } }
	do
		local spark = Theme.icon(hero, ":star:", spot[3] * 1.4)
		spark.Position = UDim2.fromScale(spot[1], spot[2])
		spark.ImageTransparency = 0.35
	end
	ShopArt.stars(artBox(hero, UDim2.fromOffset(6, 26), UDim2.new(0.29, 0, 0, 176)), 3)

	local title = text(hero, banner.displayName:upper(), 36, UDim2.new(0.3, 0, 0, 10), UDim2.new(0.68, 0, 0, 40))
	ShopArt.textGradient(title, Color3.fromRGB(255, 244, 120), Color3.fromRGB(255, 160, 30))

	-- Vignettes de plus en plus grandes, de la plus courante à la plus rare
	local anyRounded = false
	local owned = 0
	local count = #banner.items
	local gap = 0.008
	local first, total = 0.3, 0.685
	local unit = (total - gap * (count - 1)) / (count + 0.07 * count * (count - 1) / 2)
	local x = first
	for index, item in banner.items do
		local style = PremiumConfig.STYLES[item.id]
		local rarity = RarityConfig.get(item.rarity)
		local width = unit * (1 + 0.07 * (index - 1))
		local height = 98 + (index - 1) * 10
		local tile = backdrop(hero, Theme.readable(rarity.color), nil, 0.12)
		tile.AnchorPoint = Vector2.new(0, 1)
		tile.Position = UDim2.new(x, 0, 0, 206)
		tile.Size = UDim2.new(width, 0, 0, height)
		tile.ZIndex = 3
		x += width + gap
		text(tile, style.displayName, 14, UDim2.fromOffset(4, 5), UDim2.new(1, -8, 0, 18))
		ShopArt.liveRope(artBox(tile, UDim2.fromOffset(2, 20), UDim2.new(1, -4, 1, -48)), style, true)
		local odds = if chest then chest.odds[item.id] else nil
		local chance, rounded = ":check: Owned", false
		if odds then
			chance, rounded = percentText(odds)
		else
			owned += 1
		end
		anyRounded = anyRounded or rounded
		text(tile, chance, 17 + index, UDim2.new(0, 4, 1, -31), UDim2.new(1, -8, 0, 27))
	end

	local holder = Window.row(hero, 24)
	holder.Position = UDim2.fromOffset(14, 218)
	holder.Size = UDim2.new(1, -28, 0, 24)
	holder.ZIndex = 5
	local bar = Theme.bar(holder, 24, COLORS.PURPLE)
	bar.label.TextScaled = true
	Theme.setBar(bar, owned / count, `Ropes owned: {owned} / {count}  ·  never a duplicate`)

	priceButton(hero, {
		text = if chest then `Open a chest  ·  {ICON} {Theme.number(chest.price)}` else ":check: Collection complete",
		enabled = chest ~= nil and state.stars >= chest.price,
		color = COLORS.LIME,
		onClick = function()
			if chest then
				actions.pull(banner.id, chest.price)
			end
		end,
	}, UDim2.new(0.5, 0, 1, -60), UDim2.new(0.6, 0, 0, 48)).AnchorPoint =
		Vector2.new(0.5, 0)
	return anyRounded
end

-- Bestiaire d'une zone : (espèces découvertes, espèces en tout)
type CollectionOf = (zoneId: string) -> (number, number)

-- Cartes des styles en vente : achat direct (sans hasard), équiper. Avec `collection` : cartes des cordes à gagner,
-- et l'avancée du Bestiaire de leur monde à la place du prix.
local function renderStyleCards(container: Instance, state: PremiumState, actions: Actions, collection: CollectionOf?)
	local grid = cardGrid(container)
	for order, styleId in PremiumConfig.STYLE_ORDER do
		local style = PremiumConfig.STYLES[styleId]
		if PremiumConfig.isEarned(style) ~= (collection ~= nil) then
			continue
		end
		local rarity = RarityConfig.get(style.rarity)
		local owned = state.styles[styleId] == true
		local price = style.directPrice
		-- Cordes à gagner sur fond nuit : le sable et l'or se perdraient sur le fond doré des Légendaires
		local card = if collection
			then backdrop(grid, EARNED_TOP, EARNED_BOTTOM, 0.08)
			else backdrop(grid, Theme.readable(rarity.color), nil, 0.16)
		card.LayoutOrder = order
		ShopArt.liveRope(artBox(card, UDim2.fromOffset(10, 44), UDim2.new(1, -20, 0, 76)), style)
		text(
			card,
			style.displayName,
			23,
			UDim2.fromOffset(10, if PremiumConfig.isEarned(style) then 22 else 10),
			UDim2.new(1, -20, 0, 28)
		)
		chip(card, `{rarity.displayName} · :sparkle: {style.effect}`)
		local zone = if style.earnedZone then ZoneConfig.get(style.earnedZone) else nil
		if zone then
			tag(card, zone.displayName, COLORS.BLUE)
		elseif style.earnedLevel then
			tag(card, "Endless Mode", COLORS.PURPLE)
		end
		local position, size = UDim2.new(0, 12, 1, -54), UDim2.new(1, -24, 0, 42)
		if owned then
			local equipped = state.equippedStyle == styleId
			priceButton(card, {
				text = if equipped then ":check_light: Unequip" else "Equip",
				enabled = true,
				color = if equipped then COLORS.GREY else COLORS.BLUE,
				onClick = function()
					actions.equipStyle(if equipped then "" else styleId)
				end,
			}, position, size)
		elseif style.earnedZone and collection then
			local found, total = collection(style.earnedZone)
			local bar = Theme.bar(card, 30, COLORS.BLUE)
			bar.frame.ZIndex = 7
			bar.frame.Position = position
			bar.frame.Size = size
			Theme.setBar(bar, found / math.max(total, 1), `:book: {found} / {total} species`)
		elseif style.earnedLevel then
			local bar = Theme.bar(card, 30, COLORS.PURPLE)
			bar.frame.ZIndex = 7
			bar.frame.Position = position
			bar.frame.Size = size
			local best = math.min(state.endlessBest, style.earnedLevel)
			Theme.setBar(bar, best / style.earnedLevel, `:infinity: Level {best} / {style.earnedLevel}`)
		else
			priceButton(card, {
				text = `{ICON} {Theme.number(price)}`,
				enabled = state.stars >= price,
				color = COLORS.LIME,
				onClick = function()
					actions.buyStyle(styleId, price)
				end,
			}, position, size)
		end
	end
end

-- Cartes des skins de grappin : aperçu 3D, achat direct (sans hasard), équiper
local function renderSkinCards(container: Instance, state: PremiumState, actions: Actions)
	local grid = cardGrid(container, SKIN_CARD_HEIGHT)
	for order, skinId in SkinConfig.ORDER do
		local skin = SkinConfig.SKINS[skinId]
		local rarity = RarityConfig.get(skin.rarity)
		local card = backdrop(grid, Theme.readable(rarity.color), nil, 0.16)
		card.Name = skinId
		card.LayoutOrder = order
		local art = artBox(card, UDim2.fromOffset(10, 54), UDim2.new(1, -20, 0, 142))
		ModelPreview.grappleOrIcon(art, SkinConfig.PREVIEW_PREFIX .. skinId, 64, nil, 5)
		text(card, skin.displayName, 22, UDim2.fromOffset(10, 8), UDim2.new(1, -20, 0, 26))
		text(card, skin.description, 14, UDim2.fromOffset(10, 34), UDim2.new(1, -20, 0, 18))
		chip(card, rarity.displayName)
		local position, size = UDim2.new(0, 12, 1, -54), UDim2.new(1, -24, 0, 42)
		if state.skins[skinId] then
			local equipped = state.equippedSkin == skinId
			priceButton(card, {
				text = if equipped then ":check_light: Unequip" else "Equip",
				enabled = true,
				color = if equipped then COLORS.GREY else COLORS.BLUE,
				onClick = function()
					actions.equipSkin(if equipped then "" else skinId)
				end,
			}, position, size)
		else
			priceButton(card, {
				text = `{ICON} {Theme.number(skin.price)}`,
				enabled = state.stars >= skin.price,
				color = COLORS.LIME,
				onClick = function()
					actions.buySkin(skinId, skin.price)
				end,
			}, position, size)
		end
	end
	Window.info(
		container,
		"Direct purchase, no randomness. The item replaces the look of whichever grapple you use: range, power and level don't change. An equipped rope style keeps its colors."
	)
end

-- Packs d'Étoiles (Developer Products, quantités fixes, sans hasard)
local function renderPacks(container: Instance, prices: { [number]: number }, actions: Actions)
	local bonuses = PremiumConfig.getPackBonuses(prices)
	local best = 0
	for _, bonus in bonuses do
		best = math.max(best, bonus)
	end
	local colors =
		{ Color3.fromRGB(40, 150, 235), COLORS.PURPLE, Color3.fromRGB(245, 150, 20), Color3.fromRGB(225, 60, 110) }
	local grid = cardGrid(container)
	for index, product in PremiumConfig.PRODUCTS do
		local card = backdrop(grid, colors[math.min(index, #colors)], nil, 0.18)
		card.LayoutOrder = index
		ShopArt.stars(artBox(card, UDim2.fromOffset(10, 12), UDim2.new(1, -20, 0, 112)), index)
		chip(card, `+{Theme.number(product.stars)} {PremiumConfig.CURRENCY_NAME}`)
		local bonus = bonuses[product.key] or 0
		if bonus > 0 then
			tag(
				card,
				if bonus == best then `Best value · +{bonus}%` else `+{bonus}% Stars`,
				if bonus == best then COLORS.RED else COLORS.BLUE
			)
		end
		local price = prices[product.productId]
		priceButton(card, {
			text = if product.productId == 0
				then "Coming soon"
				elseif price then `{ROBUX} {Theme.number(price)}`
				else "…",
			enabled = product.productId ~= 0,
			color = COLORS.LIME,
			onClick = function()
				actions.buyProduct(product.productId)
			end,
		}, UDim2.new(0, 12, 1, -54), UDim2.new(1, -24, 0, 42))
	end
end

-- Game Passes : bonus permanents, prix lu chez Roblox
local function renderPasses(
	container: Instance,
	state: PremiumState,
	passPrices: { [number]: number },
	actions: Actions
)
	local colors: { [PassConfig.Gain]: Color3 } =
		{ Coins = Color3.fromRGB(245, 150, 20), MonsterXp = Color3.fromRGB(40, 150, 235) }
	local grid = cardGrid(container)
	for index, pass in PassConfig.PASSES do
		local card = backdrop(grid, colors[pass.gain], nil, 0.18)
		card.Name = pass.key
		card.LayoutOrder = index
		local icon = Theme.icon(card, pass.icon, 72)
		icon.AnchorPoint = Vector2.new(0.5, 0)
		icon.Position = UDim2.new(0.5, 0, 0, 12)
		icon.ZIndex = 5
		text(card, pass.displayName:upper(), 32, UDim2.fromOffset(10, 82), UDim2.new(1, -20, 0, 36))
		chip(card, pass.detail)
		tag(card, "Forever", COLORS.PURPLE)
		local position, size = UDim2.new(0, 12, 1, -54), UDim2.new(1, -24, 0, 42)
		if state.passes[pass.key] then
			text(card, ":check: Active", 22, position, size)
			continue
		end
		local price = passPrices[pass.passId]
		priceButton(card, {
			text = if pass.passId == 0 then "Coming soon" elseif price then `{ROBUX} {Theme.number(price)}` else "…",
			enabled = pass.passId ~= 0,
			color = COLORS.LIME,
			onClick = function()
				actions.buyPass(pass.passId)
			end,
		}, position, size)
	end
	Window.info(
		container,
		"One purchase, kept forever. 2x Coins doubles Coins from captures, Campaign waves and Endless Mode. 2x EXP doubles monster EXP from captures. One-time rewards (quests, parkours, secrets, collections), Stars and the egg gauge are not doubled."
	)
end

-- Colonne d'icônes : un clic fait défiler la page jusqu'à la section ; celle qu'on regarde est en bleu.
type SectionInfo = { id: Section, icon: string, name: string }
local SECTIONS: { SectionInfo } = {
	{ id = "Monster", icon = ":crown:", name = "Monster" },
	{ id = "Boosts", icon = ":bolt:", name = "Boosts" },
	{ id = "Chest", icon = ":gift:", name = "Chest" },
	{ id = "Skins", icon = ":sparkle:", name = "Skins" },
	{ id = "Stars", icon = ICON, name = PremiumConfig.CURRENCY_NAME },
	{ id = "Ropes", icon = ":hook:", name = "Ropes" },
}
local SCROLL_TIME = 0.35
local OPENING_TIME = 0.3 -- s, la fenêtre grandit en s'ouvrant : la position visée est recalculée pendant ce temps

-- Téléphone en paysage : deux colonnes, sinon les boutons seraient trop bas pour un doigt
function ShopPanel.sideColumns(): number
	return if isPhoneLandscape() then 2 else 1
end

-- Largeur de la colonne d'icônes (Window.Options.side)
function ShopPanel.sideWidth(): number
	if TouchLayout.isPhone() then
		return if isPhoneLandscape() then 152 else 72
	end
	return 88
end

local function renderSide(
	side: Frame,
	container: ScrollingFrame,
	anchors: { [Section]: Instance },
	startAt: Section?,
	onClick: () -> ()
)
	local function maxScroll(): number
		return math.max(container.AbsoluteCanvasSize.Y - container.AbsoluteWindowSize.Y, 0)
	end
	-- Défilement qui amène le haut de la section en haut de la page
	local function offsetOf(id: Section): number
		local anchor = anchors[id] :: GuiObject
		local y = anchor.AbsolutePosition.Y - container.AbsolutePosition.Y + container.CanvasPosition.Y
		return math.clamp(y - 6, 0, maxScroll())
	end

	local shown: { SectionInfo } = {}
	for _, info in SECTIONS do
		if anchors[info.id] then
			table.insert(shown, info)
		end
	end
	local columns = ShopPanel.sideColumns()
	local rows = math.ceil(#shown / columns)
	local buttons: { [Section]: TextButton } = {}
	local tween: Tween? = nil
	for index, info in shown do
		local button = Window.button(side, {
			text = "",
			enabled = true,
			color = COLORS.PANEL_DARK,
			onClick = function()
				onClick()
				if tween then
					tween:Cancel()
				end
				local goal = { CanvasPosition = Vector2.new(0, offsetOf(info.id)) }
				local move = TweenService:Create(container, TweenInfo.new(SCROLL_TIME, Enum.EasingStyle.Quad), goal)
				tween = move
				move:Play()
			end,
		})
		button.Name = info.id
		button.Position = UDim2.fromScale((index - 1) % columns / columns, (index - 1) // columns / rows)
		button.Size = UDim2.new(1 / columns, -8, 1 / rows, -6)
		local icon = Theme.icon(button, info.icon, 42)
		icon.AnchorPoint = Vector2.new(0.5, 0)
		icon.Position = UDim2.new(0.5, 0, 0, 6)
		icon.ZIndex = 6
		text(button, info.name, 16, UDim2.new(0, 2, 1, -28), UDim2.new(1, -4, 0, 22))
		buttons[info.id] = button
	end

	local function highlight()
		local current = shown[1].id
		local position = container.CanvasPosition.Y
		for _, info in shown do
			if offsetOf(info.id) <= position + 40 then
				current = info.id
			end
		end
		for id, button in buttons do
			button.BackgroundColor3 = if id == current then COLORS.BLUE else COLORS.PANEL_DARK
		end
	end
	local connection = container:GetPropertyChangedSignal("CanvasPosition"):Connect(highlight)
	local first = buttons[shown[1].id] -- détruit quand la fenêtre est redessinée ou change
	first.Destroying:Connect(function()
		connection:Disconnect()
		if tween then
			tween:Cancel()
		end
	end)
	task.spawn(function()
		local started = os.clock()
		repeat
			RunService.Heartbeat:Wait() -- les positions sont connues après la mise en page
			if first.Parent == nil then
				return
			end
			local target = startAt
			if target then
				container.CanvasPosition = Vector2.new(0, offsetOf(target))
			end
		until os.clock() - started > OPENING_TIME
		highlight()
	end)
	highlight()
end

-- Toute la Boutique sur une page. `startAt` : section montrée à l'ouverture (sinon le haut de la page).
function ShopPanel.render(
	container: ScrollingFrame,
	state: PremiumState,
	prices: { [number]: number },
	passPrices: { [number]: number },
	actions: Actions,
	roster: DefenderRoster.Roster,
	startAt: Section?,
	onSideClick: () -> ()
)
	renderPaidOffer(container, state, actions, roster)
	renderPaidOthers(container, state, actions)

	local anchors: { [Section]: Instance } = {}
	anchors.Boosts = section(container, "Permanent boosts")
	renderPasses(container, state, passPrices, actions)

	-- Bannière : seulement si la politique Roblox du joueur le permet
	if state.randomAllowed then
		local banner = PremiumConfig.BANNERS[PremiumConfig.DEFAULT_BANNER]
		local anyRounded = renderBanner(container, state, actions, ShopLogic.chest(banner, state.styles))
		Window.info(
			container,
			`Rope styles drawn at random, exact chances above. Never a duplicate: every chest gives a rope you don't own. Chances and price therefore change after each rope you get.`
				.. if anyRounded
					then " Chances are rounded: the total shown may not add up to exactly 100%."
					else " Total of all chances: 100%."
		)
	else
		Window.info(
			container,
			if state.policyKnown
				then "Paid random pulls aren't available for your account. Every style can be bought directly below."
				else "Checking your account: paid random pulls are unavailable for now. Every style can be bought directly below.",
			Color3.fromRGB(240, 200, 120)
		)
	end

	anchors.Skins = section(container, "Grapple skins")
	renderSkinCards(container, state, actions)
	anchors.Stars = section(container, PremiumConfig.CURRENCY_NAME)
	renderPacks(container, prices, actions)
	Window.info(
		container,
		`Free {PremiumConfig.CURRENCY_NAME}: each capture earns 1, up to {EconomyConfig.CAPTURE_STARS.PER_HOUR} per hour.`
	)
	anchors.Ropes = section(container, "Rope styles")
	renderStyleCards(container, state, actions)
	Window.info(container, "Ropes: direct purchase, no randomness. Cosmetic only: no effect on stats.")

	-- Absents selon le joueur (coffre) : pas d'icône
	anchors.Monster = container:FindFirstChild("PaidMonster") :: any
	anchors.Chest = container:FindFirstChild("Banner") :: any
	local side = Window.getSide()
	if side then
		renderSide(side, container, anchors, startAt, onSideClick)
	end
end

-- Fenêtre de la Boutique cosmétique (comptoir de la rue marchande) : styles de corde en achat direct seulement
-- (aucun objet aléatoire ici, donc aucune probabilité à afficher), équiper / retirer.
function ShopPanel.renderCosmetics(container: Instance, state: PremiumState, actions: Actions, openShop: () -> ())
	section(container, "Grapple skins")
	renderSkinCards(container, state, actions)
	section(container, "Rope styles")
	renderStyleCards(container, state, actions)
	Window.info(container, "Direct purchase, no randomness. Cosmetic only: no effect on stats.")
	Window.button(container, {
		text = `{ICON} Get {PremiumConfig.CURRENCY_NAME}`,
		enabled = true,
		color = COLORS.LIME,
		onClick = openShop,
	})
end

-- Ligne « possédés / total », solde d'Étoiles et lien vers la Boutique
local function starsRow(container: Instance, summary: string, state: PremiumState, openShop: () -> ())
	local row = Window.row(container, 44)
	text(
		row,
		`{summary}  ·  {ICON} {Theme.number(state.stars)}`,
		20,
		UDim2.fromOffset(10, 6),
		UDim2.new(0.5, -20, 1, -12),
		Enum.TextXAlignment.Left
	)
	local shop = Window.button(row, {
		text = `{ICON} Get {PremiumConfig.CURRENCY_NAME}`,
		enabled = true,
		color = COLORS.LIME,
		onClick = openShop,
	})
	shop.Position = UDim2.new(0.5, 0, 0, 2)
	shop.Size = UDim2.new(0.5, -8, 0, 40)
end

-- Onglet « Skins » de la fenêtre Grappins : solde d'Étoiles, puis les mêmes cartes que la Boutique
function ShopPanel.renderSkins(container: Instance, state: PremiumState, actions: Actions, openShop: () -> ())
	local owned = 0
	for _, skinId in SkinConfig.ORDER do
		if state.skins[skinId] then
			owned += 1
		end
	end
	-- Téléphone : cartes d'abord, pour que leurs boutons soient visibles sans défiler
	local cardsFirst = TouchLayout.isPhone()
	if cardsFirst then
		renderSkinCards(container, state, actions)
	end
	starsRow(container, `Skins: {owned} / {#SkinConfig.ORDER}`, state, openShop)
	if not cardsFirst then
		renderSkinCards(container, state, actions)
	end
end

-- Onglet « Cordes » de la fenêtre Grappins : les cordes à gagner (Bestiaire complet d'un monde, niveau du mode Infini), puis celles en vente
function ShopPanel.renderRopes(
	container: Instance,
	state: PremiumState,
	actions: Actions,
	collection: CollectionOf,
	openShop: () -> ()
)
	local owned = 0
	for _, styleId in PremiumConfig.STYLE_ORDER do
		if state.styles[styleId] then
			owned += 1
		end
	end
	starsRow(container, `Ropes: {owned} / {#PremiumConfig.STYLE_ORDER}`, state, openShop)
	section(container, "To earn")
	renderStyleCards(container, state, actions, collection)
	Window.info(
		container,
		"Capture every species in a world (Bestiary) to receive its rope. Chaos Thread: reach its level in Endless Mode. Never sold."
	)
	section(container, "For sale")
	renderStyleCards(container, state, actions)
end

-- Dessine un résultat dans une carte de la séquence d'ouverture (ChestOpening.CARD_SIZE)
function ShopPanel.drawResult(card: Frame, result: Result)
	local style = PremiumConfig.STYLES[result.id]
	if style == nil then
		return
	end
	local rarity = RarityConfig.get(style.rarity)
	ShopArt.liveRope(artBox(card, UDim2.fromOffset(8, 30), UDim2.new(1, -16, 0, 74)), style)
	text(card, style.displayName, 18, UDim2.new(0, 6, 1, -76), UDim2.new(1, -12, 0, 24))
	text(card, rarity.displayName, 14, UDim2.new(0, 6, 1, -50), UDim2.new(1, -12, 0, 20))
	text(card, ":star: NEW!", 14, UDim2.new(0, 6, 1, -28), UDim2.new(1, -12, 0, 20))
end

return ShopPanel
