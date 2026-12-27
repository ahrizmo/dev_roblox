--!strict
-- LobbyController : côté client du camp des chasseurs.
-- - Panneaux et prompts des portails mis à jour localement (« Voyager » si la zone est débloquée, sinon prix).
-- - Borne de déblocage devant chaque parcours (tag ZoneUnlockButton) : texte et couleur selon le joueur.
-- - Autel d'invocation : ouvre la fenêtre Invocation (le tirage reste décidé par GachaService).
-- - Grand livre des Archives (nouvelle map) : ouvre la fenêtre Bestiaire (lecture seule).
-- - Comptoirs des boutiques (nouvelle map) : ouvrent la fenêtre de leur boutique (LobbyConfig.SHOP_COUNTERS).
-- - Indicateur « zone sûre » quand le joueur entre dans le camp (attribut InLobby écrit par le serveur).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local LobbyConfig = require(ReplicatedStorage.Shared.Config.LobbyConfig)
local MenuController = require(script.Parent.MenuController)
local MissionsController = require(script.Parent.MissionsController)
local ProgressFeed = require(script.Parent.Parent.ProgressFeed)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Theme = require(script.Parent.Parent.UI.Theme)
local Window = require(script.Parent.Parent.UI.Window)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)

local LobbyController = {}

local player = Players.LocalPlayer

-- Prompts de la map qui ouvrent seulement une fenêtre (attribut LobbyAction -> id du menu)
local MENU_ACTIONS: { [string]: string } = {
	Gacha = "gacha",
	Bestiary = "bestiary",
}
local unlockedZones: { [string]: boolean } = {}
local parkoursDone: { [string]: number } = {}
local lastSafeToast = -math.huge

local function updatePortal(surface: Instance)
	local zoneId = surface:GetAttribute(Constants.TARGET_ATTRIBUTES.ZONE_ID)
	local zone = if typeof(zoneId) == "string" then ZoneConfig.get(zoneId) else nil
	if zone == nil then
		return
	end
	local unlock = zone.unlock
	local open = unlock == nil or unlockedZones[zone.id] == true
	local sign = surface:FindFirstChild("PortalSign")
	local label = sign and sign:FindFirstChildOfClass("TextLabel")
	if label then
		label.Text = if open or unlock == nil
			then `:portal: {zone.displayName}`
			else `:lock: {zone.displayName}\n{unlock.cost} {EconomyConfig.CURRENCY_ICON} · Campaign wave {unlock.requiredWave}`
	end
	-- Prompt sur la surface (camp) ou sur un Attachment de la surface (arches de la nouvelle map)
	local prompt = surface:FindFirstChildWhichIsA("ProximityPrompt", true)
	if prompt then
		-- Monde relié par un parcours : portail fermé tant qu'il n'a pas été terminé (revérifié par LobbyService)
		local needsParkour = zone.world ~= nil and zone.world.parkour ~= nil and parkoursDone[zone.id] == nil
		prompt.ActionText = if not open then "Unlock" elseif needsParkour then "Finish the parkour" else "Travel"
	end
end

-- Borne de déblocage devant un parcours : rouge avec le prix et la vague demandée, verte une fois le monde ouvert
local function updateUnlockButton(model: Instance)
	local zoneId = model:GetAttribute(Constants.TARGET_ATTRIBUTES.ZONE_ID)
	local zone = if typeof(zoneId) == "string" then ZoneConfig.get(zoneId) else nil
	local button = model:FindFirstChild("Button")
	local board = model:FindFirstChild("Board")
	local label = board and board:FindFirstChildWhichIsA("TextLabel", true)
	if zone == nil or zone.unlock == nil or button == nil or not button:IsA("BasePart") or label == nil then
		return
	end
	local open = unlockedZones[zone.id] == true
	local bestWave = tonumber(player:GetAttribute(Constants.ATTRIBUTES.BEST_WAVE)) or 0
	local waveReady = bestWave >= zone.unlock.requiredWave
	button.Color = if open
		then Color3.fromRGB(74, 196, 28)
		elseif waveReady then Color3.fromRGB(255, 196, 36)
		else Color3.fromRGB(230, 50, 50)
	label.Text = if open
		then `:check: {zone.displayName}\nWorld open: safe travels!`
		else `:lock: {zone.displayName}\n{Theme.number(zone.unlock.cost)} {EconomyConfig.CURRENCY_ICON} · wave {math.min(
			bestWave,
			zone.unlock.requiredWave
		)}/{zone.unlock.requiredWave}`
	local prompt = button:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.Enabled = not open
	end
end

local function updateAllPortals()
	for _, model in CollectionService:GetTagged(Constants.TAGS.ZONE_UNLOCK_BUTTON) do
		updateUnlockButton(model)
	end
	for _, surface in CollectionService:GetTagged(Constants.TAGS.LOBBY_PORTAL) do
		updatePortal(surface)
	end
end

local function onSafeChanged()
	if player:GetAttribute(Constants.ATTRIBUTES.IN_LOBBY) ~= true then
		return
	end
	local now = os.clock()
	if now - lastSafeToast > 30 then -- pas de notification à chaque aller-retour
		lastSafeToast = now
		Window.toast(":tent: Hunters' camp: safe zone, grapple put away", Color3.fromRGB(255, 210, 140), 3)
	end
end

function LobbyController.init() end

function LobbyController.start()
	CollectionService:GetInstanceAddedSignal(Constants.TAGS.LOBBY_PORTAL):Connect(updatePortal)
	CollectionService:GetInstanceAddedSignal(Constants.TAGS.ZONE_UNLOCK_BUTTON):Connect(updateUnlockButton)
	player:GetAttributeChangedSignal(Constants.ATTRIBUTES.BEST_WAVE):Connect(updateAllPortals)
	updateAllPortals()
	-- Bouton du HUD : retour au spawn du hub, de partout (le serveur vérifie tout)
	local hubRequest = Remotes.getEvent("RequestReturnToHub")
	MenuController.addEntry({
		id = "returnToHub",
		label = ":portal: Hub",
		title = "Return to hub",
		order = 97, -- à gauche de « Base »
		standalone = true,
		render = function() end,
		action = function()
			hubRequest:FireServer()
		end,
	})
	ProgressFeed.connect(function(section: unknown, state: unknown)
		if section == "Zones" and typeof(state) == "table" then
			local unlocked = (state :: any).unlocked
			unlockedZones = if typeof(unlocked) == "table" then unlocked else {}
			local done = (state :: any).parkours
			parkoursDone = if typeof(done) == "table" then done else {}
			updateAllPortals()
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, who: Player)
		local action = prompt:GetAttribute(Constants.LOBBY_ACTION)
		local menuId = if typeof(action) == "string" then MENU_ACTIONS[action] else nil
		if action == "Shop" then
			-- Comptoir de boutique : fenêtre de la boutique (ShopId, Wing copiés sur l'invite par LobbyService)
			local info = LobbyConfig.getShopCounter(prompt:GetAttribute("ShopId"), prompt:GetAttribute("Wing"))
			menuId = if info then info.menu else nil
			if who == player and prompt:GetAttribute("Wing") == "Login" then
				MissionsController.showLogin() -- podium du 7e jour : la fenêtre Quêtes s'ouvre sur le calendrier
			end
		end
		if who == player and menuId then
			MenuController.open(menuId)
		end
	end)
	player:GetAttributeChangedSignal(Constants.ATTRIBUTES.IN_LOBBY):Connect(onSafeChanged)
end

return LobbyController
