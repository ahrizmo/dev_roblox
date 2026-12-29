--!strict
-- ParkourService : parcours d'obstacles entre le hub et les mondes (nouvelle map, remplacent les ponts).
-- - Un parcours = des volumes invisibles posés dans la map (tag ParkourCheckpoint ; attributs WorldId et Index, de 0 =
--   départ au plus grand = arrivée), construits par tools/studio/build_parkour.luau.
-- - La position du joueur est vérifiée ici, sans aucun remote : checkpoints validés dans l'ordre (ParkourLogic).
-- - Première arrivée : enregistrée (parkoursDone), prime unique en pièces, portail du monde débloqué dans le hub.
-- - Zone pas encore débloquée : on peut s'y promener, mais rien n'est validé ni versé.
-- - Monde sans zone (ZoneConfig.PREVIEW_PARKOURS) : checkpoints seulement ; une fois arrivé, une chute ramène à l'arrivée.
-- - Une chute dans le vide ramène au dernier checkpoint (LobbyService demande le point de retour).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local MapMode = require(script.Parent.Parent.World.MapMode)
local ParkourLogic = require(ReplicatedStorage.Shared.Modules.ParkourLogic)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local TelemetryService = require(script.Parent.TelemetryService)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)
local ZoneService = require(script.Parent.ZoneService)

local CHECK_INTERVAL = 0.1 -- un sprinteur traverse un checkpoint de 10 studs en 0,4 s
local CORRIDOR_HALF_WIDTH = 40 -- au-delà, le joueur a quitté le parcours : son avancée est oubliée
local LOCKED_NOTICE_COOLDOWN = 10 -- s
local CORRIDOR_MARGIN = 12 -- avant le départ et après l'arrivée

type Course = {
	id: string, -- zone, ou dossier du monde s'il n'a pas encore de zone
	displayName: string,
	zone: ZoneConfig.ZoneDef?, -- nil = aperçu : ni prime ni sauvegarde
	reward: number,
	volumes: { [number]: BasePart }, -- par Index
	finish: number,
	frame: CFrame, -- au départ, tourné vers l'arrivée
	length: number,
}
type Run = { course: Course, checkpoint: number }

local ParkourService = {}

local courses: { [string]: Course } = {} -- par Course.id
local runs: { [Player]: Run } = {}
local arrived: { [Player]: Course } = {} -- aperçu terminé : point de retour jusqu'au passage par le hub
local lastLockedNotice: { [Player]: number } = {}
local progressEvent: RemoteEvent

local function collectCourse(folder: string, id: string, displayName: string, zone: ZoneConfig.ZoneDef?, reward: number)
	local volumes: { [number]: BasePart } = {}
	local finish = 0
	for _, part in CollectionService:GetTagged(Constants.TAGS.PARKOUR_CHECKPOINT) do
		local index = part:GetAttribute("Index")
		if part:IsA("BasePart") and part:GetAttribute("WorldId") == folder and typeof(index) == "number" then
			volumes[index] = part
			finish = math.max(finish, index)
		end
	end
	local complete = finish >= 1
	for index = 0, finish do
		complete = complete and volumes[index] ~= nil
	end
	if not complete then
		-- Le portail reste alors ouvert (isPortalOpen) : un parcours absent ne doit enfermer personne
		warn(`[ParkourService] {id} : parcours absent ou incomplet dans la map, portail laissé ouvert`)
		return
	end
	local from, to = volumes[0].Position, volumes[finish].Position
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	courses[id] = {
		id = id,
		displayName = displayName,
		zone = zone,
		reward = reward,
		volumes = volumes,
		finish = finish,
		frame = CFrame.lookAt(from, from + flat),
		length = flat.Magnitude,
	}
	print(`[ParkourService] {displayName} : parcours prêt ({finish - 1} checkpoints)`)
end

local function collectCourses()
	for _, zone in ZoneConfig.getOrdered() do
		local world = zone.world
		if world and world.parkour then
			collectCourse(world.folder, zone.id, zone.displayName, zone, world.parkour.reward)
		end
	end
	for _, preview in ZoneConfig.PREVIEW_PARKOURS do
		collectCourse(preview.folder, preview.folder, preview.displayName, nil, 0)
	end
end

local function isInside(part: BasePart, position: Vector3): boolean
	local offset = part.CFrame:PointToObjectSpace(position)
	local half = part.Size / 2
	return math.abs(offset.X) <= half.X and math.abs(offset.Y) <= half.Y and math.abs(offset.Z) <= half.Z
end

-- Dans le couloir du parcours, à n'importe quelle hauteur (une chute en fait partie).
local function isInCorridor(course: Course, position: Vector3): boolean
	local offset = course.frame:PointToObjectSpace(position)
	return math.abs(offset.X) <= CORRIDOR_HALF_WIDTH
		and offset.Z <= CORRIDOR_MARGIN
		and offset.Z >= -course.length - CORRIDOR_MARGIN
end

local function complete(player: Player, course: Course)
	if course.zone == nil then
		arrived[player] = course
		progressEvent:FireClient(
			player,
			"Notice",
			`:finish: Parkour complete! Welcome to {course.displayName}. This world opens soon.`,
			"ParkourDone"
		)
		return
	end
	local data = DataService.get(player)
	if data == nil or data.parkoursDone[course.id] ~= nil then
		return
	end
	data.parkoursDone[course.id] = os.time()
	if course.id == ZoneConfig.DEFAULT_ZONE then
		TelemetryService.minute(player, "ParkourDone")
	end
	DataService.markDirty(player)
	CurrencyService.add(player, course.reward, `Parkour_{course.id}`, `Parkour: {course.displayName}`)
	ZoneService.refresh(player) -- portail affiché ouvert côté client
	progressEvent:FireClient(
		player,
		"Notice",
		`:finish: Parkour complete! +{course.reward} Coins · "{course.displayName}" portal unlocked in the hub`,
		"ParkourDone"
	)
	print(`[ParkourService] {player.Name} a terminé le parcours {course.id}`)
end

-- Au départ d'un parcours dont la zone est verrouillée : explique pourquoi il ne compte pas.
local function noticeLocked(player: Player, course: Course, position: Vector3)
	local now = os.clock()
	if
		not isInside(course.volumes[0], position)
		or now - (lastLockedNotice[player] or -math.huge) < LOCKED_NOTICE_COOLDOWN
	then
		return
	end
	lastLockedNotice[player] = now
	local name = course.displayName
	progressEvent:FireClient(
		player,
		"Notice",
		`:lock: Unlock {name} first with the button at the entrance: this parkour doesn't count yet.`,
		"Denied"
	)
end

local function updateRun(player: Player, course: Course, position: Vector3)
	local run = runs[player]
	for index, volume in course.volumes do
		if not isInside(volume, position) then
			continue
		end
		local current = if run then run.checkpoint else nil
		local reached, step = ParkourLogic.advance(current, index, course.finish)
		if step == "Finish" then
			runs[player] = nil
			complete(player, course)
		elseif reached ~= nil and step ~= "Skipped" then
			runs[player] = { course = course, checkpoint = reached }
			if step == "Start" and course.id == ZoneConfig.DEFAULT_ZONE then
				TelemetryService.minute(player, "ParkourStarted")
			end
			if step == "Checkpoint" then
				progressEvent:FireClient(
					player,
					"Notice",
					`:flag: Checkpoint {reached}/{course.finish - 1}`,
					"Checkpoint"
				)
			end
		end
		return
	end
end

local function checkPlayer(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	-- Profil pas encore chargé : rien n'est validé, sinon une arrivée pourrait être perdue
	if root == nil or not root:IsA("BasePart") or DataService.get(player) == nil then
		return
	end
	local position = root.Position
	local run = runs[player]
	if run and not isInCorridor(run.course, position) then
		runs[player] = nil
	end
	if arrived[player] and MapMode.isInSafeZone(position) then
		arrived[player] = nil
	end
	for _, course in courses do
		if isInCorridor(course, position) then
			if course.zone == nil or ZoneService.isUnlocked(player, course.id) then
				updateRun(player, course, position)
			else
				noticeLocked(player, course, position)
			end
			return
		end
	end
end

-- Point de retour après une chute : sol du dernier checkpoint et direction à suivre ; nil hors d'un parcours.
function ParkourService.getRespawn(player: Player): (Vector3?, Vector3)
	local run = runs[player]
	local course = if run then run.course else arrived[player]
	if course == nil then
		return nil, Vector3.zero
	end
	local volume = course.volumes[if run then run.checkpoint else course.finish]
	local ground = volume.Position - Vector3.new(0, volume.Size.Y / 2, 0)
	return ground, ground + course.frame.LookVector * 10
end

-- Le joueur est-il sur un parcours (ou dans le vide autour) ? Les montures y sont interdites.
function ParkourService.isOnCourse(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return false
	end
	for _, course in courses do
		if isInCorridor(course, root.Position) then
			return true
		end
	end
	return false
end

-- Le portail du hub vers ce monde est-il ouvert à ce joueur ? (parcours terminé une fois, ou monde sans parcours)
function ParkourService.isPortalOpen(player: Player, zoneId: string): boolean
	if courses[zoneId] == nil then
		return true
	end
	local data = DataService.get(player)
	return data ~= nil and data.parkoursDone[zoneId] ~= nil
end

-- Sol du départ d'un parcours, tourné vers le monde (borne de déblocage), ou nil
function ParkourService.getStart(zoneId: string): CFrame?
	local course = courses[zoneId]
	return if course then course.frame - Vector3.new(0, course.volumes[0].Size.Y / 2, 0) else nil
end

-- Repère du tutoriel : départ du parcours, tant qu'il n'est ni terminé ni commencé
function ParkourService.getGuidePoint(player: Player, zoneId: string): Vector3?
	local course = courses[zoneId]
	if course == nil or ParkourService.isPortalOpen(player, zoneId) or ParkourService.isOnCourse(player) then
		return nil
	end
	return course.volumes[0].Position
end

function ParkourService.init()
	progressEvent = Remotes.getEvent("ProgressEvent")
	if MapMode.isNewMap() then
		collectCourses()
	end
end

function ParkourService.start()
	Players.PlayerRemoving:Connect(function(player)
		runs[player] = nil
		arrived[player] = nil
		lastLockedNotice[player] = nil
	end)
	if next(courses) == nil then
		return
	end
	task.spawn(function()
		while true do
			task.wait(CHECK_INTERVAL)
			for _, player in Players:GetPlayers() do
				checkPlayer(player)
			end
		end
	end)
end

return ParkourService
