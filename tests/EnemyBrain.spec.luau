--!strict
-- Unit tests for src/server/ServerModules/EnemyBrain.luau. Run: lune run tests/EnemyBrain.spec.luau

local Harness = require("./Harness")
local EnemyBrain = require("../src/server/ServerModules/EnemyBrain")

local test, equal = Harness.test, Harness.equal

local CONFIG: EnemyBrain.Config = {
	DetectRange = 30,
	LoseRange = 45,
	LeashRange = 55,
	AttackRange = 6,
	DetectSeconds = 0.5,
	TelegraphSeconds = 0.6,
	RecoverSeconds = 1.0,
	RespawnSeconds = 6,
	ReturnArriveDistance = 3,
}

-- A perception with sensible defaults; override only what a test needs.
local function sees(overrides: { [string]: any }?): EnemyBrain.Perception
	local p: { [string]: any } = {
		Alive = true,
		TargetValid = true,
		TargetDistance = 20,
		NearestTarget = nil,
		Aggressor = nil,
		DistanceFromSpawn = 0,
	}
	for key, value in overrides or {} do
		p[key] = value
	end
	return (p :: any) :: EnemyBrain.Perception
end

local function stepTo(state, p, now)
	return EnemyBrain.step(state, p, now, CONFIG)
end

-- Walks a fresh enemy into the given state, fighting "player1".
local function inState(name: string, now: number): EnemyBrain.State
	return { Name = name :: any, Since = now, Target = "player1" }
end

print("EnemyBrain")

test("Idle stays Idle with nobody near", function()
	local state, event = stepTo(EnemyBrain.newState(0), sees(), 1)
	equal(state.Name, "Idle", "state")
	equal(event, nil, "event")
end)

test("Idle -> Detect when a player is seen, remembering the target", function()
	local state, event = stepTo(EnemyBrain.newState(0), sees({ NearestTarget = "player1" }), 1)
	equal(state.Name, "Detect", "state")
	equal(event, "Detect", "event")
	equal(state.Target, "player1", "target")
end)

test("Idle -> Detect on the player who hit it, even if another is nearer", function()
	local state = stepTo(EnemyBrain.newState(0), sees({ NearestTarget = "near", Aggressor = "hitter" }), 1)
	equal(state.Target, "hitter", "target")
end)

test("Detect waits DetectSeconds, then Chase", function()
	local detect = inState("Detect", 10)
	equal((stepTo(detect, sees(), 10.4)).Name, "Detect", "at 0.4 s")
	local state, event = stepTo(detect, sees(), 10.5)
	equal(state.Name, "Chase", "at 0.5 s")
	equal(event, "Chase", "event")
end)

test("Detect -> Idle if the target is gone", function()
	local state, event = stepTo(inState("Detect", 10), sees({ TargetValid = false }), 10.1)
	equal(state.Name, "Idle", "state")
	equal(event, "Lost", "event")
end)

test("Chase -> Telegraph within AttackRange", function()
	local state, event = stepTo(inState("Chase", 0), sees({ TargetDistance = 6 }), 1)
	equal(state.Name, "Telegraph", "state")
	equal(event, "Telegraph", "event")
end)

test("Chase -> Return when the target escapes, dies, or the enemy is leashed", function()
	equal((stepTo(inState("Chase", 0), sees({ TargetDistance = 46 }), 1)).Name, "Return", "too far")
	equal((stepTo(inState("Chase", 0), sees({ TargetValid = false }), 1)).Name, "Return", "target gone")
	equal((stepTo(inState("Chase", 0), sees({ DistanceFromSpawn = 56 }), 1)).Name, "Return", "leash")
end)

test("Return forgets the target", function()
	local state = stepTo(inState("Chase", 0), sees({ TargetValid = false }), 1)
	equal(state.Target, nil, "target")
end)

test("Telegraph lasts TelegraphSeconds, then Attack happens once and Recover starts", function()
	local telegraph = inState("Telegraph", 0)
	local state, event = stepTo(telegraph, sees(), 0.5)
	equal(state.Name, "Telegraph", "at 0.5 s")
	equal(event, nil, "no event yet")
	state, event = stepTo(telegraph, sees(), 0.6)
	equal(state.Name, "Recover", "at 0.6 s")
	equal(event, "Attack", "event")
	local again, againEvent = stepTo(state, sees(), 0.7)
	equal(again.Name, "Recover", "still recovering")
	equal(againEvent, nil, "no second Attack")
end)

test("a Duration on the state replaces TelegraphSeconds and RecoverSeconds (boss attacks)", function()
	local telegraph = inState("Telegraph", 0)
	telegraph.Duration = 1.2
	local state, event = stepTo(telegraph, sees(), 1.0)
	equal(state.Name, "Telegraph", "still telegraphing at 1.0 s")
	equal(event, nil, "no attack yet")
	state, event = stepTo(telegraph, sees(), 1.2)
	equal(event, "Attack", "attack at 1.2 s")
	equal(state.Duration, nil, "Recover starts without the telegraph's Duration")
	local recover = inState("Recover", 0)
	recover.Duration = 2
	equal((stepTo(recover, sees(), 1.5)).Name, "Recover", "still recovering at 1.5 s")
	equal((stepTo(recover, sees(), 2.0)).Name, "Chase", "chases at 2.0 s")
end)

test("Telegraph still attacks if the target ran away (the area is what counts)", function()
	local _, event = stepTo(inState("Telegraph", 0), sees({ TargetDistance = 40 }), 0.6)
	equal(event, "Attack", "event")
end)

test("Recover -> Chase if the target is still there, else Return", function()
	equal((stepTo(inState("Recover", 0), sees(), 1.0)).Name, "Chase", "target near")
	equal((stepTo(inState("Recover", 0), sees({ TargetValid = false }), 1.0)).Name, "Return", "target gone")
	equal((stepTo(inState("Recover", 0), sees(), 0.9)).Name, "Recover", "before RecoverSeconds")
end)

test("Return ignores players and ends at spawn with Reset", function()
	local returning = inState("Return", 0)
	returning.Target = nil
	equal(
		(stepTo(returning, sees({ NearestTarget = "p", Aggressor = "p", DistanceFromSpawn = 20 }), 1)).Name,
		"Return",
		"ignores"
	)
	local state, event = stepTo(returning, sees({ DistanceFromSpawn = 2 }), 2)
	equal(state.Name, "Idle", "state")
	equal(event, "Reset", "event")
end)

test("any state -> Defeated exactly once when health reaches 0", function()
	for _, name in { "Idle", "Detect", "Chase", "Telegraph", "Recover", "Return" } do
		local state, event = stepTo(inState(name, 0), sees({ Alive = false }), 1)
		equal(state.Name, "Defeated", name .. " state")
		equal(event, "Defeated", name .. " event")
		local again, againEvent = stepTo(state, sees({ Alive = false }), 1.1)
		equal(again.Name, "Defeated", name .. " stays")
		equal(againEvent, nil, name .. " no second Defeated")
	end
end)

test("Defeated -> Idle after RespawnSeconds with Respawn", function()
	local defeated = inState("Defeated", 100)
	equal((stepTo(defeated, sees({ Alive = false }), 105.9)).Name, "Defeated", "at 5.9 s")
	local state, event = stepTo(defeated, sees({ Alive = false }), 106)
	equal(state.Name, "Idle", "state")
	equal(event, "Respawn", "event")
end)

test("a lost target is replaced by another fighter nearby instead of going home (P3c-M2)", function()
	-- Chasing a bot that went down while the player stands close.
	local state, event = stepTo(inState("Chase", 0), sees({ TargetValid = false, NearestTarget = "player2" }), 1)
	equal(state.Name, "Chase", "keeps fighting")
	equal(state.Target, "player2", "new target")
	equal(event, "Chase", "event")
	-- Whoever hit it comes first.
	local hit =
		stepTo(inState("Chase", 0), sees({ TargetValid = false, NearestTarget = "near", Aggressor = "hitter" }), 1)
	equal(hit.Target, "hitter", "the one who hit it")
	-- After an attack, too.
	local after = stepTo(inState("Recover", 0), sees({ TargetValid = false, NearestTarget = "player2" }), 1.0)
	equal(after.Name, "Chase", "after Recover")
	equal(after.Target, "player2", "after Recover: new target")
end)

test("with nobody else near, or beyond its leash, a lost target still sends it home", function()
	equal((stepTo(inState("Chase", 0), sees({ TargetValid = false }), 1)).Name, "Return", "nobody else")
	local leashed = sees({ TargetValid = false, NearestTarget = "player2", DistanceFromSpawn = 60 })
	equal((stepTo(inState("Chase", 0), leashed, 1)).Name, "Return", "too far from home")
	equal((stepTo(inState("Recover", 0), leashed, 1.0)).Name, "Return", "too far from home after Recover")
end)

-- P4-M6: a ranged enemy (Rift Spitter).
local RANGED: EnemyBrain.Config = table.clone(CONFIG) :: any
RANGED.AttackRange = 26
RANGED.NeedsSightToAttack = true
RANGED.RetreatRange = 10

test("a ranged enemy attacks only when it can see the target, else it keeps chasing (P4-M6)", function()
	local seen, event =
		EnemyBrain.step(inState("Chase", 0), sees({ TargetDistance = 20, TargetVisible = true }), 1, RANGED)
	equal(seen.Name, "Telegraph", "visible")
	equal(event, "Telegraph", "event")
	local hidden = EnemyBrain.step(inState("Chase", 0), sees({ TargetDistance = 20, TargetVisible = false }), 1, RANGED)
	equal(hidden.Name, "Chase", "behind a wall")
	local unknown = EnemyBrain.step(inState("Chase", 0), sees({ TargetDistance = 20 }), 1, RANGED)
	equal(unknown.Name, "Chase", "not measured counts as not visible")
	local far = EnemyBrain.step(inState("Chase", 0), sees({ TargetDistance = 30, TargetVisible = true }), 1, RANGED)
	equal(far.Name, "Chase", "out of range")
	-- Enemies without NeedsSightToAttack ignore TargetVisible (melee: no change).
	local melee = stepTo(inState("Chase", 0), sees({ TargetDistance = 5, TargetVisible = false }), 1)
	equal(melee.Name, "Telegraph", "melee")
end)

test("it steps back only while recovering and the target is inside RetreatRange (P4-M6)", function()
	equal(EnemyBrain.shouldRetreat(inState("Recover", 0), 6, RANGED), true, "close, recovering")
	equal(EnemyBrain.shouldRetreat(inState("Recover", 0), 10, RANGED), false, "at the edge")
	equal(EnemyBrain.shouldRetreat(inState("Chase", 0), 6, RANGED), false, "chasing")
	equal(EnemyBrain.shouldRetreat(inState("Telegraph", 0), 6, RANGED), false, "telegraphing")
	equal(EnemyBrain.shouldRetreat(inState("Recover", 0), 6, CONFIG), false, "no RetreatRange")
	equal(EnemyBrain.shouldRetreat(inState("Recover", 0), math.huge, RANGED), false, "no target")
end)

Harness.finish("EnemyBrain")
