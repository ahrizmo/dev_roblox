--!strict
-- DataService : chargement et sauvegarde des données des joueurs (DataStore). Version minimale (étape 5) :
-- - chargement à l'arrivée (3 essais), complété avec le modèle par défaut (nouveaux champs) ;
-- - sauvegarde régulière, à la déconnexion et à l'arrêt du serveur (BindToClose) ;
-- - si le chargement échoue en jeu publié : le joueur est expulsé avec un message, pour ne JAMAIS écraser
--   ses vraies données avec un profil vide. Dans Studio sans accès aux API : données temporaires non sauvegardées.
-- Étape 9 : verrou de session (un seul serveur à la fois sur un profil), migrations, historique des reçus.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Constants = require(ReplicatedStorage.Shared.Constants)
local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)
local Types = require(ReplicatedStorage.Shared.Types)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)

type PlayerData = Types.PlayerData

local STORE_NAME = "PlayerData_v1"
local DATA_VERSION = 1
local LOAD_ATTEMPTS = 3
local SAVE_ATTEMPTS = 3
local RETRY_DELAY = 2
local AUTOSAVE_INTERVAL = 120
local SHUTDOWN_TIMEOUT = 25

local DataService = {}

-- Déclenché quand les données d'un joueur sont prêtes : (joueur, données)
DataService.Loaded = Signal.new() :: Signal.Signal<Player, PlayerData>

type Profile = {
	data: PlayerData,
	canSave: boolean, -- faux si les données sont temporaires (Studio sans API, ou échec de chargement)
	dirty: boolean,
}

local profiles: { [Player]: Profile } = {}
local store: DataStore? = nil

local function defaultData(): PlayerData
	return {
		version = DATA_VERSION,
		coins = 0,
		totalCaptures = 0,
		bestStreak = 0,
		tutorialDone = false,
		bestiary = {},
		grapples = { [GrappleConfig.DEFAULT_GRAPPLE] = { level = 1 } },
		equippedGrapple = GrappleConfig.DEFAULT_GRAPPLE,
		unlockedZones = { [ZoneConfig.DEFAULT_ZONE] = true },
		claimedCollections = {},
		fragments = 0,
		gachaPity = {},
		freeSpinAt = 0,
		stars = 0,
		styles = {},
		equippedStyle = "",
		premiumPity = {},
		processedReceipts = {},
	}
end

-- Ajoute les champs manquants (profil créé avant l'ajout d'un champ) sans toucher aux valeurs existantes.
local function reconcile(target: { [any]: any }, template: { [any]: any })
	for key, value in template do
		if target[key] == nil then
			target[key] = if typeof(value) == "table" then table.clone(value) else value
		elseif typeof(value) == "table" and typeof(target[key]) == "table" and next(value) ~= nil then
			reconcile(target[key], value)
		end
	end
end

local function keyFor(player: Player): string
	return `u_{player.UserId}`
end

local function loadData(player: Player): (PlayerData?, boolean)
	local dataStore = store
	if dataStore == nil then
		return defaultData(), false
	end
	for attempt = 1, LOAD_ATTEMPTS do
		local ok, result = pcall(function()
			return dataStore:GetAsync(keyFor(player))
		end)
		if ok then
			local data = if typeof(result) == "table" then result else defaultData()
			reconcile(data, defaultData() :: any)
			return data :: PlayerData, true
		end
		warn(`[DataService] Chargement de {player.Name} : essai {attempt} échoué ({result})`)
		if string.find(tostring(result), "StudioAccessToApisNotAllowed", 1, true) then
			-- Studio sans « Enable Studio Access to API Services » : inutile de réessayer
			warn(
				"[DataService] Active Game Settings > Security > Studio Access to API Services pour tester la sauvegarde"
			)
			return nil, false
		end
		if attempt < LOAD_ATTEMPTS then
			task.wait(RETRY_DELAY)
		end
	end
	return nil, false
end

local function saveProfile(player: Player, profile: Profile): boolean
	local dataStore = store
	if dataStore == nil or not profile.canSave then
		return false
	end
	local snapshot = profile.data
	for attempt = 1, SAVE_ATTEMPTS do
		local ok, err = pcall(function()
			dataStore:UpdateAsync(keyFor(player), function()
				return snapshot
			end)
		end)
		if ok then
			profile.dirty = false
			return true
		end
		warn(`[DataService] Sauvegarde de {player.Name} : essai {attempt} échoué ({err})`)
		if attempt < SAVE_ATTEMPTS then
			task.wait(RETRY_DELAY)
		end
	end
	return false
end

local function onPlayerAdded(player: Player)
	local data, canSave = loadData(player)
	if player.Parent == nil then
		return -- parti pendant le chargement
	end
	if data == nil then
		if RunService:IsStudio() then
			data = defaultData()
			canSave = false
		else
			player:Kick("Impossible de charger ta progression pour le moment. Réessaie dans quelques instants.")
			return
		end
	end
	local loaded = data :: PlayerData
	profiles[player] = { data = loaded, canSave = canSave, dirty = false }
	player:SetAttribute(Constants.ATTRIBUTES.TUTORIAL_DONE, loaded.tutorialDone)
	player:SetAttribute(Constants.ATTRIBUTES.DATA_LOADED, true)
	DataService.Loaded:Fire(player, loaded)
end

local function onPlayerRemoving(player: Player)
	local profile = profiles[player]
	if profile == nil then
		return
	end
	saveProfile(player, profile)
	profiles[player] = nil
end

-- Données d'un joueur, ou nil si elles ne sont pas (encore) chargées. Modifier la table puis appeler markDirty.
function DataService.get(player: Player): PlayerData?
	local profile = profiles[player]
	return if profile then profile.data else nil
end

function DataService.markDirty(player: Player)
	local profile = profiles[player]
	if profile then
		profile.dirty = true
	end
end

-- Sauvegarde immédiate (achats Robux : le reçu doit être enregistré AVANT de confirmer l'achat à Roblox).
-- Renvoie vrai si la sauvegarde a réussi.
function DataService.saveNow(player: Player): boolean
	local profile = profiles[player]
	return profile ~= nil and saveProfile(player, profile)
end

-- Vrai si le profil peut être sauvegardé (faux en Studio sans accès aux API, ou DataStore indisponible).
function DataService.canSave(player: Player): boolean
	local profile = profiles[player]
	return profile ~= nil and profile.canSave and store ~= nil
end

-- Appelle callback pour chaque joueur déjà chargé, puis pour chaque futur chargement.
function DataService.onLoaded(callback: (Player, PlayerData) -> ())
	for player, profile in profiles do
		task.spawn(callback, player, profile.data)
	end
	DataService.Loaded:Connect(callback)
end

function DataService.init()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn(`[DataService] DataStore indisponible ({result}) : progression non sauvegardée`)
	end
end

function DataService.start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(onPlayerRemoving)

	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_INTERVAL)
			for player, profile in profiles do
				if profile.dirty then
					task.spawn(saveProfile, player, profile)
				end
			end
		end
	end)

	-- Arrêt du serveur : on sauvegarde tout le monde en parallèle avant de laisser le serveur s'éteindre.
	game:BindToClose(function()
		local pending = 0
		for player, profile in profiles do
			pending += 1
			task.spawn(function()
				saveProfile(player, profile)
				pending -= 1
			end)
		end
		local deadline = os.clock() + SHUTDOWN_TIMEOUT
		while pending > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return DataService
