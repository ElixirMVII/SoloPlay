--!strict
-- Unit tests for src/shared/World/WorldRules.luau. Run: lune run tests/WorldRules.spec.luau

local Harness = require("./Harness")
local WorldRules = require("../src/shared/World/WorldRules")

local test, equal = Harness.test, Harness.equal

local function area(name: string, safe: boolean, cx: number, cz: number, sx: number, sz: number): WorldRules.Area
	return WorldRules.fromBox(name, safe, cx, 20, cz, sx, 40, sz) :: WorldRules.Area
end

-- The P4-M1 layout (tools/gen_overworld.py).
local HUB = area("Hunter Hub", true, 0, 160, 120, 120)
local OUTSKIRTS = area("Outskirts", false, 220, 160, 240, 240)
local TRAINING = area("Training Ground", false, 0, 0, 140, 140)
local AREAS = { HUB, OUTSKIRTS, TRAINING }

print("WorldRules")

test("a position belongs to the area around it", function()
	equal(WorldRules.areaAt(AREAS, 0, 3, 160), HUB, "the Hub spawn")
	equal(WorldRules.areaAt(AREAS, 200, 3, 150), OUTSKIRTS, "the Outskirts")
	equal(WorldRules.areaAt(AREAS, 0, 3, 0), TRAINING, "the Training Ground")
	equal(WorldRules.areaAt(AREAS, 0, 3, 85), nil, "the path between areas")
	equal(WorldRules.areaAt(AREAS, 0, 60, 160), nil, "high above the Hub")
end)

test("only the Hub is safe", function()
	equal(WorldRules.isSafe(AREAS, 0, 3, 160), true, "Hub")
	equal(WorldRules.isSafe(AREAS, 59, 3, 101), true, "inside the Hub's corner")
	equal(WorldRules.isSafe(AREAS, 61, 3, 160), false, "just outside the Hub (the road)")
	equal(WorldRules.isSafe(AREAS, 200, 3, 150), false, "Outskirts")
	equal(WorldRules.isSafe(AREAS, 0, 3, 85), false, "outside every area")
end)

test("where areas overlap, a safe one wins, then the smaller one", function()
	local camp = area("Camp", true, 220, 160, 20, 20)
	local grove = area("Grove", false, 220, 160, 60, 60)
	local list = { OUTSKIRTS, grove, camp }
	equal(WorldRules.areaAt(list, 220, 3, 160), camp, "the safe camp inside the Outskirts")
	equal(WorldRules.areaAt(list, 245, 3, 160), grove, "the smaller combat area")
	equal(WorldRules.isSafe(list, 220, 3, 160), true)
end)

test("strange numbers are never inside, and strange boxes are refused", function()
	local nan = 0 / 0
	equal(WorldRules.areaAt(AREAS, nan, 3, 160), nil, "NaN x")
	equal(WorldRules.isSafe(AREAS, 0, nan, 160), false, "NaN y")
	equal(WorldRules.fromBox("Bad", true, 0, 0, 0, 0, 10, 10), nil, "zero size")
	equal(WorldRules.fromBox("Bad", true, 0, 0, 0, -5, 10, 10), nil, "negative size")
	equal(WorldRules.fromBox("Bad", true, 0, 0, 0, nan, 10, 10), nil, "NaN size")
	equal(WorldRules.fromBox("Bad", true, nan, 0, 0, 10, 10, 10), nil, "NaN centre")
	equal(WorldRules.fromBox("Bad", true, 0, 0, 0, math.huge, 10, 10), nil, "endless size")
end)

Harness.finish("WorldRules")
