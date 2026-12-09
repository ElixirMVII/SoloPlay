--!strict
--[[
	DungeonService (server)
	Roblox path: ServerScriptService.Services.DungeonService (ModuleScript)
	File:        src/server/Services/DungeonService.luau

	Gates and dungeon runs (GDD §5.2, §9, §14.5, §29; Phase 3a).

	P3a-M1:
	  - Builds a Gate at every part in Workspace.TestArena.Gates that has a DungeonId attribute
	    (a DungeonConfig.Dungeons key).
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
	  - Rooms come in a fixed order (DungeonConfig). Every enemy belongs to its room; a room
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

	Solo only in Phase 3a: one player per run. Parties come in Phase 3b.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local EnemyConfig = require(ReplicatedStorage.Shared.Config.EnemyConfig)
local DungeonConfig = require(ReplicatedStorage.Shared.Config.DungeonConfig)
local RankConfig = require(ReplicatedStorage.Shared.Config.RankConfig)
local DungeonRules = require(ReplicatedStorage.Shared.Dungeon.DungeonRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local CombatantRegistry = require(ServerScriptService.ServerModules.CombatantRegistry)
local DungeonBuilder = require(ServerScriptService.ServerModules.DungeonBuilder)
local PlayerCombatState = require(ServerScriptService.ServerModules.PlayerCombatState)
local RateLimiter = require(ServerScriptService.ServerModules.RateLimiter)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local EnemyService = require(script.Parent.EnemyService)
local PowerService = require(script.Parent.PowerService)

type GateEntry = {
	DungeonId: string,
	Dungeon: DungeonConfig.Dungeon,
	RankName: string, -- shown to players, for example "D Rank"
	MinPower: number,
	Built: DungeonBuilder.Gate,
}

type Session = {
	Id: string, -- also the ContextId of everything in the run
	RunId: string, -- unique across all servers (reward grant ids, P3a-M4)
	Gate: GateEntry,
	Slot: number,
	State: DungeonRules.SessionState,
	Players: { Player },
	Area: DungeonBuilder.Area?,
	EndsAt: number, -- workspace:GetServerTimeNow() time
	Connections: { RBXScriptConnection },
	Progress: DungeonRules.Progress, -- living enemies per room (P3a-M2)
	EnemyRoom: { [CombatantRegistry.Combatant]: number }, -- which room each enemy belongs to
	Boss: CombatantRegistry.Combatant?, -- the last room's boss (P3a-M3)
	ArenaSealed: boolean, -- the boss has noticed a player and its arena is sealed
}

local GATE_WAIT_SECONDS = 10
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
-- (sessionId, runId, dungeonId, players) when a run is cleared (P3a-M4).
local runCleared: Signal.Signal<string, string, string, { Player }> = Signal.new()
local lastLogAt: { [string]: number } = {}

local DungeonService = {}

-- Fires once when a run is cleared: (sessionId, runId, dungeonId, players still in the run).
DungeonService.RunCleared = runCleared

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

local function notice(player: Player, reason: string, power: number?, required: number?)
	if player.Parent == Players then
		stateSync:FireClient(player, "DungeonNotice", { Reason = reason, Power = power or 0, Required = required or 0 })
	end
end

-- What the player's HUD shows about the run.
local function runView(session: Session, result: string?): { [string]: any }
	local ended = DungeonRules.isEnded(session.State)
	local rooms = session.Gate.Dungeon.Rooms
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

	for _, player in session.Players do
		if sessionOf[player] == session then
			sessionOf[player] = nil
		end
		if player.Parent == Players and outcome ~= "Disconnected" then
			PlayerCombatState.setContext(player, CombatConfig.DefaultContextId)
			local character = livingParts(player)
			if character then
				-- Living players go back to the Gate. A dead player respawns at the spawn.
				character:PivotTo(session.Gate.Built.ReturnCFrame)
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
end

local function watchCharacter(session: Session, player: Player, humanoid: Humanoid)
	-- Solo: HP 0 means the run failed (GDD §9.1). Parties (Phase 3b) get a downed state.
	table.insert(
		session.Connections,
		humanoid.Died:Connect(function()
			endRun(session, "Failed")
		end)
	)
	-- A character replaced some other way (for example a reset) also ends the run.
	table.insert(
		session.Connections,
		player.CharacterRemoving:Connect(function()
			endRun(session, "Failed")
		end)
	)
end

-- Defined below; moveIn needs it for a layout without enemies.
local clearRun: (session: Session) -> ()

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

	-- The run may have ended while we waited (the player left the game, for example).
	if session.State ~= "Starting" or sessionOf[player] ~= session then
		return
	end
	local character, humanoid = livingParts(player)
	if not character or not humanoid then
		endRun(session, "Cancelled")
		return
	end

	PlayerCombatState.setContext(player, session.Id)
	humanoid.Health = humanoid.MaxHealth
	PlayerCombatState.setMana(player, PlayerCombatState.getMaxMana(player))
	character:PivotTo(entry)
	watchCharacter(session, player, humanoid)

	session.State = DungeonRules.nextState(session.State, "Ready") or session.State
	sendRun(session)
	print(`[VOIDRA][Dungeon] {player.Name} entered {session.Id}`)
	if DungeonRules.allCleared(session.Progress) then
		-- Nothing to fight (no enemy could be spawned): the run is cleared at once.
		clearRun(session)
	end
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
	endRun(session, "Left")
end

-- Every room is cleared (P3a-M2): the run is won. Runs exactly once per run.
function clearRun(session: Session)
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

local function startRun(gate: GateEntry, player: Player, slot: number)
	nextSessionNumber += 1
	local id = "Dungeon" .. nextSessionNumber
	local session: Session = {
		Id = id,
		RunId = HttpService:GenerateGUID(false),
		Gate = gate,
		Slot = slot,
		State = "Starting",
		Players = { player },
		Area = nil,
		EndsAt = workspace:GetServerTimeNow() + DungeonConfig.Session.MaxRunSeconds,
		Connections = {},
		Progress = DungeonRules.newProgress({}),
		EnemyRoom = {},
		Boss = nil,
		ArenaSealed = false,
	}
	sessions[id] = session
	usedSlots[slot] = session
	sessionOf[player] = session

	local originConfig = DungeonConfig.Session.AreaOrigin
	local origin = Vector3.new(
		originConfig.X + DungeonRules.slotOffset(slot, DungeonConfig.Session.SlotSpacing),
		originConfig.Y,
		originConfig.Z
	)
	local built, result = pcall(DungeonBuilder.buildArea, gate.Dungeon, origin, id)
	if not built then
		warn(`[VOIDRA][Dungeon] Could not build {id}: {result}`)
		endRun(session, "Cancelled")
		-- After endRun, so this line replaces its "run was cancelled" message.
		notice(player, "OpenFailed")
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
	-- Every enemy belongs to its room; the room's count is what was really spawned.
	local counts = {}
	for index, room in area.Rooms do
		counts[index] = 0
		for _, spot in room.Enemies do
			local record = EnemyService:SpawnEnemy(spot.Type, spot.GroundPosition, spot.Facing, id)
			if record then
				session.EnemyRoom[record] = index
				counts[index] += 1
				if (EnemyConfig :: any)[spot.Type].IsBoss then
					session.Boss = record
				end
			end
		end
	end
	session.Progress = DungeonRules.newProgress(counts)
	for index, cleared in session.Progress.Cleared do
		if cleared then
			-- A room whose enemies could not be spawned must not stay sealed.
			DungeonBuilder.openDoor(area, index, true)
		end
	end

	-- The time limit. Does nothing if the run has already ended by then.
	task.delay(DungeonConfig.Session.MaxRunSeconds, endRun, session, "TimedOut")

	print(`[VOIDRA][Dungeon] {player.Name} opened {id} ({gate.DungeonId}, area {slot})`)
	task.spawn(moveIn, session, player)
end

local function onGateTriggered(gate: GateEntry, player: Player)
	-- 1. Rate limit, before any other work.
	if not promptLimiter:allow(player) then
		logRefusal(player, "RateLimited")
		return
	end

	-- 2. Everything the server knows; the client sends nothing but the prompt press.
	local power = PowerService:GetPower(player)
	local now = os.clock()
	local slot = DungeonRules.freeSlot(usedSlots, DungeonConfig.Session.MaxSessions)
	local facts: DungeonRules.EntryFacts = {
		Loaded = player:GetAttribute("DataLoaded") == true,
		InRun = sessionOf[player] ~= nil,
		Alive = livingParts(player) ~= nil,
		Distance = distanceTo(player, gate.Built.Panel),
		MaxDistance = maxPromptDistance(),
		CoolingDown = now < (enterAllowedAt[player] or -math.huge),
		Power = power,
		FreeSlot = slot ~= nil,
	}
	local allowed, reason = DungeonRules.checkEntry(facts, gate.MinPower)
	if not allowed or not slot then
		local why = reason or "Full"
		logRefusal(player, why, if why == "LowPower" then ` power={power} need={gate.MinPower}` else nil)
		notice(player, why, power, gate.MinPower)
		return
	end

	-- 3. Open the run.
	enterAllowedAt[player] = now + DungeonConfig.Session.EnterCooldownSeconds
	startRun(gate, player, slot)
end

local function setUpGates()
	local arena = workspace:WaitForChild("TestArena", GATE_WAIT_SECONDS)
	local markers = arena and arena:FindFirstChild("Gates")
	if not markers then
		warn("[VOIDRA][Dungeon] Workspace.TestArena.Gates not found; no Gates built")
		return
	end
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
				Built = built,
			}
			built.Prompt.Triggered:Connect(function(player: Player)
				onGateTriggered(gate, player)
			end)
			count += 1
		else
			warn(`[VOIDRA][Dungeon] Gate marker {marker.Name}: unknown DungeonId or rank`)
		end
	end
	print(`[VOIDRA][Dungeon] Built {count} Gate(s)`)
end

local function onPlayerRemoving(player: Player)
	local session = sessionOf[player]
	if session then
		endRun(session, "Disconnected")
	end
	enterAllowedAt[player] = nil
	promptLimiter:forget(player)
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
	setUpGates()
end

export type RunInfo = {
	Id: string, -- the run's ContextId, for example "Dungeon1"
	RunId: string, -- GUID, unique across servers
	DungeonId: string,
	State: string,
}

-- The run the player is in, or nil. A copy: changing it changes nothing.
function DungeonService:GetRun(player: Player): RunInfo?
	local session = sessionOf[player]
	if not session then
		return nil
	end
	return { Id = session.Id, RunId = session.RunId, DungeonId = session.Gate.DungeonId, State = session.State }
end

return DungeonService
