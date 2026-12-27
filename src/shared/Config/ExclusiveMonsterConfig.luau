--!strict
-- Monstres exclusifs (jamais capturés) : ils n'ont ni niveau ni mutation, et frappent toujours N fois plus fort que le
-- meilleur monstre CAPTURÉ de leur propriétaire (Modules/DefenderRoster). Possession : champ paidMonsters du profil.
-- Module PUR.

local DailyRewardConfig = require(script.Parent.DailyRewardConfig)
local PaidMonsterConfig = require(script.Parent.PaidMonsterConfig)

local ExclusiveMonsterConfig = {
	-- Identifiant -> dégâts par rapport au meilleur monstre capturé
	POWER = table.freeze({
		[PaidMonsterConfig.ID] = PaidMonsterConfig.POWER,
		[DailyRewardConfig.MONSTER_ID] = DailyRewardConfig.MONSTER_POWER,
	} :: { [string]: number }),
}

return table.freeze(ExclusiveMonsterConfig)
