--!strict
--[[
	DungeonRules
	Roblox path: ReplicatedStorage.Shared.Dungeon.DungeonRules (ModuleScript)
	File:        src/shared/Dungeon/DungeonRules.luau

	Rules for Gates and dungeon runs (GDD §5.2, §9, §29; Phase 3a). DungeonService on the
	server makes every decision with these; the client only uses formatClock for the HUD.
	Pure Luau (no Roblox objects), so tests/DungeonRules.spec.luau can test it with Lune.

	A run's life (one session):
	  Starting --Ready--> Active --Cleared--> Cleared
	     \                  \                    \
	      `-- any end ------`-- any end ---------`--> Ended
	  "Any end" is Failed, Left, TimedOut, Disconnected or Cancelled. Ended is final, so a
	  run ends (and is cleaned up) exactly once, whatever arrives first.
]]

export type SessionState = "Starting" | "Active" | "Cleared" | "Ended"

-- What happened to a run.
export type Outcome = "Ready" | "Cleared" | "Failed" | "Left" | "TimedOut" | "Disconnected" | "Cancelled"

-- Why a Gate refused a player.
export type EntryRefusal = "NotLoaded" | "InRun" | "Dead" | "TooFar" | "Cooldown" | "LowPower" | "Full"

-- What the server measured about a player who used a Gate.
export type EntryFacts = {
	Loaded: boolean, -- the profile has loaded
	InRun: boolean, -- already in a run
	Alive: boolean,
	Distance: number, -- from the character to the Gate
	MaxDistance: number,
	CoolingDown: boolean, -- entered too recently
	Power: number?, -- nil before the data has loaded
	FreeSlot: boolean, -- an area is free for a new run
}

export type RoomSize = { X: number, Z: number }

local DungeonRules = {}

local ENDED = "Ended"

local TRANSITIONS: { [string]: { [string]: SessionState } } = {
	Starting = {
		Ready = "Active",
		Failed = ENDED,
		Left = ENDED,
		TimedOut = ENDED,
		Disconnected = ENDED,
		Cancelled = ENDED,
	},
	Active = {
		Cleared = "Cleared",
		Failed = ENDED,
		Left = ENDED,
		TimedOut = ENDED,
		Disconnected = ENDED,
		Cancelled = ENDED,
	},
	Cleared = {
		Failed = ENDED,
		Left = ENDED,
		TimedOut = ENDED,
		Disconnected = ENDED,
		Cancelled = ENDED,
	},
	Ended = {},
}

-- Can this player enter a Gate that needs `minPower`? The first problem found is the reason.
function DungeonRules.checkEntry(facts: EntryFacts, minPower: number): (boolean, EntryRefusal?)
	local power = facts.Power
	if not facts.Loaded or power == nil then
		return false, "NotLoaded"
	end
	if facts.InRun then
		return false, "InRun"
	end
	if not facts.Alive then
		return false, "Dead"
	end
	-- Written so that a NaN distance is refused too.
	if not (facts.Distance <= facts.MaxDistance) then
		return false, "TooFar"
	end
	if facts.CoolingDown then
		return false, "Cooldown"
	end
	if not (power >= minPower) then
		return false, "LowPower"
	end
	if not facts.FreeSlot then
		return false, "Full"
	end
	return true, nil
end

-- The run's next state after `outcome`, or nil if that outcome does not apply now
-- (for example a second "Left" after the run already ended).
function DungeonRules.nextState(state: SessionState, outcome: Outcome): SessionState?
	local row = TRANSITIONS[state]
	return if row then row[outcome] else nil
end

function DungeonRules.isEnded(state: SessionState): boolean
	return state == ENDED
end

-- The lowest free area number from 1 to maxSlots, or nil if all are in use.
function DungeonRules.freeSlot(used: { [number]: any }, maxSlots: number): number?
	for slot = 1, maxSlots do
		if used[slot] == nil then
			return slot
		end
	end
	return nil
end

-- How far along X area `slot` is from the first one.
function DungeonRules.slotOffset(slot: number, spacing: number): number
	return (slot - 1) * spacing
end

-- Each room's centre along Z, relative to the first room's centre. Rooms go towards -Z,
-- one after another, with a corridor of `corridorLength` between two rooms.
function DungeonRules.roomCentres(sizes: { RoomSize }, corridorLength: number): { number }
	local centres = {}
	local z = 0
	for index, size in sizes do
		if index > 1 then
			z -= sizes[index - 1].Z / 2 + corridorLength + size.Z / 2
		end
		centres[index] = z
	end
	return centres
end

-- True if a point (relative to the room centre) is at least `margin` inside the walls.
function DungeonRules.isInsideRoom(size: RoomSize, x: number, z: number, margin: number): boolean
	return math.abs(x) <= size.X / 2 - margin and math.abs(z) <= size.Z / 2 - margin
end

-- Seconds left before `endsAt` (never below 0).
function DungeonRules.timeLeft(endsAt: number, now: number): number
	return math.max(0, endsAt - now)
end

-- "m:ss" for the HUD timer, from whole seconds rounded up (59.2 s shows "1:00").
function DungeonRules.formatClock(seconds: number): string
	local whole = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

return table.freeze(DungeonRules)
