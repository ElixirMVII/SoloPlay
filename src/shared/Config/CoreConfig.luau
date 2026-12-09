--!strict
--[[
	CoreConfig
	Roblox path: ReplicatedStorage.Shared.Config.CoreConfig (ModuleScript)
	File:        src/shared/Config/CoreConfig.luau

	Monster Cores (GDD §24, §29). A Core is socketed into the weapon and changes how it plays,
	not only its numbers. P4-M3 gives the first one (EchoCore) for clearing the Tutorial Gate,
	exactly once. Socketing and the Core effects arrive in P4-M4; crafting in Phase 5.

	Cores are owned like items: the profile keeps { Id, Type } (ProfileSchema version 3) and
	Type is a key here. Only the server grants Cores (InventoryService:GrantCore). Names are
	placeholders until the story is written. Plain data only (no Roblox types), so the Lune
	tests can load it.
]]

export type Core = {
	DisplayName: string,
	Description: string, -- what it does, shown to players
}

local CoreConfig = {}

-- Most Cores one player can own (gameplay limit; ProfileSchema.MAX_CORES is the safety limit).
CoreConfig.MaxCores = 50

local cores: { [string]: Core } = {
	-- The first Monster Core (P4-M3), from the Tutorial Gate. Its effect works from P4-M4.
	EchoCore = table.freeze({
		DisplayName = "Echo Core",
		Description = "A well-timed dodge restores mana.",
	}),
}
CoreConfig.Cores = table.freeze(cores)

-- Display order in lists.
CoreConfig.Order = table.freeze({ "EchoCore" })

return table.freeze(CoreConfig)
