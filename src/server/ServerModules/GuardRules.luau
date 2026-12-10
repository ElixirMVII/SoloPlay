--!strict
--[[
	GuardRules (server)
	Roblox path: ServerScriptService.ServerModules.GuardRules (ModuleScript)
	File:        src/server/ServerModules/GuardRules.luau

	P6-M6 (GDD §17.9): the Shield Brute's guard. Its shield blocks sword hits that come from
	the front; hit it from the side or the back, or break the guard with a Riposte hit (the
	Duelist's passive, P6-M3). A broken guard stays down for BreakSeconds.

	Only basic sword hits ("Sword", the 3-hit combo, also a bot's swing) are blocked. Skills
	(Spin Slash, Lunge) and Core effects (Ember burn, Quake shockwave) get through: they cost
	mana or a cooldown, so the Hunter has a way through the front too.

	EnemyService calls resolve() for every hit on an enemy that has a Guard config, and shows
	the shield faded while the guard is broken.
	Pure Luau (no Roblox objects), so tests/GuardRules.spec.luau can test it with Lune.
]]

export type Config = {
	HalfAngleDegrees: number, -- the front: up to this many degrees either side of where it faces
	BreakSeconds: number, -- how long a broken guard stays down
}

-- "Sword": a basic sword swing (blocked from the front). Anything else is never blocked.
export type HitKind = "Sword" | "Skill" | "Effect"

-- "Hit": the damage goes through. "Blocked": no damage. "Break": the guard breaks and the
-- damage goes through.
export type Outcome = "Hit" | "Blocked" | "Break"

local GuardRules = {}

local function isNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- True if the attacker is in front of the enemy: (forwardX, forwardZ) is where the enemy faces
-- and (toX, toZ) goes from the enemy to the attacker, both flat on the ground. An attacker
-- standing right on the enemy counts as in front. Bad numbers count as not in front (the hit
-- goes through rather than being blocked by mistake).
function GuardRules.isFrontal(
	forwardX: number,
	forwardZ: number,
	toX: number,
	toZ: number,
	halfAngleDegrees: number
): boolean
	for _, value in { forwardX, forwardZ, toX, toZ, halfAngleDegrees } do
		if not isNumber(value) then
			return false
		end
	end
	local forwardLength = math.sqrt(forwardX * forwardX + forwardZ * forwardZ)
	if forwardLength < 1e-6 then
		return false
	end
	local toLength = math.sqrt(toX * toX + toZ * toZ)
	if toLength < 1e-3 then
		return true
	end
	local cosine = (forwardX * toX + forwardZ * toZ) / (forwardLength * toLength)
	return cosine >= math.cos(math.rad(halfAngleDegrees)) - 1e-9
end

-- True while the guard is up: it was never broken, or the break is over.
function GuardRules.isUp(brokenUntil: number?, now: number): boolean
	return brokenUntil == nil or now >= brokenUntil
end

-- What a hit does to a guarded enemy. `kind` is the kind of hit, `frontal` whether it came
-- from the front (isFrontal), `breaksGuard` whether it was a Riposte hit. Returns the outcome
-- and the new brokenUntil (unchanged unless the guard breaks).
function GuardRules.resolve(
	kind: HitKind?,
	frontal: boolean,
	breaksGuard: boolean,
	brokenUntil: number?,
	now: number,
	config: Config
): (Outcome, number?)
	if kind ~= "Sword" or not frontal or not GuardRules.isUp(brokenUntil, now) then
		return "Hit", brokenUntil
	end
	if breaksGuard then
		return "Break", now + config.BreakSeconds
	end
	return "Blocked", brokenUntil
end

-- nil if the config is usable, else what is wrong (checked at startup).
function GuardRules.checkConfig(config: any): string?
	if type(config) ~= "table" then
		return "Guard must be a table"
	end
	local angle = config.HalfAngleDegrees
	if not isNumber(angle) or angle <= 0 or angle >= 180 then
		return "HalfAngleDegrees must be more than 0 and less than 180"
	end
	local seconds = config.BreakSeconds
	if not isNumber(seconds) or seconds <= 0 then
		return "BreakSeconds must be more than 0"
	end
	return nil
end

return table.freeze(GuardRules)
