--!strict
--[[
	Tiny test helper for Lune (not part of the game; Rojo does not sync tests/).
	Run every test file:  lune run tests/Signal.spec.luau   (see docs/SETUP.md)
]]

local process = require("@lune/process")

local Harness = {}

local total = 0
local failed = 0

function Harness.test(name: string, fn: () -> ())
	total += 1
	local ok, err = pcall(fn)
	if ok then
		print("  ok    " .. name)
	else
		failed += 1
		print("  FAIL  " .. name .. "\n        " .. tostring(err))
	end
end

function Harness.equal(actual: any, expected: any, label: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label or "value", tostring(expected), tostring(actual)), 2)
	end
end

-- Passes if fn() errors and the message contains `fragment` (plain text match).
function Harness.throws(fn: () -> (), fragment: string)
	local ok, err = pcall(fn)
	if ok then
		error("expected an error containing: " .. fragment, 2)
	end
	if not string.find(tostring(err), fragment, 1, true) then
		error(string.format("error %q does not contain %q", tostring(err), fragment), 2)
	end
end

function Harness.finish(suite: string)
	print(string.format("%s: %d passed, %d failed", suite, total - failed, failed))
	if failed > 0 then
		process.exit(1)
	end
end

return Harness
