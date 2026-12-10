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
	  "Any end" is Failed, Left, TimedOut, Disconnected or Cancelled; a cleared run can also
	  be Closed (its time to leave ran out). Ended is final, so a run ends (and is cleaned up)
	  exactly once, whatever arrives first.

	Room progress (P3a-M2): each room counts its living enemies. The defeat that brings a room
	to 0 clears it exactly once (its door opens). The run is cleared when every room is.

	Enemy scaling (P3b-M4): enemyScale gives health and damage multipliers from the number
	of players (and bots, Phase 3c) who entered.

	Party runs (P3b-M2): only the party leader can open a Gate. Each other member is checked
	like the leader (splitParty), from further away; those who pass come along, the others
	stay behind with the reason. Nobody joins a run once it has started.

	Random layouts (P5-M4): rollRooms picks one run's rooms. The first room (exit portal) and
	the last room (boss) never move; a dungeon with MiddleRooms gets that many of the rooms
	between them, all different, in a random order. A room with Groups gets one of its enemy
	groups. The server rolls once when the run opens, so everyone in the run shares it.

	Special dungeons (P5-M5): rollRule gives a Gate its special rule (or none) from one roll;
	ruleWalkSpeed and describeRule say what the rule does; checkSpecial finds config mistakes.

	Gate needs (P6-M5): a dungeon may also need a level (MinLevel) and a Hunter rank
	(MinHunterRank) on top of its Power. gateNeeds turns those into a Needs table for
	checkEntry and splitParty ("LowRank", "LowLevel"); checkNeeds and checkClassUnlocks find
	config mistakes.
]]

export type SessionState = "Starting" | "Active" | "Cleared" | "Ended"

-- What happened to a run.
export type Outcome = "Ready" | "Cleared" | "Failed" | "Left" | "TimedOut" | "Disconnected" | "Cancelled" | "Closed"

-- Why a Gate refused a player.
export type EntryRefusal =
	"NotLoaded"
	| "InRun"
	| "NotLeader"
	| "Dead"
	| "TooFar"
	| "Cooldown"
	| "LowRank" -- P6-M5
	| "LowLevel" -- P6-M5
	| "LowPower"
	| "Full"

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
	NotPartyLeader: boolean?, -- in a party but not its leader (P3b-M2)
	Level: number?, -- P6-M5: the player's level (nil before load)
	RankIndex: number?, -- P6-M5: position of the player's Hunter rank (1 = first)
}

-- P6-M5: what a Gate needs besides Power (gateNeeds). Nil fields need nothing.
export type Needs = {
	Level: number?,
	RankIndex: number?,
}

-- A party member to check when the leader opens a Gate (P3b-M2).
export type MemberCheck = {
	Id: number, -- the member's UserId
	Facts: EntryFacts, -- measured from the member's own position and data
}

export type LeftBehind = {
	Id: number,
	Reason: EntryRefusal,
}

-- DungeonConfig.Scaling (P3b-M4).
export type Scaling = {
	HealthPerExtraPlayer: number,
	DamagePerExtraPlayer: number,
	BotWeight: number,
}

export type RoomSize = { X: number, Z: number }

-- The parts of DungeonConfig that a layout roll reads (P5-M4).
export type Placement = { Type: string, X: number, Z: number }
export type LayoutRoom = {
	Name: string,
	Size: RoomSize,
	Enemies: { Placement },
	Hint: string?,
	Groups: { { Placement } }?,
}
export type Layout = { Rooms: { LayoutRoom }, MiddleRooms: number? }

-- DungeonConfig.SpecialRule and DungeonConfig.Special (P5-M5).
export type SpecialRule = { DisplayName: string, EnemySpeed: number, MaterialBonus: number }
export type Special = { Chance: number, Rules: { string } }

-- Living enemies per room (P3a-M2). Rooms are numbered in the order players reach them.
export type Progress = {
	Alive: { number },
	Cleared: { boolean },
}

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
		Closed = ENDED,
	},
	Ended = {},
}

-- Can this player enter a Gate that needs `minPower` (and, P6-M5, `needs`)? The first problem
-- found is the reason.
function DungeonRules.checkEntry(facts: EntryFacts, minPower: number, needs: Needs?): (boolean, EntryRefusal?)
	local power = facts.Power
	if not facts.Loaded or power == nil then
		return false, "NotLoaded"
	end
	if facts.InRun then
		return false, "InRun"
	end
	if facts.NotPartyLeader then
		return false, "NotLeader"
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
	-- P6-M5. Written so that a missing or NaN value is refused too.
	if needs and needs.RankIndex and not ((facts.RankIndex or 0) >= needs.RankIndex) then
		return false, "LowRank"
	end
	if needs and needs.Level and not ((facts.Level or 0) >= needs.Level) then
		return false, "LowLevel"
	end
	if not (power >= minPower) then
		return false, "LowPower"
	end
	if not facts.FreeSlot then
		return false, "Full"
	end
	return true, nil
end

-- Which party members come along when their leader opens a Gate (P3b-M2): each one must
-- pass checkEntry on their own facts (their FreeSlot and NotPartyLeader are ignored: the
-- leader has the area and is the one opening it). Keeps the order given.
function DungeonRules.splitParty(
	members: { MemberCheck },
	minPower: number,
	needs: Needs?
): ({ number }, { LeftBehind })
	local taken: { number } = {}
	local left: { LeftBehind } = {}
	for _, member in members do
		local facts = table.clone(member.Facts)
		facts.FreeSlot = true
		facts.NotPartyLeader = false
		local ok, reason = DungeonRules.checkEntry(facts, minPower, needs)
		if ok then
			table.insert(taken, member.Id)
		else
			table.insert(left, { Id = member.Id, Reason = reason or "NotLoaded" })
		end
	end
	return taken, left
end

-- How much stronger enemies are for `players` players and `bots` bots (P3b-M4): health and
-- damage multipliers, 1 for one player. Strange counts count as one player.
function DungeonRules.enemyScale(players: number, bots: number, scaling: Scaling): (number, number)
	local people = if players == players then players else 1
	local helpers = if bots == bots then bots else 0
	local effective = math.max(1, people + math.max(0, helpers) * scaling.BotWeight)
	local extra = effective - 1
	return 1 + extra * scaling.HealthPerExtraPlayer, 1 + extra * scaling.DamagePerExtraPlayer
end

-- A whole number from 0 to `maxBots`; anything else (NaN, fractions, strange values) is 0.
local function botCount(value: number, maxBots: number): number
	if type(value) ~= "number" or value ~= value or value % 1 ~= 0 then
		return 0
	end
	return math.clamp(value, 0, math.max(0, maxBots))
end

-- The bot choice after one press of the Gate's Bots prompt (P3c-M1): 0, 1, ... maxBots,
-- then back to 0.
function DungeonRules.nextBotChoice(current: number, maxBots: number): number
	local limit = botCount(maxBots, maxBots)
	local now = botCount(current, limit)
	return if now >= limit then 0 else now + 1
end

-- How many bots come into a run (GDD §25, P3c-M1): the opener's choice, but only in a
-- one-player run of a player who is not in a party.
function DungeonRules.botsForRun(choice: number, groupSize: number, inParty: boolean, maxBots: number): number
	if inParty or groupSize ~= 1 then
		return 0
	end
	return botCount(choice, maxBots)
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

-- Progress for a run whose rooms have these enemy counts. A room without enemies starts cleared.
function DungeonRules.newProgress(enemyCounts: { number }): Progress
	local alive, cleared = {}, {}
	for index, count in enemyCounts do
		local whole = math.max(0, math.floor(count))
		alive[index] = whole
		cleared[index] = whole == 0
	end
	return { Alive = alive, Cleared = cleared }
end

-- One enemy of room `room` was defeated. Returns true only for the defeat that clears the
-- room (so its door opens exactly once). Unknown or already cleared rooms change nothing.
function DungeonRules.enemyDefeated(progress: Progress, room: number): boolean
	if progress.Cleared[room] ~= false then
		return false
	end
	local alive = math.max(0, progress.Alive[room] - 1)
	progress.Alive[room] = alive
	if alive == 0 then
		progress.Cleared[room] = true
		return true
	end
	return false
end

-- The first room that is not cleared yet (the one the players are fighting in), or nil if
-- every room is cleared.
function DungeonRules.currentRoom(progress: Progress): number?
	for index, cleared in progress.Cleared do
		if not cleared then
			return index
		end
	end
	return nil
end

function DungeonRules.allCleared(progress: Progress): boolean
	return DungeonRules.currentRoom(progress) == nil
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

-- P5-M4: every enemy group a room can get: its Groups, or else its Enemies.
function DungeonRules.roomGroups(room: LayoutRoom): { { Placement } }
	local groups = room.Groups
	if groups ~= nil then
		return groups
	end
	return { room.Enemies }
end

-- P5-M4: the rooms of one run, in the order players reach them. The first and last rooms stay
-- in place. With `middleRooms`, that many different rooms from between them come in a random
-- order; without it, every room keeps its place. A room with Groups gets one of them as its
-- Enemies (and no Groups). `nextInteger(min, max)` returns a whole number from min to max:
-- Random:NextInteger on the server, a fake in tests. Returns new tables; the config is not
-- changed.
function DungeonRules.rollRooms(
	rooms: { LayoutRoom },
	middleRooms: number?,
	nextInteger: (number, number) -> number
): { LayoutRoom }
	local count = #rooms
	local order: { number } = {}
	if middleRooms == nil or count <= 2 then
		for index = 1, count do
			order[index] = index
		end
	else
		local pool: { number } = {}
		for index = 2, count - 1 do
			table.insert(pool, index)
		end
		table.insert(order, 1)
		for _ = 1, math.min(middleRooms, #pool) do
			table.insert(order, table.remove(pool, nextInteger(1, #pool)) :: number)
		end
		table.insert(order, count)
	end

	local rolled: { LayoutRoom } = {}
	for _, index in order do
		local room = rooms[index]
		local copy = table.clone(room)
		local groups = room.Groups
		if groups ~= nil and #groups > 0 then
			copy.Enemies = groups[nextInteger(1, #groups)]
		end
		copy.Groups = nil
		table.insert(rolled, copy)
	end
	return rolled
end

-- P5-M4: mistakes in the dungeons' layouts (empty when fine). MiddleRooms must be a whole
-- number from 1 to the number of rooms between the first and the last. A room with Groups
-- leaves Enemies empty, and each group has at least one enemy.
function DungeonRules.checkLayouts(dungeons: { [string]: Layout }): { string }
	local problems: { string } = {}
	for dungeonId, dungeon in dungeons do
		local middle = dungeon.MiddleRooms
		if middle ~= nil then
			local between = #dungeon.Rooms - 2
			if type(middle) ~= "number" or middle % 1 ~= 0 or middle < 1 or middle > between then
				table.insert(problems, `{dungeonId}: MiddleRooms {tostring(middle)} is not from 1 to {between}`)
			end
		end
		for _, room in dungeon.Rooms do
			local groups = room.Groups
			if groups ~= nil then
				if #room.Enemies > 0 then
					table.insert(problems, `{dungeonId} {room.Name}: has both Groups and Enemies`)
				end
				if #groups == 0 then
					table.insert(problems, `{dungeonId} {room.Name}: Groups is empty`)
				end
				for index, group in groups do
					if #group == 0 then
						table.insert(problems, `{dungeonId} {room.Name}: group {index} has no enemies`)
					end
				end
			end
		end
	end
	return problems
end

-- P5-M5: the rule a Gate gets from one roll, or nil for none. `nextNumber()` returns a number
-- from 0 up to (not including) 1 and `nextInteger(min, max)` a whole number from min to max:
-- a server Random, fakes in tests.
function DungeonRules.rollRule(
	special: Special?,
	nextNumber: () -> number,
	nextInteger: (number, number) -> number
): string?
	if special == nil or #special.Rules == 0 then
		return nil
	end
	if nextNumber() >= special.Chance then
		return nil
	end
	return special.Rules[nextInteger(1, #special.Rules)]
end

-- P5-M5: an enemy's walk speed under a rule's `multiplier`. A faster rule never takes it above
-- `cap` (players must be able to walk away), and never slows an enemy down.
function DungeonRules.ruleWalkSpeed(base: number, multiplier: number, cap: number): number
	if multiplier <= 1 then
		return base
	end
	return math.max(base, math.min(base * multiplier, cap))
end

-- P5-M5: what a rule does, for the Gate card and the run banner, e.g.
-- "Enemies move 20% faster · Materials +50%".
function DungeonRules.describeRule(rule: SpecialRule): string
	local parts: { string } = {}
	local speed = math.floor((rule.EnemySpeed - 1) * 100 + 0.5)
	if speed > 0 then
		table.insert(parts, `Enemies move {speed}% faster`)
	end
	local bonus = math.floor(rule.MaterialBonus * 100 + 0.5)
	if bonus > 0 then
		table.insert(parts, `Materials +{bonus}%`)
	end
	return table.concat(parts, " · ")
end

-- P5-M5: mistakes in the special rules and the dungeons' Special (empty when fine).
function DungeonRules.checkSpecial(
	dungeons: { [string]: { Special: Special? } },
	rules: { [string]: SpecialRule },
	rollSeconds: number
): { string }
	local problems: { string } = {}
	if type(rollSeconds) ~= "number" or rollSeconds < 10 then
		table.insert(problems, `SpecialRollSeconds {tostring(rollSeconds)} is below 10`)
	end
	for ruleId, rule in rules do
		if type(rule.DisplayName) ~= "string" or rule.DisplayName == "" then
			table.insert(problems, `rule {ruleId}: no DisplayName`)
		end
		local speed, bonus = rule.EnemySpeed, rule.MaterialBonus
		if type(speed) ~= "number" or speed < 1 or speed > 2 then
			table.insert(problems, `rule {ruleId}: EnemySpeed {tostring(speed)} is not from 1 to 2`)
		elseif type(bonus) ~= "number" or bonus < 0 or bonus > 2 then
			table.insert(problems, `rule {ruleId}: MaterialBonus {tostring(bonus)} is not from 0 to 2`)
		elseif DungeonRules.describeRule(rule) == "" then
			table.insert(problems, `rule {ruleId}: does nothing`)
		end
	end
	for dungeonId, dungeon in dungeons do
		local special = dungeon.Special
		if special ~= nil then
			local chance = special.Chance
			if type(chance) ~= "number" or chance <= 0 or chance > 1 then
				table.insert(problems, `{dungeonId}: Special.Chance {tostring(chance)} is not above 0 and at most 1`)
			end
			if #special.Rules == 0 then
				table.insert(problems, `{dungeonId}: Special has no rules`)
			end
			for _, ruleId in special.Rules do
				if rules[ruleId] == nil then
					table.insert(problems, `{dungeonId}: unknown special rule {tostring(ruleId)}`)
				end
			end
		end
	end
	return problems
end

-- P4-M5: mistakes in the dungeons' PromotesTo (empty when fine). It must be a Hunter rank id
-- from `rankIds` (lowest first), and not the first rank (nobody can be promoted to it).
function DungeonRules.checkPromotions(dungeons: { [string]: { PromotesTo: string? } }, rankIds: { string }): { string }
	local problems: { string } = {}
	for dungeonId, dungeon in dungeons do
		local target = dungeon.PromotesTo
		if target ~= nil then
			local index = table.find(rankIds, target)
			if not index then
				table.insert(problems, `{dungeonId}: PromotesTo {tostring(target)} is not a Hunter rank`)
			elseif index == 1 then
				table.insert(problems, `{dungeonId}: nobody can be promoted to the first rank`)
			end
		end
	end
	return problems
end

-- P6-M5: what a dungeon needs besides Power, for checkEntry. `rankIndexOf`: Hunter rank id →
-- position (1 = first). Nil when it needs nothing more. An unknown rank needs one past the
-- last, so nobody gets in (checkNeeds reports it).
function DungeonRules.gateNeeds(
	dungeon: { MinLevel: number?, MinHunterRank: string? },
	rankIndexOf: { [string]: number }
): Needs?
	local level = dungeon.MinLevel
	local rank = dungeon.MinHunterRank
	if level == nil and rank == nil then
		return nil
	end
	local rankIndex: number? = nil
	if rank ~= nil then
		local count = 0
		for _ in rankIndexOf do
			count += 1
		end
		rankIndex = rankIndexOf[rank] or count + 1
	end
	return { Level = level, RankIndex = rankIndex }
end

-- P6-M5: mistakes in the dungeons' MinLevel and MinHunterRank (empty when fine). MinLevel must
-- be a whole number from 2 to `maxLevel`; MinHunterRank a Hunter rank id other than the first
-- (everyone has that one).
function DungeonRules.checkNeeds(
	dungeons: { [string]: { MinLevel: number?, MinHunterRank: string? } },
	rankIds: { string },
	maxLevel: number
): { string }
	local problems: { string } = {}
	for dungeonId, dungeon in dungeons do
		local level: unknown = dungeon.MinLevel
		if level ~= nil then
			if type(level) ~= "number" or level ~= level or level % 1 ~= 0 or level < 2 or level > maxLevel then
				table.insert(problems, `{dungeonId}: MinLevel must be a whole number from 2 to {maxLevel}`)
			end
		end
		local rank: unknown = dungeon.MinHunterRank
		if rank ~= nil then
			local index = table.find(rankIds, rank :: any)
			if not index then
				table.insert(problems, `{dungeonId}: MinHunterRank {tostring(rank)} is not a Hunter rank`)
			elseif index == 1 then
				table.insert(problems, `{dungeonId}: MinHunterRank is the first rank, which everyone has`)
			end
		end
	end
	return problems
end

-- P6-M5: mistakes in the dungeons' UnlocksClass (empty when fine). It must be a class in
-- `classes` other than `base` (everyone has the base class).
function DungeonRules.checkClassUnlocks(
	dungeons: { [string]: { UnlocksClass: string? } },
	classes: { [string]: any },
	base: string
): { string }
	local problems: { string } = {}
	for dungeonId, dungeon in dungeons do
		local class: unknown = dungeon.UnlocksClass
		if class ~= nil then
			if type(class) ~= "string" or classes[class] == nil then
				table.insert(problems, `{dungeonId}: UnlocksClass {tostring(class)} is not a class`)
			elseif class == base then
				table.insert(problems, `{dungeonId}: UnlocksClass is the base class, which everyone has`)
			end
		end
	end
	return problems
end

return table.freeze(DungeonRules)
