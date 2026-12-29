--!strict
-- ZoneService : déblocage des zones (pièces + vague de Campagne validée, sauvegardé) et accès.
-- - Zone verrouillée : barrière magique autour (taguée ZoneBarrier ; le client la rend traversable chez lui
--   une fois la zone débloquée) + panneau de déblocage (ProximityPrompt, déclenché côté serveur).
-- - Sécurité : le serveur vérifie régulièrement la position des joueurs et renvoie hors d'une zone
--   verrouillée quiconque y entre (barrière franchie par un exploit, téléportation…).
-- - GrappleService refuse d'accrocher un monstre d'une zone que le joueur n'a pas débloquée.
-- - Îles d'un monde (nouvelle map) : ouvertes selon la meilleure vague de Campagne (WorldAreaDef.unlock, bestWave),
--   sans rien sauvegarder de plus. On peut s'y promener, mais ses monstres (attribut RequiredWave) ne s'accrochent pas avant.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BattleNet = require(script.Parent.Parent.Battle.BattleNet)
local Constants = require(ReplicatedStorage.Shared.Constants)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local LobbyConfig = require(ReplicatedStorage.Shared.Config.LobbyConfig)
local MapMode = require(script.Parent.Parent.World.MapMode)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SecurityService = require(script.Parent.SecurityService)
local TelemetryService = require(script.Parent.TelemetryService)
local Types = require(ReplicatedStorage.Shared.Types)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)

type ZoneDef = ZoneConfig.ZoneDef

local CHECK_INTERVAL = 0.5
local NOTICE_COOLDOWN = 3
local PANEL_REACH = 16 -- distance max au panneau (prompt à 10 studs + tolérance de latence)

local ZoneService = {}

local progressUpdated: RemoteEvent
local progressEvent: RemoteEvent
local lastNotice: { [Player]: number } = {}

local function publish(player: Player, data: Types.PlayerData)
	player:SetAttribute(Constants.ATTRIBUTES.BEST_WAVE, data.bestWave)
	progressUpdated:FireClient(player, "Zones", { unlocked = data.unlockedZones, parkours = data.parkoursDone })
end

local function notice(player: Player, text: string)
	local now = os.clock()
	if now - (lastNotice[player] or -math.huge) < NOTICE_COOLDOWN then
		return
	end
	lastNotice[player] = now
	progressEvent:FireClient(player, "Notice", text, "Denied") -- uniquement des refus
end

-- Renvoie l'état des zones au joueur (après une modification par un autre service).
function ZoneService.refresh(player: Player)
	local data = DataService.get(player)
	if data then
		publish(player, data)
	end
end

function ZoneService.isUnlocked(player: Player, zoneId: string): boolean
	local zone = ZoneConfig.get(zoneId)
	if zone == nil or zone.unlock == nil then
		return true
	end
	local data = DataService.get(player)
	return data ~= nil and data.unlockedZones[zoneId] == true
end

-- Met à jour le record de vague vu par le client et annonce les îles qui viennent de s'ouvrir.
function ZoneService.updateBestWave(player: Player)
	local data = DataService.get(player)
	if data == nil then
		return
	end
	local known = player:GetAttribute(Constants.ATTRIBUTES.BEST_WAVE)
	local previous = if typeof(known) == "number" then known else data.bestWave
	player:SetAttribute(Constants.ATTRIBUTES.BEST_WAVE, data.bestWave)
	for _, zone in ZoneConfig.getOrdered() do
		if zone.world and ZoneService.isUnlocked(player, zone.id) then
			for _, area in zone.world.areas do
				local unlock = area.unlock
				if unlock and previous < unlock.requiredWave and data.bestWave >= unlock.requiredWave then
					progressEvent:FireClient(
						player,
						"Notice",
						`:unlock: {area.displayName}: its monsters are yours to catch!`,
						"Unlock"
					)
				end
			end
		end
	end
end

-- Vrai si le joueur a validé cette vague de Campagne (nil = aucune condition). Sans message, contrairement à canHook.
function ZoneService.hasClearedWave(player: Player, required: number?): boolean
	if required == nil then
		return true
	end
	local data = DataService.get(player)
	return data ~= nil and data.bestWave >= required
end

-- Vrai si le joueur a validé la vague nécessaire pour accrocher ce monstre (île à débloquer) ; sinon, le lui explique.
function ZoneService.canHook(player: Player, target: Model): boolean
	local required = target:GetAttribute(Constants.TARGET_ATTRIBUTES.REQUIRED_WAVE)
	if typeof(required) ~= "number" then
		return true
	end
	local data = DataService.get(player)
	local best = if data then data.bestWave else 0
	if best >= required then
		return true
	end
	notice(player, `:lock: Clear Campaign wave {required} to catch this monster (best: {best}).`)
	return false
end

-- Tente de débloquer la zone (panneau, ou portail du camp). Renvoie vrai si la zone est ouverte au joueur.
function ZoneService.tryUnlock(player: Player, zone: ZoneDef): boolean
	local unlock = zone.unlock
	local data = DataService.get(player)
	if data == nil then
		return false
	end
	if unlock == nil or data.unlockedZones[zone.id] then
		return true
	end
	if data.bestWave < unlock.requiredWave then
		notice(player, `Clear Campaign wave {unlock.requiredWave} to open {zone.displayName} (best: {data.bestWave}).`)
		return false
	end
	if not CurrencyService.spend(player, unlock.cost, `World_{zone.id}`, `Unlock: {zone.displayName}`) then
		notice(player, `You need {unlock.cost} {EconomyConfig.CURRENCY_NAME} to unlock {zone.displayName}.`)
		return false
	end
	data.unlockedZones[zone.id] = true
	-- La Campagne reprend à la première vague de ce monde, même si le joueur rejouait les vagues précédentes
	if ZoneConfig.countOpen(data.unlockedZones) >= zone.order then
		data.campaign.wave = math.max(data.campaign.wave, unlock.requiredWave + 1)
	end
	DataService.markDirty(player)
	publish(player, data)
	progressEvent:FireClient(player, "ZoneUnlocked", zone.id)
	TelemetryService.worldUnlocked(player, zone.id)
	BattleNet.WorldUnlocked:Fire(player)
	return true
end

local function newPart(parent: Instance, name: string, size: Vector3, cframe: CFrame): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cframe
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Barrière (4 murs) + panneau de déblocage du côté le plus proche du point d'apparition.
local function buildGate(zone: ZoneDef, parent: Instance)
	local unlock = zone.unlock
	if unlock == nil then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Gate"
	folder.Parent = parent

	local height = ZoneConfig.BARRIER_HEIGHT
	local halfX, halfZ = zone.size.X / 2, zone.size.Y / 2
	local base = zone.center + Vector3.new(0, height / 2, 0)
	local walls = {
		{ Vector3.new(zone.size.X, height, 1), base + Vector3.new(0, 0, -halfZ) },
		{ Vector3.new(zone.size.X, height, 1), base + Vector3.new(0, 0, halfZ) },
		{ Vector3.new(1, height, zone.size.Y), base + Vector3.new(-halfX, 0, 0) },
		{ Vector3.new(1, height, zone.size.Y), base + Vector3.new(halfX, 0, 0) },
	}
	for _, wall in walls do
		local part = newPart(folder, "Barrier", wall[1], CFrame.new(wall[2]))
		part.Material = Enum.Material.ForceField
		part.Color = Color3.fromRGB(190, 120, 255)
		part.Transparency = 0.3
		part.CanQuery = false -- n'arrête ni la visée ni la ligne de vue (le serveur filtre les cibles verrouillées)
		part.CanTouch = false
		part:SetAttribute(Constants.TARGET_ATTRIBUTES.ZONE_ID, zone.id)
		CollectionService:AddTag(part, Constants.TAGS.ZONE_BARRIER)
	end

	-- Panneau : juste devant le point de la barrière le plus proche du camp (là où arrive le chemin)
	local lobby = LobbyConfig.CENTER
	local edge = Vector3.new(
		math.clamp(lobby.X, zone.center.X - halfX, zone.center.X + halfX),
		zone.center.Y,
		math.clamp(lobby.Z, zone.center.Z - halfZ, zone.center.Z + halfZ)
	)
	local toLobby = Vector3.new(lobby.X - edge.X, 0, lobby.Z - edge.Z)
	local outward = if toLobby.Magnitude > 0 then toLobby.Unit else Vector3.new(0, 0, 1)
	local pedestal =
		newPart(folder, "UnlockPanel", Vector3.new(3, 4, 3), CFrame.new(edge + outward * 5 + Vector3.new(0, 2, 0)))
	pedestal.Color = Color3.fromRGB(80, 60, 120)
	pedestal.Material = Enum.Material.Marble
	pedestal:SetAttribute(Constants.TARGET_ATTRIBUTES.ZONE_ID, zone.id)
	CollectionService:AddTag(pedestal, Constants.TAGS.ZONE_BARRIER)

	local sign = Instance.new("BillboardGui")
	sign.Size = UDim2.fromOffset(260, 70)
	sign.StudsOffset = Vector3.new(0, 4.5, 0)
	sign.MaxDistance = 80
	sign.Parent = pedestal
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Text =
		`:lock: {zone.displayName}\n{unlock.cost} {EconomyConfig.CURRENCY_ICON} · Campaign wave {unlock.requiredWave}`
	CollectionService:AddTag(label, Constants.TAGS.ICON_TEXT)
	label.Parent = sign

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Unlock"
	prompt.ObjectText = zone.displayName
	prompt.HoldDuration = 0.5
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = pedestal
	prompt.Triggered:Connect(function(player)
		-- Revérifie la distance côté serveur (le client peut déclencher un prompt de loin)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and (root.Position - pedestal.Position).Magnitude <= PANEL_REACH then
			ZoneService.tryUnlock(player, zone)
		end
	end)
end

-- Renvoie le joueur juste à l'extérieur du bord le plus proche de la zone.
local function pushOut(root: BasePart, zone: ZoneDef)
	local offset = root.Position - zone.center
	local halfX, halfZ = zone.size.X / 2, zone.size.Y / 2
	local exitX = halfX - math.abs(offset.X)
	local exitZ = halfZ - math.abs(offset.Z)
	local target: Vector3
	if exitX < exitZ then
		target = Vector3.new(zone.center.X + math.sign(offset.X) * (halfX + 6), root.Position.Y, root.Position.Z)
	else
		target = Vector3.new(root.Position.X, root.Position.Y, zone.center.Z + math.sign(offset.Z) * (halfZ + 6))
	end
	local character = root.Parent
	local player = if character and character:IsA("Model") then Players:GetPlayerFromCharacter(character) else nil
	if player then
		SecurityService.allowTeleport(player, target)
	end
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.new(target + Vector3.new(0, 2, 0)) * root.CFrame.Rotation
end

local function enforceAccess()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			for _, zone in ZoneConfig.ZONES do
				if
					zone.unlock
					and not ZoneService.isUnlocked(player, zone.id)
					and ZoneConfig.contains(zone, root.Position)
				then
					pushOut(root, zone)
					notice(player, `{zone.displayName} is locked: unlock it at the sign.`)
				end
			end
		end
	end
end

function ZoneService.init()
	progressUpdated = Remotes.getEvent("ProgressUpdated")
	progressEvent = Remotes.getEvent("ProgressEvent")
end

function ZoneService.start()
	DataService.onLoaded(publish)
	-- CampaignMode met à jour bestWave avant de déclencher ce signal
	BattleNet.WaveCleared:Connect(ZoneService.updateBestWave)
	Players.PlayerRemoving:Connect(function(player)
		lastNotice[player] = nil
	end)
	if MapMode.isNewMap() then
		-- Nouvelle map : les anciennes zones ne sont pas construites (leur emplacement est pris par le hub),
		-- donc ni barrière ni contrôle d'accès. Le déblocage (données, panneaux) reste disponible.
		return
	end
	-- Les zones sont construites par MonsterService (ZoneBuilder) : on attend leur dossier pour y poser la barrière.
	task.spawn(function()
		local zonesFolder = Workspace:WaitForChild("Zones", 30)
		for _, zone in ZoneConfig.ZONES do
			local folder = zonesFolder and zonesFolder:WaitForChild(zone.id, 30)
			if folder then
				buildGate(zone, folder)
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(CHECK_INTERVAL)
			enforceAccess()
		end
	end)
end

return ZoneService
