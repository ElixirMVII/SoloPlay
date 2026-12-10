--!strict
-- Unit tests for src/shared/Ui/FrameMeter.luau. Run: lune run tests/FrameMeter.spec.luau

local Harness = require("./Harness")
local FrameMeter = require("../src/shared/Ui/FrameMeter")

local test, equal = Harness.test, Harness.equal

print("FrameMeter")

test("no report until the window is full", function()
	local meter = FrameMeter.new(1)
	for _ = 1, 3 do
		equal(FrameMeter.add(meter, 0.25), nil, "not yet")
	end
end)

test("reports frames per second and the slowest frame, then starts again", function()
	local meter = FrameMeter.new(1)
	local report
	-- 3 frames of 0.25 s and 2 of 0.125 s: 5 frames in 1 s.
	for _, deltaTime in { 0.125, 0.25, 0.25, 0.125, 0.25 } do
		report = FrameMeter.add(meter, deltaTime)
	end
	assert(report, "report")
	equal(report.Fps, 5, "5 FPS")
	equal(report.WorstMs, 250, "worst 250 ms")
	equal(meter.Frames, 0, "next window starts empty")
	equal(meter.Worst, 0, "worst reset")
end)

test("bad frame times are ignored", function()
	local meter = FrameMeter.new(1)
	equal(FrameMeter.add(meter, -1), nil, "negative")
	equal(FrameMeter.add(meter, 0 / 0), nil, "NaN")
	equal(FrameMeter.add(meter, math.huge), nil, "infinite")
	equal(meter.Frames, 0, "nothing counted")
end)

test("describe rounds to whole numbers", function()
	equal(FrameMeter.describe({ Fps = 59.6, WorstMs = 20.4 }), "60 FPS · worst 20 ms", "text")
end)

Harness.finish("FrameMeter")
