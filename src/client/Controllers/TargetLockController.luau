--!strict
--[[
	TargetLockController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.TargetLockController (ModuleScript)
	File:        src/client/Controllers/TargetLockController.luau

	Will own: soft target lock: pick, cycle, release, target indicator.
	Built in: M4. See docs/GDD.md §7.3.
	M0: placeholder, so ClientBootstrap can show the start order.
]]

local TargetLockController = {}

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function TargetLockController:Init() end

-- Runs once after every controller has finished Init(). Connect events and start loops here.
function TargetLockController:Start() end

return TargetLockController
