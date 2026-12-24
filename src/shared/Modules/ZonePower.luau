--!strict
-- ZonePower : puissance des monstres selon leur zone (règles PURES, testées par la CI).
-- Chaque zone frappe BattleConfig.ZONE_POWER fois plus fort que la précédente. Le RANG d'un monstre est l'ordre de sa
-- zone (1 = Forêt). Un ancien monstre ne rattrape les zones suivantes que par le Bestiaire : la collection complète
-- d'une zone fait passer ses monstres au rang de la zone suivante, et ainsi de suite tant que les collections
-- s'enchaînent (Forêt et Désert complets : les monstres des deux zones ont le rang des Montagnes glacées).
-- Multiplicateur de dégâts d'un rang : BattleLogic.zoneMultiplier. Les PV des ennemis suivent la même échelle : BattleDifficulty.zoneFactor.

local ZoneConfig = require(script.Parent.Parent.Config.ZoneConfig)

local ZonePower = {}

-- Rang des monstres de la zone `zoneId`. claimed : collections complètes du joueur (PlayerData.claimedCollections)
function ZonePower.rank(zoneId: string, claimed: { [string]: boolean }?): number
	local zones = ZoneConfig.getOrdered()
	for index, zone in zones do
		if zone.id == zoneId then
			local rank = index
			while claimed and rank < #zones and claimed[zones[rank].id] == true do
				rank += 1
			end
			return rank
		end
	end
	return 1
end

return table.freeze(ZonePower)
