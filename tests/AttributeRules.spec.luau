--!strict
-- Unit tests for src/shared/Progression/AttributeRules.luau and the real ProgressionConfig.
-- Run: lune run tests/AttributeRules.spec.luau

local Harness = require("./Harness")
local AttributeRules = require("../src/shared/Progression/AttributeRules")
local ProfileSchema = require("../src/server/ServerModules/ProfileSchema")
local ProgressionConfig = require("../src/shared/Config/ProgressionConfig")

local test, equal = Harness.test, Harness.equal

local config: AttributeRules.Config = ProgressionConfig.Attributes :: any

-- Easy numbers: 10% per point, dodge capped at 30%.
local SIMPLE: AttributeRules.Config = {
	Names = { "STR", "VIT", "AGI", "INT" },
	SwordDamagePerSTR = 0.1,
	MaxHealthPerVIT = 5,
	DodgeCooldownPerAGI = 0.1,
	MaxDodgeCooldownReduction = 0.3,
	SkillDamagePerINT = 0.1,
	MaxSpendPerRequest = 10,
}

print("AttributeRules")

test("the config names the same attributes as the saved profile", function()
	equal(#config.Names, #ProfileSchema.ATTRIBUTE_NAMES, "count")
	for _, name in ProfileSchema.ATTRIBUTE_NAMES do
		equal(AttributeRules.isName(name, config), true, name)
	end
end)

test("isName refuses unknown names and non-strings", function()
	equal(AttributeRules.isName("LUK", SIMPLE), false, "LUK")
	equal(AttributeRules.isName("str", SIMPLE), false, "lower case")
	equal(AttributeRules.isName(1, SIMPLE), false, "number")
	equal(AttributeRules.isName(nil, SIMPLE), false, "nil")
end)

test("spend moves points into the attribute", function()
	local value, left, problem = AttributeRules.spend(2, 6, "STR", 3, SIMPLE)
	equal(value, 5, "value")
	equal(left, 3, "points left")
	equal(problem, nil, "problem")
end)

test("spend may use every point, but not more", function()
	local value, left = AttributeRules.spend(0, 3, "VIT", 3, SIMPLE)
	equal(value, 3, "value")
	equal(left, 0, "left")
	local tooMuch, _, problem = AttributeRules.spend(0, 3, "VIT", 4, SIMPLE)
	equal(tooMuch, nil, "refused")
	equal(problem, "NotEnoughPoints", "problem")
end)

test("spend refuses bad amounts", function()
	local bad: { any } = { 0, -1, 1.5, 0 / 0, math.huge, -math.huge, 11, "1", true }
	for _, amount in bad do
		local value, _, problem = AttributeRules.spend(0, 100, "AGI", amount, SIMPLE)
		equal(value, nil, "value for " .. tostring(amount))
		equal(problem, "BadAmount", "problem for " .. tostring(amount))
	end
end)

test("spend refuses unknown attributes", function()
	local value, _, problem = AttributeRules.spend(0, 5, "LUK", 1, SIMPLE)
	equal(value, nil, "value")
	equal(problem, "UnknownAttribute", "problem")
end)

test("swordDamage and skillDamage add a percentage and round", function()
	equal(AttributeRules.swordDamage(10, 0, SIMPLE), 10, "no STR")
	equal(AttributeRules.swordDamage(10, 3, SIMPLE), 13, "3 STR")
	equal(AttributeRules.swordDamage(25, 1, SIMPLE), 28, "27.5 rounds up")
	equal(AttributeRules.skillDamage(25, 2, SIMPLE), 30, "2 INT")
	equal(AttributeRules.swordDamage(0, 5, SIMPLE), 0, "zero base")
	equal(AttributeRules.swordDamage(10, -4, SIMPLE), 10, "negative points count as 0")
end)

test("real config: the first points already change the 20-damage finisher", function()
	equal(AttributeRules.swordDamage(20, 1, config), 21, "1 STR")
	equal(AttributeRules.swordDamage(10, 2, config), 11, "2 STR")
	equal(AttributeRules.skillDamage(25, 1, config), 26, "1 INT")
end)

test("maxHealth adds HP per VIT", function()
	equal(AttributeRules.maxHealth(100, 0, SIMPLE), 100, "none")
	equal(AttributeRules.maxHealth(100, 4, SIMPLE), 120, "4 VIT")
end)

test("dodgeCooldown gets shorter with AGI, down to the cap", function()
	equal(AttributeRules.dodgeCooldown(1, 0, SIMPLE), 1, "none")
	equal(math.abs(AttributeRules.dodgeCooldown(1, 2, SIMPLE) - 0.8) < 1e-9, true, "2 AGI")
	equal(math.abs(AttributeRules.dodgeCooldown(1, 3, SIMPLE) - 0.7) < 1e-9, true, "at cap")
	equal(math.abs(AttributeRules.dodgeCooldown(1, 50, SIMPLE) - 0.7) < 1e-9, true, "past cap")
end)

test("describe gives one readable line per attribute", function()
	equal(AttributeRules.describe("STR", 5, config), "Sword damage +15%", "STR")
	equal(AttributeRules.describe("VIT", 5, config), "Max HP +25", "VIT")
	equal(AttributeRules.describe("AGI", 5, config), "Dodge cooldown -10%", "AGI")
	equal(AttributeRules.describe("AGI", 20, config), "Dodge cooldown -25% (max)", "AGI capped")
	equal(AttributeRules.describe("INT", 0, config), "Skill damage +0%", "INT")
end)

test("repairPoints keeps correct points as they are", function()
	local attributes, points, problem = AttributeRules.repairPoints({ STR = 2, VIT = 1 }, 3, 6, SIMPLE)
	equal(problem, nil, "problem")
	equal(points, 3, "points")
	equal(attributes.STR, 2, "STR")
	equal(attributes.AGI, 0, "missing AGI becomes 0")
end)

test("repairPoints tops up missing unspent points", function()
	local attributes, points, problem = AttributeRules.repairPoints({ STR = 2 }, 0, 6, SIMPLE)
	equal(problem, "StatPoints", "problem")
	equal(points, 4, "points")
	equal(attributes.STR, 2, "STR kept")
end)

test("repairPoints lowers unspent points that are too many", function()
	local _, points, problem = AttributeRules.repairPoints({ INT = 3 }, 9, 6, SIMPLE)
	equal(problem, "StatPoints", "problem")
	equal(points, 3, "points")
end)

test("repairPoints gives every point back when too many were spent", function()
	local attributes, points, problem = AttributeRules.repairPoints({ STR = 5, VIT = 4 }, 0, 6, SIMPLE)
	equal(problem, "Reset", "problem")
	equal(points, 6, "points")
	equal(attributes.STR, 0, "STR")
	equal(attributes.VIT, 0, "VIT")
end)

Harness.finish("AttributeRules")
