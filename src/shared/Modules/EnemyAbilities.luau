--!strict
-- EnemyAbilities : règles PURES des capacités des ennemis et des boss du champ de bataille (types : BattleConfig).
-- Partagées par le serveur (Battle/EnemyRuntime, BattleService) et le simulateur d'équilibrage (BattleSim), pour que
-- les deux donnent le même résultat. Aucune API Roblox : testé automatiquement (Lune, CI).

local BattleConfig = require(script.Parent.Parent.Config.BattleConfig)
local BattleDifficulty = require(script.Parent.BattleDifficulty)
local BossConfig = require(script.Parent.Parent.Config.BossConfig)

type EnemyAbility = BattleConfig.EnemyAbility
type EnemySpec = BattleDifficulty.EnemySpec

-- Partie d'un ennemi lue (et, pour les PV, modifiée) par ces règles
export type Unit = {
	spec: EnemySpec,
	hp: number,
	maxHp: number,
	progress: number,
	alive: boolean,
	abilityLeft: number,
}

local EnemyAbilities = {}

function EnemyAbilities.of(spec: EnemySpec): EnemyAbility?
	if spec.boss then
		local family = BossConfig.get(spec.family)
		return if family then family.ability else nil
	end
	local kind = BattleConfig.ENEMY_KINDS[spec.kind]
	return if kind then kind.ability else nil
end

-- Capacité à durée en cours (Armor, Phase, Rush, Court), ou nil
function EnemyAbilities.activeKind(unit: Unit): string?
	if unit.abilityLeft <= 0 then
		return nil
	end
	local ability = EnemyAbilities.of(unit.spec)
	return if ability then ability.kind else nil
end

function EnemyAbilities.isTargetable(unit: Unit): boolean
	return unit.alive and EnemyAbilities.activeKind(unit) ~= "Phase"
end

function EnemyAbilities.speed(unit: Unit): number
	if EnemyAbilities.activeKind(unit) == "Rush" then
		return unit.spec.speed * (EnemyAbilities.of(unit.spec) :: EnemyAbility).amount
	end
	return unit.spec.speed
end

-- Résistance : armure de base + Armor en cours + meilleur Rempart d'un autre ennemi proche (jamais cumulés entre eux)
function EnemyAbilities.armor(unit: Unit, units: { Unit }): number
	local armor = unit.spec.armor
	if EnemyAbilities.activeKind(unit) == "Armor" then
		armor += (EnemyAbilities.of(unit.spec) :: EnemyAbility).amount
	end
	local guard = 0
	for _, other in units do
		if other ~= unit and other.alive then
			local ability = EnemyAbilities.of(other.spec)
			if
				ability
				and ability.kind == "Guard"
				and math.abs(other.progress - unit.progress) <= (ability.radius or 0)
			then
				guard = math.max(guard, ability.amount)
			end
		end
	end
	return armor + guard
end

-- Onde de vie (Heal) : soigne les ennemis proches (lui compris), jamais les boss ni au-delà des PV max.
-- Renvoie le nombre d'ennemis réellement soignés.
function EnemyAbilities.heal(source: Unit, units: { Unit }, ability: EnemyAbility): number
	local healed = 0
	for _, unit in units do
		if
			unit.alive
			and not unit.spec.boss
			and unit.hp < unit.maxHp
			and math.abs(unit.progress - source.progress) <= (ability.radius or 0)
		then
			unit.hp = math.min(unit.maxHp, unit.hp + unit.maxHp * ability.amount)
			healed += 1
		end
	end
	return healed
end

-- Ennemi issu d'un autre (division, cour royale) : mêmes vitesse et résistance de base que sa source, `hp` PV
local function offspring(source: EnemySpec, minion: string, hp: number, speedMult: number): EnemySpec
	local def = BattleConfig.ENEMY_KINDS[minion] or BattleConfig.ENEMY_KINDS.Normal
	return {
		kind = if BattleConfig.ENEMY_KINDS[minion] then minion else "Normal",
		hp = math.max(1, math.floor(hp + 0.5)),
		speed = source.speed * speedMult,
		damage = 1,
		armor = source.armor,
		size = def.size,
		boss = false,
		family = "",
	}
end

-- Ennemis libérés par la mort de `unit` (capacité Split), à faire apparaître autour de sa position
function EnemyAbilities.split(unit: Unit): { EnemySpec }
	local list = {}
	local ability = EnemyAbilities.of(unit.spec)
	if ability and ability.kind == "Split" and ability.minion then
		local def = BattleConfig.ENEMY_KINDS[ability.minion]
		for _ = 1, ability.count do
			table.insert(
				list,
				offspring(unit.spec, ability.minion, unit.maxHp * ability.amount, if def then def.speedMult else 1)
			)
		end
	end
	return list
end

-- Sujet de la cour royale (Court) : avance à la vitesse du roi, PV en part de ceux du roi
function EnemyAbilities.courtier(king: Unit, ability: EnemyAbility): EnemySpec
	return offspring(king.spec, ability.minion or "Normal", king.maxHp * ability.amount, 1)
end

-- Sbire d'un Summon à la vague `wave`
function EnemyAbilities.minion(ability: EnemyAbility, wave: number): EnemySpec
	local spec = BattleDifficulty.enemy(ability.minion or "Normal", wave)
	spec.hp = math.max(1, math.floor(spec.hp * ability.amount + 0.5))
	return spec
end

-- Position du sbire n° i, en file devant sa source (sans dépasser la ligne de défense)
function EnemyAbilities.minionProgress(unit: Unit, index: number, length: number): number
	return math.min(length - 1, unit.progress + unit.spec.size / 2 + index * 2.5)
end

-- Position du morceau n° i d'un slime divisé : de part et d'autre du point de chute
function EnemyAbilities.splitProgress(unit: Unit, index: number, count: number, length: number): number
	return math.clamp(unit.progress + (index - (count + 1) / 2) * 2.4, 0, length - 1)
end

-- Absorption (fin de Court) : le roi regagne des PV pour chaque sujet absorbé
function EnemyAbilities.absorb(king: Unit, absorbed: number, ability: EnemyAbility)
	king.hp = math.min(king.maxHp, king.hp + king.maxHp * (ability.heal or 0) * absorbed)
end

-- ===== Poison de la base (Poison) =====

export type Poison = { left: number, rate: number }

function EnemyAbilities.newPoison(): Poison
	return { left = 0, rate = 0 }
end

-- Un ennemi atteint la base : l'empoisonne si c'est sa capacité (durée prolongée, jamais cumulée)
function EnemyAbilities.applyLeak(poison: Poison, spec: EnemySpec): boolean
	local ability = EnemyAbilities.of(spec)
	if ability == nil or ability.kind ~= "Poison" then
		return false
	end
	poison.left = math.max(poison.left, ability.duration)
	poison.rate = ability.amount
	return true
end

-- Avance le poison de `dt` secondes ; renvoie les PV à retirer à la base
function EnemyAbilities.stepPoison(poison: Poison, dt: number): number
	if poison.left <= 0 then
		return 0
	end
	local damage = poison.rate * math.min(dt, poison.left)
	poison.left = math.max(0, poison.left - dt)
	return damage
end

return table.freeze(EnemyAbilities)
