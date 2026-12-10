--!strict
--[[
	UiConfig
	Roblox path: ReplicatedStorage.Shared.Config.UiConfig (ModuleScript)
	File:        src/shared/Config/UiConfig.luau

	Numbers for the HUD message line and the Settings screen (GDD §13, P7-M4), and the limits
	for phones (P7-M3).
	Plain data (no Roblox types), so Lune tests can read it.
]]

local UiConfig = {}

-- The message line at the top of the screen (Shared.Ui.MessageQueue explains the rules).
UiConfig.Messages = table.freeze({
	MaxWaiting = 5,
	BusySeconds = 2.5,
	MinResumeSeconds = 1,
	MinSeconds = 1,
	-- Default times when the caller gives none.
	NoticeSeconds = 3,
	FeedbackSeconds = 1.5,
})

-- The Settings screen: mouse camera sensitivity (UserInputService.MouseDeltaSensitivity).
-- Kept for this visit only (GDD §17.10, P7-M4): it starts at Default on every join.
UiConfig.CameraSensitivity = table.freeze({
	Min = 0.25,
	Max = 2,
	Step = 0.25,
	Default = 1,
})

-- P7-M3 (phones): damage numbers on screen at once (the oldest goes first), and the window
-- of the "Frame rate" readout in the Settings screen.
UiConfig.Effects = table.freeze({
	MaxDamageNumbers = 10,
})
UiConfig.FrameMeter = table.freeze({
	WindowSeconds = 1,
})

return table.freeze(UiConfig)
