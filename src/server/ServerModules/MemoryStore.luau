--!strict
--[[
	MemoryStore (server)
	Roblox path: ServerScriptService.ServerModules.MemoryStore (ModuleScript)
	File:        src/server/ServerModules/MemoryStore.luau

	A stand-in for a DataStore that keeps everything in memory. Used:
	  - in Studio when DataStores are not available (place not published, or
	    "Enable Studio Access to API Services" is off): the game runs, nothing is saved;
	  - by the Lune unit tests, which cannot reach Roblox.
	It has the same `update` method as the real DataStore adapter in PlayerDataService.
	Values are deep-copied in and out, like a real DataStore that stores JSON, so code that
	keeps a reference to a stored table cannot change the "saved" copy by accident.

	Not to be confused with Roblox's MemoryStoreService (a different, real service).
]]

local MemoryStore = {}
MemoryStore.__index = MemoryStore

export type MemoryStore = typeof(setmetatable(
	{} :: {
		_values: { [string]: any },
		-- Tests: how many of the next updates fail as if the DataStore had an error.
		failNext: number,
		-- Tests (P7-M1): how many of the next updates are written but still report an error,
		-- as if the reply from Roblox was lost.
		loseReplyNext: number,
		-- Tests: a function called inside the next update, before the transform (to simulate
		-- another server writing at the same moment).
		beforeNextUpdate: ((key: string) -> ())?,
		updateCount: number,
	},
	MemoryStore
))

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in value do
		copy[deepCopy(k)] = deepCopy(v)
	end
	return copy
end

function MemoryStore.new(): MemoryStore
	return setmetatable(
		{ _values = {}, failNext = 0, loseReplyNext = 0, beforeNextUpdate = nil, updateCount = 0 },
		MemoryStore
	)
end

-- Same contract as the DataStore adapter: the transform gets a copy of the current value and
-- returns the new value, or nil to leave it unchanged. Returns (ok, errorMessage).
function MemoryStore.update(
	self: MemoryStore,
	key: string,
	transform: (old: any) -> any,
	_userIds: { number }?
): (boolean, string?)
	self.updateCount += 1
	if self.failNext > 0 then
		self.failNext -= 1
		return false, "simulated DataStore error"
	end
	local hook = self.beforeNextUpdate
	if hook then
		self.beforeNextUpdate = nil
		hook(key)
	end
	local ok, result = pcall(transform, deepCopy(self._values[key]))
	if not ok then
		return false, tostring(result)
	end
	if result ~= nil then
		self._values[key] = deepCopy(result)
	end
	if self.loseReplyNext > 0 then
		self.loseReplyNext -= 1
		return false, "simulated lost reply"
	end
	return true, nil
end

-- Tests: read or replace what is stored (copies).
function MemoryStore.peek(self: MemoryStore, key: string): any
	return deepCopy(self._values[key])
end

function MemoryStore.poke(self: MemoryStore, key: string, value: any)
	self._values[key] = deepCopy(value)
end

return MemoryStore
