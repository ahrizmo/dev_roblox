--!strict
-- AchievementService : succès permanents payés en Étoiles (AchievementConfig). Toutes les CHECK_INTERVAL secondes, le
-- serveur recalcule les nombres suivis depuis le profil et n'envoie que les changements. Le client ne fait que DEMANDER
-- à réclamer le prochain palier d'un succès (RequestAchievementClaim) : progression revérifiée ici.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AchievementConfig = require(ReplicatedStorage.Shared.Config.AchievementConfig)
local AchievementLogic = require(ReplicatedStorage.Shared.Modules.AchievementLogic)
local DataService = require(script.Parent.DataService)
local MissionConfig = require(ReplicatedStorage.Shared.Config.MissionConfig)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local PremiumGachaService = require(script.Parent.PremiumGachaService)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)

local AchievementService = {}

local CHECK_INTERVAL = 2

local progressUpdated: RemoteEvent
local progressEvent: RemoteEvent
local limiter = RateLimiter.new(4, 8)
local sent: { [Player]: AchievementLogic.Stats } = {}

local function statsOf(data: Types.PlayerData): AchievementLogic.Stats
	local species, legends = 0, 0
	for id in data.bestiary do
		local def = MonsterConfig.get(id) -- nil : espèce retirée du jeu, ignorée
		if def then
			species += 1
			if (MissionConfig.RARITY_ORDER[def.rarity] or 0) >= MissionConfig.RARITY_ORDER.Legendary then
				legends += 1
			end
		end
	end
	local mutations = 0
	for _, owned in data.mutations do
		for _ in owned do
			mutations += 1
		end
	end
	local collections, parkours, secrets = 0, 0, 0
	for id, zone in ZoneConfig.ZONES do
		collections += if data.claimedCollections[id] then 1 else 0
		parkours += if data.parkoursDone[id] then 1 else 0
		for _, secret in if zone.world then zone.world.secrets else {} do
			secrets += if data.secretsFound[secret.id] then 1 else 0
		end
	end
	local monsterLevel = 1
	for _, level in data.monsterLevels do
		monsterLevel = math.max(monsterLevel, level)
	end
	local stats: { [AchievementConfig.StatId]: number } = {
		captures = data.totalCaptures,
		streak = data.bestStreak,
		species = species,
		legends = legends,
		mutations = mutations,
		collections = collections,
		monsterLevel = monsterLevel,
		bestWave = data.bestWave,
		bosses = data.campaign.bossesDefeated + data.infinite.totalBosses,
		infiniteKills = data.infinite.totalKills,
		baseLevel = data.baseLevel,
		parkours = parkours,
		secrets = secrets,
	}
	return stats :: any
end

local function publish(player: Player, data: Types.PlayerData, stats: AchievementLogic.Stats)
	sent[player] = stats
	progressUpdated:FireClient(player, "Achievements", { stats = stats, claimed = data.achievements })
end

local function check(player: Player)
	local data = DataService.get(player)
	if data == nil then
		return
	end
	local stats = statsOf(data)
	local last = sent[player]
	local changed = last == nil
	if last then
		for key, value in stats do
			changed = changed or last[key] ~= value
		end
		-- Palier qui vient d'être atteint (rien au premier envoi : la pastille du bouton suffit)
		for _, def in AchievementConfig.ACHIEVEMENTS do
			if AchievementLogic.reachedTiers(def, stats) > AchievementLogic.reachedTiers(def, last) then
				progressEvent:FireClient(player, "AchievementDone", def.title)
			end
		end
	end
	if changed then
		publish(player, data, stats)
	end
end

local function onClaim(player: Player, id: unknown)
	if not limiter:allow(player) or typeof(id) ~= "string" or #id > 32 then
		return
	end
	local def = AchievementConfig.BY_ID[id]
	local data = DataService.get(player)
	if def == nil or data == nil then
		return
	end
	local stats = statsOf(data)
	local tier = AchievementLogic.claimable(def, stats, data.achievements)
	if tier == nil then
		return
	end
	-- Palier noté avant le versement : jamais payé deux fois
	data.achievements[def.id] = AchievementLogic.claimedTiers(def, data.achievements) + 1
	PremiumGachaService.grantStars(player, tier.stars, `Achievement_{def.id}`, `Achievement: {def.title}`)
	publish(player, data, stats)
end

-- Tout réclamer (QuestClaimService) : note les paliers comme reçus, renvoie les Étoiles que l'appelant doit verser
function AchievementService.takeAll(player: Player, data: Types.PlayerData): number
	local stats = statsOf(data)
	local stars = AchievementLogic.claimAll(stats, data.achievements)
	if stars > 0 then
		DataService.markDirty(player)
		publish(player, data, stats)
	end
	return stars
end

function AchievementService.init()
	progressUpdated = Remotes.getEvent("ProgressUpdated")
	progressEvent = Remotes.getEvent("ProgressEvent")
end

function AchievementService.start()
	Remotes.getEvent("RequestAchievementClaim").OnServerEvent:Connect(onClaim)
	Players.PlayerRemoving:Connect(function(player)
		limiter:remove(player)
		sent[player] = nil
	end)
	while true do
		for _, player in Players:GetPlayers() do
			check(player)
		end
		task.wait(CHECK_INTERVAL)
	end
end

return AchievementService
