--!strict
--[[
	RankConfig
	Roblox path: ReplicatedStorage.Shared.Config.RankConfig (ModuleScript)
	File:        src/shared/Config/RankConfig.luau

	Gate ranks (GDD §29). Each Gate rank has a minimum Power. The server checks it when a
	player uses a Gate (DungeonService, P3a-M1); the Gate card on the client only shows it.
	Hunter rank does not block entry.

	Hunter ranks (P4-M2, GDD §6.4, §29): the player's own rank, separate from Level. Everyone
	starts at Zero; a trial boss promotes to the next rank (F Rank trial in P4-M5). RankService
	keeps it on the server; the HUD only shows it.

	Only D has content in Phase 3a. C is listed so its number lives in one place; its
	dungeon is built in Phase 6. P6-M7: the C Rank dungeon (GrayboxC) is built, and C needs 350
	Power (GDD §17.9): about level 8 with a Monster Core, after the Class Trial. "Unranked" (P4-M3) is for the Tutorial Gate: anyone may enter.
	"F" (P4-M5) is for the F Rank trial: a little more than a new character's 100 Power, so the
	tutorial's Core (+20) or one level (+20) is enough.
	Starting values, tuned after balancing.
	Plain data (no Roblox types), so Lune tests can read it.
]]

export type GateRank = {
	DisplayName: string,
	MinPower: number,
}

export type HunterRank = {
	Id: string, -- saved in the profile: never rename one without a profile migration
	DisplayName: string,
	Hidden: boolean?, -- not shown in rank lists until the rank before it (GDD §29)
}

local RankConfig = {}

local gates: { [string]: GateRank } = {
	D = table.freeze({ DisplayName = "D Rank", MinPower = 100 }),
	C = table.freeze({ DisplayName = "C Rank", MinPower = 350 }),
	Unranked = table.freeze({ DisplayName = "Unranked", MinPower = 0 }),
	F = table.freeze({ DisplayName = "F Rank", MinPower = 110 }),
}
RankConfig.Gates = table.freeze(gates)

-- Lowest first. The first one is every new player's rank (tests/RankRules.spec.luau checks it).
local hunter: { HunterRank } = {
	table.freeze({ Id = "Zero", DisplayName = "Rank Zero" }),
	table.freeze({ Id = "F", DisplayName = "F Rank" }),
	table.freeze({ Id = "E", DisplayName = "E Rank" }),
	table.freeze({ Id = "D", DisplayName = "D Rank" }),
	table.freeze({ Id = "C", DisplayName = "C Rank" }),
	table.freeze({ Id = "B", DisplayName = "B Rank" }),
	table.freeze({ Id = "A", DisplayName = "A Rank" }),
	table.freeze({ Id = "S", DisplayName = "S Rank" }),
	table.freeze({ Id = "SS", DisplayName = "SS Rank" }),
	table.freeze({ Id = "SSS", DisplayName = "SSS Rank" }),
	table.freeze({ Id = "AbsoluteZero", DisplayName = "Absolute Zero", Hidden = true }),
}
RankConfig.Hunter = table.freeze(hunter)

return table.freeze(RankConfig)
