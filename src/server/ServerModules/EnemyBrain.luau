--!strict
--[[
	EnemyBrain (server)
	Roblox path: ServerScriptService.ServerModules.EnemyBrain (ModuleScript)
	File:        src/server/ServerModules/EnemyBrain.luau

	The enemy state machine (GDD §8). Seven states:
	  Idle -> Detect -> Chase -> Telegraph -> Recover -> (Chase again or Return) ... Defeated

	  Idle      stands at its spawn; notices a player within DetectRange (or one who hits it)
	  Detect    short pause with a "!" before it chases (DetectSeconds)
	  Chase     walks to the target; when close enough (AttackRange) it starts an attack
	  Telegraph shows where it will hit, for TelegraphSeconds, then the hit happens ("Attack")
	  Recover   a pause after the hit (RecoverSeconds): the safe moment to hit back
	  Return    the target escaped (too far, or the enemy went too far from its spawn):
	            walks home, ignores players, and is healed when it arrives ("Reset")
	  Defeated  health reached 0; comes back after RespawnSeconds ("Respawn")

	P3c-M2: when the target is lost while chasing or after an attack (a teammate or bot went
	down, left or was defeated), the enemy turns to another fighter who hit it or is near
	(Aggressor, NearestTarget) instead of walking home, as long as it is within LeashRange.

	step() only decides the next state; EnemyService moves the enemy, shows the telegraph,
	and deals the damage when step() returns the "Attack" event.
	P3a-M3: a boss has several attacks with their own timing. EnemyService sets the state's
	Duration when a Telegraph or Recover starts; without it the config's seconds are used.
	P4-M6: a ranged enemy (NeedsSightToAttack) only starts an attack when no wall is between
	it and the target (TargetVisible); otherwise it keeps walking closer. With RetreatRange it
	steps back during Recover while the target is that close (shouldRetreat; EnemyService
	moves it).
	Pure Luau (no Roblox objects), so tests/EnemyBrain.spec.luau can test it with Lune.
]]

export type StateName = "Idle" | "Detect" | "Chase" | "Telegraph" | "Recover" | "Return" | "Defeated"

export type State = {
	Name: StateName,
	Since: number, -- when this state started
	Target: any?, -- the player being fought (any value works as an id)
	Duration: number?, -- this Telegraph's or Recover's own length (a boss attack), else config
}

-- What the enemy knows this tick, measured by EnemyService.
export type Perception = {
	Alive: boolean,
	TargetValid: boolean, -- State.Target still exists, is alive and in the same context
	TargetDistance: number,
	NearestTarget: any?, -- closest valid, visible player or ally within DetectRange (nil if none);
	-- measured while Idle, and while chasing or recovering without a valid target (P3c-M2)
	Aggressor: any?, -- a valid player or ally who hit this enemy since the last tick
	DistanceFromSpawn: number,
	-- P4-M6: true if no wall is between the enemy and its target. Only measured for enemies
	-- with NeedsSightToAttack while chasing (nil otherwise).
	TargetVisible: boolean?,
}

export type Config = {
	DetectRange: number,
	LoseRange: number,
	LeashRange: number,
	AttackRange: number,
	DetectSeconds: number,
	TelegraphSeconds: number,
	RecoverSeconds: number,
	RespawnSeconds: number,
	ReturnArriveDistance: number,
	NeedsSightToAttack: boolean?, -- P4-M6: attack only when TargetVisible is true
	RetreatRange: number?, -- P4-M6: step back during Recover while the target is closer
}

local EnemyBrain = {}

function EnemyBrain.newState(now: number): State
	return { Name = "Idle", Since = now, Target = nil }
end

local function enter(name: StateName, now: number, target: any?): State
	return { Name = name, Since = now, Target = target }
end

-- Returns the next state and, when the state changes, an event name:
-- "Detect", "Lost", "Chase", "Telegraph", "Attack", "Return", "Reset", "Defeated", "Respawn".
function EnemyBrain.step(state: State, p: Perception, now: number, config: Config): (State, string?)
	if state.Name ~= "Defeated" and not p.Alive then
		return enter("Defeated", now, nil), "Defeated"
	end

	local elapsed = now - state.Since
	local name = state.Name

	if name == "Defeated" then
		if elapsed >= config.RespawnSeconds then
			return enter("Idle", now, nil), "Respawn"
		end
	elseif name == "Idle" then
		local target = p.Aggressor or p.NearestTarget
		if target ~= nil then
			return enter("Detect", now, target), "Detect"
		end
	elseif name == "Detect" then
		if not p.TargetValid then
			return enter("Idle", now, nil), "Lost"
		elseif elapsed >= config.DetectSeconds then
			return enter("Chase", now, state.Target), "Chase"
		end
	elseif name == "Chase" then
		if not p.TargetValid then
			local other = p.Aggressor or p.NearestTarget
			if other ~= nil and p.DistanceFromSpawn <= config.LeashRange then
				return enter("Chase", now, other), "Chase"
			end
			return enter("Return", now, nil), "Return"
		elseif p.TargetDistance > config.LoseRange or p.DistanceFromSpawn > config.LeashRange then
			return enter("Return", now, nil), "Return"
		elseif p.TargetDistance <= config.AttackRange then
			if not config.NeedsSightToAttack or p.TargetVisible == true then
				return enter("Telegraph", now, state.Target), "Telegraph"
			end
		end
	elseif name == "Telegraph" then
		-- The hit always happens at the end of the telegraph, on whoever is in the area.
		if elapsed >= (state.Duration or config.TelegraphSeconds) then
			return enter("Recover", now, state.Target), "Attack"
		end
	elseif name == "Recover" then
		if elapsed >= (state.Duration or config.RecoverSeconds) then
			local keepFighting = p.TargetValid
				and p.TargetDistance <= config.LoseRange
				and p.DistanceFromSpawn <= config.LeashRange
			if keepFighting then
				return enter("Chase", now, state.Target), "Chase"
			end
			local other = if p.TargetValid then nil else p.Aggressor or p.NearestTarget
			if other ~= nil and p.DistanceFromSpawn <= config.LeashRange then
				return enter("Chase", now, other), "Chase"
			end
			return enter("Return", now, nil), "Return"
		end
	elseif name == "Return" then
		if p.DistanceFromSpawn <= config.ReturnArriveDistance then
			return enter("Idle", now, nil), "Reset"
		end
	end

	return state, nil
end

-- P4-M6: true if the enemy should step away from its target now: it is recovering after an
-- attack, it has a RetreatRange, and the target is closer than that.
function EnemyBrain.shouldRetreat(state: State, targetDistance: number, config: Config): boolean
	local range = config.RetreatRange
	return state.Name == "Recover" and range ~= nil and targetDistance < range
end

return table.freeze(EnemyBrain)
