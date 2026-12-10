--!strict
-- Unit tests for SessionLock, MemoryStore and ProfileSession (src/server/ServerModules).
-- Run: lune run tests/ProfileSession.spec.luau
--
-- These modules find each other with require(script.Parent.Name), like in Roblox. Lune has no
-- `script`, so this stand-in turns script.Parent.Name into the path "./Name".
script = { Parent = setmetatable({}, {
	__index = function(_, name: string): string
		return "./" .. name
	end,
}) } :: any

local Harness = require("./Harness")
local MemoryStore = require("../src/server/ServerModules/MemoryStore")
local ProfileSession = require("../src/server/ServerModules/ProfileSession")
local SessionLock = require("../src/server/ServerModules/SessionLock")

local test, equal = Harness.test, Harness.equal

local KEY = "Player_1"
local SERVER_A = { ServerId = "server-a", PlaceId = 1, JobId = "" }
local SERVER_B = { ServerId = "server-b", PlaceId = 1, JobId = "" }

-- A fake clock: sleeping moves it forward instead of waiting.
local function makeOptions()
	local clock = { now = 1_000_000, slept = 0 }
	local options: ProfileSession.Options = {
		now = function()
			return clock.now
		end,
		sleep = function(seconds: number)
			clock.now += seconds
			clock.slept += seconds
		end,
		staleSeconds = 180,
		lockRetries = 5,
		lockRetryDelay = 3,
		errorRetries = 3,
		errorRetryDelay = 1,
	}
	return options, clock
end

print("ProfileSession")

-- ===== SessionLock (the rules inside UpdateAsync) =====

test("acquire: no record yet makes a new locked record", function()
	local record, result = SessionLock.acquire(nil, SERVER_A, 100, 180)
	assert(record)
	equal(result, "New")
	equal(record.Format, SessionLock.FORMAT, "Format")
	equal(record.Data, nil, "Data")
	equal((record.Session :: any).ServerId, "server-a", "owner")
end)

test("acquire: a record locked by a live server is refused", function()
	local record = SessionLock.acquire(nil, SERVER_B, 100, 180)
	local again, result = SessionLock.acquire(record, SERVER_A, 150, 180)
	equal(again, nil, "nothing written")
	equal(result, "LockedElsewhere")
end)

test("acquire: a stale lock (crashed server) is taken over", function()
	local record = SessionLock.acquire(nil, SERVER_B, 100, 180)
	local again, result = SessionLock.acquire(record, SERVER_A, 100 + 180, 180)
	assert(again)
	equal(result, "Stolen")
	equal((again.Session :: any).ServerId, "server-a")
end)

test("acquire: a heartbeat in the future counts as a live lock", function()
	local record = SessionLock.acquire(nil, SERVER_B, 500, 180)
	local _, result = SessionLock.acquire(record, SERVER_A, 100, 180)
	equal(result, "LockedElsewhere")
end)

test("acquire and commit refuse values that are not our records", function()
	equal(select(2, SessionLock.acquire("text", SERVER_A, 1, 180)), "BadRecord", "acquire text")
	equal(select(2, SessionLock.acquire({ Level = 5 }, SERVER_A, 1, 180)), "BadRecord", "acquire table")
	equal(select(2, SessionLock.commit({ Level = 5 }, SERVER_A, {}, 1, false)), "BadRecord", "commit")
end)

test("commit: only the owner can save; release clears the session", function()
	local record = SessionLock.acquire(nil, SERVER_A, 100, 180)
	local _, refused = SessionLock.commit(record, SERVER_B, { Level = 9 }, 110, false)
	equal(refused, "LockLost", "other server")

	local saved, result = SessionLock.commit(record, SERVER_A, { Level = 2 }, 120, false)
	assert(saved)
	equal(result, "Saved")
	equal((saved.Session :: any).Heartbeat, 120, "heartbeat refreshed")
	equal(saved.Data.Level, 2, "data")

	local released, releaseResult = SessionLock.commit(saved, SERVER_A, { Level = 3 }, 130, true)
	assert(released)
	equal(releaseResult, "Released")
	equal(released.Session, nil, "session cleared")
	equal(released.Data.Level, 3, "data")
end)

test("commit: a deleted record means the lock is lost", function()
	equal(select(2, SessionLock.commit(nil, SERVER_A, {}, 1, false)), "LockLost")
end)

-- ===== MemoryStore =====

test("MemoryStore copies values in and out", function()
	local store = MemoryStore.new()
	local value = { Level = 1 }
	store:update(KEY, function()
		return value
	end)
	value.Level = 99
	equal(store:peek(KEY).Level, 1, "changing the original does not change the store")
end)

test("MemoryStore: returning nil leaves the value unchanged", function()
	local store = MemoryStore.new()
	store:poke(KEY, { Level = 4 })
	local ok = store:update(KEY, function()
		return nil
	end)
	equal(ok, true, "ok")
	equal(store:peek(KEY).Level, 4, "unchanged")
end)

-- ===== ProfileSession =====

test("first join: a new profile is loaded and the lock is held", function()
	local store = MemoryStore.new()
	local options = makeOptions()
	local loaded = ProfileSession.load(store, KEY, 1, SERVER_A, options)
	equal(loaded.Status, "Loaded")
	equal(loaded.IsNew, true, "IsNew")
	equal(store:peek(KEY).Session.ServerId, "server-a", "lock held")
end)

test("save then load again keeps the data", function()
	local store = MemoryStore.new()
	local options = makeOptions()
	local loaded = ProfileSession.load(store, KEY, 1, SERVER_A, options)
	local profile = assert(loaded.Profile)
	profile.Level = 5
	equal(ProfileSession.save(store, KEY, 1, SERVER_A, profile, true, options), "Released", "save + release")

	local again = ProfileSession.load(store, KEY, 1, SERVER_B, options)
	equal(again.Status, "Loaded", "another server can load after release")
	equal(again.IsNew, false, "IsNew")
	equal((again.Profile :: any).Level, 5, "Level kept")
end)

test("a second server waits while the first still has the player, then gives up", function()
	local store = MemoryStore.new()
	local options, clock = makeOptions()
	ProfileSession.load(store, KEY, 1, SERVER_A, options)
	local second = ProfileSession.load(store, KEY, 1, SERVER_B, options)
	equal(second.Status, "Locked")
	equal(clock.slept, options.lockRetryDelay * (options.lockRetries - 1), "waited between tries")
	equal(store:peek(KEY).Session.ServerId, "server-a", "the first server keeps the lock")
end)

test("a second server gets the player once the first releases during the wait", function()
	local store = MemoryStore.new()
	local options = makeOptions()
	local first = ProfileSession.load(store, KEY, 1, SERVER_A, options)
	local profile = assert(first.Profile)
	profile.Exp = 42
	-- While server B waits, server A saves and releases (the player left A).
	local sleep = options.sleep
	options.sleep = function(seconds)
		sleep(seconds)
		ProfileSession.save(store, KEY, 1, SERVER_A, profile, true, options)
	end
	local second = ProfileSession.load(store, KEY, 1, SERVER_B, options)
	equal(second.Status, "Loaded")
	equal((second.Profile :: any).Exp, 42, "sees A's last save")
end)

test("a crashed server's lock is taken over after it goes stale", function()
	local store = MemoryStore.new()
	local options, clock = makeOptions()
	ProfileSession.load(store, KEY, 1, SERVER_A, options)
	clock.now += options.staleSeconds -- server A stopped updating its heartbeat
	local second = ProfileSession.load(store, KEY, 1, SERVER_B, options)
	equal(second.Status, "Loaded")
	equal(second.Stolen, true, "Stolen")
end)

test("after a takeover, the old server can no longer save (no duplicates)", function()
	local store = MemoryStore.new()
	local options, clock = makeOptions()
	local first = ProfileSession.load(store, KEY, 1, SERVER_A, options)
	clock.now += options.staleSeconds
	ProfileSession.load(store, KEY, 1, SERVER_B, options)
	local oldProfile = assert(first.Profile)
	oldProfile.Level = 10
	equal(ProfileSession.save(store, KEY, 1, SERVER_A, oldProfile, false, options), "LockLost")
	equal(store:peek(KEY).Data, nil, "B's record was not overwritten by A")
end)

test("autosave keeps the heartbeat fresh, so the lock is not taken", function()
	local store = MemoryStore.new()
	local options, clock = makeOptions()
	local first = ProfileSession.load(store, KEY, 1, SERVER_A, options)
	clock.now += options.staleSeconds - 10
	equal(ProfileSession.save(store, KEY, 1, SERVER_A, assert(first.Profile), false, options), "Saved")
	clock.now += 20 -- older than staleSeconds since the load, but not since the save
	options.lockRetries = 1
	equal(ProfileSession.load(store, KEY, 1, SERVER_B, options).Status, "Locked")
end)

test("DataStore errors are retried with a growing wait", function()
	local store = MemoryStore.new()
	local options, clock = makeOptions()
	store.failNext = 2
	local loaded = ProfileSession.load(store, KEY, 1, SERVER_A, options)
	equal(loaded.Status, "Loaded")
	equal(clock.slept, 1 + 2, "waited 1 s then 2 s")
end)

test("too many DataStore errors give Error and write nothing", function()
	local store = MemoryStore.new()
	local options = makeOptions()
	store.failNext = 3
	local loaded = ProfileSession.load(store, KEY, 1, SERVER_A, options)
	equal(loaded.Status, "Error")
	equal(loaded.Error ~= nil, true, "error message")
	equal(store:peek(KEY), nil, "nothing written")
end)

test("a failed save returns Error", function()
	local store = MemoryStore.new()
	local options = makeOptions()
	local loaded = ProfileSession.load(store, KEY, 1, SERVER_A, options)
	store.failNext = 3
	equal(ProfileSession.save(store, KEY, 1, SERVER_A, assert(loaded.Profile), false, options), "Error")
end)

test("a save from a newer game version is not overwritten, and the lock is given back", function()
	local store = MemoryStore.new()
	local options = makeOptions()
	store:poke(KEY, { Format = SessionLock.FORMAT, Data = { Version = 999, Level = 7 }, SavedAt = 1 })
	local loaded = ProfileSession.load(store, KEY, 1, SERVER_A, options)
	equal(loaded.Status, "TooNew")
	local stored = store:peek(KEY)
	equal(stored.Data.Level, 7, "data untouched")
	equal(stored.Session, nil, "lock released")
end)

test("an unknown stored value is reported, not overwritten", function()
	local store = MemoryStore.new()
	local options = makeOptions()
	store:poke(KEY, "something else")
	equal(ProfileSession.load(store, KEY, 1, SERVER_A, options).Status, "BadRecord")
	equal(store:peek(KEY), "something else", "untouched")
end)

test("another server taking the lock between two tries is handled", function()
	local store = MemoryStore.new()
	local options = makeOptions()
	options.lockRetries = 1
	-- Server B grabs the record just before A's update runs.
	store.beforeNextUpdate = function(key)
		store:poke(key, (SessionLock.acquire(nil, SERVER_B, options.now(), options.staleSeconds)))
	end
	equal(ProfileSession.load(store, KEY, 1, SERVER_A, options).Status, "Locked")
end)

-- ===== P7-M1: when the DataStore fails =====

-- Server A loads the player, autosaves Level 2, and the player reaches Level 5. Then the save
-- when they leave fails (every try). Returns the store, options, clock and A's profile.
local function failedLeave()
	local store = MemoryStore.new()
	local options, clock = makeOptions()
	local profile = assert(ProfileSession.load(store, KEY, 1, SERVER_A, options).Profile)
	profile.Level = 2
	equal(ProfileSession.save(store, KEY, 1, SERVER_A, profile, false, options), "Saved", "autosave")
	profile.Level = 5
	store.failNext = options.errorRetries
	equal(ProfileSession.save(store, KEY, 1, SERVER_A, profile, true, options), "Error", "leave save")
	return store, options, clock, profile
end

test("a failed leave save keeps the lock and the older data", function()
	local store = failedLeave()
	local stored = store:peek(KEY)
	equal(stored.Data.Level, 2, "the autosave stands")
	equal(stored.Session.ServerId, "server-a", "A still holds the lock")
end)

test("a later try of the leave save writes the newer data and releases the lock", function()
	local store, options, _, profile = failedLeave()
	equal(ProfileSession.save(store, KEY, 1, SERVER_A, profile, true, options), "Released")
	local stored = store:peek(KEY)
	equal(stored.Data.Level, 5, "newest data")
	equal(stored.Session, nil, "lock released")
	equal(ProfileSession.load(store, KEY, 1, SERVER_B, options).Status, "Loaded", "another server can load")
end)

test("while the lock is kept, another server must wait (no duplicates)", function()
	local store, options = failedLeave()
	options.lockRetries = 1
	equal(ProfileSession.load(store, KEY, 1, SERVER_B, options).Status, "Locked")
end)

test("resume: back on the same server, the kept profile is saved and used", function()
	local store, options, _, profile = failedLeave()
	equal(ProfileSession.resume(store, KEY, 1, SERVER_A, profile, options), "Resumed")
	local stored = store:peek(KEY)
	equal(stored.Data.Level, 5, "kept profile written")
	equal(stored.Session.ServerId, "server-a", "lock still held for the player")
end)

test("resume: a plain load instead would bring back the older autosave", function()
	-- Why resume exists: the same server holds the lock, so load succeeds but reads Level 2.
	local store, options = failedLeave()
	local loaded = ProfileSession.load(store, KEY, 1, SERVER_A, options)
	equal(loaded.Status, "Loaded")
	equal((loaded.Profile :: any).Level, 2, "older data")
end)

test("resume: after another server took the stale lock, nothing is overwritten", function()
	local store, options, clock, profile = failedLeave()
	clock.now += options.staleSeconds
	local taken = ProfileSession.load(store, KEY, 1, SERVER_B, options)
	equal(taken.Stolen, true, "B took over")
	equal(ProfileSession.resume(store, KEY, 1, SERVER_A, profile, options), "LoadAgain")
	local stored = store:peek(KEY)
	equal(stored.Data.Level, 2, "B's data stays")
	equal(stored.Session.ServerId, "server-b", "B keeps the lock")
	-- A background try of the old leave save is refused too.
	equal(ProfileSession.save(store, KEY, 1, SERVER_A, profile, true, options), "LockLost", "late try")
	equal(store:peek(KEY).Data.Level, 2, "still B's data")
end)

test("resume: the DataStore still failing gives Error and writes nothing", function()
	local store, options, _, profile = failedLeave()
	store.failNext = options.errorRetries
	equal(ProfileSession.resume(store, KEY, 1, SERVER_A, profile, options), "Error")
	equal(store:peek(KEY).Data.Level, 2, "unchanged")
	equal(store:peek(KEY).Session.ServerId, "server-a", "lock still A's")
end)

test("a lost reply: the release was written, later tries change nothing", function()
	local store = MemoryStore.new()
	local options = makeOptions()
	local profile = assert(ProfileSession.load(store, KEY, 1, SERVER_A, options).Profile)
	profile.Level = 5
	-- The first try is written but reports an error; the next try finds the lock released.
	store.loseReplyNext = 1
	equal(ProfileSession.save(store, KEY, 1, SERVER_A, profile, true, options), "LockLost")
	local stored = store:peek(KEY)
	equal(stored.Data.Level, 5, "the data was written")
	equal(stored.Session, nil, "and released")
	-- Coming back: resume says load again, and the load reads the written data.
	equal(ProfileSession.resume(store, KEY, 1, SERVER_A, profile, options), "LoadAgain", "resume")
	equal((ProfileSession.load(store, KEY, 1, SERVER_A, options).Profile :: any).Level, 5, "load")
end)

test("a lost reply on an autosave still counts as saved", function()
	local store = MemoryStore.new()
	local options = makeOptions()
	local profile = assert(ProfileSession.load(store, KEY, 1, SERVER_A, options).Profile)
	profile.Level = 3
	store.loseReplyNext = 1
	equal(ProfileSession.save(store, KEY, 1, SERVER_A, profile, false, options), "Saved")
	equal(store:peek(KEY).Session.ServerId, "server-a", "lock kept")
end)

test("retryRelease: waits each delay, stops at the first status that is not Error", function()
	local slept = 0
	local statuses = { "Error", "Error", "Released" }
	local tries = 0
	local outcome = ProfileSession.retryRelease({ 5, 10, 20, 30 }, function(seconds)
		slept += seconds
	end, function(): ProfileSession.SaveStatus?
		tries += 1
		return statuses[tries] :: any
	end)
	equal(outcome, "Released")
	equal(tries, 3, "tries")
	equal(slept, 5 + 10 + 20, "waited")
end)

test("retryRelease: LockLost and BadRecord stop the tries", function()
	for _, status in { "LockLost", "BadRecord" } do
		local tries = 0
		local outcome = ProfileSession.retryRelease({ 1, 1, 1 }, function() end, function(): ProfileSession.SaveStatus?
			tries += 1
			return status :: any
		end)
		equal(outcome, status, status)
		equal(tries, 1, status .. " tries")
	end
end)

test("retryRelease: nil cancels; all errors give up after the last delay", function()
	equal(
		ProfileSession.retryRelease({ 1, 1 }, function() end, function()
			return nil
		end),
		"Cancelled",
		"cancelled"
	)
	local tries = 0
	equal(
		ProfileSession.retryRelease({ 1, 2, 3 }, function() end, function(): ProfileSession.SaveStatus?
			tries += 1
			return "Error"
		end),
		"GaveUp",
		"gave up"
	)
	equal(tries, 3, "one try per delay")
end)

test("retryRelease with real saves: the newest data arrives once the DataStore recovers", function()
	local store, options, _, profile = failedLeave()
	-- The first two background tries fail too (each save tries errorRetries times).
	store.failNext = options.errorRetries * 2
	local outcome = ProfileSession.retryRelease({ 5, 10, 20, 30 }, options.sleep, function()
		return ProfileSession.save(store, KEY, 1, SERVER_A, profile, true, options)
	end)
	equal(outcome, "Released")
	equal(store:peek(KEY).Data.Level, 5, "newest data")
	equal(store:peek(KEY).Session, nil, "released")
end)

test("shouldStop: a load stops waiting for another server's lock", function()
	local store = MemoryStore.new()
	local options, clock = makeOptions()
	ProfileSession.load(store, KEY, 1, SERVER_B, options)
	local before = store.updateCount
	options.shouldStop = function()
		return true
	end
	equal(ProfileSession.load(store, KEY, 1, SERVER_A, options).Status, "Locked")
	equal(store.updateCount - before, 1, "one try only")
	equal(clock.slept, 0, "no waiting")
end)

Harness.finish("ProfileSession")
