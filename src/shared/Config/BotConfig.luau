--!strict
--[[
	BotConfig (shared)
	Roblox path: ReplicatedStorage.Shared.Config.BotConfig (ModuleScript)
	File:        src/shared/Config/BotConfig.luau

	Bot companions (GDD §25, Phase 3c). A player with no party chooses 0-2 bots at the Gate
	(the "Bots" prompt); they come into a one-player run only. BotService (server) builds and
	moves them; ServerModules.BotBrain decides each step. The client reads MaxBots and the
	names only to show the choice; the server checks everything itself.
	Plain data only (no Roblox types), so the Lune tests can load it.
	All numbers are starting values for playtesting.
]]

local BotConfig = {}

-- Most bots in one run (GDD §25: up to 2).
BotConfig.MaxBots = 2

-- Names shown above the bots, in order (bot 1, bot 2). Needs at least MaxBots entries.
BotConfig.Names = table.freeze({ "Rook", "Wren" })

-- Body colours (red, green, blue 0-255), in the same order as Names.
BotConfig.Colors = table.freeze({
	table.freeze({ 70, 150, 230 }),
	table.freeze({ 90, 200, 140 }),
})

-- Times per second every bot is updated (one loop for all bots, like the enemies).
BotConfig.UpdateRate = 10

-- Following the player (P3c-M1). Distances are studs on the ground (height ignored),
-- except TeleportDistance.
BotConfig.Follow = table.freeze({
	-- Each bot keeps to its own spot behind the player: this far back, and this far to the
	-- side (bot 1 on the left, bot 2 on the right).
	SlotBack = 5,
	SlotSide = 4,
	-- A standing bot starts walking when its spot is further than this ...
	StartDistance = 4,
	-- ... and stops when it is this close.
	StopDistance = 1.5,
	-- Walking speed; further than CatchUpDistance from its spot it runs instead.
	-- Players walk at 16 by default.
	WalkSpeed = 16,
	RunSpeed = 24,
	CatchUpDistance = 12,
	-- Further than this from the player (in 3D, so a fall counts): the bot is moved next to
	-- them at once.
	TeleportDistance = 60,
	-- A walking bot that has moved less than StuckStuds in this time jumps once, and if it is
	-- still stuck after StuckSeconds it is moved next to the player.
	JumpAfterSeconds = 1,
	StuckSeconds = 2.5,
	StuckStuds = 1.5,
})

return table.freeze(BotConfig)
