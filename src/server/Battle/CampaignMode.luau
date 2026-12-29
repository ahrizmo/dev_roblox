--!strict
-- CampaignMode : mode Campagne du champ de bataille.
-- Setup (pose) -> « Commencer » -> Wave (ennemis un par un, le boss au milieu d'eux) -> plus personne sur la voie =
-- vague validée (récompenses, vague sauvegardée) -> Pause -> vague suivante.
-- Vague CampaignConfig.LAST_WAVE validée = Campagne terminée : retour à la préparation, les dernières vagues se rejouent.
-- Monde suivant pas encore débloqué : ses vagues sont fermées, les 10 dernières accessibles se rejouent (BattleRewards.playableWave).
-- Un boss qui passe détruit la base : impossible d'avancer sans le vaincre. Base détruite -> reconstruction -> reprise au
-- dernier palier de vagues franchi, tout de suite si « Auto » est activé, BattleRewards.checkpointWave (monstres capturés, inventaire et récompenses déjà gagnées conservés ; meilleure vague gardée).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattleConfig = require(ReplicatedStorage.Shared.Config.BattleConfig)
local BattleDifficulty = require(ReplicatedStorage.Shared.Modules.BattleDifficulty)
local BattleNet = require(script.Parent.BattleNet)
local BattleRewards = require(ReplicatedStorage.Shared.Modules.BattleRewards)
local BattleTypes = require(script.Parent.BattleTypes)
local BossConfig = require(ReplicatedStorage.Shared.Config.BossConfig)
local CampaignConfig = require(ReplicatedStorage.Shared.Config.CampaignConfig)
local CampaignEnding = require(ReplicatedStorage.Shared.Modules.CampaignEnding)
local DataService = require(script.Parent.Parent.Services.DataService)
local EnemyRuntime = require(script.Parent.EnemyRuntime)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local TelemetryService = require(script.Parent.Parent.Services.TelemetryService)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneConfig)

type Lane = BattleTypes.Lane
type Enemy = BattleTypes.Enemy

local CampaignMode = {}

local rng = Random.new()
local function roll(): number
	return rng:NextNumber()
end

local function savedWave(player: Player): number
	local data = DataService.get(player)
	return if data then BattleRewards.playableWave(data.campaign.wave, ZoneConfig.countOpen(data.unlockedZones)) else 1
end

-- Monde à débloquer pour continuer la Campagne ; nil si la vague sauvegardée est accessible
local function lockedZone(player: Player): ZoneConfig.ZoneDef?
	local data = DataService.get(player)
	if data == nil then
		return nil
	end
	local open = ZoneConfig.countOpen(data.unlockedZones)
	return if data.campaign.wave > BattleRewards.lastOpenWave(open) then ZoneConfig.getOrdered()[open + 1] else nil
end

-- Vague suivante sauvegardée, sauf si la sauvegarde a changé pendant la vague (monde débloqué : ZoneService.tryUnlock)
local function saveWave(lane: Lane, player: Player, wave: number)
	local data = DataService.get(player)
	if data and data.campaign.wave == lane.savedWave then
		data.campaign.wave = wave
	end
end

local function startWave(lane: Lane, player: Player)
	local data = DataService.get(player)
	lane.savedWave = if data then data.campaign.wave else 1
	lane.wave = savedWave(player)
	lane.queue = BattleDifficulty.campaignWave(lane.wave, roll)
	lane.waveTotal = #lane.queue
	lane.spawnTimer = 0
	lane.baseHp = BattleConfig.BASE_HP -- base remise en état à chaque vague
	lane.boss = nil
	lane.phase = "Wave"
	lane.retrying = false
	lane.dirty = true
	-- Premier passage d'un nouvel ennemi : lui et sa capacité sont annoncés
	local newKind = BattleDifficulty.campaignNewKind(lane.wave)
	local def = if newKind then BattleConfig.ENEMY_KINDS[newKind] else nil
	if def then
		local ability = def.ability
		BattleNet.notice(player, `:sparkle: {def.displayName}{if ability then ` — {ability.text}` else ""}`)
	end
end

local function hasDefender(lane: Lane): boolean
	for _, slot in lane.slots do
		if slot.monsterId ~= "" then
			return true
		end
	end
	return false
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

-- Écran de fin de la Campagne : bilan lu dans le profil (aussi appelé par le menu Test, sans récompense)
function CampaignMode.sendEnding(player: Player, reward: number, first: boolean)
	local data = DataService.get(player)
	if data then
		local species: { string } = {}
		for _, def in MonsterConfig.MONSTERS do
			table.insert(species, def.id)
		end
		BattleNet.event(player, "CampaignComplete", CampaignEnding.summary(data, species, reward, first))
	end
end

-- Vague validée : récompenses du boss, vague suivante sauvegardée
local function clearWave(lane: Lane, player: Player)
	local data = DataService.get(player)
	if data == nil then
		return
	end
	lane.boss = nil
	EnemyRuntime.clear(lane)
	local family = BattleDifficulty.campaignBoss(lane.wave).family
	local reward = BattleRewards.campaignBoss(lane.wave, family, data.campaign.milestonesPaid)
	local coins = BattleNet.grant(player, reward.coins, "Campaign", `Wave {lane.wave} cleared`)
	data.campaign.bossesDefeated += 1
	data.campaign.coinsEarned += coins
	if reward.milestone > 0 then
		data.campaign.milestonesPaid = reward.milestone
	end
	local first = lane.wave > data.bestWave
	if first then
		data.bestWave = lane.wave
		if lane.wave >= CampaignConfig.LAST_WAVE then
			TelemetryService.campaignComplete(player)
		end
	end
	saveWave(lane, player, lane.wave + 1)
	DataService.markDirty(player)
	BattleNet.event(player, "WaveCleared", lane.wave, coins, reward.milestone)
	BattleNet.WaveCleared:Fire(player, lane.wave)
	local locked = lockedZone(player)
	if lane.wave >= CampaignConfig.LAST_WAVE or locked then
		if locked then
			BattleNet.notice(player, `:lock: Unlock {locked.displayName} to fight wave {lane.wave + 1} and beyond!`)
		else
			CampaignMode.sendEnding(player, coins, first)
		end
		lane.wave = savedWave(player)
		lane.phase = "Setup"
		lane.baseHp = BattleConfig.BASE_HP
	else
		lane.phase = "Pause"
		lane.phaseTimer = CampaignConfig.PAUSE_BETWEEN_WAVES
	end
	lane.dirty = true
end

function CampaignMode.begin(lane: Lane, player: Player)
	startWave(lane, player)
	BattleNet.notice(player, `:swords: Campaign: wave {lane.wave}!`)
end

function CampaignMode.step(lane: Lane, player: Player, dt: number)
	if lane.phase == "Pause" then
		if lane.retrying and not hasDefender(lane) then
			CampaignMode.cancelRetry(lane) -- dernier monstre retiré pendant le compte à rebours
			return
		end
		if math.ceil(lane.phaseTimer - dt) ~= math.ceil(lane.phaseTimer) then
			lane.dirty = true -- compte à rebours affiché
		end
		lane.phaseTimer -= dt
		if lane.phaseTimer <= 0 then
			startWave(lane, player)
		end
		return
	end
	if lane.phase ~= "Wave" then
		return
	end
	if #lane.queue == 0 then
		if countLeft(lane) == 0 then
			clearWave(lane, player) -- tous éliminés ou passés, boss compris (un boss qui passe détruit la base)
		end
		return
	end
	lane.spawnTimer -= dt
	if lane.spawnTimer <= 0 and #lane.enemies < BattleConfig.MAX_ENEMIES_PER_LANE then
		local spec = table.remove(lane.queue, 1) :: BattleDifficulty.EnemySpec
		if spec.boss then
			lane.boss = EnemyRuntime.spawn(lane, spec, 0, BattleDifficulty.campaignStrength(lane.wave))
			local family = BossConfig.get(spec.family)
			BattleNet.event(
				player,
				"BossSpawned",
				if family then family.displayName else "Boss",
				if family then family.ability.text else ""
			)
		else
			EnemyRuntime.spawn(lane, spec)
		end
		lane.spawnTimer = BattleDifficulty.campaignSpawnInterval(lane.wave)
		lane.dirty = true
	end
end

-- Aucune récompense par ennemi en campagne : la vague paie une fois validée
function CampaignMode.onKill(lane: Lane, _player: Player, enemy: Enemy)
	lane.dirty = true
	if enemy == lane.boss then
		lane.boss = nil
	end
end

function CampaignMode.onDefeat(lane: Lane, player: Player)
	local data = DataService.get(player)
	local reached = lane.wave
	if data then
		saveWave(lane, player, BattleRewards.checkpointWave(reached))
		DataService.markDirty(player)
	end
	TelemetryService.campaignDefeat(player, reached)
	BattleNet.event(player, "Defeat", reached, if data then data.bestWave else 0)
end

function CampaignMode.onRebuilt(lane: Lane, player: Player)
	lane.wave = savedWave(player)
	lane.phase = "Setup"
	lane.baseHp = BattleConfig.BASE_HP
	lane.dirty = true
	local data = DataService.get(player)
	if data and data.settings.autoRetry and hasDefender(lane) then
		-- Même règle que l'anti-farm du mode Infini : personne devant l'écran, la relance s'arrête
		if BattleRewards.idleMultiplier(os.clock() - lane.lastActivity) == 1 then
			lane.phase = "Pause"
			lane.phaseTimer = CampaignConfig.PAUSE_BETWEEN_WAVES
			lane.retrying = true
			return
		end
		BattleNet.notice(player, ":auto: Auto retry stopped: you've been inactive for a long time.")
	end
	BattleNet.notice(player, `:castle: Base rebuilt. The campaign resumes at wave {lane.wave} whenever you're ready.`)
end

-- « Auto » coupé pendant le compte à rebours d'une relance : retour à la préparation
function CampaignMode.cancelRetry(lane: Lane)
	lane.retrying = false
	lane.phase = "Setup"
	lane.dirty = true
end

function CampaignMode.next(lane: Lane, player: Player)
	if lane.phase == "Pause" then
		startWave(lane, player)
	end
end

function CampaignMode.finish(_lane: Lane, _player: Player)
	-- Rien à faire : la vague à jouer est sauvegardée à chaque vague validée (reprise au prochain passage)
end

function CampaignMode.fill(lane: Lane, player: Player, state: { [string]: any })
	state.wave = if lane.phase == "Setup" then savedWave(player) else lane.wave
	state.waveTotal = lane.waveTotal
	state.enemiesLeft = if lane.phase == "Wave" then countLeft(lane) else 0
	state.retrying = lane.retrying
	local locked = lockedZone(player)
	state.lockedZone = if locked then locked.displayName else ""
	state.pauseLeft = if lane.phase == "Pause" then math.max(0, math.ceil(lane.phaseTimer)) else 0
end

return CampaignMode
