--!strict
--[[
	BotBrain (server)
	Roblox path: ServerScriptService.ServerModules.BotBrain (ModuleScript)
	File:        src/server/ServerModules/BotBrain.luau

	Decides what a bot companion does next (GDD §25, P3c-M1). BotService measures the facts
	once per update and carries out the action; step() only decides.

	Following the player:
	  - Each bot has its own spot behind the player (BotService works it out).
	  - A standing bot starts walking when its spot is further than StartDistance, and stops
	    within StopDistance (two distances, so it does not start and stop every update).
	  - Further than CatchUpDistance from its spot it runs.
	  - Too far from the player (TeleportDistance, for example after a fall) it is moved next
	    to them at once.
	  - A walking bot that hardly moves jumps once after JumpAfterSeconds; if it is still
	    stuck after StuckSeconds it is moved next to the player.
	  - While the player cannot be followed (out of the run, defeated), it stands still.

	Pure Luau (no Roblox objects), so tests/BotBrain.spec.luau can test it with Lune.
]]

export type Action = "Stand" | "Walk" | "Run" | "Jump" | "Teleport"

export type State = {
	Moving: boolean,
	-- While moving: when the bot last made progress, how far it has moved since then, and
	-- whether it already jumped in this stuck spell.
	ProgressAt: number,
	Travelled: number,
	Jumped: boolean,
}

-- What BotService measured this update.
export type Facts = {
	OwnerAvailable: boolean, -- the player is in the same run and alive
	DistanceToOwner: number, -- 3D, studs
	DistanceToSlot: number, -- on the ground, studs
	Moved: number, -- how far the bot moved since the last update, studs
}

-- BotConfig.Follow
export type Config = {
	StartDistance: number,
	StopDistance: number,
	CatchUpDistance: number,
	TeleportDistance: number,
	JumpAfterSeconds: number,
	StuckSeconds: number,
	StuckStuds: number,
}

local BotBrain = {}

function BotBrain.newState(now: number): State
	return { Moving = false, ProgressAt = now, Travelled = 0, Jumped = false }
end

local function standing(now: number): State
	return BotBrain.newState(now)
end

-- A number that is not NaN, or `fallback`.
local function sane(value: number, fallback: number): number
	return if value == value then value else fallback
end

-- The next state and what to do now.
function BotBrain.step(state: State, facts: Facts, now: number, config: Config): (State, Action)
	if not facts.OwnerAvailable then
		return standing(now), "Stand"
	end
	local toOwner = sane(facts.DistanceToOwner, math.huge)
	local toSlot = sane(facts.DistanceToSlot, math.huge)
	if toOwner > config.TeleportDistance then
		return standing(now), "Teleport"
	end

	if not state.Moving then
		if toSlot <= config.StartDistance then
			return state, "Stand"
		end
		-- Start walking (or running) towards the spot.
		local started: State = { Moving = true, ProgressAt = now, Travelled = 0, Jumped = false }
		return started, if toSlot > config.CatchUpDistance then "Run" else "Walk"
	end

	if toSlot <= config.StopDistance then
		return standing(now), "Stand"
	end

	-- Still on the way: has it moved enough lately?
	local nextState: State = {
		Moving = true,
		ProgressAt = state.ProgressAt,
		Travelled = state.Travelled + math.max(0, sane(facts.Moved, 0)),
		Jumped = state.Jumped,
	}
	if nextState.Travelled >= config.StuckStuds then
		nextState.ProgressAt = now
		nextState.Travelled = 0
		nextState.Jumped = false
	end
	local stuckFor = now - nextState.ProgressAt
	if stuckFor >= config.StuckSeconds then
		return standing(now), "Teleport"
	end
	if stuckFor >= config.JumpAfterSeconds and not nextState.Jumped then
		nextState.Jumped = true
		return nextState, "Jump"
	end
	return nextState, if toSlot > config.CatchUpDistance then "Run" else "Walk"
end

return table.freeze(BotBrain)
