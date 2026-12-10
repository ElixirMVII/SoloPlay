--!strict
-- Unit tests for src/shared/Ui/ControlsList.luau. Run: lune run tests/ControlsList.spec.luau

local Harness = require("./Harness")
local ControlsList = require("../src/shared/Ui/ControlsList")
local UiConfig = require("../src/shared/Config/UiConfig")

local test, equal = Harness.test, Harness.equal

print("ControlsList")

test("inputName turns Roblox input names into short words", function()
	equal(ControlsList.inputName("MouseButton1"), "Left click", "mouse")
	equal(ControlsList.inputName("ButtonL2"), "LT", "trigger")
	equal(ControlsList.inputName("DPadDown"), "D-pad down", "d-pad")
	equal(ControlsList.inputName("Q"), "Q", "a key stays as it is")
end)

test("rows: one row per action, in order, with every input of each device", function()
	local rows = ControlsList.rows(
		{ "BasicAttack", "LockTarget", "ToggleQuests" },
		{ BasicAttack = "Attack", LockTarget = "Lock target" },
		{ BasicAttack = { "MouseButton1" }, LockTarget = { "MouseButton3", "Z" }, ToggleQuests = { "J" } },
		{ BasicAttack = { "ButtonX" }, LockTarget = { "ButtonR1" } }
	)
	equal(#rows, 3, "three rows")
	equal(rows[1].Label, "Attack", "label")
	equal(rows[1].Keyboard, "Left click", "keyboard")
	equal(rows[1].Gamepad, "X", "gamepad")
	equal(rows[2].Keyboard, "Middle click / Z", "two inputs")
	equal(rows[3].Label, "ToggleQuests", "no label: the action name")
	equal(rows[3].Gamepad, ControlsList.NONE, "no controller input")
end)

test("stepSensitivity moves one step, stays on the grid and inside the range", function()
	local config = UiConfig.CameraSensitivity
	equal(ControlsList.stepSensitivity(1, 1, config), 1.25, "up")
	equal(ControlsList.stepSensitivity(1, -1, config), 0.75, "down")
	equal(ControlsList.stepSensitivity(config.Max, 1, config), config.Max, "not above Max")
	equal(ControlsList.stepSensitivity(config.Min, -1, config), config.Min, "not below Min")
	equal(ControlsList.stepSensitivity(0.9, 1, config), 1.25, "off the grid: nearest step, then up")
	equal(ControlsList.stepSensitivity(7, -1, config), config.Max, "far above: back inside")
end)

test("UiConfig.CameraSensitivity is a sane range", function()
	local config = UiConfig.CameraSensitivity
	equal(config.Min > 0, true, "Min above 0 (0 stops the camera)")
	equal(config.Max <= 10, true, "Max at most 10 (the Roblox limit)")
	equal(config.Default >= config.Min and config.Default <= config.Max, true, "Default inside")
	local steps = (config.Max - config.Min) / config.Step
	equal(steps % 1, 0, "Max is on the Step grid")
end)

Harness.finish("ControlsList")
