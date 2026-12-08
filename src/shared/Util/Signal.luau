--!strict
--[[
	Signal
	Roblox path: ReplicatedStorage.Shared.Util.Signal (ModuleScript)
	File:        src/shared/Util/Signal.luau

	A small event object for our own modules, like a Roblox event (.Changed, .Touched):
	  local onHit = Signal.new()
	  local connection = onHit:Connect(function(damage) print(damage) end)
	  onHit:Fire(10)            -- every connected function runs now, in connect order
	  connection:Disconnect()

	Handlers run immediately inside Fire(), one after another. If a handler errors, the error
	goes back to whoever called Fire(). Keep handlers short; use task.spawn inside a handler for
	slow work.

	Pure Luau (no Roblox services), so tests/Signal.spec.luau can test it with Lune.
]]

export type Connection = {
	Connected: boolean,
	Disconnect: (self: Connection) -> (),
}

export type Signal<T...> = {
	Connect: (self: Signal<T...>, handler: (T...) -> ()) -> Connection,
	Fire: (self: Signal<T...>, T...) -> (),
	DisconnectAll: (self: Signal<T...>) -> (),
}

type Entry<T...> = {
	connection: Connection,
	handler: (T...) -> (),
}

local Signal = {}

function Signal.new<T...>(): Signal<T...>
	local entries: { Entry<T...> } = {}

	local function remove(connection: Connection)
		for index, entry in entries do
			if entry.connection == connection then
				table.remove(entries, index)
				return
			end
		end
	end

	local signal: Signal<T...> = {
		Connect = function(_self: Signal<T...>, handler: (T...) -> ()): Connection
			local connection: Connection = {
				Connected = true,
				Disconnect = function(self: Connection)
					if self.Connected then
						self.Connected = false
						remove(self)
					end
				end,
			}
			table.insert(entries, { connection = connection, handler = handler })
			return connection
		end,

		Fire = function(_self: Signal<T...>, ...: T...)
			-- Loop over a copy, so a handler may connect or disconnect while we are looping.
			for _, entry in table.clone(entries) do
				-- Skip handlers disconnected by an earlier handler during this Fire().
				if entry.connection.Connected then
					entry.handler(...)
				end
			end
		end,

		DisconnectAll = function(_self: Signal<T...>)
			for _, entry in entries do
				entry.connection.Connected = false
			end
			table.clear(entries)
		end,
	}

	return signal
end

return table.freeze(Signal)
