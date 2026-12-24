--!strict
-- CampaignMode : mode Campagne du champ de bataille.
-- Setup (pose) -> « Commencer » -> Wave (ennemis un par un) -> tous éliminés ou passés -> Boss (annonce, puis le
-- boss) -> boss vaincu = vague validée (récompenses, vague sauvegardée) -> Pause -> vague suivante.
-- Impossible de passer à la vague suivante sans vaincre le boss. Base détruite -> reconstruction -> reprise au
-- dernier palier de vagues franchi, BattleRewards.checkpointWave (monstres capturés, inventaire et récompenses déjà gagnées conservés ; meilleure vague gardée).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattleConfig = require(ReplicatedStorage.Shared.Config.BattleConfig)
local BattleDifficulty = require(ReplicatedStorage.Shared.Modules.BattleDifficulty)
local BattleNet = require(script.Parent.BattleNet)
local BattleRewards = require(ReplicatedStorage.Shared.Modules.BattleRewards)
local BattleTypes = require(script.Parent.BattleTypes)
local BossConfig = require(ReplicatedStorage.Shared.Config.BossConfig)
local CampaignConfig = require(ReplicatedStorage.Shared.Config.CampaignConfig)
local DataService = require(script.Parent.Parent.Services.DataService)
local EnemyRuntime = require(script.Parent.EnemyRuntime)

type Lane = BattleTypes.Lane
type Enemy = BattleTypes.Enemy

local CampaignMode = {}

local rng = Random.new()
local function roll(): number
	return rng:NextNumber()
end

local function savedWave(player: Player): number
	local data = DataService.get(player)
	return if data then math.max(1, math.floor(data.campaign.wave)) else 1
end

local function startWave(lane: Lane, player: Player)
	lane.wave = savedWave(player)
	lane.queue = BattleDifficulty.campaignWave(lane.wave, roll)
	lane.waveTotal = #lane.queue
	lane.spawnTimer = 0
	lane.baseHp = BattleConfig.BASE_HP -- base remise en état à chaque vague
	lane.boss = nil
	lane.phase = "Wave"
	lane.dirty = true
	-- Premier passage d'un nouvel ennemi : lui et sa capacité sont annoncés
	local newKind = BattleDifficulty.campaignNewKind(lane.wave)
	local def = if newKind then BattleConfig.ENEMY_KINDS[newKind] else nil
	if def then
		local ability = def.ability
		BattleNet.notice(player, `🆕 {def.displayName}{if ability then ` — {ability.text}` else ""}`)
	end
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

function CampaignMode.begin(lane: Lane, player: Player)
	startWave(lane, player)
	BattleNet.notice(player, `⚔ Campagne : vague {lane.wave} !`)
end

function CampaignMode.step(lane: Lane, player: Player, dt: number)
	if lane.phase == "Pause" then
		if math.ceil(lane.phaseTimer - dt) ~= math.ceil(lane.phaseTimer) then
			lane.dirty = true -- compte à rebours affiché
		end
		lane.phaseTimer -= dt
		if lane.phaseTimer <= 0 then
			startWave(lane, player)
		end
		return
	end
	if lane.phase == "Wave" then
		if #lane.queue > 0 then
			lane.spawnTimer -= dt
			if lane.spawnTimer <= 0 and #lane.enemies < BattleConfig.MAX_ENEMIES_PER_LANE then
				EnemyRuntime.spawn(lane, table.remove(lane.queue, 1) :: BattleDifficulty.EnemySpec)
				lane.spawnTimer = BattleDifficulty.campaignSpawnInterval(lane.wave)
				lane.dirty = true
			end
		elseif countLeft(lane) == 0 then
			-- Vague terminée : le boss arrive après une courte annonce
			local spec = BattleDifficulty.campaignBoss(lane.wave)
			local family = BossConfig.get(spec.family)
			lane.phase = "Boss"
			lane.phaseTimer = CampaignConfig.BOSS_DELAY
			lane.dirty = true
			BattleNet.event(
				player,
				"BossIncoming",
				if family then family.displayName else "Boss",
				CampaignConfig.BOSS_DELAY,
				if family then family.ability.text else ""
			)
		end
		return
	end
	if lane.phase == "Boss" and lane.boss == nil then
		lane.phaseTimer -= dt
		if lane.phaseTimer <= 0 then
			local spec = BattleDifficulty.campaignBoss(lane.wave)
			lane.boss = EnemyRuntime.spawn(lane, spec, 0, lane.wave)
			lane.dirty = true
			local family = BossConfig.get(spec.family)
			BattleNet.event(player, "BossSpawned", if family then family.displayName else "Boss")
		end
	end
end

function CampaignMode.onKill(lane: Lane, player: Player, enemy: Enemy)
	lane.dirty = true
	if not enemy.spec.boss or enemy ~= lane.boss then
		return -- un sbire ou un ennemi de la vague : aucune récompense en campagne (seul le boss paie)
	end
	-- Vague validée
	lane.boss = nil
	local data = DataService.get(player)
	if data == nil then
		return
	end
	-- Les sbires restants n'empêchent pas la victoire : ils disparaissent
	EnemyRuntime.clear(lane)
	local reward = BattleRewards.campaignBoss(lane.wave, enemy.spec.family, data.campaign.milestonesPaid, roll)
	local coins, fragments = BattleNet.grant(player, reward.coins, reward.fragments, `Boss de la vague {lane.wave}`)
	data.campaign.bossesDefeated += 1
	data.campaign.coinsEarned += coins
	data.campaign.fragmentsEarned += fragments
	if reward.milestone > 0 then
		data.campaign.milestonesPaid = reward.milestone
	end
	if lane.wave > data.bestWave then
		data.bestWave = lane.wave
	end
	data.campaign.wave = lane.wave + 1
	DataService.markDirty(player)
	BattleNet.event(player, "WaveCleared", lane.wave, coins, fragments, reward.rare, reward.milestone)
	BattleNet.WaveCleared:Fire(player, lane.wave)
	lane.phase = "Pause"
	lane.phaseTimer = CampaignConfig.PAUSE_BETWEEN_WAVES
end

function CampaignMode.onDefeat(lane: Lane, player: Player)
	local data = DataService.get(player)
	local reached = lane.wave
	if data then
		data.campaign.wave = BattleRewards.checkpointWave(reached)
		DataService.markDirty(player)
	end
	BattleNet.event(player, "Defeat", reached, if data then data.bestWave else 0)
end

function CampaignMode.onRebuilt(lane: Lane, player: Player)
	lane.wave = savedWave(player)
	lane.phase = "Setup"
	lane.baseHp = BattleConfig.BASE_HP
	lane.dirty = true
	BattleNet.notice(player, `🏰 Base reconstruite. La campagne reprend à la vague {lane.wave} quand tu es prêt.`)
end

function CampaignMode.next(lane: Lane, player: Player)
	if lane.phase == "Pause" then
		startWave(lane, player)
	end
end

function CampaignMode.finish(_lane: Lane, _player: Player)
	-- Rien à faire : la vague à jouer est sauvegardée à chaque boss vaincu (reprise au prochain passage)
end

function CampaignMode.fill(lane: Lane, player: Player, state: { [string]: any })
	state.wave = if lane.phase == "Setup" then savedWave(player) else lane.wave
	state.waveTotal = lane.waveTotal
	state.enemiesLeft = if lane.phase == "Wave" then countLeft(lane) else 0
	state.pauseLeft = if lane.phase == "Pause" then math.max(0, math.ceil(lane.phaseTimer)) else 0
end

return CampaignMode
