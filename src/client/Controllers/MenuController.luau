--!strict
-- MenuController : barre de menus (bas gauche), fenêtres Grappins / Bestiaire, notifications de progression,
-- et barrières des zones débloquées rendues traversables localement.
-- L'état affiché vient uniquement du serveur (ProgressUpdated) ; les boutons n'envoient que des demandes.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BestiaryPanel = require(script.Parent.Parent.UI.BestiaryPanel)
local Constants = require(ReplicatedStorage.Shared.Constants)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local GrappleStorePanel = require(script.Parent.Parent.UI.GrappleStorePanel)
local GrapplesPanel = require(script.Parent.Parent.UI.GrapplesPanel)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local MutationFx = require(script.Parent.Parent.Effects.MutationFx)
local MutationLogic = require(ReplicatedStorage.Shared.Modules.MutationLogic)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)
local Theme = require(script.Parent.Parent.UI.Theme)
local UpgradesPanel = require(script.Parent.Parent.UI.UpgradesPanel)
local Window = require(script.Parent.Parent.UI.Window)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)

local BAR_WIDTH = 146

local MenuController = {}

export type MenuEntry = {
	id: string,
	label: string,
	title: string,
	order: number,
	render: (container: Instance) -> (),
	options: (() -> Window.Options)?, -- habillage de la fenêtre (icône, taille…), relu à chaque ouverture
	hidden: boolean?, -- fenêtre sans bouton dans la barre (ouverte par un comptoir de la map)
}

local player = Players.LocalPlayer
local entries: { MenuEntry } = {}
local bar: Frame? = nil

local inventory: GrapplesPanel.InventoryState = {
	grapples = { [GrappleConfig.DEFAULT_GRAPPLE] = { level = 1 } },
	equipped = GrappleConfig.DEFAULT_GRAPPLE,
	fragments = 0,
}
local bestiary: BestiaryPanel.BestiaryState = { entries = {}, claimed = {} }
local mutations: BestiaryPanel.MutationState = { owned = {}, active = {} }
local unlockedZones: { [string]: boolean } = {}

local function coins(): number
	local value = player:GetAttribute(Constants.ATTRIBUTES.COINS)
	return if typeof(value) == "number" then value else 0
end

function MenuController.getInventory(): GrapplesPanel.InventoryState
	return inventory
end

function MenuController.open(id: string)
	for _, entry in entries do
		if entry.id == id then
			local container = Window.open(entry.id, entry.title, nil, if entry.options then entry.options() else nil)
			if container then
				entry.render(container)
			end
			return
		end
	end
end

-- Redessine la fenêtre si elle est ouverte (après une mise à jour de l'état).
function MenuController.refresh(id: string)
	if Window.isOpen(id) then
		MenuController.open(id)
	end
end

local function rebuildBar()
	local frame = bar
	if frame == nil then
		return
	end
	for _, child in frame:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	table.sort(entries, function(a: MenuEntry, b: MenuEntry)
		return a.order < b.order
	end)
	for index, entry in entries do
		if entry.hidden then
			continue
		end
		local button = Instance.new("TextButton")
		button.LayoutOrder = index
		button.Size = UDim2.fromOffset(BAR_WIDTH, 48)
		button.BackgroundColor3 = Theme.COLORS.PANEL
		button.Text = ""
		button.Parent = frame
		Theme.corner(button, 12)
		Theme.outline(button, Theme.COLORS.RIM)
		Theme.bevel(button)
		Theme.pressEffect(button)
		-- « 🎣 Grappins » : icône à gauche, texte à droite
		local icon, name = entry.label:match("^(%S+)%s+(.+)$")
		local iconLabel = Theme.icon(button, icon or "", 34)
		iconLabel.Position = UDim2.new(0, 8, 0.5, -17)
		iconLabel.ZIndex = 2
		local text = Instance.new("TextLabel")
		text.BackgroundTransparency = 1
		text.Position = UDim2.fromOffset(48, 0)
		text.Size = UDim2.new(1, -52, 1, 0)
		text.Font = Theme.FONT_BOLD
		text.TextSize = 18
		text.TextColor3 = Theme.COLORS.TEXT
		text.TextXAlignment = Enum.TextXAlignment.Left
		text.Text = name or entry.label
		text.ZIndex = 2
		text.Parent = button
		Theme.stroke(text, 1.8)
		button.Activated:Connect(function()
			SoundPlayer.play("UiClick")
			if Window.isOpen(entry.id) then
				Window.close()
			else
				MenuController.open(entry.id)
			end
		end)
	end
end

-- Ajoute un menu à la barre (utilisé aussi par GachaController).
function MenuController.addEntry(entry: MenuEntry)
	table.insert(entries, entry)
	rebuildBar()
end

local function applyBarrier(instance: Instance)
	local zoneId = instance:GetAttribute(Constants.TARGET_ATTRIBUTES.ZONE_ID)
	if not instance:IsA("BasePart") or typeof(zoneId) ~= "string" or not unlockedZones[zoneId] then
		return
	end
	-- Zone débloquée : barrière invisible et traversable pour CE joueur (le personnage est simulé par son client)
	instance.CanCollide = false
	instance.LocalTransparencyModifier = 1
	for _, child in instance:GetChildren() do
		if child:IsA("ProximityPrompt") or child:IsA("BillboardGui") then
			(child :: any).Enabled = false
		end
	end
end

local function onProgressUpdated(section: unknown, state: unknown)
	if typeof(state) ~= "table" then
		return
	end
	if section == "Inventory" then
		inventory = state :: any
		MenuController.refresh("grapples")
		MenuController.refresh("grappleStore")
		MenuController.refresh("upgrades")
	elseif section == "Bestiary" then
		bestiary = state :: any
		MenuController.refresh("bestiary")
	elseif section == "Mutations" then
		mutations = state :: any
		MenuController.refresh("bestiary")
	elseif section == "Zones" then
		unlockedZones = (state :: any).unlocked or {}
		for _, barrier in CollectionService:GetTagged(Constants.TAGS.ZONE_BARRIER) do
			applyBarrier(barrier)
		end
		MenuController.refresh("bestiary")
	end
end

local function onProgressEvent(kind: unknown, a: unknown, b: unknown)
	if kind == "Discovered" and typeof(a) == "string" then
		local def = MonsterConfig.get(a)
		if def then
			Window.toast(`📖 Nouveau au bestiaire : {def.displayName} !`, RarityConfig.get(def.rarity).color)
		end
	elseif kind == "MutationFound" and typeof(a) == "string" and typeof(b) == "string" then
		local def, info = MonsterConfig.get(a), MutationLogic.get(b)
		if def and info then
			Window.toast(
				`{info.icon} Nouvelle mutation : {def.displayName} {info.displayName} ! À choisir dans le Bestiaire.`,
				MutationFx.color(b),
				4
			)
			SoundPlayer.play("GachaReveal")
		end
	elseif kind == "CollectionComplete" and typeof(a) == "string" then
		local zone = ZoneConfig.get(a)
		Window.toast(
			`🏆 Collection complète : {if zone then zone.displayName else a} !`,
			Color3.fromRGB(255, 215, 90),
			5
		)
		SoundPlayer.play("GachaReveal")
	elseif kind == "Upgraded" and typeof(a) == "string" and typeof(b) == "number" then
		local base = GrappleConfig.GRAPPLES[a]
		Window.toast(`⬆ {if base then base.displayName else a} : niveau {b} !`, Color3.fromRGB(255, 190, 80))
		SoundPlayer.play("Upgrade")
	elseif kind == "ZoneUnlocked" and typeof(a) == "string" then
		local zone = ZoneConfig.get(a)
		Window.toast(`🔓 {if zone then zone.displayName else a} est débloqué !`, Color3.fromRGB(170, 120, 255), 5)
		SoundPlayer.play("GachaReveal")
	elseif kind == "SecretFound" and typeof(a) == "string" and typeof(b) == "number" then
		local reward = if b > 0 then ` (+{b} {EconomyConfig.CURRENCY_ICON})` else ""
		Window.toast(`🔍 Zone secrète découverte : {a} !{reward}`, Color3.fromRGB(140, 255, 200), 5)
		SoundPlayer.play("GachaReveal")
	elseif kind == "MissionDone" and typeof(a) == "string" then
		Window.toast(
			`📜 Mission accomplie : {a} ! Récompense au Bureau des missions.`,
			Color3.fromRGB(140, 220, 255),
			4
		)
		SoundPlayer.play("Upgrade")
	elseif kind == "EventTier" and typeof(a) == "string" then
		Window.toast(
			`🎉 {a} : palier atteint ! Récompense au Pavillon des événements.`,
			Color3.fromRGB(255, 160, 220),
			4
		)
		SoundPlayer.play("Upgrade")
	elseif kind == "Notice" and typeof(a) == "string" then
		Window.toast(a, Color3.fromRGB(240, 200, 120))
	end
end

function MenuController.init()
	local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
	Window.mount(playerGui)
	local screen = Window.getScreen()
	local frame = Instance.new("Frame")
	frame.Name = "MenuBar"
	-- Colonne à gauche, centrée en hauteur : laisse libres le bas de l'écran (barre d'objets de Roblox
	-- au centre, endurance) et le coin bas-gauche (joystick tactile).
	frame.AnchorPoint = Vector2.new(0, 0.5)
	frame.Position = UDim2.new(0, 16, 0.5, 0)
	frame.Size = UDim2.fromOffset(BAR_WIDTH, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y -- s'allonge avec le nombre de menus
	frame.BackgroundTransparency = 1
	frame.Parent = screen
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame
	bar = frame
	-- Écran étroit : la colonne s'efface tant qu'une fenêtre passe dessous
	local window = screen and screen:FindFirstChild("Window")
	if window and window:IsA("GuiObject") then
		local function refresh()
			local barRight = frame.AbsolutePosition.X + frame.AbsoluteSize.X
			frame.Visible = not (window.Visible and window.AbsolutePosition.X < barRight)
		end
		window:GetPropertyChangedSignal("Visible"):Connect(refresh)
		window:GetPropertyChangedSignal("AbsolutePosition"):Connect(refresh)
	end
end

function MenuController.start()
	local requestEquip = Remotes.getEvent("RequestEquipGrapple")
	local requestUpgrade = Remotes.getEvent("RequestUpgradeGrapple")
	MenuController.addEntry({
		id = "grapples",
		label = "🎣 Grappins",
		title = "Mes grappins",
		options = function()
			return { icon = "🎣", ribbon = Theme.COLORS.BLUE, size = Vector2.new(820, 610) }
		end,
		order = 1,
		render = function(container)
			GrapplesPanel.render(container, inventory, coins(), {
				refresh = function()
					SoundPlayer.play("UiClick")
					MenuController.refresh("grapples")
				end,
				equip = function(id)
					requestEquip:FireServer(id)
				end,
				upgrade = function(id)
					requestUpgrade:FireServer(id)
				end,
			})
		end,
	})
	MenuController.addEntry({
		id = "bestiary",
		label = "📖 Bestiaire",
		title = "Bestiaire",
		options = function()
			return { icon = "📖", ribbon = Theme.COLORS.PURPLE, size = Vector2.new(880, 610) }
		end,
		order = 2,
		render = function(container)
			BestiaryPanel.render(container, bestiary, unlockedZones, mutations, function(monsterId, mutation)
				Remotes.getEvent("RequestSetMutation"):FireServer(monsterId, mutation)
			end, function()
				SoundPlayer.play("UiClick")
				MenuController.refresh("bestiary")
			end)
		end,
	})

	-- Fenêtres des comptoirs de la map (sans bouton dans la barre)
	MenuController.addEntry({
		id = "grappleStore",
		label = "Magasin",
		title = "Magasin de grappins",
		options = function()
			return { icon = "🎣", ribbon = Theme.COLORS.ORANGE }
		end,
		order = 50,
		hidden = true,
		render = function(container)
			GrappleStorePanel.render(container, inventory, {
				equip = function(id)
					requestEquip:FireServer(id)
				end,
				exchange = function(id)
					Remotes.getEvent("RequestFragmentExchange"):FireServer(id)
				end,
				openSummoning = function()
					MenuController.open("gacha")
				end,
			})
		end,
	})
	MenuController.addEntry({
		id = "upgrades",
		label = "Atelier",
		title = "Atelier d'améliorations",
		options = function()
			return { icon = "🔨", ribbon = Theme.COLORS.ORANGE }
		end,
		order = 51,
		hidden = true,
		render = function(container)
			UpgradesPanel.render(container, inventory, coins(), {
				upgrade = function(id)
					requestUpgrade:FireServer(id)
				end,
			})
		end,
	})

	Remotes.getEvent("ProgressUpdated").OnClientEvent:Connect(onProgressUpdated)
	Remotes.getEvent("ProgressEvent").OnClientEvent:Connect(onProgressEvent)
	CollectionService:GetInstanceAddedSignal(Constants.TAGS.ZONE_BARRIER):Connect(applyBarrier)
	-- Le solde change : les boutons « Améliorer » doivent se réactiver / se griser
	player:GetAttributeChangedSignal(Constants.ATTRIBUTES.COINS):Connect(function()
		MenuController.refresh("grapples")
		MenuController.refresh("upgrades")
	end)
end

return MenuController
