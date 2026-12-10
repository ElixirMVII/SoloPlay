--!strict
--[[
	ControlsList
	Roblox path: ReplicatedStorage.Shared.Ui.ControlsList (ModuleScript)
	File:        src/shared/Ui/ControlsList.luau

	The controls table on the Settings screen (GDD §13, P7-M4): one row per action with its
	keyboard / mouse and controller inputs, read from InputConfig so it is never out of date.

	  local rows = ControlsList.rows(actions, labels, keyboardNames, gamepadNames)
	  -- { { Label = "Dodge", Keyboard = "Q", Gamepad = "B" }, ... }

	The bindings are passed as input names (Enum.KeyCode.Q.Name is "Q"), so this stays pure
	Luau and tests/ControlsList.spec.luau tests it with Lune.
]]

local ControlsList = {}

export type Row = { Label: string, Keyboard: string, Gamepad: string }

-- Shown for an action with no input on that device (it has a button on the screen).
ControlsList.NONE = "-"

local NAMES: { [string]: string } = {
	MouseButton1 = "Left click",
	MouseButton2 = "Right click",
	MouseButton3 = "Middle click",
	ButtonA = "A",
	ButtonB = "B",
	ButtonX = "X",
	ButtonY = "Y",
	ButtonL1 = "LB",
	ButtonR1 = "RB",
	ButtonL2 = "LT",
	ButtonR2 = "RT",
	ButtonL3 = "Left stick press",
	ButtonR3 = "Right stick press",
	DPadUp = "D-pad up",
	DPadDown = "D-pad down",
	DPadLeft = "D-pad left",
	DPadRight = "D-pad right",
}

-- A short name a player understands ("ButtonL2" -> "LT"); unknown names are kept as they are.
function ControlsList.inputName(name: string): string
	return NAMES[name] or name
end

local function describe(names: { string }?): string
	if not names or #names == 0 then
		return ControlsList.NONE
	end
	local parts: { string } = {}
	for _, name in names do
		table.insert(parts, ControlsList.inputName(name))
	end
	return table.concat(parts, " / ")
end

-- One row per action, in the order of `actions`. `labels`: action -> the word shown to the
-- player (the action name when missing).
function ControlsList.rows(
	actions: { string },
	labels: { [string]: string },
	keyboardNames: { [string]: { string } },
	gamepadNames: { [string]: { string } }
): { Row }
	local rows: { Row } = {}
	for _, action in actions do
		table.insert(rows, {
			Label = labels[action] or action,
			Keyboard = describe(keyboardNames[action]),
			Gamepad = describe(gamepadNames[action]),
		})
	end
	return rows
end

-- The next camera sensitivity after pressing "-" (direction -1) or "+" (direction 1): one
-- Step at a time, kept between Min and Max, on the Step grid.
export type SensitivityConfig = { Min: number, Max: number, Step: number, Default: number }

function ControlsList.stepSensitivity(value: number, direction: number, config: SensitivityConfig): number
	local steps = math.floor((value - config.Min) / config.Step + 0.5) + (if direction < 0 then -1 else 1)
	return math.clamp(config.Min + steps * config.Step, config.Min, config.Max)
end

return table.freeze(ControlsList)
