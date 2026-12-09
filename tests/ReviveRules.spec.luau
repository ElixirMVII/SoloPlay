--!strict
-- Unit tests for src/shared/Dungeon/ReviveRules.luau and DungeonConfig.Revive.
-- Run: lune run tests/ReviveRules.spec.luau

local Harness = require("./Harness")
local ReviveRules = require("../src/shared/Dungeon/ReviveRules")
local DungeonConfig = require("../src/shared/Config/DungeonConfig")

local test, equal = Harness.test, Harness.equal

local LIMITS: ReviveRules.Limits = { MaxDistance = 9, HoldSeconds = 3, HoldSlackSeconds = 0.3 }

local function goodFacts(): ReviveRules.ReviveFacts
	return {
		Self = false,
		TargetDowned = true,
		SameRun = true,
		ReviverAlive = true,
		ReviverDowned = false,
		Distance = 4,
		Mana = 50,
		Cost = 30,
		OtherReviver = false,
		HeldSeconds = 3,
	}
end

print("ReviveRules")

test("only an active run with two or more players downs instead of failing", function()
	equal(ReviveRules.canBeDowned({ InRun = true, RunActive = true, PlayersInRun = 2 }), true, "party")
	equal(ReviveRules.canBeDowned({ InRun = true, RunActive = true, PlayersInRun = 1 }), false, "solo")
	equal(ReviveRules.canBeDowned({ InRun = true, RunActive = false, PlayersInRun = 3 }), false, "not active")
	equal(ReviveRules.canBeDowned({ InRun = false, RunActive = false, PlayersInRun = 0 }), false, "arena")
end)

test("a solo player with a bot still standing is downed instead of failing (P3c-M3)", function()
	local function facts(bots: number?): ReviveRules.DownFacts
		return { InRun = true, RunActive = true, PlayersInRun = 1, BotsStanding = bots }
	end
	equal(ReviveRules.canBeDowned(facts(1)), true, "one bot standing")
	equal(ReviveRules.canBeDowned(facts(2)), true, "two bots standing")
	equal(ReviveRules.canBeDowned(facts(0)), false, "every bot down: the run fails")
	equal(ReviveRules.canBeDowned(facts(nil)), false, "no bots")
	equal(ReviveRules.canBeDowned(facts(0 / 0)), false, "NaN")
	equal(
		ReviveRules.canBeDowned({ InRun = true, RunActive = false, PlayersInRun = 1, BotsStanding = 2 }),
		false,
		"not active"
	)
end)

test("revive cost is a share of max mana, rounded up, at least 1", function()
	equal(ReviveRules.reviveCost(100, 0.3), 30, "100 x 0.3 is exactly 30")
	equal(ReviveRules.reviveCost(110, 0.3), 33)
	equal(ReviveRules.reviveCost(101, 0.3), 31, "30.3 rounds up")
	equal(ReviveRules.reviveCost(1, 0.3), 1, "never 0")
	equal(ReviveRules.reviveCost(0, 0.3), 1, "no mana yet")
	equal(ReviveRules.reviveCost(0 / 0, 0.3), 1, "NaN")
end)

test("revived HP is a share of max HP, rounded down, at least 1", function()
	equal(ReviveRules.reviveHealth(100, 0.3), 30)
	equal(ReviveRules.reviveHealth(155, 0.3), 46)
	equal(ReviveRules.reviveHealth(2, 0.3), 1, "never 0")
	equal(ReviveRules.reviveHealth(0 / 0, 0.3), 1, "NaN")
end)

test("a ready teammate may start and finish a revive", function()
	equal(ReviveRules.checkStart(goodFacts(), LIMITS), true, "start")
	equal(ReviveRules.checkFinish(goodFacts(), LIMITS), true, "finish")
end)

test("each start problem gives its reason, in order", function()
	type Case = { Reason: string, Change: (f: ReviveRules.ReviveFacts) -> () }
	local cases: { Case } = {
		{
			Reason = "Self",
			Change = function(f)
				f.Self = true
			end,
		},
		{
			Reason = "NotDowned",
			Change = function(f)
				f.TargetDowned = false
			end,
		},
		{
			Reason = "NotInRun",
			Change = function(f)
				f.SameRun = false
			end,
		},
		{
			Reason = "Dead",
			Change = function(f)
				f.ReviverAlive = false
			end,
		},
		{
			Reason = "ReviverDowned",
			Change = function(f)
				f.ReviverDowned = true
			end,
		},
		{
			Reason = "TooFar",
			Change = function(f)
				f.Distance = 9.5
			end,
		},
		{
			Reason = "TooFar",
			Change = function(f)
				f.Distance = 0 / 0
			end,
		},
		{
			Reason = "Busy",
			Change = function(f)
				f.OtherReviver = true
			end,
		},
		{
			Reason = "LowMana",
			Change = function(f)
				f.Mana = 29
			end,
		},
		{
			Reason = "LowMana",
			Change = function(f)
				f.Mana = 0 / 0
			end,
		},
	}
	for _, case in cases do
		local facts = goodFacts()
		case.Change(facts)
		local ok, reason = ReviveRules.checkStart(facts, LIMITS)
		equal(ok, false, case.Reason .. " ok")
		equal(reason, case.Reason, "reason")
	end
	local facts = goodFacts()
	facts.Self = true
	facts.Mana = 0
	facts.Distance = 99
	local _, first = ReviveRules.checkStart(facts, LIMITS)
	equal(first, "Self", "the first problem wins")
end)

test("finishing needs a measured hold of about the full time and mana again", function()
	local facts = goodFacts()
	facts.HeldSeconds = nil
	local _, reason = ReviveRules.checkFinish(facts, LIMITS)
	equal(reason, "NotStarted", "no hold seen by the server")
	facts.HeldSeconds = 1
	_, reason = ReviveRules.checkFinish(facts, LIMITS)
	equal(reason, "TooQuick")
	facts.HeldSeconds = 2.7
	equal(ReviveRules.checkFinish(facts, LIMITS), true, "within the slack")
	facts.HeldSeconds = 0 / 0
	_, reason = ReviveRules.checkFinish(facts, LIMITS)
	equal(reason, "TooQuick", "NaN hold")
	facts.HeldSeconds = 3
	facts.Mana = 10
	_, reason = ReviveRules.checkFinish(facts, LIMITS)
	equal(reason, "LowMana", "mana spent during the hold")
	facts = goodFacts()
	facts.OtherReviver = true
	equal(ReviveRules.checkFinish(facts, LIMITS), true, "Busy is a start-only check")
	facts.Distance = 20
	_, reason = ReviveRules.checkFinish(facts, LIMITS)
	equal(reason, "TooFar", "walked away")
end)

test("the run fails only when everyone still in it is down", function()
	equal(ReviveRules.everyoneDown({ true, true }), true)
	equal(ReviveRules.everyoneDown({ true, false, true }), false)
	equal(ReviveRules.everyoneDown({}), false, "nobody left is not 'everyone down'")
	equal(ReviveRules.everyoneDown({ true }, 1), false, "a bot is still standing")
	equal(ReviveRules.everyoneDown({ true }, 0), true, "the player and every bot are down")
	equal(ReviveRules.everyoneDown({ true }, 0 / 0), true, "NaN counts as no bots")
end)

test("bleed-out time left", function()
	equal(ReviveRules.timeLeft(120, 100), 20)
	equal(ReviveRules.timeLeft(100, 130), 0, "never below 0")
end)

test("revive numbers are sensible", function()
	local revive = DungeonConfig.Revive
	equal(revive.BleedOutSeconds > revive.HoldSeconds, true, "time to revive before bleeding out")
	equal(revive.HoldSlackSeconds < revive.HoldSeconds, true, "slack smaller than the hold")
	equal(revive.ManaCostFraction > 0 and revive.ManaCostFraction <= 1, true, "cost share")
	equal(revive.HealthFraction > 0 and revive.HealthFraction <= 1, true, "health share")
	equal(revive.Distance > 0 and revive.DistanceSlack >= 0, true, "distance")
end)

Harness.finish("ReviveRules")
