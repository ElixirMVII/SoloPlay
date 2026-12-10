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
	  - The player is told with PlayerStateSync("Rewards", { Materials, Item, BagFull, Core,
	    Promoted, Rule }).
	  - No remote reaches this service: a client cannot ask for a reward.

	P4-M3 (first 5 minutes, GDD §29): a dungeon whose loot has FirstClear (the Tutorial Gate)
	also gives a Monster Core on the player's first clear. The profile flag (Flags.TutorialDone)
	is set in the same step as the Core is added, with nothing in between that yields, so the
	Core is given at most once per player, ever (flags are never removed). The flag is copied
	to the "TutorialDone" player attribute (P4-M7: QuestService checks the quest step then).

	P4-M5: a dungeon with PromotesTo (DungeonConfig: the F Rank trial) also asks RankService to
	promote the player. RankService promotes only to the very next rank, so the first clear by
	a Rank Zero hunter promotes them to F, and a replay (or a player already F or above) gets
	the loot only. After a once-ever Core or a promotion the profile is saved soon
	(PlayerDataService:SaveSoon).

	P6-M5: a dungeon with UnlocksClass (DungeonConfig: the Class Trial) unlocks that class on
	the player's first clear. ClassService:UnlockClass and the profile flag
	ClassRules.trialFlag(class) ("ClassTrial:Duelist") change in the same step, with nothing in
	between that yields, so it happens once per player, ever. A player who already has the
	class (a test tool) gets the flag only. QuestService (main quest 4) waits for the flag.
	The message then has Class. ClassService is listed above this service in Bootstrap.

	P5-M5: a run with a special rule (DungeonService:GetRunRule) adds the rule's MaterialBonus
	to the rolled materials (RewardRules.withBonus; Frenzy: +50%), before a full bag swaps
	the item. The message then has Rule, so the client can say why.

	Server-only test tools (Command Bar, docs/tests/P3a-M4.md, P4-M3.md):
	  RewardService:GrantRunRewards(player, runId, dungeonId [, rule]) → status, reward
	  The same runId a second time returns "AlreadyGranted" and gives nothing.
	  RewardService:ResetTutorial(player) → the player is a new hunter again for the tutorial:
	  the flag is cleared and their tutorial Cores are removed.
	  RewardService:ResetClassTrial(player) → P6-M5: clears the Class Trial flags, so the first
	  clear can be tested again (use ClassService:ResetClasses too to lock the class again).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ClassConfig = require(ReplicatedStorage.Shared.Config.ClassConfig)
local CoreConfig = require(ReplicatedStorage.Shared.Config.CoreConfig)
local DungeonConfig = require(ReplicatedStorage.Shared.Config.DungeonConfig)
local ItemConfig = require(ReplicatedStorage.Shared.Config.ItemConfig)
local RankConfig = require(ReplicatedStorage.Shared.Config.RankConfig)
local DungeonRules = require(ReplicatedStorage.Shared.Dungeon.DungeonRules)
local ClassRules = require(ReplicatedStorage.Shared.Progression.ClassRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local LootConfig = require(ServerScriptService.ServerConfig.LootConfig)
local RewardRules = require(ServerScriptService.ServerModules.RewardRules)
local ClassService = require(script.Parent.ClassService)
local DungeonService = require(script.Parent.DungeonService)
local InventoryService = require(script.Parent.InventoryService)
local PlayerDataService = require(script.Parent.PlayerDataService)
local RankService = require(script.Parent.RankService)
local ProfileSchema = require(ServerScriptService.ServerModules.ProfileSchema)

export type GrantStatus = "Granted" | "AlreadyGranted" | "NotLoaded" | "NoLoot"

-- The profile flag that marks the Tutorial Gate as cleared (LootConfig.Runs.Tutorial).
local TUTORIAL_FLAG = "TutorialDone"

local catalog: RewardRules.Catalog = ItemConfig :: any
local random = Random.new()
local stateSync: RemoteEvent

local RewardService = {}

-- Flags the client may know about, as player attributes (P4-M3).
local function publishFlags(player: Player, profile: ProfileSchema.Profile)
	player:SetAttribute("TutorialDone", profile.Flags[TUTORIAL_FLAG] == true)
end

local function nextNumber(): number
	return random:NextNumber()
end

-- Server only: gives one player their reward for a cleared run, exactly once per runId.
-- Returns the status and, when granted, what was given.
function RewardService:GrantRunRewards(
	player: Player,
	runId: string,
	dungeonId: string,
	rule: string?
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
	-- P5-M5: a special rule's material bonus (Frenzy).
	local ruleDef = if type(rule) == "string" then DungeonConfig.SpecialRules[rule] else nil
	local bonusRule: string? = nil
	if ruleDef and ruleDef.MaterialBonus > 0 then
		reward = { Materials = RewardRules.withBonus(reward.Materials, ruleDef.MaterialBonus), Item = reward.Item }
		bonusRule = rule
	end
	local bagFull = false
	local itemType = reward.Item
	if itemType and not InventoryService:GrantItem(player, itemType) then
		bagFull = true
		reward = RewardRules.replaceItem(reward, loot)
	end
	local added = InventoryService:GrantMaterials(player, reward.Materials) or {}

	-- P4-M3: the first-clear Core. The flag is set only if the Core was really added (a full
	-- Core list keeps it for a later clear).
	local coreType, flag = RewardRules.firstClearCore(loot :: any, profile.Flags)
	local coreGiven: string? = nil
	if coreType and flag and InventoryService:GrantCore(player, coreType) then
		profile.Flags[flag] = true
		coreGiven = coreType
		print(`[VOIDRA][Reward] {player.Name}: first clear of {dungeonId}, flag {flag} set`)
		publishFlags(player, profile)
		PlayerDataService:SaveSoon(player)
	end

	local dungeon = DungeonConfig.Dungeons[dungeonId]

	-- P6-M5: the Class Trial's first clear unlocks its class. UnlockClass does not yield, so
	-- the class and the flag change together (UnlockClass saves soon after).
	local unlocksClass = if dungeon then dungeon.UnlocksClass else nil
	local classUnlocked: string? = nil
	if unlocksClass then
		local trialFlag = ClassRules.trialFlag(unlocksClass)
		if not profile.Flags[trialFlag] then
			local status = ClassService:UnlockClass(player, unlocksClass, `Trial:{dungeonId}`)
			if status == "Unlocked" or status == "Already" then
				profile.Flags[trialFlag] = true
				print(`[VOIDRA][Reward] {player.Name}: first clear of {dungeonId}, flag {trialFlag} set`)
				PlayerDataService:SaveSoon(player)
				if status == "Unlocked" then
					classUnlocked = unlocksClass
				end
			end
		end
	end

	-- P4-M5: a trial promotes. RankService refuses anything but the very next rank (and saves
	-- soon after a promotion).
	local promotesTo = if dungeon then dungeon.PromotesTo else nil
	local promoted: string? = nil
	if promotesTo and RankService:Promote(player, promotesTo, `Trial:{dungeonId}`) == "Promoted" then
		promoted = promotesTo
	end

	print(
		`[VOIDRA][Reward] {player.Name} got {RewardRules.describe(reward, catalog)}`
			.. `{if bagFull then " (bag full: materials instead of an item)" else ""}`
			.. `{if coreGiven then " and " .. CoreConfig.Cores[coreGiven].DisplayName else ""}`
			.. `{if bonusRule then ` ({bonusRule} bonus)` else ""}`
			.. `{if classUnlocked then ` and the {classUnlocked} class` else ""}`
	)
	stateSync:FireClient(player, "Rewards", {
		Materials = added,
		Item = reward.Item,
		BagFull = bagFull,
		Core = coreGiven,
		Promoted = promoted,
		Rule = bonusRule, -- P5-M5
		Class = classUnlocked, -- P6-M5
	})
	return "Granted", reward
end

-- Server-only test tool (no remote reaches it): clears the tutorial flag and removes the
-- tutorial's Cores, so the first clear can be tested again. Returns false before load.
function RewardService:ResetTutorial(player: Player): boolean
	local profile = PlayerDataService:GetProfile(player)
	local firstClear = (LootConfig.Runs :: any).Tutorial and (LootConfig.Runs :: any).Tutorial.FirstClear
	if not profile or not firstClear then
		return false
	end
	local kept = {}
	for _, core in profile.Cores do
		if core.Type ~= firstClear.Core then
			table.insert(kept, core)
		elseif profile.SocketedCore == core.Id then
			profile.SocketedCore = nil
		end
	end
	local removed = #profile.Cores - #kept
	profile.Cores = kept
	profile.Flags[firstClear.Flag] = nil
	print(`[VOIDRA][Reward] {player.Name}: tutorial reset (test), {removed} Core(s) removed`)
	publishFlags(player, profile)
	InventoryService:Resync(player)
	return true
end

-- Server-only test tool (no remote reaches it), P6-M5: clears every Class Trial flag, so the
-- first clear can be tested again. The class stays unlocked (ClassService:ResetClasses locks
-- it). Returns false before load.
function RewardService:ResetClassTrial(player: Player): boolean
	local profile = PlayerDataService:GetProfile(player)
	if not profile then
		return false
	end
	local removed = 0
	for _, dungeon in DungeonConfig.Dungeons do
		local class = dungeon.UnlocksClass
		if class and profile.Flags[ClassRules.trialFlag(class)] then
			profile.Flags[ClassRules.trialFlag(class)] = nil
			removed += 1
		end
	end
	print(`[VOIDRA][Reward] {player.Name}: Class Trial reset (test), {removed} flag(s) removed`)
	return true
end

local function onRunCleared(sessionId: string, runId: string, dungeonId: string, players: { Player })
	-- P5-M5: the run's special rule, read once for everyone in it.
	local rule = DungeonService:GetRunRule(sessionId)
	for _, player in players do
		-- One player's problem must not stop the others' rewards (or the run).
		local ok, err = pcall(RewardService.GrantRunRewards, RewardService, player, runId, dungeonId, rule)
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
	for _, problem in RewardRules.checkLoot(LootConfig.Runs :: any, catalog, CoreConfig.Cores) do
		warn(`[VOIDRA][Reward] LootConfig: {problem}`)
	end
	for dungeonId in DungeonConfig.Dungeons do
		if not LootConfig.Runs[dungeonId] then
			warn(`[VOIDRA][Reward] LootConfig: no loot table for dungeon {dungeonId}`)
		end
	end
	-- P4-M5: a trial must promote to a real rank.
	local rankIds = {}
	for _, rank in RankConfig.Hunter do
		table.insert(rankIds, rank.Id)
	end
	for _, problem in DungeonRules.checkPromotions(DungeonConfig.Dungeons :: any, rankIds) do
		warn(`[VOIDRA][Reward] DungeonConfig: {problem}`)
	end
	-- P6-M5: a Class Trial must unlock a real class.
	for _, problem in
		DungeonRules.checkClassUnlocks(DungeonConfig.Dungeons :: any, ClassConfig.Classes, ClassConfig.Base)
	do
		warn(`[VOIDRA][Reward] DungeonConfig: {problem}`)
	end
	DungeonService.RunCleared:Connect(onRunCleared)
	PlayerDataService.ProfileLoaded:Connect(publishFlags)
	-- Profiles that finished loading before this Start ran.
	for _, player in Players:GetPlayers() do
		local profile = PlayerDataService:GetProfile(player)
		if profile then
			publishFlags(player, profile)
		end
	end
end

return RewardService
