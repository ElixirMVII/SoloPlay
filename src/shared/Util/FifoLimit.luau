--!strict
--[[
	FifoLimit
	Roblox path: ReplicatedStorage.Shared.Util.FifoLimit (ModuleScript)
	File:        src/shared/Util/FifoLimit.luau

	Keeps at most Max items alive; adding one more returns the oldest, for the caller to remove
	(P7-M3: damage numbers on a phone). Items are any values, compared by identity.

	  local limit = FifoLimit.new(10)
	  local oldest = FifoLimit.add(limit, billboard)   -- nil while under the limit
	  if oldest then oldest:Destroy() end
	  FifoLimit.remove(limit, billboard)                -- when it ends on its own

	Pure Luau, so tests/FifoLimit.spec.luau tests it with Lune.
]]

local FifoLimit = {}

export type Limit = { Max: number, Items: { any } }

function FifoLimit.new(max: number): Limit
	assert(
		type(max) == "number" and max >= 1 and max % 1 == 0,
		"FifoLimit.new: max must be a whole number of at least 1"
	)
	return { Max = max, Items = {} }
end

-- Adds `item`; returns the oldest item when that makes one too many (it is no longer counted).
function FifoLimit.add(limit: Limit, item: any): any
	table.insert(limit.Items, item)
	if #limit.Items > limit.Max then
		return table.remove(limit.Items, 1)
	end
	return nil
end

-- Stops counting `item` (it ended on its own). Unknown items are ignored.
function FifoLimit.remove(limit: Limit, item: any)
	local index = table.find(limit.Items, item)
	if index then
		table.remove(limit.Items, index)
	end
end

function FifoLimit.count(limit: Limit): number
	return #limit.Items
end

return table.freeze(FifoLimit)
