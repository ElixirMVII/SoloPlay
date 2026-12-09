--!strict
-- Unit tests for src/server/ServerModules/ProfileSchema.luau.
-- Run: lune run tests/ProfileSchema.spec.luau

local Harness = require("./Harness")
local ProfileSchema = require("../src/server/ServerModules/ProfileSchema")

local test, equal = Harness.test, Harness.equal

local NOW = 1_800_000_000

print("ProfileSchema")

test("a new profile starts at level 1 with nothing", function()
	local profile = ProfileSchema.new(NOW)
	equal(profile.Version, ProfileSchema.CURRENT_VERSION, "Version")
	equal(profile.Level, 1, "Level")
	equal(profile.Exp, 0, "Exp")
	equal(profile.StatPoints, 0, "StatPoints")
	equal(profile.Attributes.STR, 0, "STR")
	equal(profile.Attributes.INT, 0, "INT")
	equal(#profile.Items, 0, "Items")
	equal(profile.Stats.Joins, 0, "Joins")
	equal(profile.Stats.FirstJoinAt, NOW, "FirstJoinAt")
end)

test("nothing saved yet gives a new profile without problems", function()
	local profile, problems = ProfileSchema.normalize(nil, NOW)
	equal(profile ~= nil, true)
	equal(#problems, 0, "problems")
end)

test("a saved profile keeps its values", function()
	local saved = ProfileSchema.new(NOW - 100)
	saved.Level = 4
	saved.Exp = 37
	saved.StatPoints = 2
	saved.Attributes.AGI = 3
	saved.Flags.TutorialDone = true
	saved.Equipped.Weapon = "item-1"
	saved.Stats.Joins = 9
	local profile, problems = ProfileSchema.normalize(saved, NOW)
	assert(profile)
	equal(#problems, 0, "problems")
	equal(profile.Level, 4, "Level")
	equal(profile.Exp, 37, "Exp")
	equal(profile.StatPoints, 2, "StatPoints")
	equal(profile.Attributes.AGI, 3, "AGI")
	equal(profile.Flags.TutorialDone, true, "flag")
	equal(profile.Equipped.Weapon, "item-1", "equipped")
	equal(profile.Stats.Joins, 9, "Joins")
	equal(profile.Stats.FirstJoinAt, NOW - 100, "FirstJoinAt")
end)

test("damaged values are repaired with defaults and reported", function()
	local profile, problems = ProfileSchema.normalize({
		Version = 1,
		Level = -5,
		Exp = 0 / 0,
		StatPoints = 1.5,
		Attributes = { STR = "lots", AGI = 2 },
	}, NOW)
	assert(profile)
	equal(profile.Level, 1, "Level")
	equal(profile.Exp, 0, "Exp (NaN)")
	equal(profile.StatPoints, 0, "StatPoints (not whole)")
	equal(profile.Attributes.STR, 0, "STR")
	equal(profile.Attributes.AGI, 2, "AGI")
	equal(#problems >= 3, true, "problems reported")
end)

test("a missing field (older save) gets its default", function()
	local profile = ProfileSchema.normalize({ Version = 1, Level = 3 }, NOW)
	assert(profile)
	equal(profile.Level, 3, "Level")
	equal(profile.Exp, 0, "Exp")
	equal(profile.Attributes.VIT, 0, "VIT")
	equal(profile.Stats.Joins, 0, "Joins")
end)

test("unknown attribute names and non-true flags are dropped", function()
	local profile = ProfileSchema.normalize({
		Version = 1,
		Attributes = { STR = 1, LUCK = 99 },
		Flags = { A = true, B = false, C = "yes" },
	}, NOW)
	assert(profile)
	equal(profile.Attributes.LUCK, nil, "LUCK")
	equal(profile.Flags.A, true, "A")
	equal(profile.Flags.B, nil, "B")
	equal(profile.Flags.C, nil, "C")
end)

test("a save from a newer version is refused (never overwritten)", function()
	local profile, problems = ProfileSchema.normalize({ Version = ProfileSchema.CURRENT_VERSION + 1 }, NOW)
	equal(profile, nil, "profile")
	equal(#problems, 1, "problems")
end)

test("a value that is not a table becomes a new profile, reported", function()
	local profile, problems = ProfileSchema.normalize("oops", NOW)
	equal(profile ~= nil, true, "profile")
	equal(#problems, 1, "problems")
end)

test("normalize does not share tables with the saved value", function()
	local saved = ProfileSchema.new(NOW)
	local profile = ProfileSchema.normalize(saved, NOW)
	assert(profile)
	profile.Attributes.STR = 5
	equal(saved.Attributes.STR, 0)
end)

Harness.finish("ProfileSchema")
