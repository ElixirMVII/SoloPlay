--!strict
--[[
	DungeonService (server)
	Roblox path: ServerScriptService.Services.DungeonService (ModuleScript)
	File:        src/server/Services/DungeonService.luau

	Gates and dungeon runs (GDD §5.2, §9, §14.5, §29; Phase 3a).

	P3a-M1:
	  - Builds a Gate at every part in Workspace.TestArena.Gates (and, from P4-M1,
	    Workspace.Overworld.Gates) that has a DungeonId attribute (a DungeonConfig.Dungeons key).
	  - A player holds the Gate's ProximityPrompt. Roblox fires Triggered on the server with the
	    player, so no custom remote is needed. The server then checks everything itself
	    (DungeonRules.checkEntry): rate limit, profile loaded, not already in a run, alive,
	    close to the Gate, entry cooldown, Power at least the rank minimum (RankConfig) and a
	    free area. A refusal goes to that player as
	    PlayerStateSync("DungeonNotice", { Reason, Power, Required }).
	  - A run (session) has its own id, which is also its ContextId: players and enemies in it
	    only see and hit each other (GDD §14.5). Its area is built far from the arena
	    (DungeonBuilder, in Workspace.Runtime.DungeonSessions); the server asks Roblox to
	    stream it to the player, then moves them in with full HP and mana.
	  - A run ends exactly once (DungeonRules.nextState), whatever comes first: the exit portal
	    ("Left"), death ("Failed", GDD §9.1), leaving the game ("Disconnected") or the time
	    limit ("TimedOut"). The players get the arena context back, living players are moved
	    to the Gate, and the area and its enemies are removed.
	  - The player's client gets PlayerStateSync("Dungeon", { Active, ... }) when it changes.

	P3a-M2:
	  - Rooms come in order (DungeonConfig; P5-M4 rolls it). Every enemy belongs to its room; a room
	    with enemies is sealed on its far side. The defeat that brings a room to 0 opens its
	    door exactly once (DungeonRules.enemyDefeated) and tells the player ("DoorOpened").
	  - When every room is cleared the run is Cleared ("RunCleared"): an exit portal appears in
	    the last room, and after DungeonConfig.Session.ClearedCloseSeconds the run is Closed
	    and the players are sent back to the Gate. The boss (P3a-M3) is the last room's enemy.

	P3a-M3:
	  - The last room holds the boss (EnemyConfig IsBoss). When it notices the player
	    (EnemyService.EnemyEngaged) the way into its arena is sealed ("BossAwake") and the
	    HUD shows its health bar (BossId in the run view). Defeating it clears the last room,
	    so the run is Cleared and the way back opens.
	  - Solo: HP 0 is a failed run (P3a-M1); the player respawns by the Gate and can try again.

	P3a-M4:
	  - DungeonService.RunCleared fires once when a run is cleared, with (sessionId, runId,
	    dungeonId, players): the players still in the run. RewardService gives the rewards;
	    runId is a GUID that no other run on any server shares (the reward's grant id).

	P3b-M2 (party runs):
	  - A player in a party can open a Gate only as its leader ("NotLeader"). The leader is
	    checked as before; every other member is checked the same way from their own position
	    and data (DungeonRules.splitParty), within DungeonConfig.Gate.PartyGatherDistance of
	    the Gate. Those who pass enter the same run; the others stay behind and are told why
	    ("LeftBehind"), and the leader is told how many stayed ("PartyLeftBehind").
	  - Nobody joins a run after it has opened, party or not.
	  - A player who dies, uses an exit portal or leaves the game leaves the run alone; the
	    others go on ("MemberDefeated", "MemberLeft"). The last player out ends the run with
	    their outcome (Failed, Left, Disconnected), as in Phase 3a. Downed and revive replace
	    death in a party in P3b-M3.
	  - When the boss arena seals, living teammates still outside it are brought in, so
	    nobody is shut out of the fight.
	  - Rewards are unchanged: every player still in the run when it is cleared gets their own
	    reward once (RewardService, one grant per profile).

	P3b-M4 (scaling and disconnects):
	  - Enemies get DungeonRules.enemyScale health and damage for the number of players who
	    entered (DungeonConfig.Scaling), set once when the run opens.
	  - A player who leaves the game leaves the run alone (P3b-M2); the last one out ends it
	    and its area and enemies are removed at once. A player who comes back starts in the
	    arena and cannot rejoin the run.

	P3b-M3 (downed and revive, ReviveService):
	  - DungeonService.PlayerLeftRun fires (player, sessionId, outcome) for every player who
	    leaves a run, also when the run ends. GetRunPlayers(sessionId) and FailRun(sessionId)
	    let ReviveService fail a run whose players are all down.
	  - A downed player cannot use an exit portal ("Downed").

	P3c-M1 (bot companions, BotService):
	  - The Gate's second prompt ("Bots", a tap) cycles the player's choice 0, 1, 2, 0 ...
	    (DungeonRules.nextBotChoice). The server keeps the choice; it shows it to the player
	    as their BotChoice attribute and a "BotChoice" notice. A player in a party is refused
	    ("BotsSoloOnly").
	  - Bots come only into a one-player run of a player with no party
	    (DungeonRules.botsForRun); GetRun(player).Bots says how many. They never count for
	    the Power check. Since P3c-M3 each bot makes the enemies stronger by
	    DungeonConfig.Scaling.BotWeight of a player (set once when the run opens).
	  - DungeonService.PlayerEnteredRun fires (player, sessionId) once the player is inside;
	    BotService then brings the bots in next to them, and removes them on PlayerLeftRun.

	P4-M3 (Tutorial Gate):
	  - The Tutorial Gate in the Hub is a Gate like the others with an "Unranked" rank (Power
	    0). Its rooms have a Hint (DungeonConfig) that the run view sends while the player is
	    in that room. Its first clear gives the first Monster Core (RewardService).

	P5-M4 (random layouts):
	  - When a run opens, the server rolls its rooms once (DungeonRules.rollRooms with a
	    server Random) and keeps them in session.Layout. The area, the enemies and the HUD
	    all use that layout. A dungeon with MiddleRooms gets a random choice and order of its
	    middle rooms, and a room with Groups gets one of its enemy groups. The first room
	    (exit portal) and the boss room never move. The open log line names the rooms.
	  - Studio test switch: DungeonService:SetFixedLayouts(true) makes every run take the first
	    middle rooms and the first enemy groups (the layout from before P5-M4), so the older
	    test checklists still match. Refused outside Studio.

	P5-M5 (special dungeons):
	  - A Gate of a dungeon with Special (DungeonConfig) rolls its rule at startup and every
	    DungeonConfig.SpecialRollSeconds (DungeonRules.rollRule with a server Random). The
	    rule goes on the Gate panel's GateRule attribute (the client's Gate card) and on a
	    second sign above the Gate. A timer, not each run: leaving and entering again does not
	    give a new roll.
	  - A run takes its Gate's rule when it opens (session.Rule) and keeps it. Its enemies walk
	    faster (EnemyScale.Speed, never above DungeonConfig.MaxEnemyWalkSpeed), the run view
	    sends Rule (the HUD shows it), and RewardService reads it with GetRunRule for the
	    material bonus.
	  - Studio test switch: DungeonService:SetGateRule(dungeonId, ruleId) keeps that rule on the
	    dungeon's Gates; SetGateRule(dungeonId, nil) goes back to rolling. Refused outside
	    Studio.

	P5-M7 (load tests): DungeonService:DevOpenRun(player, dungeonId, bots) opens a run for one
	player with 0-2 bots without the Gate checks (docs/tests/P5-M7.md). Refused outside Studio.

	P6-M5 (Class Trial): a dungeon with MinLevel or MinHunterRank (DungeonConfig) also checks
	the player's level and Hunter rank, read from their profile (DungeonRules.gateNeeds and
	checkEntry: "LowRank", "LowLevel"; party members the same way). The refusal notice says
	what is missing: LowLevel has Level and Required, LowRank has Rank (a Hunter rank id).
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local EnemyConfig = require(ReplicatedStorage.Shared.Config.EnemyConfig)
local DungeonConfig = require(ReplicatedStorage.Shared.Config.DungeonConfig)
local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local RankConfig = require(ReplicatedStorage.Shared.Config.RankConfig)
local DungeonRules = require(ReplicatedStorage.Shared.Dungeon.DungeonRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local CombatantRegistry = require(ServerScriptService.ServerModules.CombatantRegistry)
local DungeonBuilder = require(ServerScriptService.ServerModules.DungeonBuilder)
local PlayerCombatState = require(ServerScriptService.ServerModules.PlayerCombatState)
local RateLimiter = require(ServerScriptService.ServerModules.RateLimiter)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local EnemyService = require(script.Parent.EnemyService)
local MovementService = require(script.Parent.MovementService)
local PartyService = require(script.Parent.PartyService)
local PowerService = require(script.Parent.PowerService)
local PlayerDataService = require(script.Parent.PlayerDataService)

type GateEntry = {
	DungeonId: string,
	Dungeon: DungeonConfig.Dungeon,
	RankName: string, -- shown to players, for example "D Rank"
	MinPower: number,
	Needs: DungeonRules.Needs?, -- P6-M5: level and Hunter rank, besides Power
	Built: DungeonBuilder.Gate,
	Rule: string?, -- P5-M5: the special rule this Gate has now (a SpecialRules key)
}

type Session = {
	Id: string, -- also the ContextId of everything in the run
	RunId: string, -- unique across all servers (reward grant ids, P3a-M4)
	Gate: GateEntry,
	Layout: DungeonConfig.Dungeon, -- this run's rooms, rolled when it opens (P5-M4)
	Rule: string?, -- the special rule the Gate had when the run opened (P5-M5)
	Slot: number,
	State: DungeonRules.SessionState,
	Players: { Player }, -- the players still in the run
	Area: DungeonBuilder.Area?,
	EndsAt: number, -- workspace:GetServerTimeNow() time
	Connections: { RBXScriptConnection },
	Watches: { [Player]: { RBXScriptConnection } }, -- each player's character (P3b-M2)
	Progress: DungeonRules.Progress, -- living enemies per room (P3a-M2)
	EnemyRoom: { [CombatantRegistry.Combatant]: number }, -- which room each enemy belongs to
	Boss: CombatantRegistry.Combatant?, -- the last room's boss (P3a-M3)
	ArenaSealed: boolean, -- the boss has noticed a player and its arena is sealed
	Bots: number, -- bot companions that come along (P3c-M1; only in a one-player run)
}

local GATE_WAIT_SECONDS = 10
-- Workspace children whose Gates folder is read at startup (P4-M1: the overworld too).
local GATE_PLACES = { "TestArena", "Overworld" }
-- After a failed run the area stays until the player has respawned (Players.RespawnTime is
-- 5 s by default), so their camera does not watch the dungeon disappear.
local FAILED_CLEANUP_SECONDS = 6

local sessionsFolder: Folder
local gatesFolder: Folder
local stateSync: RemoteEvent

local sessions: { [string]: Session } = {}
local sessionOf: { [Player]: Session } = {}
local usedSlots: { [number]: Session } = {}
local enterAllowedAt: { [Player]: number } = {}
local nextSessionNumber = 0
-- Prompts are held, not spammed: a few per second is plenty.
local promptLimiter = RateLimiter.new(3, 1)
-- The Bots prompt is a tap; its own limit, so choosing does not use up the Enter presses.
local botsLimiter = RateLimiter.new(4, 1)
-- Each player's bot choice (P3c-M1). Kept between runs; forgotten when they leave the game.
local botChoice: { [Player]: number } = {}
-- (sessionId, runId, dungeonId, players) when a run is cleared (P3a-M4).
local runCleared: Signal.Signal<string, string, string, { Player }> = Signal.new()
-- (player, sessionId, outcome) when a player leaves a run or the run ends (P3b-M3).
local playerLeftRun: Signal.Signal<Player, string, string> = Signal.new()
-- (player, sessionId) once a player is inside a run (P3c-M1).
local playerEnteredRun: Signal.Signal<Player, string> = Signal.new()
local lastLogAt: { [string]: number } = {}
-- Rolls each run's layout (P5-M4) and the Gates' special rules (P5-M5). Only the server rolls.
local layoutRandom = Random.new()
-- Studio test switch (P5-M4): every run gets the first choices (SetFixedLayouts).
local fixedLayouts = false
-- Every Gate built (P5-M5: their rules are rolled together).
local gateEntries: { GateEntry } = {}
-- P6-M5: Hunter rank id → position (1 = first), for Gate needs.
local rankIndexOf: { [string]: number } = {}
for index, hunterRank in RankConfig.Hunter do
	rankIndexOf[hunterRank.Id] = index
end
-- Studio test switch (P5-M5): dungeon id -> the rule its Gates keep (SetGateRule).
local forcedRules: { [string]: string } = {}

local DungeonService = {}

-- Fires once when a run is cleared: (sessionId, runId, dungeonId, players still in the run).
DungeonService.RunCleared = runCleared

-- Fires for every player who leaves a run, also when the whole run ends:
-- (player, sessionId, outcome). Fired after the run's own cleanup.
DungeonService.PlayerLeftRun = playerLeftRun

-- Fires once a player has been moved into a run: (player, sessionId) (P3c-M1).
DungeonService.PlayerEnteredRun = playerEnteredRun

-- Refusals are logged at most once per second per player and reason.
local function logRefusal(player: Player, reason: string, detail: string?)
	local key = `{player.UserId}:{reason}`
	local now = os.clock()
	if (lastLogAt[key] or -math.huge) + 1 <= now then
		lastLogAt[key] = now
		print(`[VOIDRA][Dungeon] Refused {player.Name}: {reason}{detail or ""}`)
	end
end

-- The player's character, humanoid and root, if they are in the game and alive.
local function livingParts(player: Player): (Model?, Humanoid?, BasePart?)
	if player.Parent ~= Players then
		return nil, nil, nil
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character and humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return character, humanoid, root
	end
	return nil, nil, nil
end

local function distanceTo(player: Player, part: BasePart): number
	local _, _, root = livingParts(player)
	return if root then (root.Position - part.Position).Magnitude else math.huge
end

local function maxPromptDistance(): number
	return DungeonConfig.Gate.PromptDistance + DungeonConfig.Gate.DistanceSlack
end

-- PlayerStateSync("DungeonNotice", { Reason, Power, Required, ... }). `extra` may add Power,
-- Required, Name, Detail or Count.
local function notice(player: Player, reason: string, extra: { [string]: any }?)
	if player.Parent == Players then
		local data: { [string]: any } = { Reason = reason, Power = 0, Required = 0 }
		if extra then
			for key, value in extra do
				data[key] = value
			end
		end
		stateSync:FireClient(player, "DungeonNotice", data)
	end
end

-- What the player's HUD shows about the run.
local function runView(session: Session, result: string?): { [string]: any }
	local ended = DungeonRules.isEnded(session.State)
	local rooms = session.Layout.Rooms
	local current = DungeonRules.currentRoom(session.Progress)
	local shown = current or #rooms
	local view: { [string]: any } = {
		Active = not ended,
		State = session.State,
		Name = session.Gate.Dungeon.DisplayName,
		Rank = session.Gate.RankName,
		EndsAt = session.EndsAt,
		Room = shown,
		Rooms = #rooms,
		RoomName = rooms[shown].Name,
		EnemiesLeft = if current and not ended then session.Progress.Alive[current] else 0,
		Result = result,
		-- P4-M3: the room's hint (Tutorial Gate), until the run is cleared.
		Hint = if current and not ended then rooms[current].Hint else nil,
		-- P5-M5: the run's special rule (a SpecialRules key), for the whole run.
		Rule = session.Rule,
	}
	-- The boss bar, while the boss fights (P3a-M3).
	local boss = session.Boss
	if boss and boss.Alive and session.ArenaSealed and not ended then
		view.BossId = boss.Id
		view.BossName = (EnemyConfig :: any)[boss.EnemyType].DisplayName
	end
	return view
end

local function noticeAll(session: Session, reason: string)
	for _, player in session.Players do
		notice(player, reason)
	end
end

local function sendRun(session: Session, result: string?)
	local view = runView(session, result)
	for _, player in session.Players do
		if player.Parent == Players then
			stateSync:FireClient(player, "Dungeon", view)
		end
	end
end

local function removeArea(session: Session)
	if session.Area then
		session.Area.Model:Destroy()
		session.Area = nil
	end
	if usedSlots[session.Slot] == session then
		usedSlots[session.Slot] = nil
	end
	sessions[session.Id] = nil
end

-- Ends or advances a run. Does nothing if `outcome` does not apply in the run's state, so a
-- run is cleaned up exactly once even if death, the exit and a disconnect arrive together.
local function endRun(session: Session, outcome: DungeonRules.Outcome)
	local nextState = DungeonRules.nextState(session.State, outcome)
	if not nextState or nextState == "Active" or nextState == "Cleared" then
		-- "Ready" and "Cleared" are handled where they happen (moveIn, clearRun).
		return
	end
	session.State = nextState

	for _, connection in session.Connections do
		connection:Disconnect()
	end
	table.clear(session.Connections)
	for _, watch in session.Watches do
		for _, connection in watch do
			connection:Disconnect()
		end
	end
	table.clear(session.Watches)

	for _, player in session.Players do
		if sessionOf[player] == session then
			sessionOf[player] = nil
		end
		if player.Parent == Players and outcome ~= "Disconnected" then
			PlayerCombatState.setContext(player, CombatConfig.DefaultContextId)
			local character = livingParts(player)
			if character then
				-- Living players go back to the Gate. A dead player respawns at the spawn.
				-- P5-M6: through MovementService, so the move is not flagged.
				MovementService:Teleport(player, session.Gate.Built.ReturnCFrame)
			end
		end
	end
	sendRun(session, outcome)
	table.clear(session.EnemyRoom)

	local removed = EnemyService:DespawnContext(session.Id)
	print(`[VOIDRA][Dungeon] {session.Id} ended: {outcome} ({removed} enemies removed)`)
	if outcome == "Failed" then
		task.delay(FAILED_CLEANUP_SECONDS, removeArea, session)
	else
		removeArea(session)
	end
	for _, player in table.clone(session.Players) do
		playerLeftRun:Fire(player, session.Id, outcome)
	end
end

local function unwatch(session: Session, player: Player)
	local watch = session.Watches[player]
	if watch then
		for _, connection in watch do
			connection:Disconnect()
		end
		session.Watches[player] = nil
	end
end

-- Takes one player out of a run that goes on without them (P3b-M2). When they are the last
-- player in it, the run ends with `outcome` instead, as in Phase 3a. `result` is what their
-- own HUD shows when the run goes on (for example "Defeated"). Safe to call twice.
local function leaveRun(session: Session, player: Player, outcome: DungeonRules.Outcome, result: string?)
	if sessionOf[player] ~= session or DungeonRules.isEnded(session.State) then
		return
	end
	local index = table.find(session.Players, player)
	if not index then
		return
	end
	if #session.Players <= 1 then
		endRun(session, outcome)
		return
	end

	table.remove(session.Players, index)
	sessionOf[player] = nil
	unwatch(session, player)
	local shown = result or outcome
	if player.Parent == Players and outcome ~= "Disconnected" then
		PlayerCombatState.setContext(player, CombatConfig.DefaultContextId)
		local character = livingParts(player)
		if character then
			MovementService:Teleport(player, session.Gate.Built.ReturnCFrame)
		end
		local view = runView(session, shown)
		view.Active = false
		view.BossId = nil
		view.BossName = nil
		stateSync:FireClient(player, "Dungeon", view)
	end
	print(`[VOIDRA][Dungeon] {player.Name} left {session.Id}: {shown} ({#session.Players} still in)`)
	local reason = if outcome == "Failed" then "MemberDefeated" else "MemberLeft"
	for _, other in session.Players do
		notice(other, reason, { Name = player.DisplayName })
	end
	sendRun(session)
	playerLeftRun:Fire(player, session.Id, outcome)
end

local function watchCharacter(session: Session, player: Player, humanoid: Humanoid)
	unwatch(session, player)
	session.Watches[player] = {
		-- HP 0 takes the player out of the run (GDD §9.1); the last one out fails it.
		-- Downed and revive come in P3b-M3.
		humanoid.Died:Connect(function()
			leaveRun(session, player, "Failed", "Defeated")
		end),
		-- A character replaced some other way (for example a reset) counts the same.
		player.CharacterRemoving:Connect(function()
			leaveRun(session, player, "Failed", "Defeated")
		end),
	}
end

-- Waits for the area to stream to the player, then moves them in.
local function moveIn(session: Session, player: Player)
	local area = session.Area
	if not area then
		return
	end
	local entry = area.EntryCFrame
	local streamed, streamError = pcall(function()
		player:RequestStreamAroundAsync(entry.Position, DungeonConfig.Session.StreamTimeoutSeconds)
	end)
	if not streamed then
		-- Not fatal: the area then streams in around the player after the move.
		warn(`[VOIDRA][Dungeon] Streaming around {session.Id} failed: {streamError}`)
	end

	-- The run may have ended while we waited (the player left the game, for example), or the
	-- others may already have cleared it.
	if sessionOf[player] ~= session then
		return
	end
	if session.State ~= "Starting" and session.State ~= "Active" then
		leaveRun(session, player, "Cancelled", "Missed")
		return
	end
	local character, humanoid = livingParts(player)
	if not character or not humanoid then
		leaveRun(session, player, "Cancelled", "Missed")
		return
	end

	PlayerCombatState.setContext(player, session.Id)
	humanoid.Health = humanoid.MaxHealth
	PlayerCombatState.setMana(player, PlayerCombatState.getMaxMana(player))
	MovementService:Teleport(player, entry)
	watchCharacter(session, player, humanoid)

	-- The first player in makes the run Active; the others join it while it is Active.
	if session.State == "Starting" then
		session.State = DungeonRules.nextState(session.State, "Ready") or session.State
	end
	sendRun(session)
	print(`[VOIDRA][Dungeon] {player.Name} entered {session.Id}`)
	playerEnteredRun:Fire(player, session.Id)
end

-- `panel` is the exit portal the prompt belongs to (the first room's, or the last room's
-- after clearing).
local function onExitTriggered(session: Session, player: Player, panel: BasePart)
	if not promptLimiter:allow(player) then
		logRefusal(player, "RateLimited")
		return
	end
	if sessionOf[player] ~= session or not session.Area then
		logRefusal(player, "NotInThisRun")
		return
	end
	if not (distanceTo(player, panel) <= maxPromptDistance()) then
		logRefusal(player, "TooFar")
		return
	end
	if PlayerCombatState.isDowned(player) then
		logRefusal(player, "Downed")
		return
	end
	leaveRun(session, player, "Left")
end

-- Every room is cleared (P3a-M2): the run is won. Runs exactly once per run.
local function clearRun(session: Session)
	local nextState = DungeonRules.nextState(session.State, "Cleared")
	if nextState ~= "Cleared" then
		return
	end
	session.State = nextState
	local closeSeconds = DungeonConfig.Session.ClearedCloseSeconds
	-- The HUD timer now counts down to the moment the players are sent back.
	session.EndsAt = workspace:GetServerTimeNow() + closeSeconds

	local area = session.Area
	if area then
		-- The boss is defeated: the way back opens too.
		DungeonBuilder.openEntrance(area, #area.Rooms)
		local prompt, panel = DungeonBuilder.buildFinalExit(area)
		table.insert(
			session.Connections,
			prompt.Triggered:Connect(function(who: Player)
				onExitTriggered(session, who, panel)
			end)
		)
	end
	task.delay(closeSeconds, endRun, session, "Closed")

	print(`[VOIDRA][Dungeon] {session.Id} cleared`)
	noticeAll(session, "RunCleared")
	sendRun(session)

	-- Rewards (P3a-M4): only players who are still in this run.
	local present: { Player } = {}
	for _, player in session.Players do
		if player.Parent == Players and player:GetAttribute("ContextId") == session.Id then
			table.insert(present, player)
		end
	end
	runCleared:Fire(session.Id, session.RunId, session.Gate.DungeonId, present)
end

-- Teammates who are still outside room `index` when it seals are brought in, so nobody is
-- shut out of the boss fight (P3b-M2). Only living players who have entered the run.
local function bringIntoRoom(session: Session, area: DungeonBuilder.Area, index: number)
	local room = area.Rooms[index]
	local target = DungeonBuilder.entranceCFrame(area, index)
	if not room or not target then
		return
	end
	local size = { X = room.Size.X, Z = room.Size.Z }
	for _, player in session.Players do
		local character, _, root = livingParts(player)
		if character and root and player:GetAttribute("ContextId") == session.Id then
			local offset = root.Position - room.Centre
			if not DungeonRules.isInsideRoom(size, offset.X, offset.Z, 0) then
				MovementService:Teleport(player, target)
				print(`[VOIDRA][Dungeon] {player.Name} brought into the boss arena of {session.Id}`)
			end
		end
	end
end

-- The boss noticed a player (P3a-M3): seal its arena so the fight cannot be escaped and reset.
local function onEnemyEngaged(record: CombatantRegistry.Combatant)
	local session = sessions[record.ContextId]
	if not session or session.State ~= "Active" or session.Boss ~= record or session.ArenaSealed then
		return
	end
	session.ArenaSealed = true
	local area = session.Area
	local room = session.EnemyRoom[record]
	if area and room then
		DungeonBuilder.sealEntrance(area, room)
		bringIntoRoom(session, area, room)
	end
	print(`[VOIDRA][Dungeon] {session.Id} boss fight started`)
	noticeAll(session, "BossAwake")
	sendRun(session)
end

local function onEnemyDefeated(record: CombatantRegistry.Combatant)
	local session = sessions[record.ContextId]
	if not session or session.State ~= "Active" then
		return
	end
	local room = session.EnemyRoom[record]
	session.EnemyRoom[record] = nil
	if room and DungeonRules.enemyDefeated(session.Progress, room) then
		local area = session.Area
		local hadDoor = area ~= nil and area.Rooms[room].Door ~= nil
		if area then
			DungeonBuilder.openDoor(area, room, false)
		end
		print(`[VOIDRA][Dungeon] {session.Id} room {room} cleared`)
		if DungeonRules.allCleared(session.Progress) then
			clearRun(session)
			return
		elseif hadDoor then
			noticeAll(session, "DoorOpened")
		end
	end
	sendRun(session)
end

-- This run's layout (P5-M4): a copy of the dungeon with its rooms rolled.
local function rollLayout(dungeon: DungeonConfig.Dungeon): DungeonConfig.Dungeon
	local layout = table.clone(dungeon)
	layout.Rooms = DungeonRules.rollRooms(dungeon.Rooms, dungeon.MiddleRooms, function(min: number, max: number)
		if fixedLayouts then
			return min
		end
		return layoutRandom:NextInteger(min, max)
	end) :: any
	return layout
end

-- Opens a run for `group` (the player who opened the Gate first, then their party members),
-- with `bots` bot companions (P3c-M1; 0 unless the group is one player with no party).
local function startRun(gate: GateEntry, group: { Player }, slot: number, bots: number)
	nextSessionNumber += 1
	local id = "Dungeon" .. nextSessionNumber
	local layout = rollLayout(gate.Dungeon)
	local session: Session = {
		Id = id,
		RunId = HttpService:GenerateGUID(false),
		Gate = gate,
		Layout = layout,
		Rule = gate.Rule,
		Slot = slot,
		State = "Starting",
		Players = table.clone(group),
		Area = nil,
		EndsAt = workspace:GetServerTimeNow() + DungeonConfig.Session.MaxRunSeconds,
		Connections = {},
		Watches = {},
		Progress = DungeonRules.newProgress({}),
		EnemyRoom = {},
		Boss = nil,
		ArenaSealed = false,
		Bots = bots,
	}
	sessions[id] = session
	usedSlots[slot] = session
	for _, player in group do
		sessionOf[player] = session
	end

	local originConfig = DungeonConfig.Session.AreaOrigin
	local origin = Vector3.new(
		originConfig.X + DungeonRules.slotOffset(slot, DungeonConfig.Session.SlotSpacing),
		originConfig.Y,
		originConfig.Z
	)
	local built, result = pcall(DungeonBuilder.buildArea, layout, origin, id)
	if not built then
		warn(`[VOIDRA][Dungeon] Could not build {id}: {result}`)
		endRun(session, "Cancelled")
		-- After endRun, so this line replaces its "run was cancelled" message.
		for _, player in group do
			notice(player, "OpenFailed")
		end
		return
	end
	local area = result :: DungeonBuilder.Area
	session.Area = area
	area.Model.Parent = sessionsFolder
	table.insert(
		session.Connections,
		area.ExitPrompt.Triggered:Connect(function(who: Player)
			onExitTriggered(session, who, area.ExitPanel)
		end)
	)
	-- Every enemy belongs to its room, and is stronger with more players (P3b-M4); a bot
	-- counts as part of a player (P3c-M3).
	local healthScale, damageScale = DungeonRules.enemyScale(#group, bots, DungeonConfig.Scaling)
	local strength: EnemyService.EnemyScale = { Health = healthScale, Damage = damageScale }
	-- P5-M5: a special rule makes the enemies walk faster.
	local rule = if session.Rule then DungeonConfig.SpecialRules[session.Rule] else nil
	if rule then
		strength.Speed = rule.EnemySpeed
		strength.MaxWalkSpeed = DungeonConfig.MaxEnemyWalkSpeed
	end
	local counts = {}
	local expected, spawned = 0, 0
	for index, room in area.Rooms do
		counts[index] = 0
		for _, spot in room.Enemies do
			expected += 1
			local record = EnemyService:SpawnEnemy(spot.Type, spot.GroundPosition, spot.Facing, id, strength)
			if record then
				spawned += 1
				session.EnemyRoom[record] = index
				counts[index] += 1
				if (EnemyConfig :: any)[spot.Type].IsBoss then
					session.Boss = record
				end
			end
		end
	end
	if expected == 0 or spawned < expected then
		-- A broken layout must never give an easy or free clear (and its rewards, P3a-M4).
		warn(`[VOIDRA][Dungeon] {id}: {spawned} of {expected} enemies spawned; run cancelled`)
		endRun(session, "Cancelled")
		for _, player in group do
			notice(player, "OpenFailed")
		end
		return
	end
	session.Progress = DungeonRules.newProgress(counts)

	-- The time limit. Does nothing if the run has ended by then; a cleared run closes on
	-- its own timer instead (ClearedCloseSeconds).
	task.delay(DungeonConfig.Session.MaxRunSeconds, function()
		if session.State ~= "Cleared" then
			endRun(session, "TimedOut")
		end
	end)

	local names = {}
	for _, player in group do
		table.insert(names, player.Name)
	end
	local botText = if bots > 0 then `{bots} bot(s), ` else ""
	print(
		`[VOIDRA][Dungeon] {table.concat(names, ", ")} opened {id} ({gate.DungeonId}, area {slot}, {botText}`
			.. string.format("enemy HP x%.2f, damage x%.2f)", healthScale, damageScale)
	)
	-- P5-M4: the rolled rooms and how many enemies each got.
	local roomTexts = {}
	for index, room in layout.Rooms do
		table.insert(roomTexts, `{room.Name} ({counts[index]})`)
	end
	local ruleText = if session.Rule then ` (special rule {session.Rule})` else ""
	print(`[VOIDRA][Dungeon] {id} rooms: {table.concat(roomTexts, " > ")}{ruleText}`)
	for _, player in group do
		task.spawn(moveIn, session, player)
	end
end

-- What the server measures about `player` for this Gate (DungeonRules.checkEntry).
local function entryFacts(gate: GateEntry, player: Player, maxDistance: number, now: number): DungeonRules.EntryFacts
	-- P5-M9: a character teleported to the Gate since the last movement check is pulled back
	-- first, so it does not count as near.
	local trusted = MovementService:CheckNow(player)
	local profile = PlayerDataService:GetProfile(player)
	return {
		Loaded = player:GetAttribute("DataLoaded") == true,
		InRun = sessionOf[player] ~= nil,
		Alive = livingParts(player) ~= nil,
		Distance = if trusted then distanceTo(player, gate.Built.Panel) else math.huge,
		MaxDistance = maxDistance,
		CoolingDown = now < (enterAllowedAt[player] or -math.huge),
		Power = PowerService:GetPower(player),
		FreeSlot = true,
		Level = if profile then profile.Level else nil, -- P6-M5
		RankIndex = if profile then rankIndexOf[profile.HunterRank] else nil, -- P6-M5
	}
end

-- The leader's party members who come along, and a notice for each one who stays (P3b-M2).
local function gatherParty(gate: GateEntry, leader: Player, members: { Player }, now: number): { Player }
	local byId: { [number]: Player } = {}
	local checks: { DungeonRules.MemberCheck } = {}
	local reach = DungeonConfig.Gate.PartyGatherDistance + DungeonConfig.Gate.DistanceSlack
	for _, member in members do
		if member ~= leader and member.Parent == Players then
			byId[member.UserId] = member
			table.insert(checks, { Id = member.UserId, Facts = entryFacts(gate, member, reach, now) })
		end
	end
	local taken, left = DungeonRules.splitParty(checks, gate.MinPower, gate.Needs)
	local group: { Player } = {}
	for _, id in taken do
		table.insert(group, byId[id])
	end
	for _, stayed in left do
		local member = byId[stayed.Id]
		print(`[VOIDRA][Dungeon] {member.Name} stayed behind: {stayed.Reason}`)
		notice(member, "LeftBehind", {
			Detail = stayed.Reason,
			Power = PowerService:GetPower(member) or 0,
			Required = gate.MinPower,
		})
	end
	if #left > 0 then
		notice(leader, "PartyLeftBehind", { Count = #left })
	end
	return group
end

local function onGateTriggered(gate: GateEntry, player: Player)
	-- 1. Rate limit, before any other work.
	if not promptLimiter:allow(player) then
		logRefusal(player, "RateLimited")
		return
	end

	-- 2. Everything the server knows; the client sends nothing but the prompt press.
	local now = os.clock()
	local slot = DungeonRules.freeSlot(usedSlots, DungeonConfig.Session.MaxSessions)
	local party = PartyService:GetParty(player)
	local facts = entryFacts(gate, player, maxPromptDistance(), now)
	facts.FreeSlot = slot ~= nil
	facts.NotPartyLeader = party ~= nil and party.Leader ~= player
	local allowed, reason = DungeonRules.checkEntry(facts, gate.MinPower, gate.Needs)
	if not allowed or not slot then
		local why = reason or "Full"
		local power = facts.Power
		local dungeon = gate.Dungeon
		if why == "LowLevel" then
			-- P6-M5
			logRefusal(player, why, ` level={facts.Level} need={dungeon.MinLevel}`)
			notice(player, why, { Level = facts.Level or 0, Required = dungeon.MinLevel or 0 })
		elseif why == "LowRank" then
			logRefusal(player, why, ` need={dungeon.MinHunterRank}`)
			notice(player, why, { Rank = dungeon.MinHunterRank })
		else
			logRefusal(player, why, if why == "LowPower" then ` power={power} need={gate.MinPower}` else nil)
			notice(player, why, { Power = power or 0, Required = gate.MinPower })
		end
		return
	end

	-- 3. The party members who come along (P3b-M2), then open the run.
	local group = { player }
	if party then
		for _, member in gatherParty(gate, player, party.Members, now) do
			table.insert(group, member)
		end
	end
	for _, member in group do
		enterAllowedAt[member] = now + DungeonConfig.Session.EnterCooldownSeconds
	end
	local bots = DungeonRules.botsForRun(botChoice[player] or 0, #group, party ~= nil, BotConfig.MaxBots)
	startRun(gate, group, slot, bots)
end

-- The Gate's Bots prompt (P3c-M1): the next choice, 0, 1, 2, 0 ... Only near the Gate, and
-- only for a player with no party. The choice is the server's; the client only shows it.
local function onBotsTriggered(gate: GateEntry, player: Player)
	if not botsLimiter:allow(player) then
		logRefusal(player, "RateLimited")
		return
	end
	if not (distanceTo(player, gate.Built.Panel) <= maxPromptDistance()) then
		logRefusal(player, "TooFar")
		return
	end
	if PartyService:GetParty(player) then
		logRefusal(player, "BotsSoloOnly")
		notice(player, "BotsSoloOnly")
		return
	end
	local choice = DungeonRules.nextBotChoice(botChoice[player] or 0, BotConfig.MaxBots)
	botChoice[player] = choice
	player:SetAttribute("BotChoice", choice)
	notice(player, "BotChoice", { Count = choice })
end

-- Builds a Gate at every marker in `markers`. Returns how many were built.
local function setUpGatesIn(markers: Instance): number
	local count = 0
	for _, marker in markers:GetChildren() do
		local dungeonId = marker:GetAttribute("DungeonId")
		local dungeon = if type(dungeonId) == "string" then DungeonConfig.Dungeons[dungeonId] else nil
		local rank = if dungeon then RankConfig.Gates[dungeon.Rank] else nil
		if marker:IsA("BasePart") and dungeon and rank then
			local id = dungeonId :: string
			local built = DungeonBuilder.buildGate(marker, id, dungeon, rank.DisplayName, rank.MinPower, gatesFolder)
			local gate: GateEntry = {
				DungeonId = id,
				Dungeon = dungeon,
				RankName = rank.DisplayName,
				MinPower = rank.MinPower,
				Needs = DungeonRules.gateNeeds(dungeon, rankIndexOf), -- P6-M5
				Built = built,
			}
			table.insert(gateEntries, gate)
			built.Prompt.Triggered:Connect(function(player: Player)
				onGateTriggered(gate, player)
			end)
			built.BotsPrompt.Triggered:Connect(function(player: Player)
				onBotsTriggered(gate, player)
			end)
			count += 1
		else
			warn(`[VOIDRA][Dungeon] Gate marker {marker.Name}: unknown DungeonId or rank`)
		end
	end
	return count
end

local function setUpGates()
	local count = 0
	for _, placeName in GATE_PLACES do
		local place = workspace:WaitForChild(placeName, GATE_WAIT_SECONDS)
		local markers = place and place:FindFirstChild("Gates")
		if markers then
			count += setUpGatesIn(markers)
		else
			warn(`[VOIDRA][Dungeon] Workspace.{placeName}.Gates not found; no Gates built there`)
		end
	end
	print(`[VOIDRA][Dungeon] Built {count} Gate(s)`)
end

-- P5-M5: gives `gate` its special rule (nil for none): the panel attribute for the Gate card,
-- the sign above the Gate, and a log line when it changes.
local function setGateRule(gate: GateEntry, rule: string?)
	if gate.Rule == rule then
		return
	end
	gate.Rule = rule
	local def = if rule then DungeonConfig.SpecialRules[rule] else nil
	gate.Built.Panel:SetAttribute("GateRule", rule)
	DungeonBuilder.setRuleSign(gate.Built.Panel, if def then string.upper(def.DisplayName) else nil)
	print(`[VOIDRA][Dungeon] Gate {gate.DungeonId}: {if rule then "special rule " .. rule else "no special rule"}`)
end

-- P5-M5: rolls every Gate's special rule again (a Studio-forced rule stays).
local function rollGateRules()
	for _, gate in gateEntries do
		local rule = forcedRules[gate.DungeonId]
			or DungeonRules.rollRule(gate.Dungeon.Special, function(): number
				return layoutRandom:NextNumber()
			end, function(min: number, max: number): number
				return layoutRandom:NextInteger(min, max)
			end)
		setGateRule(gate, rule)
	end
end

local function onPlayerRemoving(player: Player)
	local session = sessionOf[player]
	if session then
		leaveRun(session, player, "Disconnected")
	end
	enterAllowedAt[player] = nil
	botChoice[player] = nil
	promptLimiter:forget(player)
	botsLimiter:forget(player)
	local prefix = `{player.UserId}:`
	for key in lastLogAt do
		if string.sub(key, 1, #prefix) == prefix then
			lastLogAt[key] = nil
		end
	end
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function DungeonService:Init()
	local runtime = workspace:FindFirstChild("Runtime")
	if not runtime then
		runtime = Instance.new("Folder")
		runtime.Name = "Runtime"
		runtime.Parent = workspace
	end
	local folder = Instance.new("Folder")
	folder.Name = "DungeonSessions"
	folder.Parent = runtime
	sessionsFolder = folder
	local gates = Instance.new("Folder")
	gates.Name = "Gates"
	gates.Parent = runtime
	gatesFolder = gates
	stateSync = Remotes.get("PlayerStateSync")
end

-- Runs once after every service has finished Init(). Connect events and start loops here.
function DungeonService:Start()
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	EnemyService.EnemyDefeated:Connect(onEnemyDefeated)
	EnemyService.EnemyEngaged:Connect(onEnemyEngaged)
	-- P5-M4: a broken layout is a config mistake; say so at startup.
	for _, problem in DungeonRules.checkLayouts(DungeonConfig.Dungeons :: any) do
		warn(`[VOIDRA][Dungeon] DungeonConfig: {problem}`)
	end
	-- P5-M5: the same for special rules.
	local specialProblems = DungeonRules.checkSpecial(
		DungeonConfig.Dungeons :: any,
		DungeonConfig.SpecialRules,
		DungeonConfig.SpecialRollSeconds
	)
	for _, problem in specialProblems do
		warn(`[VOIDRA][Dungeon] DungeonConfig: {problem}`)
	end
	-- P6-M5: the same for level and Hunter rank needs.
	local hunterIds: { string } = {}
	for _, hunterRank in RankConfig.Hunter do
		table.insert(hunterIds, hunterRank.Id)
	end
	for _, problem in DungeonRules.checkNeeds(DungeonConfig.Dungeons :: any, hunterIds, ProgressionConfig.MaxLevel) do
		warn(`[VOIDRA][Dungeon] DungeonConfig: {problem}`)
	end
	setUpGates()
	-- P5-M5: the Gates' special rules, now and then every SpecialRollSeconds.
	rollGateRules()
	task.spawn(function()
		while true do
			task.wait(math.max(10, DungeonConfig.SpecialRollSeconds))
			rollGateRules()
		end
	end)
end

export type RunInfo = {
	Id: string, -- the run's ContextId, for example "Dungeon1"
	RunId: string, -- GUID, unique across servers
	DungeonId: string,
	State: string,
	Bots: number, -- bot companions in the run (P3c-M1)
	Rule: string?, -- the run's special rule (P5-M5)
}

-- The run the player is in, or nil. A copy: changing it changes nothing.
function DungeonService:GetRun(player: Player): RunInfo?
	local session = sessionOf[player]
	if not session then
		return nil
	end
	return {
		Id = session.Id,
		RunId = session.RunId,
		DungeonId = session.Gate.DungeonId,
		State = session.State,
		Bots = session.Bots,
		Rule = session.Rule,
	}
end

-- P5-M5: the special rule of run `sessionId` (a SpecialRules key), or nil for none or an
-- unknown run. Still answers while the run is Cleared (RewardService, on RunCleared).
function DungeonService:GetRunRule(sessionId: string): string?
	local session = sessions[sessionId]
	return if session then session.Rule else nil
end

-- The players still in run `sessionId` (a copy), or an empty list if it has ended.
function DungeonService:GetRunPlayers(sessionId: string): { Player }
	local session = sessions[sessionId]
	if not session or DungeonRules.isEnded(session.State) then
		return {}
	end
	return table.clone(session.Players)
end

-- Ends run `sessionId` as failed (P3b-M3: every player in it is down). Returns false if it
-- has already ended.
function DungeonService:FailRun(sessionId: string): boolean
	local session = sessions[sessionId]
	if not session or DungeonRules.isEnded(session.State) then
		return false
	end
	endRun(session, "Failed")
	return true
end

-- Studio tests only (P5-M4): with `on`, runs opened from now on take the first middle rooms
-- and the first enemy groups, which is the layout from before P5-M4 (the older test
-- checklists describe it). Returns whether fixed layouts are now on; refused (false) outside
-- Studio. Call it through DevCommands: Invoke("DungeonService", "SetFixedLayouts", true).
function DungeonService:SetFixedLayouts(on: boolean): boolean
	if not RunService:IsStudio() then
		warn("[VOIDRA][Dungeon] SetFixedLayouts is for Studio tests only")
		return false
	end
	fixedLayouts = on == true
	print(`[VOIDRA][Dungeon] Fixed layouts (Studio test): {if fixedLayouts then "on" else "off"}`)
	return fixedLayouts
end

-- Studio tests only (P5-M5): every Gate of `dungeonId` keeps special rule `ruleId` (a
-- SpecialRules key) from now on, for runs opened after this; nil goes back to rolling (and
-- rolls at once). Returns false for an unknown dungeon or rule, or outside Studio.
-- Call it through DevCommands: Invoke("DungeonService", "SetGateRule", "GrayboxD", "Frenzy").
function DungeonService:SetGateRule(dungeonId: string, ruleId: string?): boolean
	if not RunService:IsStudio() then
		warn("[VOIDRA][Dungeon] SetGateRule is for Studio tests only")
		return false
	end
	if type(dungeonId) ~= "string" or DungeonConfig.Dungeons[dungeonId] == nil then
		warn(`[VOIDRA][Dungeon] SetGateRule: unknown dungeon {tostring(dungeonId)}`)
		return false
	end
	if ruleId ~= nil and (type(ruleId) ~= "string" or DungeonConfig.SpecialRules[ruleId] == nil) then
		warn(`[VOIDRA][Dungeon] SetGateRule: unknown rule {tostring(ruleId)}`)
		return false
	end
	if ruleId then
		forcedRules[dungeonId] = ruleId
	else
		forcedRules[dungeonId] = nil
	end
	print(`[VOIDRA][Dungeon] Special rule for {dungeonId} (Studio test): {ruleId or "rolled again"}`)
	rollGateRules()
	return true
end

-- P5-M7, Studio only (load tests, docs/tests/P5-M7.md): opens a run of `dungeonId` for
-- `player` alone, with `bots` bots (0 to BotConfig.MaxBots), as if they had used the Gate
-- from beside it. Skips the Power, distance and cooldown checks; a free slot is still needed.
function DungeonService:DevOpenRun(player: Player, dungeonId: string, bots: number?): boolean
	if not RunService:IsStudio() then
		warn("[VOIDRA][Dungeon] DevOpenRun is for Studio tests only")
		return false
	end
	if typeof(player) ~= "Instance" or not player:IsA("Player") or player.Parent == nil then
		warn(`[VOIDRA][Dungeon] DevOpenRun: not a player in the game: {tostring(player)}`)
		return false
	end
	if sessionOf[player] then
		warn(`[VOIDRA][Dungeon] DevOpenRun: {player.Name} is already in a run`)
		return false
	end
	if not player.Character then
		warn(`[VOIDRA][Dungeon] DevOpenRun: {player.Name} has no character yet`)
		return false
	end
	local gate: GateEntry? = nil
	for _, entry in gateEntries do
		if entry.DungeonId == dungeonId then
			gate = entry
			break
		end
	end
	if not gate then
		warn(`[VOIDRA][Dungeon] DevOpenRun: no Gate for {tostring(dungeonId)}`)
		return false
	end
	local slot = DungeonRules.freeSlot(usedSlots, DungeonConfig.Session.MaxSessions)
	if not slot then
		warn(`[VOIDRA][Dungeon] DevOpenRun: every slot is in use ({DungeonConfig.Session.MaxSessions} runs)`)
		return false
	end
	local count = if type(bots) == "number" and bots == bots then bots else 0
	count = math.clamp(math.floor(count), 0, BotConfig.MaxBots)
	print(`[VOIDRA][Dungeon] DevOpenRun (Studio test): {player.Name} opens {gate.DungeonId} with {count} bot(s)`)
	enterAllowedAt[player] = os.clock() + DungeonConfig.Session.EnterCooldownSeconds
	startRun(gate, { player }, slot, count)
	return true
end

return DungeonService
