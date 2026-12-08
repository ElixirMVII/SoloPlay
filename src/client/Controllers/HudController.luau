--!strict
--[[
	HudController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.HudController (ModuleScript)
	File:        src/client/Controllers/HudController.luau

	Will own: HP bar, mana bar, cooldowns, target indicator.
	Built in: M3, M6. See docs/GDD.md §13.
	M0: placeholder, so ClientBootstrap can show the start order.
]]

local HudController = {}

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function HudController:Init() end

-- Runs once after every controller has finished Init(). Connect events and start loops here.
function HudController:Start() end

return HudController
