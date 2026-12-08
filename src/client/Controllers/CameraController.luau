--!strict
--[[
	CameraController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.CameraController (ModuleScript)
	File:        src/client/Controllers/CameraController.luau

	Will own: over-the-shoulder third-person camera settings.
	Built in: M1. See docs/GDD.md §7.4.
	M0: placeholder, so ClientBootstrap can show the start order.
]]

local CameraController = {}

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function CameraController:Init() end

-- Runs once after every controller has finished Init(). Connect events and start loops here.
function CameraController:Start() end

return CameraController
