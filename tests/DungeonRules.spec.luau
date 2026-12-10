--!strict
-- Unit tests for src/shared/Dungeon/DungeonRules.luau and the real DungeonConfig / RankConfig.
-- Run: lune run tests/DungeonRules.spec.luau

local Harness = require("./Harness")
local DungeonRules = require("../src/shared/Dungeon/DungeonRules")
local DungeonConfig = require("../src/shared/Config/DungeonConfig")
local RankConfig = require("../src/shared/Config/RankConfig")
local BotConfig = require("../src/shared/Config/BotConfig")
local CoreConfig = require("../src/shared/Config/CoreConfig")
local ProgressionConfig = require("../src/shared/Config/ProgressionConfig")
local ClassConfig = require("../src/shared/Config/ClassConfig")

local test, equal = Harness.test, Harness.equal

-- Enemy types DungeonService can spawn (EnemyService:SpawnEnemy).
local SPAWNABLE = {
	Grunt = true,
	HollowWarden = true,
	RiftImp = true,
	RiftWhelp = true,
	TrialSentinel = true,
	RiftSpitter = true,
	RiftHound = true,
	-- P6-M6: the C Rank enemies (in the test arena now, in the C Rank dungeon from P6-M7).
	ShieldBrute = true,
	RiftCaster = true,
	-- P6-M8: the C boss.
	RiftTyrant = true,
}
-- Bosses and their DetectRange (EnemyConfig cannot be loaded here: it uses Roblox types).
local BOSS_DETECT_RANGE = { HollowWarden = 30, RiftWhelp = 24, TrialSentinel = 28, RiftTyrant = 30 }

local function goodFacts(): DungeonRules.EntryFacts
	return {
		Loaded = true,
		InRun = false,
		Alive = true,
		Distance = 5,
		MaxDistance = 16,
		CoolingDown = false,
		Power = 120,
		FreeSlot = true,
	}
end

print("DungeonRules")

test("a ready player may enter", function()
	local ok, reason = DungeonRules.checkEntry(goodFacts(), 100)
	equal(ok, true, "ok")
	equal(reason, nil, "reason")
end)

test("Power exactly at the minimum is enough", function()
	local facts = goodFacts()
	facts.Power = 100
	equal(DungeonRules.checkEntry(facts, 100), true)
end)

test("each problem gives its reason", function()
	type Case = { Reason: string, Change: (facts: DungeonRules.EntryFacts) -> () }
	local nan = 0 / 0
	local cases: { Case } = {
		{
			Reason = "NotLoaded",
			Change = function(f)
				f.Loaded = false
			end,
		},
		{
			Reason = "NotLoaded",
			Change = function(f)
				f.Power = nil
			end,
		},
		{
			Reason = "InRun",
			Change = function(f)
				f.InRun = true
			end,
		},
		{
			Reason = "Dead",
			Change = function(f)
				f.Alive = false
			end,
		},
		{
			Reason = "TooFar",
			Change = function(f)
				f.Distance = 30
			end,
		},
		{
			Reason = "TooFar",
			Change = function(f)
				f.Distance = nan
			end,
		},
		{
			Reason = "TooFar",
			Change = function(f)
				f.Distance = math.huge
			end,
		},
		{
			Reason = "Cooldown",
			Change = function(f)
				f.CoolingDown = true
			end,
		},
		{
			Reason = "LowPower",
			Change = function(f)
				f.Power = 99
			end,
		},
		{
			Reason = "LowPower",
			Change = function(f)
				f.Power = nan
			end,
		},
		{
			Reason = "Full",
			Change = function(f)
				f.FreeSlot = false
			end,
		},
		{
			Reason = "NotLeader",
			Change = function(f)
				f.NotPartyLeader = true
			end,
		},
	}
	for _, case in cases do
		local facts = goodFacts()
		case.Change(facts)
		local ok, reason = DungeonRules.checkEntry(facts, 100)
		equal(ok, false, case.Reason .. " ok")
		equal(reason, case.Reason, "reason")
	end
end)

test("the first problem wins: loading before being in a run before low Power", function()
	local facts = goodFacts()
	facts.Loaded = false
	facts.InRun = true
	facts.Power = 1
	local _, reason = DungeonRules.checkEntry(facts, 100)
	equal(reason, "NotLoaded")
	facts.Loaded = true
	_, reason = DungeonRules.checkEntry(facts, 100)
	equal(reason, "InRun")
	facts.InRun = false
	_, reason = DungeonRules.checkEntry(facts, 100)
	equal(reason, "LowPower")
end)

test("a party member must be the leader to open a Gate, checked before the rest", function()
	local facts = goodFacts()
	facts.NotPartyLeader = false
	equal(DungeonRules.checkEntry(facts, 100), true, "leader or no party")
	facts.NotPartyLeader = true
	facts.Alive = false
	facts.Power = 1
	local _, reason = DungeonRules.checkEntry(facts, 100)
	equal(reason, "NotLeader")
	facts.InRun = true
	_, reason = DungeonRules.checkEntry(facts, 100)
	equal(reason, "InRun", "being in a run comes first")
end)

test("party members who pass come along, the others stay behind with the reason", function()
	local far = goodFacts()
	far.Distance = 99
	local weak = goodFacts()
	weak.Power = 50
	local busy = goodFacts()
	busy.InRun = true
	local taken, left = DungeonRules.splitParty({
		{ Id = 11, Facts = goodFacts() },
		{ Id = 12, Facts = far },
		{ Id = -3, Facts = weak },
		{ Id = 14, Facts = busy },
		{ Id = 15, Facts = goodFacts() },
	}, 100)
	equal(#taken, 2, "taken")
	equal(taken[1], 11)
	equal(taken[2], 15, "order kept")
	equal(#left, 3, "left behind")
	equal(left[1].Id, 12)
	equal(left[1].Reason, "TooFar")
	equal(left[2].Id, -3)
	equal(left[2].Reason, "LowPower")
	equal(left[3].Reason, "InRun")
end)

test("a member's own slot and leader flags do not keep them behind", function()
	local facts = goodFacts()
	facts.FreeSlot = false
	facts.NotPartyLeader = true
	local taken, left = DungeonRules.splitParty({ { Id = 1, Facts = facts } }, 100)
	equal(#taken, 1)
	equal(#left, 0)
	equal(facts.FreeSlot, false, "the caller's facts are not changed")
	local none, noneLeft = DungeonRules.splitParty({}, 100)
	equal(#none, 0)
	equal(#noneLeft, 0)
end)

test("a NaN distance keeps a member behind", function()
	local facts = goodFacts()
	facts.Distance = 0 / 0
	local taken, left = DungeonRules.splitParty({ { Id = 1, Facts = facts } }, 100)
	equal(#taken, 0)
	equal(left[1].Reason, "TooFar")
end)

test("enemies scale with the players who entered", function()
	local scaling = { HealthPerExtraPlayer = 0.6, DamagePerExtraPlayer = 0.1, BotWeight = 0.5 }
	local health, damage = DungeonRules.enemyScale(1, 0, scaling)
	equal(health, 1, "solo health")
	equal(damage, 1, "solo damage")
	health, damage = DungeonRules.enemyScale(4, 0, scaling)
	equal(math.abs(health - 2.8) < 1e-9, true, "four players: health x2.8")
	equal(math.abs(damage - 1.3) < 1e-9, true, "four players: damage x1.3")
	health = DungeonRules.enemyScale(1, 2, scaling)
	equal(math.abs(health - 1.6) < 1e-9, true, "two bots count as one player")
	health, damage = DungeonRules.enemyScale(0, 0, scaling)
	equal(health, 1, "never below one player")
	equal(damage, 1)
	health = DungeonRules.enemyScale(0 / 0, -3, scaling)
	equal(health, 1, "NaN players and negative bots count as one player")
end)

test("a run starts, becomes active and ends", function()
	equal(DungeonRules.nextState("Starting", "Ready"), "Active", "ready")
	equal(DungeonRules.nextState("Active", "Cleared"), "Cleared", "cleared")
	equal(DungeonRules.nextState("Cleared", "Left"), "Ended", "left after clearing")
	for _, outcome in { "Failed", "Left", "TimedOut", "Disconnected", "Cancelled" } do
		equal(DungeonRules.nextState("Starting", outcome :: any), "Ended", "starting " .. outcome)
		equal(DungeonRules.nextState("Active", outcome :: any), "Ended", "active " .. outcome)
		equal(DungeonRules.nextState("Cleared", outcome :: any), "Ended", "cleared " .. outcome)
	end
end)

test("outcomes that do not apply are ignored", function()
	equal(DungeonRules.nextState("Active", "Ready"), nil, "ready twice")
	equal(DungeonRules.nextState("Starting", "Cleared"), nil, "cleared before entering")
	equal(DungeonRules.nextState("Cleared", "Cleared"), nil, "cleared twice")
	equal(DungeonRules.nextState("Cleared", "Ready"), nil, "ready after clearing")
	for _, outcome in { "Ready", "Cleared", "Failed", "Left", "TimedOut", "Disconnected", "Cancelled", "Closed" } do
		equal(DungeonRules.nextState("Ended", outcome :: any), nil, "after end " .. outcome)
	end
end)

test("only a cleared run can be closed", function()
	equal(DungeonRules.nextState("Cleared", "Closed"), "Ended", "cleared")
	equal(DungeonRules.nextState("Active", "Closed"), nil, "active")
	equal(DungeonRules.nextState("Starting", "Closed"), nil, "starting")
end)

test("a run ends exactly once when several endings arrive together", function()
	local state: DungeonRules.SessionState = "Active"
	local endings = 0
	for _, outcome in { "Failed", "Disconnected", "Left", "TimedOut", "Failed" } do
		local nextState = DungeonRules.nextState(state, outcome :: any)
		if nextState then
			state = nextState
			if DungeonRules.isEnded(state) then
				endings += 1
			end
		end
	end
	equal(endings, 1, "endings")
	equal(DungeonRules.isEnded(state), true, "ended")
end)

test("rooms without enemies start cleared", function()
	local progress = DungeonRules.newProgress({ 0, 2, 4, 0 })
	equal(progress.Cleared[1], true, "entry")
	equal(progress.Cleared[2], false, "hall")
	equal(progress.Cleared[3], false, "barracks")
	equal(progress.Cleared[4], true, "empty last room")
	equal(DungeonRules.currentRoom(progress), 2, "current")
	equal(DungeonRules.allCleared(progress), false, "not all")
end)

test("the defeat that empties a room clears it exactly once", function()
	local progress = DungeonRules.newProgress({ 0, 2, 1 })
	equal(DungeonRules.enemyDefeated(progress, 2), false, "first of two")
	equal(progress.Alive[2], 1, "one left")
	equal(DungeonRules.enemyDefeated(progress, 2), true, "second clears")
	equal(DungeonRules.enemyDefeated(progress, 2), false, "a repeat does not clear again")
	equal(progress.Alive[2], 0, "never below 0")
	equal(DungeonRules.currentRoom(progress), 3, "next room")
	equal(DungeonRules.enemyDefeated(progress, 3), true, "last room")
	equal(DungeonRules.allCleared(progress), true, "all cleared")
	equal(DungeonRules.currentRoom(progress), nil, "no current room")
end)

test("unknown and already cleared rooms change nothing", function()
	local progress = DungeonRules.newProgress({ 0, 1 })
	equal(DungeonRules.enemyDefeated(progress, 1), false, "empty room")
	equal(DungeonRules.enemyDefeated(progress, 9), false, "unknown room")
	equal(progress.Alive[1], 0, "still 0")
	equal(DungeonRules.currentRoom(progress), 2, "still room 2")
end)

test("a later room's enemy counts for its own room", function()
	local progress = DungeonRules.newProgress({ 0, 2, 2 })
	equal(DungeonRules.enemyDefeated(progress, 3), false, "room 3 first")
	equal(progress.Alive[3], 1, "room 3 count")
	equal(progress.Alive[2], 2, "room 2 untouched")
	equal(DungeonRules.currentRoom(progress), 2, "still fighting room 2")
end)

test("strange counts are made whole and never negative", function()
	local progress = DungeonRules.newProgress({ -3, 2.7 })
	equal(progress.Alive[1], 0, "negative")
	equal(progress.Cleared[1], true, "negative is empty")
	equal(progress.Alive[2], 2, "fraction")
	equal(#DungeonRules.newProgress({}).Alive, 0, "no rooms")
	equal(DungeonRules.allCleared(DungeonRules.newProgress({})), true, "no rooms is cleared")
end)

test("free area numbers", function()
	equal(DungeonRules.freeSlot({}, 3), 1, "empty")
	equal(DungeonRules.freeSlot({ [1] = true, [2] = true }, 3), 3, "next")
	equal(DungeonRules.freeSlot({ [1] = true, [3] = true }, 3), 2, "gap")
	equal(DungeonRules.freeSlot({ [1] = true, [2] = true, [3] = true }, 3), nil, "full")
	equal(DungeonRules.freeSlot({}, 0), nil, "no areas")
	equal(DungeonRules.slotOffset(1, 800), 0, "first")
	equal(DungeonRules.slotOffset(3, 800), 1600, "third")
end)

test("rooms follow each other with a corridor between them", function()
	local centres = DungeonRules.roomCentres({ { X = 30, Z = 36 }, { X = 40, Z = 56 }, { X = 20, Z = 20 } }, 16)
	equal(#centres, 3, "count")
	equal(centres[1], 0, "first")
	equal(centres[2], -(18 + 16 + 28), "second")
	equal(centres[3], centres[2] - (28 + 16 + 10), "third")
	equal(#DungeonRules.roomCentres({}, 16), 0, "no rooms")
end)

test("inside a room", function()
	local size = { X = 20, Z = 30 }
	equal(DungeonRules.isInsideRoom(size, 0, 0, 4), true, "centre")
	equal(DungeonRules.isInsideRoom(size, 6, -11, 4), true, "corner inside the margin")
	equal(DungeonRules.isInsideRoom(size, 7, 0, 4), false, "too close to a side wall")
	equal(DungeonRules.isInsideRoom(size, 0, 12, 4), false, "too close to the back wall")
end)

test("timer text", function()
	equal(DungeonRules.timeLeft(100, 40), 60, "left")
	equal(DungeonRules.timeLeft(100, 140), 0, "never below 0")
	equal(DungeonRules.formatClock(0), "0:00", "zero")
	equal(DungeonRules.formatClock(59.2), "1:00", "rounds up")
	equal(DungeonRules.formatClock(61), "1:01", "minute")
	equal(DungeonRules.formatClock(900), "15:00", "fifteen")
	equal(DungeonRules.formatClock(-5), "0:00", "negative")
end)

-- P5-M4: a fake nextInteger that returns `picks` in order and checks each is in range.
local function fakeRandom(picks: { number }): ((number, number) -> number, () -> number)
	local used = 0
	local function nextInteger(min: number, max: number): number
		used += 1
		local pick = picks[used]
		assert(pick ~= nil, `nextInteger call {used} has no pick`)
		assert(pick >= min and pick <= max, `pick {pick} is not from {min} to {max}`)
		return pick
	end
	return nextInteger, function()
		return used
	end
end

local function layoutRoom(name: string, enemies: { any }, groups: { { any } }?): DungeonRules.LayoutRoom
	return { Name = name, Size = { X = 40, Z = 40 }, Enemies = enemies, Groups = groups }
end

local function roomNames(rooms: { DungeonRules.LayoutRoom }): string
	local names = {}
	for _, room in rooms do
		table.insert(names, room.Name)
	end
	return table.concat(names, ",")
end

test("rollRooms keeps a fixed layout as it is, in new tables (P5-M4)", function()
	local grunt = { Type = "Grunt", X = 0, Z = 0 }
	local rooms = { layoutRoom("A", {}), layoutRoom("B", { grunt }), layoutRoom("C", { grunt }) }
	local nextInteger, calls = fakeRandom({})
	local rolled = DungeonRules.rollRooms(rooms, nil, nextInteger)
	equal(roomNames(rolled), "A,B,C", "same order")
	equal(calls(), 0, "nothing rolled")
	equal(rolled[2] ~= rooms[2], true, "a copy")
	equal(rolled[2].Enemies[1], grunt, "same enemies")
end)

test("rollRooms picks different middle rooms in a random order (P5-M4)", function()
	local rooms = {
		layoutRoom("A", {}),
		layoutRoom("B", {}),
		layoutRoom("C", {}),
		layoutRoom("D", {}),
		layoutRoom("E", {}),
	}
	-- From B, C, D the 3rd (D); from B, C the 1st (B).
	local nextInteger, calls = fakeRandom({ 3, 1 })
	local rolled = DungeonRules.rollRooms(rooms, 2, nextInteger)
	equal(roomNames(rolled), "A,D,B,E", "first and last stay, two middle rooms")
	equal(calls(), 2, "one roll per middle room")
	-- Asking for more middle rooms than there are uses each once.
	local allInteger = fakeRandom({ 1, 1, 1 })
	equal(roomNames(DungeonRules.rollRooms(rooms, 9, allInteger)), "A,B,C,D,E", "every room once")
	-- Two rooms or fewer: nothing to pick.
	local twoInteger, twoCalls = fakeRandom({})
	equal(roomNames(DungeonRules.rollRooms({ rooms[1], rooms[5] }, 2, twoInteger)), "A,E", "two rooms")
	equal(twoCalls(), 0, "nothing rolled for two rooms")
end)

test("rollRooms gives a room one of its groups and leaves the config alone (P5-M4)", function()
	local groupA = { { Type = "Grunt", X = 0, Z = 0 } }
	local groupB = { { Type = "RiftHound", X = 0, Z = 0 }, { Type = "Grunt", X = 4, Z = 0 } }
	local rooms = { layoutRoom("Entry", {}), layoutRoom("Fight", {}, { groupA, groupB }), layoutRoom("Boss", {}) }
	local rolled = DungeonRules.rollRooms(rooms, nil, (fakeRandom({ 2 })))
	equal(rolled[2].Enemies, groupB, "the second group")
	equal(rolled[2].Groups, nil, "a rolled room has no Groups")
	equal(#rooms[2].Enemies, 0, "the config room keeps empty Enemies")
	equal(rooms[2].Groups ~= nil, true, "the config room keeps its Groups")
	equal(#DungeonRules.roomGroups(rooms[2]), 2, "roomGroups gives the Groups")
	equal(DungeonRules.roomGroups(rooms[1])[1], rooms[1].Enemies, "or else the Enemies")
end)

test("checkLayouts finds broken layouts (P5-M4)", function()
	equal(#DungeonRules.checkLayouts(DungeonConfig.Dungeons :: any), 0, "real config")
	local grunt = { Type = "Grunt", X = 0, Z = 0 }
	local three = { layoutRoom("A", {}), layoutRoom("B", { grunt }), layoutRoom("C", { grunt }) }
	local bad = {
		TooMany = { MiddleRooms = 2, Rooms = three },
		Zero = { MiddleRooms = 0, Rooms = three },
		Half = { MiddleRooms = 0.5, Rooms = three },
		Both = { Rooms = { layoutRoom("A", {}), layoutRoom("B", { grunt }, { { grunt } }) } },
		NoGroups = { Rooms = { layoutRoom("A", {}), layoutRoom("B", {}, {}) } },
		EmptyGroup = { Rooms = { layoutRoom("A", {}), layoutRoom("B", {}, { { grunt }, {} }) } },
		Fine = { MiddleRooms = 1, Rooms = three },
	}
	local problems = DungeonRules.checkLayouts(bad :: any)
	equal(#problems, 6, table.concat(problems, "; "))
end)

test("the D Rank Gate rolls good layouts every time (P5-M4)", function()
	local dungeon = DungeonConfig.Dungeons.GrayboxD
	equal(dungeon.MiddleRooms, 2, "two of the middle rooms per run")
	local first, last = dungeon.Rooms[1], dungeon.Rooms[#dungeon.Rooms]
	local seen: { [string]: boolean } = {}
	local groupsSeen: { [any]: boolean } = {}
	math.randomseed(5)
	local function nextInteger(min: number, max: number): number
		return math.random(min, max)
	end
	for roll = 1, 300 do
		local rolled = DungeonRules.rollRooms(dungeon.Rooms :: any, dungeon.MiddleRooms, nextInteger)
		equal(#rolled, 4, `roll {roll} has four rooms`)
		equal(rolled[1].Name, first.Name, "the entry first")
		equal(rolled[4].Name, last.Name, "the boss room last")
		equal(rolled[2].Name ~= rolled[3].Name, true, `roll {roll}: two different middle rooms`)
		for index = 2, 3 do
			local room = rolled[index]
			equal(#room.Enemies > 0, true, `roll {roll}: {room.Name} has enemies`)
			equal(room.Groups, nil, "no Groups left")
			seen[`{index}:{room.Name}`] = true
			groupsSeen[room.Enemies] = true
		end
	end
	-- Every middle room comes up in both places, and every group comes up.
	local groups = 0
	for index = 2, #dungeon.Rooms - 1 do
		local room = dungeon.Rooms[index]
		equal(seen[`2:{room.Name}`] and seen[`3:{room.Name}`], true, `{room.Name} in both places`)
		for _, group in DungeonRules.roomGroups(room :: any) do
			groups += 1
			equal(groupsSeen[group], true, `{room.Name} group {groups} came up`)
		end
	end
	equal(groups >= 6, true, "at least six groups")
end)

test("the first choices give the D Gate's layout from before P5-M4 (Studio fixed layouts)", function()
	local dungeon = DungeonConfig.Dungeons.GrayboxD
	local function first(min: number, _max: number): number
		return min
	end
	local rolled = DungeonRules.rollRooms(dungeon.Rooms :: any, dungeon.MiddleRooms, first)
	equal(roomNames(rolled), "Entry,Hall,Barracks,Boss Arena", "the P3a-M2 rooms")
	local function types(room: DungeonRules.LayoutRoom): string
		local names = {}
		for _, placement in room.Enemies do
			table.insert(names, placement.Type)
		end
		return table.concat(names, ",")
	end
	equal(types(rolled[2]), "Grunt,RiftHound", "the P4-M6 Hall")
	equal(types(rolled[3]), "Grunt,Grunt,RiftSpitter,RiftSpitter", "the P4-M6 Barracks")
	equal(types(rolled[4]), "HollowWarden", "the boss")
end)

test("rollRule gives a rule only when the chance roll hits (P5-M5)", function()
	local special = { Chance = 0.1, Rules = { "Frenzy", "Other" } }
	local function number(value: number): () -> number
		return function(): number
			return value
		end
	end
	local nextInteger, calls = fakeRandom({ 2 })
	equal(DungeonRules.rollRule(special, number(0.05), nextInteger), "Other", "hit: the second rule")
	equal(calls(), 1, "one pick")
	local missInteger, missCalls = fakeRandom({})
	equal(DungeonRules.rollRule(special, number(0.1), missInteger), nil, "0.1 is not below 0.1")
	equal(DungeonRules.rollRule(special, number(0.99), missInteger), nil, "miss")
	equal(missCalls(), 0, "no pick on a miss")
	equal(DungeonRules.rollRule(nil, number(0), missInteger), nil, "no Special")
	equal(DungeonRules.rollRule({ Chance = 1, Rules = {} }, number(0), missInteger), nil, "no rules")
end)

test("ruleWalkSpeed is faster, but never above the cap or slower (P5-M5)", function()
	equal(math.abs(DungeonRules.ruleWalkSpeed(12, 1.2, 15) - 14.4) < 1e-9, true, "12 x 1.2")
	equal(DungeonRules.ruleWalkSpeed(10, 1.2, 15), 12, "10 x 1.2")
	equal(DungeonRules.ruleWalkSpeed(15, 1.2, 15), 15, "capped")
	equal(DungeonRules.ruleWalkSpeed(16, 1.2, 15), 16, "already above the cap: unchanged")
	equal(DungeonRules.ruleWalkSpeed(12, 1, 15), 12, "no change")
	equal(DungeonRules.ruleWalkSpeed(12, 0.5, 15), 12, "never slower")
end)

test("describeRule says what a rule does (P5-M5)", function()
	equal(
		DungeonRules.describeRule({ DisplayName = "Frenzy", EnemySpeed = 1.2, MaterialBonus = 0.5 }),
		"Enemies move 20% faster · Materials +50%",
		"Frenzy"
	)
	equal(
		DungeonRules.describeRule({ DisplayName = "Rich", EnemySpeed = 1, MaterialBonus = 0.25 }),
		"Materials +25%",
		"bonus only"
	)
	equal(DungeonRules.describeRule({ DisplayName = "Calm", EnemySpeed = 1, MaterialBonus = 0 }), "", "nothing")
end)

test("checkSpecial finds broken rules (P5-M5)", function()
	local real = DungeonRules.checkSpecial(
		DungeonConfig.Dungeons :: any,
		DungeonConfig.SpecialRules,
		DungeonConfig.SpecialRollSeconds
	)
	equal(#real, 0, "real config: " .. table.concat(real, "; "))
	local rules = {
		Good = { DisplayName = "Good", EnemySpeed = 1.2, MaterialBonus = 0.5 },
		NoName = { DisplayName = "", EnemySpeed = 1.2, MaterialBonus = 0.5 },
		TooFast = { DisplayName = "Fast", EnemySpeed = 3, MaterialBonus = 0 },
		Greedy = { DisplayName = "Greedy", EnemySpeed = 1, MaterialBonus = 5 },
		Nothing = { DisplayName = "Nothing", EnemySpeed = 1, MaterialBonus = 0 },
	}
	local dungeons = {
		Fine = { Special = { Chance = 0.1, Rules = { "Good" } } },
		Plain = {},
		Never = { Special = { Chance = 0, Rules = { "Good" } } },
		Empty = { Special = { Chance = 0.5, Rules = {} } },
		Ghost = { Special = { Chance = 0.5, Rules = { "Ghost" } } },
	}
	local problems = DungeonRules.checkSpecial(dungeons :: any, rules :: any, 5)
	-- Roll time, NoName, TooFast, Greedy, Nothing, Never, Empty, Ghost.
	equal(#problems, 8, table.concat(problems, "; "))
end)

test("the D Rank Gate is sometimes a Frenzy Gate; teaching Gates never are (P5-M5)", function()
	local special = DungeonConfig.Dungeons.GrayboxD.Special
	equal(special ~= nil, true, "the D Gate has Special")
	equal((special :: any).Chance, 0.1, "10% per roll (GDD §17.8)")
	equal((special :: any).Rules[1], "Frenzy", "Frenzy")
	local frenzy = DungeonConfig.SpecialRules.Frenzy
	equal(frenzy.EnemySpeed, 1.2, "enemies 20% faster")
	equal(frenzy.MaterialBonus, 0.5, "50% more materials")
	equal(DungeonConfig.Dungeons.Tutorial.Special, nil, "the Tutorial Gate stays normal")
	equal(DungeonConfig.Dungeons.TrialF.Special, nil, "the F Rank trial stays normal")
	-- Roblox characters walk at 16 by default; a Frenzy enemy must stay slower.
	equal(DungeonConfig.MaxEnemyWalkSpeed < 16, true, "players can walk away")
	equal(DungeonConfig.SpecialRollSeconds >= 60, true, "a rule lasts long enough to use")
end)

print("DungeonConfig")

test("every dungeon has a known rank, rooms and spawnable enemies", function()
	local count = 0
	for id, dungeon in DungeonConfig.Dungeons do
		count += 1
		equal(RankConfig.Gates[dungeon.Rank] ~= nil, true, id .. " rank")
		equal(#dungeon.Rooms >= 1, true, id .. " rooms")
		equal(#dungeon.Rooms[1].Enemies, 0, id .. " the first room (exit portal) is safe")
		equal(dungeon.Rooms[1].Groups, nil, id .. " the first room has no enemy groups (P5-M4)")
		local fights = 0
		for _, room in dungeon.Rooms do
			if #room.Enemies > 0 or room.Groups ~= nil then
				fights += 1
			end
		end
		equal(fights >= 1, true, id .. " has something to fight")
		for _, room in dungeon.Rooms do
			for _, group in DungeonRules.roomGroups(room :: any) do
				for _, placement in group do
					equal(SPAWNABLE[placement.Type] == true, true, `{id} {room.Name} {placement.Type}`)
				end
			end
		end
	end
	equal(count >= 1, true, "at least one dungeon")
end)

test("room hints are short text (P4-M3)", function()
	local hints = 0
	for id, dungeon in DungeonConfig.Dungeons do
		for _, room in dungeon.Rooms do
			local hint = room.Hint
			if hint ~= nil then
				hints += 1
				equal(type(hint) == "string" and #hint > 0, true, `{id} {room.Name} hint is text`)
				equal(#hint <= DungeonConfig.MaxHintLength, true, `{id} {room.Name} hint is {#hint} long`)
			end
		end
	end
	equal(hints >= 4, true, "the Tutorial Gate has a hint in every room")
	equal(RankConfig.Gates[DungeonConfig.Dungeons.Tutorial.Rank].MinPower, 0, "anyone may enter")
end)

test("a trial promotes to a real rank, never the first (P4-M5)", function()
	local rankIds = {}
	for _, rank in RankConfig.Hunter do
		table.insert(rankIds, rank.Id)
	end
	equal(#DungeonRules.checkPromotions(DungeonConfig.Dungeons :: any, rankIds), 0, "real config")
	local bad = {
		Ghost = { PromotesTo = "G" },
		First = { PromotesTo = "Zero" },
		Plain = {},
	}
	local problems = DungeonRules.checkPromotions(bad :: any, rankIds)
	equal(#problems, 2, "unknown rank and first rank: " .. table.concat(problems, "; "))
end)

test("the F Rank trial promotes to F and needs the tutorial Core or a level (P4-M5)", function()
	local trial = DungeonConfig.Dungeons.TrialF
	equal(trial ~= nil, true, "the trial exists")
	equal(trial.PromotesTo, "F", "promotes to F")
	equal(RankConfig.Hunter[2].Id, "F", "F is the rank after Rank Zero")
	local minPower = RankConfig.Gates[trial.Rank].MinPower
	local base = ProgressionConfig.Power.Base
	equal(minPower > base, true, "a brand-new character cannot enter")
	equal(minPower <= base + CoreConfig.Cores.EchoCore.Power, true, "the Echo Core is enough")
	equal(minPower <= base + ProgressionConfig.Power.PerLevel, true, "one level is enough")
	for _, room in trial.Rooms do
		equal(type(room.Hint), "string", `{room.Name} has a hint`)
	end
end)

test("the D Rank Gate has all three regular enemy types (P4-M6)", function()
	local found = {}
	for _, room in DungeonConfig.Dungeons.GrayboxD.Rooms do
		for _, group in DungeonRules.roomGroups(room :: any) do
			for _, placement in group do
				found[placement.Type] = true
			end
		end
	end
	for _, enemyType in { "Grunt", "RiftSpitter", "RiftHound" } do
		equal(found[enemyType], true, enemyType)
	end
end)

test("the C Rank Gate: 3 of 4 middle rooms, a C enemy in every group, Frenzy allowed (P6-M7)", function()
	local dungeon = DungeonConfig.Dungeons.GrayboxC
	equal(dungeon ~= nil, true, "the C Gate exists")
	equal(dungeon.Rank, "C", "rank")
	equal(dungeon.MiddleRooms, 3, "3 middle rooms per run")
	equal(#dungeon.Rooms - 2, 4, "4 middle rooms to pick from")
	local C_ENEMIES = { ShieldBrute = true, RiftCaster = true }
	local found = {}
	for index = 2, #dungeon.Rooms - 1 do
		local room = dungeon.Rooms[index]
		equal(room.Groups ~= nil, true, `{room.Name} has enemy groups`)
		for groupIndex, group in DungeonRules.roomGroups(room :: any) do
			local hasC = false
			for _, placement in group do
				found[placement.Type] = true
				hasC = hasC or C_ENEMIES[placement.Type] == true
			end
			equal(hasC, true, `{room.Name} group {groupIndex} has a C Rank enemy`)
		end
	end
	equal(found.ShieldBrute, true, "Shield Brute")
	equal(found.RiftCaster, true, "Rift Caster")
	local special = dungeon.Special
	equal(special ~= nil and special.Rules[1] == "Frenzy", true, "Frenzy allowed (GDD §17.9)")
	-- A run: the entry, 3 different middle rooms, the boss arena last.
	local nextInteger = fakeRandom({ 4, 1, 2, 1, 2, 1 })
	local rolled = DungeonRules.rollRooms(dungeon.Rooms :: any, dungeon.MiddleRooms, nextInteger)
	equal(#rolled, 5, "five rooms per run")
	equal(rolled[1].Name, "Entry", "entry first")
	equal(rolled[5].Name, "Boss Arena", "boss last")
	equal(rolled[5].Enemies[1].Type, "RiftTyrant", "the C boss (P6-M8)")
	local seen = {}
	for index = 2, 4 do
		equal(seen[rolled[index].Name], nil, `{rolled[index].Name} only once`)
		seen[rolled[index].Name] = true
		equal(#rolled[index].Enemies > 0, true, `{rolled[index].Name} got a group`)
	end
end)

test("the C Gate needs 350 Power: after the Class Trial, not right after quest 3 (P6-M7)", function()
	local power = ProgressionConfig.Power
	local function powerAt(level: number, core: number): number
		-- Every attribute point spent (P2-M3); one Monster Core socketed (P4-M4).
		local points = ProgressionConfig.StatPointsPerLevel * (level - 1)
		return power.Base + power.PerLevel * (level - 1) + power.PerAttributePoint * points + core
	end
	local core = CoreConfig.Cores.EchoCore.Power
	local minPower = RankConfig.Gates.C.MinPower
	equal(minPower, 350, "GDD §17.9")
	equal(powerAt(5, core) < minPower, true, "level 5 with a Core (about quest 3) cannot enter yet")
	equal(powerAt(8, core) >= minPower, true, "level 8 with a Core (the Class Trial level) can")
	equal(minPower > RankConfig.Gates.D.MinPower, true, "C needs more than D")
end)

test("every enemy stands inside its room", function()
	local margin = DungeonConfig.Build.SpawnMargin
	for id, dungeon in DungeonConfig.Dungeons do
		for _, room in dungeon.Rooms do
			for groupIndex, group in DungeonRules.roomGroups(room :: any) do
				for index, placement in group do
					local inside = DungeonRules.isInsideRoom(room.Size, placement.X, placement.Z, margin)
					equal(inside, true, `{id} {room.Name} group {groupIndex} enemy {index}`)
				end
			end
		end
	end
end)

test("the last room holds exactly one boss, which wakes only well inside its arena", function()
	for id, dungeon in DungeonConfig.Dungeons do
		local last = dungeon.Rooms[#dungeon.Rooms]
		-- P5-M4: the boss room is fixed, so every run has the same boss.
		equal(last.Groups, nil, id .. " the boss room has no enemy groups")
		local bosses = 0
		for index, room in dungeon.Rooms do
			for _, group in DungeonRules.roomGroups(room :: any) do
				for _, placement in group do
					local detect = BOSS_DETECT_RANGE[placement.Type]
					if detect then
						bosses += 1
						equal(room == last, true, `{id} boss in the last room (room {index})`)
						-- From the way in (the middle of the back wall) to the boss.
						local dx, dz = placement.X, room.Size.Z / 2 - placement.Z
						local fromEntrance = math.sqrt(dx * dx + dz * dz)
						equal(fromEntrance >= detect + 10, true, `{id} boss is {fromEntrance} studs from the way in`)
					end
				end
			end
		end
		equal(bosses, 1, id .. " bosses")
	end
end)

test("rooms fit doorways, corridors fit walls, areas do not touch", function()
	local build = DungeonConfig.Build
	equal(build.CorridorLength > 2 * build.WallThickness, true, "corridor longer than two walls")
	for id, dungeon in DungeonConfig.Dungeons do
		for _, room in dungeon.Rooms do
			equal(room.Size.X > build.CorridorWidth + 2 * build.SpawnMargin, true, `{id} {room.Name} width`)
			equal(room.Size.Z > 2 * build.SpawnMargin, true, `{id} {room.Name} depth`)
			local outside = room.Size.X + 2 * build.WallThickness
			equal(outside < DungeonConfig.Session.SlotSpacing, true, `{id} {room.Name} fits its area`)
		end
	end
end)

test("session numbers are sensible", function()
	local session = DungeonConfig.Session
	equal(session.MaxSessions >= 1, true, "areas")
	equal(session.MaxRunSeconds >= 5 * 60, true, "time limit above the D target")
	equal(session.EnterCooldownSeconds > 0, true, "cooldown")
	local scaling = DungeonConfig.Scaling
	equal(scaling.HealthPerExtraPlayer >= 0 and scaling.DamagePerExtraPlayer >= 0, true, "scaling never weakens")
	equal(scaling.BotWeight > 0 and scaling.BotWeight < 1, true, "a bot is part of a player")
	local gate = DungeonConfig.Gate
	equal(gate.PartyGatherDistance >= gate.PromptDistance, true, "party members may stand further back than the leader")
	-- The first area must be off the 2048-stud baseplate (-1024..1024).
	equal(math.abs(session.AreaOrigin.X) > 1024 + 100, true, "away from the baseplate")
end)

-- ===== Bot companions (P3c-M1) =====

test("the Bots prompt cycles 0, 1, 2 and back to 0", function()
	equal(DungeonRules.nextBotChoice(0, 2), 1, "0 -> 1")
	equal(DungeonRules.nextBotChoice(1, 2), 2, "1 -> 2")
	equal(DungeonRules.nextBotChoice(2, 2), 0, "2 -> 0")
	equal(DungeonRules.nextBotChoice(0, 0), 0, "no bots allowed")
	-- Strange stored values start over cleanly.
	equal(DungeonRules.nextBotChoice(0 / 0, 2), 1, "NaN counts as 0")
	equal(DungeonRules.nextBotChoice(1.5, 2), 1, "a fraction counts as 0")
	equal(DungeonRules.nextBotChoice(9, 2), 0, "too many counts as the most, then wraps")
end)

test("bots come only into a one-player run of a player with no party", function()
	equal(DungeonRules.botsForRun(2, 1, false, 2), 2, "solo")
	equal(DungeonRules.botsForRun(1, 1, false, 2), 1, "one bot")
	equal(DungeonRules.botsForRun(2, 1, true, 2), 0, "in a party, even if the others stayed behind")
	equal(DungeonRules.botsForRun(2, 2, false, 2), 0, "two players")
	equal(DungeonRules.botsForRun(5, 1, false, 2), 2, "never more than the most")
	equal(DungeonRules.botsForRun(-1, 1, false, 2), 0, "never negative")
	equal(DungeonRules.botsForRun(0 / 0, 1, false, 2), 0, "NaN")
	equal(DungeonRules.botsForRun(1.5, 1, false, 2), 0, "fractions")
end)

test("bot settings are sensible", function()
	equal(BotConfig.MaxBots, 2, "GDD §25: up to 2 bots")
	equal(#BotConfig.Names >= BotConfig.MaxBots, true, "a name for every bot")
	equal(#BotConfig.Colors >= BotConfig.MaxBots, true, "a colour for every bot")
	for index, color in BotConfig.Colors do
		equal(#color, 3, `colour {index} has red, green and blue`)
		for _, value in color do
			equal(value >= 0 and value <= 255, true, `colour {index} values are 0-255`)
		end
	end
	local follow = BotConfig.Follow
	equal(follow.StopDistance < follow.StartDistance, true, "stops closer than it starts (no flicker)")
	equal(follow.StartDistance < follow.CatchUpDistance, true, "walks before it runs")
	equal(follow.CatchUpDistance < follow.TeleportDistance, true, "runs before it is moved")
	equal(follow.RunSpeed > follow.WalkSpeed, true, "running is faster")
	equal(follow.WalkSpeed >= 16, true, "keeps up with a walking player (16)")
	equal(follow.JumpAfterSeconds < follow.StuckSeconds, true, "jumps before it is moved")
	equal(BotConfig.UpdateRate >= 5, true, "updates often enough")
	local combat = BotConfig.Combat
	equal(combat.DamageShare > 0 and combat.DamageShare <= 0.6, true, "GDD §25: about half a player's damage")
	equal(combat.MaxHealth > 0 and combat.AttackInterval > 0, true, "health and hit interval")
	equal(combat.DodgeChance >= 0 and combat.DodgeChance < 1, true, "good, not perfect")
	equal(combat.ReactSeconds < 0.6, true, "reacts before a Grunt hit lands (0.6 s telegraph)")
	equal(combat.EngageRange < follow.TeleportDistance, true, "fights inside follow range")
	-- A bot's spot must be closer than the distance at which it is moved.
	local slot = math.sqrt(follow.SlotBack ^ 2 + follow.SlotSide ^ 2)
	equal(slot + follow.StartDistance < follow.TeleportDistance, true, "spot well inside teleport range")
	-- P3c-M3: bots revive by the players' rules.
	local revive = BotConfig.Revive
	local rules = DungeonConfig.Revive
	local cost = math.ceil(revive.MaxMana * rules.ManaCostFraction)
	equal(revive.MaxMana >= cost and cost > 0, true, "a bot with full mana can revive")
	equal(revive.ManaRegenPerSecond > 0, true, "bot mana comes back")
	equal(revive.ReachDistance < rules.Distance, true, "a bot holds a revive inside the players' distance")
	equal(revive.MaxDistanceFromOwner < follow.TeleportDistance, true, "revives inside follow range")
end)

print("Gate needs (P6-M5)")

local function rankIds(): { string }
	local ids: { string } = {}
	for _, rank in RankConfig.Hunter do
		table.insert(ids, rank.Id)
	end
	return ids
end

local function rankIndexOf(): { [string]: number }
	local map: { [string]: number } = {}
	for index, rank in RankConfig.Hunter do
		map[rank.Id] = index
	end
	return map
end

test("a Gate with needs refuses a low rank first, then a low level, then low Power", function()
	local needs: DungeonRules.Needs = { Level = 8, RankIndex = 2 }
	local facts = goodFacts()
	facts.Level = 8
	facts.RankIndex = 2
	equal(DungeonRules.checkEntry(facts, 100, needs), true, "exactly enough")
	facts.Level = 20
	facts.RankIndex = 5
	equal(DungeonRules.checkEntry(facts, 100, needs), true, "more than enough")

	local low = goodFacts()
	low.Level = 7
	low.RankIndex = 1
	low.Power = 50
	local _, reason = DungeonRules.checkEntry(low, 100, needs)
	equal(reason, "LowRank", "rank first")
	low.RankIndex = 2
	_, reason = DungeonRules.checkEntry(low, 100, needs)
	equal(reason, "LowLevel", "then level")
	low.Level = 8
	_, reason = DungeonRules.checkEntry(low, 100, needs)
	equal(reason, "LowPower", "then Power")
	low.CoolingDown = true
	_, reason = DungeonRules.checkEntry(low, 100, needs)
	equal(reason, "Cooldown", "earlier checks still come first")
end)

test("a Gate with needs refuses missing or NaN level and rank", function()
	local needs: DungeonRules.Needs = { Level = 8, RankIndex = 2 }
	local facts = goodFacts()
	local _, reason = DungeonRules.checkEntry(facts, 100, needs)
	equal(reason, "LowRank", "no rank known")
	facts.RankIndex = 0 / 0
	_, reason = DungeonRules.checkEntry(facts, 100, needs)
	equal(reason, "LowRank", "NaN rank")
	facts.RankIndex = 2
	_, reason = DungeonRules.checkEntry(facts, 100, needs)
	equal(reason, "LowLevel", "no level known")
	facts.Level = 0 / 0
	_, reason = DungeonRules.checkEntry(facts, 100, needs)
	equal(reason, "LowLevel", "NaN level")
end)

test("a Gate without needs ignores level and rank", function()
	local facts = goodFacts()
	equal(DungeonRules.checkEntry(facts, 100, nil), true, "nil needs")
	equal(DungeonRules.checkEntry(facts, 100, {}), true, "empty needs")
	equal(DungeonRules.checkEntry(facts, 100, { Level = 3 }) == false, true, "a level need alone")
end)

test("party members are checked against the Gate's needs too", function()
	local needs: DungeonRules.Needs = { Level = 8, RankIndex = 2 }
	local ready = goodFacts()
	ready.Level = 9
	ready.RankIndex = 2
	local young = table.clone(ready)
	young.Level = 5
	local zero = table.clone(ready)
	zero.RankIndex = 1
	local taken, left = DungeonRules.splitParty({
		{ Id = 1, Facts = ready },
		{ Id = 2, Facts = young },
		{ Id = 3, Facts = zero },
	}, 100, needs)
	equal(#taken, 1, "taken")
	equal(taken[1], 1)
	equal(left[1].Reason, "LowLevel")
	equal(left[2].Reason, "LowRank")
end)

test("gateNeeds turns a dungeon's MinLevel and MinHunterRank into needs", function()
	local map = rankIndexOf()
	equal(DungeonRules.gateNeeds({}, map), nil, "nothing more")
	local needs = DungeonRules.gateNeeds({ MinLevel = 8, MinHunterRank = "F" }, map) :: DungeonRules.Needs
	equal(needs.Level, 8, "level")
	equal(needs.RankIndex, 2, "F is the second rank")
	local levelOnly = DungeonRules.gateNeeds({ MinLevel = 4 }, map) :: DungeonRules.Needs
	equal(levelOnly.RankIndex, nil, "no rank need")
	local ghost = DungeonRules.gateNeeds({ MinHunterRank = "Ghost" }, map) :: DungeonRules.Needs
	equal(ghost.RankIndex, #RankConfig.Hunter + 1, "an unknown rank lets nobody in")
end)

test("checkNeeds finds broken MinLevel and MinHunterRank", function()
	local ids = rankIds()
	local max = ProgressionConfig.MaxLevel
	equal(#DungeonRules.checkNeeds(DungeonConfig.Dungeons :: any, ids, max), 0, "real config")
	local bad = {
		Fine = { MinLevel = 8, MinHunterRank = "F" },
		Plain = {},
		Zero = { MinLevel = 1 },
		Huge = { MinLevel = max + 1 },
		Half = { MinLevel = 2.5 },
		Text = { MinLevel = "8" },
		Ghost = { MinHunterRank = "G" },
		First = { MinHunterRank = "Zero" },
	}
	local problems = DungeonRules.checkNeeds(bad :: any, ids, max)
	equal(#problems, 6, table.concat(problems, "; "))
end)

test("checkClassUnlocks finds unknown and base classes", function()
	local classes = ClassConfig.Classes
	local base = ClassConfig.Base
	equal(#DungeonRules.checkClassUnlocks(DungeonConfig.Dungeons :: any, classes, base), 0, "real config")
	local bad = {
		Fine = { UnlocksClass = "Duelist" },
		Plain = {},
		Ghost = { UnlocksClass = "Ghost" },
		Base = { UnlocksClass = base },
		Number = { UnlocksClass = 3 },
	}
	local problems = DungeonRules.checkClassUnlocks(bad :: any, classes, base)
	equal(#problems, 3, table.concat(problems, "; "))
end)

test("the Class Trial needs level 8 and F Rank and unlocks the Duelist (GDD §17.9)", function()
	local trial = DungeonConfig.Dungeons.TrialClass
	equal(trial ~= nil, true, "the Class Trial exists")
	equal(trial.MinLevel, 8, "level 8")
	equal(trial.MinHunterRank, "F", "F Rank")
	equal(trial.UnlocksClass, "Duelist", "unlocks the Duelist")
	equal(trial.PromotesTo, nil, "no promotion")
	equal(trial.Special, nil, "no special rule in a teaching Gate")
	equal(trial.MiddleRooms, nil, "a fixed layout")
	equal(ClassConfig.Classes.Duelist ~= nil, true, "the Duelist is a class")
	-- A level-8 hunter has enough Power for its Gate rank, whatever their gear.
	local minPower = RankConfig.Gates[trial.Rank].MinPower
	local power = ProgressionConfig.Power
	equal(power.Base + (trial.MinLevel :: number - 1) * power.PerLevel >= minPower, true, "level 8 is enough Power")
	-- Every room teaches: each one has a hint, and one of them names the dodge.
	local dodge = false
	for _, room in trial.Rooms do
		equal(type(room.Hint), "string", `{room.Name} has a hint`)
		if string.find(string.lower(room.Hint or ""), "dodge", 1, true) then
			dodge = true
		end
	end
	equal(dodge, true, "the hints teach Riposte (dodge, then strike)")
	-- Other dungeons need nothing more and unlock nothing.
	for id, dungeon in DungeonConfig.Dungeons do
		if id ~= "TrialClass" then
			equal(dungeon.MinLevel == nil and dungeon.MinHunterRank == nil, true, `{id} has no needs`)
			equal(dungeon.UnlocksClass, nil, `{id} unlocks no class`)
		end
	end
end)

Harness.finish("DungeonRules")
