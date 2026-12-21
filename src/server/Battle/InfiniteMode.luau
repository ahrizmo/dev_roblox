--!strict
-- InfiniteMode : mode Infini (farming) du champ de bataille.
-- Setup (pose) -> « Commencer » -> Running : ennemis en continu (type tiré selon le niveau), boss à intervalle
-- régulier (annoncés), difficulté qui monte avec le temps, les éliminations et les boss (plafonnée). Pas de vague,
-- pas de fin prévue. Base détruite -> écran de résultat (Over) -> « Rejouer ».
-- Les gains sont versés pendant la partie (pièces par paquets, fragments tout de suite) : une défaite ne retire rien.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattleConfig = require(ReplicatedStorage.Shared.Config.BattleConfig)
local BattleDifficulty = require(ReplicatedStorage.Shared.Modules.BattleDifficulty)
local BattleNet = require(script.Parent.BattleNet)
local BattleRewardConfig = require(ReplicatedStorage.Shared.Config.BattleRewardConfig)
local BattleRewards = require(ReplicatedStorage.Shared.Modules.BattleRewards)
local BattleTypes = require(script.Parent.BattleTypes)
local BossConfig = require(ReplicatedStorage.Shared.Config.BossConfig)
local DataService = require(script.Parent.Parent.Services.DataService)
local EnemyRuntime = require(script.Parent.EnemyRuntime)
local InfiniteConfig = require(ReplicatedStorage.Shared.Config.InfiniteConfig)

type Lane = BattleTypes.Lane
type Enemy = BattleTypes.Enemy
type InfiniteRun = BattleTypes.InfiniteRun

local InfiniteMode = {}

local rng = Random.new()
local function roll(): number
	return rng:NextNumber()
end

local function isIdle(lane: Lane): boolean
	return BattleRewards.idleMultiplier(os.clock() - lane.lastActivity) < 1
end

local function newRun(): InfiniteRun
	return {
		elapsed = 0,
		kills = 0,
		bosses = 0,
		coins = 0,
		fragments = 0,
		pendingCoins = 0,
		creditTimer = BattleRewardConfig.INFINITE.CREDIT_INTERVAL,
		nextBossRank = 1,
		warned = false,
		level = 0,
		finished = false,
	}
end

-- Verse les pièces en attente (paquet) ; renvoie le montant versé
local function flushCoins(run: InfiniteRun, player: Player)
	if run.pendingCoins <= 0 then
		return
	end
	local amount = run.pendingCoins
	run.pendingCoins = 0
	local paid = BattleNet.grant(player, amount, 0, "Mode infini")
	run.coins += paid
	local data = DataService.get(player)
	if data then
		data.infinite.coinsEarned += paid
		DataService.markDirty(player)
	end
end

local function grantFragments(run: InfiniteRun, player: Player, amount: number, reason: string)
	if amount <= 0 then
		return
	end
	local _, paid = BattleNet.grant(player, 0, amount, reason)
	run.fragments += paid
	local data = DataService.get(player)
	if data then
		data.infinite.fragmentsEarned += paid
		DataService.markDirty(player)
	end
end

-- Enregistre les records et statistiques de la partie (une seule fois)
local function finishRun(lane: Lane, player: Player): InfiniteRun?
	local run = lane.run
	if run == nil or run.finished then
		return run
	end
	flushCoins(run, player)
	run.finished = true
	local data = DataService.get(player)
	if data and run.elapsed > 0 then
		local stats = data.infinite
		stats.runs += 1
		stats.totalKills += run.kills
		stats.totalBosses += run.bosses
		stats.bestTime = math.max(stats.bestTime, math.floor(run.elapsed))
		stats.bestKills = math.max(stats.bestKills, run.kills)
		stats.bestBosses = math.max(stats.bestBosses, run.bosses)
		DataService.markDirty(player)
	end
	return run
end

local function startRun(lane: Lane, player: Player)
	lane.run = newRun()
	lane.baseHp = BattleConfig.BASE_HP
	lane.spawnTimer = 0
	lane.boss = nil
	lane.phase = "Running"
	lane.dirty = true
	BattleNet.notice(
		player,
		`♾ Mode infini : tiens le plus longtemps possible ! Premier boss dans {InfiniteConfig.BOSS_FIRST // 60} min.`
	)
end

function InfiniteMode.begin(lane: Lane, player: Player)
	startRun(lane, player)
end

function InfiniteMode.step(lane: Lane, player: Player, dt: number)
	local run = lane.run
	if lane.phase ~= "Running" or run == nil then
		return
	end
	local previousSecond = math.floor(run.elapsed)
	run.elapsed += dt
	if math.floor(run.elapsed) ~= previousSecond then
		lane.dirty = true -- chrono de survie et compte à rebours du boss
	end
	run.level = BattleDifficulty.infiniteLevel(run.elapsed, run.kills, run.bosses)

	-- Apparitions continues (jamais plus de MAX_ENEMIES_PER_LANE à la fois)
	lane.spawnTimer -= dt
	if lane.spawnTimer <= 0 and #lane.enemies < BattleConfig.MAX_ENEMIES_PER_LANE then
		EnemyRuntime.spawn(lane, BattleDifficulty.infiniteEnemy(run.level, roll()))
		lane.spawnTimer = BattleDifficulty.infiniteSpawnInterval(run.level)
		lane.dirty = true
	end

	-- Boss à intervalle régulier, annoncé à l'avance
	local bossAt = BattleDifficulty.infiniteBossTime(run.nextBossRank)
	if not run.warned and run.elapsed >= bossAt - InfiniteConfig.BOSS_WARNING then
		run.warned = true
		local spec = BattleDifficulty.infiniteBoss(run.level, run.nextBossRank)
		local family = BossConfig.get(spec.family)
		BattleNet.event(
			player,
			"BossIncoming",
			if family then family.displayName else "Boss",
			math.max(0, math.ceil(bossAt - run.elapsed)),
			if family then family.ability.text else ""
		)
	end
	if run.elapsed >= bossAt then
		local spec = BattleDifficulty.infiniteBoss(run.level, run.nextBossRank)
		-- lane.boss = dernier boss apparu (affiché) ; les précédents restent dangereux s'ils sont encore en vie
		lane.boss = EnemyRuntime.spawn(lane, spec, 0, BattleDifficulty.infiniteWave(run.level))
		run.nextBossRank += 1
		run.warned = false
		lane.dirty = true
		local family = BossConfig.get(spec.family)
		BattleNet.event(player, "BossSpawned", if family then family.displayName else "Boss")
	end

	-- Versement des pièces par paquets
	run.creditTimer -= dt
	if run.creditTimer <= 0 then
		run.creditTimer = BattleRewardConfig.INFINITE.CREDIT_INTERVAL
		flushCoins(run, player)
		lane.dirty = true
	end
end

function InfiniteMode.onKill(lane: Lane, player: Player, enemy: Enemy)
	local run = lane.run
	if run == nil or run.finished then
		return
	end
	lane.dirty = true
	local idle = isIdle(lane)
	if enemy.spec.boss then
		run.bosses += 1
		local rank = run.bosses
		local reward = BattleRewards.infiniteBoss(rank, run.level, enemy.spec.family, idle, roll)
		local family = BossConfig.get(enemy.spec.family)
		local name = if family then family.displayName else "Boss"
		run.pendingCoins += reward.coins
		flushCoins(run, player)
		grantFragments(run, player, reward.fragments, `Boss vaincu : {name}`)
		lane.baseHp = math.min(BattleConfig.BASE_HP, lane.baseHp + InfiniteConfig.BOSS_KILL_HEAL)
		if lane.boss == enemy then
			lane.boss = nil
		end
		BattleNet.event(player, "BossDefeated", name, reward.coins, reward.fragments, reward.rare)
		return
	end
	run.kills += 1
	local reward = BattleRewards.infiniteKill(enemy.spec.kind, run.level, idle, roll)
	run.pendingCoins += reward.coins
	grantFragments(run, player, reward.fragments, "Mode infini")
end

function InfiniteMode.onDefeat(lane: Lane, player: Player)
	local run = finishRun(lane, player)
	if run == nil then
		return
	end
	local data = DataService.get(player)
	BattleNet.event(player, "RunOver", {
		time = math.floor(run.elapsed),
		kills = run.kills,
		bosses = run.bosses,
		coins = run.coins,
		fragments = run.fragments,
		bestTime = if data then data.infinite.bestTime else 0,
		bestKills = if data then data.infinite.bestKills else 0,
		bestBosses = if data then data.infinite.bestBosses else 0,
	})
end

function InfiniteMode.onRebuilt(lane: Lane, _player: Player)
	lane.phase = "Over"
	lane.baseHp = BattleConfig.BASE_HP
	lane.dirty = true
end

function InfiniteMode.next(lane: Lane, player: Player)
	if lane.phase == "Over" then
		startRun(lane, player)
	end
end

function InfiniteMode.finish(lane: Lane, player: Player)
	finishRun(lane, player)
	lane.run = nil
end

function InfiniteMode.fill(lane: Lane, _player: Player, state: { [string]: any })
	local run = lane.run
	if run == nil then
		return
	end
	state.run = {
		elapsed = math.floor(run.elapsed),
		kills = run.kills,
		bosses = run.bosses,
		coins = run.coins + run.pendingCoins,
		fragments = run.fragments,
		level = math.floor(run.level),
		nextBossIn = math.max(0, math.ceil(BattleDifficulty.infiniteBossTime(run.nextBossRank) - run.elapsed)),
		idle = isIdle(lane),
	}
end

return InfiniteMode
