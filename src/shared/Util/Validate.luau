--!strict
--[[
	Validate
	Roblox path: ReplicatedStorage.Shared.Util.Validate (ModuleScript)
	File:        src/shared/Util/Validate.luau

	Checks for values that arrive from a client (GDD §7.5, §14.6). A client can send anything:
	wrong types, NaN ("not a number"), infinity, huge strings, extra arguments. The server runs
	these checks before it uses any value from a RemoteEvent.

	Every function returns true only for a valid value and never errors, whatever it is given.
	Pure Luau (no Roblox services), so tests/Validate.spec.luau can test it with Lune.
]]

local Validate = {}

-- A real number: not NaN, not +infinity, not -infinity.
function Validate.isFiniteNumber(value: unknown): boolean
	if type(value) ~= "number" then
		return false
	end
	local n = value :: number
	-- NaN is the only value that is not equal to itself.
	return n == n and n ~= math.huge and n ~= -math.huge
end

-- A whole number between min and max (inclusive).
function Validate.isIntegerInRange(value: unknown, min: number, max: number): boolean
	if not Validate.isFiniteNumber(value) then
		return false
	end
	local n = value :: number
	return n % 1 == 0 and n >= min and n <= max
end

-- A non-empty string of at most maxLength bytes.
function Validate.isShortString(value: unknown, maxLength: number): boolean
	if type(value) ~= "string" then
		return false
	end
	local length = #(value :: string)
	return length > 0 and length <= maxLength
end

-- A non-empty string that is a key of `allowed` (for example a set of action names).
function Validate.isOneOf(value: unknown, allowed: { [string]: any }, maxLength: number): boolean
	return Validate.isShortString(value, maxLength) and allowed[value :: string] ~= nil
end

-- The number of values a RemoteEvent handler received after `player`, counted with
-- select("#", ...), is between min and max. Extra arguments mean a modified client.
function Validate.argCountInRange(count: number, min: number, max: number): boolean
	return count >= min and count <= max
end

return table.freeze(Validate)
