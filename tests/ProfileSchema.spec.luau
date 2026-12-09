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
	table.insert(saved.Items, { Id = "item-1", Type = "TrainingSword" })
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
	equal(#profile.Items, 1, "items")
	equal(profile.Items[1].Type, "TrainingSword", "item type")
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

test("bad and duplicate items are dropped and reported; unknown types are kept", function()
	local saved = ProfileSchema.new(NOW)
	local items: { any } = {
		{ Id = "a", Type = "HunterBlade" },
		{ Id = "a", Type = "ClothVest" }, -- same Id again
		{ Id = "", Type = "ClothVest" },
		{ Id = "b" },
		{ Id = string.rep("x", 65), Type = "ClothVest" },
		"not a table",
		{ Id = "c", Type = "RemovedItem" },
	}
	saved.Items = items
	local profile, problems = ProfileSchema.normalize(saved, NOW)
	assert(profile)
	equal(#profile.Items, 2, "kept")
	equal(profile.Items[1].Id, "a", "first")
	equal(profile.Items[1].Type, "HunterBlade", "first type")
	equal(profile.Items[2].Type, "RemovedItem", "unknown type kept")
	equal(#problems, 5, "problems")
end)

test("equipped entries must point to an owned item", function()
	local saved = ProfileSchema.new(NOW)
	table.insert(saved.Items, { Id = "a", Type = "HunterBlade" })
	saved.Equipped = { Weapon = "a", Armor = "gone" }
	local profile, problems = ProfileSchema.normalize(saved, NOW)
	assert(profile)
	equal(profile.Equipped.Weapon, "a", "owned")
	equal(profile.Equipped.Armor, nil, "not owned")
	equal(problems[1], "bad equipped item", "problem")
end)

test("a save keeps at most MAX_ITEMS items", function()
	local saved = ProfileSchema.new(NOW)
	for index = 1, ProfileSchema.MAX_ITEMS + 5 do
		table.insert(saved.Items, { Id = "item" .. index, Type = "ClothVest" })
	end
	local profile, problems = ProfileSchema.normalize(saved, NOW)
	assert(profile)
	equal(#profile.Items, ProfileSchema.MAX_ITEMS, "count")
	equal(problems[1], "too many items", "problem")
end)

test("a version 1 save is migrated: no materials and no grants yet", function()
	local profile, problems = ProfileSchema.normalize({ Version = 1, Level = 5, Items = {} }, NOW)
	assert(profile)
	equal(#problems, 0, "problems")
	equal(profile.Version, ProfileSchema.CURRENT_VERSION, "Version")
	equal(profile.Level, 5, "Level kept")
	equal(next(profile.Materials), nil, "Materials empty")
	equal(next(profile.Grants), nil, "Grants empty")
end)

test("materials and grants are kept", function()
	local saved = ProfileSchema.new(NOW)
	saved.Materials.MagicStone = 7
	saved.Materials.OldMaterial = 2 -- a type no longer in the config is kept
	saved.Grants["Run:abc"] = NOW - 60
	local profile, problems = ProfileSchema.normalize(saved, NOW)
	assert(profile)
	equal(#problems, 0, "problems")
	equal(profile.Materials.MagicStone, 7, "stone")
	equal(profile.Materials.OldMaterial, 2, "unknown type kept")
	equal(profile.Grants["Run:abc"], NOW - 60, "grant")
	profile.Materials.MagicStone = 1
	equal(saved.Materials.MagicStone, 7, "not shared")
end)

test("bad materials are dropped and reported; zero counts are dropped quietly", function()
	local saved = ProfileSchema.new(NOW)
	local materials: { [any]: any } = {
		MagicStone = -1,
		MonsterRemains = 1.5,
		Empty = 0,
		[5] = 3,
		Good = 4,
		Huge = ProfileSchema.MAX_MATERIAL_AMOUNT + 10,
	}
	saved.Materials = materials
	local profile, problems = ProfileSchema.normalize(saved, NOW)
	assert(profile)
	equal(profile.Materials.MagicStone, nil, "negative")
	equal(profile.Materials.MonsterRemains, nil, "not whole")
	equal(profile.Materials.Empty, nil, "zero")
	equal(profile.Materials.Good, 4, "good")
	equal(profile.Materials.Huge, ProfileSchema.MAX_MATERIAL_AMOUNT, "capped")
	equal(#problems, 3, "problems")
end)

test("bad grants are dropped; past MAX_GRANTS only the newest are kept", function()
	local saved = ProfileSchema.new(NOW)
	local grants: { [any]: any } = { ["Run:bad-time"] = -1, [7] = NOW }
	for index = 1, ProfileSchema.MAX_GRANTS + 3 do
		grants["Run:" .. index] = NOW - 1000 + index
	end
	saved.Grants = grants
	local profile, problems = ProfileSchema.normalize(saved, NOW)
	assert(profile)
	local count = 0
	for _ in profile.Grants do
		count += 1
	end
	equal(count, ProfileSchema.MAX_GRANTS, "count")
	equal(profile.Grants["Run:1"], nil, "oldest dropped")
	equal(profile.Grants["Run:3"], nil, "third oldest dropped")
	equal(profile.Grants["Run:4"] ~= nil, true, "fourth oldest kept")
	equal(profile.Grants["Run:" .. (ProfileSchema.MAX_GRANTS + 3)] ~= nil, true, "newest kept")
	equal(#problems, 3, "two bad grants and too many")
end)

test("Materials or Grants that are not tables are reported", function()
	local profile, problems = ProfileSchema.normalize({ Version = 2, Materials = "x", Grants = 5 }, NOW)
	assert(profile)
	equal(next(profile.Materials), nil, "Materials")
	equal(next(profile.Grants), nil, "Grants")
	equal(#problems, 2, "problems")
end)

test("a version 2 save is migrated: Rank Zero, no Cores, nothing socketed", function()
	local profile, problems = ProfileSchema.normalize({ Version = 2, Level = 7, Grants = { ["Run:x"] = NOW } }, NOW)
	assert(profile)
	equal(#problems, 0, "problems")
	equal(profile.Version, ProfileSchema.CURRENT_VERSION, "Version")
	equal(profile.Level, 7, "Level kept")
	equal(profile.Grants["Run:x"], NOW, "grant kept")
	equal(profile.HunterRank, "Zero", "rank")
	equal(#profile.Cores, 0, "Cores")
	equal(profile.SocketedCore, nil, "SocketedCore")
end)

test("rank, Cores and the socketed Core are kept", function()
	local saved = ProfileSchema.new(NOW)
	saved.HunterRank = "F"
	saved.Cores =
		{ { Id = "core-1", Type = "TutorialCore", Quality = 100 }, { Id = "core-2", Type = "OldCore", Quality = 93 } }
	saved.SocketedCore = "core-1"
	local profile, problems = ProfileSchema.normalize(saved, NOW)
	assert(profile)
	equal(#problems, 0, "problems")
	equal(profile.HunterRank, "F", "rank")
	equal(#profile.Cores, 2, "Cores")
	equal(profile.Cores[2].Type, "OldCore", "unknown type kept")
	equal(profile.Cores[2].Quality, 93, "quality kept")
	equal(profile.SocketedCore, "core-1", "socketed")
	profile.Cores[1].Type = "Changed"
	equal(saved.Cores[1].Type, "TutorialCore", "not shared")
end)

test("bad rank and Cores are repaired; a socketed Core must be owned", function()
	local saved: any = ProfileSchema.new(NOW)
	saved.HunterRank = 5
	saved.Cores = { { Id = "a", Type = "X", Quality = 100 }, { Id = "a", Type = "Y" }, "junk", { Id = "", Type = "Z" } }
	saved.SocketedCore = "missing"
	local profile, problems = ProfileSchema.normalize(saved, NOW)
	assert(profile)
	equal(profile.HunterRank, "Zero", "rank default")
	equal(#profile.Cores, 1, "only the first good Core")
	equal(profile.SocketedCore, nil, "not owned")
	equal(#problems, 5, "rank, three bad Cores, socketed")
	saved.HunterRank = string.rep("x", 40)
	saved.Cores = "x"
	saved.SocketedCore = nil
	profile, problems = ProfileSchema.normalize(saved, NOW)
	assert(profile)
	equal(profile.HunterRank, "Zero", "too long")
	equal(#problems, 2, "rank and Cores")
end)

test("a save keeps at most MAX_CORES Cores", function()
	local saved = ProfileSchema.new(NOW)
	for index = 1, ProfileSchema.MAX_CORES + 2 do
		table.insert(saved.Cores, { Id = "c" .. index, Type = "X", Quality = 100 })
	end
	local profile, problems = ProfileSchema.normalize(saved, NOW)
	assert(profile)
	equal(#profile.Cores, ProfileSchema.MAX_CORES, "count")
	equal(problems[1], "too many cores", "problem")
end)

test("a version 3 save is migrated: no Gold yet, everything else kept", function()
	local profile, problems = ProfileSchema.normalize({
		Version = 3,
		Level = 5,
		HunterRank = "F",
		Cores = { { Id = "core-1", Type = "EchoCore" } },
		SocketedCore = "core-1",
	}, NOW)
	assert(profile)
	equal(#problems, 0, "problems")
	equal(profile.Version, ProfileSchema.CURRENT_VERSION, "Version")
	equal(profile.Gold, 0, "Gold")
	equal(profile.Cores[1].Quality, ProfileSchema.BASE_CORE_QUALITY, "Core quality (P5-M3)")
	equal(profile.Level, 5, "Level kept")
	equal(profile.HunterRank, "F", "rank kept")
	equal(profile.SocketedCore, "core-1", "socketed kept")
end)

test("Gold is kept; bad Gold is repaired; Gold past MAX_GOLD is cut", function()
	local saved: any = ProfileSchema.new(NOW)
	saved.Gold = 345
	local profile, problems = ProfileSchema.normalize(saved, NOW)
	assert(profile)
	equal(#problems, 0, "problems")
	equal(profile.Gold, 345, "kept")
	for _, bad in { -5, 2.5, "100", 0 / 0 } do
		saved.Gold = bad
		profile, problems = ProfileSchema.normalize(saved, NOW)
		assert(profile)
		equal(profile.Gold, 0, "repaired " .. tostring(bad))
		equal(problems[1], "bad Gold", "reported " .. tostring(bad))
	end
	saved.Gold = ProfileSchema.MAX_GOLD + 10
	profile = ProfileSchema.normalize(saved, NOW)
	assert(profile)
	equal(profile.Gold, ProfileSchema.MAX_GOLD, "cut")
end)

test("a version 4 save is migrated: every Core gets the base quality", function()
	local profile, problems = ProfileSchema.normalize({
		Version = 4,
		Gold = 120,
		Cores = { { Id = "core-1", Type = "EchoCore" }, { Id = "core-2", Type = "EmberCore" } },
		SocketedCore = "core-2",
	}, NOW)
	assert(profile)
	equal(#problems, 0, "problems")
	equal(profile.Version, ProfileSchema.CURRENT_VERSION, "Version")
	equal(profile.Cores[1].Quality, 100, "first")
	equal(profile.Cores[2].Quality, 100, "second")
	equal(profile.SocketedCore, "core-2", "socketed kept")
	equal(profile.Gold, 120, "Gold kept")
end)

test("Core quality is kept; a bad one is repaired to the base, keeping the Core", function()
	local saved: any = ProfileSchema.new(NOW)
	saved.Cores = { { Id = "a", Type = "EchoCore", Quality = 1000 } }
	local profile, problems = ProfileSchema.normalize(saved, NOW)
	assert(profile)
	equal(#problems, 0, "problems")
	equal(profile.Cores[1].Quality, 1000, "kept up to MAX_CORE_QUALITY")
	for _, bad in { 0, 1001, 99.5, "100", 0 / 0, false } do
		saved.Cores = { { Id = "a", Type = "EchoCore", Quality = bad } }
		profile, problems = ProfileSchema.normalize(saved, NOW)
		assert(profile)
		equal(#profile.Cores, 1, "kept " .. tostring(bad))
		equal(profile.Cores[1].Quality, ProfileSchema.BASE_CORE_QUALITY, "repaired " .. tostring(bad))
		equal(problems[1], "bad core quality", "reported " .. tostring(bad))
	end
end)

test("a version 5 save is migrated: a Hunter with no other class", function()
	local profile, problems = ProfileSchema.normalize({ Version = 5, Level = 4, Gold = 30 }, NOW)
	assert(profile)
	equal(profile.Version, ProfileSchema.CURRENT_VERSION, "Version")
	equal(profile.Class, ProfileSchema.STARTING_CLASS, "Class")
	equal(profile.UnlockedClasses[ProfileSchema.STARTING_CLASS], true, "starting class unlocked")
	equal(profile.Level, 4, "Level kept")
	equal(profile.Gold, 30, "Gold kept")
	equal(#problems, 0, "no problems")
end)

test("a new profile is a Hunter; class and unlocked classes are kept", function()
	local fresh = ProfileSchema.new(NOW)
	equal(fresh.Class, ProfileSchema.STARTING_CLASS, "new Class")
	equal(fresh.UnlockedClasses[ProfileSchema.STARTING_CLASS], true, "new unlocked")
	local saved = {
		Version = ProfileSchema.CURRENT_VERSION,
		Class = "Duelist",
		UnlockedClasses = { Hunter = true, Duelist = true, Ranger = true },
	}
	local profile, problems = ProfileSchema.normalize(saved, NOW)
	assert(profile)
	equal(profile.Class, "Duelist", "Class kept")
	equal(profile.UnlockedClasses.Ranger, true, "unknown ids kept")
	equal(#problems, 0, "no problems")
	saved.UnlockedClasses.Hunter = nil
	equal(ProfileSchema.normalize(saved, NOW).UnlockedClasses.Hunter, true, "starting class always unlocked")
end)

test("bad classes are repaired: the chosen class must be unlocked", function()
	local profile, problems = ProfileSchema.normalize({
		Version = ProfileSchema.CURRENT_VERSION,
		Class = "Duelist",
		UnlockedClasses = { Hunter = true, [""] = true, Mage = "yes", [7] = true },
	}, NOW)
	assert(profile)
	equal(profile.Class, ProfileSchema.STARTING_CLASS, "locked class becomes the starting class")
	equal(profile.UnlockedClasses.Mage, nil, "non-true value dropped")
	equal(#problems, 4, "three bad unlocks and the class")
	local other =
		ProfileSchema.normalize({ Version = ProfileSchema.CURRENT_VERSION, Class = 5, UnlockedClasses = "x" }, NOW)
	assert(other)
	equal(other.Class, ProfileSchema.STARTING_CLASS, "bad Class")
	equal(other.UnlockedClasses[ProfileSchema.STARTING_CLASS], true, "bad UnlockedClasses")
end)

test("a save keeps at most MAX_CLASSES unlocked classes", function()
	local unlocked: { [string]: boolean } = {}
	for index = 1, ProfileSchema.MAX_CLASSES + 10 do
		unlocked["Class" .. index] = true
	end
	local profile, problems =
		ProfileSchema.normalize({ Version = ProfileSchema.CURRENT_VERSION, UnlockedClasses = unlocked }, NOW)
	assert(profile)
	local count = 0
	for _ in profile.UnlockedClasses do
		count += 1
	end
	equal(count, ProfileSchema.MAX_CLASSES, "limit")
	equal(table.find(problems, "too many unlocked classes") ~= nil, true, "reported")
end)

Harness.finish("ProfileSchema")
