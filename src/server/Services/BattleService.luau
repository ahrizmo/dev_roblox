--!strict
-- BattleService : champ de bataille (défense de voie), deux modes indépendants. Nouvelle map seulement.
-- - Rejoindre : invite d'une entrée du hub (tag BattleModeEntrance, attribut Mode = "Campaign" | "Infinite") ->
--   voie de SA base individuelle (prise par le joueur, vérifiée par BaseService), téléportation devant.
--   Socles utilisables = niveau de la base (BaseService.slotsFor) ; monstres posés sauvegardés et rétablis.
-- - Poser / retirer un monstre : RequestBattleAction("Place", slot, monsterId) / ("Remove", slot). Seules les espèces
--   capturées (bestiaire) sont posables, chacune une fois par voie ; force selon la rareté (BattleConfig).
--   Les monstres posés sont invulnérables : les ennemis ne les ciblent jamais, ils ne font qu'avancer vers la base.
-- - « Commencer » (Start), « Suivante » / « Rejouer » (Next / Restart), « Quitter » (Leave).
-- - Déroulement propre à chaque mode : Battle/CampaignMode, Battle/InfiniteMode ; ennemis et boss :
--   Battle/EnemyRuntime. Ici : voies, pose, coups des monstres, PV et destruction de la base, état envoyé au joueur.
-- Tout est simulé ici : le client n'envoie que des intentions (validées : types, voie possédée, espèce capturée, débit).
-- Règles pures : Modules/BattleLogic, BattleDifficulty, BattleRewards (testées par la CI).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BaseService = require(script.Parent.BaseService)
local BattleConfig = require(ReplicatedStorage.Shared.Config.BattleConfig)
local BattleLogic = require(ReplicatedStorage.Shared.Modules.BattleLogic)
local BattleNet = require(script.Parent.Parent.Battle.BattleNet)
local BattleTypes = require(script.Parent.Parent.Battle.BattleTypes)
local BossConfig = require(ReplicatedStorage.Shared.Config.BossConfig)
local CampaignMode = require(script.Parent.Parent.Battle.CampaignMode)
local Constants = require(ReplicatedStorage.Shared.Constants)
local DataService = require(script.Parent.DataService)
local EnemyRuntime = require(script.Parent.Parent.Battle.EnemyRuntime)
local InfiniteMode = require(script.Parent.Parent.Battle.InfiniteMode)
local MapMode = require(script.Parent.Parent.World.MapMode)
local MonsterBuilder = require(script.Parent.Parent.World.MonsterBuilder)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SecurityService = require(script.Parent.SecurityService)

type Lane = BattleTypes.Lane
type Slot = BattleTypes.Slot
type Enemy = BattleTypes.Enemy

local MAX_ID_LENGTH = 32
local SHOT_HEIGHT = 2.5 -- hauteur du départ du trait au-dessus de l'emplacement
local ACTIVE_PHASES = { Wave = true, Boss = true, Running = true } -- ennemis en mouvement
local MOVE_THRESHOLD = 1 -- studs : déplacement qui compte comme activité (anti-farm passif)

local MODES: { [string]: BattleTypes.Mode } = {
	Campaign = CampaignMode,
	Infinite = InfiniteMode,
}

local BattleService = {}

-- Vague de campagne validée (joueur, numéro de la vague) : missions quotidiennes
BattleService.WaveCleared = BattleNet.WaveCleared

local lanes: { [number]: Lane } = {}
local laneOf: { [Player]: Lane } = {}
local battleUpdated: RemoteEvent
local battleShot: UnreliableRemoteEvent
local limiter = RateLimiter.new(8, 12)

-- Numéro de voie d'une pièce : attribut Lane sur elle ou un ancêtre, sinon nom « LaneN » d'un ancêtre.
local function laneIndexOf(instance: Instance): number?
	local current: Instance? = instance
	while current and current ~= Workspace do
		local value = current:GetAttribute("Lane")
		if typeof(value) == "number" then
			return value
		end
		local digits = string.match(current.Name, "^Lane(%d+)$")
		if digits then
			return tonumber(digits)
		end
		current = current.Parent
	end
	return nil
end

local function getRoot(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Espèces capturées et posables, de la plus rare à la plus commune
local function ownedList(player: Player): { string }
	local data = DataService.get(player)
	local list = {}
	if data == nil then
		return list
	end
	for monsterId in data.bestiary do
		if MonsterConfig.get(monsterId) then
			table.insert(list, monsterId)
		end
	end
	table.sort(list, function(a, b)
		local defA, defB =
			MonsterConfig.get(a) :: MonsterConfig.MonsterDef, MonsterConfig.get(b) :: MonsterConfig.MonsterDef
		local orderA, orderB = RarityConfig.get(defA.rarity).order, RarityConfig.get(defB.rarity).order
		if orderA ~= orderB then
			return orderA > orderB
		end
		return defA.displayName < defB.displayName
	end)
	return list
end

local function sendState(player: Player, lane: Lane?)
	local data = DataService.get(player)
	local state: Remotes.BattleState = {
		lane = 0,
		mode = "",
		phase = "",
		wave = 0,
		waveTotal = 0,
		enemiesLeft = 0,
		pauseLeft = 0,
		baseHp = BattleConfig.BASE_HP,
		maxHp = BattleConfig.BASE_HP,
		boss = nil,
		run = nil,
		slots = {},
		unlockedSlots = BaseService.slotsFor(player),
		owned = ownedList(player),
		levels = if data then table.clone(data.monsterLevels) else {},
		bestWave = if data then data.bestWave else 0,
		campaignBosses = if data then data.campaign.bossesDefeated else 0,
		infiniteBest = {
			time = if data then data.infinite.bestTime else 0,
			kills = if data then data.infinite.bestKills else 0,
			bosses = if data then data.infinite.bestBosses else 0,
		},
	}
	if lane then
		state.lane = lane.index
		state.mode = lane.mode
		state.phase = lane.phase
		state.baseHp = math.max(0, math.ceil(lane.baseHp))
		for _, slot in lane.slots do
			table.insert(state.slots, slot.monsterId)
		end
		local boss = lane.boss
		if boss and boss.alive then
			local family = BossConfig.get(boss.spec.family)
			state.boss = {
				name = if family then family.displayName else "Boss",
				hp = math.max(0, math.ceil(boss.hp)),
				maxHp = boss.maxHp,
				ability = if family then family.ability.text else "",
				shielded = EnemyRuntime.isShielded(boss),
			}
		end
		local mode = MODES[lane.mode]
		if mode then
			mode.fill(lane, player, state :: any)
		end
		lane.dirty = false
		lane.lastSent = os.clock()
	end
	battleUpdated:FireClient(player, state)
end

local function clearSlot(slot: Slot)
	if slot.model then
		slot.model:Destroy()
	end
	slot.model = nil
	slot.monsterId = ""
	slot.cooldown = 0
end

local function resetLane(lane: Lane)
	EnemyRuntime.clear(lane)
	for _, slot in lane.slots do
		clearSlot(slot)
	end
	lane.owner = nil
	lane.mode = ""
	lane.phase = ""
	lane.phaseTimer = 0
	lane.baseHp = BattleConfig.BASE_HP
	lane.wave = 0
	lane.waveTotal = 0
	lane.run = nil
	lane.farSince = nil
	lane.lastPosition = nil
	lane.entrance = nil
end

-- Point d'arrivée devant la base, tourné vers l'arrivée des ennemis
local function laneStandFrame(lane: Lane): CFrame
	local base = lane.base
	local position = base.Position + Vector3.new(0, base.Size.Y / 2 + 4, 0) + lane.direction * 6
	return CFrame.lookAt(position, position - lane.direction)
end

local function teleport(player: Player, cframe: CFrame)
	local character = player.Character
	if character == nil or getRoot(player) == nil then
		return
	end
	SecurityService.allowTeleport(player)
	character:PivotTo(cframe)
end

local function release(player: Player, reason: string?, sendBack: boolean?)
	local lane = laneOf[player]
	if lane == nil then
		return
	end
	laneOf[player] = nil
	local mode = MODES[lane.mode]
	if mode then
		mode.finish(lane, player)
	end
	local entrance = lane.entrance
	resetLane(lane)
	if player.Parent == Players then
		if sendBack and entrance and entrance.Parent then
			teleport(player, entrance.CFrame + Vector3.new(0, entrance.Size.Y / 2 + 4, 0))
		end
		if reason then
			BattleNet.notice(player, reason)
		end
		sendState(player, nil)
	end
end

local function place(player: Player, lane: Lane, slotIndex: number, monsterId: string)
	local current: { [number]: string } = {}
	for index, slot in lane.slots do
		current[index] = slot.monsterId
	end
	local owned: { [string]: boolean } = {}
	for _, id in ownedList(player) do
		owned[id] = true
	end
	if slotIndex > #lane.slots or BattleLogic.canPlace(current, owned, slotIndex, monsterId) ~= "ok" then
		return
	end
	if slotIndex > BaseService.slotsFor(player) then
		BattleNet.notice(player, "🔒 Socle verrouillé : améliore ta base auprès du mécanicien.")
		return
	end
	local def = MonsterConfig.get(monsterId)
	local slot = lane.slots[slotIndex]
	if def == nil or slot.monsterId == monsterId then
		return
	end
	clearSlot(slot)
	local top = slot.part.Position + Vector3.new(0, slot.part.Size.Y / 2 + def.rootHeight, 0)
	-- Regard tourné vers l'arrivée des ennemis (avant d'un modèle = -Z)
	local model = MonsterBuilder.build(def, CFrame.lookAt(top, top - lane.direction))
	CollectionService:RemoveTag(model, Constants.TAGS.GRABBABLE) -- un défenseur ne s'accroche pas au grappin
	model.Name = `Defender_{lane.index}_{slotIndex}`
	model.Parent = Workspace:FindFirstChild("BattleRuntime") or Workspace
	slot.model = model
	slot.monsterId = monsterId
	slot.rarity = def.rarity
	slot.level = BaseService.monsterLevel(player, monsterId)
	slot.cooldown = 0
	BaseService.savePlacement(player, slotIndex, monsterId)
	sendState(player, lane)
end

-- Rejoint le mode `mode` sur la voie de la base du joueur. entrance : entrée du hub utilisée (nil = outil de test).
local function join(player: Player, mode: string, entrance: BasePart?)
	if not BattleLogic.isMode(mode) or DataService.get(player) == nil then
		return
	end
	local current = laneOf[player]
	if current then
		if current.mode ~= mode then
			BattleNet.notice(player, "Quitte d'abord ta voie actuelle (bouton « Quitter »).")
		end
		return
	end
	if entrance then
		local root = getRoot(player)
		if root == nil or (root.Position - entrance.Position).Magnitude > BattleConfig.ENTRANCE_DISTANCE + 15 then
			return -- trop loin de l'entrée (invite déclenchée à distance)
		end
	end
	-- Voie = base attribuée par le serveur au joueur (BaseService), jamais un numéro venu du client
	local laneIndex = BaseService.laneOf(player)
	local lane = if laneIndex then lanes[laneIndex] else nil
	if lane == nil or lane.owner ~= nil then
		BattleNet.notice(
			player,
			"⚔ Choisis d'abord ta base : va sous l'arche d'une base libre et prends-la (« Prendre cette base »)."
		)
		return
	end
	lane.owner = player
	lane.mode = mode
	lane.phase = "Setup"
	lane.baseHp = BattleConfig.BASE_HP
	lane.entrance = entrance
	lane.lastActivity = os.clock()
	laneOf[player] = lane
	teleport(player, laneStandFrame(lane))
	-- Monstres posés lors de la dernière partie (socles débloqués et espèces possédées seulement)
	local owned: { [string]: boolean } = {}
	for _, id in ownedList(player) do
		owned[id] = true
	end
	for slotIndex, monsterId in BaseService.savedPlacements(player, owned) do
		place(player, lane, slotIndex, monsterId)
	end
	BattleNet.notice(
		player,
		`⚔ {BattleConfig.MODE_NAMES[mode]} — base {lane.index} : pose tes monstres sur les emplacements, puis commence.`
	)
	sendState(player, lane)
end

local function hasDefender(lane: Lane): boolean
	for _, slot in lane.slots do
		if slot.monsterId ~= "" then
			return true
		end
	end
	return false
end

local function begin(player: Player, lane: Lane)
	local mode = MODES[lane.mode]
	if mode == nil or lane.phase ~= "Setup" then
		return
	end
	if not hasDefender(lane) then
		BattleNet.notice(player, "Pose au moins un monstre avant de commencer.")
		return
	end
	mode.begin(lane, player)
	sendState(player, lane)
end

local function onAction(player: Player, action: unknown, a: unknown, b: unknown)
	if not limiter:allow(player) or typeof(action) ~= "string" then
		return
	end
	local lane = laneOf[player]
	if lane == nil then
		return
	end
	lane.lastActivity = os.clock()
	if action == "Place" then
		if typeof(a) ~= "number" or typeof(b) ~= "string" or #b > MAX_ID_LENGTH then
			return
		end
		place(player, lane, a, b)
	elseif action == "Remove" then
		if typeof(a) ~= "number" or a % 1 ~= 0 or a < 1 or a > #lane.slots then
			return
		end
		clearSlot(lane.slots[a])
		BaseService.savePlacement(player, a, "")
		sendState(player, lane)
	elseif action == "Start" then
		begin(player, lane)
	elseif action == "Next" or action == "Restart" then
		local mode = MODES[lane.mode]
		if mode then
			if lane.phase == "Over" and not hasDefender(lane) then
				BattleNet.notice(player, "Pose au moins un monstre avant de rejouer.")
				return
			end
			mode.next(lane, player)
			sendState(player, lane)
		end
	elseif action == "Leave" then
		release(player, "Tu as quitté le champ de bataille.", true)
	end
end

-- Base détruite : ennemis supprimés, animation chez tous les clients, défaite du mode, reconstruction ensuite
local function destroyBase(lane: Lane, player: Player)
	EnemyRuntime.clear(lane)
	lane.baseHp = 0
	lane.phase = "Destroyed"
	lane.phaseTimer = BattleConfig.REBUILD_TIME
	lane.dirty = true
	BattleNet.eventAll("BaseDestroyed", lane.index, lane.base)
	local mode = MODES[lane.mode]
	if mode then
		mode.onDefeat(lane, player)
	end
end

local function fireDefenders(lane: Lane, dt: number): { Enemy }
	local killed = {}
	if #lane.enemies == 0 then
		for _, slot in lane.slots do
			slot.cooldown = math.max(0, slot.cooldown - dt)
		end
		return killed
	end
	local candidates = EnemyRuntime.candidates(lane)
	for _, slot in lane.slots do
		if slot.monsterId ~= "" then
			slot.cooldown -= dt
			if slot.cooldown <= 0 then
				local stats = BattleLogic.defenderStats(slot.rarity, slot.level)
				local from = slot.part.Position
				local target = BattleLogic.pickTarget(from.X, from.Z, stats.range, candidates)
				if target then
					local enemy = lane.enemies[target]
					slot.cooldown = stats.cooldown
					local to = enemy.root.Position
					battleShot:FireAllClients(from + Vector3.new(0, SHOT_HEIGHT, 0), to, slot.rarity, slot.monsterId)
					if EnemyRuntime.hit(enemy, stats.damage) then
						candidates[target].alive = false
						table.insert(killed, enemy)
					end
					if enemy == lane.boss then
						lane.dirty = true -- barre de vie du boss
					end
				end
			end
		end
	end
	return killed
end

local function stepLane(lane: Lane, player: Player, dt: number)
	local mode = MODES[lane.mode]
	if mode == nil then
		return
	end
	if lane.phase == "Destroyed" then
		lane.phaseTimer -= dt
		if lane.phaseTimer <= 0 then
			BattleNet.eventAll("BaseRebuilt", lane.index, lane.base)
			mode.onRebuilt(lane, player)
		end
		return
	end
	if lane.phase == "Pause" then
		mode.step(lane, player, dt)
		return
	end
	if not ACTIVE_PHASES[lane.phase] then
		return
	end
	mode.step(lane, player, dt)

	-- Ennemis qui atteignent la ligne de défense : un boss détruit la base, les autres retirent des PV
	for _, enemy in EnemyRuntime.move(lane, dt) do
		lane.dirty = true
		if enemy.spec.boss then
			destroyBase(lane, player)
			return
		end
		lane.baseHp = math.max(0, lane.baseHp - enemy.spec.damage)
		if lane.baseHp <= 0 then
			destroyBase(lane, player)
			return
		end
	end

	local boss = lane.boss
	if boss and boss.alive then
		lane.dirty = true -- barre de vie du boss (régénération, capacité) ; envoi limité par STATE_THROTTLE
	end
	local killed = fireDefenders(lane, dt)
	EnemyRuntime.sweep(lane)
	for _, enemy in killed do
		mode.onKill(lane, player, enemy)
	end
end

local function onHeartbeat(dt: number)
	local now = os.clock()
	for _, lane in lanes do
		local owner = lane.owner
		if owner then
			stepLane(lane, owner, dt)
			if lane.dirty and now - lane.lastSent >= BattleConfig.STATE_THROTTLE then
				sendState(owner, lane)
			end
		end
	end
	EnemyRuntime.flush()
end

-- Une fois par seconde : voie libérée si le joueur est parti trop loin (retour au hub, mort, chute) pendant
-- LEAVE_GRACE secondes ; suivi de l'activité (déplacement) pour l'anti-farm passif du mode infini.
local function checkPlayers()
	local now = os.clock()
	for player, lane in laneOf do
		local root = getRoot(player)
		if root then
			local last = lane.lastPosition
			if last == nil or (root.Position - last).Magnitude > MOVE_THRESHOLD then
				lane.lastActivity = now
			end
			lane.lastPosition = root.Position
		end
		local far = root == nil or (root.Position - lane.base.Position).Magnitude > BattleConfig.LEAVE_DISTANCE
		if not far then
			lane.farSince = nil
		elseif lane.farSince == nil then
			lane.farSince = now
		elseif now - (lane.farSince :: number) >= BattleConfig.LEAVE_GRACE then
			release(player, "Tu t'es éloigné : ta voie du champ de bataille est libérée.")
		end
	end
end

local function addPrompt(parent: BasePart, action: string, actionText: string, objectText: string): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = BattleConfig.PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute(Constants.BATTLE_ACTION, action)
	prompt.Parent = parent
	return prompt
end

local function firstTagged(tag: string, index: number): BasePart?
	for _, part in CollectionService:GetTagged(tag) do
		if part:IsA("BasePart") and laneIndexOf(part) == index then
			return part
		end
	end
	return nil
end

local function buildLanes()
	for _, basePart in CollectionService:GetTagged(Constants.TAGS.LANE_BASE) do
		local index = laneIndexOf(basePart)
		if index == nil or not basePart:IsA("BasePart") or lanes[index] then
			continue
		end
		local line = firstTagged(Constants.TAGS.LANE_DEFENSE_LINE, index)
		local spawnPart = firstTagged(Constants.TAGS.LANE_ENEMY_SPAWN, index)
		if line == nil or spawnPart == nil then
			warn(`[BattleService] voie {index} incomplète (ligne de défense ou apparition manquante)`)
			continue
		end
		local groundY = spawnPart.Position.Y + spawnPart.Size.Y / 2
		local origin = Vector3.new(spawnPart.Position.X, groundY, spawnPart.Position.Z)
		local finish = Vector3.new(line.Position.X, groundY, line.Position.Z)
		local slotParts: { [number]: BasePart } = {}
		for _, slotPart in CollectionService:GetTagged(Constants.TAGS.LANE_SLOT) do
			local slotIndex = slotPart:GetAttribute("Slot")
			if slotPart:IsA("BasePart") and laneIndexOf(slotPart) == index and typeof(slotIndex) == "number" then
				slotParts[slotIndex] = slotPart
			end
		end
		local slots: { Slot } = {}
		for slotIndex = 1, BattleConfig.SLOTS_PER_LANE do
			local slotPart = slotParts[slotIndex]
			if slotPart == nil then
				break -- emplacements numérotés de 1 à N sans trou
			end
			table.insert(
				slots,
				{ part = slotPart, monsterId = "", model = nil, rarity = "Common", level = 1, cooldown = 0 }
			)
			local prompt = addPrompt(slotPart, "Slot", "Poser un monstre", `Emplacement {slotIndex}`)
			prompt:SetAttribute("Lane", index)
			prompt:SetAttribute("Slot", slotIndex)
		end
		lanes[index] = {
			index = index,
			base = basePart,
			origin = origin,
			direction = (finish - origin).Unit,
			length = (finish - origin).Magnitude,
			slots = slots,
			owner = nil,
			mode = "",
			phase = "",
			phaseTimer = 0,
			baseHp = BattleConfig.BASE_HP,
			enemies = {},
			spawnTimer = 0,
			wave = 0,
			queue = {},
			waveTotal = 0,
			boss = nil,
			run = nil,
			dirty = false,
			lastSent = 0,
			farSince = nil,
			lastActivity = 0,
			lastPosition = nil,
			entrance = nil,
		}
	end
end

-- Zone d'accès d'une entrée du hub : la BasePart taguée, ou la PrimaryPart du Model tagué
local function entrancePart(instance: Instance): BasePart?
	if instance:IsA("BasePart") then
		return instance
	elseif instance:IsA("Model") then
		return instance.PrimaryPart
	end
	return nil
end

local function setupEntrance(instance: Instance)
	local mode = instance:GetAttribute("Mode")
	local part = entrancePart(instance)
	if part == nil or not BattleLogic.isMode(mode) then
		warn(`[BattleService] entrée {instance:GetFullName()} ignorée (attribut Mode ou partie manquants)`)
		return
	end
	if part:FindFirstChild("BattleJoinPrompt") then
		return
	end
	local name = BattleConfig.MODE_NAMES[mode :: string]
	local prompt = addPrompt(part, "Join", `Rejoindre : {name}`, "Champ de bataille")
	prompt.Name = "BattleJoinPrompt"
	prompt.MaxActivationDistance = BattleConfig.ENTRANCE_DISTANCE
	prompt.HoldDuration = 0.3
	prompt:SetAttribute("Mode", mode)
end

-- Renvoie l'état du joueur (après un changement de son bestiaire, par exemple)
function BattleService.refresh(player: Player)
	sendState(player, laneOf[player])
end

-- Studio (menu Test) : rejoint un mode sans passer par une entrée du hub
function BattleService.debugJoin(player: Player, mode: string)
	if RunService:IsStudio() then
		join(player, mode, nil)
	end
end

function BattleService.init()
	battleUpdated = Remotes.getEvent("BattleUpdated")
	battleShot = Remotes.getUnreliableEvent("BattleShot")
	BattleNet.init()
end

function BattleService.start()
	-- Remote connecté même sans champ de bataille : les demandes sont simplement ignorées (aucune voie)
	Remotes.getEvent("RequestBattleAction").OnServerEvent:Connect(onAction)
	if not MapMode.isNewMap() then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "BattleRuntime"
	folder.Parent = Workspace
	EnemyRuntime.setFolder(folder)
	buildLanes()

	for _, instance in CollectionService:GetTagged(Constants.TAGS.BATTLE_ENTRANCE) do
		setupEntrance(instance)
	end
	CollectionService:GetInstanceAddedSignal(Constants.TAGS.BATTLE_ENTRANCE):Connect(setupEntrance)

	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if prompt:GetAttribute(Constants.BATTLE_ACTION) ~= "Join" then
			return -- "Slot" : le client ouvre seulement le choix du monstre
		end
		local mode = prompt:GetAttribute("Mode")
		local parent = prompt.Parent
		if typeof(mode) == "string" and parent and parent:IsA("BasePart") and limiter:allow(player) then
			join(player, mode, parent)
		end
	end)
	RunService.Heartbeat:Connect(onHeartbeat)
	task.spawn(function()
		while true do
			task.wait(1)
			checkPlayers()
		end
	end)
	DataService.onLoaded(function(player)
		sendState(player, nil) -- espèces posables et records, pour l'interface
	end)
	Players.PlayerRemoving:Connect(function(player)
		release(player)
		limiter:remove(player)
	end)
	-- Espèce améliorée au mécanicien : les exemplaires déjà posés sur sa voie frappent tout de suite plus fort
	BaseService.MonsterUpgraded:Connect(function(player, monsterId, level)
		local lane = laneOf[player]
		if lane == nil then
			return
		end
		for _, slot in lane.slots do
			if slot.monsterId == monsterId then
				slot.level = level
			end
		end
		sendState(player, lane)
	end)
	-- Base libérée (« Libérer ma base ») : la partie sur sa voie s'arrête, retour à l'entrée du mode
	BaseService.Released:Connect(function(player)
		if player.Parent == Players then
			release(player, "⚔ Base libérée : partie arrêtée.", true)
		end
	end)

	local count = 0
	for _ in lanes do
		count += 1
	end
	local entrances = #CollectionService:GetTagged(Constants.TAGS.BATTLE_ENTRANCE)
	print(`[BattleService] {count} voie(s) prête(s), {entrances} entrée(s) de mode dans le hub`)
end

return BattleService
