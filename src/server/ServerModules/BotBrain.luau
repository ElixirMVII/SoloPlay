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

	Fighting (P3c-M2), checked before following:
	  - chooseTarget(): only enemies within EngageRange of the player (and that the player can
	    see; BotService checks that). An enemy that is attacking the player comes first;
	    otherwise the bot keeps its target, or takes the one closest to itself. No target
	    while the player cannot be followed, so bots never fight on (or hit a boss) alone.
	  - combatAction(): step out of a telegraph first ("Dodge"), then hit a target within
	    AttackRange ("Attack", or "Hold" until its next hit is ready), or go to it
	    ("Approach"). nil means follow the player.
	  - hitDamage(): a bot deals DamageShare of its player's sword damage per second.

	Reviving (P3c-M3), checked after dodging (but a bot already holding a revive does not
	dodge) and before fighting:
	  - chooseRevive(): the downed player first; otherwise the downed bot it is already
	    reviving, or the closest. Never one another bot is already reviving, and a downed bot
	    only when this bot has the mana (for the player it goes and waits for its mana).
	  - reviveAction(): go to the downed one ("Approach"), then wait for mana ("Wait"), start
	    holding ("Start"), keep holding ("Hold") and finish ("Finish"). BotService checks the
	    start and the finish with Shared/Dungeon/ReviveRules, the players' rules.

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

-- ===== Fighting (P3c-M2) =====

-- An enemy a bot could fight, measured by BotService.
export type Candidate = {
	Id: any, -- anything that identifies the enemy
	DistanceToBot: number, -- from the bot to the enemy's edge, studs
	DistanceToOwner: number, -- from the player to the enemy, studs
	AttackingOwner: boolean, -- the enemy is fighting the player
}

-- BotConfig.Combat
export type CombatConfig = {
	EngageRange: number,
	AttackRange: number,
}

export type CombatAction = "Dodge" | "Attack" | "Hold" | "Approach"

export type CombatFacts = {
	Dodge: boolean, -- inside a telegraph and decided to step out of it
	HasTarget: boolean,
	TargetDistance: number, -- to the target's edge, studs
	ReadyToAttack: boolean, -- the bot's next hit is ready
}

local function better(a: Candidate, b: Candidate): boolean
	if a.AttackingOwner ~= b.AttackingOwner then
		return a.AttackingOwner
	end
	return a.DistanceToBot < b.DistanceToBot
end

-- The enemy the bot fights now, or nil. `current` is the one it fought last update.
function BotBrain.chooseTarget(
	candidates: { Candidate },
	current: any?,
	ownerAvailable: boolean,
	config: CombatConfig
): any?
	if not ownerAvailable then
		return nil
	end
	local best: Candidate? = nil
	local kept: Candidate? = nil
	local anyAttackingOwner = false
	for _, candidate in candidates do
		local near = candidate.DistanceToOwner <= config.EngageRange
			and candidate.DistanceToBot == candidate.DistanceToBot
		if near then
			if candidate.AttackingOwner then
				anyAttackingOwner = true
			end
			if current ~= nil and candidate.Id == current then
				kept = candidate
			end
			if not best or better(candidate, best) then
				best = candidate
			end
		end
	end
	-- Keep the current target unless someone else is attacking the player and it is not.
	if kept and (kept.AttackingOwner or not anyAttackingOwner) then
		return kept.Id
	end
	return if best then best.Id else nil
end

-- What a fighting bot does now, or nil to follow the player.
function BotBrain.combatAction(facts: CombatFacts, config: CombatConfig): CombatAction?
	if facts.Dodge then
		return "Dodge"
	end
	if not facts.HasTarget then
		return nil
	end
	if facts.TargetDistance <= config.AttackRange then
		return if facts.ReadyToAttack then "Attack" else "Hold"
	end
	return "Approach"
end

-- Damage of one bot hit: `share` of the player's sword damage per second, over `interval`
-- seconds. `comboDamage` are the player's combo hits (with their Attack and STR) and
-- `comboIntervals` the recovery after each. Whole number, at least 1.
function BotBrain.hitDamage(
	comboDamage: { number },
	comboIntervals: { number },
	share: number,
	interval: number
): number
	local total, time = 0, 0
	for index, damage in comboDamage do
		total += damage
		time += comboIntervals[index] or 0
	end
	local value = if time > 0 then total / time * share * interval else 0
	if value ~= value or value == math.huge then
		return 1
	end
	return math.max(1, math.floor(value + 0.5))
end

-- ===== Reviving (P3c-M3) =====

-- Someone downed that a bot could revive, measured by BotService.
export type ReviveCandidate = {
	Id: any, -- anything that identifies them
	IsOwner: boolean, -- the bot's player (otherwise another bot)
	Distance: number, -- from this bot, studs
	Taken: boolean, -- another bot is already reviving them
}

-- BotConfig.Revive plus DungeonConfig.Revive.HoldSeconds
export type ReviveConfig = {
	ReachDistance: number,
	HoldSeconds: number,
}

export type ReviveAction = "Approach" | "Wait" | "Start" | "Hold" | "Finish"

export type ReviveFacts = {
	Distance: number, -- to the downed one, studs
	EnoughMana: boolean, -- the bot has the mana a revive costs
	HeldSeconds: number?, -- how long the bot has held this revive, nil if not started
}

-- Whom the bot revives now, or nil. `current` is the one it revived last update.
function BotBrain.chooseRevive(candidates: { ReviveCandidate }, current: any?, enoughMana: boolean): any?
	local owner: ReviveCandidate? = nil
	local kept: ReviveCandidate? = nil
	local closest: ReviveCandidate? = nil
	for _, candidate in candidates do
		if not candidate.Taken and candidate.Distance == candidate.Distance then
			if candidate.IsOwner then
				owner = candidate
			elseif enoughMana then
				if current ~= nil and candidate.Id == current then
					kept = candidate
				end
				if not closest or candidate.Distance < closest.Distance then
					closest = candidate
				end
			end
		end
	end
	local chosen = owner or kept or closest
	return if chosen then chosen.Id else nil
end

-- What a reviving bot does now.
function BotBrain.reviveAction(facts: ReviveFacts, config: ReviveConfig): ReviveAction
	if not (facts.Distance <= config.ReachDistance) then
		return "Approach"
	end
	local held = facts.HeldSeconds
	if held == nil then
		return if facts.EnoughMana then "Start" else "Wait"
	end
	if held >= config.HoldSeconds then
		return "Finish"
	end
	return "Hold"
end

return table.freeze(BotBrain)
