--!strict
-- GachaPanel : contenu de la fenêtre « Invocation » (gacha gratuit).
-- Affiche AVANT tout tirage : prix, probabilité exacte de chaque objet (GachaLogic.odds, la même fonction que
-- le serveur), compteur de pity, règle des doublons et échange de fragments (alternative sans hasard).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local GachaConfig = require(ReplicatedStorage.Shared.Config.GachaConfig)
local GachaLogic = require(ReplicatedStorage.Shared.Modules.GachaLogic)
local ModelPreview = require(script.Parent.ModelPreview)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local SummonCatalog = require(ReplicatedStorage.Shared.Modules.SummonCatalog)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

export type GachaState = {
	pity: { [string]: number },
	freeSpinAt: number,
	clockOffset: number, -- heure serveur - heure client (os.time)
}

export type Actions = {
	refresh: () -> (),
	pull: (bannerId: string, count: number, free: boolean) -> (),
	exchange: (id: string) -> (),
}

export type Result = { id: string, isNew: boolean, fragments: number }

local GachaPanel = {}

local selectedBanner = GachaConfig.DEFAULT_BANNER -- œuf affiché
local selectedChoice = "" -- option choisie, gardée tant que le jeu est ouvert ("" = pas encore choisie)

-- Œuf à afficher à la prochaine ouverture (boutons « Invoquer » de la fenêtre Compagnons).
function GachaPanel.selectBanner(bannerId: string)
	if GachaConfig.BANNERS[bannerId] then
		selectedBanner = bannerId
	end
end

local function percent(p: number): string
	local text = string.format("%.2f", p * 100):gsub("0+$", ""):gsub("%.$", "")
	return text .. " %"
end

local function freeSpinText(state: GachaState): (boolean, string)
	local remaining = state.freeSpinAt - (os.time() + state.clockOffset)
	if remaining <= 0 then
		return true, "Tirage gratuit du jour"
	end
	local hours = math.floor(remaining / 3600)
	local minutes = math.ceil((remaining % 3600) / 60)
	return false, `Gratuit dans {hours} h {minutes} min`
end

function GachaPanel.render(
	container: Instance,
	state: GachaState,
	owned: { [string]: boolean },
	fragments: number,
	coins: number,
	actions: Actions
)
	local banner = GachaConfig.BANNERS[selectedBanner]
	local pity = state.pity[banner.id] or 0
	local odds = GachaLogic.odds(banner, pity)
	local guaranteed = GachaLogic.isPityDraw(banner, pity)

	local tabs: { Window.Button } = {}
	for _, id in GachaConfig.BANNER_ORDER do
		table.insert(tabs, {
			text = `{if GachaConfig.BANNERS[id].kind == "Mount" then "🏇" else "🐾"} {GachaConfig.BANNERS[id].displayName}`,
			enabled = true,
			color = if id == banner.id then Theme.COLORS.BLUE else Theme.COLORS.PANEL_DARK,
			onClick = function()
				selectedBanner = id
				actions.refresh()
			end,
		})
	end
	Window.buttonRow(container, tabs)

	local heading = Window.label(
		container,
		`Invoque des {if banner.kind == "Mount" then "montures" else "familiers"} ! Payé uniquement en {EconomyConfig.CURRENCY_NAME} gagnées en jeu.`,
		17,
		nil,
		true
	)
	heading.TextXAlignment = Enum.TextXAlignment.Center

	-- Chance totale d'un Légendaire ou mieux au prochain tirage (mêmes probabilités que le serveur)
	local topOdds = 0
	for _, item in banner.items do
		if RarityConfig.get(item.rarity).order >= RarityConfig.get("Legendary").order then
			topOdds += odds[item.id]
		end
	end

	local freeReady, freeText = freeSpinText(state)
	local choices: {
		{
			id: string,
			title: string,
			cost: number?,
			note: string,
			icon: string,
			color: Color3,
			enabled: boolean,
			pull: () -> (),
		}
	} =
		{
			{
				id = "free",
				title = "Tirage gratuit du jour",
				cost = nil,
				note = if freeReady then "Disponible !" else freeText,
				icon = "🎁",
				color = Theme.COLORS.BLUE,
				enabled = freeReady,
				pull = function()
					actions.pull(banner.id, 1, true)
				end,
			},
			{
				id = "one",
				title = "Invocation ×1",
				cost = banner.costCoins,
				note = "",
				icon = "🔮",
				color = Theme.COLORS.PURPLE,
				enabled = coins >= banner.costCoins,
				pull = function()
					actions.pull(banner.id, 1, false)
				end,
			},
			{
				id = "ten",
				title = "Invocation ×10",
				cost = banner.tenCostCoins,
				note = "",
				icon = "🌟",
				color = Theme.COLORS.ORANGE,
				enabled = coins >= banner.tenCostCoins,
				pull = function()
					actions.pull(banner.id, 10, false)
				end,
			},
		}
	if not banner.freeDaily then
		table.remove(choices, 1) -- le tirage gratuit du jour est réservé à l'œuf de familier
		if selectedChoice == "free" then
			selectedChoice = "one"
		end
	end
	if selectedChoice == "" then
		selectedChoice = if freeReady then "free" else "one"
	end

	local main = Window.row(container, 380)
	local art = Instance.new("Frame")
	art.BackgroundTransparency = 1
	art.Size = UDim2.new(0.46, 0, 1, -56)
	art.Parent = main
	ModelPreview.egg(art)
	local pityInfo = Window.info(
		main,
		if guaranteed
			then "Prochain tirage GARANTI Légendaire ou mieux !"
			else `Garanti Légendaire ou mieux au plus tard au {banner.pity.threshold}e tirage. Compteur : {pity}/{banner.pity.threshold}`,
		if guaranteed then Theme.COLORS.ACCENT else nil
	)
	pityInfo.Position = UDim2.new(0, 4, 1, -50)
	pityInfo.Size = UDim2.new(0.46, -8, 0, 44)

	local right = Instance.new("Frame")
	right.BackgroundTransparency = 1
	right.Position = UDim2.new(0.46, 10, 0, 6)
	right.Size = UDim2.new(0.54, -18, 1, -8)
	right.Parent = main
	for index, choice in choices do
		local chosen = selectedChoice == choice.id
		local button = Instance.new("TextButton")
		button.Name = choice.id
		button.Position = UDim2.fromOffset(0, (index - 1) * 90)
		button.Size = UDim2.new(1, 0, 0, 80)
		button.BackgroundColor3 = if choice.enabled then choice.color else Theme.darken(choice.color, 0.45)
		button.Text = ""
		button.Parent = right
		Theme.corner(button, 12)
		Theme.outline(button, if chosen then Color3.new(1, 1, 1) else nil, if chosen then 4 else 2.5)
		Theme.bevel(button)
		Theme.pressEffect(button)
		local icon = Theme.icon(button, choice.icon, 62)
		icon.Position = UDim2.new(0, 8, 0.5, -31)
		icon.ZIndex = 2
		local title = Window.label(button, choice.title, 18, nil, true)
		title.Position = UDim2.fromOffset(80, 10)
		title.Size = UDim2.new(1, -90, 0, 24)
		title.ZIndex = 2
		if choice.cost then
			local price = Window.coins(button, choice.cost, 36)
			price.BackgroundTransparency = 1
			price.Position = UDim2.fromOffset(68, 36)
			price.ZIndex = 2
		else
			local note = Window.label(button, choice.note, 16, Theme.COLORS.ACCENT, true)
			note.Position = UDim2.fromOffset(80, 40)
			note.Size = UDim2.new(1, -90, 0, 26)
			note.ZIndex = 2
		end
		local tag = Instance.new("TextLabel")
		tag.AnchorPoint = Vector2.new(1, 1)
		tag.Position = UDim2.new(1, -10, 1, -10)
		tag.Size = UDim2.fromOffset(118, 26)
		tag.BackgroundColor3 = Theme.COLORS.PANEL_DARK
		tag.BackgroundTransparency = 0.45
		tag.Font = Theme.FONT_BOLD
		tag.TextSize = 14
		tag.TextColor3 = Theme.COLORS.TEXT
		tag.Text = `Légend.+ {percent(topOdds)}`
		tag.ZIndex = 2
		tag.Parent = button
		Theme.corner(tag, 8)
		button.Activated:Connect(function()
			selectedChoice = choice.id
			actions.refresh()
		end)
	end
	for _, choice in choices do
		if choice.id == selectedChoice then
			local invoke = Window.button(right, {
				text = if choice.enabled
					then "✨  Invoquer"
					elseif choice.cost then `Il manque {Theme.number(choice.cost - coins)} pièces`
					else choice.note,
				enabled = choice.enabled,
				color = Theme.COLORS.GREEN,
				onClick = choice.pull,
			})
			invoke.Position = UDim2.fromOffset(0, 280)
			invoke.Size = UDim2.new(1, 0, 0, 68)
			invoke.TextSize = 30
		end
	end
	Window.coins(container, coins, 32, "Ton argent :")

	-- Probabilités exactes + échange de fragments, objet par objet
	Window.section(container, "Probabilités exactes du prochain tirage")
	Window.info(
		container,
		`Doublon = fragments, à échanger contre l'objet de ton choix. Tes fragments : <b>{fragments}</b>`
	)
	local grid = Window.grid(container, 172)
	for order, item in banner.items do
		local base = SummonCatalog.get(item.id) :: SummonCatalog.Entry -- vérifié au démarrage (GachaService)
		local rarity = RarityConfig.get(item.rarity)
		local isOwned = owned[item.id] == true
		local card = Window.card(grid, rarity.color, 172)
		card.LayoutOrder = order
		Window.label(
			card,
			`{base.icon} {base.displayName}{if isOwned then " ✓" else ""}`,
			16,
			Window.COLOR_TEXT,
			true
		)
		Window.label(card, base.effect, 13, Theme.COLORS.ACCENT)
		Window.label(card, `{rarity.displayName} · <b>{percent(odds[item.id])}</b>`, 14, rarity.color)
		Window.label(
			card,
			`Doublon : +{GachaConfig.getDuplicateFragments(banner, item.rarity)} fragments`,
			13,
			Window.COLOR_MUTED
		)
		local price = GachaConfig.FRAGMENT_PRICES[item.id]
		if price then
			Window.button(card, {
				text = if isOwned then "Déjà possédé" else `Échanger · {price} fragments`,
				enabled = not isOwned and fragments >= price,
				color = Theme.COLORS.PURPLE,
				onClick = function()
					actions.exchange(item.id)
				end,
			})
		end
	end
end

-- Affiche les résultats d'un tirage (dans la fenêtre déjà ouverte), du plus rare au plus commun.
function GachaPanel.renderResults(container: Instance, results: { Result }, onBack: () -> ())
	Window.section(container, "Résultats")
	local function entry(id: string): SummonCatalog.Entry
		return SummonCatalog.get(id) :: SummonCatalog.Entry
	end
	local sorted = table.clone(results)
	table.sort(sorted, function(a: Result, b: Result)
		local ra = RarityConfig.get(entry(a.id).rarity).order
		local rb = RarityConfig.get(entry(b.id).rarity).order
		if ra ~= rb then
			return ra > rb
		end
		return a.isNew and not b.isNew
	end)
	local grid = Window.grid(container, 110)
	for order, result in sorted do
		local base = entry(result.id)
		local rarity = RarityConfig.get(base.rarity)
		-- L'aperçu 3D est posé par-dessus la carte (dedans, sa mise en liste le décalerait)
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.LayoutOrder = order
		holder.Parent = grid
		local card = Window.card(holder, rarity.color, 110)
		card.Size = UDim2.fromScale(1, 1)
		local icon = Theme.icon(holder, base.icon, 56)
		icon.AnchorPoint = Vector2.new(1, 0.5)
		icon.Position = UDim2.new(1, -12, 0.5, 0)
		Window.label(card, base.displayName, 16, Window.COLOR_TEXT, true)
		Window.label(card, rarity.displayName, 14, rarity.color, true)
		Window.label(
			card,
			if result.isNew then "★ NOUVEAU !" else `Doublon\n+{result.fragments} fragments`,
			14,
			if result.isNew then Theme.COLORS.ACCENT else Window.COLOR_MUTED
		)
	end
	local row = Window.grid(container, 46)
	Window.button(row, { text = "Retour", enabled = true, onClick = onBack })
end

return GachaPanel
