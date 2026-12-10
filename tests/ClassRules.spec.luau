--!strict
-- Unit tests for src/shared/Progression/ClassRules.luau and the real ClassConfig.
-- Run: lune run tests/ClassRules.spec.luau

local Harness = require("./Harness")
local ClassRules = require("../src/shared/Progression/ClassRules")
local ClassConfig = require("../src/shared/Config/ClassConfig")
local ProfileSchema = require("../src/server/ServerModules/ProfileSchema")

local test, equal = Harness.test, Harness.equal

local CLASSES: ClassRules.Classes = {
	Hunter = { DisplayName = "Hunter", Description = "Base" },
	Duelist = { DisplayName = "Duelist", Description = "Riposte", UnlockHint = "Class Trial" },
}
local ORDER = { "Hunter", "Duelist" }

print("ClassRules")

test("the real ClassConfig is valid and its base is the profile's starting class", function()
	local problems = ClassRules.checkConfig(ClassConfig.Classes, ClassConfig.Order, ClassConfig.Base)
	equal(#problems, 0, table.concat(problems, "; "))
	equal(ClassConfig.Base, ProfileSchema.STARTING_CLASS, "base")
	equal(ClassConfig.TrainerRange > 0, true, "trainer range")
end)

test("checkConfig finds a missing base, empty texts, a missing hint and a bad order", function()
	local classes: ClassRules.Classes = {
		Hunter = { DisplayName = "", Description = "Base" },
		Duelist = { DisplayName = "Duelist", Description = "" },
		Ranger = { DisplayName = "Ranger", Description = "Bow", UnlockHint = "Later" },
	}
	local problems = ClassRules.checkConfig(classes, { "Hunter", "Hunter", "Mage" }, "Knight")
	local text = table.concat(problems, "\n")
	equal(string.find(text, "Base Knight", 1, true) ~= nil, true, "base")
	equal(string.find(text, "Hunter: DisplayName", 1, true) ~= nil, true, "display name")
	equal(string.find(text, "Duelist: Description", 1, true) ~= nil, true, "description")
	equal(string.find(text, "Duelist: a class that must be unlocked", 1, true) ~= nil, true, "hint")
	equal(string.find(text, "Hunter is listed twice", 1, true) ~= nil, true, "twice")
	equal(string.find(text, "Mage is not in Classes", 1, true) ~= nil, true, "unknown in order")
	equal(string.find(text, "Duelist is missing", 1, true) ~= nil, true, "missing from order")
end)

test("P6-M3: passive reads a class's passive; checkConfig refuses an unknown one", function()
	equal(ClassRules.passive(ClassConfig.Classes, "Duelist"), "Riposte", "real Duelist")
	equal(ClassRules.passive(ClassConfig.Classes, "Hunter"), nil, "real Hunter")
	equal(ClassRules.passive(ClassConfig.Classes, "Nobody"), nil, "unknown class")
	equal(ClassRules.passive(ClassConfig.Classes, nil), nil, "attribute not set")
	equal(ClassRules.passive(ClassConfig.Classes, 5), nil, "not a string")
	local classes: ClassRules.Classes = {
		Hunter = { DisplayName = "Hunter", Description = "Base" },
		Duelist = { DisplayName = "Duelist", Description = "D", UnlockHint = "Trial", Passive = "Teleport" },
	}
	local problems = ClassRules.checkConfig(classes, { "Hunter", "Duelist" }, "Hunter")
	equal(#problems, 1, "one problem")
	equal(string.find(problems[1], "unknown Passive Teleport", 1, true) ~= nil, true, problems[1])
end)

test("P6-M4: skill2 reads a class's Skill 2; checkConfig refuses an unknown one", function()
	equal(ClassRules.skill2(ClassConfig.Classes, "Duelist"), "Lunge", "real Duelist")
	equal(ClassRules.skill2(ClassConfig.Classes, "Hunter"), nil, "real Hunter")
	equal(ClassRules.skill2(ClassConfig.Classes, "Nobody"), nil, "unknown class")
	equal(ClassRules.skill2(ClassConfig.Classes, nil), nil, "attribute not set")
	local classes: ClassRules.Classes = {
		Hunter = { DisplayName = "Hunter", Description = "Base" },
		Duelist = { DisplayName = "Duelist", Description = "D", UnlockHint = "Trial", Skill2 = "Fireball" },
	}
	local problems = ClassRules.checkConfig(classes, { "Hunter", "Duelist" }, "Hunter")
	equal(#problems, 1, "one problem")
	equal(string.find(problems[1], "unknown Skill2 Fireball", 1, true) ~= nil, true, problems[1])
end)

test("repair keeps a valid class and adds the base to the unlocked set", function()
	local class, unlocked, problems = ClassRules.repair(CLASSES, "Hunter", "Duelist", { Hunter = true, Duelist = true })
	equal(class, "Duelist", "kept")
	equal(unlocked.Duelist, true, "still unlocked")
	equal(#problems, 0, "nothing repaired")
	local original = { Duelist = true }
	local _, fixed, missing = ClassRules.repair(CLASSES, "Hunter", "Duelist", original)
	equal(fixed.Hunter, true, "base added")
	equal(original.Hunter, nil, "the saved table is not changed")
	equal(#missing, 1, "reported")
end)

test("repair turns an unknown or locked class into the base; unknown unlocks are kept", function()
	local class, unlocked, problems = ClassRules.repair(CLASSES, "Hunter", "Ranger", { Hunter = true, Ranger = true })
	equal(class, "Hunter", "unknown class")
	equal(unlocked.Ranger, true, "kept for a later config")
	equal(#problems, 1, "reported")
	class, _, problems = ClassRules.repair(CLASSES, "Hunter", "Duelist", { Hunter = true })
	equal(class, "Hunter", "locked class")
	equal(#problems, 1, "reported")
end)

test("checkChange: unknown, locked, the same class, and allowed", function()
	local unlocked = { Hunter = true }
	equal(ClassRules.checkChange(CLASSES, unlocked, "Hunter", "Mage"), "UnknownClass", "unknown")
	equal(ClassRules.checkChange(CLASSES, unlocked, "Hunter", "Duelist"), "Locked", "locked")
	equal(ClassRules.checkChange(CLASSES, unlocked, "Hunter", "Hunter"), "Already", "same")
	unlocked.Duelist = true
	equal(ClassRules.checkChange(CLASSES, unlocked, "Hunter", "Duelist"), "Ok", "to Duelist")
	equal(ClassRules.checkChange(CLASSES, unlocked, "Duelist", "Hunter"), "Ok", "back to Hunter")
end)

test("unlock adds a known class once and never changes the old table", function()
	local unlocked = { Hunter = true }
	local result, updated = ClassRules.unlock(CLASSES, unlocked, "Duelist")
	equal(result, "Unlocked", "first time")
	equal(updated and updated.Duelist, true, "new table has it")
	equal(unlocked.Duelist, nil, "old table unchanged")
	local again = ClassRules.unlock(CLASSES, updated :: any, "Duelist")
	equal(again, "Already", "second time")
	equal((ClassRules.unlock(CLASSES, unlocked, "Mage")), "UnknownClass", "unknown")
end)

test("rows follow the order and mark locked and current classes", function()
	local rows = ClassRules.rows(CLASSES, { "Duelist", "Mage", "Hunter" }, { Hunter = true }, "Hunter")
	equal(#rows, 2, "unknown ids skipped")
	equal(rows[1].Id, "Duelist", "order")
	equal(rows[1].Unlocked, false, "locked")
	equal(rows[1].UnlockHint, "Class Trial", "hint")
	equal(rows[2].Current, true, "current")
	equal(ClassRules.displayName(CLASSES, "Duelist"), "Duelist", "name")
	equal(ClassRules.displayName(CLASSES, "Mage"), "Mage", "unknown id shown as is")
	equal(#ORDER, 2)
end)

test("trialFlag is the saved Class Trial flag (P6-M5)", function()
	-- Saved in profiles: this text must never change.
	equal(ClassRules.trialFlag("Duelist"), "ClassTrial:Duelist", "Duelist")
	equal(ClassRules.trialFlag("Hunter") ~= ClassRules.trialFlag("Duelist"), true, "one flag per class")
end)

Harness.finish("ClassRules")
