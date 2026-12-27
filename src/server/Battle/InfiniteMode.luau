--!strict
-- InfiniteMode : mode Infini (farming) du champ de bataille.
-- Setup (pose) -> « Commencer » -> Running : ennemis en continu (famille selon le niveau, puis Chaos), boss à intervalle
-- régulier (annoncés). Le niveau part de la puissance de l'équipe posée, puis monte avec le temps et les boss, sans
-- plafond : aucune équipe n'est invincible. Base détruite -> écran de résultat (Over) -> « Rejouer ».
-- Les gains sont versés pendant la partie (pièces par paquets) : une défaite ne retire rien.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattleConfig = require(ReplicatedStorage.Shared.Config.BattleConfig)
local BattleDifficulty = require(ReplicatedStorage.Shared.Modules.BattleDifficulty)
local BattleLogic = require(ReplicatedStorage.Shared.Modules.BattleLogic)
local BattleNet = require(script.Parent.BattleNet)
local BattleRewardConfig = require(ReplicatedStorage.Shared.Config.BattleRewardConfig)
local BattleRewards = require(ReplicatedStorage.Shared.Modules.BattleRewards)
local BattleTypes = require(script.Parent.BattleTypes)
local BossConfig = require(ReplicatedStorage.Shared.Config.BossConfig)
local DataService = require(script.Parent.Parent.Services.DataService)
local EnemyRuntime = require(script.Parent.EnemyRuntime)
local InfiniteConfig = require(ReplicatedStorage.Shared.Config.InfiniteConfig)
local PremiumGachaService = require(script.Parent.Parent.Services.PremiumGachaService)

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

-- Dégâts par seconde de toute l'équipe posée
local function teamPower(lane: Lane): number
	local power = 0
	for _, slot in lane.slots do
		if slot.monsterId ~= "" then
			power += BattleLogic.power(
				slot.stats or BattleLogic.defenderStats(slot.rarity, slot.level, slot.mutation, slot.rank)
			)
		end
	end
	return power
end

local function startLevel(lane: Lane): number
	return BattleDifficulty.infiniteStartLevel(teamPower(lane))
end

local function newRun(lane: Lane): InfiniteRun
	local start = startLevel(lane)
	return {
		elapsed = 0,
		kills = 0,
		bosses = 0,
		coins = 0,
		pendingCoins = 0,
		creditTimer = BattleRewardConfig.INFINITE.CREDIT_INTERVAL,
		nextBossRank = 1,
		incoming = nil,
		base = start,
		level = start,
		stage = "",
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
	-- Sans bruit : un versement toutes les quelques secondes pendant toute la partie
	local paid = BattleNet.grant(player, amount, "Endless Mode", true)
	run.coins += paid
	local data = DataService.get(player)
	if data then
		data.infinite.coinsEarned += paid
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
		stats.bestLevel = math.max(stats.bestLevel, math.floor(run.level))
		DataService.markDirty(player)
		PremiumGachaService.refresh(player) -- record affiché dans l'onglet des cordes
	end
	return run
end

local function startRun(lane: Lane, player: Player)
	lane.run = newRun(lane)
	lane.baseHp = BattleConfig.BASE_HP
	lane.spawnTimer = 0
	lane.boss = nil
	lane.phase = "Running"
	lane.dirty = true
	BattleNet.notice(
		player,
		`:infinity: Endless Mode: your team starts at level {startLevel(lane)}. First boss in {InfiniteConfig.BOSS_FIRST}s!`
	)
end

function InfiniteMode.begin(lane: Lane, player: Player)
	startRun(lane, player)
end

-- Noms des boss, « A & B » pour un duo
local function bossNames(specs: { BattleDifficulty.EnemySpec }): string
	local names = {}
	for _, spec in specs do
		local family = BossConfig.get(spec.family)
		table.insert(names, if family then family.displayName else "Boss")
	end
	return table.concat(names, " & ")
end

-- Une fois par seconde : chrono, et niveau relevé si l'équipe a été renforcée en cours de partie (sinon, commencer avec un
-- monstre faible puis poser les plus forts donnerait une longue partie sans danger)
local function everySecond(lane: Lane, player: Player, run: InfiniteRun)
	lane.dirty = true
	run.base += math.max(0, startLevel(lane) - run.level)
	PremiumGachaService.reachLevel(player, run.level)
end

function InfiniteMode.step(lane: Lane, player: Player, dt: number)
	local run = lane.run
	if lane.phase ~= "Running" or run == nil then
		return
	end
	local previousSecond = math.floor(run.elapsed)
	run.elapsed += dt
	if math.floor(run.elapsed) ~= previousSecond then
		everySecond(lane, player, run)
	end
	run.level = BattleDifficulty.infiniteLevel(run.base, run.elapsed, run.bosses)
	local stage = BattleDifficulty.infiniteStage(run.level)
	if stage ~= run.stage then
		run.stage = stage
		BattleNet.event(player, "InfiniteStage", stage, math.floor(run.level))
	end

	-- Apparitions continues (jamais plus de MAX_ENEMIES_PER_LANE à la fois)
	lane.spawnTimer -= dt
	if lane.spawnTimer <= 0 and #lane.enemies < BattleConfig.MAX_ENEMIES_PER_LANE then
		EnemyRuntime.spawn(lane, BattleDifficulty.infiniteEnemy(run.level, roll))
		lane.spawnTimer = BattleDifficulty.infiniteSpawnInterval(run.level)
		lane.dirty = true
	end

	-- Boss à intervalle régulier, annoncé à l'avance
	local bossAt = BattleDifficulty.infiniteBossTime(run.nextBossRank)
	local incoming = run.incoming
	if incoming == nil and run.elapsed >= bossAt - InfiniteConfig.BOSS_WARNING then
		local specs = BattleDifficulty.infiniteBosses(run.level, run.nextBossRank)
		run.incoming = specs
		local family = BossConfig.get(specs[1].family)
		BattleNet.event(
			player,
			"BossIncoming",
			bossNames(specs),
			math.max(0, math.ceil(bossAt - run.elapsed)),
			if family and #specs == 1 then family.ability.text else ""
		)
	elseif incoming and run.elapsed >= bossAt then
		for _, spec in incoming do
			-- lane.boss = dernier boss apparu (affiché) ; les autres restent dangereux s'ils sont encore en vie
			lane.boss = EnemyRuntime.spawn(lane, spec, 0, BattleDifficulty.infiniteStrength(run.level))
		end
		run.nextBossRank += 1
		run.incoming = nil
		lane.dirty = true
		BattleNet.event(player, "BossSpawned", bossNames(incoming))
	end

	-- Versement des pièces par paquets
	run.creditTimer -= dt
	if run.creditTimer <= 0 then
		run.creditTimer = BattleRewardConfig.INFINITE.CREDIT_INTERVAL
		flushCoins(run, player)
		lane.dirty = true
	end
end

-- Boss vaincu : Étoiles des paliers de niveau jamais payés (une seule fois chacun, sauvegardés)
local function payStars(player: Player, level: number)
	local data = DataService.get(player)
	if data == nil then
		return
	end
	local stars, milestones = BattleRewards.infiniteStars(level, data.infinite.starMilestones)
	if stars <= 0 then
		return
	end
	data.infinite.starMilestones = milestones
	local reached = milestones * BattleRewardConfig.INFINITE.STAR_EVERY
	PremiumGachaService.grantStars(player, stars, `Endless level {reached}`, true)
	BattleNet.event(player, "StarMilestone", reached, stars)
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
		local reward = BattleRewards.infiniteBoss(rank, run.level, enemy.spec.family, idle)
		local family = BossConfig.get(enemy.spec.family)
		local name = if family then family.displayName else "Boss"
		run.pendingCoins += reward.coins
		flushCoins(run, player)
		payStars(player, run.level)
		lane.baseHp = math.min(BattleConfig.BASE_HP, lane.baseHp + InfiniteConfig.BOSS_KILL_HEAL)
		if lane.boss == enemy then
			lane.boss = nil
			for _, other in lane.enemies do
				if other.alive and other.spec.boss then
					lane.boss = other -- l'autre boss d'un duo
				end
			end
		end
		BattleNet.event(player, "BossDefeated", name, reward.coins)
		return
	end
	run.kills += 1
	local reward = BattleRewards.infiniteKill(enemy.spec.kind, run.level, idle, enemy.spec.champion)
	run.pendingCoins += reward.coins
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
		level = math.floor(run.level),
		bestLevel = if data then data.infinite.bestLevel else 0,
		bestTime = if data then data.infinite.bestTime else 0,
		bestKills = if data then data.infinite.bestKills else 0,
		bestBosses = if data then data.infinite.bestBosses else 0,
		starMilestones = if data then data.infinite.starMilestones else 0,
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
	if lane.phase == "Setup" or lane.phase == "Over" then
		state.startLevel = startLevel(lane)
	end
	if run == nil then
		return
	end
	state.run = {
		elapsed = math.floor(run.elapsed),
		kills = run.kills,
		bosses = run.bosses,
		coins = run.coins + run.pendingCoins,
		level = math.floor(run.level),
		nextBossIn = math.max(0, math.ceil(BattleDifficulty.infiniteBossTime(run.nextBossRank) - run.elapsed)),
		idle = isIdle(lane),
	}
end

return InfiniteMode
