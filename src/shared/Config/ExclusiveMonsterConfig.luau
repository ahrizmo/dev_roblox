--!strict
-- Monstres exclusifs (jamais capturés) : ils n'ont ni niveau ni mutation, et frappent toujours N fois plus fort que le
-- meilleur monstre CAPTURÉ de leur propriétaire (Modules/DefenderRoster). Possession : champ paidMonsters du profil.
-- Module PUR.

local DailyRewardConfig = require(script.Parent.DailyRewardConfig)
local PaidMonsterConfig = require(script.Parent.PaidMonsterConfig)

local power: { [string]: number } = { [DailyRewardConfig.MONSTER_ID] = DailyRewardConfig.MONSTER_POWER }
for _, def in PaidMonsterConfig.MONSTERS do
	power[def.id] = PaidMonsterConfig.POWER
end

local ExclusiveMonsterConfig = {
	-- Identifiant -> dégâts par rapport au meilleur monstre capturé
	POWER = table.freeze(power),
}

return table.freeze(ExclusiveMonsterConfig)
