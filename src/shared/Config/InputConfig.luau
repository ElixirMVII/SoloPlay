--!strict
--[[
	InputConfig
	Roblox path: ReplicatedStorage.Shared.Config.InputConfig (ModuleScript)
	File:        src/shared/Config/InputConfig.luau

	Game actions and the keys / buttons that trigger them (GDD §7.1, §7.7, §13).
	Change bindings here, not in controller code. Combat code never looks at keys; it only
	sees action names such as "Dodge".
]]

local InputConfig = {}

-- Every action the player can trigger. Names are used in code and shown in the HUD.
InputConfig.Actions = table.freeze({
	"BasicAttack",
	"Dodge",
	"Skill1",
	-- The class's Skill 2 (P6-M4: the Duelist's Lunge). Shown only for a class that has one.
	"Skill2",
	"LockTarget",
	"CycleTarget",
	-- Opens and closes the character screen (P2-M3).
	"ToggleStats",
	-- Opens and closes the bag (P2-M4).
	"ToggleInventory",
	-- Opens and closes the party screen (P3b-M1).
	"ToggleParty",
	-- Opens and closes the Monster Core screen (P4-M4).
	"ToggleCores",
	-- Opens and closes the quest log (P7-M4).
	"ToggleQuests",
	-- Opens and closes the Settings screen (P7-M4).
	"ToggleSettings",
})

-- The word shown to the player for each action (HUD messages, the Settings controls list).
InputConfig.Labels = table.freeze({
	BasicAttack = "Attack",
	Dodge = "Dodge",
	Skill1 = "Skill",
	Skill2 = "Skill 2",
	LockTarget = "Lock target",
	CycleTarget = "Next target",
	ToggleStats = "Stats",
	ToggleInventory = "Bag",
	ToggleParty = "Party",
	ToggleCores = "Cores",
	ToggleQuests = "Quests",
	ToggleSettings = "Settings",
})

-- Keyboard and mouse. Keys Roblox already uses are avoided:
--   W A S D / arrows (move), Space (jump), Shift (Shift Lock), I / O and mouse wheel (zoom),
--   right mouse (turn camera), Tab (player list), / (chat), Esc (menu), 1-9 and ` (backpack).
-- F and G are the Gate prompts' keys (DungeonConfig.Gate).
-- Mouse buttons are Enum.UserInputType values; keys are Enum.KeyCode values.
local keyboardMouse: { [string]: { EnumItem } } = {
	BasicAttack = { Enum.UserInputType.MouseButton1 },
	Dodge = { Enum.KeyCode.Q },
	Skill1 = { Enum.KeyCode.E },
	Skill2 = { Enum.KeyCode.R }, -- P6-M4
	LockTarget = { Enum.UserInputType.MouseButton3, Enum.KeyCode.Z },
	CycleTarget = { Enum.KeyCode.X },
	ToggleStats = { Enum.KeyCode.C },
	ToggleInventory = { Enum.KeyCode.B },
	ToggleParty = { Enum.KeyCode.P },
	ToggleCores = { Enum.KeyCode.V },
	ToggleQuests = { Enum.KeyCode.J }, -- P7-M4
	ToggleSettings = { Enum.KeyCode.K }, -- P7-M4
}
InputConfig.KeyboardMouse = table.freeze(keyboardMouse)

-- Controller (Xbox-style names; PlayStation: X = Square, B = Circle, Y = Triangle).
-- Roblox already uses: left stick (move), right stick (camera), ButtonA (jump),
-- right-stick click ButtonR3 (camera zoom), ButtonSelect / ButtonStart (menus).
local gamepad: { [string]: { EnumItem } } = {
	BasicAttack = { Enum.KeyCode.ButtonX },
	Dodge = { Enum.KeyCode.ButtonB },
	Skill1 = { Enum.KeyCode.ButtonY },
	-- P6-M4: the right trigger, the last free button (GDD §17.9).
	Skill2 = { Enum.KeyCode.ButtonR2 },
	LockTarget = { Enum.KeyCode.ButtonR1 },
	CycleTarget = { Enum.KeyCode.ButtonL1 },
	-- D-pad down (D-pad up may open Roblox's emote menu). Check in the Studio gamepad test.
	ToggleStats = { Enum.KeyCode.DPadDown },
	ToggleInventory = { Enum.KeyCode.DPadRight },
	-- The left trigger: the D-pad is taken (left is the Gate prompt, P3a-M1).
	ToggleParty = { Enum.KeyCode.ButtonL2 },
	-- Pressing the left stick in (the D-pad and both triggers are taken).
	ToggleCores = { Enum.KeyCode.ButtonL3 },
}
InputConfig.Gamepad = table.freeze(gamepad)

-- P7-M4: actions with no controller button (every button is taken). A controller reaches
-- their screen buttons with Roblox's UI selection (the Select / View button); InputController
-- does not warn about them.
InputConfig.GamepadScreenOnly = table.freeze({
	ToggleQuests = true,
	ToggleSettings = true,
})

export type TouchButton = {
	Label: string,
	-- Button centre, in pixels from the bottom-right corner of the screen: X to the left, Y up.
	Offset: Vector2,
	-- Button width and height in pixels.
	Size: number,
	-- P6-M4: hidden until a controller shows it (TouchControlsController:SetActionButton).
	Hidden: boolean?,
}

-- On-screen buttons for phones and tablets (right thumb). Values are for a large screen;
-- small screens use the same layout scaled down by SmallScreenScale.
-- The bottom-right corner is left empty for Roblox's jump button (about X 40-175, Y 30-215 in
-- these units on both screen sizes), and the left side is left for the movement thumbstick.
local touchButtons: { [string]: TouchButton } = {
	BasicAttack = { Label = "Attack", Offset = Vector2.new(255, 95), Size = 110 },
	Dodge = { Label = "Dodge", Offset = Vector2.new(230, 230), Size = 80 },
	Skill1 = { Label = "Skill", Offset = Vector2.new(350, 200), Size = 80 },
	-- P6-M4: left of Attack. Hidden unless the class has a Skill 2; the label becomes the
	-- skill's name (TouchControlsController:SetActionButton).
	Skill2 = { Label = "Skill 2", Offset = Vector2.new(370, 85), Size = 80, Hidden = true },
	LockTarget = { Label = "Lock", Offset = Vector2.new(120, 275), Size = 64 },
	CycleTarget = { Label = "Next", Offset = Vector2.new(45, 275), Size = 56 },
}

-- Actions that have their own button elsewhere on the screen (a menu button for every device),
-- so they get no button in the right-thumb group.
local screenButtonActions: { [string]: boolean } = {
	ToggleStats = true,
	ToggleInventory = true,
	ToggleParty = true,
	-- The "Cores" button at the top of the bag (P4-M4).
	ToggleCores = true,
	-- The "Quests" and "Settings" buttons (P7-M4).
	ToggleQuests = true,
	ToggleSettings = true,
}

InputConfig.Touch = table.freeze({
	-- Same rule Roblox uses to pick its smaller jump button: shorter screen side <= 500 px.
	SmallScreenMaxAxis = 500,
	SmallScreenScale = 0.6,
	Buttons = table.freeze(touchButtons),
	ScreenButtonActions = table.freeze(screenButtonActions),
})

-- In Studio only: show the input debug panel (which action fired, from which device).
-- It never appears in the published game.
InputConfig.DebugOverlayInStudio = true

return table.freeze(InputConfig)
