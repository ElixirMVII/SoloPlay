--!strict
--[[
	MovementService (server)
	Roblox path: ServerScriptService.Services.MovementService (ModuleScript)
	File:        src/server/Services/MovementService.luau

	Movement sanity checks (GDD §17.8, §21; P5-M6). Each client moves its own character, so a
	cheat could move it faster than allowed. Every MovementConfig.CheckSeconds this service
	checks every living character against an allowance of studs (ServerModules/MovementRules):
	the server's own Humanoid.WalkSpeed (a client cannot change it for the server), with
	slack, kept for a moment to cover lag. Only left/right and forward/back count.

	  - An impossible move is pulled back to the last accepted position and logged
	    ([VOIDRA][Movement], at most one line per player every LogIntervalSeconds). Logs
	    only: nobody is kicked or banned.
	  - Normal play is never flagged:
	      dodge      CombatService calls GrantDistance when the server accepts a dodge
	                 (P6-M4: AllowDash for the Lunge too)
	      teleports  server code moves players with MovementService:Teleport (DungeonService:
	                 into a run, back to the Gate, into the boss arena), which starts a new
	                 allowance at the new spot and, for TeleportGraceSeconds, ignores positions
	                 the client sent before it got the move
	      respawn    a new character starts a new allowance and is followed for a moment
	      downed     WalkSpeed 0 (ReviveService): only the small ExtraSpeed allowance
	  - Code typed in Studio's Command Bar that moves a character (PivotTo) would be pulled
	    back. Test checklists use DevCommands instead:
	      Invoke("MovementService", "Teleport", player, CFrame.new(x, y, z))

	P5-M9: CheckNow(player) runs the check at once. Server code calls it before a range check
	that changes something (selling and crafting at a shop, entering a Gate), so a character
	teleported there between two regular checks is pulled back before it counts.

	P7-M2 adds two checks (numbers in MovementConfig, rules in MovementRules):
	  - Flying: at every regular check a ray looks down for solid ground. A character more than
	    AirHeight above it must keep falling; one that stays up (AirSeconds without dropping
	    AirDrop) is pulled back to where it last stood.
	  - Walking through walls: every frame a ray follows the line from the last position known
	    to be clear to the current one. A line that goes WallDepth studs into or through a solid
	    part (something players collide with; not characters, enemies or bots) is pulled back to
	    the clear position.
	  Both log like the speed check, never judge during a grace time, and kick nobody.

	P7-M5: climbing. A character in the air with a TrussPart, or a part tagged Climbable
	(CollectionService), within MovementConfig.ClimbReach of its root is held up like on the
	ground, so ladders are not flying. The server finds these parts with its own spatial query
	(it never asks the client's Humanoid whether it is climbing). A ladder built from plain
	parts needs the Climbable tag (Studio: Properties → Tags), and CanQuery left on.
	Art with moving platforms, seats that move or jump pads needs its own rule first
	(docs/PHASE7_REVIEW.md).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local MovementConfig = require(ServerScriptService.ServerConfig.MovementConfig)
local MovementRules = require(ServerScriptService.ServerModules.MovementRules)

local PREFIX = "[VOIDRA][Movement]"
-- P7-M2: shorter moves are not traced for walls (studs).
local MIN_WALL_LINE = 0.05
-- P7-M2: at most this many parts players walk through (zones, signs) are looked past per ray.
local MAX_SKIPPED_PARTS = 8
-- P7-M5: parts with this CollectionService tag can be climbed (TrussParts always can).
local CLIMBABLE_TAG = "Climbable"

local config: MovementRules.Config = MovementConfig
local states: { [Player]: MovementRules.State } = {}
local characterOf: { [Player]: Model } = {}
local lastLogAt: { [Player]: number } = {}
local unlogged: { [Player]: number } = {}
local pullBacks: { [Player]: number } = {}
local totalPullBacks = 0
local checkTimer = 0
-- P7-M2: Workspace.Runtime folders whose contents are not walls (found on first use).
local runtimeFolders: { Instance } = {}

local MovementService = {}

-- The character, humanoid and root of a living player, or nil.
local function livingParts(player: Player): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	if not character then
		return nil, nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return nil, nil, nil
	end
	return character, humanoid, root
end

-- Starts a new allowance where the character stands now. `follow`: a new character (the
-- grace time accepts wherever it goes); otherwise a teleport or a pull back (the grace time
-- holds this spot and ignores older positions from the client).
local function anchorAt(
	player: Player,
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	grace: number,
	follow: boolean
)
	local position = root.Position
	local state = states[player]
	if state and characterOf[player] == character and not follow then
		MovementRules.anchor(state, position.X, position.Y, position.Z, os.clock(), humanoid.WalkSpeed, config, grace)
	else
		states[player] = MovementRules.newState(
			position.X,
			position.Y,
			position.Z,
			os.clock(),
			humanoid.WalkSpeed,
			config,
			grace,
			follow
		)
		characterOf[player] = character
	end
end

local function log(player: Player, message: string)
	local now = os.clock()
	if now - (lastLogAt[player] or -math.huge) < config.LogIntervalSeconds then
		unlogged[player] = (unlogged[player] or 0) + 1
		return
	end
	lastLogAt[player] = now
	local more = unlogged[player] or 0
	unlogged[player] = nil
	print(`{PREFIX} {message}{if more > 0 then ` (+{more} more since the last line)` else ""}`)
end

-- Moves the character's root to `target` (same facing) and logs `reason`.
local function pullBack(
	player: Player,
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	target: Vector3,
	reason: string
)
	character:PivotTo(character:GetPivot() + (target - root.Position))
	root.AssemblyLinearVelocity = Vector3.zero
	anchorAt(player, character, humanoid, root, config.PullBackGraceSeconds, false)
	pullBacks[player] = (pullBacks[player] or 0) + 1
	totalPullBacks += 1
	log(
		player,
		string.format("Pulled back %s: %s (%d pull back(s) this session)", player.Name, reason, pullBacks[player])
	)
end

-- P7-M2: the first solid part (one players collide with) on the ray, or nil. Parts players
-- walk through (zones, signs) are looked past. `exclude` gets them added.
local function castSolid(origin: Vector3, direction: Vector3, exclude: { Instance }): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	for _ = 0, MAX_SKIPPED_PARTS do
		params.FilterDescendantsInstances = exclude
		local result = workspace:Raycast(origin, direction, params)
		if not result or result.Instance.CanCollide then
			return result
		end
		table.insert(exclude, result.Instance)
	end
	return nil
end

-- P7-M2: what wall rays look past: every player's character, enemies and bots.
local function wallExcludeList(): { Instance }
	if #runtimeFolders == 0 then
		local runtime = workspace:FindFirstChild("Runtime")
		if runtime then
			for _, name in { "Enemies", "Bots" } do
				local folder = runtime:FindFirstChild(name)
				if folder then
					table.insert(runtimeFolders, folder)
				end
			end
		end
	end
	local exclude: { Instance } = table.clone(runtimeFolders)
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(exclude, other.Character)
		end
	end
	return exclude
end

-- P7-M2: how far below the root the solid ground is (anything solid, other characters
-- included), or nil if there is none within AirRayStuds.
local function groundBelow(character: Model, root: BasePart): number?
	local result = castSolid(root.Position, Vector3.new(0, -config.AirRayStuds, 0), { character })
	return if result then result.Distance else nil
end

-- P7-M5: whether a TrussPart or a part tagged Climbable is within ClimbReach of the root.
local function nearClimbable(character: Model, root: BasePart): boolean
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	for _, part in workspace:GetPartBoundsInRadius(root.Position, config.ClimbReach, params) do
		if part:IsA("TrussPart") or CollectionService:HasTag(part, CLIMBABLE_TAG) then
			return true
		end
	end
	return false
end

-- Checks one player's character now. Returns whether its position may be used: false when
-- it was pulled back, is held after a teleport but too far away, or the player has no living
-- character.
local function checkPlayer(player: Player, now: number): boolean
	local character, humanoid, root = livingParts(player)
	if not character or not humanoid or not root then
		states[player] = nil
		characterOf[player] = nil
		return false
	end
	local state = states[player]
	if not state or characterOf[player] ~= character then
		-- A new character (spawn or respawn): follow it for a moment first.
		anchorAt(player, character, humanoid, root, config.TeleportGraceSeconds, true)
		return true
	end
	local position = root.Position
	local verdict, distance =
		MovementRules.step(state, position.X, position.Y, position.Z, now, humanoid.WalkSpeed, config)
	if verdict == "TooFar" then
		pullBack(
			player,
			character,
			humanoid,
			root,
			Vector3.new(state.X, state.Y, state.Z),
			string.format("moved %.1f studs at WalkSpeed %g", distance, humanoid.WalkSpeed)
		)
		return false
	end
	-- P7-M2: flying. P7-M5: climbable parts are looked for only when the character is high up.
	local airTime = state.AirTime
	local ground = groundBelow(character, root)
	local climbing = MovementRules.isAirborne(ground, config) and nearClimbable(character, root)
	local air = MovementRules.airStep(state, ground, position.X, position.Y, position.Z, now, config, climbing)
	if air == "Flying" then
		pullBack(
			player,
			character,
			humanoid,
			root,
			Vector3.new(state.GroundX, state.GroundY, state.GroundZ),
			string.format("stayed in the air for %.1f s without falling", now - (airTime or now))
		)
		return false
	end
	return MovementRules.isAccepted(state, verdict, distance)
end

-- P7-M2: walking through walls, every frame. Traces the line from the last clear position to
-- where the character is now.
local function checkWalls(player: Player, now: number, exclude: { Instance })
	local character, humanoid, root = livingParts(player)
	local state = states[player]
	if not character or not humanoid or not root or not state or characterOf[player] ~= character then
		return
	end
	local position = root.Position
	-- A new character may appear anywhere: follow it until its grace time ends.
	if state.Follow and now < state.SkipUntil then
		state.ClearX, state.ClearY, state.ClearZ = position.X, position.Y, position.Z
		return
	end
	local from = Vector3.new(state.ClearX, state.ClearY, state.ClearZ)
	local line = position - from
	local length = line.Magnitude
	if length < MIN_WALL_LINE then
		return
	end
	local forward = castSolid(from, line, exclude)
	local back = if forward then castSolid(position, -line, exclude) else nil
	local verdict, depth = MovementRules.wallCrossing(
		length,
		if forward then forward.Distance else nil,
		if back then back.Distance else nil,
		config
	)
	if verdict == "Clear" or verdict == "Graze" then
		state.ClearX, state.ClearY, state.ClearZ = position.X, position.Y, position.Z
	elseif verdict == "Through" and now >= state.SkipUntil then
		-- (In a grace time the client may still send where it was before a teleport: wait.)
		local wall = if forward then forward.Instance.Name else "?"
		pullBack(
			player,
			character,
			humanoid,
			root,
			from,
			string.format("went %.1f studs into or through a wall (%s)", depth, wall)
		)
	end
end

local function checkAll()
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		checkPlayer(player, now)
	end
end

local function onPlayerRemoving(player: Player)
	states[player] = nil
	characterOf[player] = nil
	lastLogAt[player] = nil
	unlogged[player] = nil
	pullBacks[player] = nil
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function MovementService:Init() end

-- Runs once after every service has finished Init(). Connect events and start loops here.
function MovementService:Start()
	for _, problem in MovementRules.checkConfig(config) do
		warn(`{PREFIX} MovementConfig: {problem}`)
	end
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	RunService.Heartbeat:Connect(function(deltaTime: number)
		-- P7-M2: walls every frame (one short ray per moving player).
		local now = os.clock()
		local exclude = wallExcludeList()
		for _, player in Players:GetPlayers() do
			checkWalls(player, now, exclude)
		end
		checkTimer += deltaTime
		if checkTimer < config.CheckSeconds then
			return
		end
		checkTimer = 0
		checkAll()
	end)
end

-- Moves `player`'s character to `cframe` (a character pivot, as Model:PivotTo) without it
-- counting as a move. Every server teleport of a player goes through here. Returns false if
-- the player has no living character.
function MovementService:Teleport(player: Player, cframe: CFrame): boolean
	local character, humanoid, root = livingParts(player)
	if not character or not humanoid or not root or typeof(cframe) ~= "CFrame" then
		return false
	end
	character:PivotTo(cframe)
	root.AssemblyLinearVelocity = Vector3.zero
	anchorAt(player, character, humanoid, root, config.TeleportGraceSeconds, false)
	return true
end

-- Adds `studs` to the player's allowance once (a fast move the server allowed).
function MovementService:GrantDistance(player: Player, studs: number)
	local state = states[player]
	if state and type(studs) == "number" and studs == studs then
		MovementRules.grant(state, studs)
	end
end

-- A dash the server accepted (CombatService): `studs`, with slack. P6-M4: the Lunge.
function MovementService:AllowDash(player: Player, studs: number)
	if type(studs) == "number" and studs > 0 then
		MovementService:GrantDistance(player, studs * config.DashSlack)
	end
end

-- A dodge the server accepted (CombatService): the dash distance, with slack.
function MovementService:AllowDodge(player: Player)
	MovementService:AllowDash(player, CombatConfig.Dodge.DashDistance)
end

-- P5-M9: checks `player` now, before a range check that changes something (a sale, a craft,
-- entering a Gate). Returns whether the character's position may be used; false means it was
-- pulled back (logged) or the player has no living character.
function MovementService:CheckNow(player: Player): boolean
	return checkPlayer(player, os.clock())
end

-- Pull backs since the server started (all players), and this player's this session.
function MovementService:GetPullBacks(player: Player?): number
	if player then
		return pullBacks[player] or 0
	end
	return totalPullBacks
end

return MovementService
