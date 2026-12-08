--!strict
--[[
	ComboRules
	Roblox path: ReplicatedStorage.Shared.Combat.ComboRules (ModuleScript)
	File:        src/shared/Combat/ComboRules.luau

	Timing rules for the 3-hit sword combo (GDD §7.1, §26). Used by both sides:
	  - server (CombatService): decides whether an attack is allowed and which hit it is.
	    It passes a small tolerance for network timing.
	  - client (CombatController): predicts the same thing, so it can buffer early presses.

	How the timing works, for hit number `step`:
	  - After a hit, the next attack is allowed after HitInterval[step] seconds ("recovery").
	  - If the next attack comes within ComboWindow seconds after that, the combo continues
	    (hit 1 -> 2 -> 3). Otherwise it starts again at hit 1.
	  - After the last hit, the combo always starts again at hit 1.

	Pure Luau (no Roblox services), so tests/ComboRules.spec.luau can test it with Lune.
]]

export type Config = {
	HitCount: number,
	HitInterval: { number },
	ComboWindow: number,
}

export type State = {
	Step: number, -- the last accepted hit (0 = no hit yet)
	LastTime: number, -- when it was accepted (seconds, from the caller's clock)
}

local ComboRules = {}

function ComboRules.newState(): State
	return { Step = 0, LastTime = -math.huge }
end

-- The earliest time the next attack is allowed (without tolerance).
function ComboRules.readyAt(state: State, config: Config): number
	if state.Step == 0 then
		return -math.huge
	end
	return state.LastTime + config.HitInterval[state.Step]
end

-- Returns (true, newState) if an attack at time `now` is allowed, or (false, "TooSoon").
-- `tolerance` lets an attack through slightly early and keeps the combo slightly longer,
-- to absorb network timing differences. The client passes 0.
function ComboRules.tryAttack(state: State, now: number, config: Config, tolerance: number): (boolean, State | string)
	local step = 1
	if state.Step > 0 then
		local elapsed = now - state.LastTime
		local interval = config.HitInterval[state.Step]
		if elapsed < interval - tolerance then
			return false, "TooSoon"
		end
		if state.Step < config.HitCount and elapsed <= interval + config.ComboWindow + tolerance then
			step = state.Step + 1
		end
	end
	return true, { Step = step, LastTime = now }
end

return table.freeze(ComboRules)
