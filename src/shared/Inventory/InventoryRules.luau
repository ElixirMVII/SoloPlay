--!strict
--[[
	InventoryRules (shared)
	Roblox path: ReplicatedStorage.Shared.Inventory.InventoryRules (ModuleScript)
	File:        src/shared/Inventory/InventoryRules.luau

	The rules of items and equipment (GDD §10, P2-M4). Pure functions, unit-tested with Lune.
	The server uses them to change a profile; the client only to show items.
	Functions never change the tables they are given: they return new ones.

	  items     list of owned items: { { Id = "<GUID>", Type = "HunterBlade" }, ... }
	  equipped  slot → item Id: { Weapon = "<GUID>" }
	  materials material type → count: { MagicStone = 3 } (P3a-M4)
]]

local InventoryRules = {}

export type Item = { Id: string, Type: string }
export type ItemDef = {
	DisplayName: string,
	Slot: string,
	Rarity: string,
	Attack: number?,
	Defense: number?,
}
export type Config = {
	Slots: { string },
	Rarities: { string },
	MaxItems: number,
	Items: { [string]: ItemDef },
}
export type Totals = { Attack: number, Defense: number }

-- Why a change was refused.
export type Problem =
	"NotOwned"
	| "UnknownType"
	| "UnknownSlot"
	| "NothingEquipped"
	| "InventoryFull"
	| "DuplicateId"
	| "BadItem"

local function copyEquipped(equipped: { [string]: string }): { [string]: string }
	return table.clone(equipped)
end

-- The owned item with this Id, or nil.
function InventoryRules.find(items: { Item }, id: unknown): Item?
	if type(id) ~= "string" then
		return nil
	end
	for _, item in items do
		if item.Id == id then
			return item
		end
	end
	return nil
end

function InventoryRules.isSlot(slot: unknown, config: Config): boolean
	return type(slot) == "string" and table.find(config.Slots, slot) ~= nil
end

-- The definition of an item, or nil for an item type that no longer exists in the config.
function InventoryRules.definition(item: Item, config: Config): ItemDef?
	return config.Items[item.Type]
end

-- Adds a new item. Returns (newItems, nil) or (nil, problem).
function InventoryRules.add(items: { Item }, item: Item, config: Config): ({ Item }?, Problem?)
	if type(item.Id) ~= "string" or item.Id == "" or type(item.Type) ~= "string" then
		return nil, "BadItem"
	end
	if config.Items[item.Type] == nil then
		return nil, "UnknownType"
	end
	if #items >= config.MaxItems then
		return nil, "InventoryFull"
	end
	if InventoryRules.find(items, item.Id) then
		return nil, "DuplicateId"
	end
	local newItems = table.clone(items)
	table.insert(newItems, { Id = item.Id, Type = item.Type })
	return newItems, nil
end

-- Equips an owned item in its slot (replacing what was there). Returns (newEquipped, nil) or
-- (nil, problem).
function InventoryRules.equip(
	items: { Item },
	equipped: { [string]: string },
	id: unknown,
	config: Config
): ({ [string]: string }?, Problem?)
	local item = InventoryRules.find(items, id)
	if not item then
		return nil, "NotOwned"
	end
	local def = InventoryRules.definition(item, config)
	if not def then
		return nil, "UnknownType"
	end
	if not InventoryRules.isSlot(def.Slot, config) then
		return nil, "UnknownSlot"
	end
	local newEquipped = copyEquipped(equipped)
	newEquipped[def.Slot] = item.Id
	return newEquipped, nil
end

-- Empties a slot. Returns (newEquipped, nil) or (nil, problem).
function InventoryRules.unequip(
	equipped: { [string]: string },
	slot: unknown,
	config: Config
): ({ [string]: string }?, Problem?)
	if not InventoryRules.isSlot(slot, config) then
		return nil, "UnknownSlot"
	end
	if equipped[slot :: string] == nil then
		return nil, "NothingEquipped"
	end
	local newEquipped = copyEquipped(equipped)
	newEquipped[slot :: string] = nil
	return newEquipped, nil
end

-- Keeps only equipped entries that still make sense: a known slot, an owned item of a known
-- type, and the item's own slot. Returns (equipped, number of entries removed).
function InventoryRules.repair(
	items: { Item },
	equipped: { [string]: string },
	config: Config
): ({ [string]: string }, number)
	local fixed: { [string]: string } = {}
	local removed = 0
	for slot, id in equipped do
		local item = InventoryRules.find(items, id)
		local def = item and InventoryRules.definition(item, config)
		if InventoryRules.isSlot(slot, config) and def and def.Slot == slot then
			fixed[slot] = id
		else
			removed += 1
		end
	end
	return fixed, removed
end

-- Sum of the main stats of everything equipped.
function InventoryRules.totals(items: { Item }, equipped: { [string]: string }, config: Config): Totals
	local totals: Totals = { Attack = 0, Defense = 0 }
	for slot, id in equipped do
		local item = InventoryRules.find(items, id)
		local def = item and InventoryRules.definition(item, config)
		if def and def.Slot == slot then
			totals.Attack += def.Attack or 0
			totals.Defense += def.Defense or 0
		end
	end
	return totals
end

-- Damage an enemy hit does to a player with `defense`: at least 1 while the hit does any.
function InventoryRules.damageTaken(damage: number, defense: number): number
	if damage <= 0 then
		return 0
	end
	return math.max(1, damage - math.max(defense, 0))
end

-- One line with an item's main stat, for the bag screen. P6-M9: then its bonus stat (the other
-- slot's stat) on a Rare item, for example "Attack +7 · Defense +2".
function InventoryRules.describe(def: ItemDef): string
	local attack = if def.Attack then string.format("Attack +%d", def.Attack) else nil
	local defense = if def.Defense then string.format("Defense +%d", def.Defense) else nil
	-- The main stat first: Defense for armor, Attack for everything else.
	local main, bonus = attack, defense
	if def.Slot == "Armor" then
		main, bonus = defense, attack
	end
	if main and bonus then
		return `{main} · {bonus}`
	end
	return main or bonus or ""
end

-- Items sorted for showing: by slot order, then best rarity first, then name. Unknown item
-- types go last.
function InventoryRules.sorted(items: { Item }, config: Config): { Item }
	-- Position in `list`; `missing` for an unknown value (a removed item type).
	local function rank(list: { string }, value: string?, missing: number): number
		return (value and table.find(list, value)) or missing
	end
	local list = table.clone(items)
	table.sort(list, function(a: Item, b: Item): boolean
		local defA, defB = config.Items[a.Type], config.Items[b.Type]
		local slotA = rank(config.Slots, defA and defA.Slot, #config.Slots + 1)
		local slotB = rank(config.Slots, defB and defB.Slot, #config.Slots + 1)
		if slotA ~= slotB then
			return slotA < slotB
		end
		local rarityA = rank(config.Rarities, defA and defA.Rarity, 0)
		local rarityB = rank(config.Rarities, defB and defB.Rarity, 0)
		if rarityA ~= rarityB then
			return rarityA > rarityB
		end
		local nameA = if defA then defA.DisplayName else a.Type
		local nameB = if defB then defB.DisplayName else b.Type
		if nameA ~= nameB then
			return nameA < nameB
		end
		return a.Id < b.Id
	end)
	return list
end

-- Adds material counts (P3a-M4). Returns (materials, added, lost): a new table, what was
-- really added per type, and how much did not fit because a type reached maxStack.
-- Amounts that are not whole numbers above 0 are ignored.
function InventoryRules.addMaterials(
	materials: { [string]: number },
	add: { [string]: number },
	maxStack: number
): ({ [string]: number }, { [string]: number }, number)
	local result = table.clone(materials)
	local added: { [string]: number } = {}
	local lost = 0
	for materialType, amount in add do
		if type(amount) == "number" and amount > 0 and amount % 1 == 0 then
			local current = result[materialType] or 0
			local given = math.clamp(maxStack - current, 0, amount)
			if given > 0 then
				result[materialType] = current + given
				added[materialType] = given
			end
			lost += amount - given
		end
	end
	return result, added, lost
end

return table.freeze(InventoryRules)
