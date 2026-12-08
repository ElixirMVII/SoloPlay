--!strict
--[[
	EnemyService (server)
	Roblox path: ServerScriptService.Services.EnemyService (ModuleScript)
	File:        src/server/Services/EnemyService.luau

	Will own: enemy registry, the central AI loop, enemy health, death, respawn.
	Built in: M3 (training dummy) and M5 (enemy AI). See docs/GDD.md §8, §14.4.
	M0: placeholder, so Bootstrap can show the start order.
]]

local EnemyService = {}

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function EnemyService:Init() end

-- Runs once after every service has finished Init(). Connect events and start loops here.
function EnemyService:Start() end

return EnemyService
