--!strict
-- TelemetryService : SEUL endroit qui appelle AnalyticsService (tableaux de bord Economy, Funnel et Custom de Roblox).
-- Appelé par les services serveur APRÈS une action réussie ; aucun remote, aucune donnée sauvegardée.
-- Une erreur d'envoi n'arrête jamais le jeu. Roblox n'enregistre rien depuis Studio : pour voir les envois dans
-- l'Output pendant un test, mettre l'attribut « LogAnalytics » de Workspace à vrai.

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AnalyticsConfig = require(ReplicatedStorage.Shared.Config.AnalyticsConfig)
local DataService = require(script.Parent.DataService)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)

local FIELD_1 = Enum.AnalyticsCustomFieldKeys.CustomField01.Name
local FIELD_2 = Enum.AnalyticsCustomFieldKeys.CustomField02.Name
local FIELD_3 = Enum.AnalyticsCustomFieldKeys.CustomField03.Name

local MOVE_CHECK_INTERVAL = 0.5 -- secondes
local MOVE_SPEED = 4 -- studs/s à l'horizontale : au-delà, le joueur marche (une téléportation ne donne pas de vitesse)

local TelemetryService = {}

-- Pièces du mode Infini en attente d'un envoi groupé
local endlessCoins: { [Player]: number } = {}
-- Joueurs sans aucune capture à leur arrivée : dernière étape atteinte de l'entonnoir FirstMinutes
local minutesDone: { [Player]: number } = {}

local function send(label: string, callback: () -> ())
	local ok, message = pcall(callback)
	if not ok then
		warn(`[TelemetryService] {label} refusé : {message}`)
	elseif RunService:IsStudio() and Workspace:GetAttribute("LogAnalytics") == true then
		print(`[TelemetryService] {label}`)
	end
end

local function economy(
	player: Player,
	flow: AnalyticsConfig.Flow,
	currency: string,
	amount: number,
	balance: number,
	sku: string
)
	local kind = AnalyticsConfig.transactionType(flow, sku)
	send(`{flow} {currency} {amount} -> {balance} {kind} {sku}`, function()
		AnalyticsService:LogEconomyEvent(
			player,
			if flow == "Source" then Enum.AnalyticsEconomyFlowType.Source else Enum.AnalyticsEconomyFlowType.Sink,
			currency,
			amount,
			balance,
			kind,
			sku
		)
	end)
end

local function custom(player: Player, name: string, value: number, fields: { [string]: string }?)
	local details = {}
	for _, key in { FIELD_1, FIELD_2, FIELD_3 } do
		if fields and fields[key] then
			table.insert(details, fields[key])
		end
	end
	send(`{name} {value} {table.concat(details, ", ")}`, function()
		AnalyticsService:LogCustomEvent(player, name, value, fields)
	end)
end

local function flushEndless(player: Player)
	local amount = endlessCoins[player]
	endlessCoins[player] = nil
	local data = DataService.get(player)
	if amount and data then
		economy(player, "Source", AnalyticsConfig.COINS, amount, data.coins, AnalyticsConfig.ENDLESS_SKU)
	end
end

-- Gain ou dépense déjà appliqué. balance : solde APRÈS l'opération.
function TelemetryService.coins(
	player: Player,
	flow: AnalyticsConfig.Flow,
	amount: number,
	balance: number,
	sku: string
)
	if sku == AnalyticsConfig.ENDLESS_SKU then
		endlessCoins[player] = (endlessCoins[player] or 0) + amount
		return
	end
	economy(player, flow, AnalyticsConfig.COINS, amount, balance, sku)
end

function TelemetryService.stars(
	player: Player,
	flow: AnalyticsConfig.Flow,
	amount: number,
	balance: number,
	sku: string
)
	economy(player, flow, AnalyticsConfig.STARS, amount, balance, sku)
end

local function onboarding(player: Player, step: number)
	local name = AnalyticsConfig.ONBOARDING[step]
	if name then
		send(`Onboarding {step} {name}`, function()
			AnalyticsService:LogOnboardingFunnelStepEvent(player, step, name)
		end)
	end
end

-- Objectifs du guide finis, de `from` (exclu) à `to` ; ceux qui suivent le tutoriel sont ignorés
function TelemetryService.guide(player: Player, from: number, to: number)
	for done = from + 1, math.min(to, #AnalyticsConfig.ONBOARDING - 1) do
		onboarding(player, done + 1) -- étape 1 = arrivée
	end
end

-- Premières minutes : sans effet pour un joueur qui a déjà capturé, ou une étape déjà atteinte
function TelemetryService.minute(player: Player, minute: AnalyticsConfig.Minute)
	local done = minutesDone[player]
	local step = done and AnalyticsConfig.nextMinute(done, minute)
	if step == nil then
		return
	end
	minutesDone[player] = if step < #AnalyticsConfig.MINUTES then step else nil
	send(`{AnalyticsConfig.MINUTES_FUNNEL} {step} {minute}`, function()
		-- Une seule progression par joueur : Roblox ignore les étapes répétées à une session suivante
		AnalyticsService:LogFunnelStepEvent(
			player,
			AnalyticsConfig.MINUTES_FUNNEL,
			tostring(player.UserId),
			step,
			minute
		)
	end)
end

local function isWalking(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return false
	end
	local velocity = root.AssemblyLinearVelocity
	return Vector3.new(velocity.X, 0, velocity.Z).Magnitude > MOVE_SPEED
end

local function watchFirstSteps()
	while true do
		task.wait(MOVE_CHECK_INTERVAL)
		for player, done in minutesDone do
			if done == 1 and isWalking(player) then
				TelemetryService.minute(player, "Moved")
			end
		end
	end
end

function TelemetryService.sideQuest(player: Player, id: string)
	local name = AnalyticsConfig.SIDE_EVENTS[id]
	if name then
		custom(player, name, 1)
	end
end

local function world(player: Player, step: number)
	local name = AnalyticsConfig.WORLDS[step]
	send(`{AnalyticsConfig.WORLD_FUNNEL} {step} {name}`, function()
		-- Une seule progression par joueur, sur toutes ses sessions
		AnalyticsService:LogFunnelStepEvent(player, AnalyticsConfig.WORLD_FUNNEL, tostring(player.UserId), step, name)
	end)
end

function TelemetryService.firstCapture(player: Player)
	world(player, AnalyticsConfig.WORLD_FIRST_CAPTURE)
end

function TelemetryService.worldUnlocked(player: Player, zoneId: string)
	local step = AnalyticsConfig.worldStep(zoneId)
	if step then
		world(player, step)
	end
end

function TelemetryService.campaignComplete(player: Player)
	world(player, AnalyticsConfig.WORLD_CAMPAIGN_COMPLETE)
end

function TelemetryService.capture(player: Player, result: string, rarity: string, zoneId: unknown)
	custom(player, AnalyticsConfig.EVENTS.CAPTURE, 1, {
		[FIELD_1] = `Result - {result}`,
		[FIELD_2] = `Rarity - {rarity}`,
		[FIELD_3] = `World - {if typeof(zoneId) == "string" then zoneId else "Unknown"}`,
	})
end

function TelemetryService.campaignDefeat(player: Player, wave: number)
	custom(player, AnalyticsConfig.EVENTS.CAMPAIGN_DEFEAT, wave, {
		[FIELD_1] = `World - {AnalyticsConfig.zoneOfWave(wave)}`,
	})
end

function TelemetryService.endlessRun(player: Player, level: number)
	custom(player, AnalyticsConfig.EVENTS.ENDLESS_RUN, level)
end

function TelemetryService.init() end

function TelemetryService.start()
	DataService.onLoaded(function(player, data)
		-- Profil neuf seulement : un ancien joueur fausserait le départ de l'entonnoir
		if data.guideStep == 0 and data.totalCaptures == 0 then
			onboarding(player, 1)
			minutesDone[player] = 0
			TelemetryService.minute(player, "Joined")
			if data.parkoursDone[ZoneConfig.DEFAULT_ZONE] then
				-- Revenu après avoir fini le parcours : ces étapes ont été envoyées à sa session précédente
				minutesDone[player] = AnalyticsConfig.MINUTE_PARKOUR_DONE
			end
		end
	end)
	-- Enregistré après BattleService (ordre de init.server) : la partie en cours a déjà versé ses derniers gains
	DataService.beforeRelease(flushEndless)
	Players.PlayerRemoving:Connect(function(player)
		task.defer(function()
			endlessCoins[player] = nil
			minutesDone[player] = nil
		end)
	end)
	task.spawn(watchFirstSteps)
	while true do
		task.wait(AnalyticsConfig.BATCH_INTERVAL)
		for _, player in Players:GetPlayers() do
			flushEndless(player)
		end
	end
end

return TelemetryService
