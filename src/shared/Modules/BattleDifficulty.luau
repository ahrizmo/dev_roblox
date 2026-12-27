--!strict
-- BattleDifficulty : règles PURES de difficulté des deux modes du champ de bataille.
-- - Campagne : composition de chaque vague (boss compris), selon le numéro de vague (sans limite). La FORCE d'une vague
--   (campaignStrength) remplace son numéro dans toutes les formules de stats.
-- - Infini : niveau de départ selon l'équipe, niveau en cours (temps, boss), type de chaque apparition, boss.
-- Les deux modes partagent les formules de base (BattleConfig), plafonnées ; un niveau infini vaut une vague de Campagne.
-- Seuls les PV du Chaos (infiniteHpScale) n'ont pas de plafond.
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
	champion: boolean?, -- Infini : version renforcée d'un ennemi ordinaire
	hpScale: number?, -- Infini : multiplicateur de PV du Chaos, repris par les sbires appelés (1 par défaut)
}

export type BaseStats = {
	hp: number,
	speed: number,
	damage: number,
	armor: number,
}

type KindWeight = { read kind: string, read weight: number, read from: number }

type Era = {
	read displayName: string,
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

-- Vitesse d'un boss (× celle d'un ennemi normal) selon la force : lourd au début, normale après la rampe
local function campaignBossSpeed(strength: number): number
	local t = math.clamp((strength - 1) / CampaignConfig.BOSS_SPEED_RAMP, 0, 1)
	return CampaignConfig.BOSS_SPEED_MULT_START
		+ (CampaignConfig.BOSS_SPEED_MULT - CampaignConfig.BOSS_SPEED_MULT_START) * t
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

-- Robustesse de la Campagne : multiplicateur de PV de la vague, en plus de sa force
function BattleDifficulty.campaignToughness(wave: number): number
	local points = CampaignConfig.TOUGHNESS
	for index = 2, #points do
		local from, to = points[index - 1], points[index]
		if wave <= to[1] then
			return from[2] + (to[2] - from[2]) * math.max(0, wave - from[1]) / (to[1] - from[1])
		end
	end
	return points[#points][2]
end

local function toughen(spec: EnemySpec, wave: number): EnemySpec
	spec.hp = math.max(1, math.floor(spec.hp * BattleDifficulty.campaignToughness(wave) + 0.5))
	return spec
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
		table.insert(list, toughen(BattleDifficulty.enemy(kind, strength), wave))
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
	local spec = bossSpec(
		campaignFamily(wave),
		strength,
		BattleDifficulty.bossHpMult(
			CampaignConfig.BOSS_HP_MULT_START,
			CampaignConfig.BOSS_HP_MULT,
			CampaignConfig.BOSS_HP_RAMP,
			CampaignConfig.BOSS_HP_RAMP_POWER,
			strength
		),
		campaignBossSpeed(strength),
		CampaignConfig.BOSS_DAMAGE
	)
	return toughen(spec, wave)
end

-- ===== Infini =====
-- Niveau L = vague L de la Campagne ; au-delà de LAST_WAVE, le Chaos (InfiniteConfig).

-- Niveau en cours. base : niveau de départ
function BattleDifficulty.infiniteLevel(base: number, elapsed: number, bosses: number): number
	local level = base + elapsed / 60 * InfiniteConfig.LEVEL_PER_MINUTE + bosses * InfiniteConfig.LEVEL_PER_BOSS
	return math.clamp(level, 1, InfiniteConfig.LEVEL_MAX)
end

function BattleDifficulty.isChaos(level: number): boolean
	return level >= CampaignConfig.LAST_WAVE + 1
end

-- Force des formules communes : arrêtée à la fin de la Campagne, seuls les PV montent ensuite (infiniteHpScale)
function BattleDifficulty.infiniteStrength(level: number): number
	return BattleDifficulty.campaignStrength(math.min(level, CampaignConfig.LAST_WAVE))
end

-- Multiplicateur de PV du Chaos (1 avant), sans plafond
function BattleDifficulty.infiniteHpScale(level: number): number
	return InfiniteConfig.CHAOS_HP_GROWTH ^ math.max(0, level - CampaignConfig.LAST_WAVE)
end

local function infiniteBossHpMult(level: number): number
	local strength = BattleDifficulty.infiniteStrength(level)
	local from = InfiniteConfig.BOSS_LATE_FROM
	local late = math.clamp((level - from) / (CampaignConfig.LAST_WAVE - from), 0, 1)
	return (InfiniteConfig.BOSS_HP + (InfiniteConfig.BOSS_HP_LATE - InfiniteConfig.BOSS_HP) * late)
		* BattleDifficulty.bossHpMult(
			CampaignConfig.BOSS_HP_MULT_START,
			CampaignConfig.BOSS_HP_MULT,
			CampaignConfig.BOSS_HP_RAMP,
			CampaignConfig.BOSS_HP_RAMP_POWER,
			strength
		)
end

-- PV d'un boss moyen au niveau `level` : la mesure de la difficulté
local function infiniteToughness(level: number): number
	local strength = BattleDifficulty.infiniteStrength(level)
	return BattleDifficulty.baseStats(strength).hp * infiniteBossHpMult(level) * BattleDifficulty.infiniteHpScale(level)
end

-- Niveau de départ d'une équipe de puissance `power` (dégâts par seconde de tous les monstres posés)
function BattleDifficulty.infiniteStartLevel(power: number): number
	local low, high = 1, InfiniteConfig.LEVEL_MAX
	while low < high do
		local middle = (low + high + 1) // 2
		local t = math.min(1, middle / InfiniteConfig.START_RAMP)
		local seconds = InfiniteConfig.START_SECONDS_LOW
			+ (InfiniteConfig.START_SECONDS - InfiniteConfig.START_SECONDS_LOW) * t
		if infiniteToughness(middle) <= power * seconds then
			low = middle
		else
			high = middle - 1
		end
	end
	return low
end

local chaosWeights: { KindWeight } = {}
local finalBosses: { string } = {} -- boss final de chaque famille, dans l'ordre des mondes
for _, era in CampaignConfig.ERAS do
	for _, entry in era.KIND_WEIGHTS do
		table.insert(chaosWeights, { kind = entry.kind, weight = entry.weight, from = 0 })
	end
	table.insert(finalBosses, era.BOSSES[#era.BOSSES].family)
end

-- Types possibles au niveau `level` : ceux de la famille en cours, ou toutes les familles dans le Chaos
function BattleDifficulty.infiniteKindWeights(level: number): { KindWeight }
	local era = eraAt(math.floor(level))
	return if era then era.KIND_WEIGHTS else chaosWeights
end

-- Famille en cours : id de l'époque, ou "Chaos" (annonce au joueur : InfiniteConfig et CampaignConfig)
function BattleDifficulty.infiniteStage(level: number): string
	local era = eraAt(math.floor(level))
	return if era then era.displayName else InfiniteConfig.CHAOS_NAME
end

function BattleDifficulty.infiniteSpawnInterval(level: number): number
	local t = math.clamp((level - 1) / (InfiniteConfig.SPAWN_RAMP - 1), 0, 1)
	return math.max(
		InfiniteConfig.SPAWN_INTERVAL_MIN,
		InfiniteConfig.SPAWN_INTERVAL + (InfiniteConfig.SPAWN_INTERVAL_MIN - InfiniteConfig.SPAWN_INTERVAL) * t
	)
end

function BattleDifficulty.infiniteChampionChance(level: number): number
	if level < InfiniteConfig.CHAMPION_FROM then
		return 0
	end
	return if BattleDifficulty.isChaos(level)
		then InfiniteConfig.CHAMPION_CHANCE_CHAOS
		else InfiniteConfig.CHAMPION_CHANCE
end

local function scaled(spec: EnemySpec, level: number): EnemySpec
	local scale = BattleDifficulty.infiniteHpScale(level)
	spec.hp = math.max(1, math.floor(spec.hp * scale + 0.5))
	spec.hpScale = scale
	return spec
end

-- Prochain ennemi au niveau `level` : Voleur doré, ou un type de la famille en cours, parfois Champion
function BattleDifficulty.infiniteEnemy(level: number, rng: () -> number): EnemySpec
	local strength = BattleDifficulty.infiniteStrength(level)
	if rng() < InfiniteConfig.TREASURE_CHANCE then
		return scaled(BattleDifficulty.enemy("Treasure", strength), level)
	end
	local kind = BattleDifficulty.pickKind(BattleDifficulty.infiniteKindWeights(level), level, rng())
	local spec = scaled(BattleDifficulty.enemy(kind, strength), level)
	if rng() < BattleDifficulty.infiniteChampionChance(level) then
		spec.champion = true
		spec.hp *= InfiniteConfig.CHAMPION_HP
		spec.damage *= InfiniteConfig.CHAMPION_DAMAGE
		spec.speed *= InfiniteConfig.CHAMPION_SPEED
		spec.size *= InfiniteConfig.CHAMPION_SIZE
	end
	return spec
end

-- Secondes de jeu auxquelles le boss n° rank (1, 2, 3…) arrive
function BattleDifficulty.infiniteBossTime(rank: number): number
	return InfiniteConfig.BOSS_FIRST + InfiniteConfig.BOSS_INTERVAL * (rank - 1)
end

local function infiniteFamily(level: number, rank: number): BossConfig.BossFamily
	local era = eraAt(math.floor(level))
	local id: string
	if era == nil then
		id = finalBosses[(rank - 1) % #finalBosses + 1]
	elseif rank % InfiniteConfig.BOSS_FINAL_EVERY == 0 then
		id = era.BOSSES[#era.BOSSES].family
	else
		-- Les « Grands » : un par type d'ennemi de la famille
		id = era.BOSSES[(rank - 1) % #era.KIND_WEIGHTS + 1].family
	end
	return BossConfig.get(id) :: BossConfig.BossFamily
end

-- Boss n° rank, au niveau `level` : un seul, ou deux dans le Chaos (BOSS_DUO_EVERY)
function BattleDifficulty.infiniteBosses(level: number, rank: number): { EnemySpec }
	local strength = BattleDifficulty.infiniteStrength(level)
	local function make(family: BossConfig.BossFamily, share: number): EnemySpec
		local hpMult = infiniteBossHpMult(level) * share
		return scaled(
			bossSpec(family, strength, hpMult, campaignBossSpeed(strength), CampaignConfig.BOSS_DAMAGE),
			level
		)
	end
	if BattleDifficulty.isChaos(level) and rank % InfiniteConfig.BOSS_DUO_EVERY == 0 then
		local share = InfiniteConfig.BOSS_DUO_HP
		return { make(infiniteFamily(level, rank), share), make(infiniteFamily(level, rank + 1), share) }
	end
	return { make(infiniteFamily(level, rank), 1) }
end

return table.freeze(BattleDifficulty)
