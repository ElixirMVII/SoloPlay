--!strict
-- Unit tests for src/shared/Quest/QuestRules.luau. Run: lune run tests/QuestRules.spec.luau

local Harness = require("./Harness")
local QuestRules = require("../src/shared/Quest/QuestRules")
local QuestConfig = require("../src/shared/Config/QuestConfig")
local RankConfig = require("../src/shared/Config/RankConfig")
local ItemConfig = require("../src/shared/Config/ItemConfig")
local ProgressionConfig = require("../src/shared/Config/ProgressionConfig")
local ClassConfig = require("../src/shared/Config/ClassConfig")
local ClassRules = require("../src/shared/Progression/ClassRules")

local test, equal = Harness.test, Harness.equal

local QUESTS: { QuestRules.Quest } = QuestConfig.Main :: any

local RANK_INDEX: { [string]: number } = {}
local RANK_IDS: { string } = {}
for index, rank in RankConfig.Hunter do
	RANK_INDEX[rank.Id] = index
	table.insert(RANK_IDS, rank.Id)
end

-- Facts for a player; override only what a test needs.
local function facts(flags: { [string]: boolean }?, socketed: boolean?, rank: string?, level: number?): QuestRules.Facts
	return {
		Flags = flags or {},
		CoreSocketed = socketed == true,
		RankIndex = RANK_INDEX[rank or "Zero"],
		RankIndexOf = RANK_INDEX,
		Level = level or 1,
	}
end

local function has(list: { string }, value: string): boolean
	return table.find(list, value) ~= nil
end

print("QuestRules")

test("the real quest config has no problems, and five quests in the planned order", function()
	local problems = QuestRules.checkConfig(
		QUESTS,
		RANK_IDS,
		RankConfig.Gates,
		ItemConfig.Materials,
		QuestConfig.MaxTextLength,
		ProgressionConfig.MaxLevel
	)
	equal(#problems, 0, table.concat(problems, "; "))
	equal(#QUESTS, 5, "five main quests (P6-M9)")
	equal(QUESTS[1].Steps[1].Flag, "TutorialDone", "the tutorial flag RewardService sets")
	equal(QUESTS[1].Steps[2].Kind, "CoreSocketed", "then socket the Core")
	equal(QUESTS[2].Steps[1].Rank, "F", "then the F Rank trial")
	equal(QUESTS[3].Steps[1].Rank, "D", "then a D Rank Gate")
	equal(QUESTS[4].Id, "ClassTrial", "then the Class Trial")
	equal(QUESTS[5].Steps[1].Rank, "C", "then the C Rank Gate")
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
	equal(result.Current, "ClassTrial", "then the Class Trial (P6-M5)")
	equal(result.Step, 1, "its level step")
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

print("Main quest 4 (P6-M5)")

local FIRST_THREE = {
	["QuestDone:FirstSteps"] = true,
	["QuestDone:ProveYourself"] = true,
	["QuestDone:IntoTheGate"] = true,
}

test("quest 4 asks for level 8 first, then the Class Trial", function()
	local quest = QUESTS[4]
	equal(quest.Steps[1].Kind, "LevelAtLeast", "a level step")
	equal(quest.Steps[1].Level, 8, "level 8 (GDD §17.9)")
	equal(quest.Steps[2].Kind, "Flag", "then a flag")
	equal(quest.Steps[2].Flag, ClassRules.trialFlag("Duelist"), "the flag RewardService sets on the first clear")
	equal(ClassConfig.Classes.Duelist ~= nil, true, "the Duelist is a class")
	equal(quest.Reward.Exp > QUESTS[3].Reward.Exp, true, "a bigger reward than quest 3")
end)

test("below level 8 the tracker waits on the level step", function()
	local result = QuestRules.advance(QUESTS, facts(table.clone(FIRST_THREE), true, "F", 7))
	equal(result.Current, "ClassTrial", "quest")
	equal(result.Step, 1, "level step")
	equal(#result.NewFlags, 0, "nothing new")
end)

test("at level 8 the level step is done and the Class Trial is next", function()
	local result = QuestRules.advance(QUESTS, facts(table.clone(FIRST_THREE), true, "F", 8))
	equal(result.Step, 2, "trial step")
	equal(has(result.NewFlags, "QuestStep:ReachLevel8"), true, "level step flag")
	equal(#result.Completed, 0, "not done yet")
	equal(QuestRules.advance(QUESTS, facts(table.clone(FIRST_THREE), true, "F", 20)).Step, 2, "level 20 too")
end)

test("the Class Trial flag finishes quest 4 once", function()
	local flags = table.clone(FIRST_THREE)
	flags[ClassRules.trialFlag("Duelist")] = true
	local result = QuestRules.advance(QUESTS, facts(flags, true, "F", 9))
	equal(#result.Completed, 1, "one quest")
	equal(result.Completed[1], "ClassTrial", "quest 4")
	equal(result.Current, "IntoTheRift", "quest 5 is next (P6-M9)")
	for _, flag in result.NewFlags do
		flags[flag] = true
	end
	equal(#QuestRules.advance(QUESTS, facts(flags, true, "F", 9)).Completed, 0, "never twice")
end)

test("the trial flag alone does not skip the level step", function()
	local flags = table.clone(FIRST_THREE)
	flags[ClassRules.trialFlag("Duelist")] = true
	local result = QuestRules.advance(QUESTS, facts(flags, true, "F", 5))
	equal(result.Step, 1, "still the level step")
	equal(#result.Completed, 0, "not done")
end)

print("Main quest 5 (P6-M9)")

local FIRST_FOUR = table.clone(FIRST_THREE)
FIRST_FOUR["QuestDone:ClassTrial"] = true

test("quest 5 asks for a C Rank Gate clear and gives Rift Crystal", function()
	local quest = QUESTS[5]
	equal(quest.Id, "IntoTheRift", "id")
	equal(#quest.Steps, 1, "one step")
	equal(quest.Steps[1].Kind, "ClearedGate", "a Gate clear")
	equal(RankConfig.Gates.C ~= nil, true, "C is a Gate rank")
	equal((quest.Reward.Materials :: any).RiftCrystal > 0, true, "Rift Crystal reward")
	equal(quest.Reward.Exp > QUESTS[4].Reward.Exp, true, "a bigger reward than quest 4")
end)

test("a D clear does not count for quest 5; a C clear finishes it once", function()
	local flags = table.clone(FIRST_FOUR)
	flags["ClearedGate:D"] = true
	local waiting = QuestRules.advance(QUESTS, facts(flags, true, "F", 14))
	equal(waiting.Current, "IntoTheRift", "quest 5")
	equal(#waiting.Completed, 0, "not done")
	flags["ClearedGate:C"] = true
	local result = QuestRules.advance(QUESTS, facts(flags, true, "F", 14))
	equal(result.Completed[1], "IntoTheRift", "done")
	equal(result.Current, nil, "nothing left")
	for _, flag in result.NewFlags do
		flags[flag] = true
	end
	equal(#QuestRules.advance(QUESTS, facts(flags, true, "F", 14)).Completed, 0, "never twice")
end)

test("a level step with no level known is not met", function()
	local step: QuestRules.Step = { Id = "L", Text = "l", Kind = "LevelAtLeast", Level = 2 }
	local noLevel = facts()
	noLevel.Level = nil :: any
	equal(QuestRules.isMet(step, noLevel), false, "nil level")
	equal(QuestRules.isMet(step, facts(nil, nil, nil, 2)), true, "level 2")
	local noTarget: QuestRules.Step = { Id = "M", Text = "m", Kind = "LevelAtLeast" }
	equal(QuestRules.isMet(noTarget, facts(nil, nil, nil, 20)), false, "a step with no Level")
end)

test("checkConfig finds broken level steps", function()
	local bad: { any } = {
		{
			Id = "Q",
			Title = "Levels",
			Steps = {
				{ Id = "L1", Text = "a", Kind = "LevelAtLeast" },
				{ Id = "L2", Text = "b", Kind = "LevelAtLeast", Level = 0 },
				{ Id = "L3", Text = "c", Kind = "LevelAtLeast", Level = 21 },
				{ Id = "L4", Text = "d", Kind = "LevelAtLeast", Level = 2.5 },
				{ Id = "L5", Text = "e", Kind = "LevelAtLeast", Level = 20 },
			},
			Reward = { Exp = 1 },
		},
	}
	local problems = QuestRules.checkConfig(bad, RANK_IDS, RankConfig.Gates, ItemConfig.Materials, 64, 20)
	equal(#problems, 4, table.concat(problems, "; "))
	-- Without a cap, only the level itself is checked.
	equal(#QuestRules.checkConfig(bad, RANK_IDS, RankConfig.Gates, ItemConfig.Materials, 64), 3, "no cap")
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

-- P7-M4: the quest log screen.
local function states(entries: { QuestRules.LogEntry }): string
	local parts: { string } = {}
	for _, entry in entries do
		local steps: { string } = {}
		for _, step in entry.Steps do
			table.insert(steps, string.sub(step.State, 1, 1))
		end
		table.insert(parts, `{entry.State}({table.concat(steps)})`)
	end
	return table.concat(parts, " ")
end

local LOG_QUESTS: { QuestRules.Quest } = {
	{ Id = "One", Title = "One", Steps = { { Id = "a", Text = "A", Kind = "CoreSocketed" } }, Reward = { Exp = 10 } },
	{
		Id = "Two",
		Title = "Two",
		Steps = {
			{ Id = "b", Text = "B", Kind = "CoreSocketed" },
			{ Id = "c", Text = "C", Kind = "CoreSocketed" },
			{ Id = "d", Text = "D", Kind = "CoreSocketed" },
		},
		Reward = { Exp = 20 },
	},
	{
		Id = "Three",
		Title = "Three",
		Steps = { { Id = "e", Text = "E", Kind = "CoreSocketed" } },
		Reward = { Exp = 30 },
	},
}

test("log: quests before the current one are done, the ones after it come later", function()
	local entries = QuestRules.log(LOG_QUESTS, "Two", 2)
	assert(entries, "log")
	equal(states(entries), "Done(D) Now(DNL) Later(L)", "states")
	equal(entries[2].Steps[2].Text, "C", "step text")
	equal(entries[2].Reward.Exp, 20, "reward")
end)

test("log: every quest is done when the current quest is empty", function()
	local entries = QuestRules.log(LOG_QUESTS, "", 0)
	assert(entries, "log")
	equal(states(entries), "Done(D) Done(DDD) Done(D)", "all done")
end)

test("log: nothing before the data loads, or for an unknown quest", function()
	equal(QuestRules.log(LOG_QUESTS, nil, nil), nil, "not loaded")
	equal(QuestRules.log(LOG_QUESTS, 5, 1), nil, "not a string")
	equal(QuestRules.log(LOG_QUESTS, "Gone", 1), nil, "unknown quest")
end)

test("log: a step index out of range is read as the nearest step", function()
	local low = QuestRules.log(LOG_QUESTS, "Two", 0)
	local high = QuestRules.log(LOG_QUESTS, "Two", 9)
	local missing = QuestRules.log(LOG_QUESTS, "Two", nil)
	assert(low and high and missing, "logs")
	equal(states(low), "Done(D) Now(NLL) Later(L)", "below 1")
	equal(states(high), "Done(D) Now(DDN) Later(L)", "past the last step")
	equal(states(missing), "Done(D) Now(NLL) Later(L)", "no step")
end)

test("log: the real main quests", function()
	local entries = QuestRules.log(QUESTS, QUESTS[1].Id, 1)
	assert(entries, "log")
	equal(#entries, #QUESTS, "one entry per main quest")
	equal(entries[1].State, "Now", "first quest is current")
	equal(entries[#entries].State, "Later", "last quest later")
end)

Harness.finish("QuestRules")
