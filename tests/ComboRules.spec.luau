--!strict
-- Unit tests for src/shared/Combat/ComboRules.luau. Run: lune run tests/ComboRules.spec.luau

local Harness = require("./Harness")
local ComboRules = require("../src/shared/Combat/ComboRules")

local test, equal = Harness.test, Harness.equal

-- Same shape as CombatConfig.BasicAttack.Combo, with round numbers for easy reading.
local CONFIG = { HitCount = 3, HitInterval = { 0.4, 0.4, 1.0 }, ComboWindow = 0.5 }

local function attack(state, now, tolerance)
	local ok, result = ComboRules.tryAttack(state, now, CONFIG, tolerance or 0)
	return ok, result
end

print("ComboRules")

test("the first attack is always allowed and is hit 1", function()
	local ok, state = attack(ComboRules.newState(), 100)
	equal(ok, true, "allowed")
	equal(state.Step, 1, "step")
	equal(state.LastTime, 100, "time")
end)

test("presses inside the window continue 1 -> 2 -> 3", function()
	local _, s1 = attack(ComboRules.newState(), 0)
	local ok2, s2 = attack(s1, 0.5)
	local ok3, s3 = attack(s2, 1.0)
	equal(ok2, true, "hit 2 allowed")
	equal(s2.Step, 2, "hit 2")
	equal(ok3, true, "hit 3 allowed")
	equal(s3.Step, 3, "hit 3")
end)

test("an attack during recovery is refused as TooSoon", function()
	local _, s1 = attack(ComboRules.newState(), 0)
	local ok, reason = attack(s1, 0.39)
	equal(ok, false, "allowed")
	equal(reason, "TooSoon", "reason")
end)

test("waiting longer than recovery + window restarts at hit 1", function()
	local _, s1 = attack(ComboRules.newState(), 0)
	local ok, s2 = attack(s1, 0.4 + 0.5 + 0.01)
	equal(ok, true, "allowed")
	equal(s2.Step, 1, "step")
end)

test("after hit 3 the next attack waits the longer recovery, then is hit 1", function()
	local _, s1 = attack(ComboRules.newState(), 0)
	local _, s2 = attack(s1, 0.4)
	local _, s3 = attack(s2, 0.8)
	local early, reason = attack(s3, 1.7)
	equal(early, false, "allowed before 1.0 s recovery")
	equal(reason, "TooSoon", "reason")
	local ok, s4 = attack(s3, 1.8)
	equal(ok, true, "allowed after recovery")
	equal(s4.Step, 1, "step after finisher")
end)

test("tolerance lets an attack arrive slightly early (network timing)", function()
	local _, s1 = attack(ComboRules.newState(), 0)
	local strict = attack(s1, 0.35, 0)
	local tolerant, s2 = attack(s1, 0.35, 0.1)
	equal(strict, false, "without tolerance")
	equal(tolerant, true, "with tolerance")
	equal(s2.Step, 2, "step")
end)

test("tolerance is not enough for spam", function()
	local _, s1 = attack(ComboRules.newState(), 0)
	local ok = attack(s1, 0.2, 0.1)
	equal(ok, false, "allowed")
end)

test("tryAttack does not change the state it was given", function()
	local start = ComboRules.newState()
	local _, s1 = attack(start, 5)
	attack(s1, 5.5)
	equal(start.Step, 0, "start step")
	equal(s1.Step, 1, "s1 step")
end)

test("readyAt is when recovery ends", function()
	equal(ComboRules.readyAt(ComboRules.newState(), CONFIG), -math.huge, "new state")
	local _, s1 = attack(ComboRules.newState(), 10)
	equal(ComboRules.readyAt(s1, CONFIG), 10.4, "after hit 1")
end)

Harness.finish("ComboRules")
