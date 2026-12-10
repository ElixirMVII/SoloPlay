--!strict
--[[
	ItemConfig (shared)
	Roblox path: ReplicatedStorage.Shared.Config.ItemConfig (ModuleScript)
	File:        src/shared/Config/ItemConfig.luau

	Equipment definitions (GDD §10, P2-M4): what each item is and what it does. The client
	reads these to show items; the server decides who owns and equips what.
	P3a-M4: crafting materials (GDD §24) that dungeons drop, counted per type.
	No drop rates here: those are server-only (ServerScriptService.ServerConfig.LootConfig).

	Each item has one main stat, set by its slot:
	  Weapon  Attack   added to every sword (basic attack) hit, before the STR bonus
	  Armor   Defense  taken off every enemy hit on the player (a hit always does at least 1)
	P6-M9: a Rare (or better) item may have one bonus stat (GDD §10, §27): the other slot's
	stat, fixed for its type (a Rare weapon also has some Defense, a Rare armor some Attack).
	Equipped items add up both stats whatever their slot (InventoryRules.totals), so a bonus
	stat needs no other code. Common and Uncommon items have no bonus stat.
]]

local ItemConfig = {}

export type ItemDef = {
	DisplayName: string,
	Slot: string,
	Rarity: string,
	Attack: number?,
	Defense: number?,
}

-- Equipment slots, in the order the bag screen shows them. Accessory comes later (GDD §10).
ItemConfig.Slots = table.freeze({ "Weapon", "Armor" })

-- Rarity tiers from lowest to highest (GDD §10).
ItemConfig.Rarities = table.freeze({ "Common", "Uncommon", "Rare", "Epic", "Legendary" })

-- How many items a player can carry.
ItemConfig.MaxItems = 60

-- Item types. The key (for example "TrainingSword") is saved in the player's data, so do not
-- rename a key once players own the item; change DisplayName instead.
local items: { [string]: ItemDef } = {
	TrainingSword = { DisplayName = "Training Sword", Slot = "Weapon", Rarity = "Common", Attack = 2 },
	HunterBlade = { DisplayName = "Hunter Blade", Slot = "Weapon", Rarity = "Uncommon", Attack = 4 },
	ClothVest = { DisplayName = "Cloth Vest", Slot = "Armor", Rarity = "Common", Defense = 2 },
	LeatherCoat = { DisplayName = "Leather Coat", Slot = "Armor", Rarity = "Uncommon", Defense = 4 },
	-- P6-M9: Rare items from the C Rank Gate, each with one bonus stat.
	RiftEdge = { DisplayName = "Rift Edge", Slot = "Weapon", Rarity = "Rare", Attack = 7, Defense = 2 },
	RiftMail = { DisplayName = "Rift Mail", Slot = "Armor", Rarity = "Rare", Defense = 7, Attack = 2 },
}
for _, def in items do
	table.freeze(def)
end
ItemConfig.Items = table.freeze(items)

export type MaterialDef = {
	DisplayName: string,
}

-- Crafting materials (GDD §24, P3a-M4). Saved as a count per type; crafting and selling come
-- in Phase 5. Like item keys, a material key is saved, so never rename one.
local materials: { [string]: MaterialDef } = {
	MagicStone = { DisplayName = "Magic Stone" },
	MonsterRemains = { DisplayName = "Monster Remains" },
	-- P6-M9: only from the C Rank Gate; the Bastion Core's recipe needs it.
	RiftCrystal = { DisplayName = "Rift Crystal" },
}
for _, def in materials do
	table.freeze(def)
end
ItemConfig.Materials = table.freeze(materials)
-- The order the bag screen and reward messages list materials in.
ItemConfig.MaterialOrder = table.freeze({ "MagicStone", "MonsterRemains", "RiftCrystal" })
-- Most of one material a player can hold; more is not added.
ItemConfig.MaxMaterialStack = 9999

return table.freeze(ItemConfig)
