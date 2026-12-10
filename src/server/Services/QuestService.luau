--!strict
--[[
	QuestService (server)
	Roblox path: ServerScriptService.Services.QuestService (ModuleScript)
	File:        src/server/Services/QuestService.luau

	Main quests (GDD §29, P4-M7; the list is in Shared.Config.QuestConfig).

	  - Every step is checked here, from the player's saved data: a profile flag (the tutorial;
	    P6-M5 the Class Trial), the socketed Core, the Hunter rank, a cleared Gate of a rank, or
	    (P6-M5) the level. The client sends nothing: no remote reaches this service, so
	    progress and rewards cannot be asked for.
	  - The check (Shared.Quest.QuestRules.advance) runs when the profile loads and whenever
	    something a step depends on changes: a run is cleared (DungeonService.RunCleared; the
	    run's Gate rank is remembered as the flag "ClearedGate:<rank>"), the rank changes
	    (RankService.RankChanged), or the server sets the "Core" or "TutorialDone" attribute,
	    or (P6-M5) the "Level" attribute. A level change is checked a moment later
	    (task.defer), because a quest's own EXP reward can change the level while a check
	    is still applying its result.
	  - Exactly once: a finished quest's "QuestDone:<Id>" flag and its reward (EXP and
	    materials) change the profile in the same step, with nothing in between that yields.
	    advance() never completes a quest whose flag is set, so the reward cannot repeat.
	    Flags are never removed in play. The profile is saved soon after (SaveSoon).
	  - The client reads two player attributes: "Quest" (the current quest's Id, "" when every
	    main quest is done) and "QuestStep" (the index of its current step), and gets
	    PlayerStateSync("QuestComplete", { Quest, Exp, Materials }) when one is finished.

	Server-only test tools (Command Bar, docs/tests/P4-M7.md):
	  QuestService:GetState(player) → questId?, step   (nil before load; "" when all done)
	  QuestService:ResetQuests(player) → boolean
	    Clears every quest flag and the "ClearedGate" flags, then checks again. Quests whose
	    conditions still hold are finished again at once and give their reward again (a test
	    tool only: use RankService:ResetRank and RewardService:ResetTutorial first for a new
	    hunter).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local DungeonConfig = require(ReplicatedStorage.Shared.Config.DungeonConfig)
local ItemConfig = require(ReplicatedStorage.Shared.Config.ItemConfig)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local QuestConfig = require(ReplicatedStorage.Shared.Config.QuestConfig)
local RankConfig = require(ReplicatedStorage.Shared.Config.RankConfig)
local QuestRules = require(ReplicatedStorage.Shared.Quest.QuestRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local ProfileSchema = require(ServerScriptService.ServerModules.ProfileSchema)
local DungeonService = require(script.Parent.DungeonService)
local InventoryService = require(script.Parent.InventoryService)
local PlayerDataService = require(script.Parent.PlayerDataService)
local ProgressionService = require(script.Parent.ProgressionService)
local RankService = require(script.Parent.RankService)

type Profile = ProfileSchema.Profile

-- Profile flags this service owns (ResetQuests clears them).
local OWN_FLAG_PREFIXES = { "QuestStep:", "QuestDone:", "ClearedGate:" }

local quests: { QuestRules.Quest } = QuestConfig.Main :: any
local rankIndexOf: { [string]: number } = {}
for index, rank in RankConfig.Hunter do
	rankIndexOf[rank.Id] = index
end
local materialNames: { [string]: string } = {}
for materialType, material in ItemConfig.Materials do
	materialNames[materialType] = material.DisplayName
end

local stateSync: RemoteEvent

local QuestService = {}

local function factsOf(profile: Profile): QuestRules.Facts
	return {
		Flags = profile.Flags,
		CoreSocketed = profile.SocketedCore ~= nil,
		RankIndex = rankIndexOf[profile.HunterRank] or 1,
		RankIndexOf = rankIndexOf,
		Level = profile.Level, -- P6-M5
	}
end

-- Gives one finished quest's reward. The caller has just set its "QuestDone" flag.
local function giveReward(player: Player, questId: string): { [string]: number }?
	local quest = QuestRules.find(quests, questId) :: QuestRules.Quest
	local reward = quest.Reward
	if reward.Exp > 0 then
		ProgressionService:GrantExp(player, reward.Exp, `Quest:{questId}`)
	end
	local added: { [string]: number }? = nil
	if reward.Materials and next(reward.Materials) then
		added = InventoryService:GrantMaterials(player, reward.Materials :: any)
	end
	print(
		`[VOIDRA][Quest] {player.Name} finished "{quest.Title}": `
			.. QuestRules.describeReward(reward, materialNames, ItemConfig.MaterialOrder)
	)
	return added
end

-- Checks the player's quests and applies what changed (see the header).
local function evaluate(player: Player)
	local profile = PlayerDataService:GetProfile(player)
	if not profile then
		return
	end
	local result = QuestRules.advance(quests, factsOf(profile))

	-- From here to the attributes nothing yields: flags and rewards change together.
	for _, flag in result.NewFlags do
		profile.Flags[flag] = true
	end
	local finished: { { Quest: string, Materials: { [string]: number }? } } = {}
	for _, questId in result.Completed do
		table.insert(finished, { Quest = questId, Materials = giveReward(player, questId) })
	end
	player:SetAttribute("Quest", result.Current or "")
	player:SetAttribute("QuestStep", result.Step)

	for _, done in finished do
		local quest = QuestRules.find(quests, done.Quest) :: QuestRules.Quest
		stateSync:FireClient(player, "QuestComplete", {
			Quest = done.Quest,
			Exp = quest.Reward.Exp,
			Materials = done.Materials or {},
		})
	end
	if #result.NewFlags > 0 then
		PlayerDataService:SaveSoon(player)
	end
end

local function safeEvaluate(player: Player)
	local ok, err = pcall(evaluate, player)
	if not ok then
		warn(`[VOIDRA][Quest] Quest check for {player.Name} failed: {err}`)
	end
end

local function onRunCleared(_sessionId: string, _runId: string, dungeonId: string, players: { Player })
	local dungeon = DungeonConfig.Dungeons[dungeonId]
	if not dungeon then
		return
	end
	local flag = QuestRules.clearedFlag(dungeon.Rank)
	for _, player in players do
		local profile = PlayerDataService:GetProfile(player)
		if profile and player.Parent == Players then
			profile.Flags[flag] = true
			safeEvaluate(player)
		end
	end
end

local function watchPlayer(player: Player)
	-- The server sets these; a client cannot change them on the server.
	player:GetAttributeChangedSignal("Core"):Connect(function()
		safeEvaluate(player)
	end)
	player:GetAttributeChangedSignal("TutorialDone"):Connect(function()
		safeEvaluate(player)
	end)
	-- P6-M5: deferred, so a level-up from a quest reward is checked after that check is done.
	player:GetAttributeChangedSignal("Level"):Connect(function()
		task.defer(safeEvaluate, player)
	end)
end

-- Server-only test tool: the current quest's Id ("" when all are done) and step, or nil
-- before the player's data has loaded.
function QuestService:GetState(player: Player): (string?, number)
	if not PlayerDataService:GetProfile(player) then
		return nil, 0
	end
	local quest = player:GetAttribute("Quest")
	local step = player:GetAttribute("QuestStep")
	return if type(quest) == "string" then quest else nil, if type(step) == "number" then step else 0
end

-- Server-only test tool (no remote reaches it). See the header. Returns false before load.
function QuestService:ResetQuests(player: Player): boolean
	local profile = PlayerDataService:GetProfile(player)
	if not profile then
		return false
	end
	local removed = 0
	for flag in table.clone(profile.Flags) do
		for _, prefix in OWN_FLAG_PREFIXES do
			if string.sub(flag, 1, #prefix) == prefix then
				profile.Flags[flag] = nil
				removed += 1
				break
			end
		end
	end
	print(`[VOIDRA][Quest] {player.Name}: quests reset (test), {removed} flag(s) removed`)
	safeEvaluate(player)
	return true
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function QuestService:Init()
	stateSync = Remotes.get("PlayerStateSync")
end

-- Runs once after every service has finished Init(). Connect events and start loops here.
function QuestService:Start()
	local hunterIds: { string } = {}
	for _, rank in RankConfig.Hunter do
		table.insert(hunterIds, rank.Id)
	end
	for _, problem in
		QuestRules.checkConfig(
			quests,
			hunterIds,
			RankConfig.Gates,
			ItemConfig.Materials,
			QuestConfig.MaxTextLength,
			ProgressionConfig.MaxLevel
		)
	do
		warn(`[VOIDRA][Quest] QuestConfig: {problem}`)
	end

	-- Connected after RewardService (listed above in Bootstrap), so the tutorial flag and a
	-- trial's promotion are already in the profile when this runs.
	DungeonService.RunCleared:Connect(onRunCleared)
	RankService.RankChanged:Connect(function(player: Player)
		safeEvaluate(player)
	end)
	PlayerDataService.ProfileLoaded:Connect(function(player: Player)
		safeEvaluate(player)
	end)
	Players.PlayerAdded:Connect(watchPlayer)
	-- Players who joined, or whose profiles loaded, before this Start ran.
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
		safeEvaluate(player)
	end
	print(`[VOIDRA][Quest] {#quests} main quest(s) ready`)
end

return QuestService
