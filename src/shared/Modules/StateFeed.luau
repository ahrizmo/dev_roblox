--!strict
-- StateFeed : garde le dernier état reçu de chaque partie de la progression et le redonne à tout écouteur branché plus
-- tard. Module pur (aucune API Roblox), testé par tests/run.luau ; relié au remote par src/client/ProgressFeed.

export type Listener = (section: unknown, payload: unknown) -> ()

export type StateFeed = {
	publish: (section: unknown, payload: unknown) -> (),
	connect: (listener: Listener) -> (),
}

local StateFeed = {}

-- Les missions du jour et de la semaine arrivent dans la même partie : un état gardé par période
local function keyOf(section: unknown, payload: unknown): string
	local period = if type(payload) == "table" then (payload :: any).period else nil
	return if period ~= nil then `{section}/{period}` else tostring(section)
end

function StateFeed.new(): StateFeed
	local listeners: { Listener } = {}
	local order: { string } = {} -- clés dans l'ordre de leur première arrivée
	local latest: { [string]: { section: unknown, payload: unknown } } = {}

	return {
		publish = function(section, payload)
			local key = keyOf(section, payload)
			if latest[key] == nil then
				table.insert(order, key)
			end
			latest[key] = { section = section, payload = payload }
			for _, listener in listeners do
				listener(section, payload)
			end
		end,
		connect = function(listener)
			for _, key in order do
				local entry = latest[key]
				listener(entry.section, entry.payload)
			end
			table.insert(listeners, listener)
		end,
	}
end

return table.freeze(StateFeed)
