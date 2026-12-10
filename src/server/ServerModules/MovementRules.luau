--!strict
--[[
	MovementRules
	Roblox path: ServerScriptService.ServerModules.MovementRules (ModuleScript)
	File:        src/server/ServerModules/MovementRules.luau

	Movement sanity checks (GDD §17.8, §21; P5-M6): is a character's move since the last check
	possible? MovementService calls these with the server's view of each character. Pure Luau
	(numbers only), so tests/MovementRules.spec.luau can test it with Lune.

	A State is one character's allowance (see MovementConfig): the last position that was
	accepted (X, Z; Y only to pull back to), the studs it may still move (Budget), when it was
	last checked (Time), and a grace time (SkipUntil) in which positions are not judged. Only
	X and Z count: falling and jumping are never flagged.

	Grace comes in two kinds:
	  follow  a new character (spawn, respawn): its position is accepted wherever it is
	  hold    after a teleport or a pull back: positions the client sent before it got the
	          move are ignored, and the server's spot stays the one to measure from

	step() changes the state it is given and returns:
	  "Ok"       the move fits the allowance (spent; the position is accepted)
	  "Skipped"  in the grace time: nothing is judged, the allowance stays full
	  "TooFar"   impossible: nothing is accepted; the caller pulls the character back to
	             (X, Y, Z) and calls anchor()

	P7-M2 adds two checks that use the server's rays (MovementService casts them; these only
	judge the numbers):
	  airStep      flying: a character high above the ground (more than AirHeight) must keep
	               falling (AirDrop studs every AirSeconds). One that does not is "Flying" and is
	               pulled back to where it last stood (GroundX, GroundY, GroundZ).
	  wallCrossing walking through walls: the line from the last clear position (ClearX,
	               ClearY, ClearZ) to the current one may not go WallDepth studs into or through
	               a solid part. A real character's centre stays about a stud away from walls.

	P7-M5: a character beside something it can climb (a TrussPart, or a part tagged Climbable;
	MovementService finds them with the server's own spatial query, never from the client's
	Humanoid state) is "Climbing": held up like on the ground, so ladders are not flying.
]]

export type Config = {
	CheckSeconds: number,
	SpeedSlack: number,
	ExtraSpeed: number,
	BankSeconds: number,
	DashSlack: number,
	TeleportGraceSeconds: number,
	PullBackGraceSeconds: number,
	LogIntervalSeconds: number,
	-- P7-M2
	AirHeight: number,
	AirRayStuds: number,
	AirSeconds: number,
	AirDrop: number,
	WallDepth: number,
	-- P7-M5
	ClimbReach: number,
}

export type State = {
	X: number,
	Y: number,
	Z: number,
	Budget: number,
	Time: number,
	SkipUntil: number,
	Follow: boolean, -- the grace time follows the character (a new character)
	-- P7-M2: where the character last stood near the ground, and since when (AirTime, nil on
	-- the ground) and from what height (AirY) it is being timed in the air.
	GroundX: number,
	GroundY: number,
	GroundZ: number,
	AirTime: number?,
	AirY: number,
	-- P7-M2: the last position known to be outside every solid part.
	ClearX: number,
	ClearY: number,
	ClearZ: number,
}

export type Verdict = "Ok" | "Skipped" | "TooFar"

-- P7-M2. "Ground": near the ground. "Air": higher, still falling or in a grace time.
-- "Flying": high and not falling: pull back to (GroundX, GroundY, GroundZ).
-- P7-M5. "Climbing": beside something climbable, held up like on the ground.
export type AirVerdict = "Ground" | "Climbing" | "Air" | "Flying"

-- P7-M2. "Clear": nothing solid on the line. "Graze": the line only touches a solid part
-- (less than WallDepth). "Entering": the line ends inside a solid part, not deep yet (wait).
-- "Through": WallDepth or more into or through a solid part: pull back to the clear position.
export type WallVerdict = "Clear" | "Graze" | "Entering" | "Through"

local MovementRules = {}

-- Studs per second a character with `walkSpeed` may move (never below ExtraSpeed).
function MovementRules.allowedSpeed(walkSpeed: number, config: Config): number
	return math.max(0, walkSpeed) * config.SpeedSlack + config.ExtraSpeed
end

-- The most allowance that builds up by waiting.
function MovementRules.cap(walkSpeed: number, config: Config): number
	return MovementRules.allowedSpeed(walkSpeed, config) * config.BankSeconds
end

-- A new allowance at (x, y, z), full, with `grace` seconds in which nothing is judged. With
-- `follow` (a new character) the grace time accepts wherever the character goes; without it
-- the grace time holds (x, y, z) as the spot to measure from.
function MovementRules.newState(
	x: number,
	y: number,
	z: number,
	now: number,
	walkSpeed: number,
	config: Config,
	grace: number,
	follow: boolean?
): State
	return {
		X = x,
		Y = y,
		Z = z,
		Budget = MovementRules.cap(walkSpeed, config),
		Time = now,
		SkipUntil = now + math.max(0, grace),
		Follow = follow == true,
		GroundX = x,
		GroundY = y,
		GroundZ = z,
		AirTime = nil,
		AirY = y,
		ClearX = x,
		ClearY = y,
		ClearZ = z,
	}
end

-- Starts again at (x, y, z) after a teleport or a pull back: a full allowance and a holding
-- grace time.
function MovementRules.anchor(
	state: State,
	x: number,
	y: number,
	z: number,
	now: number,
	walkSpeed: number,
	config: Config,
	grace: number
)
	local fresh = MovementRules.newState(x, y, z, now, walkSpeed, config, grace)
	state.X, state.Y, state.Z = fresh.X, fresh.Y, fresh.Z
	state.Budget, state.Time, state.SkipUntil = fresh.Budget, fresh.Time, fresh.SkipUntil
	state.Follow = false
	state.GroundX, state.GroundY, state.GroundZ = x, y, z
	state.AirTime, state.AirY = nil, y
	state.ClearX, state.ClearY, state.ClearZ = x, y, z
end

-- Adds `studs` to the allowance (a dodge the server accepted). It may go above the cap.
function MovementRules.grant(state: State, studs: number)
	state.Budget += math.max(0, studs)
end

-- Checks the move from the last accepted position to (x, y, z) at time `now`. Returns the
-- verdict and the distance (X and Z only).
function MovementRules.step(
	state: State,
	x: number,
	y: number,
	z: number,
	now: number,
	walkSpeed: number,
	config: Config
): (Verdict, number)
	local elapsed = math.max(0, now - state.Time)
	state.Time = now
	local cap = MovementRules.cap(walkSpeed, config)
	if state.Budget < cap then
		state.Budget = math.min(cap, state.Budget + MovementRules.allowedSpeed(walkSpeed, config) * elapsed)
	end
	local dx, dz = x - state.X, z - state.Z
	local distance = math.sqrt(dx * dx + dz * dz)
	if now < state.SkipUntil then
		if state.Follow then
			state.X, state.Y, state.Z = x, y, z
		end
		state.Budget = math.max(state.Budget, cap)
		return "Skipped", distance
	end
	if distance <= state.Budget then
		state.Budget -= distance
		state.X, state.Y, state.Z = x, y, z
		return "Ok", distance
	end
	return "TooFar", distance
end

-- P5-M9: whether the position just given to `step` may be used (for a range check). Ok: yes.
-- TooFar: no. Skipped: during a new character's follow grace, yes; during a hold grace (after
-- a teleport or a pull back), only within the allowance from the held spot.
function MovementRules.isAccepted(state: State, verdict: Verdict, distance: number): boolean
	if verdict == "Ok" then
		return true
	elseif verdict == "Skipped" then
		return state.Follow or distance <= state.Budget
	end
	return false
end

-- P7-M2: flying. Call at every regular check with the distance from the character's root
-- down to the solid ground under it (nil: none within AirRayStuds). Changes the state.
-- P7-M5: `climbing` is true when the server found something climbable within ClimbReach.
-- Only ask for it when the character would otherwise be in the air (see isAirborne).
function MovementRules.airStep(
	state: State,
	groundDistance: number?,
	x: number,
	y: number,
	z: number,
	now: number,
	config: Config,
	climbing: boolean?
): AirVerdict
	if not MovementRules.isAirborne(groundDistance, config) then
		state.GroundX, state.GroundY, state.GroundZ = x, y, z
		state.AirTime = nil
		return "Ground"
	end
	if climbing == true then
		-- Held up by a ladder: a pull back from here returns to this spot, and a fall from
		-- the top is timed afresh.
		state.GroundX, state.GroundY, state.GroundZ = x, y, z
		state.AirTime = nil
		return "Climbing"
	end
	-- A grace time (a teleport, a pull back, a new character) restarts the timing.
	if now < state.SkipUntil or state.AirTime == nil then
		state.AirTime, state.AirY = now, y
		return "Air"
	end
	if now - (state.AirTime :: number) >= config.AirSeconds then
		-- A real fall drops hundreds of studs in AirSeconds.
		if state.AirY - y < config.AirDrop then
			return "Flying"
		end
		state.AirTime, state.AirY = now, y
	end
	return "Air"
end

-- P7-M5: whether a character with the ground `groundDistance` below its root (nil: none within
-- AirRayStuds) is high enough to be timed in the air. MovementService looks for climbable
-- parts only then.
function MovementRules.isAirborne(groundDistance: number?, config: Config): boolean
	return groundDistance == nil or groundDistance > config.AirHeight
end

-- P7-M2: walking through walls. `length`: the line from the last clear position to the
-- current one. `forward`: distance along it to the first solid surface (nil: none). `back`:
-- distance from the current position back along the line to the first solid surface (nil:
-- none). A ray that starts inside a part does not find that part, so a `back` that is nil or
-- further than the forward hit means the current position is inside the solid. Returns the
-- verdict and how deep the line went into solid parts (studs).
function MovementRules.wallCrossing(
	length: number,
	forward: number?,
	back: number?,
	config: Config
): (WallVerdict, number)
	if forward == nil or forward >= length then
		return "Clear", 0
	end
	local past = length - forward -- how far the line goes beyond the first solid surface
	if back == nil or back > past + 1e-3 then
		if past >= config.WallDepth then
			return "Through", past
		end
		return "Entering", past
	end
	local depth = past - back
	if depth >= config.WallDepth then
		return "Through", depth
	end
	return "Graze", math.max(0, depth)
end

-- Mistakes in MovementConfig (empty when fine).
function MovementRules.checkConfig(config: Config): { string }
	local problems: { string } = {}
	local function positive(name: string, value: unknown)
		if type(value) ~= "number" or value <= 0 then
			table.insert(problems, `{name} {tostring(value)} must be above 0`)
		end
	end
	positive("CheckSeconds", config.CheckSeconds)
	positive("BankSeconds", config.BankSeconds)
	positive("ExtraSpeed", config.ExtraSpeed)
	positive("LogIntervalSeconds", config.LogIntervalSeconds)
	positive("AirHeight", config.AirHeight)
	positive("AirSeconds", config.AirSeconds)
	positive("AirDrop", config.AirDrop)
	positive("WallDepth", config.WallDepth)
	positive("ClimbReach", config.ClimbReach)
	if
		type(config.AirRayStuds) ~= "number"
		or type(config.AirHeight) ~= "number"
		or config.AirRayStuds <= config.AirHeight
	then
		table.insert(problems, `AirRayStuds {tostring(config.AirRayStuds)} must be above AirHeight`)
	end
	if type(config.SpeedSlack) ~= "number" or config.SpeedSlack < 1 then
		table.insert(problems, `SpeedSlack {tostring(config.SpeedSlack)} must be at least 1`)
	end
	if type(config.DashSlack) ~= "number" or config.DashSlack < 1 then
		table.insert(problems, `DashSlack {tostring(config.DashSlack)} must be at least 1`)
	end
	if type(config.TeleportGraceSeconds) ~= "number" or config.TeleportGraceSeconds < 0 then
		table.insert(problems, "TeleportGraceSeconds must not be below 0")
	end
	if type(config.PullBackGraceSeconds) ~= "number" or config.PullBackGraceSeconds < 0 then
		table.insert(problems, "PullBackGraceSeconds must not be below 0")
	end
	return problems
end

return table.freeze(MovementRules)
