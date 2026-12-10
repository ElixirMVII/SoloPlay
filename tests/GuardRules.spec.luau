--!strict
-- Unit tests for src/server/ServerModules/GuardRules.luau (P6-M6: the Shield Brute's guard).
-- Run: lune run tests/GuardRules.spec.luau

local Harness = require("./Harness")
local GuardRules = require("../src/server/ServerModules/GuardRules")

local test, equal = Harness.test, Harness.equal

-- Same numbers as the Shield Brute in EnemyConfig (EnemyConfig cannot be loaded here: it uses
-- Roblox types).
local CONFIG: GuardRules.Config = { HalfAngleDegrees = 60, BreakSeconds = 3 }

print("GuardRules")

test("the front is up to HalfAngleDegrees either side of the facing", function()
	-- Facing -Z (Roblox's forward).
	equal(GuardRules.isFrontal(0, -1, 0, -5, 60), true, "straight ahead")
	equal(GuardRules.isFrontal(0, -1, 2, -5, 60), true, "a little to the side")
	-- 60 degrees exactly is still the front; 70 degrees is the side.
	local a60 = math.rad(60)
	equal(GuardRules.isFrontal(0, -1, math.sin(a60), -math.cos(a60), 60), true, "60 degrees")
	local a70 = math.rad(70)
	equal(GuardRules.isFrontal(0, -1, math.sin(a70), -math.cos(a70), 60), false, "70 degrees")
	equal(GuardRules.isFrontal(0, -1, 5, 0, 60), false, "beside")
	equal(GuardRules.isFrontal(0, -1, 0, 5, 60), false, "behind")
end)

test("the facing does not need to be one stud long", function()
	equal(GuardRules.isFrontal(0, -10, 1, -4, 60), true, "long forward")
	equal(GuardRules.isFrontal(3, 0, 6, 1, 60), true, "facing +X")
	equal(GuardRules.isFrontal(3, 0, -6, 1, 60), false, "facing +X, attacker behind")
end)

test("standing on the enemy counts as the front; bad numbers never block", function()
	equal(GuardRules.isFrontal(0, -1, 0, 0, 60), true, "same spot")
	equal(GuardRules.isFrontal(0, 0, 0, -5, 60), false, "no facing")
	local nan = 0 / 0
	equal(GuardRules.isFrontal(nan, -1, 0, -5, 60), false, "NaN facing")
	equal(GuardRules.isFrontal(0, -1, nan, -5, 60), false, "NaN attacker")
	equal(GuardRules.isFrontal(0, -1, 0, -5, nan), false, "NaN angle")
	equal(GuardRules.isFrontal(0, -1, math.huge, -5, 60), false, "infinite attacker")
end)

test("a sword hit from the front is blocked while the guard is up", function()
	local outcome, brokenUntil = GuardRules.resolve("Sword", true, false, nil, 10, CONFIG)
	equal(outcome, "Blocked", "outcome")
	equal(brokenUntil, nil, "guard stays up")
end)

test("a sword hit from the side or back goes through", function()
	local outcome, brokenUntil = GuardRules.resolve("Sword", false, false, nil, 10, CONFIG)
	equal(outcome, "Hit", "outcome")
	equal(brokenUntil, nil, "guard unchanged")
end)

test("skills, Core effects and unknown hits are never blocked", function()
	equal((GuardRules.resolve("Skill", true, false, nil, 10, CONFIG)), "Hit", "skill")
	equal((GuardRules.resolve("Effect", true, false, nil, 10, CONFIG)), "Hit", "effect")
	equal((GuardRules.resolve(nil, true, false, nil, 10, CONFIG)), "Hit", "no kind")
end)

test("a Riposte hit from the front breaks the guard for BreakSeconds", function()
	local outcome, brokenUntil = GuardRules.resolve("Sword", true, true, nil, 10, CONFIG)
	equal(outcome, "Break", "outcome")
	equal(brokenUntil, 13, "broken until now + 3")
	-- While broken, front hits go through and do not extend the break.
	local during, still = GuardRules.resolve("Sword", true, true, 13, 12, CONFIG)
	equal(during, "Hit", "while broken")
	equal(still, 13, "break not extended")
	equal((GuardRules.resolve("Sword", true, false, 13, 12.99, CONFIG)), "Hit", "plain hit while broken")
	-- At the end of the break the guard is up again.
	equal((GuardRules.resolve("Sword", true, false, 13, 13, CONFIG)), "Blocked", "guard back up")
end)

test("a Riposte hit from the side is a normal hit and does not break the guard", function()
	local outcome, brokenUntil = GuardRules.resolve("Sword", false, true, nil, 10, CONFIG)
	equal(outcome, "Hit", "outcome")
	equal(brokenUntil, nil, "guard unchanged")
end)

test("isUp", function()
	equal(GuardRules.isUp(nil, 5), true, "never broken")
	equal(GuardRules.isUp(8, 5), false, "broken")
	equal(GuardRules.isUp(8, 8), true, "break over")
end)

test("checkConfig", function()
	equal(GuardRules.checkConfig(CONFIG), nil, "the Shield Brute's numbers")
	equal(GuardRules.checkConfig(nil) ~= nil, true, "missing")
	equal(GuardRules.checkConfig({ HalfAngleDegrees = 0, BreakSeconds = 3 }) ~= nil, true, "zero angle")
	equal(GuardRules.checkConfig({ HalfAngleDegrees = 180, BreakSeconds = 3 }) ~= nil, true, "180 degrees")
	equal(GuardRules.checkConfig({ HalfAngleDegrees = 0 / 0, BreakSeconds = 3 }) ~= nil, true, "NaN angle")
	equal(GuardRules.checkConfig({ HalfAngleDegrees = 60, BreakSeconds = 0 }) ~= nil, true, "zero seconds")
	equal(GuardRules.checkConfig({ HalfAngleDegrees = 60 }) ~= nil, true, "no seconds")
end)

Harness.finish("GuardRules")
