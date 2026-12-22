--!strict
-- BattleController : côté client du champ de bataille (défense de voie, modes Campagne et Infini).
-- - Affiche l'état de sa voie envoyé par le serveur (BattleUpdated) dans BattleHud.
-- - Bouton « Combat » du menu : fenêtre de choix du mode (Campagne / Infini), UI/BattleModesPanel.
-- - La même fenêtre s'ouvre toute seule quand le joueur arrive sur le fort de sa base (une fois par arrivée).
-- - Annonces (BattleEvent) : boss en approche, vague validée, défaite, fin de partie infinie ; destruction et
--   reconstruction des bases (vues par tous les joueurs, BattleFx).
-- - Prompts des emplacements : visibles seulement sur sa propre voie (réglage local) ; ouvrir un emplacement
--   affiche le choix du monstre. Le client n'envoie que des intentions (RequestBattleAction).
-- - Coups des monstres posés : trait lumineux local (BattleShot), proche de la caméra seulement.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BattleFx = require(script.Parent.Parent.Effects.BattleFx)
local BattleHud = require(script.Parent.Parent.UI.BattleHud)
local BattleModesPanel = require(script.Parent.Parent.UI.BattleModesPanel)
local BattleRewards = require(ReplicatedStorage.Shared.Modules.BattleRewards)
local Constants = require(ReplicatedStorage.Shared.Constants)
local MenuController = require(script.Parent.MenuController)
local MonsterAttackFx = require(script.Parent.Parent.Effects.MonsterAttackFx)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SoundPlayer = require(script.Parent.Parent.Effects.SoundPlayer)
local Theme = require(script.Parent.Parent.UI.Theme)
local Window = require(script.Parent.Parent.UI.Window)

local SHOT_DISTANCE = 300 -- au-delà, pas de trait (économie mobile)
local SHOT_DURATION = 0.15
local MODES_WINDOW = "battle"
local ARRIVAL_CHECK_INTERVAL = 0.25 -- secondes entre deux contrôles « suis-je arrivé à ma base ? »
local ARRIVAL_HEIGHT = 20 -- studs au-dessus du sol du fort
local ARRIVAL_EXIT_MARGIN = 8 -- studs à dépasser pour être « reparti » (pas de réouverture au bord)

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
	baseHp = 0,
	maxHp = 0,
	boss = nil,
	run = nil,
	slots = {},
	unlockedSlots = 0,
	owned = {},
	levels = {},
	mutations = {},
	bestWave = 0,
	campaignBosses = 0,
	infiniteBest = { time = 0, kills = 0, bosses = 0 },
}
local slotPrompts: { [ProximityPrompt]: boolean } = {}
local requestEvent: RemoteEvent
local ownLane = 0 -- numéro de sa base (0 = aucune), envoyé par BaseService
local atBase = false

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
	place = function(slot, monsterId)
		requestEvent:FireServer("Place", slot, monsterId)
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

local function onState(newState: unknown)
	if typeof(newState) ~= "table" then
		return
	end
	local previous = state
	state = newState :: any
	BattleHud.update(state)
	if previous.lane == 0 and state.lane ~= 0 then
		if Window.isOpen(MODES_WINDOW) then
			Window.close() -- mode rejoint : on voit sa voie
		end
	elseif
		previous.lane ~= state.lane
		or previous.bestWave ~= state.bestWave
		or previous.infiniteBest.time ~= state.infiniteBest.time
	then
		-- Pas à chaque état (plusieurs par seconde en partie) : les boutons seraient recréés sous le doigt
		MenuController.refresh(MODES_WINDOW)
	end
	for prompt in slotPrompts do
		updatePrompt(prompt)
	end
end

local function drawShot(from: unknown, to: unknown, rarity: unknown, monsterId: unknown)
	if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" then
		return
	end
	local camera = Workspace.CurrentCamera
	if camera == nil or (camera.CFrame.Position - to).Magnitude > SHOT_DISTANCE then
		return
	end
	-- Monstre avec son propre effet d'attaque (ex. souffle de sève du Primordial-Wyrm)
	if
		typeof(monsterId) == "string"
		and #monsterId <= 32
		and MonsterAttackFx.has(monsterId)
		and MonsterAttackFx.battleShot(monsterId, from, to)
	then
		return
	end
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

local function onEvent(kind: unknown, a: unknown, b: unknown, c: unknown, d: unknown, e: unknown)
	if kind == "BaseDestroyed" or kind == "BaseRebuilt" then
		if typeof(b) == "Instance" and b:IsA("BasePart") then
			if kind == "BaseDestroyed" then
				BattleFx.baseDestroyed(b)
			else
				BattleFx.baseRebuilt(b)
			end
		end
	elseif kind == "BossIncoming" and typeof(a) == "string" then
		local seconds = if typeof(b) == "number" then b else 0
		BattleHud.announce(`⚠ BOSS EN APPROCHE ⚠\n{a} dans {seconds} s`, Theme.COLORS.RED, 3)
		if typeof(c) == "string" and c ~= "" then
			Window.toast(`👑 {a} : {c}`, Theme.COLORS.PURPLE, 5)
		end
	elseif kind == "BossSpawned" and typeof(a) == "string" then
		BattleHud.announce(`👑 {a} arrive !`, Theme.COLORS.PURPLE, 2)
	elseif kind == "WaveCleared" and typeof(a) == "number" then
		local coins = if typeof(b) == "number" then b else 0
		local fragments = if typeof(c) == "number" then c else 0
		local text = `✅ VAGUE {a} VALIDÉE !\n+{Theme.number(coins)} 💰`
			.. (if fragments > 0 then `  +{fragments} 💎` else "")
		BattleHud.announce(text, Theme.COLORS.GREEN, 3)
		if d == true then
			Window.toast("🎁 Butin rare !", Theme.COLORS.ACCENT, 4)
		end
		if typeof(e) == "number" and e > 0 then
			Window.toast(
				`🏆 Palier {e * 10} atteint pour la première fois : prime spéciale !`,
				Theme.COLORS.ACCENT,
				5
			)
		end
	elseif kind == "BossDefeated" and typeof(a) == "string" then
		local coins = if typeof(b) == "number" then b else 0
		local fragments = if typeof(c) == "number" then c else 0
		BattleHud.announce(
			`👑 {a} VAINCU !\n+{Theme.number(coins)} 💰` .. (if fragments > 0 then `  +{fragments} 💎` else ""),
			Theme.COLORS.GREEN,
			3
		)
		if d == true then
			Window.toast("🎁 Butin rare !", Theme.COLORS.ACCENT, 4)
		end
	elseif kind == "Defeat" and typeof(a) == "number" then
		local best = if typeof(b) == "number" then b else 0
		BattleHud.announce(`💥 BASE DÉTRUITE\nVague {a}`, Theme.COLORS.RED, 4)
		Window.toast(
			`La campagne repart à la vague {BattleRewards.checkpointWave(a)}. Record : vague {best}. Tes monstres et tes gains sont conservés.`,
			Theme.COLORS.ORANGE,
			6
		)
	elseif kind == "RunOver" and typeof(a) == "table" then
		local summary = a :: any
		BattleHud.announce("💥 BASE DÉTRUITE", Theme.COLORS.RED, 3)
		task.delay(1.5, function()
			BattleHud.showRunSummary({
				time = tonumber(summary.time) or 0,
				kills = tonumber(summary.kills) or 0,
				bosses = tonumber(summary.bosses) or 0,
				coins = tonumber(summary.coins) or 0,
				fragments = tonumber(summary.fragments) or 0,
				bestTime = tonumber(summary.bestTime) or 0,
				bestKills = tonumber(summary.bestKills) or 0,
				bestBosses = tonumber(summary.bestBosses) or 0,
			}, callbacks)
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

function BattleController.init() end

function BattleController.start()
	requestEvent = Remotes.getEvent("RequestBattleAction")
	BattleHud.mount(player:WaitForChild("PlayerGui") :: PlayerGui, callbacks)
	Remotes.getEvent("BattleUpdated").OnClientEvent:Connect(onState)
	Remotes.getUnreliableEvent("BattleShot").OnClientEvent:Connect(drawShot)
	Remotes.getEvent("BattleEvent").OnClientEvent:Connect(onEvent)

	MenuController.addEntry({
		id = MODES_WINDOW,
		label = "⚔ Combat",
		title = "Champ de bataille",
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
