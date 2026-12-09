--!strict
--[[
	WorldConfig (shared)
	Roblox path: ReplicatedStorage.Shared.Config.WorldConfig (ModuleScript)
	File:        src/shared/Config/WorldConfig.luau

	The overworld (GDD §5.1, P4-M1). The places themselves are in Workspace.Overworld
	(src/world/Overworld.model.json, made by tools/gen_overworld.py); WorldService reads their
	areas and WorldController shows where the player is.
	Plain data only (no Roblox types), so the Lune tests can load it.
]]

local WorldConfig = {}

-- How many times a second the server works out which area each player is in. The HUD label
-- and the client's "no attacking here" check use the result; the server's own combat checks
-- always use the position at that moment.
WorldConfig.AreaUpdateRate = 5

-- How long the server waits for Workspace.Overworld at startup before giving up.
WorldConfig.WaitSeconds = 10

-- How long the "Entering ..." message stays on screen.
WorldConfig.EnterMessageSeconds = 3

return table.freeze(WorldConfig)
