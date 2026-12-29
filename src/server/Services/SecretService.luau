--!strict
-- SecretService : zones secrètes des mondes de la nouvelle map.
-- Une zone secrète est un volume invisible posé à la main dans Workspace.Map (tag SecretZone, attributs WorldId et
-- SecretId), décrit dans ZoneConfig.world.secrets. La première fois qu'un joueur y entre, le serveur l'enregistre
-- dans sa sauvegarde (secretsFound), lui donne la récompense et le prévient (ProgressEvent « SecretFound »).
-- Aucun remote client : la présence dans le volume est vérifiée côté serveur, à partir de la position du personnage
-- (les déplacements anormaux sont déjà bloqués par SecurityService).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Constants)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local MapMode = require(script.Parent.Parent.World.MapMode)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)

local CHECK_INTERVAL = 0.5

type SecretVolume = { part: BasePart, def: ZoneConfig.SecretDef, zoneId: string }

local SecretService = {}

local volumes: { SecretVolume } = {}
local progressEvent: RemoteEvent

-- Définition d'une zone secrète d'après les attributs de son volume, ou nil.
local function findDef(worldId: unknown, secretId: unknown): (ZoneConfig.SecretDef?, string)
	for _, zone in ZoneConfig.ZONES do
		local world = zone.world
		if world and world.folder == worldId then
			for _, def in world.secrets do
				if def.id == secretId then
					return def, zone.id
				end
			end
		end
	end
	return nil, ""
end

-- Relève les volumes de la map ; signale un volume sans définition et une définition sans volume.
local function collectVolumes()
	local placed: { [string]: boolean } = {}
	for _, part in CollectionService:GetTagged(Constants.TAGS.SECRET_ZONE) do
		if not part:IsA("BasePart") then
			continue
		end
		local def, zoneId = findDef(part:GetAttribute("WorldId"), part:GetAttribute("SecretId"))
		if def == nil then
			warn(`[SecretService] volume sans définition dans ZoneConfig : {part:GetFullName()}`)
			continue
		end
		table.insert(volumes, { part = part, def = def, zoneId = zoneId })
		placed[def.id] = true
	end
	for _, zone in ZoneConfig.getOrdered() do
		local world = zone.world
		if world then
			for _, def in world.secrets do
				if not placed[def.id] then
					warn(
						`[SecretService] zone secrète {def.id} : aucun volume tagué {Constants.TAGS.SECRET_ZONE} dans la map`
					)
				end
			end
		end
	end
	print(`[SecretService] {#volumes} zone(s) secrète(s) dans la map`)
end

local function isInside(part: BasePart, position: Vector3): boolean
	local offset = part.CFrame:PointToObjectSpace(position)
	local half = part.Size / 2
	return math.abs(offset.X) <= half.X and math.abs(offset.Y) <= half.Y and math.abs(offset.Z) <= half.Z
end

local function discover(player: Player, def: ZoneConfig.SecretDef)
	local data = DataService.get(player)
	if data == nil or data.secretsFound[def.id] ~= nil then
		return
	end
	data.secretsFound[def.id] = os.time()
	DataService.markDirty(player)
	if def.reward > 0 then
		CurrencyService.add(player, def.reward, `SecretArea_{def.id}`, `Secret area: {def.displayName}`)
	end
	progressEvent:FireClient(player, "SecretFound", def.displayName, def.reward)
	print(`[SecretService] {player.Name} a découvert {def.id}`)
end

local function checkPlayers()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root == nil or not root:IsA("BasePart") then
			continue
		end
		for _, volume in volumes do
			if isInside(volume.part, root.Position) then
				discover(player, volume.def)
			end
		end
	end
end

-- Zones secrètes déjà découvertes par ce joueur (pour une future fenêtre d'exploration).
function SecretService.getFound(player: Player): { [string]: number }
	local data = DataService.get(player)
	return if data then table.clone(data.secretsFound) else {}
end

-- Lieux secrets que ce joueur n'a pas encore trouvés (flair des familiers).
function SecretService.getUnfound(player: Player): { { id: string, zoneId: string, position: Vector3 } }
	local result = {}
	local data = DataService.get(player)
	if data then
		for _, volume in volumes do
			if data.secretsFound[volume.def.id] == nil then
				table.insert(result, { id = volume.def.id, zoneId = volume.zoneId, position = volume.part.Position })
			end
		end
	end
	return result
end

function SecretService.init()
	progressEvent = Remotes.getEvent("ProgressEvent")
end

function SecretService.start()
	if not MapMode.isNewMap() then
		return -- les zones secrètes n'existent que dans la nouvelle map
	end
	collectVolumes()
	if #volumes == 0 then
		return
	end
	task.spawn(function()
		while true do
			task.wait(CHECK_INTERVAL)
			checkPlayers()
		end
	end)
end

return SecretService
