--!strict
-- MonsterService : apparition pondérée des monstres par zone, déplacements (IA simple), disparition après capture.
-- Tout est décidé par le serveur : quel monstre apparaît (WeightedRandom), où, comment il bouge.
-- Les monstres sont des Models tagués Grabbable (le grappin et la capture les gèrent comme toute cible).
-- Chaque monstre vit dans une « aire » : le rectangle d'une zone de l'ancienne map, ou une île (disque mesuré
-- dans la map, World/WorldAreas) d'un monde de la nouvelle map.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CaptureConfig = require(ReplicatedStorage.Shared.Config.CaptureConfig)
local CaptureService = require(script.Parent.CaptureService)
local Constants = require(ReplicatedStorage.Shared.Constants)
local EscapeConfig = require(ReplicatedStorage.Shared.Config.EscapeConfig)
local EscapeLogic = require(ReplicatedStorage.Shared.Modules.EscapeLogic)
local MapMode = require(script.Parent.Parent.World.MapMode)
local MonsterBuilder = require(script.Parent.Parent.World.MonsterBuilder)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local MonsterMeshBuilder = require(script.Parent.Parent.World.MonsterMeshBuilder)
local MutationLogic = require(ReplicatedStorage.Shared.Modules.MutationLogic)
local NexusFxBuilder = require(script.Parent.Parent.World.NexusFxBuilder)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SpawnConfig = require(ReplicatedStorage.Shared.Config.SpawnConfig)
local SpawnLogic = require(ReplicatedStorage.Shared.Modules.SpawnLogic)
local SpawnShape = require(ReplicatedStorage.Shared.Modules.SpawnShape)
local SteerLogic = require(ReplicatedStorage.Shared.Modules.SteerLogic)
local WeightedRandom = require(ReplicatedStorage.Shared.Modules.WeightedRandom)
local WorldAreas = require(script.Parent.Parent.World.WorldAreas)
local ZoneBuilder = require(script.Parent.Parent.World.ZoneBuilder)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)
local ZoneService = require(script.Parent.ZoneService)

type MonsterDef = MonsterConfig.MonsterDef
type ZoneDef = ZoneConfig.ZoneDef

-- Endroit où un groupe de monstres apparaît et se déplace.
type Area = {
	zone: ZoneDef,
	id: string, -- id de la zone (ancienne map) ou de l'île (nouvelle map)
	label: string,
	shape: "Rect" | "Disc",
	center: Vector3, -- y = hauteur du sol
	halfX: number, -- Rect : demi-largeur utilisable (marge retirée)
	halfZ: number,
	radius: number, -- Disc : rayon utilisable (marge retirée)
	extensions: { SpawnShape.Rect }, -- Disc : rectangles ajoutés (vide le plus souvent)
	maxMonsters: number,
	spawnInterval: number, -- secondes entre deux apparitions (pour un joueur, si perPlayer)
	perPlayer: boolean, -- le délai est divisé par le nombre de joueurs présents dans l'aire
	requiredWave: number?, -- île verrouillée jusqu'à cette vague de Campagne (vérifié par GrappleService)
	candidates: { MonsterDef },
	weights: { [string]: number }, -- id du monstre -> poids d'apparition dans cette aire
	xpMultiplier: number, -- EXP de monstre rapportée par chaque capture (attribut XP_MULTIPLIER du monstre)
	decor: OverlapParams?, -- nouvelle map : décor solide du monde, testé avec le volume du monstre
	ground: RaycastParams?, -- nouvelle map : même décor, pour vérifier qu'il y a bien un sol à l'arrivée
}

type EscapeDef = EscapeConfig.EscapeDef

-- Trajet de fuite d'un point à un autre (vol, bond, tunnel).
type Arc = { escape: EscapeDef, from: Vector3, to: Vector3, elapsed: number }

type Monster = {
	def: MonsterDef,
	area: Area,
	scale: number, -- taille (mutation « géant »), 1 = normale
	model: Model,
	position: Vector3, -- position au sol (y = sol de l'aire)
	yaw: number,
	target: Vector3?, -- destination de promenade
	targetUntil: number, -- pas atteinte à cet instant : il en choisit une autre
	distance: number, -- au joueur le plus proche, à la dernière mise à jour
	pending: number, -- s écoulées depuis cette mise à jour (SLOW_DISTANCE)
	alert: boolean, -- un joueur l'inquiète (marge de sortie : SteerLogic.isAlert)
	heading: number?, -- cap suivi (rad, plan du sol), gardé jusqu'à steerAt
	steerAt: number,
	avoid: number?, -- cap qui vient de buter sur le décor, écarté jusqu'à avoidUntil
	avoidUntil: number,
	stuckFor: number, -- s passées à vouloir avancer sans y arriver
	squeezing: boolean, -- se faufile hors d'un recoin (volume réduit)
	expiresAt: number, -- disparaît à cet instant (SpawnConfig.lifetimeOf), sauf accroché
	idleUntil: number,
	panicUntil: number,
	nextEscapeAt: number, -- fuites Arc et Blink (EscapeConfig) : pas avant cet instant
	height: number, -- au-dessus du sol (vol, bond)
	arc: Arc?, -- trajet de fuite en cours
	runStart: number?, -- début de la course de fuite (Run)
	runIndex: number, -- effort en cours de cette course
	runDirection: Vector3?,
	escapePose: string?, -- dernière valeur envoyée aux clients
}

local MonsterService = {}

local ZONE_MARGIN = 4 -- les monstres restent à cette distance du bord de la zone
local GROUND_CLEARANCE = 0.8 -- le décor plus bas que ça (dalle, petite marche) ne gêne pas un monstre
local CLEARANCE_RATIO = 0.1 -- un géant enjambe plus : le décor plus bas que 10 % de sa hauteur (dunes, galets) ne le gêne pas
local ARRIVAL_MARGIN = 1.25 -- monsterRadius vaut 80 % de la hitbox : à l'arrivée, on exige la place entière
local SPAWN_ATTEMPTS = 300 -- élevé (Pyramid-Wyrm au Canyon : ~3 % de points libres) : un échec ferait retirer un autre monstre et fausserait les chances affichées
local ACTIVE_RADIUS = 220 -- personne à cette distance : le monstre ne bouge pas (rien à voir, calculs évités)
local SLOW_DISTANCE = 100 -- studs : au-delà, un monstre tranquille n'est déplacé que toutes les SLOW_INTERVAL s
local SLOW_INTERVAL = 1 / 20
local ESCAPE_ATTEMPTS = 24
local VANISH_DELAY = 0.2 -- s entre l'éclat et la suppression du Model
local STEER_INTERVAL = 0.35 -- s pendant lesquelles un monstre garde son cap
local AVOID_TIME = 0.8 -- s pendant lesquelles il écarte un cap qui a buté
local LOOK_TIME = 0.9 -- s de marche regardées devant lui
local SHORT_LOOK = 2 -- studs, pour sortir d'un recoin
local FIRST_STEP = 0.6 -- studs : premier point relevé dans chaque direction (le pas à venir)
local STUCK_DELAY = 0.6 -- s de blocage avant de se faufiler
local SQUEEZE = 0.55 -- volume de déplacement pendant ce temps (la hitbox est plus large que le corps)
local WANDER_ATTEMPTS = 12
local MESH_LOAD_TIMEOUT = 20 -- s : attente maximale des maillages avant de peupler les îles
local ESCAPE_RETRY_DELAY = 0.5 -- aucun point libre autour : nouvel essai après ce délai

local monsters: { Monster } = {}
local byModel: { [Model]: Monster } = {}
local rng = Random.new()
local monstersFolder: Folder
local areas: { Area } = {}

-- Fonction de poids d'une aire : la même pour le tirage et pour les chances écrites dans l'Output.
local function weightIn(area: Area): (MonsterDef) -> number
	return function(def: MonsterDef): number
		return area.weights[def.id] or 0
	end
end

local function clampToArea(area: Area, position: Vector3): Vector3
	local center = area.center
	if area.shape == "Disc" then
		local x, z = SpawnShape.clamp(area.radius, area.extensions, position.X - center.X, position.Z - center.Z)
		return Vector3.new(center.X + x, center.Y, center.Z + z)
	end
	return Vector3.new(
		math.clamp(position.X, center.X - area.halfX, center.X + area.halfX),
		center.Y,
		math.clamp(position.Z, center.Z - area.halfZ, center.Z + area.halfZ)
	)
end

local function areaContains(area: Area, position: Vector3): boolean
	local offset = Vector3.new(position.X - area.center.X, 0, position.Z - area.center.Z)
	if area.shape == "Disc" then
		return math.abs(position.Y - area.center.Y) < 30
			and SpawnShape.contains(area.radius, area.extensions, offset.X, offset.Z, ZONE_MARGIN)
	end
	return math.abs(offset.X) <= area.halfX + ZONE_MARGIN and math.abs(offset.Z) <= area.halfZ + ZONE_MARGIN
end

-- Point tiré uniformément dans l'aire.
local function randomPointIn(area: Area): Vector3
	if area.shape == "Disc" then
		local x, z = SpawnShape.random(area.radius, area.extensions, function()
			return rng:NextNumber()
		end)
		return area.center + Vector3.new(x, 0, z)
	end
	return area.center + Vector3.new(rng:NextNumber(-1, 1) * area.halfX, 0, rng:NextNumber(-1, 1) * area.halfZ)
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

-- `islandCenters` (nouvelle map) : centres des îles (y = sol). Une pièce ne compte que si elle dépasse du sol de SON
-- île (la plus proche) : les paliers de roche sous les îles s'appellent aussi « Rock », et ceux d'une île haute sont à la
-- hauteur du sol d'une île basse.
local function standsOnGround(part: BasePart, islandCenters: { Vector3 }?): boolean
	if islandCenters == nil then
		return true
	end
	local groundY: number? = nil
	local nearest = math.huge
	for _, center in islandCenters do
		local distance = flat(part.Position - center).Magnitude
		if distance < nearest then
			nearest = distance
			groundY = center.Y
		end
	end
	if groundY == nil then
		return false
	end
	local halfHeight = part.ExtentsSize.Y / 2
	return part.Position.Y - halfHeight <= groundY + 1 and part.Position.Y + halfHeight >= groundY + 0.5
end

local function collectObstacles(zone: ZoneDef, folder: Instance, islandCenters: { Vector3 }?)
	local list: { Obstacle } = {}
	for _, part in folder:GetDescendants() do
		if
			part:IsA("BasePart")
			and part.CanCollide
			and OBSTACLE_NAMES[part.Name]
			and standsOnGround(part, islandCenters)
		then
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

-- Le volume du monstre (carré de demi-côté `radius`, indépendant de son orientation) touche-t-il le décor ?
-- Nouvelle map : test physique, car murs, butte et bâtiments n'ont pas de noms connus d'avance.
local function isSpotBlocked(area: Area, position: Vector3, radius: number, height: number): boolean
	if isBlocked(area.zone, position, radius) then
		return true
	end
	if area.decor == nil then
		return false
	end
	local clearance = math.max(GROUND_CLEARANCE, height * CLEARANCE_RATIO)
	local boxHeight = math.max(1, height - clearance)
	local center = Vector3.new(position.X, area.center.Y + clearance + boxHeight / 2, position.Z)
	local size = Vector3.new(radius * 2, boxHeight, radius * 2)
	return #Workspace:GetPartBoundsInBox(CFrame.new(center), size, area.decor) > 0
end

-- Point où un monstre peut arriver d'un coup (apparition, téléportation) : volume entier libre et sol de l'île dessous.
-- Sans le test du sol, l'intérieur vide d'une salle creusée sous une butte passerait pour un point libre.
local function canArriveAt(area: Area, position: Vector3, radius: number, height: number): boolean
	if isSpotBlocked(area, position, radius * ARRIVAL_MARGIN, height) then
		return false
	end
	if area.ground == nil then
		return true
	end
	local origin = Vector3.new(position.X, area.center.Y + 1, position.Z)
	return Workspace:Raycast(origin, Vector3.new(0, -2, 0), area.ground) ~= nil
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
	return CFrame.new(monster.position + Vector3.new(0, monster.def.rootHeight * monster.scale + monster.height, 0))
		* CFrame.Angles(0, monster.yaw, 0)
end

local function countInArea(area: Area): number
	local count = 0
	for _, monster in monsters do
		if monster.area == area then
			count += 1
		end
	end
	return count
end

-- Prévient les joueurs qu'un monstre Secret vient d'apparaître : seulement ceux qui peuvent l'accrocher (monde débloqué,
-- vague de l'île validée), les autres n'en feraient rien.
local function announceSecret(monster: Monster, mutation: string?)
	if monster.def.rarity ~= "Secret" then
		return
	end
	local event = Remotes.getEvent("ProgressEvent")
	for _, player in Players:GetPlayers() do
		if
			ZoneService.isUnlocked(player, monster.area.zone.id)
			and ZoneService.hasClearedWave(player, monster.area.requiredWave)
		then
			event:FireClient(player, "SecretSpawned", monster.def.id, monster.area.label, mutation or "")
		end
	end
end

-- Crée un monstre à un point donné de son aire (apparition normale ou menu Test).
-- La mutation est tirée par l'appelant (serveur), avant de choisir le point : un géant demande plus de place.
local function createMonster(def: MonsterDef, area: Area, spot: Vector3, mutation: string?): Monster
	local monster: Monster = {
		def = def,
		area = area,
		scale = MutationLogic.scaleFor(mutation, def.hitbox.Y),
		model = nil :: any,
		position = spot,
		yaw = rng:NextNumber(0, 2 * math.pi),
		target = nil,
		targetUntil = 0,
		alert = false,
		heading = nil,
		steerAt = 0,
		avoid = nil,
		avoidUntil = 0,
		stuckFor = 0,
		squeezing = false,
		expiresAt = os.clock() + SpawnConfig.lifetimeOf(def.rarity),
		distance = 0,
		pending = rng:NextNumber(0, SLOW_INTERVAL), -- pas tous à la même image
		idleUntil = os.clock() + rng:NextNumber(0.5, 2),
		panicUntil = 0,
		nextEscapeAt = 0,
		height = 0,
		arc = nil,
		runStart = nil,
		runIndex = -1,
		runDirection = nil,
		escapePose = nil,
	}
	local model = MonsterBuilder.build(def, pivotOf(monster), mutation)
	monster.model = model
	model:SetAttribute(Constants.TARGET_ATTRIBUTES.REQUIRED_WAVE, area.requiredWave)
	model:SetAttribute(Constants.TARGET_ATTRIBUTES.XP_MULTIPLIER, area.xpMultiplier)

	-- S'il s'échappe du mini-jeu (relâché sans capture), il panique et fuit.
	model:GetAttributeChangedSignal(Constants.TARGET_ATTRIBUTES.IS_HOOKED):Connect(function()
		if model:GetAttribute(Constants.TARGET_ATTRIBUTES.IS_HOOKED) ~= true and byModel[model] == monster then
			monster.panicUntil = os.clock() + MonsterConfig.PANIC_DURATION
			monster.expiresAt = math.max(monster.expiresAt, os.clock() + SpawnConfig.ESCAPE_GRACE)
			monster.target = nil
			monster.runStart = nil
			local escape = EscapeConfig.get(def.id)
			monster.nextEscapeAt = os.clock() + (if escape then escape.panicDelay else 0)
		end
	end)

	model.Parent = monstersFolder
	table.insert(monsters, monster)
	byModel[model] = monster
	announceSecret(monster, mutation)
	return monster
end

local function spawnMonster(area: Area): Monster?
	local zone = area.zone
	local def = WeightedRandom.pick(area.candidates, weightIn(area), rng)
	if def == nil then
		return nil
	end
	-- Point libre, pas trop près d'un joueur (il ne doit pas voir le monstre « apparaître » sous son nez).
	local positions = playerPositions()
	local mutation = MutationLogic.roll(rng)
	local scale = MutationLogic.scaleFor(mutation, def.hitbox.Y)
	local spot: Vector3? = nil
	for _ = 1, SPAWN_ATTEMPTS do
		local candidate = randomPointIn(area)
		local _, distance = nearestPlayer(candidate, positions)
		if
			distance >= zone.minSpawnDistance
			and canArriveAt(area, candidate, monsterRadius(def) * scale, def.hitbox.Y * scale)
		then
			spot = candidate
			break
		end
	end
	if spot == nil then
		return nil
	end
	return createMonster(def, area, spot, mutation)
end

local function removeMonster(monster: Monster)
	byModel[monster.model] = nil
	local index = table.find(monsters, monster)
	if index then
		table.remove(monsters, index)
	end
end

-- Rayon utilisé pour marcher : réduit tant que le monstre se faufile hors d'un recoin.
local function walkRadius(monster: Monster): number
	return monsterRadius(monster.def) * monster.scale * (if monster.squeezing then SQUEEZE else 1)
end

-- Distance libre depuis le monstre dans la direction `angle`, jusqu'à `look`. S'il est déjà pris dans le décor : plus il
-- en sort vite, plus la valeur est grande.
local function freeDistance(monster: Monster, angle: number, look: number): number
	local area = monster.area
	local radius = walkRadius(monster)
	local height = monster.def.hitbox.Y * monster.scale
	local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local steps = math.clamp(math.ceil(look / (radius * 1.5)), 2, 6)
	local trapped = isSpotBlocked(area, monster.position, radius, height)
	for step = 0, steps do -- 0 : le tout premier pas
		local reach = if step == 0 then math.min(FIRST_STEP, look / steps) else look * step / steps
		local point = monster.position + direction * reach
		local outside = flat(clampToArea(area, point) - point).Magnitude > 0.25
		local blocked = outside or isSpotBlocked(area, point, radius, height)
		if trapped and not blocked then
			return look * (1 - math.max(0, step - 1) / steps)
		elseif blocked and not trapped then
			return look * math.max(0, step - 1) / steps
		end
	end
	return if trapped then 0 else look
end

-- Destination de promenade atteignable en ligne droite, et hors de portée du joueur pour un monstre craintif ; nil si
-- aucune (il attend un peu).
local function pickWanderTarget(monster: Monster, player: Vector3?): Vector3?
	local def = monster.def
	local shy = def.behavior ~= "Wander"
	for _ = 1, WANDER_ATTEMPTS do
		local angle = rng:NextNumber(0, 2 * math.pi)
		local distance = rng:NextNumber(MonsterConfig.WANDER_DISTANCE.Min, MonsterConfig.WANDER_DISTANCE.Max)
		local target =
			clampToArea(monster.area, monster.position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * distance)
		if shy and player then
			local after = flat(target - player).Magnitude
			if
				after < def.detectRadius * SteerLogic.ALERT_EXIT
				and after < flat(monster.position - player).Magnitude
			then
				continue
			end
		end
		local travel = flat(target - monster.position)
		local length = travel.Magnitude
		if length > 2 and freeDistance(monster, math.atan2(travel.Z, travel.X), length) >= length * 0.6 then
			return target
		end
	end
	return nil
end

-- Point libre à l'opposé du joueur (± 60°, puis de plus en plus large si le décor gêne), à une distance tirée dans
-- escape.distance (moitié moins loin au besoin dans la seconde moitié des essais) ; nil si aucun (nouvel essai un peu plus tard).
local function findEscapeSpot(monster: Monster, from: Vector3, escape: EscapeDef, now: number): Vector3?
	local def = monster.def
	local area = monster.area
	local radius = monsterRadius(def) * monster.scale
	local height = def.hitbox.Y * monster.scale
	local away = flat(monster.position - from)
	local baseAngle = if away.Magnitude > 0.01 then math.atan2(away.Z, away.X) else rng:NextNumber(0, 2 * math.pi)
	for attempt = 1, ESCAPE_ATTEMPTS do
		local spread = math.pi / 3 * (1 + 2 * (attempt - 1) / (ESCAPE_ATTEMPTS - 1))
		local angle = baseAngle + rng:NextNumber(-spread, spread)
		local nearest = escape.distance.min * (if attempt > ESCAPE_ATTEMPTS / 2 then 0.5 else 1)
		local distance = rng:NextNumber(nearest, escape.distance.max)
		local spot = clampToArea(area, monster.position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * distance)
		-- jamais plus près du joueur qu'avant (angle élargi, ou point ramené au bord de l'île)
		if flat(spot - from).Magnitude >= away.Magnitude and canArriveAt(area, spot, radius, height) then
			return spot
		end
	end
	monster.nextEscapeAt = now + ESCAPE_RETRY_DELAY
	return nil
end

-- Méthode de fuite en cours, lue par les clients pour l'animation (écrite seulement quand elle change).
local function setEscapePose(monster: Monster, pose: string?)
	if monster.escapePose ~= pose then
		monster.escapePose = pose
		monster.model:SetAttribute(Constants.TARGET_ATTRIBUTES.ESCAPE, pose)
	end
end

local function settle(monster: Monster, escape: EscapeDef, now: number)
	monster.target = nil
	monster.idleUntil = now + rng:NextNumber(0.5, 1.5)
	monster.nextEscapeAt = now + escape.cooldown
end

local function turnToward(monster: Monster, direction: Vector3, dt: number)
	local desired = math.atan2(-direction.X, -direction.Z) -- l'avant du modèle regarde vers -Z
	local diff = (desired - monster.yaw + math.pi) % (2 * math.pi) - math.pi
	monster.yaw += diff * math.min(1, MonsterConfig.TURN_SPEED * dt)
end

-- Fuite Blink : téléportation (le client laisse des leurres au point de départ).
local function blink(monster: Monster, spot: Vector3, escape: EscapeDef, now: number)
	local root = monster.model.PrimaryPart
	if root then
		monster.model:SetAttribute(Constants.TARGET_ATTRIBUTES.BLINK_FROM, root.Position)
	end
	local travel = flat(spot - monster.position)
	monster.position = spot
	if travel.Magnitude > 0.01 then
		monster.yaw = math.atan2(-travel.X, -travel.Z) -- regarde dans la direction de la fuite
	end
	settle(monster, escape, now)
end

-- Fuite Arc : un pas du trajet. Compté en temps écoulé hors accroche : accroché en plein vol, le monstre reste en
-- l'air, et reprend son trajet s'il s'échappe.
local function stepArc(monster: Monster, arc: Arc, now: number, dt: number)
	local escape = arc.escape
	arc.elapsed += dt
	local alpha = math.min(1, arc.elapsed / escape.duration)
	monster.position = arc.from:Lerp(arc.to, EscapeLogic.travel(escape.pose, alpha))
	monster.height = escape.height * EscapeLogic.height(escape.pose, alpha)
	turnToward(monster, arc.to - arc.from, dt)
	if alpha >= 1 then
		monster.arc = nil
		monster.height = 0
		setEscapePose(monster, nil)
		settle(monster, escape, now)
	end
end

-- Fuite Run : direction et vitesse du moment (efforts, pauses, zigzags).
local function runEscape(monster: Monster, escape: EscapeDef, away: Vector3, now: number): (Vector3, number)
	local start = monster.runStart
	if start == nil then
		start = now
		monster.runStart = now
		monster.runIndex = -1
	end
	local factor, angle, active, index = EscapeLogic.run(escape, now - (start :: number))
	if index ~= monster.runIndex then
		monster.runIndex = index
		monster.runDirection = away
	end
	setEscapePose(monster, if active then escape.pose else nil)
	local direction = if escape.straight and active then monster.runDirection or away else away
	return CFrame.Angles(0, math.rad(angle), 0):VectorToWorldSpace(direction), monster.def.fleeSpeed * factor
end

-- Voulait avancer et n'a pas pu : après un court moment, il se faufile.
local function markStuck(monster: Monster, dt: number)
	monster.stuckFor += dt
	if monster.stuckFor >= STUCK_DELAY then
		monster.stuckFor = 0
		monster.squeezing = true
		monster.steerAt = 0
	end
end

-- Fait avancer un monstre d'un pas. Renvoie vrai s'il a bougé (pour ne répliquer que ce qui change).
local function stepMonster(monster: Monster, positions: { Vector3 }, now: number, dt: number): boolean
	if monster.model:GetAttribute(Constants.TARGET_ATTRIBUTES.IS_HOOKED) == true then
		return false -- accroché : immobile
	end
	local arc = monster.arc
	if arc then
		stepArc(monster, arc, now, dt) -- toujours mené à son terme (jamais arrêté en l'air)
		return true
	end
	local def = monster.def
	local player, distance = nearestPlayer(monster.position, positions)
	monster.distance = distance
	if distance > ACTIVE_RADIUS then
		setEscapePose(monster, nil)
		return false
	end
	local direction: Vector3? = nil
	local speed = def.walkSpeed

	local escape = EscapeConfig.get(def.id)
	monster.alert = player ~= nil and SteerLogic.isAlert(monster.alert, distance, def.detectRadius)
	local threatened = monster.alert
	local panicking = monster.panicUntil > now
	local fleeing = panicking or (threatened and def.behavior ~= "Wander")
	if fleeing and player and escape and escape.mode ~= "Run" and now >= monster.nextEscapeAt then
		local spot = findEscapeSpot(monster, player, escape, now)
		if spot then
			if escape.mode == "Blink" then
				blink(monster, spot, escape, now)
			else
				monster.arc = { escape = escape, from = monster.position, to = spot, elapsed = 0 }
				setEscapePose(monster, escape.pose)
			end
			return true
		end
	end

	local running = player ~= nil and (panicking or (def.behavior == "Flee" and threatened))
	if not running and monster.runStart then
		monster.runStart = nil
		setEscapePose(monster, nil)
	end
	local look = math.max(5, (if running then def.fleeSpeed else def.walkSpeed) * LOOK_TIME)
	if running and player then
		direction = flat(monster.position - player)
		speed = def.fleeSpeed
		monster.target = nil
	else
		local target = monster.target
		if target == nil and now >= monster.idleUntil then
			target = pickWanderTarget(monster, player)
			monster.target = target
			monster.steerAt = 0
			if target then
				monster.targetUntil = now + flat(target - monster.position).Magnitude / def.walkSpeed * 1.6 + 1
			else
				monster.idleUntil = now + rng:NextNumber(0.5, 1.5)
				markStuck(monster, STUCK_DELAY / 2) -- deux échecs de suite : il se faufile
			end
		end
		if target then
			local toTarget = flat(target - monster.position)
			if toTarget.Magnitude < 1 or now > monster.targetUntil then
				monster.target = nil
				monster.idleUntil = now + rng:NextNumber(MonsterConfig.IDLE_TIME.Min, MonsterConfig.IDLE_TIME.Max)
			else
				direction = toTarget
				look = math.min(look, toTarget.Magnitude)
			end
		end
	end

	if direction == nil or direction.Magnitude < 0.01 then
		monster.heading = nil
		monster.steerAt = 0
		return false
	end

	if
		monster.squeezing
		and not isSpotBlocked(
			monster.area,
			monster.position,
			monsterRadius(def) * monster.scale,
			def.hitbox.Y * monster.scale
		)
	then
		monster.squeezing = false -- sorti du recoin
	end

	-- Cap : choisi en regardant devant, puis gardé un instant (redécidé à chaque image, il hésiterait dans les coins).
	if now >= monster.avoidUntil then
		monster.avoid = nil
	end
	if now >= monster.steerAt then
		local desired = math.atan2(direction.Z, direction.X)
		local function lookFor(range: number, avoid: number?): number?
			return SteerLogic.choose(desired, monster.heading, avoid, range, function(angle)
				return freeDistance(monster, angle, range)
			end)
		end
		-- Recoin étroit : rien de dégagé au loin, il en sort à petits pas
		monster.heading = lookFor(look, monster.avoid) or lookFor(math.min(look, SHORT_LOOK), monster.avoid)
		monster.steerAt = now + STEER_INTERVAL
	end
	local heading = monster.heading
	if heading == nil then
		markStuck(monster, dt)
		-- Encerclé : il attend sur place, sans gesticuler, et cherche une autre destination
		if monster.target then
			monster.target = nil
			monster.idleUntil = now + STEER_INTERVAL
		end
		return false
	end
	local course = Vector3.new(math.cos(heading), 0, math.sin(heading))
	local unit = course
	if running and escape and escape.mode == "Run" then
		unit, speed = runEscape(monster, escape, course, now)
	end

	local radius = walkRadius(monster)
	local height = def.hitbox.Y * monster.scale
	local area = monster.area
	-- (déjà dans un obstacle, ex. décor modifié : on le laisse en sortir librement)
	local function canStep(position: Vector3): boolean
		return not isSpotBlocked(area, position, radius, height)
			or isSpotBlocked(area, monster.position, radius, height)
	end
	local nextPosition = clampToArea(area, monster.position + unit * speed * dt)
	if not canStep(nextPosition) and unit ~= course then
		-- Un zigzag ou une charge le mène dans le décor : il reprend le cap dégagé
		unit = course
		monster.runDirection = course
		nextPosition = clampToArea(area, monster.position + unit * speed * dt)
	end
	if not canStep(nextPosition) then
		monster.avoid = heading
		monster.avoidUntil = now + AVOID_TIME
		monster.steerAt = 0
		markStuck(monster, dt)
		return false
	end
	monster.stuckFor = 0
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
		monster.pending += dt
		local calm = monster.arc == nil and not monster.alert and monster.panicUntil <= now
		if calm and monster.distance > SLOW_DISTANCE and monster.pending < SLOW_INTERVAL then
			continue
		end
		local elapsed = monster.pending
		monster.pending = 0
		if stepMonster(monster, positions, now, elapsed) then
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

-- Monstres en fin de vie : retirés du jeu (l'île se repeuple seule), avec un éclat chez les joueurs proches.
local function expireMonsters()
	local now = os.clock()
	for index = #monsters, 1, -1 do
		local monster = monsters[index]
		local model = monster.model
		if now >= monster.expiresAt and model:GetAttribute(Constants.TARGET_ATTRIBUTES.IS_HOOKED) ~= true then
			removeMonster(monster)
			CollectionService:RemoveTag(model, Constants.TAGS.GRABBABLE) -- plus accrochable pendant l'éclat
			model:SetAttribute(Constants.VANISHING, true)
			task.delay(VANISH_DELAY, function()
				model:Destroy()
			end)
		end
	end
end

local function logOdds(area: Area)
	local odds = WeightedRandom.odds(area.candidates, weightIn(area))
	local lines = {}
	for index, def in area.candidates do
		table.insert(lines, `{def.displayName} {string.format("%.2f", odds[index] * 100)} %`)
	end
	print(
		`[MonsterService] {area.label} ({area.maxMonsters} max) : {if #lines > 0
			then table.concat(lines, ", ")
			else "aucun monstre"}`
	)
end

local function playersInArea(area: Area): number
	local count = 0
	for _, position in playerPositions() do
		if areaContains(area, position) then
			count += 1
		end
	end
	return count
end

local function runArea(area: Area)
	logOdds(area)
	if area.maxMonsters <= 0 or #area.candidates == 0 then
		return
	end
	-- Premier remplissage au rythme normal de la zone, puis au rythme de l'aire
	while countInArea(area) < area.maxMonsters do
		task.wait(area.zone.spawnInterval)
		spawnMonster(area)
	end
	local progress = 0
	while true do
		local waited = task.wait(math.min(1, area.spawnInterval))
		if countInArea(area) >= area.maxMonsters then
			progress = 0 -- le délai part de la capture, il ne s'accumule pas quand l'aire est pleine
			continue
		end
		progress += waited * (if area.perPlayer then math.max(1, playersInArea(area)) else 1)
		if progress >= area.spawnInterval then
			progress = 0
			spawnMonster(area)
		end
	end
end

-- Ancienne map : la zone entière (rectangle) est une seule aire, décor construit par ZoneBuilder.
local function legacyArea(zone: ZoneDef): Area
	collectObstacles(zone, ZoneBuilder.build(zone))
	local candidates = MonsterConfig.getZoneMonsters(zone.id)
	local weights: { [string]: number } = {}
	for _, def in candidates do
		weights[def.id] = def.spawnWeight
	end
	return {
		zone = zone,
		id = zone.id,
		label = zone.displayName,
		shape = "Rect",
		center = zone.center,
		halfX = zone.size.X / 2 - ZONE_MARGIN,
		halfZ = zone.size.Y / 2 - ZONE_MARGIN,
		radius = 0,
		extensions = {},
		maxMonsters = zone.maxMonsters,
		spawnInterval = zone.spawnInterval,
		perPlayer = false,
		requiredWave = nil,
		candidates = candidates,
		weights = weights,
		xpMultiplier = 1,
	}
end

-- Nouvelle map : une aire par île du monde. Tous les monstres de la zone vivent sur chaque île ; le palier de
-- l'île (SpawnConfig) fixe leur nombre, leurs chances et l'EXP.
local function worldAreas(zone: ZoneDef): { Area }
	local result: { Area } = {}
	for _, island in WorldAreas.get(zone) do
		local tier = SpawnConfig.TIERS[island.def.tier]
		if tier == nil then
			warn(`[MonsterService] {zone.id}/{island.id} : palier « {island.def.tier} » inconnu`)
			continue
		end
		local candidates = MonsterConfig.getZoneMonsters(zone.id)
		local area: Area = {
			zone = zone,
			id = island.id,
			label = `{zone.displayName} / {island.label}`,
			shape = "Disc",
			center = island.center,
			halfX = 0,
			halfZ = 0,
			radius = island.radius,
			extensions = island.extensions,
			maxMonsters = island.def.maxMonsters or tier.maxMonsters,
			spawnInterval = island.def.spawnInterval or zone.spawnInterval,
			perPlayer = island.def.spawnInterval ~= nil,
			requiredWave = if island.def.unlock then island.def.unlock.requiredWave else nil,
			candidates = candidates,
			weights = SpawnLogic.weights(candidates :: any, tier),
			xpMultiplier = tier.xpMultiplier,
		}
		table.insert(result, area)
	end
	local isleFolder = WorldAreas.getIslandFolder(zone)
	if isleFolder then
		local decor = OverlapParams.new()
		decor.FilterType = Enum.RaycastFilterType.Include
		-- Décor animé : rangé à part de l'île (tools/studio/apply_slim), mais toujours solide
		local world = isleFolder.Parent
		local live = world and world:FindFirstChild("Live")
		decor.FilterDescendantsInstances = if live then { isleFolder, live } else { isleFolder }
		decor.RespectCanCollide = true
		decor.MaxParts = 1 -- on veut seulement savoir s'il y a quelque chose
		local ground = RaycastParams.new()
		ground.FilterType = Enum.RaycastFilterType.Include
		ground.FilterDescendantsInstances = { isleFolder }
		ground.RespectCanCollide = true
		for _, area in result do
			area.decor = decor
			area.ground = ground
		end
		local islandCenters = {}
		for _, area in result do
			table.insert(islandCenters, area.center)
		end
		collectObstacles(zone, isleFolder, islandCenters)
	end
	return result
end

-- Aire de la zone de ce monstre où se trouve `position`, sinon la première de sa zone.
local function areaOf(def: MonsterDef, position: Vector3): Area?
	local fallback: Area? = nil
	for _, area in areas do
		if area.zone.id == def.zone then
			if areaContains(area, position) then
				return area
			end
			fallback = fallback or area
		end
	end
	return fallback
end

-- Point libre le plus proche de `wanted` (cercles de plus en plus larges), ou nil.
local function nearestFreeSpot(area: Area, wanted: Vector3, radius: number, height: number): Vector3?
	for ring = 0, 60, 3 do
		for step = 0, if ring == 0 then 0 else 11 do
			local angle = step / 12 * 2 * math.pi
			local spot = clampToArea(area, wanted + Vector3.new(math.cos(angle), 0, math.sin(angle)) * ring)
			if canArriveAt(area, spot, radius, height) then
				return spot
			end
		end
	end
	return nil
end

-- Menu Test (Studio) : fait apparaître ce monstre près du joueur, dans son aire (au bord de l'aire si le joueur
-- est ailleurs). Renvoie un message pour l'Output.
function MonsterService.debugSpawn(player: Player, def: MonsterDef, mutation: string?): string
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root == nil or not root:IsA("BasePart") then
		return `{def.id} : personnage introuvable`
	end
	local here = root.Position
	local area = areaOf(def, here)
	if area == nil then
		return `{def.id} : sa zone n'a aucune île ou aire de monstres dans cette map`
	end
	local inside = areaContains(area, here)
	local wanted = if inside then here + flat(root.CFrame.LookVector) * 12 else here
	local finalMutation = mutation or MutationLogic.roll(rng)
	local scale = MutationLogic.scaleFor(finalMutation, def.hitbox.Y)
	local radius = monsterRadius(def) * scale
	local spot = nearestFreeSpot(area, wanted, radius, def.hitbox.Y * scale)
	if spot == nil then
		return `{def.id} : aucun endroit libre assez grand par ici`
	end
	local monster = createMonster(def, area, spot, finalMutation)
	monster.idleUntil = os.clock() + 3 -- laisse le temps de le viser
	return if inside then `{def.id} apparu devant le joueur` else `{def.id} apparu au bord de « {area.label} »`
end

-- Monstres présents en ce moment, en lecture seule (flair des familiers).
export type Present = { model: Model, position: Vector3, def: MonsterDef, requiredWave: number? }

function MonsterService.getPresent(): { Present }
	local result: { Present } = {}
	for _, monster in monsters do
		table.insert(result, {
			model = monster.model,
			position = monster.position,
			def = monster.def,
			requiredWave = monster.area.requiredWave,
		})
	end
	return result
end

-- Aires actives (menu Test : affichage des zones d'apparition, téléportation sur une île).
function MonsterService.getAreas(): {
	{
		zoneId: string,
		id: string,
		label: string,
		center: Vector3,
		radius: number,
		shape: string,
		size: Vector2,
		extensions: { SpawnShape.Rect },
	}
}
	local result = {}
	for _, area in areas do
		table.insert(result, {
			zoneId = area.zone.id,
			id = area.id,
			label = area.label,
			center = area.center,
			radius = area.radius,
			shape = area.shape,
			size = Vector2.new(area.halfX * 2, area.halfZ * 2),
			extensions = area.extensions,
		})
	end
	return result
end

function MonsterService.init()
	local folder = Instance.new("Folder")
	folder.Name = "Monsters"
	folder.Parent = Workspace
	monstersFolder = folder
end

function MonsterService.start()
	-- Maillages texturés : quelques secondes, attendues avant la première apparition (voir plus bas).
	task.spawn(MonsterMeshBuilder.preload)
	NexusFxBuilder.preload()
	CaptureService.Captured:Connect(onCaptured)
	RunService.Heartbeat:Connect(onHeartbeat)
	task.spawn(function()
		while true do
			task.wait(1)
			expireMonsters()
		end
	end)
	-- Hors de start() : la mesure des îles attend entre deux îles, les autres services démarrent sans attendre.
	task.spawn(function()
		if MapMode.isNewMap() then
			-- Les anciennes zones occupent l'emplacement du hub : seuls les mondes déjà décrits (ZoneConfig.world)
			-- ont des monstres, sur leurs îles.
			for _, zone in ZoneConfig.getOrdered() do
				if zone.world then
					for _, area in worldAreas(zone) do
						table.insert(areas, area)
					end
				end
			end
		else
			for _, zone in ZoneConfig.getOrdered() do
				table.insert(areas, legacyArea(zone))
			end
		end
		MonsterMeshBuilder.waitUntilLoaded(MESH_LOAD_TIMEOUT) -- sinon les premiers monstres resteraient en blocs
		for _, area in areas do
			task.spawn(runArea, area)
		end
	end)
end

return MonsterService
