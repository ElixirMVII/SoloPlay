--!strict
-- Checks src/shared/Config/AnimationConfig.luau. Run: lune run tests/AnimationConfig.spec.luau
-- A typo in an id (text instead of a number, a decimal point, a minus sign) fails here
-- instead of silently playing nothing in the game.

local Harness = require("./Harness")
local AnimationConfig = require("../src/shared/Config/AnimationConfig")

local test, equal = Harness.test, Harness.equal

-- Names the code plays: CombatController uses "Attack" .. step (3 combo hits), "Dodge", "SpinSlash",
-- "Lunge" (P6-M4).
local EXPECTED = { "Attack1", "Attack2", "Attack3", "Dodge", "SpinSlash", "Lunge" }

print("AnimationConfig")

test("every player animation the code plays has an entry", function()
	for _, name in EXPECTED do
		equal(AnimationConfig.Player[name] ~= nil, true, name)
	end
end)

test("there are no unknown names (a typo would never play)", function()
	local known = {}
	for _, name in EXPECTED do
		known[name] = true
	end
	for name in AnimationConfig.Player do
		equal(known[name], true, "unknown name " .. tostring(name))
	end
end)

test("every id is 0 (not uploaded) or a whole positive number", function()
	for name, id in AnimationConfig.Player do
		equal(type(id), "number", name .. " type")
		equal(id >= 0 and id % 1 == 0, true, name .. " = " .. tostring(id))
	end
end)

test("the fade time is short and not negative", function()
	equal(AnimationConfig.FadeSeconds >= 0 and AnimationConfig.FadeSeconds <= 0.5, true)
end)

Harness.finish("AnimationConfig")
