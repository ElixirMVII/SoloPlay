--!strict
-- Unit tests for src/server/ServerModules/RewardRules.luau and the real LootConfig.
-- Run: lune run tests/RewardRules.spec.luau

local Harness = require("./Harness")
local RewardRules = require("../src/server/ServerModules/RewardRules")
local LootConfig = require("../src/server/ServerConfig/LootConfig")
local ItemConfig = require("../src/shared/Config/ItemConfig")
local DungeonConfig = require("../src/shared/Config/DungeonConfig")
local CoreConfig = require("../src/shared/Config/CoreConfig")

local test, equal = Harness.test, Harness.equal

local catalog: RewardRules.Catalog = ItemConfig :: any

-- A random() that returns these numbers in order (and errors if it runs out).
local function sequence(numbers: { number }): () -> number
	local index = 0
	return function(): number
		index += 1
		local value = numbers[index]
		assert(value ~= nil, "random() called more often than expected")
		return value
	end
end

-- A small loot table for exact checks.
local SMALL: RewardRules.RunLoot = {
	Materials = {
		{ Type = "MagicStone", Min = 2, Max = 4 },
		{ Type = "MonsterRemains", Min = 0, Max = 1 },
	},
	ItemChance = 0.5,
	Items = {
		{ Type = "TrainingSword", Weight = 3 },
		{ Type = "HunterBlade", Weight = 1 },
	},
	BagFull = { Type = "MagicStone", Amount = 2 },
}

local function count(map: { [string]: any }): number
	local n = 0
	for _ in map do
		n += 1
	end
	return n
end

print("RewardRules")

test("a run's grant id is made from its RunId", function()
	equal(RewardRules.runGrantId("1234-ABCD"), "Run:1234-ABCD")
end)

test("rollAmount covers min to max, both included", function()
	equal(RewardRules.rollAmount(2, 4, 0), 2, "lowest roll")
	equal(RewardRules.rollAmount(2, 4, 0.34), 3, "middle")
	equal(RewardRules.rollAmount(2, 4, 0.67), 4, "top third")
	equal(RewardRules.rollAmount(2, 4, 0.999999), 4, "highest roll")
	equal(RewardRules.rollAmount(3, 3, 0.7), 3, "min equals max")
	equal(RewardRules.rollAmount(5, 1, 0.5), 5, "max below min gives min")
end)

test("pickWeighted follows the weights and skips weight 0", function()
	local entries = {
		{ Type = "A", Weight = 3 },
		{ Type = "Never", Weight = 0 },
		{ Type = "B", Weight = 1 },
	}
	equal((RewardRules.pickWeighted(entries, 0) :: any).Type, "A", "start")
	equal((RewardRules.pickWeighted(entries, 0.74) :: any).Type, "A", "end of A's share")
	equal((RewardRules.pickWeighted(entries, 0.76) :: any).Type, "B", "B's share")
	equal((RewardRules.pickWeighted(entries, 0.9999999) :: any).Type, "B", "very top")
	equal(RewardRules.pickWeighted({ { Type = "Z", Weight = 0 } }, 0.5), nil, "nothing to pick")
	equal(RewardRules.pickWeighted({}, 0.5), nil, "empty")
end)

test("roll uses one number per material, then the item chance, then the item", function()
	local reward = RewardRules.roll(SMALL, sequence({ 0, 0.9, 0.2, 0.8 }))
	equal(reward.Materials.MagicStone, 2, "stone (lowest)")
	equal(reward.Materials.MonsterRemains, 1, "remains (top)")
	equal(reward.Item, "HunterBlade", "item picked by the last number")
end)

test("roll: no item when the chance roll misses; zero amounts are left out", function()
	local reward = RewardRules.roll(SMALL, sequence({ 0.999, 0.1, 0.5 }))
	equal(reward.Materials.MagicStone, 4, "stone (highest)")
	equal(reward.Materials.MonsterRemains, nil, "0 remains left out")
	equal(reward.Item, nil, "chance missed")
end)

test("withBonus adds a share of each material, rounded half up (P5-M5)", function()
	local materials = { MagicStone = 3, MonsterRemains = 1 }
	local more = RewardRules.withBonus(materials, 0.5)
	equal(more.MagicStone, 5, "3 x 1.5 = 4.5 -> 5")
	equal(more.MonsterRemains, 2, "1 x 1.5 = 1.5 -> 2")
	equal(materials.MagicStone, 3, "the input is not changed")
	local same = RewardRules.withBonus(materials, 0)
	equal(same ~= materials, true, "a new table")
	equal(same.MagicStone, 3, "no bonus: same amount")
	equal(RewardRules.withBonus({ MagicStone = 4 }, 0.5).MagicStone, 6, "4 x 1.5 = 6")
	equal(next(RewardRules.withBonus({}, 0.5)), nil, "nothing stays nothing")
end)

test("replaceItem swaps the item for the BagFull materials without changing the reward", function()
	local reward: RewardRules.Reward = { Materials = { MagicStone = 3 }, Item = "HunterBlade" }
	local replaced = RewardRules.replaceItem(reward, SMALL)
	equal(replaced.Item, nil, "no item")
	equal(replaced.Materials.MagicStone, 5, "stones added")
	equal(reward.Item, "HunterBlade", "original item kept")
	equal(reward.Materials.MagicStone, 3, "original materials kept")
end)

test("a recorded grant is found; recording does not change the input", function()
	local grants = { ["Run:old"] = 100 }
	local result = RewardRules.recordGrant(grants, "Run:new", 200, 10)
	equal(RewardRules.hasGrant(result, "Run:new"), true, "new id")
	equal(RewardRules.hasGrant(result, "Run:old"), true, "old id kept")
	equal(RewardRules.hasGrant(grants, "Run:new"), false, "input unchanged")
	equal(RewardRules.hasGrant(result, "Run:other"), false, "unknown id")
end)

test("past the limit the oldest ids are dropped, never the new one", function()
	local grants: { [string]: number } = {}
	for index = 1, 5 do
		grants["Run:" .. index] = 1000 + index
	end
	-- The clock went backwards: the new id is the oldest by time but must stay.
	local result = RewardRules.recordGrant(grants, "Run:new", 10, 5)
	equal(count(result), 5, "count")
	equal(result["Run:new"], 10, "new id kept")
	equal(result["Run:1"], nil, "oldest dropped")
	equal(result["Run:5"], 1005, "newest kept")
end)

test("recording the same id again does not add a second entry", function()
	local result = RewardRules.recordGrant({ ["Run:a"] = 1 }, "Run:a", 5, 10)
	equal(count(result), 1, "count")
	equal(result["Run:a"], 5, "time updated")
end)

test("the real LootConfig has no mistakes", function()
	local problems = RewardRules.checkLoot(LootConfig.Runs :: any, catalog, CoreConfig.Cores)
	equal(#problems, 0, table.concat(problems, "; "))
end)

test("the Tutorial Gate gives nothing per run and the first Core once (P4-M3)", function()
	local loot = LootConfig.Runs.Tutorial :: RewardRules.RunLoot
	local reward = RewardRules.roll(loot, sequence({ 0.5 }))
	equal(next(reward.Materials), nil, "no materials")
	equal(reward.Item, nil, "no item")
	local core, flag = RewardRules.firstClearCore(loot, {})
	equal(core, "EchoCore", "first clear")
	equal(flag, "TutorialDone", "flag")
	core, flag = RewardRules.firstClearCore(loot, { TutorialDone = true })
	equal(core, nil, "already given")
	equal(flag, nil, "no flag")
	equal(RewardRules.firstClearCore(LootConfig.Runs.GrayboxD :: RewardRules.RunLoot, {}), nil, "D has none")
end)

test("checkLoot finds a first-clear Core that does not exist", function()
	local loot: RewardRules.RunLoot = {
		Materials = {},
		ItemChance = 0,
		Items = {},
		BagFull = { Type = "MagicStone", Amount = 0 },
		FirstClear = { Core = "NoSuchCore", Flag = "" },
	}
	local problems = RewardRules.checkLoot({ Bad = loot }, catalog, CoreConfig.Cores)
	equal(#problems, 2, table.concat(problems, "; "))
end)

test("every dungeon in DungeonConfig has a loot table", function()
	for dungeonId in DungeonConfig.Dungeons do
		equal(LootConfig.Runs[dungeonId] ~= nil, true, dungeonId)
	end
end)

test("checkLoot finds unknown types, bad ranges, chances and weights", function()
	local broken: RewardRules.RunLoot = {
		Materials = {
			{ Type = "Gold", Min = 1, Max = 2 },
			{ Type = "MagicStone", Min = 3, Max = 1 },
		},
		ItemChance = 1.5,
		Items = {
			{ Type = "LaserSword", Weight = 1 },
			{ Type = "ClothVest", Weight = 0 },
		},
		BagFull = { Type = "Gold", Amount = -1 },
	}
	local problems = RewardRules.checkLoot({ Broken = broken }, catalog)
	equal(#problems, 7, table.concat(problems, "; "))
end)

test("a chance with no items to pick is a mistake", function()
	local loot: RewardRules.RunLoot = {
		Materials = {},
		ItemChance = 0.3,
		Items = {},
		BagFull = { Type = "MagicStone", Amount = 1 },
	}
	equal(#RewardRules.checkLoot({ X = loot }, catalog), 1)
end)

test("describe lists materials in display order, then the item", function()
	local reward: RewardRules.Reward = {
		Materials = { MonsterRemains = 1, MagicStone = 3 },
		Item = "HunterBlade",
	}
	equal(RewardRules.describe(reward, catalog), "Magic Stone x3, Monster Remains x1, Hunter Blade")
	equal(RewardRules.describe({ Materials = {} }, catalog), "nothing", "empty")
end)

test("materialList puts types missing from the order last, sorted", function()
	local list = RewardRules.materialList({ Zeta = 1, MagicStone = 2, Alpha = 3, Empty = 0 }, { "MagicStone" })
	equal(#list, 3, "count (zero left out)")
	equal(list[1].Type, "MagicStone", "ordered first")
	equal(list[2].Type, "Alpha", "then sorted")
	equal(list[3].Type, "Zeta", "last")
end)

test("the D Rank loot stays in its ranges over many rolls", function()
	local loot = LootConfig.Runs.GrayboxD :: RewardRules.RunLoot
	-- A fixed pseudo-random sequence, so the test always gives the same result.
	-- (Park-Miller: the products stay below 2^53, so they are exact.)
	local state = 12345
	local function random(): number
		state = (state * 16807) % 2147483647
		return (state - 1) / 2147483646
	end
	local rolls = 4000
	local items = 0
	local seen: { [string]: boolean } = {}
	for _ = 1, rolls do
		local reward = RewardRules.roll(loot, random)
		for _, entry in loot.Materials do
			local amount = reward.Materials[entry.Type] or 0
			assert(amount >= entry.Min and amount <= entry.Max, `{entry.Type} out of range: {amount}`)
		end
		if reward.Item then
			items += 1
			seen[reward.Item] = true
		end
	end
	local rate = items / rolls
	equal(math.abs(rate - loot.ItemChance) < 0.03, true, `item rate {rate}`)
	for _, entry in loot.Items do
		equal(seen[entry.Type], true, "dropped at least once: " .. entry.Type)
	end
end)

test("P6-M9: Rift Crystal and the Rare items drop only in the C Rank Gate", function()
	for dungeonId, loot in LootConfig.Runs do
		local crystal, rare = false, false
		for _, entry in loot.Materials do
			crystal = crystal or entry.Type == "RiftCrystal"
		end
		for _, entry in loot.Items or {} do
			local def = ItemConfig.Items[entry.Type]
			rare = rare or (def ~= nil and def.Rarity == "Rare")
		end
		local isC = DungeonConfig.Dungeons[dungeonId].Rank == "C"
		equal(crystal, isC, dungeonId .. " Rift Crystal")
		equal(rare, isC, dungeonId .. " Rare items")
	end
	-- One item drop in four is Rare in the C Gate.
	local total, rareWeight = 0, 0
	for _, entry in LootConfig.Runs.GrayboxC.Items do
		total += entry.Weight
		if ItemConfig.Items[entry.Type].Rarity == "Rare" then
			rareWeight += entry.Weight
		end
	end
	equal(rareWeight / total, 0.25, "a quarter of the item weight")
end)

Harness.finish("RewardRules")
