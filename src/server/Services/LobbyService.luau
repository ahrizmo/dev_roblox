--!strict
-- LobbyService : le camp des chasseurs (lobby de spawn).
-- - Construit le camp (LobbyBuilder) : les joueurs y apparaissent (SpawnLocation).
-- - Portails : voyage vers une zone (débloquée ; sinon le portail propose le déblocage), retour au camp.
--   Tout est décidé ici, à partir des ProximityPrompt déclenchés côté serveur (aucun remote client).
-- - Zone sûre : attribut InLobby (écrit par le serveur), grappin rangé ; GrappleService refuse les tirs.
-- - Tableau des meilleurs du serveur (captures totales, meilleure série), mis à jour régulièrement.
--   Nouvelle map : les panneaux tagués LeaderboardPanel (monument des Classements) sont remplis de la même façon.
-- - Nouvelle map : l'arche d'un monde décrit par ZoneConfig.world reçoit un prompt « Voyager » (arrivée sur la dalle
--   WorldEntry du monde) et son portail WorldReturnPortal un prompt « Retour au hub » (arrivée au spawn du hub).
--   Les arches des mondes pas encore jouables reçoivent un prompt « Bientôt » (simple notification, aucun voyage).
--   Un monde relié par un parcours (ZoneConfig.world.parkour) n'ouvre son portail qu'une fois ce parcours terminé.
-- - Nouvelle map : chute dans le vide (sous VOID_RESCUE_Y) -> dernier checkpoint du parcours en cours, sinon retour sur la dalle d'entrée du dernier monde visité,
--   ou au spawn du hub, avant que Roblox ne détruise le personnage (FallenPartsDestroyHeight = -300, default.project.json).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Constants = require(ReplicatedStorage.Shared.Constants)
local DataService = require(script.Parent.DataService)
local GrappleConfig = require(ReplicatedStorage.Shared.Config.GrappleConfig)
local LeaderboardConfig = require(ReplicatedStorage.Shared.Config.LeaderboardConfig)
local LeaderboardService = require(script.Parent.LeaderboardService)
local LobbyBuilder = require(script.Parent.Parent.World.LobbyBuilder)
local LobbyConfig = require(ReplicatedStorage.Shared.Config.LobbyConfig)
local MapMode = require(script.Parent.Parent.World.MapMode)
local ParkourService = require(script.Parent.ParkourService)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SecurityService = require(script.Parent.SecurityService)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)
local ZoneService = require(script.Parent.ZoneService)
local ZoneUnlockButton = require(script.Parent.Parent.World.ZoneUnlockButton)

local SAFE_CHECK_INTERVAL = 0.3
-- Sous cette hauteur, le joueur est tombé dans le vide : plus bas que tout sol où l'on marche (champ de bataille
-- à 0.2) et que le dessous des îles (~ -45), bien plus haut que FallenPartsDestroyHeight (-300) : le client, qui
-- simule son personnage, a le temps de recevoir le sauvetage malgré la latence.
-- Fond solide de la mer de lave du volcan à -47 : debout dessus, le centre du corps est vers -43. Rester au-dessus de ça.
local VOID_RESCUE_Y = -42
local WORLD_BOUNDS_MARGIN = 10

local LobbyService = {}

local lastTravel: { [Player]: number } = {}
local lastSoonNotice: { [Player]: number } = {}
local SOON_NOTICE_COOLDOWN = 2
local hubLimiter = RateLimiter.new(1, 3) -- bouton « Hub »
-- Dernier monde où le joueur se trouvait (remis à zéro dans le hub) : point de retour après une chute.
local lastWorld: { [Player]: ZoneConfig.ZoneDef } = {}
-- Emprise des mondes de la nouvelle map : boîte orientée du modèle Island (îles et ponts entre îles).
type WorldBounds = { zone: ZoneConfig.ZoneDef, frame: CFrame, halfSize: Vector3 }
local worldBounds: { WorldBounds } = {}
-- Joueurs ayant voyagé par un portail du hub depuis leur arrivée (tutoriel guidé)
local portalUsers: { [Player]: boolean } = {}
local progressEvent: RemoteEvent
local board: LobbyBuilder.Leaderboard? = nil

local function getRoot(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function canTravel(player: Player): boolean
	if player:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) == true then
		return false -- pas de voyage en plein mini-jeu
	end
	local now = os.clock()
	if now - (lastTravel[player] or -math.huge) < LobbyConfig.TRAVEL_COOLDOWN then
		return false
	end
	lastTravel[player] = now
	return true
end

local function teleport(player: Player, position: Vector3, lookAt: Vector3)
	local character = player.Character
	local root = getRoot(player)
	if character == nil or root == nil then
		return
	end
	local target = position + Vector3.new(0, 3, 0)
	SecurityService.allowTeleport(player, target)
	root.AssemblyLinearVelocity = Vector3.zero
	character:PivotTo(CFrame.lookAt(target, Vector3.new(lookAt.X, target.Y, lookAt.Z)))
end

local PORTAL_REACH = 20 -- distance max au portail déclenché (portée du prompt + tolérance de latence)

-- Zone dont le monde (nouvelle map) porte cet identifiant (attribut WorldId des repères de la map), ou nil.
local function zoneForWorld(worldId: unknown): ZoneConfig.ZoneDef?
	if typeof(worldId) ~= "string" then
		return nil
	end
	for _, zone in ZoneConfig.ZONES do
		local world = zone.world
		if world and world.folder == worldId then
			return zone
		end
	end
	return nil
end

-- Repère tagué d'un monde (WorldEntry, WorldReturnPortal) dans la nouvelle map, ou nil.
local function findWorldMarker(tag: string, zone: ZoneConfig.ZoneDef): BasePart?
	local world = zone.world
	if world == nil then
		return nil
	end
	for _, marker in CollectionService:GetTagged(tag) do
		if marker:IsA("BasePart") and marker:GetAttribute("WorldId") == world.folder then
			return marker
		end
	end
	return nil
end

-- Arrivée dans une zone : dalle d'entrée du monde (nouvelle map) ou bord de la zone côté camp (ancienne map).
-- Renvoie le point au sol et le point vers lequel le joueur regarde, ou nil si le monde n'a pas d'entrée.
local function zoneArrival(zone: ZoneConfig.ZoneDef): (Vector3?, Vector3)
	if not MapMode.isNewMap() then
		return (LobbyConfig.getZoneEntry(zone)), zone.center
	end
	local pad = findWorldMarker(Constants.TAGS.WORLD_ENTRY, zone)
	if pad == nil then
		return nil, Vector3.zero
	end
	local ground = pad.Position + Vector3.new(0, pad.Size.Y / 2, 0)
	-- Regarder vers le centre du monde (attribut Center du dossier du monde), sinon vers l'avant de la dalle
	local worldFolder = pad.Parent
	local center = worldFolder and worldFolder:GetAttribute("Center")
	return ground, if typeof(center) == "Vector3" then center else ground + pad.CFrame.LookVector * 10
end

-- Spawn du hub de la nouvelle map (premier SpawnLocation actif de Workspace.Map), ou nil.
local function hubSpawn(): SpawnLocation?
	local mapFolder = MapMode.getMapFolder()
	if mapFolder == nil then
		return nil
	end
	for _, instance in mapFolder:GetDescendants() do
		if instance:IsA("SpawnLocation") and instance.Enabled then
			return instance
		end
	end
	return nil
end

local function travelToZone(player: Player, zoneId: unknown, portal: Instance?)
	if typeof(zoneId) ~= "string" then
		return
	end
	local zone = ZoneConfig.get(zoneId)
	local root = getRoot(player)
	-- Le joueur doit être près du portail qu'il a déclenché (pas seulement dans le camp).
	-- Le prompt est porté par la surface du portail ou par un Attachment posé dessus (nouvelle map).
	local portalPosition = if portal == nil
		then nil
		elseif portal:IsA("BasePart") then portal.Position
		elseif portal:IsA("Attachment") then portal.WorldPosition
		else nil
	if root == nil or portalPosition == nil or (root.Position - portalPosition).Magnitude > PORTAL_REACH then
		return
	end
	-- Le prompt n'est déclenchable que de près, mais on revérifie : le joueur doit être dans le camp (ou le hub)
	if zone == nil or root == nil or not MapMode.isInSafeZone(root.Position) then
		return
	end
	local arrival, lookAt = zoneArrival(zone)
	if arrival == nil or not canTravel(player) then
		return
	end
	-- Zone verrouillée : le portail tente le déblocage (mêmes conditions que le panneau de la zone).
	-- Avant le parcours : celui d'une zone verrouillée ne compte pas (ParkourService), il faut pouvoir l'ouvrir d'abord.
	if not ZoneService.tryUnlock(player, zone) then
		return
	end
	if not ParkourService.isPortalOpen(player, zone.id) then
		progressEvent:FireClient(
			player,
			"Notice",
			`:lock: Finish the parkour to {zone.displayName} to unlock this portal.`,
			"Denied"
		)
		return
	end
	teleport(player, arrival, lookAt)
	portalUsers[player] = true
	progressEvent:FireClient(player, "Traveled")
end

-- Téléporte au spawn du hub (nouvelle map). Rien si le voyage est refusé (délai entre deux voyages, capture).
local function sendToHub(player: Player)
	local spawn = hubSpawn()
	if spawn == nil or not canTravel(player) then
		return
	end
	local ground = spawn.Position + Vector3.new(0, spawn.Size.Y / 2, 0)
	teleport(player, ground, ground + spawn.CFrame.LookVector * 10)
	progressEvent:FireClient(player, "Traveled")
end

-- Bouton « Hub » du HUD : possible de partout, sauf pendant une capture (aucun argument lu).
-- Une partie en cours continue, comme quand on s'éloigne de sa base à pied.
local function onReturnToHub(player: Player)
	if not hubLimiter:allow(player) then
		return
	end
	if player:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) == true then
		progressEvent:FireClient(player, "Notice", "Finish your capture first.", "Denied")
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 then
		return
	end
	sendToHub(player)
end

-- Nouvelle map : retour au spawn du hub depuis un portail de retour (WorldReturnPortal) d'un monde.
local function returnToHub(player: Player, root: BasePart)
	local nearPortal = false
	for _, portal in CollectionService:GetTagged(Constants.TAGS.WORLD_RETURN_PORTAL) do
		if portal:IsA("BasePart") and (root.Position - portal.Position).Magnitude < PORTAL_REACH then
			nearPortal = true
			break
		end
	end
	if nearPortal then
		sendToHub(player)
	end
end

local function returnToCamp(player: Player)
	local root = getRoot(player)
	if root == nil or MapMode.isInSafeZone(root.Position) then
		return
	end
	if MapMode.isNewMap() then
		returnToHub(player, root)
		return
	end
	if not canTravel(player) then
		return
	end
	-- Le joueur doit être près d'un portail de retour (prompt de portée limitée, revérifié ici)
	local nearPortal = false
	for _, zone in ZoneConfig.ZONES do
		local _, portal = LobbyConfig.getZoneEntry(zone)
		if (root.Position - portal).Magnitude < PORTAL_REACH then
			nearPortal = true
			break
		end
	end
	if not nearPortal then
		return
	end
	local spawnPoint = LobbyConfig.CENTER + LobbyConfig.SPAWN_OFFSET
	teleport(player, spawnPoint, LobbyConfig.CENTER - Vector3.new(0, 0, LobbyConfig.RADIUS))
	progressEvent:FireClient(player, "Traveled")
end

-- Borne à l'entrée d'un parcours : mêmes conditions et même prix que le portail (ZoneService décide)
local function unlockFromButton(player: Player, prompt: ProximityPrompt)
	local zoneId = prompt:GetAttribute(Constants.TARGET_ATTRIBUTES.ZONE_ID)
	local zone = if typeof(zoneId) == "string" then ZoneConfig.get(zoneId) else nil
	local root = getRoot(player)
	local button = prompt.Parent
	if zone == nil or root == nil or button == nil or not button:IsA("BasePart") then
		return
	end
	if (root.Position - button.Position).Magnitude <= PORTAL_REACH then
		ZoneService.tryUnlock(player, zone)
	end
end

local function onPromptTriggered(prompt: ProximityPrompt, player: Player)
	local action = prompt:GetAttribute(Constants.LOBBY_ACTION)
	if action == "Portal" then
		travelToZone(player, prompt:GetAttribute(Constants.TARGET_ATTRIBUTES.ZONE_ID), prompt.Parent)
	elseif action == "Unlock" then
		unlockFromButton(player, prompt)
	elseif action == "Return" then
		returnToCamp(player)
	elseif action == "Soon" then
		-- Monde ou lieu pas encore jouable : simple notification (nom lu sur le prompt posé dans la map, jamais un texte du client)
		local now = os.clock()
		if now - (lastSoonNotice[player] or -math.huge) < SOON_NOTICE_COOLDOWN then
			return
		end
		lastSoonNotice[player] = now
		local name = prompt.ObjectText
		progressEvent:FireClient(player, "Notice", `:warning: {name}: coming soon!`, "Denied")
	end
	-- "Gacha", "Bestiary", "Shop" : ouvrent seulement une fenêtre côté client (rien à faire ici)
end

local function addPrompt(part: Instance, action: string, actionText: string, objectText: string): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 11
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute(Constants.LOBBY_ACTION, action)
	prompt.Parent = part
	return prompt
end

-- Nouvelle map : invite sur chaque comptoir de boutique (tag ShopCounter). Elle ouvre une fenêtre côté client
-- (LobbyController) ; tout achat passe ensuite par les remotes vérifiés des services concernés.
-- Une borne de déblocage devant chaque parcours dont le monde s'achète (la Forêt est ouverte dès le départ)
local function setupUnlockButtons()
	local mapFolder = MapMode.getMapFolder()
	for _, zone in ZoneConfig.getOrdered() do
		local start = ParkourService.getStart(zone.id)
		if mapFolder == nil or start == nil or zone.unlock == nil then
			continue
		end
		local model, button = ZoneUnlockButton.build(start, zone.id)
		model:SetAttribute(Constants.TARGET_ATTRIBUTES.ZONE_ID, zone.id)
		local prompt = addPrompt(button, "Unlock", "Unlock", zone.displayName)
		prompt:SetAttribute(Constants.TARGET_ATTRIBUTES.ZONE_ID, zone.id)
		model.Parent = mapFolder
		CollectionService:AddTag(model, Constants.TAGS.ZONE_UNLOCK_BUTTON)
	end
end

local function setupShopCounter(counter: Instance)
	if not counter:IsA("BasePart") or counter:FindFirstChild("ShopPrompt") then
		return
	end
	local shopId, wing = counter:GetAttribute("ShopId"), counter:GetAttribute("Wing")
	local info = LobbyConfig.getShopCounter(shopId, wing)
	if info == nil then
		warn(`[LobbyService] Comptoir sans boutique connue : {counter:GetFullName()}`)
		return
	end
	local prompt = addPrompt(counter, "Shop", info.actionText, info.objectText)
	prompt.Name = "ShopPrompt"
	prompt.HoldDuration = 0
	prompt:SetAttribute("ShopId", shopId)
	if wing ~= nil then
		prompt:SetAttribute("Wing", wing)
	end
end

-- Repère provisoire (fonctionnel, pas esthétique) au-dessus d'un portail de retour : texte et lumière visibles de loin.
local function addReturnMarker(portal: BasePart)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(120, 220, 255)
	light.Range = 14
	light.Brightness = 2
	light.Parent = portal

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "ReturnMarker"
	billboard.Size = UDim2.fromOffset(200, 50)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 6, 0)
	billboard.MaxDistance = 150
	billboard.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = ":back: Return to hub"
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(160, 235, 255)
	label.TextStrokeTransparency = 0.2
	label.FontFace = Font.fromName("BuilderSans", Enum.FontWeight.Bold)
	CollectionService:AddTag(label, Constants.TAGS.ICON_TEXT)
	label.Parent = billboard
	billboard.Parent = portal
end

-- Nouvelle map : prompts des arches du hub et des portails de retour, pour les mondes décrits par ZoneConfig.world.
-- Les autres arches reçoivent un prompt « Bientôt » (mondes pas encore jouables).
local function setupWorldPortals()
	for _, membrane in CollectionService:GetTagged(Constants.TAGS.PORTAL_MEMBRANE) do
		local arch = membrane.Parent
		local zone = if arch then zoneForWorld(arch:GetAttribute("WorldId")) else nil
		if zone and membrane:IsA("BasePart") then
			-- ZoneId + tag LobbyPortal : LobbyController affiche « Voyager » ou « Débloquer » selon la sauvegarde
			membrane:SetAttribute(Constants.TARGET_ATTRIBUTES.ZONE_ID, zone.id)
			-- Prompt à hauteur de joueur (le centre de la membrane est à ~12 studs du sol, hors de portée)
			local anchor = Instance.new("Attachment")
			anchor.Name = "PortalPromptAnchor"
			anchor.Position = Vector3.new(0, -membrane.Size.Y / 2 + 3, 0)
			anchor.Parent = membrane
			local prompt = addPrompt(anchor, "Portal", "Travel", zone.displayName)
			prompt:SetAttribute(Constants.TARGET_ATTRIBUTES.ZONE_ID, zone.id) -- lu par onPromptTriggered
			CollectionService:AddTag(membrane, Constants.TAGS.LOBBY_PORTAL)
		elseif arch and membrane:IsA("BasePart") then
			local anchor = Instance.new("Attachment")
			anchor.Name = "PortalPromptAnchor"
			anchor.Position = Vector3.new(0, -membrane.Size.Y / 2 + 3, 0)
			anchor.Parent = membrane
			local displayName = arch:GetAttribute("DisplayName")
			addPrompt(anchor, "Soon", "Coming soon", if typeof(displayName) == "string" then displayName else "World")
		end
	end
	for _, portal in CollectionService:GetTagged(Constants.TAGS.WORLD_RETURN_PORTAL) do
		if portal:IsA("BasePart") and zoneForWorld(portal:GetAttribute("WorldId")) then
			addPrompt(portal, "Return", "Return to hub", "Portal")
			addReturnMarker(portal)
		end
	end
	-- Emprise de chaque monde décrit, pour savoir où renvoyer un joueur tombé dans le vide
	local mapFolder = MapMode.getMapFolder()
	local worlds = mapFolder and mapFolder:FindFirstChild("Worlds")
	for _, zone in ZoneConfig.getOrdered() do
		local world = zone.world
		local folder = if world and worlds then worlds:FindFirstChild(world.folder) else nil
		local island = folder and folder:FindFirstChild("Island")
		if island and island:IsA("Model") then
			-- Une emprise par île (Isle_ / Islet_) : la boîte d'un monde entier déborderait sur le monde voisin
			local isles: { Model } = {}
			for _, child in island:GetChildren() do
				if child:IsA("Model") and string.match(child.Name, "^Isle") then
					table.insert(isles, child)
				end
			end
			for _, isle in if #isles > 0 then isles else { island } do
				local frame, size = isle:GetBoundingBox()
				table.insert(worldBounds, { zone = zone, frame = frame, halfSize = size / 2 })
			end
		end
	end
end

-- Monde (nouvelle map) dont l'emprise contient cette position (à l'horizontale), ou nil.
-- Si deux emprises se chevauchent, on garde celle dont on est le plus au centre.
local function worldAt(position: Vector3): ZoneConfig.ZoneDef?
	local best: ZoneConfig.ZoneDef? = nil
	local bestRatio = 1
	for _, bounds in worldBounds do
		local localPosition = bounds.frame:PointToObjectSpace(position)
		local ratio = math.max(
			math.abs(localPosition.X) / (bounds.halfSize.X + WORLD_BOUNDS_MARGIN),
			math.abs(localPosition.Z) / (bounds.halfSize.Z + WORLD_BOUNDS_MARGIN)
		)
		if ratio <= bestRatio then
			best, bestRatio = bounds.zone, ratio
		end
	end
	return best
end

-- Chute dans le vide : retour sur la dalle d'entrée du dernier monde visité, sinon au spawn du hub.
-- Aucune limite de voyage ici (c'est un sauvetage), mais jamais pendant une capture (le joueur est immobilisé).
local function rescueFromVoid(player: Player)
	if player:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) == true then
		return
	end
	local checkpoint, ahead = ParkourService.getRespawn(player)
	if checkpoint then
		teleport(player, checkpoint, ahead)
		return
	end
	local zone = lastWorld[player]
	if zone then
		local arrival, lookAt = zoneArrival(zone)
		if arrival then
			teleport(player, arrival, lookAt)
			progressEvent:FireClient(
				player,
				"Notice",
				`Fell into the void: back to the entrance of {zone.displayName}.`
			)
			return
		end
	end
	local spawn = hubSpawn()
	if spawn then
		local ground = spawn.Position + Vector3.new(0, spawn.Size.Y / 2, 0)
		teleport(player, ground, ground + spawn.CFrame.LookVector * 10)
		progressEvent:FireClient(player, "Notice", "Fell into the void: back to the hub.")
	end
end

-- Chute dans le vide, vérifiée à chaque frame : en chute libre, un personnage descend de plus de 50 studs en 0,3 s
-- et passerait sous FallenPartsDestroyHeight entre deux vérifications plus espacées.
local function checkVoid()
	for _, player in Players:GetPlayers() do
		local root = getRoot(player)
		if root and root.Position.Y < VOID_RESCUE_Y then
			rescueFromVoid(player)
		end
	end
end

-- Zone sûre : attribut InLobby + grappin rangé dans le sac tant que le joueur est dans le camp.
local function updateSafeZone()
	for _, player in Players:GetPlayers() do
		local root = getRoot(player)
		local inside = root ~= nil and MapMode.isInSafeZone(root.Position)
		if root and #worldBounds > 0 and root.Position.Y >= VOID_RESCUE_Y then
			if inside then
				lastWorld[player] = nil
			else
				lastWorld[player] = worldAt(root.Position) or lastWorld[player]
			end
		end
		if player:GetAttribute(Constants.ATTRIBUTES.IN_LOBBY) ~= inside then
			player:SetAttribute(Constants.ATTRIBUTES.IN_LOBBY, inside)
		end
		local character = player.Character
		if inside and character and character:FindFirstChild(GrappleConfig.TOOL_NAME) then
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				humanoid:UnequipTools()
			end
		end
	end
end

type Row = { userId: number, name: string, captures: number, streak: number }

local function sortRows(rows: { Row }, valueOf: (Row) -> number)
	table.sort(rows, function(a: Row, b: Row)
		if valueOf(a) ~= valueOf(b) then
			return valueOf(a) > valueOf(b)
		end
		return a.name < b.name
	end)
end

local function formatColumn(rows: { Row }, valueOf: (Row) -> number): string
	sortRows(rows, valueOf)
	local lines = {}
	for rank = 1, math.min(#rows, LobbyConfig.LEADERBOARD_SIZE) do
		local row = rows[rank]
		table.insert(lines, `{rank}. {row.name} — {valueOf(row)}`)
	end
	return if #lines > 0 then table.concat(lines, "\n") else "No hunters yet"
end

-- 12345 -> "12,345"
local function formatNumber(value: number): string
	local text = tostring(math.floor(value))
	while true do
		local replaced, count = text:gsub("^(%-?%d+)(%d%d%d)", "%1,%2")
		text = replaced
		if count == 0 then
			return text
		end
	end
end

-- Panneaux de la nouvelle map, classement mondial : une ligne par rang (Row1…RowN), « 3.  — » si personne
local function refreshPanels()
	for _, panel in CollectionService:GetTagged(Constants.TAGS.LEADERBOARD_PANEL) do
		local stat = panel:GetAttribute("Stat")
		local gui = panel:FindFirstChildWhichIsA("SurfaceGui")
		if gui == nil or not table.find(LeaderboardConfig.STATS, stat :: any) then
			continue
		end
		local rows = LeaderboardService.getTop(stat :: any, LobbyConfig.LEADERBOARD_SIZE)
		for rank = 1, LobbyConfig.LEADERBOARD_SIZE do
			local label = gui:FindFirstChild(`Row{rank}`)
			if label and label:IsA("TextLabel") then
				local row = rows[rank]
				label.Text = if row then `{rank}.  {row.name} — {formatNumber(row.value)}` else `{rank}.  —`
			end
		end
	end
end

-- Podium : les trois plus grands nombres de captures du monde ; une place reste vide sans joueur (0)
local function refreshPodium()
	local rows = LeaderboardService.getTop("captures", 3)
	for _, spot in CollectionService:GetTagged(Constants.TAGS.PODIUM_SPOT) do
		local rank = spot:GetAttribute("Rank")
		local row = if type(rank) == "number" then rows[rank] else nil
		spot:SetAttribute("PodiumName", if row then row.name else "") -- avant l'identifiant, qui déclenche l'affichage
		spot:SetAttribute("PodiumUserId", if row then row.userId else 0)
	end
end

local function refreshBoard()
	refreshPanels()
	refreshPodium()
	local labels = board
	if labels == nil then
		return
	end
	-- Ancien camp : joueurs du serveur seulement
	local rows: { Row } = {}
	for _, player in Players:GetPlayers() do
		local data = DataService.get(player)
		if data then
			-- DisplayName : déjà modéré par Roblox (aucun texte libre saisi dans le jeu)
			table.insert(rows, {
				userId = player.UserId,
				name = player.DisplayName,
				captures = data.totalCaptures,
				streak = data.bestStreak,
			})
		end
	end
	labels.captures.Text = formatColumn(rows, function(row: Row): number
		return row.captures
	end)
	labels.streak.Text = formatColumn(rows, function(row: Row): number
		return row.streak
	end)
end

-- Repère des quêtes « va dans ce monde » : portail du hub (ou départ du parcours s'il est encore fermé) ; depuis un
-- autre monde, son portail de retour. nil une fois sur place ou en chemin.
-- Portail « Retour au hub » du monde où se trouve le joueur (nil s'il est au hub).
function LobbyService.getReturnPoint(player: Player): Vector3?
	local current = lastWorld[player]
	local back = if current then findWorldMarker(Constants.TAGS.WORLD_RETURN_PORTAL, current) else nil
	return if back then back.Position else nil
end

function LobbyService.getGuidePoint(player: Player, zoneId: string): Vector3?
	local current = lastWorld[player]
	if current then
		if current.id == zoneId then
			return nil
		end
		return LobbyService.getReturnPoint(player)
	end
	if not ParkourService.isPortalOpen(player, zoneId) then
		return ParkourService.getGuidePoint(player, zoneId)
	end
	if ParkourService.isOnCourse(player) then
		return nil
	end
	for _, membrane in CollectionService:GetTagged(Constants.TAGS.LOBBY_PORTAL) do
		if membrane:IsA("BasePart") and membrane:GetAttribute(Constants.TARGET_ATTRIBUTES.ZONE_ID) == zoneId then
			return membrane.Position
		end
	end
	return nil
end

function LobbyService.hasUsedPortal(player: Player): boolean
	return portalUsers[player] == true
end

function LobbyService.init()
	progressEvent = Remotes.getEvent("ProgressEvent")
	-- Nouvelle map (Workspace.Map, construite à la main) : l'ancien camp n'est pas construit (même emplacement) ;
	-- seuls les SpawnLocation rangés dans Workspace.Map restent actifs.
	local mapFolder = MapMode.getMapFolder()
	if mapFolder == nil then
		board = LobbyBuilder.build()
	else
		print("[LobbyService] Nouvelle map détectée (Workspace.Map) : ancien camp non construit")
		MapMode.removeLegacyGround()
		setupWorldPortals()
		for _, counter in CollectionService:GetTagged(Constants.TAGS.SHOP_COUNTER) do
			setupShopCounter(counter)
		end
		CollectionService:GetInstanceAddedSignal(Constants.TAGS.SHOP_COUNTER):Connect(setupShopCounter)
	end
	-- Une place peut contenir un SpawnLocation du modèle de départ de Studio : on le désactive (sans le supprimer)
	-- pour que tout le monde apparaisse au camp (ou au spawn de la nouvelle map).
	local keptSpawns = 0
	for _, instance in Workspace:GetDescendants() do
		if instance:IsA("SpawnLocation") then
			local kept = if mapFolder then instance:IsDescendantOf(mapFolder) else instance.Name == "CampSpawn"
			if kept then
				keptSpawns += if instance.Enabled then 1 else 0
			elseif instance.Enabled then
				instance.Enabled = false
				warn(`[LobbyService] SpawnLocation désactivé (hors du spawn du jeu) : {instance:GetFullName()}`)
			end
		end
	end
	if mapFolder and keptSpawns == 0 then
		warn("[LobbyService] Aucun SpawnLocation actif dans Workspace.Map : les joueurs apparaîtront au hasard")
	end
end

function LobbyService.start()
	setupUnlockButtons() -- après ParkourService.init, qui relève les parcours
	ProximityPromptService.PromptTriggered:Connect(onPromptTriggered)
	Remotes.getEvent("RequestReturnToHub").OnServerEvent:Connect(onReturnToHub)
	if #worldBounds > 0 then
		RunService.Heartbeat:Connect(checkVoid)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastTravel[player] = nil
		hubLimiter:remove(player)
		lastSoonNotice[player] = nil
		lastWorld[player] = nil
		portalUsers[player] = nil
		task.defer(refreshBoard)
	end)
	DataService.onLoaded(function()
		refreshBoard()
	end)
	task.spawn(function()
		while true do
			task.wait(SAFE_CHECK_INTERVAL)
			updateSafeZone()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(LobbyConfig.LEADERBOARD_REFRESH)
			refreshBoard()
		end
	end)
end

return LobbyService
