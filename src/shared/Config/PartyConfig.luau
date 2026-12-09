--!strict
--[[
	PartyConfig (shared)
	Roblox path: ReplicatedStorage.Shared.Config.PartyConfig (ModuleScript)
	File:        src/shared/Config/PartyConfig.luau

	Parties in one server (GDD §12, P3b-M1). The client reads these only to draw the party
	screen; the server checks every rule itself (PartyRules, PartyService).
	Plain data only (no Roblox types), so the Lune tests can load it.
]]

local PartyConfig = {}

-- Most players in one party (GDD §12: 1-4). A party always has at least 2: it is made when
-- an invite is accepted and ends when only one member is left.
PartyConfig.MaxMembers = 4

-- How long an invite can be accepted.
PartyConfig.InviteSeconds = 60

-- Most invites one player can have waiting at a time.
PartyConfig.MaxSentInvites = 3

return table.freeze(PartyConfig)
