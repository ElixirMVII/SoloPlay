--!strict
-- Unit tests for src/server/ServerModules/BotBrain.luau. Run: lune run tests/BotBrain.spec.luau

local Harness = require("./Harness")
local BotBrain = require("../src/server/ServerModules/BotBrain")

local test, equal = Harness.test, Harness.equal

local CONFIG: BotBrain.Config = {
	StartDistance = 4,
	StopDistance = 1.5,
	CatchUpDistance = 12,
	TeleportDistance = 60,
	JumpAfterSeconds = 1,
	StuckSeconds = 2.5,
	StuckStuds = 1.5,
}

-- Facts with sensible defaults; override only what a test needs.
local function facts(overrides: { [string]: any }?): BotBrain.Facts
	local f: { [string]: any } = {
		OwnerAvailable = true,
		DistanceToOwner = 6,
		DistanceToSlot = 0,
		Moved = 0,
	}
	if overrides then
		for key, value in overrides do
			f[key] = value
		end
	end
	return f :: any
end

test("stands still near its spot", function()
	local state = BotBrain.newState(0)
	local nextState, action = BotBrain.step(state, facts({ DistanceToSlot = 3 }), 1, CONFIG)
	equal(action, "Stand", "action")
	equal(nextState.Moving, false, "not moving")
end)

test("walks when its spot is further than StartDistance, runs when far", function()
	local walking, walk = BotBrain.step(BotBrain.newState(0), facts({ DistanceToSlot = 6 }), 1, CONFIG)
	equal(walk, "Walk", "walks")
	equal(walking.Moving, true, "moving")
	local _, run = BotBrain.step(BotBrain.newState(0), facts({ DistanceToSlot = 20 }), 1, CONFIG)
	equal(run, "Run", "runs")
end)

test("keeps walking until StopDistance (no start-stop flicker)", function()
	local state = BotBrain.step(BotBrain.newState(0), facts({ DistanceToSlot = 6 }), 0, CONFIG)
	local still, action = BotBrain.step(state, facts({ DistanceToSlot = 3, Moved = 2 }), 0.1, CONFIG)
	equal(action, "Walk", "3 studs: still walking although below StartDistance")
	local stopped, stop = BotBrain.step(still, facts({ DistanceToSlot = 1, Moved = 2 }), 0.2, CONFIG)
	equal(stop, "Stand", "arrived")
	equal(stopped.Moving, false, "standing")
end)

test("is moved next to the player when too far away", function()
	local state = BotBrain.step(BotBrain.newState(0), facts({ DistanceToSlot = 6 }), 0, CONFIG)
	local nextState, action = BotBrain.step(state, facts({ DistanceToOwner = 61, DistanceToSlot = 60 }), 0.1, CONFIG)
	equal(action, "Teleport", "teleports")
	equal(nextState.Moving, false, "stands after")
	local _, standing = BotBrain.step(BotBrain.newState(0), facts({ DistanceToOwner = 200 }), 0, CONFIG)
	equal(standing, "Teleport", "also from standing")
end)

test("a stuck bot jumps once, then is moved next to the player", function()
	local state = BotBrain.step(BotBrain.newState(0), facts({ DistanceToSlot = 8 }), 0, CONFIG)
	local stuck = facts({ DistanceToSlot = 8, Moved = 0.1 })
	local s1, a1 = BotBrain.step(state, stuck, 0.5, CONFIG)
	equal(a1, "Walk", "still trying")
	local s2, a2 = BotBrain.step(s1, stuck, 1.1, CONFIG)
	equal(a2, "Jump", "jumps after JumpAfterSeconds")
	local s3, a3 = BotBrain.step(s2, stuck, 1.5, CONFIG)
	equal(a3, "Walk", "jumps only once")
	local _, a4 = BotBrain.step(s3, stuck, 2.6, CONFIG)
	equal(a4, "Teleport", "moved after StuckSeconds")
end)

test("a bot that keeps moving is never stuck, even if its spot stays far (player walking)", function()
	local state = BotBrain.step(BotBrain.newState(0), facts({ DistanceToSlot = 6 }), 0, CONFIG)
	local now = 0
	for _ = 1, 50 do
		now += 0.1
		local action
		state, action = BotBrain.step(state, facts({ DistanceToSlot = 6, Moved = 1.6 }), now, CONFIG)
		equal(action, "Walk", `walking at {now}`)
	end
end)

test("progress resets the stuck timer and allows a new jump", function()
	local state = BotBrain.step(BotBrain.newState(0), facts({ DistanceToSlot = 8 }), 0, CONFIG)
	state = BotBrain.step(state, facts({ DistanceToSlot = 8 }), 1.1, CONFIG) -- jumps
	equal(state.Jumped, true, "jumped")
	state = BotBrain.step(state, facts({ DistanceToSlot = 8, Moved = 2 }), 1.2, CONFIG) -- got free
	equal(state.Jumped, false, "may jump again")
	equal(state.ProgressAt, 1.2, "progress time")
	local _, action = BotBrain.step(state, facts({ DistanceToSlot = 8 }), 3.0, CONFIG)
	equal(action, "Jump", "stuck again later: jumps first")
end)

test("stands still while the player cannot be followed", function()
	local state = BotBrain.step(BotBrain.newState(0), facts({ DistanceToSlot = 20 }), 0, CONFIG)
	local nextState, action =
		BotBrain.step(state, facts({ OwnerAvailable = false, DistanceToOwner = 500 }), 0.1, CONFIG)
	equal(action, "Stand", "no teleport to a player who is gone")
	equal(nextState.Moving, false, "standing")
end)

test("strange numbers never move the bot by mistake", function()
	local _, action = BotBrain.step(BotBrain.newState(0), facts({ DistanceToOwner = 0 / 0 }), 0, CONFIG)
	equal(action, "Teleport", "unknown distance to the player: back next to them")
	local state = BotBrain.step(BotBrain.newState(0), facts({ DistanceToSlot = 6 }), 0, CONFIG)
	local after = BotBrain.step(state, facts({ DistanceToSlot = 6, Moved = 0 / 0 }), 0.1, CONFIG)
	equal(after.Travelled, 0, "NaN movement counts as none")
	local back = BotBrain.step(state, facts({ DistanceToSlot = 6, Moved = -5 }), 0.1, CONFIG)
	equal(back.Travelled, 0, "negative movement counts as none")
end)

Harness.finish("BotBrain")
