--!strict
-- Simulateur hors ligne du champ de bataille (pur, sans API Roblox) : rejoue les règles du serveur
-- (EnemyRuntime, BattleService.fireDefenders et landShots, CampaignMode, InfiniteMode) sur une voie abstraite pour mesurer
-- jusqu'où tient une composition de défenseurs. Sert à l'équilibrage (tools/sim/battle_sim.luau) et aux tests Lune.
-- Toute modification des règles côté serveur doit être reportée ici, sinon les chiffres de l'équilibrage mentent.

local AttackConfig = require(script.Parent.Parent.Config.AttackConfig)
local AttackShots = require(script.Parent.AttackShots)
local BattleConfig = require(script.Parent.Parent.Config.BattleConfig)
local BattleDifficulty = require(script.Parent.BattleDifficulty)
local BattleLogic = require(script.Parent.BattleLogic)
local CampaignConfig = require(script.Parent.Parent.Config.CampaignConfig)
local EnemyAbilities = require(script.Parent.EnemyAbilities)
local InfiniteConfig = require(script.Parent.Parent.Config.InfiniteConfig)
local MutationLogic = require(script.Parent.MutationLogic)

-- area : rayon des dégâts de zone (0 par défaut) ; delay : secondes entre le départ du coup et l'impact
export type Defender = {
	damage: number,
	range: number,
	cooldown: number,
	mutation: string?,
	area: number?,
	delay: number?,
}

-- Géométrie d'une voie (mesures des bases générées par tools/studio/build_base.luau) : route droite de LENGTH studs
-- de l'apparition à la ligne de défense ; socle n à SLOTS[n].progress studs de l'apparition, décalé de `lateral`.
export type SlotSpot = { progress: number, lateral: number }
export type Geometry = { length: number, slots: { SlotSpot } }

local DEFAULT_GEOMETRY: Geometry = {
	length = 242, -- grotte Z −513 -> ligne de défense Z −271
	-- ordre de déblocage : alternance gauche / droite en partant de la base
	slots = {
		{ progress = 233, lateral = 16 },
		{ progress = 233, lateral = 16 },
		{ progress = 215, lateral = 16 },
		{ progress = 215, lateral = 16 },
		{ progress = 197, lateral = 16 },
		{ progress = 197, lateral = 16 },
		{ progress = 179, lateral = 16 },
		{ progress = 179, lateral = 16 },
	},
}

type SimEnemy = {
	spec: BattleDifficulty.EnemySpec,
	hp: number,
	maxHp: number,
	progress: number,
	alive: boolean,
	minionWave: number,
	abilityTimer: number,
	abilityLeft: number,
	blocks: number,
	charges: number,
	status: MutationLogic.Status,
	court: { SimEnemy }, -- sujets appelés par un roi (Court)
}

type SimSlot = { stats: Defender, progress: number, lateral: number, cooldown: number }

type Sim = {
	geometry: Geometry,
	slots: { SimSlot },
	enemies: { SimEnemy },
	shots: { AttackShots.Shot },
	baseHp: number,
	poison: EnemyAbilities.Poison,
	destroyed: boolean,
	bossLeaked: boolean,
	kills: number,
}

local DT = 0.1

local BattleSim = {}

BattleSim.DEFAULT_GEOMETRY = DEFAULT_GEOMETRY
BattleSim.DT = DT

local function newSim(defenders: { Defender }, geometry: Geometry?): Sim
	local geo = geometry or DEFAULT_GEOMETRY
	local slots = {}
	for index, stats in defenders do
		local spot = geo.slots[index]
		if spot == nil then
			break
		end
		table.insert(slots, { stats = stats, progress = spot.progress, lateral = spot.lateral, cooldown = 0 })
	end
	return {
		geometry = geo,
		slots = slots,
		enemies = {},
		shots = {},
		baseHp = BattleConfig.BASE_HP,
		poison = EnemyAbilities.newPoison(),
		destroyed = false,
		bossLeaked = false,
		kills = 0,
	}
end

local function spawn(sim: Sim, spec: BattleDifficulty.EnemySpec, progress: number?, minionWave: number?): SimEnemy
	local enemy: SimEnemy = {
		spec = spec,
		hp = spec.hp,
		maxHp = spec.hp,
		progress = progress or 0,
		alive = true,
		minionWave = minionWave or 1,
		abilityTimer = 0,
		abilityLeft = 0,
		blocks = EnemyAbilities.shieldHits(spec),
		charges = EnemyAbilities.charges(spec),
		status = MutationLogic.newStatus(),
		court = {},
	}
	local ability = EnemyAbilities.of(spec)
	if ability then
		enemy.abilityTimer = ability.every
	end
	table.insert(sim.enemies, enemy)
	return enemy
end

local function stepAbility(sim: Sim, enemy: SimEnemy, dt: number)
	local ability = EnemyAbilities.of(enemy.spec)
	if ability == nil then
		return
	end
	if ability.kind == "Regen" then
		enemy.hp = math.min(enemy.maxHp, enemy.hp + enemy.maxHp * ability.amount * dt)
		return
	end
	if enemy.abilityLeft > 0 then
		enemy.abilityLeft = math.max(0, enemy.abilityLeft - dt)
		if enemy.abilityLeft == 0 and ability.kind == "Court" then
			local absorbed = 0
			for _, courtier in enemy.court do
				local index = table.find(sim.enemies, courtier)
				if courtier.alive and index then
					courtier.alive = false
					table.remove(sim.enemies, index)
					absorbed += 1
				end
			end
			table.clear(enemy.court)
			EnemyAbilities.absorb(enemy :: any, absorbed, ability)
		end
		return
	end
	if ability.every <= 0 then
		return
	end
	enemy.abilityTimer -= dt
	if enemy.abilityTimer > 0 then
		return
	end
	enemy.abilityTimer = ability.every
	if ability.kind == "Heal" then
		EnemyAbilities.heal(enemy :: any, sim.enemies :: any, ability)
		return
	end
	if EnemyAbilities.isCall(ability) then
		for i = 1, ability.count do
			if #sim.enemies >= BattleConfig.MAX_ENEMIES_PER_LANE then
				break
			end
			local spec = if ability.kind == "Court"
				then EnemyAbilities.courtier(enemy :: any, ability)
				else EnemyAbilities.minion(ability, enemy.minionWave, enemy.spec.hpScale)
			local minion = spawn(sim, spec, EnemyAbilities.minionProgress(enemy :: any, i, sim.geometry.length))
			if ability.kind == "Court" then
				table.insert(enemy.court, minion)
			end
		end
	end
	if ability.duration > 0 and not EnemyAbilities.isOneShot(ability) then
		enemy.abilityLeft = ability.duration
	end
end

-- Un pas de simulation (même ordre que BattleService.stepLane : capacités, déplacement et fuites, tirs, nettoyage).
-- Renvoie les ennemis éliminés pendant ce pas.
local function step(sim: Sim, dt: number): { SimEnemy }
	for _, enemy in table.clone(sim.enemies) do
		if enemy.alive then
			stepAbility(sim, enemy, dt)
		end
	end
	local sources = EnemyAbilities.hasteSources(sim.enemies :: any)
	for i = #sim.enemies, 1, -1 do
		local enemy = sim.enemies[i]
		enemy.progress += EnemyAbilities.speed(enemy :: any, sources) * MutationLogic.speedFactor(
			enemy.status,
			enemy.spec.boss
		) * dt
		if enemy.progress >= sim.geometry.length then
			enemy.alive = false -- les coups en vol vers lui sont perdus
			table.remove(sim.enemies, i)
			if enemy.spec.boss then
				sim.destroyed = true
				sim.bossLeaked = true
				return {}
			end
			EnemyAbilities.applyLeak(sim.poison, enemy.spec)
			sim.baseHp = math.max(0, sim.baseHp - enemy.spec.damage)
			if sim.baseHp <= 0 then
				sim.destroyed = true
				return {}
			end
		end
	end

	sim.baseHp = math.max(0, sim.baseHp - EnemyAbilities.stepPoison(sim.poison, dt))
	if sim.baseHp <= 0 then
		sim.destroyed = true
		return {}
	end

	local killed = {}
	if #sim.enemies == 0 then
		for _, slot in sim.slots do
			slot.cooldown = math.max(0, slot.cooldown - dt)
		end
		return killed
	end
	for _, enemy in sim.enemies do
		local burn = MutationLogic.stepStatus(enemy.status, dt)
		enemy.hp -= burn
		if burn > 0 and enemy.alive and EnemyAbilities.afterHurt(enemy :: any) then
			table.insert(killed, enemy)
		end
	end
	AttackShots.step(sim.shots, sim.enemies :: any, dt, function(unit, shot, damage)
		if not unit.alive then
			return
		end
		local enemy = (unit :: any) :: SimEnemy
		local dealt = damage
		if not MutationLogic.ignoresArmor(shot.mutation) then
			dealt = BattleLogic.applyArmor(dealt, EnemyAbilities.armor(unit, sim.enemies :: any))
				* EnemyAbilities.blockHit(unit)
		end
		enemy.hp -= dealt
		MutationLogic.applyHit(enemy.status, shot.mutation, dealt)
		if EnemyAbilities.afterHurt(unit) then
			table.insert(killed, enemy)
		end
	end)
	-- Candidats sur un repère où la route est l'axe x et le socle à (progress, lateral)
	local candidates: { BattleLogic.TargetCandidate } = {}
	for index, enemy in sim.enemies do
		candidates[index] = {
			x = enemy.progress,
			z = 0,
			progress = enemy.progress,
			alive = EnemyAbilities.isTargetable(enemy :: any) and not AttackShots.isDoomed(sim.shots, enemy :: any),
		}
	end
	for _, slot in sim.slots do
		slot.cooldown -= dt
		if slot.cooldown <= 0 then
			local target = BattleLogic.pickTarget(slot.progress, slot.lateral, slot.stats.range, candidates)
			if target then
				local enemy = sim.enemies[target]
				slot.cooldown = slot.stats.cooldown
				local stats = slot.stats
				local units = sim.enemies :: any
				AttackShots.launch(
					sim.shots,
					enemy :: any,
					units,
					stats.damage,
					stats.mutation or "",
					stats.area or 0,
					stats.delay or 0
				)
				if AttackShots.isDoomed(sim.shots, enemy :: any) then
					candidates[target].alive = false
				end
			end
		end
	end
	EnemyAbilities.detonate(killed :: any, sim.enemies :: any)
	for i = #sim.enemies, 1, -1 do
		if not sim.enemies[i].alive then
			table.remove(sim.enemies, i)
		end
	end
	for _, enemy in killed do
		local pieces = EnemyAbilities.split(enemy :: any)
		for i, spec in pieces do
			if #sim.enemies < BattleConfig.MAX_ENEMIES_PER_LANE then
				spawn(sim, spec, EnemyAbilities.splitProgress(enemy :: any, i, #pieces, sim.geometry.length))
			end
		end
	end
	sim.kills += #killed
	return killed
end

export type WaveResult = {
	won: boolean,
	baseHp: number, -- PV restants (0 si détruite)
	duration: number, -- secondes simulées
	bossLeaked: boolean, -- défaite parce que le boss est passé
}

-- Une vague de campagne complète, boss compris : gagnée quand il ne reste plus d'ennemi. rng : générateur [0, 1).
function BattleSim.campaignWave(
	defenders: { Defender },
	wave: number,
	rng: () -> number,
	geometry: Geometry?
): WaveResult
	local sim = newSim(defenders, geometry)
	local queue = BattleDifficulty.campaignWave(wave, rng)
	local strength = BattleDifficulty.campaignStrength(wave)
	local spawnTimer = 0
	local time = 0
	local limit = 1800 -- garde-fou : une vague ne dure jamais 30 min
	while time < limit do
		time += DT
		spawnTimer -= DT
		if #queue > 0 then
			if spawnTimer <= 0 and #sim.enemies < BattleConfig.MAX_ENEMIES_PER_LANE then
				spawn(sim, table.remove(queue, 1) :: BattleDifficulty.EnemySpec, 0, strength)
				spawnTimer = BattleDifficulty.campaignSpawnInterval(wave)
			end
		elseif #sim.enemies == 0 then
			return { won = true, baseHp = sim.baseHp, duration = time, bossLeaked = false }
		end
		step(sim, DT)
		if sim.destroyed then
			return { won = false, baseHp = 0, duration = time, bossLeaked = sim.bossLeaked }
		end
	end
	return { won = false, baseHp = sim.baseHp, duration = time, bossLeaked = false }
end

export type CampaignResult = {
	maxWave: number, -- dernière vague validée (0 = aucune)
	failedBy: string, -- "boss" | "leaks" | "limit" : cause de l'échec à maxWave + 1
}

-- Vagues de campagne à la suite à partir de la vague 1, jusqu'au premier échec ou maxWave.
function BattleSim.campaign(
	defenders: { Defender },
	rng: () -> number,
	maxWave: number?,
	geometry: Geometry?
): CampaignResult
	local cap = math.min(maxWave or CampaignConfig.LAST_WAVE, CampaignConfig.LAST_WAVE)
	for wave = 1, cap do
		local result = BattleSim.campaignWave(defenders, wave, rng, geometry)
		if not result.won then
			local cause = if result.duration >= 1800 then "limit" elseif result.bossLeaked then "boss" else "leaks"
			return { maxWave = wave - 1, failedBy = cause }
		end
	end
	return { maxWave = cap, failedBy = "none" }
end

export type InfiniteResult = {
	time: number,
	kills: number,
	bosses: number,
	start: number,
	level: number,
	cleared: number,
}

-- Une partie infinie jusqu'à la défaite (ou `limit` secondes). onKill : appelé à chaque élimination, avec le niveau et
-- le numéro du boss (0 pour un ennemi ordinaire), pour compter les gains. bestLevel : record du joueur (0 par défaut).
function BattleSim.infinite(
	defenders: { Defender },
	rng: () -> number,
	limit: number?,
	geometry: Geometry?,
	onKill: ((spec: BattleDifficulty.EnemySpec, level: number, bossRank: number) -> ())?,
	bestLevel: number?
): InfiniteResult
	local sim = newSim(defenders, geometry)
	local cap = limit or 3600
	local elapsed = 0
	local spawnTimer = 0
	local bosses = 0
	local nextBossRank = 1
	local start = BattleDifficulty.infiniteStart(bestLevel or 0)
	local level = start
	local cleared = start -- record : niveau gagné en battant un boss
	while elapsed < cap do
		elapsed += DT
		level = BattleDifficulty.infiniteLevel(start, elapsed, bosses)
		spawnTimer -= DT
		if spawnTimer <= 0 and #sim.enemies < BattleConfig.MAX_ENEMIES_PER_LANE then
			spawn(sim, BattleDifficulty.infiniteEnemy(level, rng))
			spawnTimer = BattleDifficulty.infiniteSpawnInterval(level)
		end
		if elapsed >= BattleDifficulty.infiniteBossTime(nextBossRank) then
			for _, spec in BattleDifficulty.infiniteBosses(level, nextBossRank) do
				spawn(sim, spec, 0, BattleDifficulty.infiniteStrength(level))
			end
			nextBossRank += 1
		end
		local killed = step(sim, DT)
		if sim.destroyed then
			break
		end
		for _, enemy in killed do
			if enemy.spec.boss then
				bosses += 1
				cleared = math.floor(BattleDifficulty.infiniteLevel(start, elapsed, bosses))
				sim.baseHp = math.min(BattleConfig.BASE_HP, sim.baseHp + InfiniteConfig.BOSS_KILL_HEAL)
			end
			if onKill then
				onKill(enemy.spec, level, if enemy.spec.boss then bosses else 0)
			end
		end
	end
	return { time = elapsed, kills = sim.kills, bosses = bosses, start = start, level = level, cleared = cleared }
end

-- Défenseurs d'une liste de raretés, tous au niveau `level` (1 par défaut) et de même mutation : mêmes stats que le serveur.
-- area : rayon de zone commun (0 = cible seule, comme la plupart des monstres). Délai d'impact : moyenne des attaques.
-- rank : rang de zone commun (ZonePower, 1 par défaut).
function BattleSim.defendersFor(
	rarities: { string },
	level: number?,
	mutation: string?,
	area: number?,
	rank: number?
): { Defender }
	local list = {}
	for _, rarity in rarities do
		local stats = BattleLogic.defenderStats(rarity, level, mutation, rank)
		table.insert(list, {
			damage = stats.damage,
			range = stats.range,
			cooldown = stats.cooldown,
			mutation = mutation,
			area = area,
			delay = 0.4 * AttackConfig.duration(stats.cooldown) + 0.15,
		})
	end
	return list
end

return table.freeze(BattleSim)
