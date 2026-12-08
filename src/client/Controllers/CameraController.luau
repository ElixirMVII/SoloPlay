--!strict
--[[
	CameraController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.CameraController (ModuleScript)
	File:        src/client/Controllers/CameraController.luau

	Third-person camera settings on top of Roblox's default camera (GDD §7.4):
	  - zoom limits
	  - camera focus offset, re-applied to every new character (after respawn too)
	The default camera keeps its own wall collision; we do not replace it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)

local localPlayer = Players.LocalPlayer

local CameraController = {}

local function applyToCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.CameraOffset = CameraConfig.CharacterOffset
	end
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function CameraController:Init()
	-- Set Max first so Min is never larger than Max while we change them.
	localPlayer.CameraMaxZoomDistance = CameraConfig.MaxZoomDistance
	localPlayer.CameraMinZoomDistance = CameraConfig.MinZoomDistance
end

-- Runs once after every controller has finished Init(). Connect events and start loops here.
function CameraController:Start()
	localPlayer.CharacterAdded:Connect(applyToCharacter)
	if localPlayer.Character then
		applyToCharacter(localPlayer.Character)
	end
end

return CameraController
