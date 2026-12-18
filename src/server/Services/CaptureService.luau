--!strict
-- CaptureService : simulation autoritaire du mini-jeu de capture.
-- Le client n'envoie que « appuyé / relâché » (CaptureInput). Le serveur calcule la jauge, la zone,
-- le curseur, et décide seul de la capture ou de la fuite. Il envoie l'état au joueur ~20 fois/s.
-- Utilisé par GrappleService : begin() quand un monstre est accroché, cancel() si la corde casse.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CaptureConfig = require(ReplicatedStorage.Shared.Config.CaptureConfig)
local Constants = require(ReplicatedStorage.Shared.Constants)
local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)

type GrappleStats = GrappleConfig.GrappleStats
type Difficulty = CaptureConfig.Difficulty
export type CaptureResult = "Captured" | "Escaped" | "Cancelled"
type Phase = "Reel" | "Struggle"

type Session = {
	target: Model,
	stats: GrappleStats,
	difficulty: Difficulty,
	displayName: string,
	rarity: string,
	onFinished: (CaptureResult) -> (),

	gauge: number,
	phase: Phase,
	phaseTime: number,
	elapsed: number,

	zone: number,
	zoneTarget: number,
	zoneSpeedMultiplier: number,
	marker: number,
	markerVelocity: number,
	holding: boolean,

	clickWindowStart: number,
	clicksInWindow: number,
	snapshotTimer: number,
	rng: Random,
}

local CaptureService = {}

-- Déclenché après chaque capture réussie : (joueur, cible). Étape 4 : réapparition ; étape 5 : récompense.
CaptureService.Captured = Signal.new() :: Signal.Signal<Player, Model>

local sessions: { [Player]: Session } = {}
local inputLimiter = RateLimiter.new(CaptureConfig.INPUT_RATE_PER_SECOND, CaptureConfig.INPUT_BURST)
local captureEvent: RemoteEvent
local snapshotEvent: UnreliableRemoteEvent

local function readTargetInfo(target: Model): (string, string)
	local name = target:GetAttribute(Constants.TARGET_ATTRIBUTES.DISPLAY_NAME)
	local rarity = target:GetAttribute(Constants.TARGET_ATTRIBUTES.RARITY)
	return if typeof(name) == "string" then name else target.Name,
		RarityConfig.get(if typeof(rarity) == "string" then rarity else "Common").id
end

local function sendSnapshot(player: Player, session: Session)
	local snapshot: Remotes.CaptureSnapshot = {
		gauge = session.gauge,
		phase = session.phase,
		zone = session.zone,
		marker = session.marker,
		timeLeft = math.max(0, session.difficulty.maxDuration - session.elapsed),
	}
	snapshotEvent:FireClient(player, snapshot)
end

local function pickZoneTarget(session: Session): number
	local half = session.difficulty.zoneWidth / 2
	return session.rng:NextNumber(half, 1 - half)
end

local function finish(player: Player, result: CaptureResult)
	local session = sessions[player]
	if session == nil then
		return
	end
	sessions[player] = nil
	player:SetAttribute(Constants.ATTRIBUTES.IS_CAPTURING, false)
	if result ~= "Cancelled" then
		sendSnapshot(player, session)
	end
	captureEvent:FireClient(player, "Ended", result, session.displayName, session.rarity)
	session.onFinished(result)
	if result == "Captured" then
		CaptureService.Captured:Fire(player, session.target)
	end
end

function CaptureService.isCapturing(player: Player): boolean
	return sessions[player] ~= nil
end

-- Lance le mini-jeu. onFinished est appelé une seule fois avec le résultat.
function CaptureService.begin(player: Player, target: Model, stats: GrappleStats, onFinished: (CaptureResult) -> ())
	if sessions[player] then
		finish(player, "Cancelled")
	end
	local displayName, rarity = readTargetInfo(target)
	local difficulty = CaptureConfig.getDifficulty(rarity)
	local session: Session = {
		target = target,
		stats = stats,
		difficulty = difficulty,
		displayName = displayName,
		rarity = rarity,
		onFinished = onFinished,
		gauge = CaptureConfig.START_GAUGE,
		phase = "Reel",
		phaseTime = 0,
		elapsed = 0,
		zone = 0.5,
		zoneTarget = 0.5,
		zoneSpeedMultiplier = 1,
		marker = 0,
		markerVelocity = 0,
		holding = false,
		clickWindowStart = os.clock(),
		clicksInWindow = 0,
		snapshotTimer = 0,
		rng = Random.new(),
	}
	sessions[player] = session
	player:SetAttribute(Constants.ATTRIBUTES.IS_CAPTURING, true)

	local info: Remotes.CaptureStartInfo = {
		displayName = displayName,
		rarity = rarity,
		gauge = session.gauge,
		maxDuration = difficulty.maxDuration,
		zoneWidth = difficulty.zoneWidth,
	}
	captureEvent:FireClient(player, "Started", info)
end

-- Arrête le mini-jeu sans résultat (corde cassée, outil rangé, joueur parti…).
function CaptureService.cancel(player: Player)
	finish(player, "Cancelled")
end

local function onCaptureInput(player: Player, isDown: unknown)
	if typeof(isDown) ~= "boolean" or not inputLimiter:allow(player) then
		return
	end
	local session = sessions[player]
	if session == nil then
		return
	end

	local isNewPress = isDown and not session.holding
	session.holding = isDown

	if isNewPress and session.phase == "Reel" then
		-- Plafond de clics comptés par seconde : un auto-clicker ne va pas plus vite qu'un bon joueur.
		local now = os.clock()
		if now - session.clickWindowStart >= 1 then
			session.clickWindowStart = now
			session.clicksInWindow = 0
		end
		if session.clicksInWindow < CaptureConfig.MAX_COUNTED_CLICKS_PER_SECOND then
			session.clicksInWindow += 1
			session.gauge += CaptureConfig.CLICK_GAIN * session.stats.clickPower * session.stats.fillSpeed
		end
	end
end

local function stepSession(session: Session, dt: number)
	local difficulty = session.difficulty
	local stats = session.stats
	session.elapsed += dt
	session.phaseTime += dt

	if session.phase == "Reel" then
		session.gauge -= difficulty.decayPerSecond / stats.pullPower * dt
		if session.phaseTime >= difficulty.reelDuration then
			-- Début d'une phase de résistance
			session.phase = "Struggle"
			session.phaseTime = 0
			session.marker = 0
			session.markerVelocity = 0
			session.zone = pickZoneTarget(session)
			session.zoneTarget = pickZoneTarget(session)
			session.zoneSpeedMultiplier = 1
		end
	else
		session.marker, session.markerVelocity =
			CaptureConfig.stepMarker(session.marker, session.markerVelocity, session.holding, dt)

		-- Mouvement de la zone, avec des mouvements brusques aléatoires
		if session.rng:NextNumber() < difficulty.jumpChancePerSecond * dt then
			session.zoneTarget = pickZoneTarget(session)
			session.zoneSpeedMultiplier = 3
		end
		local delta = session.zoneTarget - session.zone
		local step = difficulty.zoneSpeed * session.zoneSpeedMultiplier * dt
		if math.abs(delta) <= step then
			session.zone = session.zoneTarget
			session.zoneTarget = pickZoneTarget(session)
			session.zoneSpeedMultiplier = 1
		else
			session.zone += math.sign(delta) * step
		end

		local inside = math.abs(session.marker - session.zone) <= difficulty.zoneWidth / 2
		if inside then
			session.gauge += difficulty.insideGainPerSecond * stats.fillSpeed * dt
		else
			session.gauge -= difficulty.outsideLossPerSecond / stats.pullPower * dt
		end

		if session.phaseTime >= difficulty.struggleDuration then
			session.phase = "Reel"
			session.phaseTime = 0
		end
	end

	session.gauge = math.clamp(session.gauge, 0, 1)
end

local function onHeartbeat(dt: number)
	for player, session in sessions do
		stepSession(session, dt)
		if session.gauge >= 1 then
			finish(player, "Captured")
		elseif session.gauge <= 0 or session.elapsed >= session.difficulty.maxDuration then
			finish(player, "Escaped")
		else
			session.snapshotTimer += dt
			if session.snapshotTimer >= 1 / CaptureConfig.SNAPSHOT_RATE then
				session.snapshotTimer = 0
				sendSnapshot(player, session)
			end
		end
	end
end

function CaptureService.init()
	captureEvent = Remotes.getEvent("CaptureEvent")
	snapshotEvent = Remotes.getUnreliableEvent("CaptureSnapshot")
end

function CaptureService.start()
	Remotes.getEvent("CaptureInput").OnServerEvent:Connect(onCaptureInput)
	Players.PlayerRemoving:Connect(function(player: Player)
		sessions[player] = nil
		inputLimiter:remove(player)
	end)
	RunService.Heartbeat:Connect(onHeartbeat)
end

return CaptureService
