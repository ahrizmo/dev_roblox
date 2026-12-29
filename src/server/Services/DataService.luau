--!strict
-- DataService : chargement et sauvegarde des profils des joueurs (DataStore), version complète (étape 9).
-- - Verrou de session : un seul serveur à la fois détient un profil. Chargement = UpdateAsync qui prend le verrou
--   (attente puis réessais si un autre serveur le tient encore, reprise d'un verrou abandonné après STALE_LOCK).
--   Chaque sauvegarde vérifie qu'on détient toujours le verrou ; sinon on n'écrit RIEN et le joueur est expulsé
--   (sa partie est ouverte ailleurs). La sauvegarde régulière renouvelle le verrou ; départ et arrêt le libèrent.
-- - Migrations : `data.version` + MIGRATIONS (version v -> v + 1). Une donnée plus récente que ce serveur n'est
--   jamais écrasée (joueur expulsé avec un message). Ancien format sans enveloppe converti automatiquement.
-- - Reçus Robux : enregistrés dans le profil (processedReceipts) et sauvegardés avant confirmation (PurchaseService).
-- - Échec de chargement en jeu publié : expulsion, jamais d'écrasement par un profil vide. Studio sans accès aux
--   API : données temporaires non sauvegardées.
-- Règles pures (format, verrou, migrations, complétion) : Modules/SaveLogic, testées par la CI.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Constants = require(ReplicatedStorage.Shared.Constants)
local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local SaveLogic = require(ReplicatedStorage.Shared.Modules.SaveLogic)
local SessionGate = require(ReplicatedStorage.Shared.Modules.SessionGate)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)
local Types = require(ReplicatedStorage.Shared.Types)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)

type PlayerData = Types.PlayerData

-- Retour sur v1 le 28/12/2026 (demande du porteur) : PlayerData_v2, la remise à zéro du 27/12/2026, n'est plus lu ni supprimé.
local STORE_NAME = "PlayerData_v1"
local DATA_VERSION = 1
local LOAD_ATTEMPTS = 6 -- essais de prise du verrou (un autre serveur peut être en train de libérer le profil)
local LOCK_RETRY_DELAY = 5
local SAVE_ATTEMPTS = 3
local RETRY_DELAY = 2
local AUTOSAVE_INTERVAL = 120 -- renouvelle aussi le verrou
-- Verrou non renouvelé depuis 5 min (renouvelé toutes les 120 s) : serveur planté ou dernière sauvegarde ratée,
-- le profil peut être repris. Plus court = joueur bloqué moins longtemps ; garder une marge sur AUTOSAVE_INTERVAL.
local STALE_LOCK = 300
local SHUTDOWN_TIMEOUT = 25
local REJOIN_WAIT = 60 -- secondes max d'attente de la dernière sauvegarde d'un joueur revenu sur ce serveur
local BUDGET_WAIT = 5 -- secondes max d'attente du quota DataStore avant une requête

-- Identifiant unique de CE serveur (game.JobId est vide dans Studio)
local SESSION_ID = HttpService:GenerateGUID(false)

-- Migrations : MIGRATIONS[v] transforme une donnée de version v en version v + 1 (puis DATA_VERSION += 1).
-- Ne jamais modifier une migration déjà publiée : en ajouter une nouvelle.
local MIGRATIONS: { [number]: SaveLogic.Migration } = {}

local DataService = {}

-- Déclenché quand les données d'un joueur sont prêtes : (joueur, données)
DataService.Loaded = Signal.new() :: Signal.Signal<Player, PlayerData>

type Profile = {
	data: PlayerData,
	canSave: boolean, -- faux si les données sont temporaires (Studio sans API) ou si le verrou a été perdu
	dirty: boolean,
	saving: number, -- sauvegardes en cours (la libération attend qu'elles finissent)
}

type LoadStatus = "ok" | "locked" | "newer" | "invalid" | "error" | "studio"

local profiles: { [Player]: Profile } = {}
local store: DataStore? = nil
-- Du début du chargement à la fin de la dernière sauvegarde : un seul passage par joueur dans ce serveur
local gate = SessionGate.new()
local releaseCallbacks: { (Player) -> () } = {}

local function defaultData(): PlayerData
	return {
		version = DATA_VERSION,
		coins = 0,
		totalCaptures = 0,
		bestStreak = 0,
		tutorialDone = false,
		guideStep = 0,
		sideQuests = {},
		bestiary = {},
		grapples = { [GrappleConfig.DEFAULT_GRAPPLE] = { level = 1 } },
		equippedGrapple = GrappleConfig.DEFAULT_GRAPPLE,
		unlockedZones = { [ZoneConfig.DEFAULT_ZONE] = true },
		claimedCollections = {},
		gachaPity = {},
		freeSpinAt = 0,
		pets = {},
		equippedPet = "",
		petBonds = {},
		eggGauge = 0,
		freeEggs = 0,
		starFarmAt = 0,
		mounts = {},
		equippedMount = "",
		stars = 0,
		styles = {},
		equippedStyle = "",
		grappleSkins = {},
		equippedSkin = "",
		paidMonsters = {},
		premiumPity = {},
		processedReceipts = {},
		secretsFound = {},
		parkoursDone = {},
		bestWave = 0,
		baseLevel = 1,
		basePlacements = {},
		monsterLevels = {},
		speciesXp = {},
		monsterXp = 0,
		mutations = {},
		activeMutations = {},
		campaign = { wave = 1, bossesDefeated = 0, coinsEarned = 0, milestonesPaid = 0 },
		infinite = {
			bestTime = 0,
			bestKills = 0,
			bestBosses = 0,
			bestLevel = 0,
			starMilestones = 0,
			totalKills = 0,
			totalBosses = 0,
			coinsEarned = 0,
			runs = 0,
		},
		missions = { day = 0, list = {}, bonusClaimed = false },
		weeklyMissions = { day = 0, list = {}, bonusClaimed = false },
		dailyReward = { claimed = 0, day = 0 },
		thanksGift = false,
		achievements = {},
		settings = table.clone(SettingsConfig.DEFAULTS) :: any,
	}
end

local function keyFor(player: Player): string
	return `u_{player.UserId}`
end

local function newSession(): SaveLogic.Session
	return { id = SESSION_ID, placeId = game.PlaceId, lockedAt = os.time() }
end

-- Attend (brièvement) d'avoir du quota DataStore pour une UpdateAsync.
local function waitForBudget()
	local deadline = os.clock() + BUDGET_WAIT
	while os.clock() < deadline do
		local ok, budget = pcall(function()
			return DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.UpdateAsync)
		end)
		if not ok or budget > 0 then
			return
		end
		task.wait(0.5)
	end
end

-- Charge le profil ET prend le verrou de session, en une seule UpdateAsync.
local function loadData(player: Player): (PlayerData?, LoadStatus)
	local dataStore = store
	if dataStore == nil then
		return nil, if RunService:IsStudio() then "studio" else "error"
	end
	local lastStatus: LoadStatus = "error"
	for attempt = 1, LOAD_ATTEMPTS do
		local status: LoadStatus = "error"
		local loaded: PlayerData? = nil
		waitForBudget()
		local ok, err = pcall(function()
			dataStore:UpdateAsync(keyFor(player), function(raw)
				-- Peut être appelée plusieurs fois par Roblox : ne jamais attendre ici, tout recalculer
				local record = SaveLogic.toRecord(raw)
				if not SaveLogic.canClaim(record.session, SESSION_ID, os.time(), STALE_LOCK) then
					status = "locked"
					return nil -- annule l'écriture
				end
				local data = record.data or (defaultData() :: any)
				local migrated = SaveLogic.migrate(data, MIGRATIONS, DATA_VERSION)
				if migrated ~= "ok" then
					status = migrated
					return nil
				end
				SaveLogic.reconcile(data, defaultData() :: any)
				record.data = data
				record.session = newSession()
				status = "ok"
				loaded = data :: PlayerData
				return record
			end)
		end)
		if ok and status == "ok" and loaded then
			return loaded, "ok"
		end
		if not ok then
			warn(`[DataService] Chargement de {player.Name} : essai {attempt} échoué ({err})`)
			-- Le message reçu est « 403: Cannot write to DataStore from studio if API access is not enabled. » :
			-- le code d'erreur StudioAccessToApisNotAllowed n'apparaît que dans le log du moteur.
			local message = tostring(err)
			if
				RunService:IsStudio()
				and (
					string.find(message, "StudioAccessToApisNotAllowed", 1, true)
					or string.find(message, "API access is not enabled", 1, true)
					or string.find(message, "^403")
				)
			then
				warn(
					"[DataService] Active Game Settings > Security > Studio Access to API Services pour tester la sauvegarde"
				)
				return nil, "studio"
			end
			status = "error"
		elseif status == "newer" or status == "invalid" then
			return nil, status -- inutile de réessayer
		elseif status == "locked" then
			warn(`[DataService] Profil de {player.Name} encore ouvert sur un autre serveur (essai {attempt})`)
		end
		lastStatus = status
		if attempt < LOAD_ATTEMPTS and player.Parent then
			task.wait(if status == "locked" then LOCK_RETRY_DELAY else RETRY_DELAY)
		end
	end
	return nil, lastStatus
end

-- Écrit le profil si ce serveur détient toujours le verrou. `release` libère le verrou (départ, arrêt).
local function saveProfile(player: Player, profile: Profile, release: boolean?): boolean
	local dataStore = store
	if dataStore == nil or not profile.canSave then
		return false
	end
	profile.saving += 1
	local snapshot = profile.data
	local lost = false
	local success = false
	for attempt = 1, SAVE_ATTEMPTS do
		waitForBudget()
		local ok, err = pcall(function()
			dataStore:UpdateAsync(keyFor(player), function(raw)
				local record = SaveLogic.toRecord(raw)
				if not SaveLogic.ownsSession(record.session, SESSION_ID) then
					lost = true
					return nil -- un autre serveur détient le profil : ne surtout pas écraser
				end
				lost = false
				record.data = snapshot :: any
				record.session = if release then nil else newSession()
				return record
			end)
		end)
		if ok then
			success = not lost
			break
		end
		warn(`[DataService] Sauvegarde de {player.Name} : essai {attempt} échoué ({err})`)
		if attempt < SAVE_ATTEMPTS then
			task.wait(RETRY_DELAY)
		end
	end
	profile.saving -= 1
	if lost then
		profile.canSave = false
		warn(`[DataService] Verrou perdu pour {player.Name} : profil ouvert sur un autre serveur, rien n'est écrit`)
		if player.Parent then
			player:Kick("Your game was opened on another server. Rejoin to continue.")
		end
		return false
	end
	if success then
		profile.dirty = false
	end
	return success
end

local KICK_MESSAGES: { [LoadStatus]: string } = {
	locked = "Your game is still open on another server. Try again in a few minutes.",
	newer = "The game was just updated: join a new server to get your progress back.",
	invalid = "Your progress couldn't be read. Try again later (it hasn't been changed).",
	error = "Your progress can't be loaded right now. Try again in a moment.",
	studio = "",
	ok = "",
}

-- Joueur revenu tout de suite sur ce serveur : attend que son départ précédent soit entièrement sauvegardé.
local function waitTurn(player: Player): boolean
	local deadline = os.clock() + REJOIN_WAIT
	while player.Parent do
		if SessionGate.acquire(gate, player.UserId, player) then
			return true
		end
		if os.clock() >= deadline then
			player:Kick(KICK_MESSAGES.locked)
			return false
		end
		task.wait(0.1)
	end
	return false
end

local function onPlayerAdded(player: Player)
	if not waitTurn(player) then
		return
	end
	local data, status = loadData(player)
	if player.Parent == nil then
		-- Parti pendant le chargement : libérer le verrou qu'on vient peut-être de prendre
		if data then
			saveProfile(player, { data = data, canSave = true, dirty = false, saving = 0 }, true)
		end
		SessionGate.release(gate, player.UserId, player)
		return
	end
	local canSave = data ~= nil
	if data == nil then
		if RunService:IsStudio() then
			data = defaultData()
			canSave = false
			warn(`[DataService] {player.Name} : données temporaires NON sauvegardées ({status})`)
		else
			SessionGate.release(gate, player.UserId, player)
			player:Kick(KICK_MESSAGES[status])
			return
		end
	end
	local loaded = data :: PlayerData
	profiles[player] = { data = loaded, canSave = canSave, dirty = false, saving = 0 }
	player:SetAttribute(Constants.ATTRIBUTES.TUTORIAL_DONE, loaded.tutorialDone)
	player:SetAttribute(Constants.ATTRIBUTES.DATA_LOADED, true)
	DataService.Loaded:Fire(player, loaded)
end

-- Attend la fin des sauvegardes en cours d'un profil (au plus `timeout` secondes).
local function waitIdle(profile: Profile, timeout: number)
	local deadline = os.clock() + timeout
	while profile.saving > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
end

-- Dernières écritures des autres services, tant que le profil est encore accessible (une erreur ne bloque rien).
local function runReleaseCallbacks(player: Player)
	for _, callback in releaseCallbacks do
		task.spawn(callback, player)
	end
end

local function onPlayerRemoving(player: Player)
	local profile = profiles[player]
	if profile == nil then
		return
	end
	runReleaseCallbacks(player)
	profiles[player] = nil -- plus de sauvegarde régulière pour ce profil
	waitIdle(profile, 10)
	saveProfile(player, profile, true) -- dernière écriture + libération du verrou
	waitIdle(profile, REJOIN_WAIT) -- une sauvegarde très lente encore en vol écrirait par-dessus le joueur revenu
	SessionGate.release(gate, player.UserId, player)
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

-- Remet un profil à zéro (AdminService, qui expulse ensuite le joueur : son départ l'enregistre). La même table est
-- vidée puis remplie : aucun service ne garde l'ancienne. Les reçus Robux restent, sinon un achat déjà livré le serait deux fois.
function DataService.reset(player: Player): boolean
	local profile = profiles[player]
	if profile == nil then
		return false
	end
	runReleaseCallbacks(player) -- partie en cours terminée d'abord : ses gains sont effacés aussi
	local data = profile.data :: any
	local receipts = data.processedReceipts
	table.clear(data)
	for key, value in defaultData() :: any do
		data[key] = value
	end
	data.processedReceipts = receipts
	profile.dirty = true
	return true
end

-- Vrai si le profil peut être sauvegardé (faux en Studio sans accès aux API, DataStore indisponible, verrou perdu).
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

-- callback(player) est appelé juste avant la dernière sauvegarde (départ du joueur ou arrêt du serveur).
-- Il doit modifier le profil tout de suite, sans attendre.
function DataService.beforeRelease(callback: (Player) -> ())
	table.insert(releaseCallbacks, callback)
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
				-- Même sans changement : la sauvegarde renouvelle le verrou de session
				if profile.saving == 0 then
					task.spawn(saveProfile, player, profile, false)
				end
			end
		end
	end)

	-- Arrêt du serveur : on sauvegarde tout le monde en parallèle avant de laisser le serveur s'éteindre.
	game:BindToClose(function()
		local pending = 0
		for player, profile in profiles do
			pending += 1
			runReleaseCallbacks(player)
			profiles[player] = nil -- évite une seconde libération par PlayerRemoving pendant l'arrêt
			task.spawn(function()
				waitIdle(profile, 5)
				saveProfile(player, profile, true)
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
