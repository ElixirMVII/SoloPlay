--!strict
-- Unit tests for src/shared/Progression/LevelRules.luau and the real ProgressionConfig.
-- Run: lune run tests/LevelRules.spec.luau

local Harness = require("./Harness")
local LevelRules = require("../src/shared/Progression/LevelRules")
local ProgressionConfig = require("../src/shared/Config/ProgressionConfig")

local test, equal = Harness.test, Harness.equal

-- A small config so the numbers are easy to follow: 10, 20, 30 EXP for levels 1 → 4.
local SMALL: LevelRules.Config = {
	MaxLevel = 4,
	ExpToNext = { 10, 20, 30 },
	StatPointsPerLevel = 3,
	ManaPerLevel = 5,
}

print("LevelRules")

test("expToNext gives the next step, and nil at the max level", function()
	equal(LevelRules.expToNext(1, SMALL), 10, "level 1")
	equal(LevelRules.expToNext(3, SMALL), 30, "level 3")
	equal(LevelRules.expToNext(4, SMALL), nil, "max")
end)

test("addExp below the next level only adds EXP", function()
	local level, exp, gained = LevelRules.addExp(1, 2, 5, SMALL)
	equal(level, 1, "level")
	equal(exp, 7, "exp")
	equal(gained, 0, "gained")
end)

test("addExp exactly at the step levels up with 0 left", function()
	local level, exp, gained = LevelRules.addExp(1, 0, 10, SMALL)
	equal(level, 2, "level")
	equal(exp, 0, "exp")
	equal(gained, 1, "gained")
end)

test("addExp can give several levels and keeps the rest", function()
	-- 10 + 20 = 30 for two levels, 5 left over.
	local level, exp, gained = LevelRules.addExp(1, 0, 35, SMALL)
	equal(level, 3, "level")
	equal(exp, 5, "exp")
	equal(gained, 2, "gained")
end)

test("addExp stops at the max level and keeps no extra EXP", function()
	local level, exp, gained = LevelRules.addExp(3, 25, 1000, SMALL)
	equal(level, 4, "level")
	equal(exp, 0, "exp")
	equal(gained, 1, "gained")
	local again, againExp, againGained = LevelRules.addExp(4, 0, 50, SMALL)
	equal(again, 4, "still max")
	equal(againExp, 0, "no exp at max")
	equal(againGained, 0, "no level")
end)

test("repair fixes a level above the max and carries extra EXP", function()
	equal(select(1, LevelRules.repair(9, 0, SMALL)), 4, "level above max")
	local level, exp = LevelRules.repair(1, 15, SMALL)
	equal(level, 2, "carried level")
	equal(exp, 5, "carried exp")
	local same, sameExp = LevelRules.repair(2, 3, SMALL)
	equal(same, 2, "valid level unchanged")
	equal(sameExp, 3, "valid exp unchanged")
end)

test("totalExp counts everything since level 1", function()
	equal(LevelRules.totalExp(1, 7, SMALL), 7, "level 1")
	equal(LevelRules.totalExp(3, 5, SMALL), 10 + 20 + 5, "level 3")
end)

test("maxMana grows with level", function()
	equal(LevelRules.maxMana(1, 100, SMALL), 100, "level 1")
	equal(LevelRules.maxMana(4, 100, SMALL), 115, "level 4")
	equal(LevelRules.maxMana(99, 100, SMALL), 115, "capped at max level")
end)

test("the real ProgressionConfig has one step per level and steps that grow", function()
	local config = ProgressionConfig :: any
	equal(#config.ExpToNext, config.MaxLevel - 1, "steps")
	for i = 2, #config.ExpToNext do
		equal(config.ExpToNext[i] > config.ExpToNext[i - 1], true, "step " .. i)
	end
	for _, step in config.ExpToNext do
		equal(step > 0 and step % 1 == 0, true, "whole positive " .. tostring(step))
	end
end)

test("real config (P6-M2): level cap 20 with the Phase 6 steps", function()
	local config: LevelRules.Config = ProgressionConfig :: any
	equal(config.MaxLevel, 20, "cap")
	local phase6 = { 1200, 1400, 1650, 1900, 2200, 2500, 2850, 3200, 3600, 4000 }
	for i, step in phase6 do
		equal(LevelRules.expToNext(9 + i, config), step, "level " .. (9 + i))
	end
	equal(LevelRules.expToNext(20, config), nil, "nothing past 20")
	equal(LevelRules.totalExp(10, 0, config), 4170, "1 to 10")
	equal(LevelRules.totalExp(20, 0, config), 28670, "1 to 20")
end)

test("real config (P6-M2): a level 10 save keeps its level and now earns towards 11", function()
	local config: LevelRules.Config = ProgressionConfig :: any
	local level, exp = LevelRules.repair(10, 0, config)
	equal(level, 10, "level kept")
	equal(exp, 0, "exp kept")
	local newLevel, newExp, gained = LevelRules.addExp(10, 0, 1250, config)
	equal(newLevel, 11, "level 11")
	equal(newExp, 50, "carried over")
	equal(gained, 1, "one level")
	newLevel, newExp, gained = LevelRules.addExp(19, 3999, 500, config)
	equal(newLevel, 20, "max")
	equal(newExp, 0, "no EXP kept at the max")
	equal(gained, 1, "one level")
end)

test("real config (P6-M2): max mana at level 20", function()
	local config: LevelRules.Config = ProgressionConfig :: any
	equal(LevelRules.maxMana(20, 100, config), 100 + 19 * config.ManaPerLevel, "level 20")
	equal(LevelRules.maxMana(25, 100, config), 100 + 19 * config.ManaPerLevel, "capped")
end)

Harness.finish("LevelRules")
