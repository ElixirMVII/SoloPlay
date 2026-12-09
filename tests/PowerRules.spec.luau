--!strict
-- Unit tests for src/shared/Progression/PowerRules.luau and the real ProgressionConfig.
-- Run: lune run tests/PowerRules.spec.luau

local Harness = require("./Harness")
local PowerRules = require("../src/shared/Progression/PowerRules")
local ItemConfig = require("../src/shared/Config/ItemConfig")
local ProgressionConfig = require("../src/shared/Config/ProgressionConfig")
local RankConfig = require("../src/shared/Config/RankConfig")

local test, equal = Harness.test, Harness.equal

local config: PowerRules.Config = ProgressionConfig.Power :: any

-- Gate minimums (GDD §29), from RankConfig since P3a-M1.
local D_RANK_MINIMUM = RankConfig.Gates.D.MinPower
local C_RANK_MINIMUM = RankConfig.Gates.C.MinPower

local SIMPLE: PowerRules.Config = { Base = 10, PerLevel = 2, PerAttributePoint = 3, PerAttack = 4, PerDefense = 5 }

local function newCharacter(): PowerRules.Inputs
	return { Level = 1, Attributes = { STR = 0, VIT = 0, AGI = 0, INT = 0 }, Attack = 0, Defense = 0 }
end

print("PowerRules")

test("each part adds its weight", function()
	equal(PowerRules.calculate(newCharacter(), SIMPLE), 10, "base only")
	local inputs = newCharacter()
	inputs.Level = 4
	equal(PowerRules.calculate(inputs, SIMPLE), 16, "3 levels")
	inputs = newCharacter()
	inputs.Attributes.STR = 2
	inputs.Attributes.INT = 1
	equal(PowerRules.calculate(inputs, SIMPLE), 19, "3 spent points")
	inputs = newCharacter()
	inputs.Attack = 2
	inputs.Defense = 1
	equal(PowerRules.calculate(inputs, SIMPLE), 23, "equipment")
end)

test("the socketed Core adds its Power (P4-M4)", function()
	local inputs = newCharacter()
	inputs.CorePower = 20
	equal(PowerRules.calculate(inputs, SIMPLE), 30, "Core")
	inputs.CorePower = -5
	equal(PowerRules.calculate(inputs, SIMPLE), 10, "a bad value counts as 0")
end)

test("bad values count as 0 and the level as at least 1", function()
	local inputs: any = { Level = 0 / 0, Attributes = { STR = -4, VIT = 1.5, AGI = "9" }, Attack = math.huge }
	equal(PowerRules.calculate(inputs, SIMPLE), 10, "all ignored")
end)

test("real config: a new character meets the D rank minimum", function()
	equal(PowerRules.calculate(newCharacter(), config) >= D_RANK_MINIMUM, true, "D minimum")
end)

test("real config: a level 10 character with the best Phase 2 items passes the C minimum", function()
	local bestAttack, bestDefense = 0, 0
	for _, def in ItemConfig.Items do
		bestAttack = math.max(bestAttack, def.Attack or 0)
		bestDefense = math.max(bestDefense, def.Defense or 0)
	end
	local inputs = newCharacter()
	inputs.Level = 10
	inputs.Attributes.STR = (10 - 1) * ProgressionConfig.StatPointsPerLevel
	inputs.Attack = bestAttack
	inputs.Defense = bestDefense
	local power = PowerRules.calculate(inputs, config)
	equal(power >= C_RANK_MINIMUM, true, "C minimum, got " .. power)
end)

test("real config (P6-M2): Power keeps growing up to level 20", function()
	local inputs = newCharacter()
	inputs.Level = ProgressionConfig.MaxLevel
	inputs.Attributes.VIT = (ProgressionConfig.MaxLevel - 1) * ProgressionConfig.StatPointsPerLevel
	local expected = config.Base
		+ config.PerLevel * (ProgressionConfig.MaxLevel - 1)
		+ config.PerAttributePoint * inputs.Attributes.VIT
	equal(ProgressionConfig.MaxLevel, 20, "cap")
	equal(PowerRules.calculate(inputs, config), expected, "level 20, every point spent")
end)

Harness.finish("PowerRules")
