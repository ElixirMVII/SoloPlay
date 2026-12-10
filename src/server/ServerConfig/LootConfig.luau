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
	  FirstClear  P4-M3, optional: a Monster Core (a CoreConfig key) given on the player's
	              first clear only. Flag is the profile flag that marks it as given; flags are
	              never removed, so it is given at most once per player, ever.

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

export type FirstClearReward = {
	Core: string, -- a CoreConfig.Cores key
	Flag: string, -- the profile flag set when it is given
}

export type RunLoot = {
	Materials: { MaterialRoll },
	ItemChance: number,
	Items: { ItemDrop },
	BagFull: MaterialAmount,
	FirstClear: FirstClearReward?,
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
	-- P6-M7: the C Rank dungeon. More materials and better odds than D, and only the better
	-- (Uncommon) starter items. P6-M9: Rift Crystal (only here) and the Rare items with a bonus
	-- stat; an item drop is Rare one time in four.
	GrayboxC = {
		Materials = {
			{ Type = "MagicStone", Min = 4, Max = 7 },
			{ Type = "MonsterRemains", Min = 3, Max = 5 },
			{ Type = "RiftCrystal", Min = 1, Max = 2 },
		},
		ItemChance = 0.5,
		Items = {
			{ Type = "HunterBlade", Weight = 3 },
			{ Type = "LeatherCoat", Weight = 3 },
			{ Type = "RiftEdge", Weight = 1 },
			{ Type = "RiftMail", Weight = 1 },
		},
		BagFull = { Type = "MagicStone", Amount = 4 },
	},
	-- P4-M3: the Tutorial Gate can be replayed, so it gives nothing per run (no farming); the
	-- first clear gives the first Monster Core.
	Tutorial = {
		Materials = {},
		ItemChance = 0,
		Items = {},
		BagFull = { Type = "MagicStone", Amount = 0 },
		FirstClear = { Core = "EchoCore", Flag = "TutorialDone" },
	},
	-- P4-M5: the F Rank trial. The promotion is the real reward (DungeonConfig PromotesTo);
	-- replays give a little, less than a D Rank Gate.
	TrialF = {
		Materials = {
			{ Type = "MagicStone", Min = 1, Max = 2 },
			{ Type = "MonsterRemains", Min = 0, Max = 2 },
		},
		ItemChance = 0.2,
		Items = {
			{ Type = "TrainingSword", Weight = 1 },
			{ Type = "ClothVest", Weight = 1 },
		},
		BagFull = { Type = "MagicStone", Amount = 1 },
	},
	-- P6-M5: the Class Trial. Its first clear unlocks the Duelist (DungeonConfig UnlocksClass);
	-- it is in the Hub and can be replayed, so it gives nothing per run (no farming).
	TrialClass = {
		Materials = {},
		ItemChance = 0,
		Items = {},
		BagFull = { Type = "MagicStone", Amount = 0 },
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
	if loot.FirstClear then
		table.freeze(loot.FirstClear)
	end
	table.freeze(loot)
end
LootConfig.Runs = table.freeze(runs)

return table.freeze(LootConfig)
