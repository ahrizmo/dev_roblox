--!strict
-- BattleService : champ de bataille (défense de voie), version fonctionnelle. Nouvelle map seulement.
-- - Prendre une voie : prompt « Défendre cette voie » sur la base (LaneBase) ; une voie par joueur, un joueur par voie.
-- - Poser / retirer un monstre : RequestBattleAction("Place", slot, monsterId) / ("Remove", slot). Seules les espèces
--   capturées (bestiaire) sont posables, chacune une fois par voie ; la force dépend de la rareté (BattleConfig).
-- - Vagues : RequestBattleAction("Start") ; les ennemis (Parts unies) apparaissent sur LaneEnemySpawn et descendent
--   tout droit jusqu'à LaneDefenseLine. Un ennemi qui passe la ligne retire des PV à la base ; base à 0 = fin de partie.
-- - Vague réussie : pièces (CurrencyService) et meilleure vague sauvegardée (bestWave).
-- Tout est simulé ici : le client n'envoie que des intentions (validées : types, voie possédée, espèce capturée, débit).
-- Règles pures (vagues, force, ciblage, pose) : Modules/BattleLogic, testées par la CI.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BattleConfig = require(ReplicatedStorage.Shared.Config.BattleConfig)
local BattleLogic = require(ReplicatedStorage.Shared.Modules.BattleLogic)
local Constants = require(ReplicatedStorage.Shared.Constants)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local MapMode = require(script.Parent.Parent.World.MapMode)
local MonsterBuilder = require(script.Parent.Parent.World.MonsterBuilder)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local RarityConfig = require(ReplicatedStorage.Shared.Config.RarityConfig)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

type Slot = {
	part: BasePart,
	monsterId: string, -- "" = libre
	model: Model?,
	rarity: string,
	cooldown: number, -- secondes avant le prochain coup
}

type Enemy = {
	part: BasePart,
	label: TextLabel,
	hp: number,
	speed: number,
	damage: number,
	size: number,
	progress: number, -- studs parcourus depuis l'apparition
	alive: boolean,
}

type Lane = {
	index: number,
	base: BasePart,
	claimPrompt: ProximityPrompt?,
	origin: Vector3, -- point d'apparition au sol
	direction: Vector3, -- vers la ligne de défense (unitaire, horizontal)
	length: number, -- distance apparition -> ligne de défense
	slots: { Slot },
	owner: Player?,
	wave: number,
	running: boolean,
	baseHp: number,
	queue: { BattleLogic.EnemySpec },
	spawnTimer: number,
	enemies: { Enemy },
	dirty: boolean,
	lastSent: number,
	farSince: number?,
}

local MAX_ID_LENGTH = 32
local SHOT_HEIGHT = 2.5 -- hauteur du départ du trait au-dessus de l'emplacement
local ENEMY_COLOR = Color3.fromRGB(200, 60, 60)
local BOSS_COLOR = Color3.fromRGB(110, 40, 150)

local BattleService = {}

local lanes: { [number]: Lane } = {}
local laneOf: { [Player]: Lane } = {}
local runtimeFolder: Folder? = nil
local battleUpdated: RemoteEvent
local battleShot: UnreliableRemoteEvent
local progressEvent: RemoteEvent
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

local function notice(player: Player, text: string)
	progressEvent:FireClient(player, "Notice", text)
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

local function countLeft(lane: Lane): number
	local alive = 0
	for _, enemy in lane.enemies do
		if enemy.alive then
			alive += 1
		end
	end
	return alive + #lane.queue
end

local function sendState(player: Player, lane: Lane?)
	local data = DataService.get(player)
	local state: Remotes.BattleState = {
		lane = 0,
		wave = 0,
		running = false,
		baseHp = BattleConfig.BASE_HP,
		maxHp = BattleConfig.BASE_HP,
		enemiesLeft = 0,
		slots = {},
		owned = ownedList(player),
		bestWave = if data then data.bestWave else 0,
	}
	if lane then
		state.lane = lane.index
		state.wave = lane.wave
		state.running = lane.running
		state.baseHp = lane.baseHp
		state.enemiesLeft = countLeft(lane)
		for _, slot in lane.slots do
			table.insert(state.slots, slot.monsterId)
		end
		lane.dirty = false
		lane.lastSent = os.clock()
	end
	battleUpdated:FireClient(player, state)
end

local function clearEnemies(lane: Lane)
	for _, enemy in lane.enemies do
		enemy.part:Destroy()
	end
	table.clear(lane.enemies)
	table.clear(lane.queue)
end

local function clearSlot(slot: Slot)
	if slot.model then
		slot.model:Destroy()
	end
	slot.model = nil
	slot.monsterId = ""
	slot.cooldown = 0
end

local function release(player: Player, reason: string?)
	local lane = laneOf[player]
	if lane == nil then
		return
	end
	laneOf[player] = nil
	clearEnemies(lane)
	for _, slot in lane.slots do
		clearSlot(slot)
	end
	lane.owner = nil
	lane.running = false
	lane.wave = 0
	lane.baseHp = BattleConfig.BASE_HP
	lane.farSince = nil
	local prompt = lane.claimPrompt
	if prompt then
		prompt.Enabled = true
	end
	if player.Parent == Players then
		if reason then
			notice(player, reason)
		end
		sendState(player, nil)
	end
end

local function claim(player: Player, lane: Lane)
	if laneOf[player] or lane.owner or DataService.get(player) == nil then
		if lane.owner and lane.owner ~= player then
			notice(player, "⚔ Cette voie est déjà défendue par un autre joueur.")
		end
		return
	end
	local root = getRoot(player)
	if root == nil or (root.Position - lane.base.Position).Magnitude > BattleConfig.PROMPT_DISTANCE + 15 then
		return -- trop loin de la base (prompt déclenché à distance)
	end
	lane.owner = player
	lane.wave = 0
	lane.running = false
	lane.baseHp = BattleConfig.BASE_HP
	laneOf[player] = lane
	local prompt = lane.claimPrompt
	if prompt then
		prompt.Enabled = false
	end
	notice(player, `⚔ Voie {lane.index} : pose tes monstres sur les emplacements, puis lance la vague.`)
	sendState(player, lane)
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
	model.Parent = runtimeFolder
	slot.model = model
	slot.monsterId = monsterId
	slot.rarity = def.rarity
	slot.cooldown = 0
	sendState(player, lane)
end

local function startWave(player: Player, lane: Lane)
	if lane.running then
		return
	end
	local hasDefender = false
	for _, slot in lane.slots do
		if slot.monsterId ~= "" then
			hasDefender = true
		end
	end
	if not hasDefender then
		notice(player, "Pose au moins un monstre avant de lancer la vague.")
		return
	end
	lane.wave += 1
	lane.running = true
	lane.queue = BattleLogic.buildWave(lane.wave)
	lane.spawnTimer = 0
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
		sendState(player, lane)
	elseif action == "Start" then
		startWave(player, lane)
	elseif action == "Leave" then
		release(player, "Tu as quitté le champ de bataille.")
	end
end

local function spawnEnemy(lane: Lane, spec: BattleLogic.EnemySpec)
	local part = Instance.new("Part")
	part.Name = if spec.boss then "BossEnemy" else "Enemy"
	part.Size = Vector3.one * spec.size
	part.Color = if spec.boss then BOSS_COLOR else ENEMY_COLOR
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CFrame = CFrame.lookAt(lane.origin, lane.origin + lane.direction) + Vector3.new(0, spec.size / 2, 0)

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(80, 24)
	billboard.StudsOffset = Vector3.new(0, spec.size / 2 + 1.5, 0)
	billboard.MaxDistance = 150
	billboard.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.BuilderSansBold
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Text = `❤ {spec.hp}`
	label.Parent = billboard
	billboard.Parent = part
	part.Parent = runtimeFolder

	table.insert(lane.enemies, {
		part = part,
		label = label,
		hp = spec.hp,
		speed = spec.speed,
		damage = spec.damage,
		size = spec.size,
		progress = 0,
		alive = true,
	})
end

local function waveCleared(player: Player, lane: Lane)
	lane.running = false
	local data = DataService.get(player)
	if data and lane.wave > data.bestWave then
		data.bestWave = lane.wave
		DataService.markDirty(player)
	end
	CurrencyService.add(player, BattleLogic.waveReward(lane.wave), `Vague {lane.wave} réussie`)
	notice(player, `✅ Vague {lane.wave} repoussée ! Lance la suivante quand tu es prêt.`)
	sendState(player, lane)
end

local function gameOver(player: Player, lane: Lane)
	clearEnemies(lane)
	local data = DataService.get(player)
	local best = if data then data.bestWave else 0
	notice(player, `💥 Base détruite à la vague {lane.wave}. Meilleure vague : {best}.`)
	lane.running = false
	lane.wave = 0
	lane.baseHp = BattleConfig.BASE_HP
	sendState(player, lane)
end

local movedParts: { BasePart } = {}
local movedFrames: { CFrame } = {}

local function stepLane(lane: Lane, player: Player, dt: number)
	-- Apparitions
	if #lane.queue > 0 then
		lane.spawnTimer -= dt
		if lane.spawnTimer <= 0 then
			spawnEnemy(lane, table.remove(lane.queue, 1) :: BattleLogic.EnemySpec)
			lane.spawnTimer = BattleConfig.SPAWN_INTERVAL
			lane.dirty = true
		end
	end

	-- Déplacement ; un ennemi qui atteint la ligne de défense frappe la base
	for i = #lane.enemies, 1, -1 do
		local enemy = lane.enemies[i]
		enemy.progress += enemy.speed * dt
		if enemy.progress >= lane.length then
			lane.baseHp = math.max(0, lane.baseHp - enemy.damage)
			enemy.part:Destroy()
			table.remove(lane.enemies, i)
			lane.dirty = true
		else
			local position = lane.origin + lane.direction * enemy.progress + Vector3.new(0, enemy.size / 2, 0)
			table.insert(movedParts, enemy.part)
			table.insert(movedFrames, CFrame.lookAt(position, position + lane.direction))
		end
	end

	if lane.baseHp <= 0 then
		gameOver(player, lane)
		return
	end

	-- Coups des monstres posés
	local candidates: { BattleLogic.TargetCandidate } = {}
	for index, enemy in lane.enemies do
		local position = lane.origin + lane.direction * enemy.progress
		candidates[index] = { x = position.X, z = position.Z, progress = enemy.progress, alive = enemy.alive }
	end
	for _, slot in lane.slots do
		if slot.monsterId ~= "" then
			slot.cooldown -= dt
			if slot.cooldown <= 0 then
				local stats = BattleLogic.defenderStats(slot.rarity)
				local from = slot.part.Position
				local target = BattleLogic.pickTarget(from.X, from.Z, stats.range, candidates)
				if target then
					local enemy = lane.enemies[target]
					enemy.hp -= stats.damage
					slot.cooldown = stats.cooldown
					local to = lane.origin + lane.direction * enemy.progress + Vector3.new(0, enemy.size / 2, 0)
					battleShot:FireAllClients(from + Vector3.new(0, SHOT_HEIGHT, 0), to, slot.rarity)
					if enemy.hp <= 0 then
						enemy.alive = false
						candidates[target].alive = false
						lane.dirty = true
					else
						enemy.label.Text = `❤ {math.ceil(enemy.hp)}`
					end
				end
			end
		end
	end
	for i = #lane.enemies, 1, -1 do
		local enemy = lane.enemies[i]
		if not enemy.alive then
			enemy.part:Destroy()
			table.remove(lane.enemies, i)
		end
	end

	if #lane.queue == 0 and #lane.enemies == 0 then
		waveCleared(player, lane)
	end
end

local function onHeartbeat(dt: number)
	table.clear(movedParts)
	table.clear(movedFrames)
	local now = os.clock()
	for _, lane in lanes do
		local owner = lane.owner
		if owner and lane.running then
			stepLane(lane, owner, dt)
		end
		if owner and lane.dirty and now - lane.lastSent >= BattleConfig.STATE_THROTTLE then
			sendState(owner, lane)
		end
	end
	if #movedParts > 0 then
		Workspace:BulkMoveTo(movedParts, movedFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Quitte la voie d'un joueur parti trop loin de sa base (retour au hub, mort, chute) pendant LEAVE_GRACE secondes.
local function checkDistances()
	local now = os.clock()
	for player, lane in laneOf do
		local root = getRoot(player)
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

local function addPrompt(
	parent: BasePart,
	action: string,
	laneIndex: number,
	slot: number?,
	actionText: string,
	objectText: string
)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = BattleConfig.PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute(Constants.BATTLE_ACTION, action)
	prompt:SetAttribute("Lane", laneIndex)
	if slot then
		prompt:SetAttribute("Slot", slot)
	end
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
			table.insert(slots, { part = slotPart, monsterId = "", model = nil, rarity = "Common", cooldown = 0 })
			addPrompt(slotPart, "Slot", index, slotIndex, "Poser un monstre", `Emplacement {slotIndex}`)
		end
		lanes[index] = {
			index = index,
			base = basePart,
			claimPrompt = addPrompt(basePart, "Claim", index, nil, "Défendre cette voie", `Voie {index}`),
			origin = origin,
			direction = (finish - origin).Unit,
			length = (finish - origin).Magnitude,
			slots = slots,
			owner = nil,
			wave = 0,
			running = false,
			baseHp = BattleConfig.BASE_HP,
			queue = {},
			spawnTimer = 0,
			enemies = {},
			dirty = false,
			lastSent = 0,
			farSince = nil,
		}
	end
end

-- Renvoie l'état du joueur (après un changement de son bestiaire, par exemple)
function BattleService.refresh(player: Player)
	sendState(player, laneOf[player])
end

function BattleService.init()
	battleUpdated = Remotes.getEvent("BattleUpdated")
	battleShot = Remotes.getUnreliableEvent("BattleShot")
	progressEvent = Remotes.getEvent("ProgressEvent")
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
	runtimeFolder = folder
	buildLanes()

	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if prompt:GetAttribute(Constants.BATTLE_ACTION) ~= "Claim" then
			return -- "Slot" : le client ouvre seulement le choix du monstre
		end
		local index = prompt:GetAttribute("Lane")
		local lane = if typeof(index) == "number" then lanes[index] else nil
		if lane and limiter:allow(player) then
			claim(player, lane)
		end
	end)
	RunService.Heartbeat:Connect(onHeartbeat)
	task.spawn(function()
		while true do
			task.wait(1)
			checkDistances()
		end
	end)
	DataService.onLoaded(function(player)
		sendState(player, nil) -- espèces posables et meilleure vague, pour l'interface
	end)
	Players.PlayerRemoving:Connect(function(player)
		release(player)
		limiter:remove(player)
	end)

	local count = 0
	for _ in lanes do
		count += 1
	end
	print(`[BattleService] {count} voie(s) prête(s)`)
end

return BattleService
