--!strict
-- AttackShots : tirs EN VOL des monstres posés. Les dégâts tombent à l'impact, sur l'ennemi visé, et pas au départ du coup.
-- Règles PURES partagées par le serveur (BattleService) et le simulateur (BattleSim) : aucune API Roblox, testé (Lune).
-- - impactDelay : durée entre le départ de l'attaque et son impact ; envoyée au client, qui cale son animation dessus.
-- - Une attaque de zone (AttackConfig.areaOf) blesse aussi les ennemis proches du point d'impact.
-- - pending : dégâts déjà en route vers un ennemi, pour ne pas gaspiller des coups sur une cible condamnée.

local AttackConfig = require(script.Parent.Parent.Config.AttackConfig)
local AttackMotion = require(script.Parent.AttackMotion)
local BattleLogic = require(script.Parent.BattleLogic)
local EnemyAbilities = require(script.Parent.EnemyAbilities)
local MutationLogic = require(script.Parent.MutationLogic)

type Unit = EnemyAbilities.Unit

export type Shot = {
	target: Unit,
	left: number, -- secondes avant l'impact
	damage: number,
	mutation: string,
	area: number, -- rayon de la zone (studs) ; 0 = cible seule
	expected: number, -- dégâts attendus sur la cible, résistance déduite
}

local AttackShots = {}

-- Secondes entre le départ de l'attaque de `monsterId` et son impact sur une cible à `distance` studs
function AttackShots.impactDelay(monsterId: string, cooldown: number, distance: number): number
	local def = AttackConfig.get(monsterId)
	if def == nil then
		return 0
	end
	local release = AttackMotion.MOVES[def.move].release * AttackConfig.duration(cooldown)
	-- Au contact, le corps a déjà fait le trajet
	return release + AttackConfig.strikeTime(def.strike, if AttackMotion.MOVES[def.move].melee then 0 else distance)
end

-- Dégâts attendus d'un coup sur `unit` maintenant (sans rien modifier)
function AttackShots.expectedDamage(unit: Unit, units: { Unit }, damage: number, mutation: string): number
	if MutationLogic.ignoresArmor(mutation) then
		return damage
	end
	local dealt = BattleLogic.applyArmor(damage, EnemyAbilities.armor(unit, units))
	if unit.blocks > 0 then
		dealt *= 1 - (EnemyAbilities.of(unit.spec) :: any).amount
	end
	return dealt
end

function AttackShots.launch(
	shots: { Shot },
	target: Unit,
	units: { Unit },
	damage: number,
	mutation: string,
	area: number,
	delay: number
): Shot
	local shot: Shot = {
		target = target,
		left = delay,
		damage = damage,
		mutation = mutation,
		area = area,
		expected = AttackShots.expectedDamage(target, units, damage, mutation),
	}
	table.insert(shots, shot)
	return shot
end

-- Vrai si les coups déjà en vol vont suffire à éliminer `unit`
function AttackShots.isDoomed(shots: { Shot }, unit: Unit): boolean
	local pending = 0
	for _, shot in shots do
		if shot.target == unit then
			pending += shot.expected
		end
	end
	return pending > 0 and pending >= unit.hp
end

-- Avance les tirs de `dt` secondes. `hit` est appelé pour chaque ennemi touché, dans l'ordre des départs.
-- Cible morte ou devenue intouchable avant l'impact : elle n'est pas blessée, mais une zone éclate quand même à
-- l'endroit où elle se trouvait.
function AttackShots.step(
	shots: { Shot },
	units: { Unit },
	dt: number,
	hit: (unit: Unit, shot: Shot, damage: number) -> ()
)
	local landed: { Shot } = {}
	local flying: { Shot } = {}
	for _, shot in shots do
		shot.left -= dt
		table.insert(if shot.left <= 0 then landed else flying, shot)
	end
	if #landed == 0 then
		return
	end
	table.clear(shots)
	table.move(flying, 1, #flying, 1, shots)
	for _, shot in landed do
		local center = shot.target.progress
		if EnemyAbilities.isTargetable(shot.target) then
			hit(shot.target, shot, shot.damage)
		end
		if shot.area > 0 then
			for _, unit in units do
				if
					unit ~= shot.target
					and EnemyAbilities.isTargetable(unit)
					and math.abs(unit.progress - center) <= shot.area
				then
					hit(unit, shot, shot.damage * AttackConfig.AREA_SHARE)
				end
			end
		end
	end
end

return table.freeze(AttackShots)
