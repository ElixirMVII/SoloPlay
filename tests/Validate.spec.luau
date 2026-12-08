--!strict
-- Unit tests for src/shared/Util/Validate.luau. Run: lune run tests/Validate.spec.luau

local Harness = require("./Harness")
local Validate = require("../src/shared/Util/Validate")

local test, equal = Harness.test, Harness.equal

local NAN = 0 / 0
local INF = math.huge

print("Validate")

test("isFiniteNumber accepts normal numbers", function()
	equal(Validate.isFiniteNumber(0), true, "0")
	equal(Validate.isFiniteNumber(-12.5), true, "-12.5")
end)

test("isFiniteNumber refuses NaN, infinity and non-numbers", function()
	equal(Validate.isFiniteNumber(NAN), false, "NaN")
	equal(Validate.isFiniteNumber(INF), false, "inf")
	equal(Validate.isFiniteNumber(-INF), false, "-inf")
	equal(Validate.isFiniteNumber("5"), false, "string")
	equal(Validate.isFiniteNumber(nil), false, "nil")
	equal(Validate.isFiniteNumber({}), false, "table")
end)

test("isIntegerInRange checks whole numbers and bounds", function()
	equal(Validate.isIntegerInRange(3, 1, 3), true, "3 in 1..3")
	equal(Validate.isIntegerInRange(4, 1, 3), false, "4 in 1..3")
	equal(Validate.isIntegerInRange(2.5, 1, 3), false, "2.5")
	equal(Validate.isIntegerInRange(NAN, 1, 3), false, "NaN")
	equal(Validate.isIntegerInRange(INF, 1, INF), false, "inf")
end)

test("isShortString checks type and length", function()
	equal(Validate.isShortString("E1", 16), true, "E1")
	equal(Validate.isShortString("", 16), false, "empty")
	equal(Validate.isShortString(string.rep("a", 17), 16), false, "17 chars")
	equal(Validate.isShortString(string.rep("a", 16), 16), true, "16 chars")
	equal(Validate.isShortString(12, 16), false, "number")
	equal(Validate.isShortString(nil, 16), false, "nil")
end)

test("isOneOf accepts only listed names", function()
	local allowed = { BasicAttack = true, Dodge = true }
	equal(Validate.isOneOf("Dodge", allowed, 32), true, "Dodge")
	equal(Validate.isOneOf("Nuke", allowed, 32), false, "Nuke")
	equal(Validate.isOneOf("dodge", allowed, 32), false, "wrong case")
	equal(Validate.isOneOf(1, allowed, 32), false, "number")
	equal(Validate.isOneOf(string.rep("x", 1000), allowed, 32), false, "huge string")
end)

test("isOneOf does not treat table methods as names", function()
	local allowed = { BasicAttack = true }
	equal(Validate.isOneOf("__index", allowed, 32), false, "__index")
	equal(Validate.isOneOf("insert", allowed, 32), false, "insert")
end)

test("argCountInRange", function()
	equal(Validate.argCountInRange(1, 1, 2), true, "1")
	equal(Validate.argCountInRange(2, 1, 2), true, "2")
	equal(Validate.argCountInRange(3, 1, 2), false, "3")
	equal(Validate.argCountInRange(0, 1, 2), false, "0")
end)

Harness.finish("Validate")
