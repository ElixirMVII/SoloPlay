--!strict
--[[
	RankService (server)
	Roblox path: ServerScriptService.Services.RankService (ModuleScript)
	File:        src/server/Services/RankService.luau

	Hunter rank (GDD §6.4, §29, P4-M2): Zero → F → E → … → Absolute Zero, separate from Level.

	  - The rank lives in the player's profile (HunterRank, profile version 3), so it is saved
	    with it. When the profile loads, a rank the config (RankConfig.Hunter) does not know is
	    repaired to Rank Zero and logged.
	  - The server copies it to the "HunterRank" player attribute (a rank id such as "Zero" or
	    "F"); the HUD and the character screen show its display name. A client that changes its
	    copy changes nothing here.
	  - Promote moves a player up exactly one rank. A trial calls it (P4-M5: clearing the F Rank
	    trial, through RewardService). It refuses anything else, so the same promotion can
	    never happen twice. The player is told with PlayerStateSync("RankUp", { Rank }), and
	    the profile is saved soon after (PlayerDataService:SaveSoon), not only at the next
	    autosave.
	  - No remote reaches this service: a client cannot ask for a rank.

	Server-only test tools (Command Bar, docs/tests/P4-M2.md):
	  RankService:Promote(player, "F", "test")  → "Promoted" (or why not)
	  RankService:ResetRank(player)             → back to Rank Zero
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local RankConfig = require(ReplicatedStorage.Shared.Config.RankConfig)
local RankRules = require(ReplicatedStorage.Shared.Progression.RankRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local ProfileSchema = require(ServerScriptService.ServerModules.ProfileSchema)
local PlayerDataService = require(script.Parent.PlayerDataService)

export type PromoteStatus = "Promoted" | "NotLoaded" | RankRules.PromotionCheck

type Profile = ProfileSchema.Profile

local ranks: { RankRules.Rank } = RankConfig.Hunter :: any
local stateSync: RemoteEvent

local rankChanged: Signal.Signal<Player, string, string> = Signal.new()

local RankService = {}

-- Fires after a player's rank changed: (player, newRank, oldRank). QuestService (P4-M7) and
-- trial rewards can listen.
RankService.RankChanged = rankChanged

local function publish(player: Player, profile: Profile)
	player:SetAttribute("HunterRank", profile.HunterRank)
end

local function onProfileLoaded(player: Player, profile: Profile)
	local rank, repaired = RankRules.repair(ranks, profile.HunterRank)
	if repaired then
		warn(`[VOIDRA][Rank] {player.Name}: unknown saved rank "{profile.HunterRank}"; now {rank}`)
		profile.HunterRank = rank
	end
	publish(player, profile)
end

-- The player's rank id ("Zero", "F", …), or nil before their data has loaded.
function RankService:GetRank(player: Player): string?
	local profile = PlayerDataService:GetProfile(player)
	return if profile then profile.HunterRank else nil
end

-- Server only: promotes a player to `target`, which must be the very next rank.
-- `reason` is for the log (for example "Trial:F"). Returns what happened.
function RankService:Promote(player: Player, target: string, reason: string): PromoteStatus
	local profile = PlayerDataService:GetProfile(player)
	if not profile then
		warn(`[VOIDRA][Rank] {player.Name} not promoted to {target} ({reason}): data not loaded`)
		return "NotLoaded"
	end
	local check = RankRules.checkPromotion(ranks, profile.HunterRank, target)
	if check ~= "Ok" then
		warn(`[VOIDRA][Rank] {player.Name} not promoted to {target} ({reason}): {check}`)
		return check
	end
	local old = profile.HunterRank
	profile.HunterRank = target
	print(`[VOIDRA][Rank] {player.Name} promoted from {old} to {target} ({reason})`)
	publish(player, profile)
	stateSync:FireClient(player, "RankUp", { Rank = target })
	rankChanged:Fire(player, target, old)
	PlayerDataService:SaveSoon(player)
	return "Promoted"
end

-- Server-only test tool: puts the player back to the first rank. Returns false before load.
function RankService:ResetRank(player: Player): boolean
	local profile = PlayerDataService:GetProfile(player)
	if not profile then
		return false
	end
	local old = profile.HunterRank
	profile.HunterRank = ranks[1].Id
	print(`[VOIDRA][Rank] {player.Name} reset from {old} to {profile.HunterRank} (test)`)
	publish(player, profile)
	if old ~= profile.HunterRank then
		rankChanged:Fire(player, profile.HunterRank, old)
	end
	return true
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function RankService:Init()
	stateSync = Remotes.get("PlayerStateSync")
end

-- Runs once after every service has finished Init(). Connect events and start loops here.
function RankService:Start()
	for _, problem in RankRules.checkConfig(ranks) do
		warn(`[VOIDRA][Rank] RankConfig.Hunter: {problem}`)
	end
	PlayerDataService.ProfileLoaded:Connect(onProfileLoaded)
	-- Profiles that finished loading before this Start ran.
	for _, player in Players:GetPlayers() do
		local profile = PlayerDataService:GetProfile(player)
		if profile then
			onProfileLoaded(player, profile)
		end
	end
end

return RankService
