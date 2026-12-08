--!strict
--[[
	InputController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.InputController (ModuleScript)
	File:        src/client/Controllers/InputController.luau

	Will own: maps player input (keyboard/mouse, touch, controller) to game actions:
	BasicAttack, Dodge, Skill1, LockTarget, CycleTarget.
	Built in: M2. See docs/GDD.md §7.1, §13.
	M0: placeholder, so ClientBootstrap can show the start order.
]]

local InputController = {}

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function InputController:Init() end

-- Runs once after every controller has finished Init(). Connect events and start loops here.
function InputController:Start() end

return InputController
