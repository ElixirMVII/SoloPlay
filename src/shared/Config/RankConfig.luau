--!strict
--[[
	RankConfig
	Roblox path: ReplicatedStorage.Shared.Config.RankConfig (ModuleScript)
	File:        src/shared/Config/RankConfig.luau

	Gate ranks (GDD §29). Each Gate rank has a minimum Power. The server checks it when a
	player uses a Gate (DungeonService, P3a-M1); the Gate card on the client only shows it.
	Hunter rank does not block entry.

	Only D has content in Phase 3a. C is listed so its number lives in one place; its
	dungeon is built in Phase 6. Starting values, tuned after balancing.
	Plain data (no Roblox types), so Lune tests can read it.
]]

export type GateRank = {
	DisplayName: string,
	MinPower: number,
}

local RankConfig = {}

local gates: { [string]: GateRank } = {
	D = table.freeze({ DisplayName = "D Rank", MinPower = 100 }),
	C = table.freeze({ DisplayName = "C Rank", MinPower = 250 }),
}
RankConfig.Gates = table.freeze(gates)

return table.freeze(RankConfig)
