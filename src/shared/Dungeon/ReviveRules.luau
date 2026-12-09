--!strict
--[[
	ReviveRules
	Roblox path: ReplicatedStorage.Shared.Dungeon.ReviveRules (ModuleScript)
	File:        src/shared/Dungeon/ReviveRules.luau

	Rules for downed players and revives in a party run (GDD §9.1, P3b-M3). ReviveService on
	the server makes every decision with these; the client only uses reviveCost to label the
	revive prompt. Pure Luau (no Roblox objects), so tests/ReviveRules.spec.luau can test it.

	  - A player whose HP would reach 0 is downed instead only in an active run with at least
	    one other player, or (P3c-M3) at least one bot companion still standing
	    (canBeDowned). Truly alone, HP 0 still fails the run.
	  - A revive is checked when the teammate starts holding the prompt (checkStart) and again
	    when the hold completes (checkFinish): the server measures the hold itself, so a
	    client that skips the hold is refused. Mana is checked both times and paid only on
	    success; an interrupted revive costs nothing.
	  - The run fails when every player still in it is down and no bot is standing
	    (everyoneDown). Bots revive by the same checks, with their own mana (BotService).
]]

export type Problem =
	"Self"
	| "NotDowned"
	| "NotInRun"
	| "Dead"
	| "ReviverDowned"
	| "TooFar"
	| "Busy"
	| "NotStarted"
	| "TooQuick"
	| "LowMana"

-- What the server measured when a teammate tries to revive a downed player.
export type ReviveFacts = {
	Self: boolean, -- the reviver is the downed player
	TargetDowned: boolean,
	SameRun: boolean, -- both are in the same run
	ReviverAlive: boolean,
	ReviverDowned: boolean,
	Distance: number, -- between the two characters
	Mana: number, -- the reviver's mana (server value)
	Cost: number,
	OtherReviver: boolean?, -- start: someone else is holding the revive right now
	HeldSeconds: number?, -- finish: how long this reviver held, nil if they never started
}

export type Limits = {
	MaxDistance: number, -- Distance plus slack
	HoldSeconds: number,
	HoldSlackSeconds: number,
}

export type DownFacts = {
	InRun: boolean,
	RunActive: boolean, -- not starting, cleared or ended
	PlayersInRun: number, -- including this player
	BotsStanding: number?, -- bot companions in the run that are not down (P3c-M3)
}

local ReviveRules = {}

-- Floating-point room so that 100 * 0.3 counts as 30, not a little over.
local EPSILON = 1e-6

function ReviveRules.canBeDowned(facts: DownFacts): boolean
	if not (facts.InRun and facts.RunActive) then
		return false
	end
	return facts.PlayersInRun >= 2 or (facts.BotsStanding or 0) >= 1
end

-- Mana a revive costs: a share of the reviver's max mana, rounded up, at least 1.
function ReviveRules.reviveCost(maxMana: number, fraction: number): number
	if not (maxMana > 0) or not (fraction > 0) then
		return 1
	end
	return math.max(1, math.ceil(maxMana * fraction - EPSILON))
end

-- HP a revived player gets back: a share of max HP, rounded down, at least 1.
function ReviveRules.reviveHealth(maxHealth: number, fraction: number): number
	if not (maxHealth > 0) or not (fraction > 0) then
		return 1
	end
	return math.max(1, math.floor(maxHealth * fraction + EPSILON))
end

-- The checks both ends share, in order. Written so that NaN distances and mana are refused.
local function checkCommon(facts: ReviveFacts, limits: Limits): Problem?
	if facts.Self then
		return "Self"
	end
	if not facts.TargetDowned then
		return "NotDowned"
	end
	if not facts.SameRun then
		return "NotInRun"
	end
	if not facts.ReviverAlive then
		return "Dead"
	end
	if facts.ReviverDowned then
		return "ReviverDowned"
	end
	if not (facts.Distance <= limits.MaxDistance) then
		return "TooFar"
	end
	return nil
end

-- May this teammate start reviving? The first problem found is the reason.
function ReviveRules.checkStart(facts: ReviveFacts, limits: Limits): (boolean, Problem?)
	local problem = checkCommon(facts, limits)
	if problem then
		return false, problem
	end
	if facts.OtherReviver then
		return false, "Busy"
	end
	if not (facts.Mana >= facts.Cost) then
		return false, "LowMana"
	end
	return true, nil
end

-- Does the completed hold revive the player? Same checks again, plus the hold itself.
function ReviveRules.checkFinish(facts: ReviveFacts, limits: Limits): (boolean, Problem?)
	local problem = checkCommon(facts, limits)
	if problem then
		return false, problem
	end
	local held = facts.HeldSeconds
	if held == nil then
		return false, "NotStarted"
	end
	if not (held >= limits.HoldSeconds - limits.HoldSlackSeconds) then
		return false, "TooQuick"
	end
	if not (facts.Mana >= facts.Cost) then
		return false, "LowMana"
	end
	return true, nil
end

-- True when every player still in the run is down (and there is at least one), and no bot
-- companion is standing (`botsStanding`, P3c-M3).
function ReviveRules.everyoneDown(downed: { boolean }, botsStanding: number?): boolean
	if #downed == 0 or (botsStanding or 0) > 0 then
		return false
	end
	for _, isDown in downed do
		if not isDown then
			return false
		end
	end
	return true
end

-- Seconds of bleed-out left (never below 0).
function ReviveRules.timeLeft(downedUntil: number, now: number): number
	return math.max(0, downedUntil - now)
end

return table.freeze(ReviveRules)
