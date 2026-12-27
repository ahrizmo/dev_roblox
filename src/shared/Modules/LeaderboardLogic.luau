--!strict
-- LeaderboardLogic : règles PURES des classements mondiaux (testé par Lune).
-- Classement affiché = lecture mondiale (toutes les 2 minutes) corrigée par les valeurs exactes des joueurs présents.

local LeaderboardConfig = require(script.Parent.Parent.Config.LeaderboardConfig)
local Types = require(script.Parent.Parent.Types)

export type Entry = { userId: number, value: number }

local LeaderboardLogic = {}

function LeaderboardLogic.valueOf(data: Types.PlayerData, stat: LeaderboardConfig.Stat): number
	local value = if stat == "coins"
		then data.coins
		elseif stat == "captures" then data.totalCaptures
		elseif stat == "streak" then data.bestStreak
		else data.infinite.bestLevel
	return math.max(0, math.floor(value))
end

-- `count` meilleurs, du premier au dernier. live : valeurs des joueurs présents, elles remplacent celles de `world`.
-- Une valeur nulle n'est pas classée ; à égalité, le compte le plus ancien passe devant (ordre stable).
function LeaderboardLogic.top(
	world: { Entry },
	live: { [number]: number },
	hidden: { number },
	count: number
): { Entry }
	local values: { [number]: number } = {}
	for _, entry in world do
		values[entry.userId] = entry.value
	end
	for userId, value in live do
		values[userId] = value
	end
	for _, userId in hidden do
		values[userId] = nil
	end
	local sorted: { Entry } = {}
	for userId, value in values do
		if value > 0 then
			table.insert(sorted, { userId = userId, value = value })
		end
	end
	table.sort(sorted, function(a: Entry, b: Entry): boolean
		return if a.value == b.value then a.userId < b.userId else a.value > b.value
	end)
	return table.move(sorted, 1, math.min(count, #sorted), 1, {})
end

return table.freeze(LeaderboardLogic)
