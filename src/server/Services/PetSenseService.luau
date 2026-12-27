--!strict
-- PetSenseService : flair du familier actif. Une fois par seconde, le serveur choisit pour chaque joueur la cible à
-- signaler (règles : Modules/PetLogic) et la lui envoie (PetSense). Le client ne demande rien : il oriente le familier.
-- Le flair ne change aucune chance d'apparition ; il montre un monstre déjà présent.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattleService = require(script.Parent.BattleService)
local CaptureService = require(script.Parent.CaptureService)
local Constants = require(ReplicatedStorage.Shared.Constants)
local DataService = require(script.Parent.DataService)
local MonsterService = require(script.Parent.MonsterService)
local MutationLogic = require(ReplicatedStorage.Shared.Modules.MutationLogic)
local ParkourService = require(script.Parent.ParkourService)
local PetConfig = require(ReplicatedStorage.Shared.Config.PetConfig)
local PetLogic = require(ReplicatedStorage.Shared.Modules.PetLogic)
local PetService = require(script.Parent.PetService)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SecretService = require(script.Parent.SecretService)
local Types = require(ReplicatedStorage.Shared.Types)
local ZoneService = require(script.Parent.ZoneService)

local INTERVAL = 1
local MIN_MOVE = 2 -- studs : la cible a assez bougé pour renvoyer sa position

type Key = Model | string -- monstre, ou id d'un lieu secret
type Current = { key: Key, id: number, position: Vector3 }
type Info = { position: Vector3, icon: string, rarity: string, mutation: string }

local PetSenseService = {}

local current: { [Player]: Current } = {}
local nextId = 0
local petSense: RemoteEvent

local function clear(player: Player)
	if current[player] then
		current[player] = nil
		petSense:FireClient(player, nil)
	end
end

local function monsterIcon(mutation: string, isNew: boolean): string
	if isNew then
		return ":question:"
	end
	local def = MutationLogic.get(mutation)
	return if def then def.icon else ":star:"
end

local function sense(
	player: Player,
	data: Types.PlayerData,
	pet: PetConfig.PetDef,
	from: Vector3,
	present: { MonsterService.Present }
)
	local range = PetLogic.senseRange(pet, PetLogic.bondLevel(data.petBonds[pet.id]))
	local limit = range + PetConfig.SENSE_KEEP_MARGIN
	local candidates: { PetLogic.Candidate } = {}
	local infos: { [Key]: Info } = {}
	for _, monster in present do
		local distance = (monster.position - from).Magnitude
		if distance > limit then
			continue
		end
		local model = monster.model
		local value = model:GetAttribute(Constants.TARGET_ATTRIBUTES.MUTATION)
		local mutation = if typeof(value) == "string" then value else ""
		local score = PetLogic.senseScore(
			pet,
			{ rarity = monster.def.rarity, mutation = mutation, monsterId = monster.def.id },
			data.bestiary
		)
		if
			score
			and model:GetAttribute(Constants.TARGET_ATTRIBUTES.IS_HOOKED) ~= true
			and (monster.requiredWave == nil or data.bestWave >= monster.requiredWave)
			and ZoneService.isUnlocked(player, monster.def.zone)
		then
			table.insert(candidates, { key = model, score = score, distance = distance })
			local isNew = pet.sense.newSpecies == true and data.bestiary[monster.def.id] == nil
			infos[model] = {
				position = monster.position,
				icon = monsterIcon(mutation, isNew),
				rarity = monster.def.rarity,
				mutation = mutation,
			}
		end
	end
	if pet.sense.secrets then
		for _, secret in SecretService.getUnfound(player) do
			local distance = (secret.position - from).Magnitude
			local score = PetLogic.senseScore(pet, { secret = true }, data.bestiary)
			if score and distance <= limit and ZoneService.isUnlocked(player, secret.zoneId) then
				table.insert(candidates, { key = secret.id, score = score, distance = distance })
				infos[secret.id] = { position = secret.position, icon = ":key:", rarity = "", mutation = "" }
			end
		end
	end

	local known = current[player]
	local picked = PetLogic.pickTarget(candidates, range, if known then known.key else nil)
	if picked == nil then
		clear(player)
		return
	end
	local key: Key = picked.key
	local info = infos[key]
	if known and known.key == key then
		if (known.position - info.position).Magnitude < MIN_MOVE then
			return
		end
		known.position = info.position
	else
		nextId += 1
		known = { key = key, id = nextId, position = info.position }
		current[player] = known
	end
	local signal: Remotes.PetSignal = {
		id = (known :: Current).id,
		position = info.position,
		icon = info.icon,
		rarity = info.rarity,
		mutation = info.mutation,
	}
	petSense:FireClient(player, signal)
end

local function update(player: Player, present: { MonsterService.Present })
	if player:GetAttribute(Constants.ATTRIBUTES.IS_CAPTURING) == true then
		return -- la cible est gardée : capturer celle qu'il signalait rapporte plus de lien
	end
	local data = DataService.get(player)
	local pet = if data then PetLogic.active(data.pets, data.equippedPet) else nil
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if
		data == nil
		or pet == nil
		or root == nil
		or not root:IsA("BasePart")
		or data.settings.petSignals == false
		or player:GetAttribute(Constants.ATTRIBUTES.IN_LOBBY) == true
		or ParkourService.isOnCourse(player)
		or BattleService.isPlaying(player)
	then
		clear(player)
		return
	end
	sense(player, data, pet, root.Position, present)
end

local function onCaptured(player: Player, target: Model)
	local known = current[player]
	local sensed = known ~= nil and known.key == target
	if sensed then
		clear(player)
	end
	PetService.rewardCapture(player, sensed)
end

function PetSenseService.init()
	petSense = Remotes.getEvent("PetSense")
end

function PetSenseService.start()
	CaptureService.Captured:Connect(onCaptured)
	Players.PlayerRemoving:Connect(function(player)
		current[player] = nil
	end)
	-- Autre familier : autre flair, la cible en cours ne compte plus
	local function watch(player: Player)
		player:GetAttributeChangedSignal(Constants.ATTRIBUTES.EQUIPPED_PET):Connect(function()
			clear(player)
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	while true do
		task.wait(INTERVAL)
		local present = MonsterService.getPresent()
		for _, player in Players:GetPlayers() do
			update(player, present)
		end
	end
end

return PetSenseService
