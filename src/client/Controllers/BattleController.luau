--!strict
-- BattleController : côté client du champ de bataille (défense de voie, modes Campagne et Infini).
-- - Affiche l'état de sa voie envoyé par le serveur (BattleUpdated) dans BattleHud.
-- - Bouton « Combat » du menu : fenêtre de choix du mode (Campagne / Infini), UI/BattleModesPanel.
-- - La même fenêtre s'ouvre toute seule quand le joueur arrive sur le fort de sa base (une fois par arrivée).
-- - Annonces (BattleEvent) : boss en approche, vague validée, défaite, fin de partie infinie ; destruction et
--   reconstruction des bases (vues par tous les joueurs, BattleFx).
-- - Prompts des emplacements : visibles seulement sur sa propre voie (réglage local) ; ouvrir un emplacement
--   affiche le choix du monstre. Le client n'envoie que des intentions (RequestBattleAction).
-- - Coups des monstres posés (BattleShot) : animation d'attaque du monstre (MonsterVisualsController.attack), ou simple
--   trait lumineux s'il est trop loin pour être animé.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BattleFx = require(script.Parent.Parent.Effects.BattleFx)
local BattleHud = require(script.Parent.Parent.UI.BattleHud)
local BattleLogic = require(ReplicatedStorage.Shared.Modules.BattleLogic)
local BattleModesPanel = require(script.Parent.Parent.UI.BattleModesPanel)
local BattleRewards = require(ReplicatedStorage.Shared.Modules.BattleRewards)
local CampaignConfig = require(ReplicatedStorage.Shared.Config.CampaignConfig)
local CampaignEndingScreen = require(script.Parent.Parent.UI.CampaignEndingScreen)
local CaptureSceneController = require(script.Parent.CaptureSceneController)
local ChestOpening = require(script.Parent.Parent.Effects.ChestOpening)
local CoinsHud = require(script.Parent.Parent.UI.CoinsHud)
local Constants = require(ReplicatedStorage.Shared.Constants)
local GuidePanel = require(script.Parent.Parent.UI.GuidePanel)
local InfiniteConfig = require(ReplicatedStorage.Shared.Config.InfiniteConfig)
local MenuController = require(script.Parent.MenuController)
local MonsterVisualsController = require(script.Parent.MonsterVisualsController)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SoundConfig = require(ReplicatedStorage.Shared.Config.SoundConfig)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)
local StarBurst = require(script.Parent.Parent.Effects.StarBurst)
local Theme = require(script.Parent.Parent.UI.Theme)
local Window = require(script.Parent.Parent.UI.Window)

local SHOT_DISTANCE = 300 -- au-delà, pas de trait (économie mobile)
local SHOT_DURATION = 0.15
local DEFEAT_SOUND_DELAY = 1.2 -- secondes après la destruction de la base
local MODES_WINDOW = "battle"
local ARRIVAL_CHECK_INTERVAL = 0.25 -- secondes entre deux contrôles « suis-je arrivé à ma base ? »
local ARRIVAL_HEIGHT = 20 -- studs au-dessus du sol du fort
local ARRIVAL_EXIT_MARGIN = 8 -- studs à dépasser pour être « reparti » (pas de réouverture au bord)

local MILESTONE_DELAY = 1.8 -- secondes
local RESULTS_DELAY = 1.5 -- secondes entre la destruction de la base et l'écran de résultat
local AFTER_CAPTURE_DELAY = 2.5 -- secondes laissées à la carte des gains avant un écran de fin

local BattleController = {}

local player = Players.LocalPlayer
local state: Remotes.BattleState = {
	lane = 0,
	mode = "",
	phase = "",
	wave = 0,
	waveTotal = 0,
	enemiesLeft = 0,
	pauseLeft = 0,
	autoRetry = false,
	retrying = false,
	lockedZone = "",
	baseHp = 0,
	maxHp = 0,
	bosses = {},
	run = nil,
	slots = {},
	unlockedSlots = 0,
	owned = {},
	levels = {},
	mutations = {},
	collections = {},
	bestWave = 0,
	campaignBosses = 0,
	infiniteBest = { time = 0, kills = 0, bosses = 0, level = 0, starMilestones = 0 },
}
local slotPrompts: { [ProximityPrompt]: boolean } = {}
local requestEvent: RemoteEvent
local ownLane = 0 -- numéro de sa base (0 = aucune), envoyé par BaseService
local atBase = false
local battleMusic: string? = nil -- musique de combat en cours (nil = celle de la zone)

local callbacks: BattleHud.Callbacks = {
	start = function()
		requestEvent:FireServer("Start")
	end,
	nextWave = function()
		requestEvent:FireServer("Next")
	end,
	restart = function()
		requestEvent:FireServer("Restart")
	end,
	leave = function()
		requestEvent:FireServer("Leave")
	end,
	setAutoRetry = function(enabled)
		requestEvent:FireServer("AutoRetry", enabled)
	end,
	place = function(slot, monsterId)
		requestEvent:FireServer("Place", slot, monsterId)
	end,
	bestTeam = function()
		requestEvent:FireServer("BestTeam")
	end,
	remove = function(slot)
		requestEvent:FireServer("Remove", slot)
	end,
}

-- Invite visible seulement sur sa propre voie et ses socles débloqués (confort : le serveur refuse le reste)
local function updatePrompt(prompt: ProximityPrompt)
	local slot = prompt:GetAttribute("Slot")
	local unlocked = state.unlockedSlots
	prompt.Enabled = state.lane ~= 0
		and prompt:GetAttribute("Lane") == state.lane
		and typeof(slot) == "number"
		and slot <= unlocked
end

local function trackPrompt(instance: Instance)
	if instance:IsA("ProximityPrompt") and instance:GetAttribute(Constants.BATTLE_ACTION) == "Slot" then
		slotPrompts[instance] = true
		updatePrompt(instance)
		instance.Destroying:Connect(function()
			slotPrompts[instance] = nil
		end)
	end
end

-- Sons de sa propre partie, déduits du changement d'état (rien en rejoignant ou en quittant une voie)
local function playStateSounds(previous: Remotes.BattleState)
	if state.lane == 0 or previous.lane ~= state.lane or previous.mode ~= state.mode then
		return
	end
	if previous.phase ~= state.phase and (state.phase == "Wave" or state.phase == "Running") then
		SoundPlayer.play("WaveStart")
	elseif previous.phase == state.phase and state.baseHp < previous.baseHp and state.baseHp > 0 then
		SoundPlayer.play("BaseDamage")
	end
	for slot, monsterId in state.slots do
		if monsterId ~= "" and previous.slots[slot] ~= monsterId then
			SoundPlayer.play("MonsterPlace")
			break
		end
	end
end

local function onState(newState: unknown)
	if typeof(newState) ~= "table" then
		return
	end
	local previous = state
	state = newState :: any
	BattleHud.update(state)
	GuidePanel.setInLane(state.lane ~= 0)
	GuidePanel.setInWave(state.lane ~= 0 and (state.phase == "Wave" or state.phase == "Running"))
	playStateSounds(previous)
	-- `previous.lane` : jamais à la première réception de l'état (joueur qui revient, mode ouvert depuis longtemps)
	if
		previous.lane ~= 0
		and InfiniteConfig.isUnlocked(state.bestWave)
		and not InfiniteConfig.isUnlocked(previous.bestWave)
	then
		Window.toast(":infinity: Endless Mode unlocked! Find it in the Battle menu.", Theme.COLORS.PURPLE, 6)
		SoundPlayer.play("Unlock")
	end
	if previous.lane == 0 and state.lane ~= 0 then
		if Window.isOpen(MODES_WINDOW) then
			Window.close() -- mode rejoint : on voit sa voie
		end
	elseif
		previous.lane ~= state.lane
		or previous.bestWave ~= state.bestWave
		or previous.infiniteBest.time ~= state.infiniteBest.time
		or previous.infiniteBest.level ~= state.infiniteBest.level
	then
		-- Pas à chaque état (plusieurs par seconde en partie) : les boutons seraient recréés sous le doigt
		MenuController.refresh(MODES_WINDOW)
	end
	for prompt in slotPrompts do
		updatePrompt(prompt)
	end
end

-- Trait lumineux d'un monstre trop loin pour être animé
local function drawTracer(from: Vector3, to: Vector3, rarity: unknown)
	local length = (to - from).Magnitude
	local beam = Instance.new("Part")
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanTouch = false
	beam.CanQuery = false
	beam.CastShadow = false
	beam.Material = Enum.Material.Neon
	beam.Color = RarityConfig.get(if typeof(rarity) == "string" then rarity else "Common").color
	beam.Size = Vector3.new(0.3, 0.3, length)
	beam.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -length / 2)
	beam.Parent = Workspace
	Debris:AddItem(beam, SHOT_DURATION)
end

-- Coup d'un monstre posé : `enemy` = ennemi visé (suivi jusqu'à l'impact), `delay` = secondes avant les dégâts
-- `combo`, `beat` : attaque longue et temps en cours (AttackCombo), nil pour les autres monstres
local function drawShot(
	from: unknown,
	to: unknown,
	rarity: unknown,
	model: unknown,
	enemy: unknown,
	delay: unknown,
	combo: unknown,
	beat: unknown
)
	if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" or typeof(delay) ~= "number" then
		return
	end
	local camera = Workspace.CurrentCamera
	if camera == nil or (camera.CFrame.Position - to).Magnitude > SHOT_DISTANCE then
		return
	end
	local target = if typeof(enemy) == "Instance" and enemy:IsA("Model") then enemy.PrimaryPart else nil
	if
		typeof(model) == "Instance"
		and model:IsA("Model")
		and MonsterVisualsController.attack(
			model,
			to,
			target,
			delay,
			if typeof(combo) == "number" then combo else nil,
			if typeof(beat) == "number" then beat else nil
		)
	then
		return
	end
	task.delay(delay, function()
		drawTracer(from, if target and target.Parent then target.Position else to, rarity)
	end)
end

-- Jingle de défaite, une fois le fracas de la base passé
local function playDefeat()
	task.delay(DEFEAT_SOUND_DELAY, function()
		SoundPlayer.play("Defeat")
	end)
end

-- Capture (retour de la caméra compris) ou ouverture d'œuf en cours : aucun écran de fin ne doit la couvrir
local function isBusy(): boolean
	return player:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) == true
		or CaptureSceneController.isActive()
		or ChestOpening.isPlaying()
end

-- Rend la main tout de suite si le joueur est libre, sinon peu après la fin de ce qu'il fait
local function waitForCapture()
	while isBusy() do
		repeat
			task.wait(0.2)
		until not isBusy()
		task.wait(AFTER_CAPTURE_DELAY)
	end
end

-- Résultat d'une partie infinie, après la capture en cours s'il y en a une
local function showRunSummary(summary: BattleHud.RunSummary)
	waitForCapture()
	-- Une autre partie a commencé entre-temps : les boutons de cet écran agiraient sur elle
	if state.lane ~= 0 and (state.mode ~= "Infinite" or state.phase == "Running") then
		return
	end
	BattleHud.showRunSummary(summary, callbacks, function()
		-- Fermée par une capture (grappin déjà lancé), pas par le joueur : elle revient ensuite
		if player:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) == true then
			task.spawn(showRunSummary, summary)
		end
	end)
end

local function onEvent(kind: unknown, a: unknown, b: unknown, c: unknown)
	if kind == "BaseDestroyed" or kind == "BaseRebuilt" then
		if typeof(b) == "Instance" and b:IsA("BasePart") then
			if kind == "BaseDestroyed" then
				BattleFx.baseDestroyed(b)
				SoundPlayer.play("BaseDestroyed", b.Position)
			else
				BattleFx.baseRebuilt(b)
			end
		end
	elseif kind == "BossIncoming" and typeof(a) == "string" then
		local seconds = if typeof(b) == "number" then b else 0
		SoundPlayer.play("BossAnnounce")
		BattleHud.announce(`:warning: BOSS INCOMING :warning:\n{a} in {seconds}s`, Theme.COLORS.RED, 3)
		if typeof(c) == "string" and c ~= "" then
			Window.toast(`:crown: {a}: {c}`, Theme.COLORS.PURPLE, 5)
		end
	elseif kind == "BossSpawned" and typeof(a) == "string" then
		BattleHud.announce(`:crown: {a} is here!`, Theme.COLORS.PURPLE, 2)
		if typeof(b) == "string" and b ~= "" then
			SoundPlayer.play("BossAnnounce") -- mode Infini : déjà joué à « BossIncoming »
			Window.toast(`:crown: {a}: {b}`, Theme.COLORS.PURPLE, 5) -- campagne : le boss arrive avec la vague, sans annonce
		end
	elseif kind == "InfiniteStage" and typeof(a) == "string" and typeof(b) == "number" then
		local chaos = a == InfiniteConfig.CHAOS_NAME
		BattleHud.announce(
			`:infinity: {string.upper(a)}\nLevel {b}`,
			if chaos then Theme.COLORS.RED else Theme.COLORS.PURPLE,
			2.5
		)
		if chaos then
			Window.toast(":skull: Chaos: every enemy family at once, and they never stop growing!", Theme.COLORS.RED, 5)
		end
	elseif kind == "WaveCleared" and typeof(a) == "number" then
		if a >= CampaignConfig.LAST_WAVE then
			return -- fin de la Campagne : écran complet (« CampaignComplete »)
		end
		SoundPlayer.play("WaveCleared")
		local coins = if typeof(b) == "number" then b else 0
		BattleHud.announce(`:check: WAVE {a} CLEARED!\n+{Theme.number(coins)} :coin:`, Theme.COLORS.GREEN, 3)
		if typeof(c) == "number" and c > 0 then
			Window.toast(
				`:trophy: Milestone {c * 10} reached for the first time: special bonus!`,
				Theme.COLORS.ACCENT,
				5
			)
		end
	elseif kind == "CampaignComplete" and typeof(a) == "table" then
		CampaignEndingScreen.show(a :: any, {
			waitForCapture = waitForCapture,
			endless = function()
				callbacks.leave() -- libère la voie de la Campagne, sinon le mode Infini est refusé
				requestEvent:FireServer("Join", "Infinite")
			end,
		})
	elseif kind == "StarMilestone" and typeof(a) == "number" and typeof(b) == "number" then
		-- Après l'annonce du boss vaincu, qui arrive au même moment
		task.delay(MILESTONE_DELAY, function()
			SoundPlayer.play("OpeningChimeDivine")
			BattleHud.announce(`:star: LEVEL {a} MILESTONE!\n+{b} Stars`, Theme.COLORS.ACCENT, 3)
			StarBurst.play(CoinsHud.getStarPoint())
		end)
	elseif kind == "BossDefeated" and typeof(a) == "string" then
		SoundPlayer.play("WaveCleared")
		local coins = if typeof(b) == "number" then b else 0
		BattleHud.announce(`:crown: {a} DEFEATED!\n+{Theme.number(coins)} :coin:`, Theme.COLORS.GREEN, 3)
	elseif kind == "Defeat" and typeof(a) == "number" then
		playDefeat()
		local best = if typeof(b) == "number" then b else 0
		BattleHud.announce(`:blast: BASE DESTROYED\nWave {a}`, Theme.COLORS.RED, 4)
		Window.toast(
			`The campaign restarts at wave {BattleRewards.checkpointWave(a)}. Best: wave {best}. You keep your monsters and earnings.`,
			Theme.COLORS.ORANGE,
			6
		)
	elseif kind == "RunOver" and typeof(a) == "table" then
		local summary = a :: any
		playDefeat()
		BattleHud.announce(":blast: BASE DESTROYED", Theme.COLORS.RED, 3)
		task.delay(RESULTS_DELAY, function()
			showRunSummary({
				time = tonumber(summary.time) or 0,
				kills = tonumber(summary.kills) or 0,
				bosses = tonumber(summary.bosses) or 0,
				coins = tonumber(summary.coins) or 0,
				level = tonumber(summary.level) or 0,
				startLevel = tonumber(summary.startLevel) or 0,
				bestLevel = tonumber(summary.bestLevel) or 0,
				bestTime = tonumber(summary.bestTime) or 0,
				bestKills = tonumber(summary.bestKills) or 0,
				bestBosses = tonumber(summary.bestBosses) or 0,
				starMilestones = tonumber(summary.starMilestones) or 0,
			})
		end)
	end
end

-- Sol du fort de sa base (nil si pas de base, ou base trop loin pour être chargée par le streaming)
local function ownDeck(): BasePart?
	if ownLane == 0 then
		return nil
	end
	for _, part in CollectionService:GetTagged(Constants.TAGS.LANE_BASE) do
		if part:IsA("BasePart") and part:IsDescendantOf(Workspace) then
			local model = part:FindFirstAncestor(`Base{ownLane}`)
			if model and model:GetAttribute("Lane") == ownLane then
				return part
			end
		end
	end
	return nil
end

local function isOnDeck(deck: BasePart, margin: number): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return false
	end
	local offset = deck.CFrame:PointToObjectSpace(root.Position)
	return math.abs(offset.X) <= deck.Size.X / 2 + margin
		and math.abs(offset.Z) <= deck.Size.Z / 2 + margin
		and math.abs(offset.Y) <= deck.Size.Y / 2 + ARRIVAL_HEIGHT
end

-- Ouvre le choix du mode à l'arrivée, sauf partie en cours ou autre fenêtre déjà ouverte
local function checkArrival()
	local deck = ownDeck()
	local inside = deck ~= nil and isOnDeck(deck, if atBase then ARRIVAL_EXIT_MARGIN else 0)
	if inside == atBase then
		return
	end
	atBase = inside
	if inside then
		if state.lane == 0 and not Window.isAnyOpen() then
			MenuController.open(MODES_WINDOW)
		end
	elseif state.lane == 0 and Window.isOpen(MODES_WINDOW) then
		Window.close() -- reparti sans choisir
	end
end

-- Musique de combat près de sa base seulement : la partie continue quand on part explorer
local function updateMusic()
	local theme = BattleLogic.musicFor(state.phase, #state.bosses > 0, state.wave, state.enemiesLeft, battleMusic)
	if theme then
		local deck = ownDeck()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if
			deck == nil
			or root == nil
			or not root:IsA("BasePart")
			or (root.Position - deck.Position).Magnitude > SoundConfig.MUSIC.battleDistance
		then
			theme = nil
		end
	end
	battleMusic = theme
	SoundPlayer.setBattleTheme(theme)
end

-- Monstres du joueur (espèces, niveaux, mutations, collections), pour afficher leur puissance ailleurs
function BattleController.getState(): Remotes.BattleState
	return state
end

function BattleController.init() end

function BattleController.start()
	requestEvent = Remotes.getEvent("RequestBattleAction")
	BattleHud.mount(player:WaitForChild("PlayerGui") :: PlayerGui, callbacks)
	Remotes.getEvent("BattleUpdated").OnClientEvent:Connect(onState)
	Remotes.getUnreliableEvent("BattleShot").OnClientEvent:Connect(drawShot)
	Remotes.getEvent("BattleEvent").OnClientEvent:Connect(onEvent)

	MenuController.addEntry({
		id = MODES_WINDOW,
		label = ":swords: Battle",
		title = "Battlefield",
		options = function()
			return BattleModesPanel.OPTIONS
		end,
		order = 0,
		render = function(container)
			BattleModesPanel.render(container, state, ownLane ~= 0, {
				join = function(mode)
					SoundPlayer.play("UiClick")
					requestEvent:FireServer("Join", mode)
				end,
				leave = function()
					SoundPlayer.play("UiClick")
					callbacks.leave()
				end,
			})
		end,
	})

	Remotes.getEvent("BaseUpdated").OnClientEvent:Connect(function(base: unknown)
		if typeof(base) ~= "table" then
			return
		end
		local lane = (base :: any).lane
		if typeof(lane) == "number" and lane ~= ownLane then
			ownLane = lane
			MenuController.refresh(MODES_WINDOW)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(ARRIVAL_CHECK_INTERVAL)
			checkArrival()
			updateMusic()
		end
	end)

	-- Prompts posés par le serveur (et rechargés par le streaming quand on revient près du champ de bataille)
	Workspace.DescendantAdded:Connect(trackPrompt)
	for _, instance in Workspace:GetDescendants() do
		trackPrompt(instance)
	end

	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, who: Player)
		if who ~= player or prompt:GetAttribute(Constants.BATTLE_ACTION) ~= "Slot" then
			return
		end
		local slot = prompt:GetAttribute("Slot")
		if prompt:GetAttribute("Lane") == state.lane and typeof(slot) == "number" then
			BattleHud.openSlotPicker(state, slot, callbacks)
		end
	end)
end

return BattleController
