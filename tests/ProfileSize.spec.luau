--!strict
-- P7-M1: how big a saved profile can get (src/server/ServerModules/ProfileSchema.luau).
-- Run: lune run tests/ProfileSize.spec.luau
--
-- A DataStore value can hold at most 4,194,304 characters (4 MB). The profile is stored as
-- JSON inside a session record (SessionLock). These tests build the biggest profile that
-- ProfileSchema.normalize keeps, encode it as JSON like Roblox does, and check that it stays
-- far below that limit. Flags and Equipped slots have no count limit in the save: only server
-- code adds them, with names from the configs (quest steps, ranks, classes, item slots), so
-- the test uses many more than the game has.

local serde = require("@lune/serde")

local Harness = require("./Harness")
local ProfileSchema = require("../src/server/ServerModules/ProfileSchema")

local test, equal = Harness.test, Harness.equal

local NOW = 1_800_000_000
-- Roblox's limit for one DataStore value.
local DATASTORE_LIMIT = 4_194_304
-- What this game allows itself: under 1/16 of the limit, so later content has room.
local BUDGET = 256 * 1024
-- Longest texts the save keeps (ProfileSchema: item and grant text 64, class text 32).
local TEXT_64 = string.rep("x", 60)
local TEXT_32 = string.rep("c", 28)
-- Far more than the configs have today.
local MANY_FLAGS = 500
local MANY_SLOTS = 20

local function name(prefix: string, index: number, text: string): string
	return string.sub(string.format("%s%04d%s", prefix, index, text), 1, #text + 4)
end

-- The biggest profile normalize keeps: every list at its limit, every text at its length.
local function biggest(): { [string]: any }
	local profile: { [string]: any } = ProfileSchema.new(NOW) :: any
	profile.Level = 999_999
	profile.Exp = 2 ^ 52
	profile.StatPoints = 999_999
	profile.Gold = ProfileSchema.MAX_GOLD
	for _, attribute in ProfileSchema.ATTRIBUTE_NAMES do
		profile.Attributes[attribute] = 999_999
	end
	for index = 1, ProfileSchema.MAX_ITEMS do
		table.insert(profile.Items, { Id = name("i", index, TEXT_64), Type = name("t", index, TEXT_64) })
	end
	for index = 1, MANY_SLOTS do
		profile.Equipped[name("s", index, TEXT_64)] = profile.Items[index].Id
	end
	for index = 1, MANY_FLAGS do
		profile.Flags[name("f", index, TEXT_64)] = true
	end
	for index = 1, ProfileSchema.MAX_MATERIAL_TYPES do
		profile.Materials[name("m", index, TEXT_64)] = ProfileSchema.MAX_MATERIAL_AMOUNT
	end
	for index = 1, ProfileSchema.MAX_GRANTS do
		profile.Grants[name("g", index, TEXT_64)] = NOW + index
	end
	for index = 1, ProfileSchema.MAX_CORES do
		table.insert(profile.Cores, {
			Id = name("k", index, TEXT_64),
			Type = name("y", index, TEXT_64),
			Quality = ProfileSchema.MAX_CORE_QUALITY,
		})
	end
	profile.SocketedCore = profile.Cores[1].Id
	profile.HunterRank = string.rep("r", 32)
	for index = 1, ProfileSchema.MAX_CLASSES - 1 do
		profile.UnlockedClasses[name("c", index, TEXT_32)] = true
	end
	return profile
end

-- What is stored under one key: the profile inside a session record (SessionLock format 1).
local function storedSize(profile: any): number
	local record = {
		Format = 1,
		Data = profile,
		Session = {
			ServerId = "00000000-0000-0000-0000-000000000000",
			PlaceId = 2 ^ 40,
			JobId = "00000000-0000-0000-0000-000000000000",
			LockedAt = NOW,
			Heartbeat = NOW,
		},
		SavedAt = NOW,
	}
	return #serde.encode("json", record)
end

local function count(map: { [any]: any }): number
	local total = 0
	for _ in map do
		total += 1
	end
	return total
end

print("ProfileSize")

test("the biggest profile normalize keeps is kept whole", function()
	local profile, problems = ProfileSchema.normalize(biggest(), NOW)
	assert(profile, "normalized")
	equal(#problems, 0, "problems")
	equal(#profile.Items, ProfileSchema.MAX_ITEMS, "items")
	equal(count(profile.Materials), ProfileSchema.MAX_MATERIAL_TYPES, "materials")
	equal(count(profile.Grants), ProfileSchema.MAX_GRANTS, "grants")
	equal(#profile.Cores, ProfileSchema.MAX_CORES, "cores")
	equal(count(profile.UnlockedClasses), ProfileSchema.MAX_CLASSES, "classes")
	equal(count(profile.Flags), MANY_FLAGS, "flags")
	equal(count(profile.Equipped), MANY_SLOTS, "slots")
end)

test("the biggest profile stays inside this game's budget, far below the DataStore limit", function()
	local profile = assert(ProfileSchema.normalize(biggest(), NOW))
	local size = storedSize(profile)
	print(
		string.format(
			"        biggest stored record: %d characters (budget %d, limit %d)",
			size,
			BUDGET,
			DATASTORE_LIMIT
		)
	)
	assert(size < BUDGET, string.format("%d characters is over the budget of %d", size, BUDGET))
	assert(BUDGET * 16 <= DATASTORE_LIMIT, "budget is under 1/16 of the limit")
end)

test("an oversized save is cut back to the limits, so it cannot grow past the budget", function()
	local saved = biggest()
	for index = ProfileSchema.MAX_ITEMS + 1, ProfileSchema.MAX_ITEMS * 5 do
		table.insert(saved.Items, { Id = name("i", index, TEXT_64), Type = "Extra" })
	end
	for index = ProfileSchema.MAX_GRANTS + 1, ProfileSchema.MAX_GRANTS * 5 do
		saved.Grants[name("g", index, TEXT_64)] = NOW + index
	end
	for index = ProfileSchema.MAX_CORES + 1, ProfileSchema.MAX_CORES * 5 do
		table.insert(saved.Cores, { Id = name("k", index, TEXT_64), Type = "Extra", Quality = 100 })
	end
	for index = ProfileSchema.MAX_MATERIAL_TYPES + 1, ProfileSchema.MAX_MATERIAL_TYPES * 5 do
		saved.Materials[name("m", index, TEXT_64)] = 1
	end
	saved.Items[1].Id = string.rep("z", 5000) -- longer than any kept text
	local profile = assert(ProfileSchema.normalize(saved, NOW))
	equal(#profile.Items, ProfileSchema.MAX_ITEMS, "items cut")
	equal(count(profile.Grants), ProfileSchema.MAX_GRANTS, "grants cut")
	equal(#profile.Cores, ProfileSchema.MAX_CORES, "cores cut")
	equal(count(profile.Materials), ProfileSchema.MAX_MATERIAL_TYPES, "materials cut")
	assert(storedSize(profile) < BUDGET, "inside the budget")
end)

test("a new player's stored record is small", function()
	local size = storedSize(ProfileSchema.new(NOW))
	assert(size < 1024, string.format("%d characters", size))
end)

Harness.finish("ProfileSize")
