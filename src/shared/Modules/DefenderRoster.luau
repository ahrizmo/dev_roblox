--!strict
-- DefenderRoster : stats d'un monstre d'un joueur, posé au champ de bataille. Une seule fonction pour le serveur (coups,
-- « Meilleure équipe ») et l'interface (choix d'un socle, Boutique), car un monstre exclusif dépend de tous les autres.

local BattleConfig = require(script.Parent.Parent.Config.BattleConfig)
local BattleLogic = require(script.Parent.BattleLogic)
local ExclusiveMonsterConfig = require(script.Parent.Parent.Config.ExclusiveMonsterConfig)
local MonsterConfig = require(script.Parent.Parent.Config.MonsterConfig)
local PaidMonster = require(script.Parent.PaidMonster)
local ZonePower = require(script.Parent.ZonePower)

-- Monstres d'un joueur : contenu dans Remotes.BattleState
export type Roster = {
	owned: { string }, -- espèces posables
	levels: { [string]: number },
	mutations: { [string]: string }, -- mutation active
	collections: { [string]: boolean }, -- collections complètes
}

local DefenderRoster = {}

local function ownStats(def: MonsterConfig.MonsterDef, roster: Roster): BattleConfig.DefenderStats
	return BattleLogic.defenderStats(
		def.rarity,
		roster.levels[def.id],
		roster.mutations[def.id],
		ZonePower.rank(def.zone, roster.collections)
	)
end

-- Meilleur monstre capturé (dégâts par seconde), sans compter les monstres exclusifs ; nil si aucun
function DefenderRoster.best(roster: Roster): (MonsterConfig.MonsterDef?, BattleConfig.DefenderStats?)
	local bestDef: MonsterConfig.MonsterDef? = nil
	local bestStats: BattleConfig.DefenderStats? = nil
	for _, id in roster.owned do
		local def = MonsterConfig.get(id)
		if def and ExclusiveMonsterConfig.POWER[id] == nil then
			local stats = ownStats(def, roster)
			if bestStats == nil or BattleLogic.power(stats) > BattleLogic.power(bestStats) then
				bestDef, bestStats = def, stats
			end
		end
	end
	return bestDef, bestStats
end

function DefenderRoster.stats(def: MonsterConfig.MonsterDef, roster: Roster): BattleConfig.DefenderStats
	local power = ExclusiveMonsterConfig.POWER[def.id]
	if power then
		local _, best = DefenderRoster.best(roster)
		return PaidMonster.statsFrom(best, power)
	end
	return ownStats(def, roster)
end

return table.freeze(DefenderRoster)
