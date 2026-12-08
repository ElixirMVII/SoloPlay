--!strict
--[[
	CombatController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.CombatController (ModuleScript)
	File:        src/client/Controllers/CombatController.luau

	Will own: plays attacks, dodge, and skills locally and sends intent to the server.
	Built in: M3, M6. See docs/GDD.md §7.5.
	M0: placeholder, so ClientBootstrap can show the start order.
]]

local CombatController = {}

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function CombatController:Init() end

-- Runs once after every controller has finished Init(). Connect events and start loops here.
function CombatController:Start() end

return CombatController
