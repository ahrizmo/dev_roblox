--!strict
-- MonsterService : apparition pondérée des monstres par zone, déplacements (IA simple), disparition après capture.
-- Tout est décidé par le serveur : quel monstre apparaît (WeightedRandom), où, comment il bouge.
-- Les monstres sont des Models tagués Grabbable (le grappin et la capture les gèrent comme toute cible).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CaptureConfig = require(ReplicatedStorage.Shared.Config.CaptureConfig)
local CaptureService = require(script.Parent.CaptureService)
local Constants = require(ReplicatedStorage.Shared.Constants)
local MapMode = require(script.Parent.Parent.World.MapMode)
local MonsterBuilder = require(script.Parent.Parent.World.MonsterBuilder)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local WeightedRandom = require(ReplicatedStorage.Shared.Modules.WeightedRandom)
local ZoneBuilder = require(script.Parent.Parent.World.ZoneBuilder)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)

type MonsterDef = MonsterConfig.MonsterDef
type ZoneDef = ZoneConfig.ZoneDef

type Monster = {
	def: MonsterDef,
	zone: ZoneDef,
	model: Model,
	position: Vector3, -- position au sol (y = sol de la zone)
	yaw: number,
	target: Vector3?, -- destination de promenade
	idleUntil: number,
	panicUntil: number,
	nextBlinkAt: number,
}

local MonsterService = {}

local ZONE_MARGIN = 4 -- les monstres restent à cette distance du bord de la zone

local monsters: { Monster } = {}
local byModel: { [Model]: Monster } = {}
local rng = Random.new()
local monstersFolder: Folder

local function weightOf(def: MonsterDef): number
	return def.spawnWeight
end

local function clampToZone(zone: ZoneDef, position: Vector3): Vector3
	local halfX = zone.size.X / 2 - ZONE_MARGIN
	local halfZ = zone.size.Y / 2 - ZONE_MARGIN
	return Vector3.new(
		math.clamp(position.X, zone.center.X - halfX, zone.center.X + halfX),
		zone.center.Y,
		math.clamp(position.Z, zone.center.Z - halfZ, zone.center.Z + halfZ)
	)
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Obstacles du décor (troncs, rochers, cactus, dunes, machines, cheminées, caisses) vus comme des cercles au sol.
-- Les monstres les contournent (au lieu de passer à travers) : tests de distance, aucun raycast par frame.
type Obstacle = { center: Vector3, radius: number }
local obstacles: { [string]: { Obstacle } } = {}
local OBSTACLE_NAMES =
	{ Trunk = true, Rock = true, Dune = true, Arm = true, Machine = true, Chimney = true, Crate = true }
local STEER_ANGLES = { math.rad(40), math.rad(-40), math.rad(80), math.rad(-80), math.rad(120), math.rad(-120) }

local function collectObstacles(zone: ZoneDef, folder: Instance)
	local list: { Obstacle } = {}
	for _, part in folder:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide and OBSTACLE_NAMES[part.Name] then
			local extents = part.ExtentsSize
			-- Dune : grosse sphère enfoncée dans le sol, seule une petite calotte dépasse
			local radius = if part.Name == "Dune" then part.Size.X * 0.27 else math.max(extents.X, extents.Z) / 2
			table.insert(list, { center = flat(part.Position), radius = radius })
		end
	end
	obstacles[zone.id] = list
end

local function monsterRadius(def: MonsterDef): number
	return math.max(def.hitbox.X, def.hitbox.Z) / 2 * 0.8
end

local function isBlocked(zone: ZoneDef, position: Vector3, radius: number): boolean
	local list = obstacles[zone.id]
	if list == nil then
		return false
	end
	local here = flat(position)
	for _, obstacle in list do
		if (here - obstacle.center).Magnitude < obstacle.radius + radius then
			return true
		end
	end
	return false
end

-- Repousse une position hors des obstacles (après une téléportation ou une apparition).
local function pushOutOfObstacles(zone: ZoneDef, position: Vector3, radius: number): Vector3
	local list = obstacles[zone.id]
	if list == nil then
		return position
	end
	local result = position
	for _, obstacle in list do
		local offset = flat(result) - obstacle.center
		local minDistance = obstacle.radius + radius
		if offset.Magnitude < minDistance then
			local away = if offset.Magnitude > 0.01 then offset.Unit else Vector3.new(1, 0, 0)
			result = Vector3.new(obstacle.center.X, result.Y, obstacle.center.Z) + away * (minDistance + 0.5)
		end
	end
	return clampToZone(zone, result)
end

local function playerPositions(): { Vector3 }
	local positions = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			table.insert(positions, root.Position)
		end
	end
	return positions
end

-- Joueur le plus proche (distance horizontale), ou nil.
local function nearestPlayer(position: Vector3, positions: { Vector3 }): (Vector3?, number)
	local best: Vector3? = nil
	local bestDistance = math.huge
	for _, playerPosition in positions do
		local distance = flat(playerPosition - position).Magnitude
		if distance < bestDistance then
			best = playerPosition
			bestDistance = distance
		end
	end
	return best, bestDistance
end

local function pivotOf(monster: Monster): CFrame
	return CFrame.new(monster.position + Vector3.new(0, monster.def.rootHeight, 0)) * CFrame.Angles(0, monster.yaw, 0)
end

local function countInZone(zone: ZoneDef): number
	local count = 0
	for _, monster in monsters do
		if monster.zone == zone then
			count += 1
		end
	end
	return count
end

-- Crée un monstre à un point donné de sa zone (apparition normale ou menu Test).
local function createMonster(def: MonsterDef, zone: ZoneDef, spot: Vector3): Monster
	local monster: Monster = {
		def = def,
		zone = zone,
		model = nil :: any,
		position = spot,
		yaw = rng:NextNumber(0, 2 * math.pi),
		target = nil,
		idleUntil = os.clock() + rng:NextNumber(0.5, 2),
		panicUntil = 0,
		nextBlinkAt = 0,
	}
	local model = MonsterBuilder.build(def, pivotOf(monster))
	monster.model = model

	-- S'il s'échappe du mini-jeu (relâché sans capture), il panique et fuit.
	model:GetAttributeChangedSignal(Constants.TARGET_ATTRIBUTES.IS_HOOKED):Connect(function()
		if model:GetAttribute(Constants.TARGET_ATTRIBUTES.IS_HOOKED) ~= true and byModel[model] == monster then
			monster.panicUntil = os.clock() + MonsterConfig.PANIC_DURATION
			monster.target = nil
		end
	end)

	model.Parent = monstersFolder
	table.insert(monsters, monster)
	byModel[model] = monster
	return monster
end

local function spawnMonster(zone: ZoneDef, candidates: { MonsterDef }): Monster?
	local def = WeightedRandom.pick(candidates, weightOf, rng)
	if def == nil then
		return nil
	end
	-- Point libre, pas trop près d'un joueur (il ne doit pas voir le monstre « apparaître » sous son nez).
	local positions = playerPositions()
	local spot: Vector3? = nil
	for _ = 1, 12 do
		local candidate = clampToZone(
			zone,
			zone.center
				+ Vector3.new(rng:NextNumber(-0.5, 0.5) * zone.size.X, 0, rng:NextNumber(-0.5, 0.5) * zone.size.Y)
		)
		local _, distance = nearestPlayer(candidate, positions)
		if distance >= zone.minSpawnDistance and not isBlocked(zone, candidate, monsterRadius(def)) then
			spot = candidate
			break
		end
	end
	if spot == nil then
		return nil
	end
	return createMonster(def, zone, spot)
end

local function removeMonster(monster: Monster)
	byModel[monster.model] = nil
	local index = table.find(monsters, monster)
	if index then
		table.remove(monsters, index)
	end
end

local function pickWanderTarget(monster: Monster): Vector3
	local radius = monsterRadius(monster.def)
	local target = monster.position
	for _ = 1, 6 do
		local angle = rng:NextNumber(0, 2 * math.pi)
		local distance = rng:NextNumber(MonsterConfig.WANDER_DISTANCE.Min, MonsterConfig.WANDER_DISTANCE.Max)
		target =
			clampToZone(monster.zone, monster.position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * distance)
		if not isBlocked(monster.zone, target, radius) then
			break
		end
	end
	return target
end

-- Téléportation à l'opposé du joueur (± 60°), à une distance tirée dans blinkDistance.
local function blink(monster: Monster, from: Vector3, now: number)
	local away = flat(monster.position - from)
	local baseAngle = if away.Magnitude > 0.01 then math.atan2(away.Z, away.X) else rng:NextNumber(0, 2 * math.pi)
	local angle = baseAngle + rng:NextNumber(-math.pi / 3, math.pi / 3)
	local distance = rng:NextNumber(monster.def.blinkDistance.Min, monster.def.blinkDistance.Max)
	local root = monster.model.PrimaryPart
	if root then
		monster.model:SetAttribute(Constants.TARGET_ATTRIBUTES.BLINK_FROM, root.Position)
	end
	monster.position = pushOutOfObstacles(
		monster.zone,
		clampToZone(monster.zone, monster.position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * distance),
		monsterRadius(monster.def)
	)
	monster.yaw = math.atan2(-math.cos(angle), -math.sin(angle)) -- regarde dans la direction de la fuite
	monster.target = nil
	monster.idleUntil = now + rng:NextNumber(0.5, 1.5)
	monster.nextBlinkAt = now + monster.def.blinkCooldown
end

local function turnToward(monster: Monster, direction: Vector3, dt: number)
	local desired = math.atan2(-direction.X, -direction.Z) -- l'avant du modèle regarde vers -Z
	local diff = (desired - monster.yaw + math.pi) % (2 * math.pi) - math.pi
	monster.yaw += diff * math.min(1, MonsterConfig.TURN_SPEED * dt)
end

-- Fait avancer un monstre d'un pas. Renvoie vrai s'il a bougé (pour ne répliquer que ce qui change).
local function stepMonster(monster: Monster, positions: { Vector3 }, now: number, dt: number): boolean
	if monster.model:GetAttribute(Constants.TARGET_ATTRIBUTES.IS_HOOKED) == true then
		return false -- accroché : immobile
	end
	local def = monster.def
	local player, distance = nearestPlayer(monster.position, positions)
	local direction: Vector3? = nil
	local speed = def.walkSpeed

	local threatened = player ~= nil and distance < def.detectRadius
	if monster.panicUntil > now or (def.behavior == "Flee" and threatened) then
		direction = if player then flat(monster.position - player) else nil
		speed = def.fleeSpeed
	elseif def.behavior == "Blink" and threatened and now >= monster.nextBlinkAt and player then
		blink(monster, player, now)
		return true
	else
		local target = monster.target
		if target == nil and now >= monster.idleUntil then
			target = pickWanderTarget(monster)
			monster.target = target
		end
		if target then
			local toTarget = flat(target - monster.position)
			if toTarget.Magnitude < 1 then
				monster.target = nil
				monster.idleUntil = now + rng:NextNumber(MonsterConfig.IDLE_TIME.Min, MonsterConfig.IDLE_TIME.Max)
			else
				direction = toTarget
			end
		end
	end

	if direction == nil or direction.Magnitude < 0.01 then
		return false
	end
	local unit = direction.Unit
	local radius = monsterRadius(def)
	local nextPosition = clampToZone(monster.zone, monster.position + unit * speed * dt)
	-- (déjà dans un obstacle, ex. décor modifié : on le laisse en sortir librement)
	if isBlocked(monster.zone, nextPosition, radius) and not isBlocked(monster.zone, monster.position, radius) then
		-- Obstacle devant : essayer de le contourner en déviant de plus en plus
		local found = false
		for _, angle in STEER_ANGLES do
			local steered = CFrame.Angles(0, angle, 0):VectorToWorldSpace(unit)
			local candidate = clampToZone(monster.zone, monster.position + steered * speed * dt)
			if not isBlocked(monster.zone, candidate, radius) then
				unit = steered
				nextPosition = candidate
				found = true
				break
			end
		end
		if not found then
			monster.target = nil -- coincé : nouvelle destination au prochain pas
			return false
		end
	end
	monster.position = nextPosition
	turnToward(monster, unit, dt)
	return true
end

local function onHeartbeat(dt: number)
	if #monsters == 0 then
		return
	end
	local positions = playerPositions()
	local now = os.clock()
	for _, monster in monsters do
		if stepMonster(monster, positions, now, dt) then
			monster.model:PivotTo(pivotOf(monster))
		end
	end
end

-- Après une capture : le monstre disparaît une fois l'animation d'attraction finie. La zone se repeuple seule.
local function onCaptured(_player: Player, target: Model, _streak: number)
	local monster = byModel[target]
	if monster == nil then
		return
	end
	removeMonster(monster)
	task.delay(CaptureConfig.REEL_IN_DURATION, function()
		target:Destroy()
	end)
end

local function runZone(zone: ZoneDef)
	collectObstacles(zone, ZoneBuilder.build(zone))
	local candidates = MonsterConfig.getZoneMonsters(zone.id)
	local odds = WeightedRandom.odds(candidates, weightOf)
	local lines = {}
	for index, def in candidates do
		table.insert(lines, `{def.displayName} {string.format("%.1f", odds[index] * 100)} %`)
	end
	print(`[MonsterService] {zone.displayName} : {table.concat(lines, ", ")}`)

	while true do
		task.wait(zone.spawnInterval)
		if countInZone(zone) < zone.maxMonsters then
			spawnMonster(zone, candidates)
		end
	end
end

-- Probabilités d'apparition exactes d'une zone (pour le bestiaire, étape 6).
function MonsterService.getZoneOdds(zoneId: string): { { id: string, chance: number } }
	local candidates = MonsterConfig.getZoneMonsters(zoneId)
	local odds = WeightedRandom.odds(candidates, weightOf)
	local result = {}
	for index, def in candidates do
		table.insert(result, { id = def.id, chance = odds[index] })
	end
	return result
end

-- Menu Test (Studio) : fait apparaître ce monstre près du joueur, dans sa zone (au bord de la zone la plus proche
-- si le joueur est ailleurs). Renvoie un message pour l'Output.
function MonsterService.debugSpawn(player: Player, def: MonsterDef): string
	if MapMode.isNewMap() then
		return `{def.id} : aucune zone de monstres dans la nouvelle map pour l'instant (mondes à venir)`
	end
	local zone = ZoneConfig.get(def.zone)
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if zone == nil or root == nil or not root:IsA("BasePart") then
		return `{def.id} : zone ou personnage introuvable`
	end
	local here = root.Position
	local inside = math.abs(here.X - zone.center.X) <= zone.size.X / 2
		and math.abs(here.Z - zone.center.Z) <= zone.size.Y / 2
	local wanted = if inside then here + flat(root.CFrame.LookVector) * 12 else here
	local spot = pushOutOfObstacles(zone, clampToZone(zone, wanted), monsterRadius(def))
	local monster = createMonster(def, zone, spot)
	monster.idleUntil = os.clock() + 3 -- laisse le temps de le viser
	return if inside then `{def.id} apparu devant le joueur` else `{def.id} apparu au bord de « {zone.displayName} »`
end

function MonsterService.init()
	local folder = Instance.new("Folder")
	folder.Name = "Monsters"
	folder.Parent = Workspace
	monstersFolder = folder
end

function MonsterService.start()
	CaptureService.Captured:Connect(onCaptured)
	RunService.Heartbeat:Connect(onHeartbeat)
	if MapMode.isNewMap() then
		-- Les anciennes zones occupent l'emplacement du hub de la nouvelle map : elles reviendront avec les mondes.
		print("[MonsterService] Nouvelle map : anciennes zones et monstres désactivés")
		return
	end
	for _, zone in ZoneConfig.ZONES do
		task.spawn(runZone, zone)
	end
end

return MonsterService
