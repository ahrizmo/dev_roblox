--!strict
-- EnemyAbilities : règles PURES des capacités des ennemis et des boss du champ de bataille (types : BattleConfig).
-- Partagées par le serveur (Battle/EnemyRuntime, BattleService) et le simulateur d'équilibrage (BattleSim), pour que
-- les deux donnent le même résultat. Aucune API Roblox : testé automatiquement (Lune, CI).

local BattleConfig = require(script.Parent.Parent.Config.BattleConfig)
local BattleDifficulty = require(script.Parent.BattleDifficulty)
local BossConfig = require(script.Parent.Parent.Config.BossConfig)
local MutationLogic = require(script.Parent.MutationLogic)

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
	blocks: number, -- coups que le bouclier peut encore encaisser (Block)
	charges: number, -- capacités à usage unique encore disponibles (Revive, Leap, Rewind)
	status: MutationLogic.Status?,
}

-- Capacités déclenchées une seule fois, par les dégâts reçus (EnemyAbilities.afterHurt)
local ONE_SHOT = table.freeze({ Revive = true, Leap = true, Rewind = true } :: { [string]: boolean })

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
	local active = EnemyAbilities.activeKind(unit)
	return unit.alive and active ~= "Phase" and active ~= "Revive"
end

-- Rage en cours (Frenzy) : l'ennemi est passé sous son seuil de PV
function EnemyAbilities.isFrenzied(unit: Unit): boolean
	local ability = EnemyAbilities.of(unit.spec)
	return ability ~= nil and ability.kind == "Frenzy" and unit.hp < unit.maxHp * (ability.threshold or 0)
end

-- Coque de glace encore entière (Shell)
function EnemyAbilities.isShelled(unit: Unit): boolean
	local ability = EnemyAbilities.of(unit.spec)
	return ability ~= nil and ability.kind == "Shell" and unit.hp >= unit.maxHp * (ability.threshold or 0)
end

function EnemyAbilities.isOneShot(ability: EnemyAbility): boolean
	return ONE_SHOT[ability.kind] == true
end

function EnemyAbilities.charges(spec: EnemySpec): number
	local ability = EnemyAbilities.of(spec)
	return if ability and EnemyAbilities.isOneShot(ability) then 1 else 0
end

-- À appeler après CHAQUE perte de PV d'un ennemi vivant : déclenche sa capacité à usage unique, ou le déclare mort.
-- Renvoie vrai s'il vient de mourir.
function EnemyAbilities.afterHurt(unit: Unit): boolean
	local ability = EnemyAbilities.of(unit.spec)
	local ready = ability ~= nil and unit.charges > 0
	if unit.hp <= 0 then
		if not (ready and ability and ability.kind == "Revive") then
			unit.alive = false
			return true
		end
		unit.hp = unit.maxHp * ability.amount
		unit.status = MutationLogic.newStatus() -- ni brûlure ni gel pendant qu'il est à terre
	elseif ready and ability and ability.kind == "Rewind" and unit.hp < unit.maxHp * (ability.threshold or 0) then
		unit.hp = math.min(unit.maxHp, unit.hp + unit.maxHp * (ability.heal or 0))
		unit.progress = math.max(0, unit.progress - ability.amount)
	elseif not (ready and ability and ability.kind == "Leap") then
		return false
	end
	unit.charges -= 1
	unit.abilityLeft = (ability :: EnemyAbility).duration
	return false
end

-- Capacité qui appelle des sbires à chaque déclenchement (Summon, Court, Rally, ou toute autre avec `minion`)
function EnemyAbilities.isCall(ability: EnemyAbility): boolean
	return ability.every > 0
		and ability.count > 0
		and (ability.minion ~= nil or ability.kind == "Summon" or ability.kind == "Court" or ability.kind == "Rally")
end

-- Ennemis qui accélèrent les autres en ce moment (Haste, ou Rally en cours) : à calculer une fois par pas
function EnemyAbilities.hasteSources(units: { Unit }): { Unit }
	local list = {}
	for _, unit in units do
		if unit.alive then
			local ability = EnemyAbilities.of(unit.spec)
			if ability and (ability.kind == "Haste" or (ability.kind == "Rally" and unit.abilityLeft > 0)) then
				table.insert(list, unit)
			end
		end
	end
	return list
end

-- Vitesse : ruée, rage ou coque brisée + meilleure accélération d'un autre ennemi proche (jamais cumulées entre elles, jamais un boss)
function EnemyAbilities.speed(unit: Unit, sources: { Unit }?): number
	local speed = unit.spec.speed
	local active = EnemyAbilities.activeKind(unit)
	if active == "Revive" or active == "Rewind" then
		return 0 -- à terre, ou figé le temps du retour en arrière
	end
	if active == "Rush" or active == "Leap" or EnemyAbilities.isFrenzied(unit) then
		speed *= (EnemyAbilities.of(unit.spec) :: EnemyAbility).amount
	end
	local own = EnemyAbilities.of(unit.spec)
	if own and own.kind == "Shell" and not EnemyAbilities.isShelled(unit) then
		speed *= 1 + (own.haste or 0)
	end
	local haste = 0
	if sources and not unit.spec.boss then
		for _, source in sources do
			local ability = EnemyAbilities.of(source.spec) :: EnemyAbility
			if source ~= unit and math.abs(source.progress - unit.progress) <= (ability.radius or 0) then
				haste = math.max(haste, ability.haste or 0)
			end
		end
	end
	return speed * (1 + haste)
end

-- Coups que le bouclier d'un nouvel ennemi peut encaisser (0 = pas de bouclier)
function EnemyAbilities.shieldHits(spec: EnemySpec): number
	local ability = EnemyAbilities.of(spec)
	return if ability and ability.kind == "Block" then ability.count else 0
end

-- Un coup touche l'ennemi : part des dégâts qui passe, le bouclier s'use d'un cran
function EnemyAbilities.blockHit(unit: Unit): number
	if unit.blocks <= 0 then
		return 1
	end
	unit.blocks -= 1
	return 1 - (EnemyAbilities.of(unit.spec) :: EnemyAbility).amount
end

-- Explosions (Explode) des ennemis de `killed` : blessent les ennemis proches, jamais les boss. Ceux qui en meurent sont
-- ajoutés à `killed` et explosent à leur tour. Renvoie vrai si un ennemi a été blessé.
function EnemyAbilities.detonate(killed: { Unit }, units: { Unit }): boolean
	local hurt = false
	local index = 1
	while index <= #killed do
		local bomb = killed[index]
		index += 1
		local ability = EnemyAbilities.of(bomb.spec)
		if ability and ability.kind == "Explode" then
			for _, unit in units do
				if
					unit.alive
					and not unit.spec.boss
					and EnemyAbilities.activeKind(unit) ~= "Revive"
					and math.abs(unit.progress - bomb.progress) <= (ability.radius or 0)
				then
					unit.hp -= bomb.maxHp * ability.amount
					hurt = true
					if EnemyAbilities.afterHurt(unit) then
						table.insert(killed, unit)
					end
				end
			end
		end
	end
	return hurt
end

-- Résistance : armure de base + Armor en cours ou coque entière + meilleur Rempart d'un autre ennemi proche (jamais cumulés entre eux)
function EnemyAbilities.armor(unit: Unit, units: { Unit }): number
	local armor = unit.spec.armor
	if EnemyAbilities.activeKind(unit) == "Armor" or EnemyAbilities.isShelled(unit) then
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

-- Sbire appelé (Summon, Rally, ou toute capacité avec `minion`) à la vague `wave`. hpScale : EnemySpec.hpScale de la source
function EnemyAbilities.minion(ability: EnemyAbility, wave: number, hpScale: number?): EnemySpec
	local spec = BattleDifficulty.enemy(ability.minion or "Normal", wave)
	spec.hp = math.max(1, math.floor(spec.hp * (ability.share or ability.amount) * (hpScale or 1) + 0.5))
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
