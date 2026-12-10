--!strict
--[[
	Bootstrap (Script, runs on the server)
	Roblox path: ServerScriptService.Bootstrap
	File:        src/server/Bootstrap.server.luau

	The single entry point for every server system. Do not add other Scripts that start
	systems; add a ModuleScript to ServerScriptService.Services and list it below instead.

	Rule: a service may only use services listed ABOVE it. See docs/GDD.md §14.4.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Loader = require(Shared:WaitForChild("Util"):WaitForChild("Loader") :: ModuleScript)
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes") :: ModuleScript)

-- Create ReplicatedStorage.Remotes before any service starts, so services can use them in Init().
Remotes.createAll()

Loader.run("Server", ServerScriptService:WaitForChild("Services"), {
	"PlayerDataService", -- loads and saves player profiles (Phase 2)
	"WorldService", -- overworld areas, safe zone and Hub spawn (Phase 4)
	"MovementService", -- movement sanity checks and server teleports (Phase 5)
	"EnemyService", -- enemies and their health; uses WorldService (no fighting in safe zones)
	"ProgressionService", -- EXP and levels; uses PlayerDataService and EnemyService
	"RankService", -- Hunter rank (Phase 4); uses PlayerDataService
	"InventoryService", -- items and equipment; uses PlayerDataService
	"PowerService", -- Power from level, attributes and equipment
	"CombatService", -- uses EnemyService to apply damage and WorldService for safe zones
	"PartyService", -- parties in this server (Phase 3b)
	"DungeonService", -- Gates and dungeon runs (Phase 3a); uses EnemyService and PowerService
	"BotService", -- bot companions in solo runs (Phase 3c); uses DungeonService and EnemyService
	"ReviveService", -- downed and revive in party runs (Phase 3b); uses DungeonService and EnemyService
	"ClassService", -- classes and the Trainer (Phase 6); uses ProgressionService and WorldService
	"RewardService", -- dungeon rewards (Phase 3a); uses DungeonService, InventoryService, ClassService
	"QuestService", -- main quests (Phase 4); after RewardService, so a clear's rewards come first
	"CraftingService", -- the Market: sell materials for Gold (Phase 5); uses InventoryService
	"DevService", -- Studio-only test commands (ServerStorage.DevCommands); last, it may use any service
})
