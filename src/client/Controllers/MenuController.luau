--!strict
-- MenuController : menu dépliable (UI/SideMenu), fenêtres Grappins / Bestiaire, notifications de progression,
-- et barrières des zones débloquées rendues traversables localement.
-- L'état affiché vient uniquement du serveur (ProgressUpdated) ; les boutons n'envoient que des demandes.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BestiaryPanel = require(script.Parent.Parent.UI.BestiaryPanel)
local Constants = require(ReplicatedStorage.Shared.Constants)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local FeatureConfig = require(ReplicatedStorage.Shared.Config.FeatureConfig)
local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local GrappleStoreConfig = require(ReplicatedStorage.Shared.Config.GrappleStoreConfig)
local GrappleStorePanel = require(script.Parent.Parent.UI.GrappleStorePanel)
local GrapplesPanel = require(script.Parent.Parent.UI.GrapplesPanel)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local MutationFx = require(script.Parent.Parent.Effects.MutationFx)
local MutationLogic = require(ReplicatedStorage.Shared.Modules.MutationLogic)
local ProgressFeed = require(script.Parent.Parent.ProgressFeed)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SideMenu = require(script.Parent.Parent.UI.SideMenu)
local SoundConfig = require(ReplicatedStorage.Shared.Config.SoundConfig)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)
local Theme = require(script.Parent.Parent.UI.Theme)
local UpgradesPanel = require(script.Parent.Parent.UI.UpgradesPanel)
local Window = require(script.Parent.Parent.UI.Window)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)

-- Fond de l'icône de chaque bouton du menu dépliable
local ICON_COLORS: { [string]: Color3 } = {
	battle = Theme.COLORS.RED,
	grapples = Theme.COLORS.BLUE,
	bestiary = Theme.COLORS.GREEN,
	pets = Theme.COLORS.ORANGE,
	gacha = Theme.COLORS.PURPLE,
	shop = Theme.COLORS.PURPLE, -- comme la barre de titre de la Boutique, sur bouton doré
	settings = Color3.fromRGB(196, 206, 230), -- clair : l'engrenage est gris foncé
}

local MenuController = {}

export type MenuEntry = {
	id: string,
	label: string,
	title: string,
	order: number,
	render: (container: Instance) -> (),
	options: (() -> Window.Options)?, -- habillage de la fenêtre (icône, taille…), relu à chaque ouverture
	action: (() -> ())?, -- bouton sans fenêtre : exécuté au clic à la place de render
	standalone: boolean?, -- bouton indépendant, hors du menu dépliable (Test)
	featured: boolean?, -- bouton doré mis en valeur, toujours visible (Boutique)
	hidden: boolean?, -- fenêtre sans bouton (ouverte par un comptoir de la map)
}

local player = Players.LocalPlayer
local entries: { MenuEntry } = {}

local inventory: GrapplesPanel.InventoryState = {
	grapples = { [GrappleConfig.DEFAULT_GRAPPLE] = { level = 1 } },
	equipped = GrappleConfig.DEFAULT_GRAPPLE,
}
local bestiary: BestiaryPanel.BestiaryState = { entries = {}, claimed = {} }
local mutations: BestiaryPanel.MutationState = { owned = {}, active = {} }
local unlockedZones: { [string]: boolean } = {}
-- Onglets « Skins » et « Cordes » de la fenêtre Grappins, fournis par ShopController (qui détient l'état Premium)
type GrappleTab = "Grapples" | "Skins" | "Ropes"
local cosmeticTabs: { [string]: (container: Instance) -> () } = {}
local grappleTab: GrappleTab = "Grapples"

local function coins(): number
	local value = player:GetAttribute(Constants.ATTRIBUTES.COINS)
	return if typeof(value) == "number" then value else 0
end

local function isCapturing(): boolean
	return player:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) == true
end

function MenuController.getInventory(): GrapplesPanel.InventoryState
	return inventory
end

function MenuController.setCosmeticTabs(skins: (container: Instance) -> (), ropes: (container: Instance) -> ())
	cosmeticTabs = { Skins = skins, Ropes = ropes }
end

-- Bestiaire d'une zone : (espèces découvertes, espèces en tout)
function MenuController.getCollection(zoneId: string): (number, number)
	local monsters = MonsterConfig.getZoneMonsters(zoneId)
	local found = 0
	for _, def in monsters do
		if bestiary.entries[def.id] then
			found += 1
		end
	end
	return found, #monsters
end

-- Vrai si la zone de ce grappin existe et est débloquée (affichage ; le serveur revérifie à l'achat).
function MenuController.isGrappleZoneOpen(grappleId: string): boolean
	local offer = GrappleStoreConfig.getOffer(grappleId)
	local zone = if offer then ZoneConfig.get(offer.zone) else nil
	return zone ~= nil and (zone.unlock == nil or unlockedZones[zone.id] == true)
end

function MenuController.open(id: string)
	for _, entry in entries do
		if entry.id == id then
			if isCapturing() then
				return -- le menu est masqué ; rien ne doit s'ouvrir par-dessus le mini-jeu (comptoir, autel…)
			end
			if FeatureConfig.isWip(id) then
				Window.toast(`:warning: {entry.title}: work in progress, coming soon!`, Theme.COLORS.ORANGE)
				return
			end
			if entry.action then
				entry.action()
				return
			end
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
		local restoreScroll = Window.keepScroll()
		MenuController.open(id)
		restoreScroll()
	end
end

local function rebuildMenu()
	table.sort(entries, function(a: MenuEntry, b: MenuEntry)
		return a.order < b.order
	end)
	local items: { SideMenu.Item } = {}
	for _, entry in entries do
		if entry.hidden then
			continue
		end
		-- « 🎣 Grappins » : icône puis nom
		local icon, name = entry.label:match("^(%S+)%s+(.+)$")
		table.insert(items, {
			id = entry.id,
			icon = icon or "",
			name = name or entry.label,
			color = ICON_COLORS[entry.id] or Theme.COLORS.BLUE,
			standalone = entry.standalone == true,
			featured = entry.featured == true,
			wip = FeatureConfig.isWip(entry.id),
		})
	end
	SideMenu.setItems(items)
end

-- Ajoute un menu (appelé aussi par les autres contrôleurs).
function MenuController.addEntry(entry: MenuEntry)
	table.insert(entries, entry)
	rebuildMenu()
end

-- Onglets de la fenêtre Grappins : « Grappins » et « Skins »
local function renderGrappleTabs(container: Instance)
	local function tab(text: string, id: GrappleTab): Window.Button
		return {
			text = text,
			enabled = true,
			color = if grappleTab == id then Theme.COLORS.BLUE else Theme.COLORS.PANEL_DARK,
			onClick = function()
				if grappleTab ~= id then
					SoundPlayer.play("UiClick")
					grappleTab = id
					MenuController.open("grapples") -- pas refresh : l'autre onglet s'ouvre en haut de page
				end
			end,
		}
	end
	Window.buttonRow(container, {
		tab(":hook: Grapples", "Grapples"),
		tab(":sparkle: Skins", "Skins"),
		tab(":star: Ropes", "Ropes"),
	}, 36)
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
		if grappleTab == "Ropes" then
			MenuController.refresh("grapples") -- avancée des cordes à gagner
		end
	elseif section == "Mutations" then
		mutations = state :: any
		MenuController.refresh("bestiary")
	elseif section == "Zones" then
		unlockedZones = (state :: any).unlocked or {}
		for _, barrier in CollectionService:GetTagged(Constants.TAGS.ZONE_BARRIER) do
			applyBarrier(barrier)
		end
		MenuController.refresh("bestiary")
		MenuController.refresh("grappleStore")
	end
end

local ANNOUNCEMENT_TIME = 10 -- s à l'écran
local SECRET_TOAST_TIME = 7 -- s : le temps de lire le lieu

local function onProgressEvent(kind: unknown, a: unknown, b: unknown, c: unknown)
	if kind == "Discovered" and typeof(a) == "string" then
		local def = MonsterConfig.get(a)
		if def then
			Window.toast(`:book: New in the Bestiary: {def.displayName}!`, RarityConfig.get(def.rarity).color)
			SoundPlayer.play("Discovery")
		end
	elseif kind == "MutationFound" and typeof(a) == "string" and typeof(b) == "string" then
		local def, info = MonsterConfig.get(a), MutationLogic.get(b)
		if def and info then
			Window.toast(
				`{info.icon} New mutation: {info.displayName} {def.displayName}! Select it in the Bestiary.`,
				MutationFx.color(b),
				4
			)
			SoundPlayer.play("GachaReveal")
		end
	elseif kind == "CollectionComplete" and typeof(a) == "string" then
		local zone = ZoneConfig.get(a)
		Window.toast(
			`:trophy: Collection complete: {if zone then zone.displayName else a}! Its monsters grow stronger.`,
			Color3.fromRGB(255, 215, 90),
			5
		)
		SoundPlayer.play("GachaReveal")
	elseif kind == "Upgraded" and typeof(a) == "string" and typeof(b) == "number" then
		local base = GrappleConfig.GRAPPLES[a]
		Window.toast(`:up: {if base then base.displayName else a}: level {b}!`, Color3.fromRGB(255, 190, 80))
		SoundPlayer.play("Upgrade")
	elseif kind == "GrappleBought" and typeof(a) == "string" then
		local base = GrappleConfig.GRAPPLES[a]
		if base then
			local suffix = if b == true then " equipped!" else "!" -- b = équipé dès l'achat
			Window.toast(`:star: New grapple: {base.displayName}{suffix}`, RarityConfig.get(base.rarity).color, 4)
			SoundPlayer.play("Purchase")
		end
	elseif kind == "ZoneUnlocked" and typeof(a) == "string" then
		local zone = ZoneConfig.get(a)
		Window.toast(`:unlock: {if zone then zone.displayName else a} is unlocked!`, Color3.fromRGB(170, 120, 255), 5)
		SoundPlayer.play("Unlock")
	elseif kind == "SecretSpawned" and typeof(a) == "string" and typeof(b) == "string" then
		-- Monstre Secret apparu dans un monde ouvert au joueur (b = lieu, c = mutation ou "")
		local def = MonsterConfig.get(a)
		if def then
			local info = if typeof(c) == "string" and c ~= "" then MutationLogic.get(c) else nil
			local name = if info then `{info.displayName} {def.displayName}` else def.displayName
			Window.toast(
				`:crown: A Secret monster has appeared: {name}!\n{b}`,
				RarityConfig.get(def.rarity).color,
				SECRET_TOAST_TIME
			)
			SoundPlayer.play("RareSpawn")
		end
	elseif kind == "SecretFound" and typeof(a) == "string" and typeof(b) == "number" then
		local reward = if b > 0 then ` (+{b} {EconomyConfig.CURRENCY_ICON})` else ""
		Window.toast(`:search: Secret area discovered: {a}!{reward}`, Color3.fromRGB(140, 255, 200), 5)
		SoundPlayer.play("GachaReveal")
	elseif kind == "MissionDone" and typeof(a) == "string" then
		Window.toast(`:scroll: Mission complete: {a}! Claim your reward in "Quests".`, Color3.fromRGB(140, 220, 255), 4)
		SoundPlayer.play("QuestDone")
	elseif kind == "AchievementDone" and typeof(a) == "string" then
		Window.toast(`:trophy: Achievement: {a}! Your Stars are waiting in "Quests".`, Color3.fromRGB(255, 220, 110), 4)
		SoundPlayer.play("QuestDone")
	elseif kind == "GuideDone" and typeof(a) == "string" and typeof(b) == "number" then
		local text = if b > 1 then `{b} objectives complete` else `Objective complete: {a}`
		Window.toast(`:target: {text}!`, Color3.fromRGB(255, 196, 36), 4)
		SoundPlayer.play("QuestDone")
	elseif kind == "GuideChapter" and typeof(a) == "string" then
		Window.toast(`:book: Chapter complete: {a}!`, Color3.fromRGB(255, 220, 110), 6)
		SoundPlayer.play("GachaReveal")
	elseif kind == "Notice" and typeof(a) == "string" then
		Window.toast(a, Color3.fromRGB(240, 200, 120))
		-- Bruitage facultatif choisi par le serveur (refus, checkpoint, achat…)
		if typeof(b) == "string" and (SoundConfig.SOUNDS :: { [string]: SoundConfig.SoundDef })[b] then
			SoundPlayer.play(b :: SoundConfig.SoundName)
		end
	elseif kind == "Announcement" and typeof(a) == "string" then
		-- Message d'un admin à tout le serveur (déjà filtré par Roblox)
		Window.toast(`:chat: {a}`, Theme.COLORS.ACCENT, ANNOUNCEMENT_TIME)
		SoundPlayer.play("QuestDone")
	elseif kind == "Traveled" then
		SoundPlayer.play("PortalTravel")
	end
end

function MenuController.init()
	local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
	Window.mount(playerGui)
	local screen = Window.getScreen()
	if screen == nil then
		return
	end
	SideMenu.mount(screen, {
		select = MenuController.open,
		toggle = function(id)
			if Window.isOpen(id) then
				Window.close()
			else
				MenuController.open(id)
			end
		end,
		opening = Window.close, -- jamais la liste et une fenêtre en même temps
		click = function()
			SoundPlayer.play("UiClick")
		end,
	})
end

function MenuController.start()
	local requestEquip = Remotes.getEvent("RequestEquipGrapple")
	local requestUpgrade = Remotes.getEvent("RequestUpgradeGrapple")
	MenuController.addEntry({
		id = "grapples",
		label = ":hook: Grapples",
		title = "My grapples",
		options = function()
			return { icon = ":hook:", ribbon = Theme.COLORS.BLUE, size = Vector2.new(880, 610) }
		end,
		order = 1,
		render = function(container)
			if next(cosmeticTabs) then
				renderGrappleTabs(container)
				local cosmetic = cosmeticTabs[grappleTab]
				if cosmetic then
					cosmetic(container)
					return
				end
			end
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
		label = ":book: Bestiary",
		title = "Bestiary",
		options = function()
			return { icon = ":book:", ribbon = Theme.COLORS.PURPLE, size = Vector2.new(880, 610) }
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

	-- Fenêtres des comptoirs de la map (sans bouton)
	MenuController.addEntry({
		id = "grappleStore",
		label = "Shop",
		title = "Grapple Shop",
		options = function()
			return { icon = ":hook:", ribbon = Theme.COLORS.ORANGE }
		end,
		order = 50,
		hidden = true,
		render = function(container)
			GrappleStorePanel.render(container, inventory, coins(), {
				isZoneOpen = MenuController.isGrappleZoneOpen,
				buy = function(id)
					Remotes.getEvent("RequestGrappleBuy"):FireServer(id)
				end,
				equip = function(id)
					requestEquip:FireServer(id)
				end,
			})
		end,
	})
	MenuController.addEntry({
		id = "upgrades",
		label = "Workshop",
		title = "Upgrade Workshop",
		options = function()
			return { icon = ":hammer:", ribbon = Theme.COLORS.ORANGE }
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

	-- Capture : fenêtre fermée, menu masqué, invites coupées (leur touche sert aussi aux QTE)
	player:GetAttributeChangedSignal(Constants.ATTRIBUTES.IS_CAPTURING):Connect(function()
		local capturing = isCapturing()
		if capturing and Window.isAnyOpen() then
			Window.close()
		end
		SideMenu.setHidden(capturing)
		ProximityPromptService.Enabled = not capturing
	end)

	ProgressFeed.connect(onProgressUpdated)
	Remotes.getEvent("ProgressEvent").OnClientEvent:Connect(onProgressEvent)
	CollectionService:GetInstanceAddedSignal(Constants.TAGS.ZONE_BARRIER):Connect(applyBarrier)
	-- Le solde change : les boutons « Améliorer » doivent se réactiver / se griser
	player:GetAttributeChangedSignal(Constants.ATTRIBUTES.COINS):Connect(function()
		MenuController.refresh("grapples")
		MenuController.refresh("grappleStore")
		MenuController.refresh("upgrades")
	end)
end

return MenuController
