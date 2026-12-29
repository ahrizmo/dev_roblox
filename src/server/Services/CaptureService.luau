--!strict
-- CaptureService : logique autoritaire du mini-jeu de capture.
-- Le client n'envoie que ses clics et ses réponses au QTE (CaptureInput). Le serveur calcule la jauge,
-- tire les touches du QTE, vérifie les délais et décide seul de la capture ou de la fuite.
-- Pendant un QTE (résistance ou final), la jauge et le chrono sont en pause.
-- Jauge pleine -> QTE final : c'est lui qui valide la capture (pas d'attente avec une jauge pleine).
-- Utilisé par GrappleService : begin() quand un monstre est accroché, cancel() si la corde casse.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CaptureConfig = require(ReplicatedStorage.Shared.Config.CaptureConfig)
local CaptureLogic = require(ReplicatedStorage.Shared.Modules.CaptureLogic)
local Constants = require(ReplicatedStorage.Shared.Constants)
local DebugTuningService = require(script.Parent.DebugTuningService)
local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)
local TelemetryService = require(script.Parent.TelemetryService)

type GrappleStats = GrappleConfig.GrappleStats
type Difficulty = CaptureConfig.Difficulty
export type CaptureResult = "Captured" | "Escaped" | "Cancelled"
type Phase = "Reel" | "Qte" | "Final"

type ActivePrompt = {
	id: number,
	keyIndex: number,
	deadline: number,
	window: number, -- temps pour répondre, une fois la touche à l'écran
}

type Session = {
	target: Model,
	stats: CaptureLogic.Power, -- grappin du joueur, rapporté à la résistance de la zone du monstre
	difficulty: Difficulty,
	level: CaptureConfig.DifficultyLevel, -- niveau affiché au joueur
	displayName: string,
	rarity: string,
	onFinished: (CaptureResult) -> (),

	gauge: number,
	phase: Phase,
	reelTime: number, -- temps passé dans la phase Reel en cours
	elapsed: number, -- temps de phase Reel cumulé (le chrono s'arrête pendant les QTE)

	prompt: ActivePrompt?,
	promptsShown: number,
	misses: number, -- erreurs dans le QTE en cours
	totalMisses: number, -- erreurs depuis l'accroche (0 à la fin = capture parfaite)
	nextPromptAt: number, -- os.clock() de la prochaine touche (pause entre deux touches)

	clickWindowStart: number,
	clicksInWindow: number,
	countedClicks: number, -- depuis l'accroche
	snapshotTimer: number,
	rng: Random,
}

local CaptureService = {}

-- Déclenché après chaque capture réussie : (joueur, cible, série, série de parfaites ; 0 = pas parfaite).
CaptureService.Captured = Signal.new() :: Signal.Signal<Player, Model, number, number>

local sessions: { [Player]: Session } = {}
-- Captures réussies d'affilée (remise à zéro quand un monstre s'échappe). Étape 5 : bonus de série.
local streaks: { [Player]: number } = {}
-- Captures parfaites d'affilée (remise à zéro par une capture imparfaite ou une fuite, pas par une annulation)
local perfectStreaks: { [Player]: number } = {}
local nextPromptId = 0
-- Numéro de chaque message envoyé : le client écarte les états arrivés en retard (Modules/MessageOrder)
local messageSeq = 0
local inputLimiter = RateLimiter.new(CaptureConfig.INPUT_RATE_PER_SECOND, CaptureConfig.INPUT_BURST)
local captureEvent: RemoteEvent
local snapshotEvent: UnreliableRemoteEvent

local function readTargetInfo(target: Model): (string, string)
	local name = target:GetAttribute(Constants.TARGET_ATTRIBUTES.DISPLAY_NAME)
	local rarity = target:GetAttribute(Constants.TARGET_ATTRIBUTES.RARITY)
	return if typeof(name) == "string" then name else target.Name,
		RarityConfig.get(if typeof(rarity) == "string" then rarity else "Common").id
end

local function nextSeq(): number
	messageSeq += 1
	return messageSeq
end

local function sendSnapshot(player: Player, session: Session)
	local snapshot: Remotes.CaptureSnapshot = {
		seq = nextSeq(),
		gauge = session.gauge,
		phase = session.phase,
		timeLeft = math.max(0, session.difficulty.maxDuration - session.elapsed),
	}
	snapshotEvent:FireClient(player, snapshot)
end

local function finish(player: Player, result: CaptureResult)
	local session = sessions[player]
	if session == nil then
		return
	end
	sessions[player] = nil
	player:SetAttribute(Constants.ATTRIBUTES.IS_CAPTURING, false)

	if result == "Captured" then
		streaks[player] = (streaks[player] or 0) + 1
		perfectStreaks[player] = if session.totalMisses == 0 then (perfectStreaks[player] or 0) + 1 else 0
	elseif result == "Escaped" then
		streaks[player] = 0
		perfectStreaks[player] = 0
	end
	local streak = streaks[player] or 0
	local perfectStreak = if result == "Captured" then perfectStreaks[player] or 0 else 0

	if result ~= "Cancelled" then
		sendSnapshot(player, session)
		local zoneId = session.target:GetAttribute(Constants.TARGET_ATTRIBUTES.ZONE_ID)
		TelemetryService.capture(player, result, session.rarity, zoneId)
	end
	-- Fuite due à un grappin trop faible : le client l'explique une fois la fuite terminée
	local weakGrapple = result == "Escaped"
		and CaptureLogic.isGrappleToBlame(session.level, session.countedClicks, session.elapsed)
	captureEvent:FireClient(
		player,
		"Ended",
		result,
		session.displayName,
		session.rarity,
		streak,
		perfectStreak,
		weakGrapple
	)
	session.onFinished(result)
	if result == "Captured" then
		CaptureService.Captured:Fire(player, session.target, streak, perfectStreak)
	end
end

local function promptCount(session: Session): number
	return math.max(
		1,
		if session.phase == "Final" then session.difficulty.finalPrompts else session.difficulty.qtePrompts
	)
end

local function showNextPrompt(player: Player, session: Session)
	nextPromptId += 1
	session.promptsShown += 1
	local window = CaptureLogic.promptWindow(session.difficulty, session.stats, session.promptsShown)
	-- Les monstres rares utilisent plus de touches différentes.
	local keyCount = math.clamp(math.floor(session.difficulty.keyCount), 1, #CaptureConfig.QTE_KEYS)
	local keyIndex = session.rng:NextInteger(1, keyCount)
	session.prompt = {
		id = nextPromptId,
		keyIndex = keyIndex,
		deadline = CaptureLogic.promptDeadline(os.clock(), window, player:GetNetworkPing()),
		window = window,
	}
	local prompt: Remotes.QtePrompt = {
		seq = nextSeq(),
		id = nextPromptId,
		keyIndex = keyIndex,
		x = session.rng:NextNumber(0.25, 0.75),
		y = session.rng:NextNumber(0.25, 0.55),
		window = window,
		index = session.promptsShown,
		count = promptCount(session),
		final = session.phase == "Final",
	}
	captureEvent:FireClient(player, "QtePrompt", prompt)
end

local function startQte(session: Session, phase: Phase)
	session.phase = phase
	session.prompt = nil
	session.promptsShown = 0
	session.misses = 0
	session.nextPromptAt = os.clock() + CaptureConfig.QTE_GAP
end

-- Jauge pleine : le QTE final démarre À L'INSTANT (première touche envoyée tout de suite, sans pause),
-- même au milieu d'un QTE de résistance (les touches restantes de celui-ci sont abandonnées).
local function startFinal(player: Player, session: Session)
	session.gauge = 1
	startQte(session, "Final")
	sendSnapshot(player, session) -- le client voit tout de suite la jauge pleine et la phase Final
	showNextPrompt(player, session)
end

local function backToReel(player: Player, session: Session)
	session.phase = "Reel"
	session.reelTime = 0
	session.prompt = nil
	sendSnapshot(player, session) -- le joueur peut recliquer tout de suite
end

-- Fin d'un QTE de résistance : combo si aucune erreur, puis QTE final si la jauge est pleine.
local function endResistanceQte(player: Player, session: Session)
	if session.misses == 0 then
		session.gauge = math.min(1, session.gauge + CaptureConfig.PERFECT_BONUS)
		captureEvent:FireClient(player, "QtePerfect")
	end
	if session.gauge >= 1 then
		startFinal(player, session)
	else
		backToReel(player, session)
	end
end

-- Échec du QTE final : la jauge retombe et la capture continue.
local function failFinal(player: Player, session: Session)
	session.gauge = CaptureConfig.FINAL_FAIL_GAUGE
	captureEvent:FireClient(player, "FinalFailed")
	backToReel(player, session)
end

-- Résout la touche en cours (réussie ou ratée) et prépare la suivante ou la fin du QTE.
local function resolvePrompt(player: Player, session: Session, success: boolean)
	local prompt = session.prompt
	if prompt == nil then
		return
	end
	session.prompt = nil
	if not success then
		session.misses += 1
		session.totalMisses += 1
	end
	captureEvent:FireClient(player, "QteResult", prompt.id, success)

	if session.phase == "Final" then
		-- Pendant le QTE final, la jauge reste pleine : seules les erreurs comptent.
		if session.misses > session.difficulty.finalAllowedMisses then
			failFinal(player, session)
		elseif session.promptsShown >= promptCount(session) then
			finish(player, "Captured")
		else
			session.nextPromptAt = os.clock() + CaptureConfig.QTE_GAP
		end
		return
	end

	if success then
		session.gauge += session.difficulty.qteSuccessBonus
	else
		session.gauge -= session.difficulty.qteMissPenalty / session.stats.pullPower
	end
	session.gauge = math.clamp(session.gauge, 0, 1)
	if session.gauge >= 1 then
		startFinal(player, session)
	elseif session.promptsShown >= promptCount(session) then
		endResistanceQte(player, session)
	else
		session.nextPromptAt = os.clock() + CaptureConfig.QTE_GAP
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
	local difficulty = DebugTuningService.getDifficulty(rarity)
	local power = CaptureLogic.powerAgainst(
		stats,
		target:GetAttribute(Constants.TARGET_ATTRIBUTES.ZONE_ID),
		target:GetAttribute(Constants.TARGET_ATTRIBUTES.MONSTER_ID)
	)
	local now = os.clock()
	local session: Session = {
		target = target,
		stats = power,
		difficulty = difficulty,
		level = CaptureLogic.shownLevelFor(difficulty, power),
		displayName = displayName,
		rarity = rarity,
		onFinished = onFinished,
		gauge = CaptureConfig.START_GAUGE,
		phase = "Reel",
		reelTime = 0,
		elapsed = 0,
		prompt = nil,
		promptsShown = 0,
		misses = 0,
		totalMisses = 0,
		nextPromptAt = now,
		clickWindowStart = now,
		clicksInWindow = 0,
		countedClicks = 0,
		snapshotTimer = 0,
		rng = Random.new(),
	}
	sessions[player] = session
	player:SetAttribute(Constants.ATTRIBUTES.IS_CAPTURING, true)

	local info: Remotes.CaptureStartInfo = {
		seq = nextSeq(),
		displayName = displayName,
		rarity = rarity,
		gauge = session.gauge,
		maxDuration = difficulty.maxDuration,
		streak = streaks[player] or 0,
		level = session.level.id,
	}
	captureEvent:FireClient(player, "Started", info)
end

-- Arrête le mini-jeu sans résultat (corde cassée, outil rangé, joueur parti…). Ne casse pas la série.
function CaptureService.cancel(player: Player)
	finish(player, "Cancelled")
end

local function onClick(player: Player, session: Session)
	if session.phase ~= "Reel" then
		return
	end
	-- Plafond de clics comptés par seconde : un auto-clicker ne va pas plus vite qu'un bon joueur.
	local now = os.clock()
	if now - session.clickWindowStart >= 1 then
		session.clickWindowStart = now
		session.clicksInWindow = 0
	end
	if session.clicksInWindow < CaptureConfig.MAX_COUNTED_CLICKS_PER_SECOND then
		session.clicksInWindow += 1
		session.countedClicks += 1
		session.gauge = math.min(1, session.gauge + CaptureConfig.CLICK_GAIN * session.stats.clickPower)
		if session.gauge >= 1 then
			startFinal(player, session)
		end
	end
end

local function onQteAnswer(player: Player, session: Session, promptId: unknown, keyIndex: unknown)
	local prompt = session.prompt
	if session.phase == "Reel" or prompt == nil then
		return
	end
	if typeof(promptId) ~= "number" or typeof(keyIndex) ~= "number" or promptId ~= prompt.id then
		return -- réponse à une ancienne touche : ignorée
	end
	local inTime = os.clock() <= prompt.deadline
	resolvePrompt(player, session, inTime and keyIndex == prompt.keyIndex)
end

-- La touche est à l'écran du joueur : son délai court à partir de maintenant.
local function onQteShown(player: Player, session: Session, promptId: unknown)
	local prompt = session.prompt
	if prompt and promptId == prompt.id then
		prompt.deadline =
			CaptureLogic.shownDeadline(prompt.deadline, os.clock(), prompt.window, player:GetNetworkPing())
	end
end

local function onCaptureInput(player: Player, kind: unknown, promptId: unknown, keyIndex: unknown)
	if not inputLimiter:allow(player) then
		return
	end
	local session = sessions[player]
	if session == nil then
		return
	end
	if kind == "Click" then
		onClick(player, session)
	elseif kind == "Qte" then
		onQteAnswer(player, session, promptId, keyIndex)
	elseif kind == "QteShown" then
		onQteShown(player, session, promptId)
	end
end

local function stepSession(player: Player, session: Session, dt: number)
	if session.phase == "Reel" then
		session.elapsed += dt
		session.reelTime += dt
		session.gauge = math.max(0, session.gauge - session.difficulty.decayPerSecond / session.stats.pullPower * dt)
		if session.gauge >= 1 then
			startFinal(player, session) -- filet de sécurité : jauge pleine sans passer par un clic
		elseif session.reelTime >= session.difficulty.reelDuration and session.difficulty.qtePrompts > 0 then
			startQte(session, "Qte")
		end
	else
		-- QTE (résistance ou final) : jauge et chrono en pause, seules les touches comptent.
		local now = os.clock()
		local prompt = session.prompt
		if prompt and now > prompt.deadline then
			resolvePrompt(player, session, false) -- trop lent
		elseif prompt == nil and now >= session.nextPromptAt then
			showNextPrompt(player, session)
		end
	end
end

local function onHeartbeat(dt: number)
	for player, session in sessions do
		stepSession(player, session, dt)
		if sessions[player] ~= session then
			continue -- capture terminée pendant ce pas (QTE final réussi)
		end
		-- La capture n'est validée que par le QTE final ; ici on ne décide que la fuite.
		if session.gauge <= 0 or session.elapsed >= session.difficulty.maxDuration then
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
		streaks[player] = nil
		perfectStreaks[player] = nil
		inputLimiter:remove(player)
	end)
	RunService.Heartbeat:Connect(onHeartbeat)
end

return CaptureService
