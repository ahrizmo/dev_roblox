--!strict
-- PaidMonster : règles PURES du monstre payant (prix, offre de lancement, puissance), testées par la CI. Le serveur (prix
-- débité, dégâts) et l'interface (prix, stats affichées) appellent les mêmes fonctions.

local BattleConfig = require(script.Parent.Parent.Config.BattleConfig)
local BattleLogic = require(script.Parent.BattleLogic)
local PaidMonsterConfig = require(script.Parent.Parent.Config.PaidMonsterConfig)

local PaidMonster = {}

function PaidMonster.isLaunchOffer(now: number): boolean
	return now >= PaidMonsterConfig.LAUNCH_START and now < PaidMonsterConfig.LAUNCH_END
end

-- Prix en Étoiles à l'heure Unix `now`
function PaidMonster.priceAt(now: number): number
	local price = PaidMonsterConfig.PRICE
	return if PaidMonster.isLaunchOffer(now)
		then math.floor(price * (100 - PaidMonsterConfig.LAUNCH_DISCOUNT) / 100)
		else price
end

-- Stats d'un monstre exclusif (payant, calendrier) : celles du meilleur monstre capturé, dégâts × `power` (payant par défaut).
-- nil = le joueur n'a encore aucun monstre.
function PaidMonster.statsFrom(best: BattleConfig.DefenderStats?, power: number?): BattleConfig.DefenderStats
	local base = best or BattleLogic.defenderStats(PaidMonsterConfig.FALLBACK_RARITY, 1)
	return { damage = base.damage * (power or PaidMonsterConfig.POWER), range = base.range, cooldown = base.cooldown }
end

return table.freeze(PaidMonster)
