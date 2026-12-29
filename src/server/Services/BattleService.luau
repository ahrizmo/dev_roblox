--!strict
-- BattleService : champ de bataille (défense de voie), deux modes indépendants. Nouvelle map seulement.
-- - Rejoindre : bouton « Combat » de l'interface, RequestBattleAction("Join", "Campaign" | "Infinite") ->
--   voie de SA base individuelle (prise par le joueur, vérifiée par BaseService), téléportation devant.
--   « Quitter » ramène le joueur là où il était en rejoignant.
--   Socles utilisables = niveau de la base (BaseService.slotsFor) ; monstres posés sauvegardés et rétablis.
-- - Poser / retirer un monstre : RequestBattleAction("Place", slot, monsterId) / ("Remove", slot) / ("BestTeam"). Seules les espèces
--   capturées (bestiaire) sont posables, chacune une fois par voie ; force selon la rareté (BattleConfig).
--   Les monstres posés sont invulnérables : les ennemis ne les ciblent jamais, ils ne font qu'avancer vers la base.
-- - « Commencer » (Start), « Suivante » / « Rejouer » (Next / Restart), « Quitter » (Leave).
-- - Déroulement propre à chaque mode : Battle/CampaignMode, Battle/InfiniteMode ; ennemis et boss :
--   Battle/EnemyRuntime. Ici : voies, pose, coups des monstres, PV et destruction de la base, état envoyé au joueur.
-- Tout est simulé ici : le client n'envoie que des intentions (validées : types, voie possédée, espèce capturée, débit).
-- Règles pures : Modules/BattleLogic, BattleDifficulty, BattleRewards (testées par la CI).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AttackCombo = require(ReplicatedStorage.Shared.Modules.AttackCombo)
local AttackConfig = require(ReplicatedStorage.Shared.Config.AttackConfig)
local AttackShots = require(ReplicatedStorage.Shared.Modules.AttackShots)
local BaseConfig = require(ReplicatedStorage.Shared.Config.BaseConfig)
local BaseService = require(script.Parent.BaseService)
local BattleConfig = require(ReplicatedStorage.Shared.Config.BattleConfig)
local BattleLogic = require(ReplicatedStorage.Shared.Modules.BattleLogic)
local BattleNet = require(script.Parent.Parent.Battle.BattleNet)
local BattleTypes = require(script.Parent.Parent.Battle.BattleTypes)
local BestiaryService = require(script.Parent.BestiaryService)
local BossConfig = require(ReplicatedStorage.Shared.Config.BossConfig)
local CampaignMode = require(script.Parent.Parent.Battle.CampaignMode)
local CaptureService = require(script.Parent.CaptureService)
local Constants = require(ReplicatedStorage.Shared.Constants)
local DataService = require(script.Parent.DataService)
local DefenderRoster = require(ReplicatedStorage.Shared.Modules.DefenderRoster)
local EnemyAbilities = require(ReplicatedStorage.Shared.Modules.EnemyAbilities)
local EnemyRuntime = require(script.Parent.Parent.Battle.EnemyRuntime)
local ExclusiveMonsterConfig = require(ReplicatedStorage.Shared.Config.ExclusiveMonsterConfig)
local InfiniteConfig = require(ReplicatedStorage.Shared.Config.InfiniteConfig)
local InfiniteMode = require(script.Parent.Parent.Battle.InfiniteMode)
local MapMode = require(script.Parent.Parent.World.MapMode)
local MonsterBuilder = require(script.Parent.Parent.World.MonsterBuilder)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local MutationService = require(script.Parent.MutationService)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SecurityService = require(script.Parent.SecurityService)
local ZonePower = require(ReplicatedStorage.Shared.Modules.ZonePower)

type Lane = BattleTypes.Lane
type Slot = BattleTypes.Slot
type Enemy = BattleTypes.Enemy

local MAX_ID_LENGTH = 32
local SHOT_HEIGHT = 2.5 -- hauteur du départ du trait au-dessus de l'emplacement
local ACTIVE_PHASES = { Wave = true, Running = true } -- ennemis en mouvement
local RETURN_COOLDOWN = 5 -- secondes entre deux « Retour à la base »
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
local lastReturn: { [Player]: number } = {}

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

-- Espèces capturées (et monstres exclusifs possédés) posables, de la plus rare à la plus commune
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
	for id in ExclusiveMonsterConfig.POWER do
		if data.paidMonsters[id] then
			table.insert(list, id)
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

local function rosterOf(player: Player): DefenderRoster.Roster
	local data = DataService.get(player)
	return {
		owned = ownedList(player),
		levels = if data then data.monsterLevels else {},
		mutations = MutationService.activeAll(player),
		collections = if data then data.claimedCollections else {},
	}
end

-- Monstre exclusif posé (payant, calendrier) : ses stats suivent le meilleur autre monstre. Appelé avant chaque envoi de l'état, donc à chaque
-- pose, niveau, mutation, collection ou capture.
local function refreshPaid(player: Player, lane: Lane)
	for _, slot in lane.slots do
		local def = if ExclusiveMonsterConfig.POWER[slot.monsterId] then MonsterConfig.get(slot.monsterId) else nil
		if def then
			local stats = DefenderRoster.stats(def, rosterOf(player))
			slot.stats = stats
			if slot.model then
				slot.model:SetAttribute(Constants.DEFENDER_STATS.DAMAGE, stats.damage)
				slot.model:SetAttribute(Constants.DEFENDER_STATS.RANGE, stats.range)
				slot.model:SetAttribute(Constants.DEFENDER_STATS.COOLDOWN, stats.cooldown)
			end
		end
	end
end

local function sendState(player: Player, lane: Lane?)
	if lane then
		refreshPaid(player, lane)
	end
	local data = DataService.get(player)
	local state: Remotes.BattleState = {
		lane = 0,
		mode = "",
		phase = "",
		wave = 0,
		waveTotal = 0,
		enemiesLeft = 0,
		pauseLeft = 0,
		autoRetry = if data then data.settings.autoRetry else false,
		retrying = false,
		lockedZone = "",
		baseHp = BattleConfig.BASE_HP,
		maxHp = BattleConfig.BASE_HP,
		bosses = {},
		run = nil,
		slots = {},
		unlockedSlots = BaseService.slotsFor(player),
		owned = ownedList(player),
		levels = if data then table.clone(data.monsterLevels) else {},
		collections = if data then table.clone(data.claimedCollections) else {},
		mutations = MutationService.activeAll(player),
		bestWave = if data then data.bestWave else 0,
		campaignBosses = if data then data.campaign.bossesDefeated else 0,
		infiniteBest = {
			time = if data then data.infinite.bestTime else 0,
			kills = if data then data.infinite.bestKills else 0,
			bosses = if data then data.infinite.bestBosses else 0,
			level = if data then data.infinite.bestLevel else 0,
			starMilestones = if data then data.infinite.starMilestones else 0,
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
		for _, boss in lane.enemies do
			if not (boss.spec.boss and boss.alive) then
				continue
			end
			local family = BossConfig.get(boss.spec.family)
			table.insert(state.bosses, {
				name = if family then family.displayName else "Boss",
				hp = math.max(0, math.ceil(boss.hp)),
				maxHp = boss.maxHp,
				ability = if family then family.ability.text else "",
				shielded = EnemyRuntime.isShielded(boss),
			})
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
	slot.mutation = ""
	slot.stats = nil
	slot.combo = AttackCombo.new()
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
	lane.retrying = false
	lane.run = nil
	lane.lastPosition = nil
	lane.returnTo = nil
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
	SecurityService.allowTeleport(player, cframe.Position)
	local root = getRoot(player)
	if root then
		root.AssemblyLinearVelocity = Vector3.zero -- une chute en cours ne continue pas à l'arrivée
	end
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
	local returnTo = lane.returnTo
	-- Parti explorer pendant la partie : il reste où il est
	local root = getRoot(player)
	local near = root ~= nil and (root.Position - lane.base.Position).Magnitude <= BattleConfig.RETURN_DISTANCE
	resetLane(lane)
	if player.Parent == Players then
		if sendBack and returnTo and near then
			teleport(player, returnTo)
		end
		if reason then
			BattleNet.notice(player, reason)
		end
		sendState(player, nil)
	end
end

-- Socles espacés de 18 studs : un très grand monstre (Primordial-Wyrm) y est réduit pour ne pas couvrir ses voisins.
local DEFENDER_MAX_HEIGHT = 15

-- (Re)construit le modèle du monstre posé sur un socle, avec la mutation active de l'espèce
local function buildDefender(lane: Lane, slotIndex: number, def: MonsterConfig.MonsterDef, mutation: string)
	local slot = lane.slots[slotIndex]
	if slot.model then
		slot.model:Destroy()
	end
	local height = def.rootHeight * MonsterBuilder.scaleFor(def, mutation, DEFENDER_MAX_HEIGHT)
	local top = slot.part.Position + Vector3.new(0, slot.part.Size.Y / 2 + height, 0)
	-- Regard tourné vers l'arrivée des ennemis (avant d'un modèle = -Z)
	local model = MonsterBuilder.build(def, CFrame.lookAt(top, top - lane.direction), mutation, DEFENDER_MAX_HEIGHT)
	CollectionService:RemoveTag(model, Constants.TAGS.GRABBABLE) -- un défenseur ne s'accroche pas au grappin
	CollectionService:AddTag(model, Constants.TAGS.BATTLE_DEFENDER)
	model:SetAttribute(Constants.DEFENDER_LEVEL, slot.level)
	model:SetAttribute(Constants.DEFENDER_RANK, slot.rank)
	model.Name = `Defender_{lane.index}_{slotIndex}`
	model.Parent = Workspace:FindFirstChild("BattleRuntime") or Workspace
	slot.model = model
	slot.mutation = mutation
end

-- Rang de zone d'une espèce pour ce joueur (sa zone, puis les collections complètes)
local function rankOf(player: Player, def: MonsterConfig.MonsterDef): number
	local data = DataService.get(player)
	return ZonePower.rank(def.zone, if data then data.claimedCollections else nil)
end

-- Pose une espèce (déjà vérifiée) sur un socle, à la place de celle qui s'y trouve, et mémorise la pose
local function fillSlot(player: Player, lane: Lane, slotIndex: number, def: MonsterConfig.MonsterDef)
	local slot = lane.slots[slotIndex]
	clearSlot(slot)
	slot.level = BaseService.monsterLevel(player, def.id)
	slot.rank = rankOf(player, def)
	buildDefender(lane, slotIndex, def, MutationService.active(player, def.id))
	slot.monsterId = def.id
	slot.rarity = def.rarity
	slot.cooldown = 0
	BaseService.savePlacement(player, slotIndex, def.id)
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
		BattleNet.notice(
			player,
			if BaseService.slotsFor(player) < BaseConfig.FREE_LEVEL
				then `:lock: Slot locked: clear Campaign wave {BaseConfig.FREE_WAVE} to open slot {BaseConfig.FREE_LEVEL} for free.`
				else ":lock: Slot locked: upgrade your base at the mechanic.",
			"Denied"
		)
		return
	end
	local def = MonsterConfig.get(monsterId)
	local slot = lane.slots[slotIndex]
	if def == nil or slot.monsterId == monsterId then
		return
	end
	fillSlot(player, lane, slotIndex, def)
	sendState(player, lane)
end

-- « Meilleure équipe » : le client ne choisit rien, tout est recalculé ici (espèces, niveaux, mutations, socles).
local function placeBestTeam(player: Player, lane: Lane)
	local owned = ownedList(player)
	local unlocked = math.min(BaseService.slotsFor(player), #lane.slots)
	if #owned == 0 or unlocked == 0 then
		BattleNet.notice(player, "Capture a monster first, then place it.", "Denied")
		return
	end
	local powers: { [string]: number } = {}
	local roster = rosterOf(player)
	for _, id in owned do
		local def = MonsterConfig.get(id)
		if def then
			powers[id] = BattleLogic.power(DefenderRoster.stats(def, roster))
		end
	end
	local current: { string } = {}
	for index, slot in lane.slots do
		current[index] = slot.monsterId
	end
	local changed = 0
	for index, id in BattleLogic.bestTeam(current, owned, powers, unlocked) do
		local def = MonsterConfig.get(id)
		if def and lane.slots[index].monsterId ~= id then
			fillSlot(player, lane, index, def)
			changed += 1
		end
	end
	if changed == 0 then
		BattleNet.notice(player, ":star: Your best team is already in place.")
		return
	end
	BattleNet.notice(player, ":star: Best team placed!")
	sendState(player, lane)
end

-- Rejoint le mode `mode` sur la voie de la base du joueur.
local function join(player: Player, mode: string)
	local data = DataService.get(player)
	if not BattleLogic.isMode(mode) or data == nil then
		return
	end
	if mode == "Infinite" and not InfiniteConfig.isUnlocked(data.bestWave) then
		BattleNet.notice(player, `:lock: Endless Mode opens at Campaign wave {InfiniteConfig.REQUIRED_WAVE}.`, "Denied")
		return
	end
	local current = laneOf[player]
	if current then
		if current.mode ~= mode then
			BattleNet.notice(player, 'Leave your current lane first ("Leave" button).', "Denied")
		end
		return
	end
	local root = getRoot(player)
	if root == nil then
		return
	end
	if player:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) == true then
		BattleNet.notice(player, "Finish your capture first.", "Denied")
		return
	end
	-- Voie = base attribuée par le serveur au joueur (BaseService), jamais un numéro venu du client
	local laneIndex = BaseService.laneOf(player)
	local lane = if laneIndex then lanes[laneIndex] else nil
	if lane == nil or lane.owner ~= nil then
		BattleNet.notice(
			player,
			':swords: Choose your base first: go under the arch of a free base and claim it ("Claim this base").',
			"Denied"
		)
		return
	end
	lane.owner = player
	lane.mode = mode
	lane.phase = "Setup"
	lane.baseHp = BattleConfig.BASE_HP
	lane.returnTo = root.CFrame
	lane.lastActivity = os.clock()
	laneOf[player] = lane
	teleport(player, laneStandFrame(lane))
	Remotes.getEvent("ProgressEvent"):FireClient(player, "Traveled")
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
		`:swords: {BattleConfig.MODE_NAMES[mode]} — base {lane.index}: place your monsters on the slots, then start.`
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
		BattleNet.notice(player, "Place at least one monster before starting.", "Denied")
		return
	end
	mode.begin(lane, player)
	sendState(player, lane)
end

-- Bouton « Retour à la base » : devant SA base, celle que le serveur lui a attribuée (aucun argument lu)
local function onReturnToBase(player: Player)
	if not limiter:allow(player) then
		return
	end
	local laneIndex = BaseService.laneOf(player)
	local lane = if laneIndex then lanes[laneIndex] else nil
	if lane == nil then
		BattleNet.notice(
			player,
			":home: You don't have a base yet: claim a free one under its entrance arch.",
			"Denied"
		)
		return
	end
	if player:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) == true then
		BattleNet.notice(player, "Finish your capture first.", "Denied")
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 then
		return
	end
	local now = os.clock()
	if now - (lastReturn[player] or -math.huge) < RETURN_COOLDOWN then
		return
	end
	lastReturn[player] = now
	teleport(player, laneStandFrame(lane))
	Remotes.getEvent("ProgressEvent"):FireClient(player, "Traveled")
end

local function onAction(player: Player, action: unknown, a: unknown, b: unknown)
	if not limiter:allow(player) or typeof(action) ~= "string" then
		return
	end
	if action == "Join" then
		if typeof(a) == "string" and #a <= MAX_ID_LENGTH then
			join(player, a)
		end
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
	elseif action == "BestTeam" then
		placeBestTeam(player, lane)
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
				BattleNet.notice(player, "Place at least one monster before playing again.", "Denied")
				return
			end
			mode.next(lane, player)
			sendState(player, lane)
		end
	elseif action == "AutoRetry" then
		local data = DataService.get(player)
		if data and typeof(a) == "boolean" and lane.mode == "Campaign" then
			data.settings.autoRetry = a
			DataService.markDirty(player)
			if not a and lane.retrying then
				CampaignMode.cancelRetry(lane)
			end
			sendState(player, lane)
		end
	elseif action == "Leave" then
		release(player, "You left the battlefield.", true)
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

-- Coups arrivés au contact : dégâts sur la cible et, pour une attaque de zone, sur les ennemis proches
local function landShots(lane: Lane, dt: number, killed: { Enemy })
	AttackShots.step(lane.shots, lane.enemies :: any, dt, function(unit, shot, damage)
		local enemy = (unit :: any) :: Enemy
		if EnemyRuntime.hit(lane, enemy, damage, shot.mutation) then
			table.insert(killed, enemy)
		end
		if enemy.spec.boss then
			lane.dirty = true -- barre de vie du boss
		end
	end)
end

-- Départ des coups : les dégâts tombent plus tard, à l'impact (landShots)
local function fireDefenders(lane: Lane, dt: number)
	if #lane.enemies == 0 then
		for _, slot in lane.slots do
			slot.cooldown = math.max(0, slot.cooldown - dt)
		end
		return
	end
	local candidates = EnemyRuntime.candidates(lane)
	for _, slot in lane.slots do
		if slot.monsterId ~= "" then
			slot.cooldown -= dt
			if slot.cooldown <= 0 then
				local stats = slot.stats or BattleLogic.defenderStats(slot.rarity, slot.level, slot.mutation, slot.rank)
				local from = slot.part.Position
				local target = BattleLogic.pickTarget(from.X, from.Z, stats.range, candidates)
				if target then
					local enemy = lane.enemies[target]
					slot.cooldown = stats.cooldown
					local to = enemy.root.Position
					local distance = ((to - from) * Vector3.new(1, 0, 1)).Magnitude
					-- Attaque longue : ce coup est un de ses temps ; seul l'instant des dégâts en dépend
					AttackCombo.advance(slot.monsterId, slot.combo, os.clock(), stats.cooldown, math.random())
					local combo = AttackCombo.current(slot.monsterId, slot.combo)
					local delay = if combo
						then AttackCombo.impactDelay(combo, slot.combo.beat, stats.cooldown)
						else AttackShots.impactDelay(slot.monsterId, stats.cooldown, distance)
					local area = AttackConfig.areaOf(slot.monsterId)
					local units = lane.enemies :: any
					AttackShots.launch(lane.shots, enemy :: any, units, stats.damage, slot.mutation, area, delay)
					if AttackShots.isDoomed(lane.shots, enemy :: any) then
						candidates[target].alive = false -- les autres monstres visent l'ennemi suivant
					end
					local start = from + Vector3.new(0, SHOT_HEIGHT, 0)
					battleShot:FireAllClients(
						start,
						to,
						slot.rarity,
						slot.model,
						enemy.model,
						delay,
						if combo then slot.combo.index else nil,
						if combo then slot.combo.beat else nil
					)
				end
			end
		end
	end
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
		if EnemyRuntime.leaked(lane, enemy) then
			BattleNet.notice(player, ":skull: Base poisoned! It loses HP for a few seconds.")
		end
		lane.baseHp = math.max(0, lane.baseHp - enemy.spec.damage)
		if lane.baseHp <= 0 then
			destroyBase(lane, player)
			return
		end
	end

	local poisoned = EnemyRuntime.stepPoison(lane, dt)
	if poisoned > 0 then
		lane.dirty = true
		lane.baseHp = math.max(0, lane.baseHp - poisoned)
		if lane.baseHp <= 0 then
			destroyBase(lane, player)
			return
		end
	end

	local boss = lane.boss
	if boss and boss.alive then
		lane.dirty = true -- barre de vie du boss (régénération, capacité) ; envoi limité par STATE_THROTTLE
	end
	local killed = EnemyRuntime.stepStatus(lane, dt)
	landShots(lane, dt, killed)
	fireDefenders(lane, dt)
	EnemyRuntime.detonate(lane, killed)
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

-- Une fois par seconde : suivi de l'activité (déplacement) pour l'anti-farm passif du mode infini. S'éloigner ne libère
-- pas la voie : la partie continue jusqu'à « Quitter », la libération de la base ou le départ du serveur.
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
			table.insert(slots, {
				part = slotPart,
				monsterId = "",
				model = nil,
				rarity = "Common",
				level = 1,
				rank = 1,
				mutation = "",
				cooldown = 0,
				stats = nil,
				combo = AttackCombo.new(),
			})
			local prompt = addPrompt(slotPart, "Slot", "Place a monster", `Slot {slotIndex}`)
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
			poison = EnemyAbilities.newPoison(),
			enemies = {},
			shots = {},
			spawnTimer = 0,
			wave = 0,
			queue = {},
			waveTotal = 0,
			boss = nil,
			savedWave = 1,
			retrying = false,
			run = nil,
			dirty = false,
			lastSent = 0,
			lastActivity = 0,
			lastPosition = nil,
			returnTo = nil,
		}
	end
end

-- Renvoie l'état du joueur (après un changement de son bestiaire, par exemple)
function BattleService.refresh(player: Player)
	sendState(player, laneOf[player])
end

-- Vrai si ce joueur a rejoint la Campagne ou le mode Infini.
function BattleService.isPlaying(player: Player): boolean
	return laneOf[player] ~= nil
end

function BattleService.init()
	battleUpdated = Remotes.getEvent("BattleUpdated")
	battleShot = Remotes.getUnreliableEvent("BattleShot")
	BattleNet.init()
end

function BattleService.start()
	-- Remote connecté même sans champ de bataille : les demandes sont simplement ignorées (aucune voie)
	Remotes.getEvent("RequestBattleAction").OnServerEvent:Connect(onAction)
	Remotes.getEvent("RequestReturnToBase").OnServerEvent:Connect(onReturnToBase)
	if not MapMode.isNewMap() then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "BattleRuntime"
	folder.Parent = Workspace
	EnemyRuntime.setFolder(folder)
	buildLanes()

	RunService.Heartbeat:Connect(onHeartbeat)
	task.spawn(function()
		while true do
			task.wait(1)
			checkPlayers()
		end
	end)
	BattleNet.WorldUnlocked:Connect(BattleService.refresh) -- vague à jouer et cadenas du bandeau
	DataService.onLoaded(function(player)
		sendState(player, nil) -- espèces posables et records, pour l'interface
	end)
	-- Départ ou arrêt du serveur : la partie en cours est terminée (records, pièces en attente) AVANT la dernière sauvegarde
	DataService.beforeRelease(function(player)
		release(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		release(player)
		limiter:remove(player)
		lastReturn[player] = nil
	end)
	-- Nouvelle espèce : posable, et peut-être le nouveau meilleur monstre (après RewardService, qui l'enregistre)
	CaptureService.Captured:Connect(function(player)
		task.defer(function()
			if player.Parent == Players then
				sendState(player, laneOf[player])
			end
		end)
	end)
	-- Niveau d'une espèce monté (EXP des captures) : les exemplaires déjà posés sur sa voie frappent tout de suite plus fort
	BaseService.MonsterUpgraded:Connect(function(player, monsterId, level)
		local lane = laneOf[player]
		if lane == nil then
			return
		end
		for _, slot in lane.slots do
			if slot.monsterId == monsterId then
				slot.level = level
				if slot.model then
					slot.model:SetAttribute(Constants.DEFENDER_LEVEL, level)
				end
			end
		end
		sendState(player, lane)
	end)
	-- Collection complète : les monstres déjà posés passent tout de suite à leur nouveau rang
	BestiaryService.CollectionCompleted:Connect(function(player, _zoneId)
		local lane = laneOf[player]
		if lane then
			for _, slot in lane.slots do
				local def = MonsterConfig.get(slot.monsterId)
				if def then
					slot.rank = rankOf(player, def)
					if slot.model then
						slot.model:SetAttribute(Constants.DEFENDER_RANK, slot.rank)
					end
				end
			end
		end
		sendState(player, lane)
	end)
	-- Mutation active changée : le monstre déjà posé change d'apparence et de force tout de suite
	MutationService.ActiveChanged:Connect(function(player, monsterId)
		local lane = laneOf[player]
		local def = MonsterConfig.get(monsterId)
		if lane and def then
			for slotIndex, slot in lane.slots do
				if slot.monsterId == monsterId then
					buildDefender(lane, slotIndex, def, MutationService.active(player, monsterId))
				end
			end
		end
		sendState(player, lane)
	end)
	-- Base libérée (« Libérer ma base ») : la partie sur sa voie s'arrête, retour là où il était
	BaseService.Released:Connect(function(player)
		if player.Parent == Players then
			release(player, ":swords: Base released: game stopped.", true)
		end
	end)

	local count = 0
	for _ in lanes do
		count += 1
	end
	print(`[BattleService] {count} voie(s) prête(s)`)
end

return BattleService
