--!strict
--[[
	CameraConfig
	Roblox path: ReplicatedStorage.Shared.Config.CameraConfig (ModuleScript)
	File:        src/shared/Config/CameraConfig.luau

	Third-person camera tuning (GDD §7.4). Change numbers here, not in controller code.
]]

local CameraConfig = {
	-- How close / far the player can zoom with the mouse wheel or pinch (studs).
	MinZoomDistance = 6,
	MaxZoomDistance = 22,

	-- Humanoid.CameraOffset: moves the camera's focus point relative to the character.
	-- Y lifts the view slightly above the head. X (sideways) stays 0 because the offset turns
	-- with the character, so a sideways offset would swing left/right whenever the character turns.
	-- On PC, Shift Lock gives the over-the-shoulder view (Roblox's built-in option).
	CharacterOffset = Vector3.new(0, 1, 0),
}

return table.freeze(CameraConfig)
