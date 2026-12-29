--!strict
-- GrapplesPanel : contenu de la fenêtre « Grappin » : aperçu 3D du grappin choisi sur son socle, statistiques,
-- prochain niveau et prix, puis bandeau des sept grappins (choisir, équiper, améliorer).
-- Les boutons n'envoient que des demandes : InventoryService vérifie possession et solde.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local GuideArrow = require(script.Parent.GuideArrow)
local ModelPreview = require(script.Parent.ModelPreview)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Theme = require(script.Parent.Theme)
local TouchLayout = require(script.Parent.TouchLayout)
local Window = require(script.Parent.Window)

export type InventoryState = {
	grapples: { [string]: { level: number } },
	equipped: string,
}

export type Actions = {
	equip: (string) -> (),
	upgrade: (string) -> (),
	refresh: () -> (),
}

local GrapplesPanel = {}

local COLORS = Theme.COLORS

-- Grappin affiché (nil = celui qui est équipé), gardé tant que le jeu est ouvert
local selectedId: string? = nil

local function fmt(value: number): string
	local text = string.format("%.2f", value):gsub("0+$", ""):gsub("%.$", "")
	return text
end

local COLOR_NEXT = "#82eb6e"

-- « ×1.2 → ×1.28 » : valeur actuelle, puis celle du prochain niveau en vert (rien au niveau maximal ou si non possédé)
local function nowNext(now: number, after: number?, prefix: string, suffix: string): string
	local current = `{prefix}{fmt(now)}{suffix}`
	if after == nil or fmt(after) == fmt(now) then
		return current
	end
	local change = math.round((after / now - 1) * 100)
	return `{current} <font color="{COLOR_NEXT}">→ {prefix}{fmt(after)}{suffix} ({if change > 0 then "+" else ""}{change}%)</font>`
end

local function line(parent: Instance, y: number)
	local separator = Instance.new("Frame")
	separator.BackgroundColor3 = COLORS.MUTED
	separator.BackgroundTransparency = 0.65
	separator.BorderSizePixel = 0
	separator.Position = UDim2.fromOffset(16, y)
	separator.Size = UDim2.new(1, -32, 0, 2)
	separator.Parent = parent
end

local function centered(
	parent: Instance,
	text: string,
	size: number,
	y: number,
	height: number,
	color: Color3?
): TextLabel
	local label = Window.label(parent, text, size, color, true)
	label.Position = UDim2.fromOffset(10, y)
	label.Size = UDim2.new(1, -20, 0, height)
	label.TextXAlignment = Enum.TextXAlignment.Center
	return label
end

-- `phonePane` (téléphone) : prix et boutons vont sous l'image, pour que tout tienne à l'écran sans défiler.
local function renderStats(
	pane: Frame,
	id: string,
	inventory: InventoryState,
	coins: number,
	actions: Actions,
	phonePane: Frame?
)
	local buttons = phonePane or pane
	local buttonsY = if phonePane then 168 else 308
	local base = GrappleConfig.GRAPPLES[id]
	local rarity = RarityConfig.get(base.rarity)
	local owned = inventory.grapples[id]
	local level = if owned then owned.level else 1
	local stats = GrappleConfig.getStats(id, level)
	centered(pane, `{base.displayName} <font color="#ffdc32">Level {level}</font>`, 20, 8, 28)
	local badge = Window.badge(pane, rarity.displayName, rarity.color)
	badge.AnchorPoint = Vector2.new(0.5, 0)
	badge.Position = UDim2.new(0.5, 0, 0, 40)
	line(pane, 76)

	local rows = Instance.new("Frame")
	rows.BackgroundTransparency = 1
	rows.Position = UDim2.fromOffset(30, 82)
	rows.Size = UDim2.new(1, -46, 0, 128)
	rows.Parent = pane
	local cost = GrappleConfig.getUpgradeCost(id, level)
	local after = if owned and cost then GrappleConfig.getStats(id, level + 1) else nil
	local values = {
		{ ":power:", "Power", nowNext(stats.clickPower, after and after.clickPower, "×", "") },
		{ ":target:", "Range", nowNext(stats.range, after and after.range, "", "") },
		{ ":snow:", "Cooldown", nowNext(stats.cooldown, after and after.cooldown, "", "s") },
		{ ":bolt:", "QTE time", nowNext(stats.fillSpeed, after and after.fillSpeed, "×", "") },
	}
	for index, value in values do
		Window.statLine(rows, value[1], value[2], value[3], (index - 1) * 32)
	end
	if phonePane == nil then
		line(pane, 214)
	end

	if owned == nil then
		local y = if phonePane then 146 else 226
		centered(buttons, ":lock: Not owned", 20, y, 28)
		centered(buttons, "Sold at the Grapple Shop once its world is unlocked", 15, y + 30, 40, COLORS.MUTED)
		return
	end
	local equipped = inventory.equipped == id
	if cost then
		if phonePane == nil then
			centered(pane, `Next level: <font color="{COLOR_NEXT}">Level {level + 1}</font>`, 18, 226, 26)
		end
		local price = Window.coins(buttons, cost, 42)
		price.BackgroundTransparency = 1
		price.AnchorPoint = Vector2.new(0.5, 0)
		price.Position = UDim2.new(0.5, 0, 0, buttonsY - 46)
	else
		centered(buttons, ":trophy: Max level", 22, if phonePane then 128 else 236, 34, COLORS.GREEN)
	end
	local affordable = cost ~= nil and coins >= cost
	local upgrade = Window.button(buttons, {
		text = if cost == nil
			then "Max level"
			elseif affordable then ":up:  UPGRADE"
			else `{Theme.number(cost - coins)} Coins short`,
		enabled = affordable,
		color = COLORS.GREEN,
		onClick = function()
			actions.upgrade(id)
		end,
	})
	upgrade.Position = UDim2.fromOffset(14, buttonsY)
	upgrade.Size = UDim2.new(0.62, -20, 0, 50)
	upgrade.TextSize = if affordable then 21 else 16
	if affordable then
		GuideArrow.register("upgrade", upgrade, "Window")
	end
	local equip = Window.button(buttons, {
		text = if equipped then "Equipped :check:" else "Equip",
		enabled = not equipped,
		color = COLORS.BLUE,
		onClick = function()
			actions.equip(id)
		end,
	})
	equip.Position = UDim2.new(0.62, 4, 0, buttonsY)
	equip.Size = UDim2.new(0.38, -18, 0, 50)
end

local function renderStrip(container: Instance, chosen: string, inventory: InventoryState, actions: Actions)
	local row = Window.row(container, 104)
	local count = #GrappleConfig.GRAPPLE_ORDER
	for index, id in GrappleConfig.GRAPPLE_ORDER do
		local color = Theme.readable(RarityConfig.get(GrappleConfig.GRAPPLES[id].rarity).color)
		local owned = inventory.grapples[id] ~= nil
		local tile = Instance.new("TextButton")
		tile.Name = id
		tile.Text = ""
		tile.AnchorPoint = Vector2.new(0.5, 0.5)
		tile.Position = UDim2.fromScale((index - 0.5) / count, 0.5)
		tile.Size = UDim2.new(1 / count, -10, 0, 92)
		tile.Parent = row
		Theme.gradient(tile, COLORS.PANEL:Lerp(color, 0.45), COLORS.PANEL_DARK:Lerp(color, 0.15))
		Theme.corner(tile, 10)
		Theme.outline(tile, if id == chosen then Color3.new(1, 1, 1) else color, if id == chosen then 4 else 2)
		Theme.pressEffect(tile)
		ModelPreview.grappleOrIcon(tile, id, 56)
		if not owned or id == inventory.equipped then
			local mark = Theme.icon(tile, if owned then ":check:" else ":lock:", 26)
			mark.AnchorPoint = Vector2.new(1, 1)
			mark.Position = UDim2.new(1, -2, 1, -2)
			mark.ZIndex = 3
		end
		tile.Activated:Connect(function()
			selectedId = id
			actions.refresh()
		end)
	end
end

function GrapplesPanel.render(container: Instance, inventory: InventoryState, coins: number, actions: Actions)
	local id = selectedId or inventory.equipped
	local color = Theme.readable(RarityConfig.get(GrappleConfig.GRAPPLES[id].rarity).color)
	local phone = TouchLayout.isPhone()
	local main = Window.row(container, if phone then 232 else 372)
	local left = Window.pane(main, UDim2.fromOffset(4, 3), UDim2.new(0.5, -10, 1, -6))
	local right = Window.pane(main, UDim2.new(0.5, 4, 0, 3), UDim2.new(0.5, -8, 1, -6))
	local art = Instance.new("Frame")
	art.BackgroundTransparency = 1
	art.Position = UDim2.fromOffset(6, 6)
	art.Size = UDim2.new(1, -12, 1, if phone then -116 else -62)
	art.Parent = left
	ModelPreview.grappleOrIcon(art, id, 150, color)
	if not phone then
		local tip = Window.info(left, "Upgrade your grapple to catch more powerful monsters!")
		tip.Position = UDim2.new(0, 10, 1, -52)
		tip.Size = UDim2.new(1, -20, 0, 44)
	end
	renderStats(right, id, inventory, coins, actions, if phone then left else nil)

	renderStrip(container, id, inventory, actions)
	Window.coins(container, coins, 32, "Your money:")
end

return GrapplesPanel
