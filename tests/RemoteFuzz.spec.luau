--!strict
-- P7-M2: fuzz tests for everything that judges a value sent by a client (GDD §7.5, §14.6).
-- Run: lune run tests/RemoteFuzz.spec.luau
--
-- Each RemoteEvent handler (Services/*) first checks the values with Validate, then hands them
-- to a pure rules module. These tests copy that order for every remote that changes a profile
-- and throw a corpus of bad values (wrong types, NaN, infinity, huge and odd text, tables,
-- tables that error when read) plus thousands of random ones at it. Nothing may error, and
-- nothing may be accepted unless it is exactly a valid request. The handlers themselves need
-- Roblox: the Studio half of this test is docs/tests/P7-M2.md (a client firing junk at every
-- remote).

local Harness = require("./Harness")
local AttributeRules = require("../src/shared/Progression/AttributeRules")
local ClassConfig = require("../src/shared/Config/ClassConfig")
local ClassRules = require("../src/shared/Progression/ClassRules")
local CoreConfig = require("../src/shared/Config/CoreConfig")
local CoreRules = require("../src/shared/Inventory/CoreRules")
local CraftRules = require("../src/shared/Economy/CraftRules")
local EconomyConfig = require("../src/shared/Config/EconomyConfig")
local InventoryRules = require("../src/shared/Inventory/InventoryRules")
local ItemConfig = require("../src/shared/Config/ItemConfig")
local ProgressionConfig = require("../src/shared/Config/ProgressionConfig")
local SellRules = require("../src/shared/Economy/SellRules")
local Validate = require("../src/shared/Util/Validate")

local test, equal = Harness.test, Harness.equal

-- The longest text the handlers accept (they use 32 to 64).
local MAX_TEXT = 64

-- A table that errors when anything reads it. A real remote strips metatables, but Validate
-- promises never to error whatever it is given.
local trap = setmetatable({}, {
	__index = function()
		error("trap read")
	end,
	__len = function()
		error("trap length")
	end,
	__eq = function()
		error("trap compare")
	end,
	__tostring = function()
		error("trap text")
	end,
})

-- Bad and borderline values. Index 1 stays nil on purpose (sent as "nothing").
local CORPUS: { any } = {
	true,
	false,
	0,
	-1,
	1,
	1.5,
	-0.5,
	0 / 0,
	math.huge,
	-math.huge,
	2 ^ 31,
	2 ^ 53,
	-2 ^ 53,
	1e308,
	"",
	" ",
	"\0",
	"\0STR",
	"STR\0",
	string.rep("A", 10_000),
	string.rep("x", MAX_TEXT + 1),
	"__index",
	"__newindex",
	"Sync",
	"STR",
	"str",
	"Hunter",
	"Duelist",
	"Weapon",
	"MagicStone",
	"EmberCore",
	"../../",
	"\u{FFFF}\u{202E}",
	"1",
	"nan",
	{},
	{ 1, 2, 3 },
	{ "STR" },
	{ Id = "s", Type = "Sword" },
	{ [0 / 0 == 0 / 0 and 1 or 2] = true },
	trap,
	buffer.create(8),
	function() end,
	coroutine.create(function() end),
}

-- Random text and numbers, the same every run: a small fixed-seed generator (Lune has no
-- Roblox Random).
local seed = 72024
local function nextNumber(): number -- 0 <= n < 1
	seed = (seed * 1103515245 + 12345) % 2147483648
	return seed / 2147483648
end
local function nextInteger(min: number, max: number): number
	return min + math.floor(nextNumber() * (max - min + 1))
end
local function randomText(): string
	local bytes = {}
	for index = 1, nextInteger(0, 80) do
		bytes[index] = string.char(nextInteger(0, 255))
	end
	return table.concat(bytes)
end
local function randomNumber(): number
	local kind = nextInteger(1, 4)
	if kind == 1 then
		return nextInteger(-1000, 1000)
	elseif kind == 2 then
		return (nextNumber() - 0.5) * 2000
	elseif kind == 3 then
		return nextInteger(-2 ^ 31, 2 ^ 31)
	end
	return nextNumber() * 10 ^ nextInteger(-10, 300)
end

-- Every value to try: nil, the corpus, then RANDOM_COUNT random texts and numbers.
local RANDOM_COUNT = 1500
local VALUES: { any } = { nil :: any }
local valueCount = 1
for _, value in CORPUS do
	valueCount += 1
	VALUES[valueCount] = value
end
for _ = 1, RANDOM_COUNT do
	valueCount += 1
	VALUES[valueCount] = randomText()
	valueCount += 1
	VALUES[valueCount] = randomNumber()
end

local function eachValue(fn: (value: any, index: number) -> ())
	for index = 1, valueCount do
		fn(VALUES[index], index)
	end
end

-- Runs fn and fails the test with the value if it errors.
local function noError(label: string, value: any, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		local shown = if type(value) == "string" then string.format("%q", string.sub(value, 1, 40)) else typeof(value)
		error(string.format("%s errored for %s: %s", label, shown, tostring(err)), 0)
	end
end

local function isWhole(value: any, min: number, max: number): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and value >= min and value <= max
end

print("RemoteFuzz")
print(string.format("        %d values per argument", valueCount))

-- ===== Validate (every remote's first check) =====

test("Validate never errors and accepts only exact values", function()
	local allowed = { BasicAttack = true, Dodge = true }
	eachValue(function(value)
		noError("Validate", value, function()
			local finite = Validate.isFiniteNumber(value)
			equal(type(finite), "boolean", "isFiniteNumber gives a boolean")
			if finite then
				assert(type(value) == "number" and value == value and math.abs(value) ~= math.huge, "finite")
			end
			if Validate.isIntegerInRange(value, 1, 10) then
				assert(isWhole(value, 1, 10), "integer in range")
			end
			if Validate.isShortString(value, MAX_TEXT) then
				assert(type(value) == "string" and #value >= 1 and #value <= MAX_TEXT, "short string")
			end
			if Validate.isOneOf(value, allowed, MAX_TEXT) then
				assert(value == "BasicAttack" or value == "Dodge", "one of")
			end
		end)
	end)
	equal(Validate.argCountInRange(3, 1, 2), false, "an extra value")
end)

-- ===== AttributeRequest (ProgressionService): name, amount =====

test("AttributeRequest: only a real attribute and a whole amount the player has", function()
	local config: AttributeRules.Config = ProgressionConfig.Attributes :: any
	local points = 5
	local accepted = 0
	eachValue(function(name)
		for _, amount in { nil :: any, 0, 1, 2, 5, 6, 1.5, 0 / 0, math.huge, "1", {}, trap, randomNumber() } do
			noError("AttributeRules.spend", name, function()
				local value, left = AttributeRules.spend(0, points, name, amount, config)
				if value ~= nil then
					accepted += 1
					assert(AttributeRules.isName(name, config), "a real attribute")
					assert(isWhole(amount, 1, math.min(points, config.MaxSpendPerRequest)), "a whole amount")
					equal(value, amount, "value")
					equal(left, points - amount, "points left")
				end
			end)
		end
		noError("AttributeRules.spend amount", name, function()
			local value = AttributeRules.spend(0, points, "STR", name, config)
			if value ~= nil then
				assert(isWhole(name, 1, points), "a whole amount")
			end
		end)
	end)
	equal(accepted > 0, true, "the valid requests in the corpus were accepted")
end)

-- ===== InventoryRequest (InventoryService): action, value =====

test("InventoryRequest: equip, unequip and socket only what the player owns", function()
	local config: InventoryRules.Config = ItemConfig :: any
	local catalog: CoreRules.Catalog = CoreConfig.Cores :: any
	local items = { { Id = "item-1", Type = "TrainingSword" }, { Id = "item-2", Type = "LeatherCoat" } }
	local cores = { { Id = "core-1", Type = "EchoCore", Quality = 100 } }
	local equipped: { [string]: string } = { Weapon = "item-1" }
	eachValue(function(value)
		-- The handler first requires a short string.
		local gated = Validate.isShortString(value, MAX_TEXT)
		noError("InventoryRules", value, function()
			local newEquipped = InventoryRules.equip(items, equipped, if gated then value else nil, config)
			if newEquipped then
				assert(value == "item-1" or value == "item-2", "an owned item")
			end
			local unequipped = InventoryRules.unequip(equipped, value, config)
			if unequipped then
				equal(value, "Weapon", "a real, filled slot")
			end
			local problem = CoreRules.checkSocket(cores, nil, value, catalog)
			if problem == nil then
				equal(value, "core-1", "an owned Core")
			end
		end)
	end)
	equal(equipped.Weapon, "item-1", "the profile's table was never changed")
end)

-- ===== ClassRequest (ClassService): "SetClass", class =====

test("ClassRequest: only an unlocked class that is not the current one", function()
	local classes: ClassRules.Classes = ClassConfig.Classes :: any
	local unlocked = { Hunter = true, Duelist = true }
	eachValue(function(value)
		if not Validate.isShortString(value, MAX_TEXT) then
			return -- refused by the handler before the rules
		end
		noError("ClassRules.checkChange", value, function()
			local check = ClassRules.checkChange(classes, unlocked, "Hunter", value)
			if check == "Ok" then
				equal(value, "Duelist", "the only allowed change")
			end
		end)
	end)
	equal(ClassRules.checkChange(classes, { Hunter = true }, "Hunter", "Duelist"), "Locked", "locked")
end)

-- ===== CraftingRequest (CraftingService): Sell / Craft / Reroll =====

test("CraftingRequest Sell: only owned materials, never past the Gold limit", function()
	local materials = { MagicStone = 10, MonsterRemains = 3 }
	local gold = EconomyConfig.MaxGold - 20
	eachValue(function(materialType)
		for _, amount in { nil :: any, 1, 3, 10, 11, 0, -1, 1.5, 0 / 0, math.huge, EconomyConfig.MaxSellAmount + 1 } do
			local gated = Validate.isShortString(materialType, MAX_TEXT)
				and Validate.isIntegerInRange(amount, 1, EconomyConfig.MaxSellAmount)
			if gated then
				noError("SellRules.sell", materialType, function()
					local result = SellRules.sell(
						materials,
						gold,
						materialType,
						amount,
						EconomyConfig.SellPrices,
						EconomyConfig.MaxGold
					)
					if result then
						assert(materials[materialType] ~= nil and amount <= materials[materialType], "owned")
						assert(result.Gold <= EconomyConfig.MaxGold, "within the Gold limit")
						assert((result.Materials[materialType] or 0) >= 0, "never below zero")
					end
				end)
			end
		end
	end)
	equal(materials.MagicStone, 10, "the profile's table was never changed")
end)

test("CraftingRequest Craft and Reroll: only real recipes the player can pay", function()
	local materials = { MagicStone = 100, MonsterRemains = 100, RiftCrystal = 100 }
	eachValue(function(coreType)
		if not Validate.isShortString(coreType, MAX_TEXT) then
			return
		end
		noError("CraftRules.craft", coreType, function()
			local recipe = (EconomyConfig.CoreRecipes :: any)[coreType]
			local result = CraftRules.craft(materials, 1000, 0, recipe, CoreConfig.MaxCores)
			if result then
				assert(CoreConfig.Cores[coreType] ~= nil, "a real Core type")
				assert(result.Gold >= 0, "Gold never below zero")
			end
		end)
	end)
	equal(CraftRules.reroll(10, true, EconomyConfig.RerollGold), nil, "not enough Gold")
	equal(materials.MagicStone, 100, "the profile's table was never changed")
end)

Harness.finish("RemoteFuzz")
