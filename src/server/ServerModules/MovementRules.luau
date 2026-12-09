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
}

export type State = {
	X: number,
	Y: number,
	Z: number,
	Budget: number,
	Time: number,
	SkipUntil: number,
	Follow: boolean, -- the grace time follows the character (a new character)
}

export type Verdict = "Ok" | "Skipped" | "TooFar"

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
