--!strict
-- Unit tests for src/shared/Quest/QuestRules.luau. Run: lune run tests/QuestRules.spec.luau

local Harness = require("./Harness")
local QuestRules = require("../src/shared/Quest/QuestRules")
local QuestConfig = require("../src/shared/Config/QuestConfig")
local RankConfig = require("../src/shared/Config/RankConfig")
local ItemConfig = require("../src/shared/Config/ItemConfig")

local test, equal = Harness.test, Harness.equal

local QUESTS: { QuestRules.Quest } = QuestConfig.Main :: any

local RANK_INDEX: { [string]: number } = {}
local RANK_IDS: { string } = {}
for index, rank in RankConfig.Hunter do
	RANK_INDEX[rank.Id] = index
	table.insert(RANK_IDS, rank.Id)
end

-- Facts for a player; override only what a test needs.
local function facts(flags: { [string]: boolean }?, socketed: boolean?, rank: string?): QuestRules.Facts
	return {
		Flags = flags or {},
		CoreSocketed = socketed == true,
		RankIndex = RANK_INDEX[rank or "Zero"],
		RankIndexOf = RANK_INDEX,
	}
end

local function has(list: { string }, value: string): boolean
	return table.find(list, value) ~= nil
end

print("QuestRules")

test("the real quest config has no problems, and three quests in the planned order", function()
	local problems =
		QuestRules.checkConfig(QUESTS, RANK_IDS, RankConfig.Gates, ItemConfig.Materials, QuestConfig.MaxTextLength)
	equal(#problems, 0, table.concat(problems, "; "))
	equal(#QUESTS, 3, "three main quests")
	equal(QUESTS[1].Steps[1].Flag, "TutorialDone", "the tutorial flag RewardService sets")
	equal(QUESTS[1].Steps[2].Kind, "CoreSocketed", "then socket the Core")
	equal(QUESTS[2].Steps[1].Rank, "F", "then the F Rank trial")
	equal(QUESTS[3].Steps[1].Rank, "D", "then a D Rank Gate")
end)

test("a new player is on the first step of the first quest", function()
	local result = QuestRules.advance(QUESTS, facts())
	equal(result.Current, "FirstSteps", "quest")
	equal(result.Step, 1, "step")
	equal(#result.NewFlags, 0, "no flags")
	equal(#result.Completed, 0, "nothing completed")
end)

test("after the tutorial the next step is to socket the Core", function()
	local result = QuestRules.advance(QUESTS, facts({ TutorialDone = true }))
	equal(result.Current, "FirstSteps", "quest")
	equal(result.Step, 2, "step")
	equal(has(result.NewFlags, "QuestStep:ClearTutorial"), true, "step flag")
	equal(#result.Completed, 0, "not done yet")
end)

test("socketing the Core finishes the first quest once, then the trial is next", function()
	local flags = { TutorialDone = true }
	local result = QuestRules.advance(QUESTS, facts(flags, true))
	equal(#result.Completed, 1, "one quest")
	equal(result.Completed[1], "FirstSteps", "the first quest")
	equal(has(result.NewFlags, "QuestDone:FirstSteps"), true, "done flag")
	equal(result.Current, "ProveYourself", "next quest")
	equal(result.Step, 1, "its first step")

	-- The server sets the new flags; the same facts again complete nothing.
	for _, flag in result.NewFlags do
		flags[flag] = true
	end
	local again = QuestRules.advance(QUESTS, facts(flags, true))
	equal(#again.Completed, 0, "never completed twice")
	equal(#again.NewFlags, 0, "nothing new")
	equal(again.Current, "ProveYourself", "still the trial")
end)

test("a step met once stays done (taking the Core out does not undo it)", function()
	local flags = { TutorialDone = true, ["QuestStep:ClearTutorial"] = true, ["QuestStep:SocketCore"] = true }
	local result = QuestRules.advance(QUESTS, facts(flags, false))
	equal(result.Completed[1], "FirstSteps", "the quest still finishes")
end)

test("steps go in order: a later condition does not count before the earlier step", function()
	-- Socketed but the tutorial flag is missing (not possible in play, but the order holds).
	local result = QuestRules.advance(QUESTS, facts({}, true))
	equal(result.Step, 1, "still the tutorial step")
	equal(#result.NewFlags, 0, "the socket step is not marked early")
end)

test("a higher Hunter rank counts for the F Rank step", function()
	local flags = { ["QuestDone:FirstSteps"] = true }
	equal(QuestRules.advance(QUESTS, facts(flags, false, "Zero")).Current, "ProveYourself", "Zero")
	local promoted = QuestRules.advance(QUESTS, facts(flags, false, "F"))
	equal(promoted.Completed[1], "ProveYourself", "F")
	equal(promoted.Current, "IntoTheGate", "then the D Gate")
	equal(QuestRules.advance(QUESTS, facts(flags, false, "D")).Completed[1], "ProveYourself", "D")
end)

test("a D Gate cleared earlier counts as soon as its quest comes up", function()
	local flags = { TutorialDone = true, ["ClearedGate:D"] = true }
	local result = QuestRules.advance(QUESTS, facts(flags, true, "F"))
	equal(#result.Completed, 3, "all three at once, in order")
	equal(result.Completed[1], "FirstSteps", "first")
	equal(result.Completed[3], "IntoTheGate", "last")
	equal(result.Current, nil, "nothing left")
	equal(result.Step, 0, "no step")
end)

test("other Gate ranks do not count for the D Gate step", function()
	local flags = { ["QuestDone:FirstSteps"] = true, ["QuestDone:ProveYourself"] = true }
	flags["ClearedGate:F"] = true
	flags["ClearedGate:Unranked"] = true
	equal(QuestRules.advance(QUESTS, facts(flags)).Current, "IntoTheGate", "still waiting for D")
end)

test("advance never changes the facts it is given", function()
	local flags = { TutorialDone = true }
	QuestRules.advance(QUESTS, facts(flags, true, "F"))
	local count = 0
	for _ in flags do
		count += 1
	end
	equal(count, 1, "flags untouched")
end)

test("find and describeReward", function()
	equal(QuestRules.find(QUESTS, "IntoTheGate") == QUESTS[3], true, "found")
	equal(QuestRules.find(QUESTS, "Nope"), nil, "unknown")
	equal(QuestRules.find(QUESTS, 5), nil, "not a string")
	local names = { MagicStone = "Magic Stone", MonsterRemains = "Monster Remains" }
	local order = { "MagicStone", "MonsterRemains" }
	equal(
		QuestRules.describeReward({ Exp = 150, Materials = { MonsterRemains = 2, MagicStone = 4 } }, names, order),
		"+150 EXP, 4 Magic Stone, 2 Monster Remains",
		"listed order"
	)
	equal(QuestRules.describeReward({ Exp = 0, Materials = { Odd = 1 } }, names, order), "1 Odd", "unknown name")
	equal(QuestRules.describeReward({ Exp = 60 }, names, order), "+60 EXP", "EXP only")
end)

test("checkConfig finds broken quests", function()
	local bad: { any } = {
		{ Id = "A", Title = "", Steps = {}, Reward = { Exp = -1 } },
		{
			Id = "A",
			Title = "Twice",
			Steps = {
				{ Id = "S", Text = "x", Kind = "Flag" },
				{ Id = "S", Text = string.rep("y", 100), Kind = "Teleport" },
				{ Id = "R", Text = "r", Kind = "RankAtLeast", Rank = "Z" },
				{ Id = "G", Text = "g", Kind = "ClearedGate", Rank = "Q" },
			},
			Reward = { Exp = 10, Materials = { Gold = 1, MagicStone = 0 } },
		},
	}
	local problems = QuestRules.checkConfig(bad, RANK_IDS, RankConfig.Gates, ItemConfig.Materials, 64)
	local text = table.concat(problems, "; ")
	for _, fragment in
		{
			"A title has no text",
			"A has no steps",
			"reward Exp must be",
			"quest Id A is used twice",
			"needs a Flag",
			"step Id S is used twice",
			"longer than 64",
			"unknown Kind Teleport",
			"unknown Hunter rank Z",
			"unknown Gate rank Q",
			"unknown material Gold",
			"MagicStone must be a whole number, 1 or more",
		}
	do
		equal(string.find(text, fragment, 1, true) ~= nil, true, fragment)
	end
end)

Harness.finish("QuestRules")
