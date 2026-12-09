--!strict
-- Unit tests for src/server/ServerModules/DevRules.luau. Run: lune run tests/DevRules.spec.luau

local Harness = require("./Harness")
local DevRules = require("../src/server/ServerModules/DevRules")
local ProfileSchema = require("../src/server/ServerModules/ProfileSchema")

local test, equal = Harness.test, Harness.equal

local calls = 0
local FakeService = {
	Ready = { Fire = true }, -- a field that is not a function, like a Signal
}
function FakeService:Init() end
function FakeService:Start() end
function FakeService:Double(value: number): number
	calls += 1
	return value * 2
end

local SERVICES = { FakeService = FakeService }

local function status(overrides: { [string]: any }?): DevRules.StatusInput
	local input: { [string]: any } = {
		Name = "Player1",
		Level = 1,
		Exp = 0,
		StatPoints = 0,
		HunterRank = "Zero",
		Class = "Hunter",
		Power = 100,
		Gold = 0,
		Quest = "FirstSteps",
		QuestStep = 1,
		Cores = {},
		SocketedCore = nil,
		Materials = {},
		Flags = {},
		MemoryOnly = true,
	}
	for key, value in overrides or {} do
		input[key] = value
	end
	return input :: any
end

print("DevRules")

test("findMethod returns a public method of a known service", function()
	local method, problem = DevRules.findMethod(SERVICES, "FakeService", "Double")
	equal(problem, nil, "problem")
	equal((method :: any)(FakeService, 21), 42, "result")
	equal(calls, 1, "calls")
end)

test("findMethod refuses Init and Start, so a service is never started twice", function()
	for _, name in { "Init", "Start" } do
		local method, problem = DevRules.findMethod(SERVICES, "FakeService", name)
		equal(method, nil, name)
		equal(string.find(problem or "", "startup", 1, true) ~= nil, true, name .. " reason")
	end
end)

test("findMethod refuses unknown services, missing methods and fields that are not functions", function()
	equal((DevRules.findMethod(SERVICES, "NoService", "Double")), nil, "unknown service")
	equal((DevRules.findMethod(SERVICES, "FakeService", "Nope")), nil, "missing method")
	equal((DevRules.findMethod(SERVICES, "FakeService", "Ready")), nil, "signal field")
	local method, problem = DevRules.findMethod(SERVICES, 5, nil)
	equal(method, nil, "not names")
	equal(type(problem), "string", "reason")
end)

test("resetInPlace keeps the same table, makes it a new player's profile, and keeps join stats", function()
	local profile: { [string]: any } = ProfileSchema.new(1000) :: any
	profile.Level = 7
	profile.Exp = 55
	profile.HunterRank = "F"
	profile.Flags.TutorialDone = true
	profile.Materials.MagicStone = 9
	profile.Cores = { { Id = "c1", Type = "EchoCore" } }
	profile.SocketedCore = "c1"
	profile.Stats.Joins = 12
	profile.Leftover = "old field"
	local same = profile

	DevRules.resetInPlace(profile, ProfileSchema.new(2000) :: any)

	equal(profile, same, "same table")
	equal(profile.Level, 1, "level")
	equal(profile.Exp, 0, "exp")
	equal(profile.HunterRank, ProfileSchema.STARTING_HUNTER_RANK, "rank")
	equal(profile.Flags.TutorialDone, nil, "flag")
	equal(profile.Materials.MagicStone, nil, "materials")
	equal(#profile.Cores, 0, "cores")
	equal(profile.SocketedCore, nil, "socketed")
	equal(profile.Leftover, nil, "old field")
	equal(profile.Version, ProfileSchema.CURRENT_VERSION, "version")
	equal(profile.Stats.Joins, 12, "joins kept")
	equal(profile.Stats.FirstJoinAt, 1000, "first join kept")
end)

test("describeStatus for a new player", function()
	local lines = DevRules.describeStatus(status())
	equal(#lines, 6, "line count")
	equal(lines[1], "Player1: level 1 (0 EXP, 0 stat point(s)), rank Zero, class Hunter, Power 100, Gold 0", "line 1")
	equal(lines[2], "Quest: FirstSteps, step 1", "quest")
	equal(lines[3], "Cores: none", "cores")
	equal(lines[4], "Materials: none", "materials")
	equal(lines[5], "Flags: none", "flags")
	equal(lines[6], "Saving: memory only (nothing is saved after Stop)", "saving")
end)

test("describeStatus sorts materials and flags, marks the socketed Core, and skips empty entries", function()
	local input: { [string]: any } = status({
		Cores = { { Id = "a", Type = "EchoCore", Quality = 100 }, { Id = "b", Type = "EmberCore", Quality = 104 } },
		SocketedCore = "b",
		Materials = { MonsterRemains = 2, MagicStone = 4, Empty = 0 },
		Flags = { TutorialDone = true, ["QuestDone:FirstSteps"] = true, Off = false },
		MemoryOnly = false,
	}) :: any
	-- A nil in the overrides table would be skipped, so clear these here.
	input.Power = nil
	input.Quest = nil
	input.Class = nil
	local lines = DevRules.describeStatus(input :: any)
	equal(lines[1], "Player1: level 1 (0 EXP, 0 stat point(s)), rank Zero, Power ?, Gold 0", "unknown power")
	equal(lines[2], "Quest: every main quest is done", "all done")
	equal(lines[3], "Cores: EchoCore 100%, EmberCore 104% (socketed)", "cores")
	equal(lines[4], "Materials: MagicStone 4, MonsterRemains 2", "materials")
	equal(lines[5], "Flags: QuestDone:FirstSteps, TutorialDone", "flags")
	equal(lines[6], "Saving: DataStore (changes are saved)", "saving")
end)

test("isPassable accepts plain values and plain tables", function()
	equal(DevRules.isPassable(nil), true, "nil")
	equal(DevRules.isPassable(true), true, "boolean")
	equal(DevRules.isPassable(3), true, "number")
	equal(DevRules.isPassable("x"), true, "string")
	equal(DevRules.isPassable({ 1, 2, { A = "b" } }), true, "nested")
	local shared = { 1 }
	equal(DevRules.isPassable({ shared, shared }), true, "the same table twice is not a loop")
	equal(DevRules.isPassable(ProfileSchema.new(0)), true, "a profile")
end)

test("isPassable refuses functions, threads, loops and odd keys", function()
	equal(DevRules.isPassable(print), false, "function")
	equal(DevRules.isPassable({ Callback = print }), false, "function inside")
	equal(DevRules.isPassable(coroutine.create(function() end)), false, "thread")
	local loop: { [string]: any } = {}
	loop.Self = loop
	equal(DevRules.isPassable(loop), false, "loop")
	equal(DevRules.isPassable({ [true] = 1 }), false, "boolean key")
	local deep: { [string]: any } = {}
	local node = deep
	for _ = 1, 10 do
		node.Next = {}
		node = node.Next
	end
	equal(DevRules.isPassable(deep), false, "too deep")
end)

local function serverStats(overrides: { [string]: any }?): DevRules.ServerStats
	local input: { [string]: any } = {
		WindowSeconds = 10.02,
		Players = 12,
		Runs = 4,
		Enemies = 23,
		Bots = 8,
		HeartbeatFps = 59.94,
		WorstFrameMs = 33.4,
		PhysicsFps = 60,
		MemoryMb = 812.6,
		Instances = 48210,
		SendKbps = 95.25,
		ReceiveKbps = 12.04,
		PullBacks = 2,
	}
	for key, value in overrides or {} do
		input[key] = value
	end
	return input :: any
end

test("describeServerStats prints four lines in a fixed order", function()
	local lines = DevRules.describeServerStats(serverStats())
	equal(#lines, 4, "line count")
	equal(lines[1], "Server stats (last 10 s): 12 player(s), 4 run(s), 23 enemies, 8 bot(s)", "counts")
	equal(lines[2], "Heartbeat 59.9 FPS (worst frame 33 ms), physics 60.0 FPS", "frames")
	equal(lines[3], "Memory 813 MB, 48210 instances, DataSendKbps 95.2, DataReceiveKbps 12.0", "memory and network")
	equal(lines[4], "Movement pull backs since start: 2", "pull backs")
end)

test("statsWarnings is empty when the server keeps up", function()
	equal(#DevRules.statsWarnings(serverStats()), 0, "no warnings")
	local limits = DevRules.STATS_LIMITS
	local edge = serverStats({
		HeartbeatFps = limits.MinHeartbeatFps,
		WorstFrameMs = limits.MaxWorstFrameMs,
		PhysicsFps = limits.MinPhysicsFps,
	})
	equal(#DevRules.statsWarnings(edge), 0, "exactly at the limits is fine")
end)

test("statsWarnings names each number that is out of range", function()
	local warnings =
		DevRules.statsWarnings(serverStats({ HeartbeatFps = 41.26, WorstFrameMs = 250.4, PhysicsFps = 30 }))
	equal(#warnings, 3, "three warnings")
	equal(warnings[1], "heartbeat 41.3 FPS is below 50", "heartbeat")
	equal(warnings[2], "a frame took 250 ms (over 100)", "worst frame")
	equal(warnings[3], "physics 30.0 FPS is below 50", "physics")
	local first = DevRules.statsWarnings(serverStats({ WindowSeconds = 0, HeartbeatFps = 0, WorstFrameMs = 0 }))
	equal(#first, 0, "no heartbeat numbers yet: no heartbeat warning")
end)

test("statsInterval: once, stop, or a repeat kept within the limits", function()
	equal(DevRules.statsInterval(nil), nil, "nothing: print once")
	equal(DevRules.statsInterval("10"), nil, "a string is not a number")
	equal(DevRules.statsInterval(0 / 0), nil, "NaN")
	equal(DevRules.statsInterval(0), 0, "0 stops")
	equal(DevRules.statsInterval(-1), 0, "below 0 stops")
	equal(DevRules.statsInterval(3), DevRules.STATS_MIN_INTERVAL, "too often")
	equal(DevRules.statsInterval(500), DevRules.STATS_MAX_INTERVAL, "too rare")
	equal(DevRules.statsInterval(math.huge), DevRules.STATS_MAX_INTERVAL, "infinity")
	equal(DevRules.statsInterval(10.7), 10, "whole seconds")
end)

Harness.finish("DevRules")
