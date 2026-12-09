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

-- Fighting (P3c-M2).
BotConfig.Combat = table.freeze({
	-- Health of each bot. Players have 100 at 0 VIT.
	MaxHealth = 100,
	-- A bot deals this share of its player's sword damage per second (GDD §25: about 50%).
	DamageShare = 0.5,
	-- Time between two hits of one bot (seconds).
	AttackInterval = 1.0,
	-- A bot hits an enemy whose edge is this close (studs).
	AttackRange = 4,
	-- Bots only fight enemies this close to their player that the player can see, so they
	-- never clear rooms ahead of the player.
	EngageRange = 30,
	-- A bot notices a telegraph once it has shown this long (seconds), then steps out of it
	-- with this chance, so bots are good but not perfect.
	ReactSeconds = 0.25,
	DodgeChance = 0.75,
	-- A bot steps this far outside the red area (studs).
	DodgeMargin = 2,
})

-- Reviving (P3c-M3). Bots use the players' revive rules (DungeonConfig.Revive): the same
-- hold, distance, bleed-out, mana share and HP back.
BotConfig.Revive = table.freeze({
	-- A bot has mana only for reviving, as much as a player at the start (CombatConfig.Mana).
	MaxMana = 100,
	ManaRegenPerSecond = 5,
	-- A bot starts holding a revive this close to the downed one (players may be 6 away).
	ReachDistance = 4,
	-- Bots revive a downed bot only this close to their player, so they never run off.
	MaxDistanceFromOwner = 30,
})

return table.freeze(BotConfig)
