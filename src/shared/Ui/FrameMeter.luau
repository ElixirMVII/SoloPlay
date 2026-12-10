--!strict
--[[
	FrameMeter
	Roblox path: ReplicatedStorage.Shared.Ui.FrameMeter (ModuleScript)
	File:        src/shared/Ui/FrameMeter.luau

	Frame rate over the last WindowSeconds (P7-M3), for the "Frame rate" readout the developer
	turns on in the Settings screen during the phone test. Feed it every frame's time; it
	reports frames per second and the slowest frame, once per window.

	  local meter = FrameMeter.new(1)
	  local report = FrameMeter.add(meter, deltaTime)   -- nil until a window is full
	  if report then label.Text = FrameMeter.describe(report) end   -- "60 FPS · worst 21 ms"

	Pure Luau, so tests/FrameMeter.spec.luau tests it with Lune.
]]

local FrameMeter = {}

export type Meter = { WindowSeconds: number, Time: number, Frames: number, Worst: number }
export type Report = { Fps: number, WorstMs: number }

function FrameMeter.new(windowSeconds: number): Meter
	return { WindowSeconds = windowSeconds, Time = 0, Frames = 0, Worst = 0 }
end

-- Counts one frame that took `deltaTime` seconds. Returns a report when the window is full,
-- then starts the next window. Bad times (negative, not a number) are ignored.
function FrameMeter.add(meter: Meter, deltaTime: number): Report?
	if type(deltaTime) ~= "number" or deltaTime ~= deltaTime or deltaTime < 0 or deltaTime == math.huge then
		return nil
	end
	meter.Time += deltaTime
	meter.Frames += 1
	meter.Worst = math.max(meter.Worst, deltaTime)
	if meter.Time < meter.WindowSeconds then
		return nil
	end
	local report: Report = {
		Fps = if meter.Time > 0 then meter.Frames / meter.Time else 0,
		WorstMs = meter.Worst * 1000,
	}
	meter.Time, meter.Frames, meter.Worst = 0, 0, 0
	return report
end

-- "60 FPS · worst 21 ms" (whole numbers).
function FrameMeter.describe(report: Report): string
	return string.format("%d FPS · worst %d ms", math.floor(report.Fps + 0.5), math.floor(report.WorstMs + 0.5))
end

return table.freeze(FrameMeter)
