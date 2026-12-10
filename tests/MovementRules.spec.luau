--!strict
-- Unit tests for src/server/ServerModules/MovementRules.luau and the real MovementConfig.
-- Run: lune run tests/MovementRules.spec.luau

local Harness = require("./Harness")
local MovementRules = require("../src/server/ServerModules/MovementRules")
local MovementConfig = require("../src/server/ServerConfig/MovementConfig")

local test, equal = Harness.test, Harness.equal

-- Same numbers as CombatConfig.Dodge (CombatConfig uses Roblox types, so Lune cannot load it).
local DODGE = { DashDistance = 12, CooldownSeconds = 1 }

-- Roblox characters walk at 16 by default (this game does not change it).
local WALK = 16
local config: MovementRules.Config = MovementConfig
local STEP = config.CheckSeconds

-- Walks along X at `speed` for `seconds`, one check per STEP, from a full allowance (after the
-- grace time). Returns how many checks were TooFar and the state.
local function walk(speed: number, seconds: number, walkSpeed: number?): (number, MovementRules.State)
	local state = MovementRules.newState(0, 3, 0, 0, walkSpeed or WALK, config, 0)
	local tooFar = 0
	local x, now = 0, 0
	for _ = 1, math.floor(seconds / STEP + 0.5) do
		now += STEP
		x += speed * STEP
		local verdict = MovementRules.step(state, x, 3, 0, now, walkSpeed or WALK, config)
		if verdict == "TooFar" then
			tooFar += 1
			-- What MovementService does: pull back and start again.
			MovementRules.anchor(state, state.X, state.Y, state.Z, now, walkSpeed or WALK, config, 0)
			x = state.X
		end
	end
	return tooFar, state
end

print("MovementRules")

test("walking at full speed for a minute is never flagged", function()
	local tooFar = walk(WALK, 60)
	equal(tooFar, 0, "no pull backs")
end)

test("a speed cheat is caught (twice and three times the walk speed)", function()
	local twice = walk(WALK * 2, 10)
	equal(twice >= 1, true, `2x speed pulled back {twice} time(s) in 10 s`)
	local thrice = walk(WALK * 3, 3)
	equal(thrice >= 1, true, `3x speed pulled back {thrice} time(s) in 3 s`)
end)

test("a teleport cheat is caught at once and nothing is accepted", function()
	local state = MovementRules.newState(0, 3, 0, 0, WALK, config, 0)
	local verdict, distance = MovementRules.step(state, 80, 3, 0, STEP, WALK, config)
	equal(verdict, "TooFar", "80 studs in one check")
	equal(distance, 80, "distance")
	equal(state.X, 0, "the last accepted position stays")
end)

test("height never counts: falling and jumping are fine", function()
	local state = MovementRules.newState(0, 100, 0, 0, WALK, config, 0)
	local verdict = MovementRules.step(state, 0, -50, 0, STEP, WALK, config)
	equal(verdict, "Ok", "a 150-stud fall")
	equal(state.Y, -50, "the height is kept for pulling back")
end)

test("a dodge fits, even right after walking, and back-to-back with the server's grant", function()
	local dash = DODGE.DashDistance
	-- Walk at full speed for 5 s, then dash during one check.
	local _, state = walk(WALK, 5)
	local now = state.Time + STEP
	local verdict = MovementRules.step(state, state.X + dash + WALK * STEP, 3, 0, now, WALK, config)
	equal(verdict, "Ok", "a dash on top of walking")
	-- Dodge again as soon as the cooldown allows, with the server's grant each time.
	for index = 1, 5 do
		MovementRules.grant(state, dash * config.DashSlack)
		now += DODGE.CooldownSeconds
		local x = state.X + dash + WALK * DODGE.CooldownSeconds
		equal(MovementRules.step(state, x, 3, 0, now, WALK, config), "Ok", `dodge {index}`)
	end
end)

test("a lag spike that sends the walk all at once is not flagged", function()
	local state = MovementRules.newState(0, 3, 0, 0, WALK, config, 0)
	-- No position updates for a second, then a second of walking arrives at once.
	equal(MovementRules.step(state, 0, 3, 0, 0.5, WALK, config), "Ok", "still")
	equal(MovementRules.step(state, 0, 3, 0, 1, WALK, config), "Ok", "still")
	equal(MovementRules.step(state, WALK, 3, 0, 1.25, WALK, config), "Ok", "the burst")
end)

test("a new character's grace time follows it without judging", function()
	local state = MovementRules.newState(0, 3, 0, 0, WALK, config, config.TeleportGraceSeconds, true)
	local verdict = MovementRules.step(state, 500, 3, 0, STEP, WALK, config)
	equal(verdict, "Skipped", "a big move in the grace time")
	equal(state.X, 500, "followed")
	local after = config.TeleportGraceSeconds + STEP
	equal(MovementRules.step(state, 500 + WALK * STEP, 3, 0, after, WALK, config), "Ok", "normal after")
	equal(MovementRules.step(state, 700, 3, 0, after + STEP, WALK, config), "TooFar", "judged again")
end)

test("after a teleport or pull back, the grace time holds the server's spot", function()
	-- The server moved the character from x = 0 to x = 3000 (anchor at the new spot).
	local state = MovementRules.newState(0, 3, 0, 0, WALK, config, 0)
	MovementRules.anchor(state, 3000, 3, 0, 1, WALK, config, config.TeleportGraceSeconds)
	equal(state.Follow, false, "holding")
	-- The client still sends where it was before it got the move: ignored.
	equal(MovementRules.step(state, 2, 3, 0, 1 + STEP, WALK, config), "Skipped", "an old position")
	equal(state.X, 3000, "the server's spot stays")
	-- After the grace time, a player who walked a little from the new spot is fine...
	local after = 1 + config.TeleportGraceSeconds + STEP
	equal(MovementRules.step(state, 3010, 3, 0, after, WALK, config), "Ok", "walked from the new spot")
	-- ...and one who stayed at the old spot (ignored the move) is pulled back to it.
	MovementRules.anchor(state, 3000, 3, 0, after, WALK, config, config.PullBackGraceSeconds)
	local later = after + config.PullBackGraceSeconds + STEP
	equal(MovementRules.step(state, 2, 3, 0, later, WALK, config), "TooFar", "still at the old spot")
end)

test("isAccepted: an on-demand check between two regular checks (P5-M9)", function()
	-- Walking normally, then checked again a moment later (CheckNow before a sale): fine.
	local state = MovementRules.newState(0, 3, 0, 0, WALK, config, 0)
	local verdict, distance = MovementRules.step(state, WALK * 0.1, 3, 0, 0.1, WALK, config)
	equal(MovementRules.isAccepted(state, verdict, distance), true, "a normal walk")
	verdict, distance = MovementRules.step(state, WALK * 0.15, 3, 0, 0.15, WALK, config)
	equal(MovementRules.isAccepted(state, verdict, distance), true, "checked again 0.05 s later")
	-- Teleported to a shop 200 studs away right before the request: refused at once.
	verdict, distance = MovementRules.step(state, 200, 3, 0, 0.2, WALK, config)
	equal(verdict, "TooFar", "the teleport")
	equal(MovementRules.isAccepted(state, verdict, distance), false, "not accepted")
end)

test("isAccepted during grace: follow yes, hold only near the held spot", function()
	local follow = MovementRules.newState(0, 3, 0, 0, WALK, config, config.TeleportGraceSeconds, true)
	local verdict, distance = MovementRules.step(follow, 500, 3, 0, STEP, WALK, config)
	equal(verdict, "Skipped", "follow grace")
	equal(MovementRules.isAccepted(follow, verdict, distance), true, "a new character goes anywhere")

	local hold = MovementRules.newState(0, 3, 0, 0, WALK, config, 0)
	MovementRules.anchor(hold, 100, 3, 0, 1, WALK, config, config.PullBackGraceSeconds)
	verdict, distance = MovementRules.step(hold, 102, 3, 0, 1.1, WALK, config)
	equal(verdict, "Skipped", "hold grace")
	equal(MovementRules.isAccepted(hold, verdict, distance), true, "near the held spot")
	verdict, distance = MovementRules.step(hold, 400, 3, 0, 1.2, WALK, config)
	equal(verdict, "Skipped", "still in the hold grace")
	equal(MovementRules.isAccepted(hold, verdict, distance), false, "teleported again: not accepted")
	equal(hold.X, 100, "the held spot stays")
end)

test("anchor starts again with a full allowance; grant adds once", function()
	local state = MovementRules.newState(0, 3, 0, 0, WALK, config, 0)
	MovementRules.step(state, 10, 3, 0, STEP, WALK, config)
	MovementRules.anchor(state, 50, 7, 50, 1, WALK, config, 0.5)
	equal(state.X, 50, "x")
	equal(state.Y, 7, "y")
	equal(state.Budget, MovementRules.cap(WALK, config), "full")
	equal(state.SkipUntil, 1.5, "grace")
	MovementRules.grant(state, 18)
	equal(state.Budget, MovementRules.cap(WALK, config) + 18, "above the cap once")
	MovementRules.grant(state, -5)
	equal(state.Budget, MovementRules.cap(WALK, config) + 18, "a negative grant does nothing")
end)

test("a downed player (WalkSpeed 0) may only be pushed a little", function()
	local slide = walk(config.ExtraSpeed * 0.8, 10, 0)
	equal(slide, 0, "a slow push is fine")
	local walking = walk(WALK, 5, 0)
	equal(walking >= 1, true, "walking while downed is pulled back")
end)

test("the real MovementConfig is sensible", function()
	local problems = MovementRules.checkConfig(config)
	equal(#problems, 0, table.concat(problems, "; "))
	equal(MovementRules.allowedSpeed(WALK, config) > WALK, true, "more than walking")
	equal(MovementRules.allowedSpeed(WALK, config) < WALK * 2, true, "less than double speed")
	equal(MovementRules.cap(WALK, config) >= DODGE.DashDistance, true, "a dash fits the allowance")
	equal(config.CheckSeconds <= 0.5, true, "checked at least twice a second")
	local bad = table.clone(config) :: any
	bad.SpeedSlack = 0.5
	bad.CheckSeconds = 0
	equal(#MovementRules.checkConfig(bad), 2, "two mistakes found")
end)

-- ===== P7-M2: flying =====

-- Roblox defaults: gravity 196.2 studs/s², a jump about 7.2 studs high; a standing root is
-- about 3 studs above the ground.
local GRAVITY = 196.2
local JUMP_HEIGHT = 7.2
local ROOT_HEIGHT = 3

-- Checks a character every STEP for `seconds`. `heightAt(t)` is the root's height above a
-- floor at y = `floor` (nil: no floor within the ray). Returns the verdicts seen.
local function fly(seconds: number, floor: number?, rootY: (t: number) -> number, grace: number?)
	local state = MovementRules.newState(0, rootY(0), 0, 0, WALK, config, grace or 0)
	local seen: { [string]: number } = {}
	local t = 0
	while t < seconds do
		t += STEP
		local y = rootY(t)
		local ground = if floor and y - floor <= config.AirRayStuds then y - floor else nil
		local verdict = MovementRules.airStep(state, ground, 0, y, 0, t, config)
		seen[verdict] = (seen[verdict] or 0) + 1
		if verdict == "Flying" then
			break
		end
	end
	return seen, state
end

test("airStep: standing and jumping stay on the ground", function()
	local seen = fly(5, 0, function(t)
		-- A jump every second: up JUMP_HEIGHT and down again.
		local phase = t % 1
		local up = math.sqrt(2 * GRAVITY * JUMP_HEIGHT)
		return ROOT_HEIGHT + math.max(0, up * phase - GRAVITY * phase * phase / 2)
	end)
	equal(seen.Air, nil, "never in the air")
	equal(seen.Flying, nil, "never flying")
end)

test("airStep: a long fall from a high ledge is not flying", function()
	local seen = fly(5, 0, function(t)
		return math.max(ROOT_HEIGHT, 200 - GRAVITY * t * t / 2)
	end)
	equal((seen.Air or 0) > 0, true, "in the air for a while")
	equal(seen.Flying, nil, "not flying")
end)

test("airStep: falling off the world (no ground at all) is not flying", function()
	local seen = fly(10, nil, function(t)
		return 50 - GRAVITY * t * t / 2
	end)
	equal(seen.Flying, nil, "not flying")
end)

test("airStep: hovering high up is flying, and the pull back goes to the last ground", function()
	local state = MovementRules.newState(5, ROOT_HEIGHT, 7, 0, WALK, config, 0)
	equal(MovementRules.airStep(state, ROOT_HEIGHT, 5, ROOT_HEIGHT, 7, 0.25, config), "Ground")
	local verdict = "Ground"
	local t = 0.25
	while verdict ~= "Flying" and t < 10 do
		t += STEP
		verdict = MovementRules.airStep(state, 25, 9, 28, 9, t, config)
	end
	equal(verdict, "Flying")
	equal(t <= 0.25 + config.AirSeconds + 2 * STEP, true, "caught within AirSeconds")
	equal(state.GroundX, 5, "ground X")
	equal(state.GroundY, ROOT_HEIGHT, "ground Y")
	equal(state.GroundZ, 7, "ground Z")
end)

test("airStep: sinking slowly is still flying", function()
	local seen = fly(10, 0, function(t)
		return 40 - 2 * t -- 2 studs a second
	end)
	equal(seen.Flying, 1, "flying")
end)

test("airStep: a grace time does not judge and restarts the timing", function()
	local seen = fly(config.AirSeconds + 0.5, 0, function()
		return 30
	end, config.AirSeconds)
	equal(seen.Flying, nil, "not caught while the grace lasts")
	local after = fly(2 * config.AirSeconds + 1, 0, function()
		return 30
	end, config.AirSeconds)
	equal(after.Flying, 1, "caught after the grace")
end)

-- ===== P7-M5: climbing =====

test("isAirborne: only above AirHeight or with no ground at all", function()
	equal(MovementRules.isAirborne(ROOT_HEIGHT, config), false, "standing")
	equal(MovementRules.isAirborne(config.AirHeight, config), false, "at AirHeight")
	equal(MovementRules.isAirborne(config.AirHeight + 0.5, config), true, "above it")
	equal(MovementRules.isAirborne(nil, config), true, "no ground within the ray")
end)

test("airStep: climbing a tall ladder, and resting on it, is not flying", function()
	-- Up a 40-stud ladder at 8 studs a second, then a long rest near the top.
	local state = MovementRules.newState(0, ROOT_HEIGHT, 0, 0, WALK, config, 0)
	local t, y = 0, ROOT_HEIGHT
	local seen: { [string]: number } = {}
	while t < 15 do
		t += STEP
		y = math.min(40, y + 8 * STEP)
		local ground = y -- the floor is at y = 0, right under the ladder
		local climbing = MovementRules.isAirborne(ground, config)
		local verdict = MovementRules.airStep(state, ground, 0, y, 0, t, config, climbing)
		seen[verdict] = (seen[verdict] or 0) + 1
	end
	equal(seen.Flying, nil, "never flying")
	equal((seen.Climbing or 0) > 0, true, "climbing up high")
	equal(state.GroundY, 40, "a pull back would return to the ladder")
end)

test("airStep: hovering after letting go of a ladder is flying again", function()
	local state = MovementRules.newState(0, 30, 0, 0, WALK, config, 0)
	equal(MovementRules.airStep(state, 30, 0, 30, 0, 0.25, config, true), "Climbing")
	local verdict = "Climbing"
	local t = 0.25
	while verdict ~= "Flying" and t < 10 do
		t += STEP
		verdict = MovementRules.airStep(state, 30, 4, 30, 0, t, config, false)
	end
	equal(verdict, "Flying")
	equal(t <= 0.25 + config.AirSeconds + 2 * STEP, true, "the timing starts when the ladder is let go")
	equal(state.GroundX, 0, "pulled back to the ladder")
	equal(state.GroundY, 30, "at the height it held on")
end)

test("airStep: climbing makes no difference on the ground", function()
	local state = MovementRules.newState(0, ROOT_HEIGHT, 0, 0, WALK, config, 0)
	equal(MovementRules.airStep(state, ROOT_HEIGHT, 0, ROOT_HEIGHT, 0, 0.25, config, true), "Ground")
end)

-- ===== P7-M2: walking through walls =====

test("wallCrossing: nothing on the line is clear", function()
	equal(MovementRules.wallCrossing(1, nil, nil, config), "Clear")
	equal(MovementRules.wallCrossing(1, 1.2, nil, config), "Clear", "hit beyond the line")
end)

test("wallCrossing: touching a corner is only a graze", function()
	local verdict, depth = MovementRules.wallCrossing(1, 0.45, 0.45, config)
	equal(verdict, "Graze")
	equal(depth < config.WallDepth, true, "shallow")
end)

test("wallCrossing: through a 1-stud wall in one move", function()
	local verdict, depth = MovementRules.wallCrossing(3, 1, 1, config)
	equal(verdict, "Through")
	equal(depth, 1, "the wall's thickness")
end)

test("wallCrossing: ending inside a wall waits, then counts once deep enough", function()
	equal(MovementRules.wallCrossing(1.2, 1, nil, config), "Entering", "0.2 in")
	local verdict, depth = MovementRules.wallCrossing(2, 1, nil, config)
	equal(verdict, "Through", "1 in")
	equal(depth, 1, "depth")
	-- A back ray that starts inside the wall finds the far side of something else: still inside.
	equal(MovementRules.wallCrossing(2, 1, 1.5, config), "Through", "back hit before the entry")
end)

test("newState and anchor set the ground and clear positions", function()
	local state = MovementRules.newState(1, 2, 3, 0, WALK, config, 0)
	equal(state.ClearX + state.ClearY + state.ClearZ, 6, "clear")
	equal(state.GroundX + state.GroundY + state.GroundZ, 6, "ground")
	state.AirTime = 5
	MovementRules.anchor(state, 10, 20, 30, 1, WALK, config, 0)
	equal(state.ClearX + state.ClearY + state.ClearZ, 60, "clear after anchor")
	equal(state.GroundX + state.GroundY + state.GroundZ, 60, "ground after anchor")
	equal(state.AirTime, nil, "air timing restarts")
end)

test("the P7-M2 numbers are sensible", function()
	equal(config.AirHeight > ROOT_HEIGHT + JUMP_HEIGHT, true, "a jump is not in the air")
	equal(config.AirDrop < GRAVITY * config.AirSeconds * config.AirSeconds / 2 / 10, true, "far less than a fall")
	equal(config.WallDepth < 1, true, "less than a character's half width")
	local bad = table.clone(config) :: any
	bad.AirRayStuds = bad.AirHeight
	equal(#MovementRules.checkConfig(bad), 1, "the ray must reach past AirHeight")
end)

test("the P7-M5 number is sensible", function()
	-- A TrussPart is 2 studs thick; a climbing root is close to its surface.
	equal(config.ClimbReach >= 2, true, "reaches a ladder the character is on")
	equal(config.ClimbReach < config.AirHeight, true, "a ladder far below does not count")
	local bad = table.clone(config) :: any
	bad.ClimbReach = 0
	equal(#MovementRules.checkConfig(bad), 1, "ClimbReach must be above 0")
end)

Harness.finish("MovementRules")
