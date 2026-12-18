--!strict
-- Signal minimal pour la communication entre modules d'un même côté (serveur ou client).
-- Exemple : CaptureService.Captured:Connect(function(player, target) ... end)

export type Connection = {
	Disconnect: (self: Connection) -> (),
}

export type Signal<T...> = {
	Connect: (self: Signal<T...>, callback: (T...) -> ()) -> Connection,
	Fire: (self: Signal<T...>, T...) -> (),
}

local Signal = {}

function Signal.new<T...>(): Signal<T...>
	local listeners: { [number]: (T...) -> () } = {}
	local nextId = 0

	local signal = {}

	function signal.Connect(_self: Signal<T...>, callback: (T...) -> ()): Connection
		nextId += 1
		local id = nextId
		listeners[id] = callback
		local connection = {}
		function connection.Disconnect(_conn: Connection)
			listeners[id] = nil
		end
		return connection :: Connection
	end

	function signal.Fire(_self: Signal<T...>, ...: T...)
		for _, callback in listeners do
			task.spawn(callback, ...)
		end
	end

	return signal :: Signal<T...>
end

return table.freeze(Signal)
