--!strict
-- Unit tests for src/shared/Progression/RankRules.luau. Run: lune run tests/RankRules.spec.luau

local Harness = require("./Harness")
local RankRules = require("../src/shared/Progression/RankRules")
local RankConfig = require("../src/shared/Config/RankConfig")
local ProfileSchema = require("../src/server/ServerModules/ProfileSchema")

local test, equal = Harness.test, Harness.equal

local RANKS: { RankRules.Rank } = RankConfig.Hunter :: any

print("RankRules")

test("the rank list is valid and new players start at its first rank", function()
	equal(#RankRules.checkConfig(RANKS), 0, "problems")
	equal(RANKS[1].Id, ProfileSchema.STARTING_HUNTER_RANK, "first rank")
	equal(ProfileSchema.new(0).HunterRank, RANKS[1].Id, "new profile")
	equal(RANKS[#RANKS].Id, "AbsoluteZero", "last rank")
end)

test("ranks go up one at a time", function()
	equal(RankRules.checkPromotion(RANKS, "Zero", "F"), "Ok", "Zero to F")
	equal(RankRules.checkPromotion(RANKS, "F", "E"), "Ok", "F to E")
	equal(RankRules.checkPromotion(RANKS, "Zero", "E"), "NotNext", "skipping F")
	equal(RankRules.checkPromotion(RANKS, "F", "F"), "AlreadyThere", "same rank")
	equal(RankRules.checkPromotion(RANKS, "E", "F"), "AlreadyThere", "a lower rank")
	equal(RankRules.checkPromotion(RANKS, "Zero", "G"), "UnknownRank", "unknown target")
	equal(RankRules.checkPromotion(RANKS, "Zero", 5), "UnknownRank", "not text")
	equal(RankRules.checkPromotion(RANKS, "SSS", "AbsoluteZero"), "Ok", "the last step")
end)

test("next rank, and nothing after the top", function()
	equal(RankRules.nextRank(RANKS, "Zero"), "F")
	equal(RankRules.nextRank(RANKS, "SSS"), "AbsoluteZero")
	equal(RankRules.nextRank(RANKS, "AbsoluteZero"), nil, "top")
	equal(RankRules.nextRank(RANKS, "G"), nil, "unknown")
end)

test("unknown saved ranks are repaired to the first rank", function()
	local rank, repaired = RankRules.repair(RANKS, "F")
	equal(rank, "F")
	equal(repaired, false)
	rank, repaired = RankRules.repair(RANKS, "Legend")
	equal(rank, "Zero")
	equal(repaired, true)
	rank, repaired = RankRules.repair(RANKS, nil)
	equal(rank, "Zero", "nil")
	equal(repaired, true)
end)

test("display names", function()
	equal(RankRules.displayName(RANKS, "Zero"), "Rank Zero")
	equal(RankRules.displayName(RANKS, "F"), "F Rank")
	equal(RankRules.displayName(RANKS, "Unknown"), "Unknown", "unknown shows its id")
end)

test("a broken rank list is reported", function()
	local broken: { RankRules.Rank } = {
		{ Id = "Zero", DisplayName = "Rank Zero" },
		{ Id = "Zero", DisplayName = "Again" },
		{ Id = "", DisplayName = "" },
	}
	equal(#RankRules.checkConfig(broken), 3, "twice, no Id, no DisplayName")
	equal(#RankRules.checkConfig({}), 1, "empty")
end)

Harness.finish("RankRules")
