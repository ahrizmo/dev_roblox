--!strict
-- BattleDifficulty : règles PURES de difficulté des deux modes du champ de bataille.
-- - Campagne : composition de chaque vague (boss compris), selon le numéro de vague (sans limite). La FORCE d'une vague
--   (campaignStrength) remplace son numéro dans toutes les formules de stats.
-- - Infini : niveau de difficulté (temps, éliminations, boss), type de chaque apparition, intervalle, boss.
-- Les deux modes partagent les formules de base (BattleConfig) : un ennemi du niveau infini L a les stats d'un
-- ennemi de force 1 + L × WAVE_PER_LEVEL. Tout est plafonné (PV, vitesse, dégâts, résistance).
-- Aucune API Roblox : testé automatiquement (Lune, CI). Le hasard est injecté (rng() dans [0, 1[).

local BattleConfig = require(script.Parent.Parent.Config.BattleConfig)
local BossConfig = require(script.Parent.Parent.Config.BossConfig)
local CampaignConfig = require(script.Parent.Parent.Config.CampaignConfig)
local InfiniteConfig = require(script.Parent.Parent.Config.InfiniteConfig)

export type EnemySpec = {
	kind: string, -- clé de BattleConfig.ENEMY_KINDS, ou "Boss"
	hp: number,
	speed: number, -- studs/s
	damage: number, -- PV retirés à la base s'il passe la ligne
	armor: number, -- part des dégâts ignorée (0..ARMOR_MAX)
	size: number,
	boss: boolean,
	family: string, -- id de BossConfig si boss, sinon ""
}

export type BaseStats = {
	hp: number,
	speed: number,
	damage: number,
	armor: number,
}

type KindWeight = { read kind: string, read weight: number, read from: number }

type Era = {
	read first: number,
	read last: number,
	read KIND_WEIGHTS: { KindWeight },
	read BOSSES: { { read family: string, read from: number } },
}

local BattleDifficulty = {}

-- PV des ennemis selon la force : ils suivent la puissance par zone des monstres (BattleConfig.ZONE_POWER). × 1 jusqu'à la
-- fin de la 1re zone, puis montée régulière : × ZONE_POWER à la fin de la 2e, × ZONE_POWER² à la fin de la 3e...
-- Le joueur a donc toute la zone pour capturer ses monstres. Les points de CampaignConfig.DIFFICULTY sont les fins de zone.
function BattleDifficulty.zoneFactor(strength: number): number
	local points = CampaignConfig.DIFFICULTY
	if strength <= points[2][2] then
		return 1
	end
	local index = 2
	while index < #points - 1 and strength > points[index + 1][2] do
		index += 1
	end
	local from, to = points[index][2], points[index + 1][2]
	local steps = index - 2 + (strength - from) / (to - from)
	return BattleConfig.ZONE_POWER ^ math.min(steps, BattleConfig.ZONE_POWER_RANKS - 1)
end

-- Stats d'un ennemi « normal » à la vague (ou vague effective) w >= 1, plafonnées
function BattleDifficulty.baseStats(w: number): BaseStats
	local n = math.max(0, w - 1)
	local hp = BattleConfig.ENEMY_HP
		* (1 + BattleConfig.HP_LINEAR * n)
		* BattleConfig.HP_GROWTH ^ n
		* BattleDifficulty.zoneFactor(w)
	return {
		hp = math.min(BattleConfig.HP_MAX, math.floor(hp + 0.5)),
		speed = math.min(BattleConfig.SPEED_MAX, BattleConfig.ENEMY_SPEED + BattleConfig.SPEED_GROWTH * n),
		damage = math.min(
			BattleConfig.DAMAGE_MAX,
			BattleConfig.ENEMY_DAMAGE + math.floor(n / BattleConfig.DAMAGE_STEP)
		),
		armor = math.min(BattleConfig.ARMOR_BASE_MAX, BattleConfig.ARMOR_GROWTH * n),
	}
end

-- Ennemi d'un type donné à la vague effective w
function BattleDifficulty.enemy(kind: string, w: number): EnemySpec
	local def = BattleConfig.ENEMY_KINDS[kind] or BattleConfig.ENEMY_KINDS.Normal
	local base = BattleDifficulty.baseStats(w)
	return {
		kind = if BattleConfig.ENEMY_KINDS[kind] then kind else "Normal",
		hp = math.max(1, math.floor(base.hp * def.hpMult + 0.5)),
		speed = math.min(BattleConfig.SPEED_MAX * 2, base.speed * def.speedMult),
		damage = math.floor(base.damage * def.damageMult + 0.5),
		armor = math.min(BattleConfig.ARMOR_MAX, base.armor + def.armorBonus),
		size = def.size,
		boss = false,
		family = "",
	}
end

-- Tirage pondéré d'un type parmi ceux débloqués au niveau `level`
function BattleDifficulty.pickKind(weights: { KindWeight }, level: number, roll: number): string
	local total = 0
	for _, entry in weights do
		if level >= entry.from then
			total += entry.weight
		end
	end
	local target = roll * total
	local fallback = "Normal"
	for _, entry in weights do
		if level >= entry.from then
			fallback = entry.kind
			target -= entry.weight
			if target < 0 then
				return entry.kind
			end
		end
	end
	return fallback
end

-- Chances exactes de chaque type au niveau `level` (affichage et tests)
function BattleDifficulty.kindOdds(weights: { KindWeight }, level: number): { [string]: number }
	local total = 0
	for _, entry in weights do
		if level >= entry.from then
			total += entry.weight
		end
	end
	local odds = {}
	for _, entry in weights do
		if level >= entry.from and total > 0 then
			odds[entry.kind] = entry.weight / total
		end
	end
	return odds
end

-- Multiplicateur de PV d'un boss à la vague effective w : de `start` (vague 1) à `finish` (vague 1 + ramp), puis stable.
-- Montée en t^power : lente au début (un débutant avec un seul monstre passe les premières vagues), forte ensuite.
function BattleDifficulty.bossHpMult(start: number, finish: number, ramp: number, power: number, w: number): number
	local t = if ramp > 0 then math.clamp((w - 1) / ramp, 0, 1) else 1
	return start + (finish - start) * t ^ power
end

-- Famille n° `index` de la rotation commune (on recommence après la dernière)
local function rotatingFamily(index: number): BossConfig.BossFamily
	local families = BossConfig.FAMILIES
	return families[(index - 1) % #families + 1]
end

local function bossSpec(
	family: BossConfig.BossFamily,
	w: number,
	hpMult: number,
	speedMult: number,
	damage: number
): EnemySpec
	local base = BattleDifficulty.baseStats(w)
	return {
		kind = "Boss",
		hp = math.max(1, math.floor(base.hp * hpMult * family.hpMult + 0.5)),
		speed = base.speed * speedMult * family.speedMult,
		damage = damage,
		armor = base.armor,
		size = family.size,
		boss = true,
		family = family.id,
	}
end

-- ===== Campagne =====

-- Force de la vague : ligne droite entre les points de CampaignConfig.DIFFICULTY, prolongée après le dernier
function BattleDifficulty.campaignStrength(wave: number): number
	local points = CampaignConfig.DIFFICULTY
	local index = 1
	while index < #points - 1 and wave > points[index + 1][1] do
		index += 1
	end
	local from, to = points[index], points[index + 1]
	return math.max(1, from[2] + (to[2] - from[2]) * (wave - from[1]) / (to[1] - from[1]))
end

-- Zone de la vague (rang dans ZoneConfig.getOrdered, 1 = la première) et numéro de la vague dans cette zone
function BattleDifficulty.campaignZone(wave: number): (number, number)
	local size = CampaignConfig.WAVES_PER_ZONE
	return (wave - 1) // size + 1, (wave - 1) % size + 1
end

-- Ennemis de la vague, sans le boss
function BattleDifficulty.campaignCount(wave: number): number
	return math.min(
		CampaignConfig.COUNT_MAX,
		math.floor(
			CampaignConfig.COUNT_BASE + CampaignConfig.COUNT_PER_WAVE * (BattleDifficulty.campaignStrength(wave) - 1)
		)
	)
end

function BattleDifficulty.campaignSpawnInterval(wave: number): number
	return math.max(
		CampaignConfig.SPAWN_INTERVAL_MIN,
		CampaignConfig.SPAWN_INTERVAL
			- CampaignConfig.SPAWN_INTERVAL_STEP * (BattleDifficulty.campaignStrength(wave) - 1)
	)
end

-- Époque (slimes, gobelins…) de la vague, ou nil après la dernière
local function eraAt(wave: number): Era?
	for _, era in CampaignConfig.ERAS do
		if wave >= era.first and wave <= era.last then
			return era
		end
	end
	return nil
end

-- Types possibles à la vague : ceux de son époque, puis les types habituels
function BattleDifficulty.campaignKindWeights(wave: number): { KindWeight }
	local era = eraAt(wave)
	return if era then era.KIND_WEIGHTS else CampaignConfig.KIND_WEIGHTS
end

-- Type d'ennemi rencontré pour la première fois à cette vague d'une époque (annonce au joueur), ou nil
function BattleDifficulty.campaignNewKind(wave: number): string?
	local era = eraAt(wave)
	if era then
		for _, entry in era.KIND_WEIGHTS do
			if entry.from == wave then
				return entry.kind
			end
		end
	end
	return nil
end

-- Ennemis de la vague dans l'ordre d'apparition, le boss au milieu d'eux (BOSS_POSITION)
function BattleDifficulty.campaignWave(wave: number, rng: () -> number): { EnemySpec }
	local list = {}
	local weights = BattleDifficulty.campaignKindWeights(wave)
	local strength = BattleDifficulty.campaignStrength(wave)
	local count = BattleDifficulty.campaignCount(wave)
	for _ = 1, count do
		local kind = BattleDifficulty.pickKind(weights, wave, rng())
		table.insert(list, BattleDifficulty.enemy(kind, strength))
	end
	table.insert(list, math.floor(count * CampaignConfig.BOSS_POSITION) + 1, BattleDifficulty.campaignBoss(wave))
	return list
end

-- Rang du boss de la vague dans la rotation (hors époques) : change toutes les BOSS_FAMILY_EVERY vagues, puis recommence
function BattleDifficulty.campaignBossIndex(wave: number): number
	return math.floor((wave - 1) / CampaignConfig.BOSS_FAMILY_EVERY) + 1
end

local function campaignFamily(wave: number): BossConfig.BossFamily
	local era = eraAt(wave)
	if era then
		for i = #era.BOSSES, 1, -1 do
			local entry = era.BOSSES[i]
			local family = BossConfig.get(entry.family)
			if wave >= entry.from and family then
				return family
			end
		end
	end
	return rotatingFamily(BattleDifficulty.campaignBossIndex(wave))
end

function BattleDifficulty.campaignBoss(wave: number): EnemySpec
	local strength = BattleDifficulty.campaignStrength(wave)
	local speedRamp = math.clamp((strength - 1) / CampaignConfig.BOSS_SPEED_RAMP, 0, 1)
	return bossSpec(
		campaignFamily(wave),
		strength,
		BattleDifficulty.bossHpMult(
			CampaignConfig.BOSS_HP_MULT_START,
			CampaignConfig.BOSS_HP_MULT,
			CampaignConfig.BOSS_HP_RAMP,
			CampaignConfig.BOSS_HP_RAMP_POWER,
			strength
		),
		CampaignConfig.BOSS_SPEED_MULT_START
			+ (CampaignConfig.BOSS_SPEED_MULT - CampaignConfig.BOSS_SPEED_MULT_START) * speedRamp,
		CampaignConfig.BOSS_DAMAGE
	)
end

-- ===== Infini =====

function BattleDifficulty.infiniteLevel(elapsed: number, kills: number, bosses: number): number
	local level = elapsed / 60 * InfiniteConfig.LEVEL_PER_MINUTE
		+ kills * InfiniteConfig.LEVEL_PER_KILL
		+ bosses * InfiniteConfig.LEVEL_PER_BOSS
	return math.clamp(level, 0, InfiniteConfig.LEVEL_MAX)
end

-- Vague de campagne équivalente au niveau infini L
function BattleDifficulty.infiniteWave(level: number): number
	return 1 + level * InfiniteConfig.WAVE_PER_LEVEL
end

function BattleDifficulty.infiniteSpawnInterval(level: number): number
	return math.max(
		InfiniteConfig.SPAWN_INTERVAL_MIN,
		InfiniteConfig.SPAWN_INTERVAL - InfiniteConfig.SPAWN_STEP * level
	)
end

function BattleDifficulty.infiniteEnemy(level: number, roll: number): EnemySpec
	local kind = BattleDifficulty.pickKind(InfiniteConfig.KIND_WEIGHTS, level, roll)
	return BattleDifficulty.enemy(kind, BattleDifficulty.infiniteWave(level))
end

-- Secondes de jeu auxquelles le boss n° rank (1, 2, 3…) arrive
function BattleDifficulty.infiniteBossTime(rank: number): number
	return InfiniteConfig.BOSS_FIRST + InfiniteConfig.BOSS_INTERVAL * (rank - 1)
end

function BattleDifficulty.infiniteBoss(level: number, rank: number): EnemySpec
	local effective = math.min(InfiniteConfig.LEVEL_MAX, level + rank * InfiniteConfig.BOSS_RANK_LEVELS)
	local wave = BattleDifficulty.infiniteWave(effective)
	return bossSpec(
		rotatingFamily(rank),
		wave,
		BattleDifficulty.bossHpMult(
			InfiniteConfig.BOSS_HP_MULT_START,
			InfiniteConfig.BOSS_HP_MULT,
			InfiniteConfig.BOSS_HP_RAMP,
			InfiniteConfig.BOSS_HP_RAMP_POWER,
			wave
		),
		InfiniteConfig.BOSS_SPEED_MULT,
		InfiniteConfig.BOSS_DAMAGE
	)
end

return table.freeze(BattleDifficulty)
