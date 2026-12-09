--!strict
--[[
	LootConfig (server only)
	Roblox path: ServerScriptService.ServerConfig.LootConfig (ModuleScript)
	File:        src/server/ServerConfig/LootConfig.luau

	Drop rates (GDD §10, §14.6; P3a-M4). ServerScriptService is never sent to clients, so
	players cannot read these numbers. Only RewardService uses them.

	Runs[dungeonId] is what one player gets for clearing that dungeon (a DungeonConfig key).
	Every player in the run rolls separately (no shared or stolen loot):
	  Materials   each entry gives a whole number from Min to Max (both included)
	  ItemChance  chance (0 to 1) of one piece of equipment, picked from Items by Weight
	              (a weight 2 entry is picked twice as often as a weight 1 entry)
	  BagFull     given instead of the item when the player's bag is full

	tests/RewardRules.spec.luau checks this file against ItemConfig (known item and material
	types, sensible ranges). All numbers are starting values for playtesting.
	Plain data only (no Roblox types), so the Lune tests can load it.
]]

export type MaterialRoll = {
	Type: string, -- an ItemConfig.Materials key
	Min: number,
	Max: number,
}

export type ItemDrop = {
	Type: string, -- an ItemConfig.Items key
	Weight: number,
}

export type MaterialAmount = {
	Type: string,
	Amount: number,
}

export type RunLoot = {
	Materials: { MaterialRoll },
	ItemChance: number,
	Items: { ItemDrop },
	BagFull: MaterialAmount,
}

local LootConfig = {}

local runs: { [string]: RunLoot } = {
	-- D Rank (GDD §29): mostly materials, sometimes a piece of starter equipment.
	GrayboxD = {
		Materials = {
			{ Type = "MagicStone", Min = 2, Max = 4 },
			{ Type = "MonsterRemains", Min = 1, Max = 3 },
		},
		ItemChance = 0.4,
		Items = {
			{ Type = "TrainingSword", Weight = 3 },
			{ Type = "ClothVest", Weight = 3 },
			{ Type = "HunterBlade", Weight = 2 },
			{ Type = "LeatherCoat", Weight = 2 },
		},
		BagFull = { Type = "MagicStone", Amount = 2 },
	},
}

for _, loot in runs do
	for _, entry in loot.Materials do
		table.freeze(entry)
	end
	for _, entry in loot.Items do
		table.freeze(entry)
	end
	table.freeze(loot.Materials)
	table.freeze(loot.Items)
	table.freeze(loot.BagFull)
	table.freeze(loot)
end
LootConfig.Runs = table.freeze(runs)

return table.freeze(LootConfig)
