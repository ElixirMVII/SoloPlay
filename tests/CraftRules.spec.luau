--!strict
-- Unit tests for src/shared/Economy/CraftRules.luau and the real EconomyConfig recipes.
-- Run: lune run tests/CraftRules.spec.luau

local Harness = require("./Harness")
local CraftRules = require("../src/shared/Economy/CraftRules")
local EconomyConfig = require("../src/shared/Config/EconomyConfig")
local CoreConfig = require("../src/shared/Config/CoreConfig")
local ItemConfig = require("../src/shared/Config/ItemConfig")

local test, equal = Harness.test, Harness.equal

local RECIPE = { Materials = { MagicStone = 9, MonsterRemains = 6 }, Gold = 60 }
local MAX_CORES = 5

print("CraftRules")

test("the real config: every Core has a valid recipe, listed once", function()
	local problems =
		CraftRules.check(EconomyConfig.CoreRecipes, EconomyConfig.RecipeOrder, CoreConfig.Cores, ItemConfig.Materials)
	equal(#problems, 0, table.concat(problems, "; "))
	for coreType in CoreConfig.Cores do
		equal(EconomyConfig.CoreRecipes[coreType] ~= nil, true, coreType)
	end
	equal(EconomyConfig.ForgeRange > 10, true, "past the prompt's reach")
end)

test("crafting takes the materials and the Gold in one result", function()
	local materials = { MagicStone = 10, MonsterRemains = 6 }
	local result, problem = CraftRules.craft(materials, 75, 1, RECIPE, MAX_CORES)
	equal(problem, nil, "problem")
	assert(result)
	equal(result.Materials.MagicStone, 1, "magic stone left")
	equal(result.Materials.MonsterRemains, nil, "used up: removed")
	equal(result.Gold, 15, "gold left")
	equal(materials.MagicStone, 10, "the old table is not changed")
	equal(materials.MonsterRemains, 6, "the old table is not changed")
end)

test("exactly enough is enough, and other materials are kept", function()
	local result = CraftRules.craft({ MagicStone = 9, MonsterRemains = 6, Dust = 2 }, 60, 0, RECIPE, MAX_CORES)
	assert(result)
	equal(result.Gold, 0, "gold")
	equal(result.Materials.MagicStone, nil, "magic stone")
	equal(result.Materials.Dust, 2, "untouched")
end)

test("refuses an unknown recipe", function()
	local result, problem = CraftRules.craft({ MagicStone = 99 }, 999, 0, nil, MAX_CORES)
	equal(result, nil, "result")
	equal(problem, "UnknownRecipe", "problem")
end)

test("refuses when the player already owns the most Cores", function()
	local result, problem =
		CraftRules.craft({ MagicStone = 99, MonsterRemains = 99 }, 999, MAX_CORES, RECIPE, MAX_CORES)
	equal(result, nil, "result")
	equal(problem, "CoreLimit", "problem")
	result = CraftRules.craft({ MagicStone = 99, MonsterRemains = 99 }, 999, MAX_CORES - 1, RECIPE, MAX_CORES)
	equal(result ~= nil, true, "one below the limit is fine")
end)

test("refuses without enough of any material", function()
	local _, problem = CraftRules.craft({ MagicStone = 8, MonsterRemains = 6 }, 999, 0, RECIPE, MAX_CORES)
	equal(problem, "NotEnough", "magic stone short")
	_, problem = CraftRules.craft({ MagicStone = 9 }, 999, 0, RECIPE, MAX_CORES)
	equal(problem, "NotEnough", "no monster remains")
end)

test("refuses without enough Gold, and keeps everything", function()
	local materials = { MagicStone = 9, MonsterRemains = 6 }
	local result, problem = CraftRules.craft(materials, 59, 0, RECIPE, MAX_CORES)
	equal(result, nil, "result")
	equal(problem, "NotEnoughGold", "problem")
	equal(materials.MagicStone, 9, "kept")
end)

test("check reports unknown Cores and materials, bad amounts and a bad order", function()
	local recipes = {
		MysteryCore = { Materials = { MagicStone = 1 }, Gold = 0 }, -- unknown Core
		EmberCore = { Materials = { Dust = 1, MagicStone = 0 }, Gold = 1.5 }, -- 3 problems
		QuakeCore = { Materials = {}, Gold = 0 }, -- costs nothing
	}
	local problems =
		CraftRules.check(recipes, { "EmberCore", "EmberCore", "EchoCore" }, CoreConfig.Cores, ItemConfig.Materials)
	-- 1 + 3 + 1, then the order: EmberCore twice, EchoCore has no recipe, MysteryCore and
	-- QuakeCore missing.
	equal(#problems, 9, table.concat(problems, "; "))
end)

test("P5-M3: re-rolling needs a socketed Core and the Gold", function()
	local gold, problem = CraftRules.reroll(100, true, 40)
	equal(gold, 60, "paid")
	equal(problem, nil, "problem")
	gold, problem = CraftRules.reroll(40, true, 40)
	equal(gold, 0, "exactly enough")
	gold, problem = CraftRules.reroll(39, true, 40)
	equal(gold, nil, "short")
	equal(problem, "NotEnoughGold", "short")
	gold, problem = CraftRules.reroll(999, false, 40)
	equal(problem, "NoCore", "nothing socketed")
	equal(EconomyConfig.RerollGold > 0 and EconomyConfig.RerollGold % 1 == 0, true, "the real cost is whole")
end)

Harness.finish("CraftRules")
