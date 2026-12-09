--!strict
-- Unit tests for src/shared/Economy/SellRules.luau and the real EconomyConfig.
-- Run: lune run tests/SellRules.spec.luau

local Harness = require("./Harness")
local SellRules = require("../src/shared/Economy/SellRules")
local EconomyConfig = require("../src/shared/Config/EconomyConfig")
local ItemConfig = require("../src/shared/Config/ItemConfig")

local test, equal = Harness.test, Harness.equal

local PRICES = { MagicStone = 5, MonsterRemains = 8 }
local MAX_GOLD = 1000

print("SellRules")

test("the real config: every material has a price, and every price is valid", function()
	local problems = SellRules.checkConfig(EconomyConfig.SellPrices, ItemConfig.Materials)
	equal(#problems, 0, table.concat(problems, "; "))
	for _, materialType in ItemConfig.MaterialOrder do
		equal(type(EconomyConfig.SellPrices[materialType]), "number", materialType)
	end
	equal(EconomyConfig.MaxSellAmount >= ItemConfig.MaxMaterialStack, true, "a full stack sells in one go")
	equal(EconomyConfig.MarketRange > 10, true, "past the prompt's reach")
end)

test("selling takes the materials and adds the Gold in one result", function()
	local materials = { MagicStone = 6, MonsterRemains = 2 }
	local result, problem = SellRules.sell(materials, 10, "MagicStone", 4, PRICES, MAX_GOLD)
	equal(problem, nil, "problem")
	assert(result)
	equal(result.Earned, 20, "earned")
	equal(result.Gold, 30, "gold")
	equal(result.Materials.MagicStone, 2, "left")
	equal(result.Materials.MonsterRemains, 2, "other material untouched")
	equal(materials.MagicStone, 6, "the old table is not changed")
end)

test("selling the last ones removes the entry", function()
	local result = SellRules.sell({ MonsterRemains = 3 }, 0, "MonsterRemains", 3, PRICES, MAX_GOLD)
	assert(result)
	equal(result.Materials.MonsterRemains, nil, "removed")
	equal(result.Gold, 24, "gold")
end)

test("refuses materials the Market does not buy", function()
	local result, problem = SellRules.sell({ Dust = 5 }, 0, "Dust", 1, PRICES, MAX_GOLD)
	equal(result, nil, "result")
	equal(problem, "NotForSale", "problem")
end)

test("refuses amounts that are not whole numbers above 0", function()
	for _, amount in { 0, -1, 1.5, 0 / 0, math.huge } do
		local result, problem = SellRules.sell({ MagicStone = 5 }, 0, "MagicStone", amount, PRICES, MAX_GOLD)
		equal(result, nil, "result " .. tostring(amount))
		equal(problem, "BadAmount", "problem " .. tostring(amount))
	end
end)

test("refuses selling more than the player has", function()
	local result, problem = SellRules.sell({ MagicStone = 2 }, 0, "MagicStone", 3, PRICES, MAX_GOLD)
	equal(result, nil, "result")
	equal(problem, "NotEnough", "problem")
	result, problem = SellRules.sell({}, 0, "MagicStone", 1, PRICES, MAX_GOLD)
	equal(problem, "NotEnough", "none at all")
end)

test("refuses a sale that would pass the Gold limit, and keeps the materials", function()
	local materials = { MonsterRemains = 10 }
	local result, problem = SellRules.sell(materials, 990, "MonsterRemains", 2, PRICES, MAX_GOLD)
	equal(result, nil, "result")
	equal(problem, "GoldFull", "problem")
	equal(materials.MonsterRemains, 10, "kept")
	result = SellRules.sell(materials, 984, "MonsterRemains", 2, PRICES, MAX_GOLD)
	assert(result)
	equal(result.Gold, MAX_GOLD, "exactly the limit is fine")
end)

test("value prices an amount, or nil when not for sale", function()
	equal(SellRules.value(PRICES, "MagicStone", 3), 15, "magic stone")
	equal(SellRules.value(PRICES, "Dust", 3), nil, "not for sale")
end)

test("checkConfig reports unknown materials and bad prices", function()
	local problems = SellRules.checkConfig({ MagicStone = 0, Dust = 3, MonsterRemains = 2.5 }, ItemConfig.Materials)
	equal(#problems, 3, table.concat(problems, "; "))
end)

Harness.finish("SellRules")
