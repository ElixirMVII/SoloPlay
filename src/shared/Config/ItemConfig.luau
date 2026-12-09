--!strict
--[[
	ItemConfig (shared)
	Roblox path: ReplicatedStorage.Shared.Config.ItemConfig (ModuleScript)
	File:        src/shared/Config/ItemConfig.luau

	Equipment definitions (GDD §10, P2-M4): what each item is and what it does. The client
	reads these to show items; the server decides who owns and equips what.
	No drop rates here: those are server-only (LootConfig, Phase 3a).

	Each item has one main stat, set by its slot:
	  Weapon  Attack   added to every sword (basic attack) hit, before the STR bonus
	  Armor   Defense  taken off every enemy hit on the player (a hit always does at least 1)
	Rare and better items may get one bonus stat later (GDD §27), together with loot.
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
}
for _, def in items do
	table.freeze(def)
end
ItemConfig.Items = table.freeze(items)

return table.freeze(ItemConfig)
