--!strict
--[[
	RewardService (server)
	Roblox path: ServerScriptService.Services.RewardService (ModuleScript)
	File:        src/server/Services/RewardService.luau

	Dungeon rewards (GDD §10, §14.6, §24; P3a-M4).

	  - When a run is cleared (DungeonService.RunCleared), every player still in it gets their
	    own roll from ServerScriptService.ServerConfig.LootConfig (server only, never sent to
	    clients): materials, and sometimes one piece of equipment. A full bag gets materials
	    instead of the item.
	  - Exactly once: the run's grant id ("Run:" .. RunId, a GUID) is written into the player's
	    profile with the reward. Both are in the same profile table and nothing in between
	    yields, so they are always saved together: a crash before the next save loses both,
	    never only one. A run whose id is already in the profile gives nothing more.
	  - The player is told with PlayerStateSync("Rewards", { Materials, Item, BagFull }).
	  - No remote reaches this service: a client cannot ask for a reward.

	Server-only test tool (Command Bar, docs/tests/P3a-M4.md):
	  RewardService:GrantRunRewards(player, runId, dungeonId) → status, reward
	  The same runId a second time returns "AlreadyGranted" and gives nothing.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local DungeonConfig = require(ReplicatedStorage.Shared.Config.DungeonConfig)
local ItemConfig = require(ReplicatedStorage.Shared.Config.ItemConfig)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local LootConfig = require(ServerScriptService.ServerConfig.LootConfig)
local RewardRules = require(ServerScriptService.ServerModules.RewardRules)
local DungeonService = require(script.Parent.DungeonService)
local InventoryService = require(script.Parent.InventoryService)
local PlayerDataService = require(script.Parent.PlayerDataService)

export type GrantStatus = "Granted" | "AlreadyGranted" | "NotLoaded" | "NoLoot"

local catalog: RewardRules.Catalog = ItemConfig :: any
local random = Random.new()
local stateSync: RemoteEvent

local RewardService = {}

local function nextNumber(): number
	return random:NextNumber()
end

-- Server only: gives one player their reward for a cleared run, exactly once per runId.
-- Returns the status and, when granted, what was given.
function RewardService:GrantRunRewards(
	player: Player,
	runId: string,
	dungeonId: string
): (GrantStatus, RewardRules.Reward?)
	local profile = PlayerDataService:GetProfile(player)
	if not profile then
		warn(`[VOIDRA][Reward] {player.Name} gets no reward for run {runId}: data not loaded`)
		return "NotLoaded", nil
	end
	local grantId = RewardRules.runGrantId(runId)
	if RewardRules.hasGrant(profile.Grants, grantId) then
		warn(`[VOIDRA][Reward] {player.Name} already got the reward for run {runId}; nothing given`)
		return "AlreadyGranted", nil
	end
	local loot = LootConfig.Runs[dungeonId]
	if not loot then
		warn(`[VOIDRA][Reward] No loot table for {dungeonId}; {player.Name} gets nothing`)
		return "NoLoot", nil
	end

	-- From here to the end nothing yields: the grant id and the reward change the profile
	-- together.
	profile.Grants = RewardRules.recordGrant(profile.Grants, grantId, os.time(), RewardRules.MAX_GRANTS)
	local reward = RewardRules.roll(loot, nextNumber)
	local bagFull = false
	local itemType = reward.Item
	if itemType and not InventoryService:GrantItem(player, itemType) then
		bagFull = true
		reward = RewardRules.replaceItem(reward, loot)
	end
	local added = InventoryService:GrantMaterials(player, reward.Materials) or {}

	print(
		`[VOIDRA][Reward] {player.Name} got {RewardRules.describe(reward, catalog)}`
			.. `{if bagFull then " (bag full: materials instead of an item)" else ""}`
	)
	stateSync:FireClient(player, "Rewards", {
		Materials = added,
		Item = reward.Item,
		BagFull = bagFull,
	})
	return "Granted", reward
end

local function onRunCleared(sessionId: string, runId: string, dungeonId: string, players: { Player })
	for _, player in players do
		-- One player's problem must not stop the others' rewards (or the run).
		local ok, err = pcall(RewardService.GrantRunRewards, RewardService, player, runId, dungeonId)
		if not ok then
			warn(`[VOIDRA][Reward] Reward for {player.Name} in {sessionId} failed: {err}`)
		end
	end
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function RewardService:Init()
	stateSync = Remotes.get("PlayerStateSync")
end

-- Runs once after every service has finished Init(). Connect events and start loops here.
function RewardService:Start()
	for _, problem in RewardRules.checkLoot(LootConfig.Runs, catalog) do
		warn(`[VOIDRA][Reward] LootConfig: {problem}`)
	end
	for dungeonId in DungeonConfig.Dungeons do
		if not LootConfig.Runs[dungeonId] then
			warn(`[VOIDRA][Reward] LootConfig: no loot table for dungeon {dungeonId}`)
		end
	end
	DungeonService.RunCleared:Connect(onRunCleared)
end

return RewardService
