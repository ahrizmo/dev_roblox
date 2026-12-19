--!strict
-- GachaPanel : contenu de la fenêtre « Invocation » (gacha gratuit).
-- Affiche AVANT tout tirage : prix, probabilité exacte de chaque grappin (GachaLogic.odds, la même fonction que
-- le serveur), compteur de pity, règle des doublons et échange de fragments (alternative sans hasard).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local GachaConfig = require(ReplicatedStorage.Shared.Config.GachaConfig)
local GachaLogic = require(ReplicatedStorage.Shared.Modules.GachaLogic)
local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Window = require(script.Parent.Window)

export type GachaState = {
	pity: { [string]: number },
	freeSpinAt: number,
	clockOffset: number, -- heure serveur - heure client (os.time)
}

export type Actions = {
	pull: (bannerId: string, count: number, free: boolean) -> (),
	exchange: (grappleId: string) -> (),
}

export type Result = { id: string, isNew: boolean, fragments: number }

local GachaPanel = {}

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
	owned: { [string]: { level: number } },
	fragments: number,
	coins: number,
	actions: Actions
)
	local banner = GachaConfig.BANNERS[GachaConfig.DEFAULT_BANNER]
	local pity = state.pity[banner.id] or 0
	local odds = GachaLogic.odds(banner, pity)
	local guaranteed = GachaLogic.isPityDraw(banner, pity)

	Window.label(
		container,
		`<b>{banner.displayName}</b> · payée uniquement en {EconomyConfig.CURRENCY_NAME} gagnées en jeu`,
		17
	)
	Window.label(
		container,
		if guaranteed
			then "★ Prochain tirage GARANTI Légendaire ou mieux (probabilités ci-dessous) ★"
			else `Garantie : au plus tard au {banner.pity.threshold}e tirage sans Légendaire ou mieux. Compteur : {pity}/{banner.pity.threshold}`,
		14,
		if guaranteed then Color3.fromRGB(255, 215, 90) else Window.COLOR_MUTED
	)

	-- Boutons de tirage
	local actionsRow = Window.grid(container, 46)
	local freeReady, freeText = freeSpinText(state)
	Window.button(actionsRow, {
		text = freeText,
		enabled = freeReady,
		color = Color3.fromRGB(70, 170, 110),
		onClick = function()
			actions.pull(banner.id, 1, true)
		end,
	})
	Window.button(actionsRow, {
		text = `×1 · {banner.costCoins} {EconomyConfig.CURRENCY_ICON}`,
		enabled = coins >= banner.costCoins,
		onClick = function()
			actions.pull(banner.id, 1, false)
		end,
	})
	Window.button(actionsRow, {
		text = `×10 · {banner.tenCostCoins} {EconomyConfig.CURRENCY_ICON}`,
		enabled = coins >= banner.tenCostCoins,
		onClick = function()
			actions.pull(banner.id, 10, false)
		end,
	})

	-- Probabilités exactes + échange de fragments, objet par objet
	Window.label(
		container,
		`Probabilités exactes du prochain tirage · Doublon = fragments · Tes fragments : <b>{fragments}</b>`,
		15,
		Window.COLOR_MUTED
	)
	local grid = Window.grid(container, 150)
	for order, item in banner.items do
		local base = GrappleConfig.GRAPPLES[item.id]
		local rarity = RarityConfig.get(item.rarity)
		local isOwned = owned[item.id] ~= nil
		local card = Window.card(grid, rarity.color, 150)
		card.LayoutOrder = order
		Window.label(card, `{base.displayName}{if isOwned then " ✓" else ""}`, 16, Window.COLOR_TEXT, true)
		Window.label(card, `{rarity.displayName} · <b>{percent(odds[item.id])}</b>`, 14, rarity.color)
		Window.label(
			card,
			`Doublon : +{GachaConfig.DUPLICATE_FRAGMENTS[item.rarity] or 0} fragments`,
			13,
			Window.COLOR_MUTED
		)
		local price = GachaConfig.FRAGMENT_PRICES[item.id]
		if price then
			Window.button(card, {
				text = if isOwned then "Déjà possédé" else `Échanger · {price} fragments`,
				enabled = not isOwned and fragments >= price,
				color = Color3.fromRGB(150, 100, 230),
				onClick = function()
					actions.exchange(item.id)
				end,
			})
		end
	end
end

-- Affiche les résultats d'un tirage (dans la fenêtre déjà ouverte), du plus rare au plus commun.
function GachaPanel.renderResults(container: Instance, results: { Result }, onBack: () -> ())
	Window.label(container, "Résultats", 20, Window.COLOR_TEXT, true)
	local sorted = table.clone(results)
	table.sort(sorted, function(a: Result, b: Result)
		local ra = RarityConfig.get(GrappleConfig.GRAPPLES[a.id].rarity).order
		local rb = RarityConfig.get(GrappleConfig.GRAPPLES[b.id].rarity).order
		return ra > rb
	end)
	local grid = Window.grid(container, 110)
	for order, result in sorted do
		local base = GrappleConfig.GRAPPLES[result.id]
		local rarity = RarityConfig.get(base.rarity)
		local card = Window.card(grid, rarity.color, 110)
		card.LayoutOrder = order
		Window.label(card, base.displayName, 16, Window.COLOR_TEXT, true)
		Window.label(card, rarity.displayName, 14, rarity.color, true)
		Window.label(
			card,
			if result.isNew then "★ NOUVEAU !" else `Doublon : +{result.fragments} fragments`,
			14,
			if result.isNew then Color3.fromRGB(255, 215, 90) else Window.COLOR_MUTED
		)
	end
	local row = Window.grid(container, 46)
	Window.button(row, { text = "Retour", enabled = true, onClick = onBack })
end

return GachaPanel
