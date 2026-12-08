--!strict
-- Unit tests for src/shared/Combat/TargetSelection.luau. Run: lune run tests/TargetSelection.spec.luau

local Harness = require("./Harness")
local TargetSelection = require("../src/shared/Combat/TargetSelection")

local test, equal = Harness.test, Harness.equal

local RANGE, CONE, WEIGHT = 50, 40, 0.5
local RELEASE = { ReleaseRange = 60, LostSightSeconds = 1.5 }

local function c(id: string, angle: number, distance: number, visible: boolean?): TargetSelection.Candidate
	return { Id = id, Angle = angle, Distance = distance, Visible = if visible == nil then true else visible }
end

local function best(list)
	local found = TargetSelection.pickBest(list, RANGE, CONE, WEIGHT)
	return found and found.Id
end

local function nextOf(list, currentId)
	local found = TargetSelection.pickNext(list, currentId, RANGE, CONE, WEIGHT)
	return found and found.Id
end

print("TargetSelection")

test("pickBest prefers the enemy nearest the centre of the view", function()
	equal(best({ c("Left", -20, 10), c("Centre", 2, 30), c("Right", 25, 8) }), "Centre", "best")
end)

test("pickBest uses distance to separate enemies at a similar angle", function()
	equal(best({ c("Far", 5, 45), c("Near", 6, 10) }), "Near", "best")
end)

test("pickBest ignores enemies out of range, outside the cone, or behind a wall", function()
	equal(best({ c("TooFar", 0, 51), c("Behind", 120, 5), c("Hidden", 0, 5, false) }), nil, "best")
end)

test("pickBest accepts enemies exactly on the limits", function()
	equal(best({ c("Edge", 40, 50) }), "Edge", "best")
end)

test("pickNext moves to the next enemy on the right", function()
	local list = { c("A", -30, 10), c("B", 0, 10), c("C", 20, 10) }
	equal(nextOf(list, "A"), "B", "after A")
	equal(nextOf(list, "B"), "C", "after B")
end)

test("pickNext wraps from the rightmost to the leftmost", function()
	local list = { c("A", -30, 10), c("B", 0, 10), c("C", 20, 10) }
	equal(nextOf(list, "C"), "A", "after C")
end)

test("pickNext returns nil when there is no other valid enemy", function()
	equal(nextOf({ c("Only", 0, 10), c("Hidden", 5, 10, false) }, "Only"), nil, "next")
end)

test("pickNext keeps the order when the current target has left the cone", function()
	-- The current target may be outside the cone (the player turned); it still anchors the order.
	local list = { c("Current", -70, 10), c("X", -10, 10), c("Y", 10, 10) }
	equal(nextOf(list, "Current"), "X", "next")
end)

test("pickNext without a current target picks the best one", function()
	equal(nextOf({ c("A", -30, 10), c("B", 3, 10) }, nil), "B", "next")
end)

test("checkRelease: gone, dead, too far", function()
	equal((TargetSelection.checkRelease(false, true, 5, true, nil, 0, RELEASE)), "Gone", "gone")
	equal((TargetSelection.checkRelease(true, false, 5, true, nil, 0, RELEASE)), "TargetDied", "dead")
	equal((TargetSelection.checkRelease(true, true, 61, true, nil, 0, RELEASE)), "OutOfRange", "far")
	equal((TargetSelection.checkRelease(true, true, 60, true, nil, 0, RELEASE)), nil, "at release range")
end)

test("checkRelease waits LostSightSeconds before releasing a hidden target", function()
	local reason, since = TargetSelection.checkRelease(true, true, 10, false, nil, 100, RELEASE)
	equal(reason, nil, "first hidden check")
	equal(since, 100, "since")
	reason, since = TargetSelection.checkRelease(true, true, 10, false, since, 101, RELEASE)
	equal(reason, nil, "after 1 s")
	reason = TargetSelection.checkRelease(true, true, 10, false, since, 101.5, RELEASE)
	equal(reason, "LostSight", "after 1.5 s")
end)

test("checkRelease resets the timer when the target is visible again", function()
	local _, since = TargetSelection.checkRelease(true, true, 10, false, nil, 100, RELEASE)
	local reason, after = TargetSelection.checkRelease(true, true, 10, true, since, 101, RELEASE)
	equal(reason, nil, "visible again")
	equal(after, nil, "timer cleared")
end)

Harness.finish("TargetSelection")
