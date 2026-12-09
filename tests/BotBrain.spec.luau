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

-- ===== Fighting (P3c-M2) =====

local COMBAT: BotBrain.CombatConfig = { EngageRange = 30, AttackRange = 4 }

local function enemy(id: string, toBot: number, toOwner: number, attackingOwner: boolean?): BotBrain.Candidate
	return { Id = id, DistanceToBot = toBot, DistanceToOwner = toOwner, AttackingOwner = attackingOwner == true }
end

test("a bot fights only enemies near its player", function()
	local far = { enemy("A", 5, 31) }
	equal(BotBrain.chooseTarget(far, nil, true, COMBAT), nil, "31 studs from the player")
	equal(BotBrain.chooseTarget({ enemy("A", 5, 30) }, nil, true, COMBAT), "A", "30 studs")
end)

test("no fighting while the player cannot be followed (no boss damage alone)", function()
	equal(BotBrain.chooseTarget({ enemy("Boss", 2, 5, true) }, "Boss", false, COMBAT), nil, "player out")
end)

test("an enemy attacking the player comes first, then the closest", function()
	local list = { enemy("Near", 3, 10), enemy("Hunter", 12, 4, true), enemy("Far", 20, 20) }
	equal(BotBrain.chooseTarget(list, nil, true, COMBAT), "Hunter", "protects the player")
	local calm = { enemy("Near", 3, 10), enemy("Far", 20, 20) }
	equal(BotBrain.chooseTarget(calm, nil, true, COMBAT), "Near", "closest to the bot")
end)

test("a bot keeps its target unless another enemy attacks the player", function()
	local list = { enemy("Near", 3, 10), enemy("Mine", 9, 12) }
	equal(BotBrain.chooseTarget(list, "Mine", true, COMBAT), "Mine", "no switching back and forth")
	local danger = { enemy("Mine", 9, 12), enemy("Hunter", 15, 3, true) }
	equal(BotBrain.chooseTarget(danger, "Mine", true, COMBAT), "Hunter", "switches to protect the player")
	local gone = { enemy("Near", 3, 10) }
	equal(BotBrain.chooseTarget(gone, "Mine", true, COMBAT), "Near", "target gone: next one")
	local strange = { enemy("Bad", 0 / 0, 5), enemy("Good", 8, 5) }
	equal(BotBrain.chooseTarget(strange, nil, true, COMBAT), "Good", "NaN distance is skipped")
end)

test("combat actions: dodge first, then attack, hold or approach", function()
	local function facts2(overrides: { [string]: any }): BotBrain.CombatFacts
		local f: { [string]: any } = { Dodge = false, HasTarget = true, TargetDistance = 3, ReadyToAttack = true }
		for key, value in overrides do
			f[key] = value
		end
		return f :: any
	end
	equal(BotBrain.combatAction(facts2({ Dodge = true }), COMBAT), "Dodge", "dodge beats attack")
	equal(BotBrain.combatAction(facts2({}), COMBAT), "Attack", "in range and ready")
	equal(BotBrain.combatAction(facts2({ ReadyToAttack = false }), COMBAT), "Hold", "waits for its next hit")
	equal(BotBrain.combatAction(facts2({ TargetDistance = 9 }), COMBAT), "Approach", "goes closer")
	equal(BotBrain.combatAction(facts2({ HasTarget = false }), COMBAT), nil, "no target: follow")
	equal(BotBrain.combatAction(facts2({ HasTarget = false, Dodge = true }), COMBAT), "Dodge", "dodges even then")
end)

test("a bot deals about half of its player's sword damage per second", function()
	-- The basic combo: 10, 10, 20 damage over 0.35 + 0.35 + 0.7 s = 28.6 per second.
	equal(BotBrain.hitDamage({ 10, 10, 20 }, { 0.35, 0.35, 0.7 }, 0.5, 1), 14, "half, one hit per second")
	equal(BotBrain.hitDamage({ 20, 20, 40 }, { 0.35, 0.35, 0.7 }, 0.5, 1), 29, "grows with the player")
	equal(BotBrain.hitDamage({ 10 }, { 0 }, 0.5, 1), 1, "no time: at least 1")
	equal(BotBrain.hitDamage({ 0 / 0 }, { 1 }, 0.5, 1), 1, "NaN: at least 1")
	equal(BotBrain.hitDamage({ 1 }, { 1 }, 0.1, 1), 1, "never 0")
end)

-- ===== Reviving (P3c-M3) =====

local REVIVE: BotBrain.ReviveConfig = { ReachDistance = 4, HoldSeconds = 3 }

local function downed(id: string, isOwner: boolean, distance: number, taken: boolean?): BotBrain.ReviveCandidate
	return { Id = id, IsOwner = isOwner, Distance = distance, Taken = taken == true }
end

test("a bot revives its player first, then the closest downed bot", function()
	local list = { downed("Wren", false, 3), downed("Player", true, 20) }
	equal(BotBrain.chooseRevive(list, nil, true), "Player", "the player first, even further away")
	local bots = { downed("Far", false, 15), downed("Near", false, 5) }
	equal(BotBrain.chooseRevive(bots, nil, true), "Near", "the closest bot")
	equal(BotBrain.chooseRevive(bots, "Far", true), "Far", "keeps the one it is reviving")
	equal(BotBrain.chooseRevive({}, nil, true), nil, "nobody is down")
end)

test("a bot needs mana to revive a bot, but goes to its player anyway", function()
	equal(BotBrain.chooseRevive({ downed("Wren", false, 3) }, nil, false), nil, "no mana: no bot revive")
	equal(BotBrain.chooseRevive({ downed("Player", true, 9) }, nil, false), "Player", "waits by the player")
end)

test("two bots never revive the same one", function()
	equal(BotBrain.chooseRevive({ downed("Player", true, 4, true) }, nil, true), nil, "the other bot has it")
	local list = { downed("Player", true, 4, true), downed("Rook", false, 6) }
	equal(BotBrain.chooseRevive(list, nil, true), "Rook", "takes the next one")
	equal(BotBrain.chooseRevive({ downed("Bad", false, 0 / 0) }, nil, true), nil, "NaN distance is skipped")
end)

test("revive actions: approach, wait for mana, start, hold, finish", function()
	local function act(distance: number, mana: boolean, held: number?): BotBrain.ReviveAction
		return BotBrain.reviveAction({ Distance = distance, EnoughMana = mana, HeldSeconds = held }, REVIVE)
	end
	equal(act(10, true, nil), "Approach", "too far")
	equal(act(10, true, 2), "Approach", "moved away while holding")
	equal(act(0 / 0, true, nil), "Approach", "NaN distance never starts")
	equal(act(3, false, nil), "Wait", "close but no mana")
	equal(act(3, true, nil), "Start", "close with mana")
	equal(act(3, true, 1.5), "Hold", "holding")
	equal(act(3, true, 3), "Finish", "held long enough")
end)

Harness.finish("BotBrain")
