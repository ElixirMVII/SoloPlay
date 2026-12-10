--!strict
-- Unit tests for src/shared/Inventory/InventoryRules.luau and the real ItemConfig.
-- Run: lune run tests/InventoryRules.spec.luau

local Harness = require("./Harness")
local InventoryRules = require("../src/shared/Inventory/InventoryRules")
local ItemConfig = require("../src/shared/Config/ItemConfig")

local test, equal = Harness.test, Harness.equal

local config: InventoryRules.Config = ItemConfig :: any

local SMALL: InventoryRules.Config = {
	Slots = { "Weapon", "Armor" },
	Rarities = { "Common", "Uncommon", "Rare" },
	MaxItems = 3,
	Items = {
		Sword = { DisplayName = "Sword", Slot = "Weapon", Rarity = "Common", Attack = 2 },
		Blade = { DisplayName = "Blade", Slot = "Weapon", Rarity = "Rare", Attack = 5 },
		Vest = { DisplayName = "Vest", Slot = "Armor", Rarity = "Common", Defense = 3 },
		Ring = { DisplayName = "Ring", Slot = "Accessory", Rarity = "Common" },
	},
}

local function bag(): { InventoryRules.Item }
	return { { Id = "s", Type = "Sword" }, { Id = "v", Type = "Vest" } }
end

print("InventoryRules")

-- P6-M9: Rare and better items may have one bonus stat (the other slot's), smaller than the
-- main stat; Common and Uncommon items have the main stat only.
test("every real item has a known slot, a known rarity, its main stat and at most one bonus", function()
	local rareIndex = table.find(config.Rarities, "Rare") :: number
	for key, def in config.Items do
		equal(InventoryRules.isSlot(def.Slot, config), true, key .. " slot")
		local rarityIndex = table.find(config.Rarities, def.Rarity)
		equal(rarityIndex ~= nil, true, key .. " rarity")
		local main, bonus = def.Attack, def.Defense
		if def.Slot == "Armor" then
			main, bonus = def.Defense, def.Attack
		end
		equal(type(main), "number", key .. " has its slot's main stat")
		if bonus ~= nil then
			equal((rarityIndex or 0) >= rareIndex, true, key .. " only Rare or better has a bonus stat")
			equal(bonus > 0 and bonus < (main :: number), true, key .. " bonus smaller than the main stat")
		end
	end
	equal(config.Items.RiftEdge.Defense, 2, "Rift Edge bonus Defense")
	equal(config.Items.RiftMail.Attack, 2, "Rift Mail bonus Attack")
end)

test("find returns the owned item, or nil", function()
	equal(InventoryRules.find(bag(), "v").Type, "Vest", "owned")
	equal(InventoryRules.find(bag(), "x"), nil, "not owned")
	equal(InventoryRules.find(bag(), 5), nil, "number")
end)

test("add puts a new item in a copy of the list", function()
	local items = bag()
	local newItems, problem = InventoryRules.add(items, { Id = "b", Type = "Blade" }, SMALL)
	equal(problem, nil, "problem")
	assert(newItems)
	equal(#newItems, 3, "new count")
	equal(#items, 2, "old list unchanged")
end)

test("add refuses unknown types, duplicate Ids and a full bag", function()
	local _, unknown = InventoryRules.add(bag(), { Id = "z", Type = "Nope" }, SMALL)
	equal(unknown, "UnknownType", "unknown type")
	local _, duplicate = InventoryRules.add(bag(), { Id = "s", Type = "Blade" }, SMALL)
	equal(duplicate, "DuplicateId", "duplicate")
	local full = bag()
	table.insert(full, { Id = "b", Type = "Blade" })
	local _, problem = InventoryRules.add(full, { Id = "c", Type = "Sword" }, SMALL)
	equal(problem, "InventoryFull", "full")
	local _, bad = InventoryRules.add(bag(), { Id = "", Type = "Sword" }, SMALL)
	equal(bad, "BadItem", "empty Id")
end)

test("equip puts the item in its own slot and replaces the old one", function()
	local items = bag()
	table.insert(items, { Id = "b", Type = "Blade" })
	local equipped = { Weapon = "s" }
	local newEquipped, problem = InventoryRules.equip(items, equipped, "b", SMALL)
	equal(problem, nil, "problem")
	assert(newEquipped)
	equal(newEquipped.Weapon, "b", "replaced")
	equal(equipped.Weapon, "s", "old table unchanged")
	local withArmor = InventoryRules.equip(items, newEquipped, "v", SMALL)
	assert(withArmor)
	equal(withArmor.Armor, "v", "armor")
	equal(withArmor.Weapon, "b", "weapon kept")
end)

test("equip refuses items not owned, unknown types and unknown slots", function()
	local _, notOwned = InventoryRules.equip(bag(), {}, "x", SMALL)
	equal(notOwned, "NotOwned", "not owned")
	local _, badId = InventoryRules.equip(bag(), {}, { "s" }, SMALL)
	equal(badId, "NotOwned", "table id")
	local _, unknown = InventoryRules.equip({ { Id = "r", Type = "Removed" } }, {}, "r", SMALL)
	equal(unknown, "UnknownType", "removed type")
	local _, slot = InventoryRules.equip({ { Id = "r", Type = "Ring" } }, {}, "r", SMALL)
	equal(slot, "UnknownSlot", "slot not in Slots")
end)

test("unequip empties a slot", function()
	local newEquipped, problem = InventoryRules.unequip({ Weapon = "s", Armor = "v" }, "Weapon", SMALL)
	equal(problem, nil, "problem")
	assert(newEquipped)
	equal(newEquipped.Weapon, nil, "weapon")
	equal(newEquipped.Armor, "v", "armor kept")
	local _, empty = InventoryRules.unequip({}, "Armor", SMALL)
	equal(empty, "NothingEquipped", "empty slot")
	local _, unknown = InventoryRules.unequip({}, "Hat", SMALL)
	equal(unknown, "UnknownSlot", "unknown slot")
end)

test("repair drops equipped entries that no longer make sense", function()
	local items = bag()
	table.insert(items, { Id = "r", Type = "Removed" })
	local fixed, removed = InventoryRules.repair(items, { Weapon = "v", Armor = "v", Hat = "s" }, SMALL)
	equal(fixed.Armor, "v", "right slot kept")
	equal(fixed.Weapon, nil, "armor in weapon slot dropped")
	equal(fixed.Hat, nil, "unknown slot dropped")
	equal(removed, 2, "removed")
	local fixed2, removed2 = InventoryRules.repair(items, { Weapon = "r" }, SMALL)
	equal(fixed2.Weapon, nil, "removed type dropped")
	equal(removed2, 1, "removed2")
end)

test("totals add up the main stats of equipped items", function()
	local totals = InventoryRules.totals(bag(), { Weapon = "s", Armor = "v" }, SMALL)
	equal(totals.Attack, 2, "attack")
	equal(totals.Defense, 3, "defense")
	local none = InventoryRules.totals(bag(), {}, SMALL)
	equal(none.Attack, 0, "nothing equipped")
end)

test("P6-M9: totals add the Rare items' bonus stats too", function()
	local items = { { Id = "e", Type = "RiftEdge" }, { Id = "m", Type = "RiftMail" } }
	local totals = InventoryRules.totals(items, { Weapon = "e", Armor = "m" }, config)
	equal(totals.Attack, 9, "7 from the weapon, 2 from the armor")
	equal(totals.Defense, 9, "7 from the armor, 2 from the weapon")
end)

test("damageTaken takes off defense but a hit always does at least 1", function()
	equal(InventoryRules.damageTaken(15, 0), 15, "no armor")
	equal(InventoryRules.damageTaken(15, 4), 11, "armor")
	equal(InventoryRules.damageTaken(15, 40), 1, "minimum 1")
	equal(InventoryRules.damageTaken(0, 4), 0, "no damage stays 0")
	equal(InventoryRules.damageTaken(15, -3), 15, "negative defense ignored")
end)

test("sorted shows weapons first, best rarity first, unknown types last", function()
	local items = {
		{ Id = "1", Type = "Vest" },
		{ Id = "2", Type = "Removed" },
		{ Id = "3", Type = "Sword" },
		{ Id = "4", Type = "Blade" },
	}
	local list = InventoryRules.sorted(items, SMALL)
	equal(list[1].Type, "Blade", "rare weapon")
	equal(list[2].Type, "Sword", "common weapon")
	equal(list[3].Type, "Vest", "armor")
	equal(list[4].Type, "Removed", "unknown last")
	equal(items[1].Type, "Vest", "input unchanged")
end)

test("describe shows the main stat", function()
	equal(InventoryRules.describe(SMALL.Items.Blade), "Attack +5", "weapon")
	equal(InventoryRules.describe(SMALL.Items.Vest), "Defense +3", "armor")
end)

test("P6-M9: describe shows the main stat first, then the bonus stat", function()
	equal(InventoryRules.describe(config.Items.RiftEdge), "Attack +7 · Defense +2", "Rare weapon")
	equal(InventoryRules.describe(config.Items.RiftMail), "Defense +7 · Attack +2", "Rare armor")
	equal(InventoryRules.describe(SMALL.Items.Ring), "", "no stats")
end)

test("addMaterials adds counts without changing its input", function()
	local start = { MagicStone = 2 }
	local materials, added, lost = InventoryRules.addMaterials(start, { MagicStone = 3, MonsterRemains = 1 }, 99)
	equal(materials.MagicStone, 5, "added to existing")
	equal(materials.MonsterRemains, 1, "new type")
	equal(added.MagicStone, 3, "added stone")
	equal(added.MonsterRemains, 1, "added remains")
	equal(lost, 0, "nothing lost")
	equal(start.MagicStone, 2, "input unchanged")
	equal(start.MonsterRemains, nil, "input unchanged (new type)")
end)

test("addMaterials stops at the stack limit and counts what did not fit", function()
	local materials, added, lost = InventoryRules.addMaterials({ MagicStone = 98 }, { MagicStone = 5 }, 99)
	equal(materials.MagicStone, 99, "capped")
	equal(added.MagicStone, 1, "only 1 fit")
	equal(lost, 4, "lost")
	local full, addedFull, lostFull = InventoryRules.addMaterials({ MagicStone = 99 }, { MagicStone = 2 }, 99)
	equal(full.MagicStone, 99, "already full")
	equal(addedFull.MagicStone, nil, "nothing added")
	equal(lostFull, 2, "all lost")
end)

test("addMaterials ignores amounts that are not whole numbers above 0", function()
	local bad: { [string]: number } = { A = 0, B = -3, C = 1.5, D = 0 / 0 }
	local materials, added, lost = InventoryRules.addMaterials({}, bad, 99)
	equal(next(materials), nil, "nothing added")
	equal(next(added), nil, "nothing reported")
	equal(lost, 0, "nothing lost")
end)

test("the real ItemConfig lists every material in MaterialOrder once", function()
	local seen: { [string]: boolean } = {}
	for _, materialType in ItemConfig.MaterialOrder do
		equal(ItemConfig.Materials[materialType] ~= nil, true, materialType)
		equal(seen[materialType], nil, "listed once: " .. materialType)
		seen[materialType] = true
	end
	for materialType in ItemConfig.Materials do
		equal(seen[materialType], true, "in MaterialOrder: " .. materialType)
	end
	equal(ItemConfig.MaxMaterialStack > 0, true, "stack limit")
end)

Harness.finish("InventoryRules")
