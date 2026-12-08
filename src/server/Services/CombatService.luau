--!strict
--[[
	CombatService (server)
	Roblox path: ServerScriptService.Services.CombatService (ModuleScript)
	File:        src/server/Services/CombatService.luau

	Will own: action validation, hit detection, damage, mana, cooldowns, i-frames.
	Built in: M3 (combat core) and M6 (dodge, Spin Slash, mana). See docs/GDD.md §7, §14.4.
	M0: placeholder, so Bootstrap can show the start order.
]]

local CombatService = {}

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function CombatService:Init() end

-- Runs once after every service has finished Init(). Connect events and start loops here.
function CombatService:Start() end

return CombatService
