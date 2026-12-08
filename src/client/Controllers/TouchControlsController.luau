--!strict
--[[
	TouchControlsController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.TouchControlsController (ModuleScript)
	File:        src/client/Controllers/TouchControlsController.luau

	Will own: on-screen touch buttons for mobile; they forward to InputController.
	Built in: M2. See docs/GDD.md §13.
	M0: placeholder, so ClientBootstrap can show the start order.
]]

local TouchControlsController = {}

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function TouchControlsController:Init() end

-- Runs once after every controller has finished Init(). Connect events and start loops here.
function TouchControlsController:Start() end

return TouchControlsController
