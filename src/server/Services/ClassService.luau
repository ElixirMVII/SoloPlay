--!strict
--[[
	ClassService (server)
	Roblox path: ServerScriptService.Services.ClassService (ModuleScript)
	File:        src/server/Services/ClassService.luau

	Classes and the Trainer (GDD §6.3, §17.9; P6-M1). Every player starts as the Hunter
	(ClassConfig.Base) and can always go back to it. Other classes are unlocked once (P6-M5:
	the Duelist, by the class trial) and then chosen for free at the Trainer in the Hunter
	Hub, which also gives back every spent attribute point (respec, free, Hub only).

	  - The class lives in the player's profile (Class and UnlockedClasses, profile version 6),
	    so it is saved with it. When the profile loads, a class the config does not know (or
	    one that is not unlocked) is repaired to the Hunter and logged.
	  - The server copies the class id to the "Class" player attribute; the HUD shows its name.
	    A client that changes its copy changes nothing here.
	  - The Trainer is a part in Workspace.Overworld.Npcs (tools/gen_overworld.py). This
	    service puts a ProximityPrompt ("Change class") on it. Triggering it sends
	    PlayerStateSync("OpenTrainer", { Class, Rows }) to that player, and the client opens the
	    Trainer screen (Rows: ClassRules.rows).
	  - ClassRequest:FireServer("SetClass", classId) changes class and
	    ClassRequest:FireServer("ResetAttributes") gives back every spent attribute point. The
	    server checks, in order: rate limit, the action, the number of values, profile loaded,
	    the value (a short text), that the player is alive, passes MovementService:CheckNow,
	    stands within ClassConfig.TrainerRange of the Trainer and in the safe zone, then the
	    rules (ClassRules.checkChange: a known class, unlocked, not the current one; for a
	    reset, at least one spent point). Each change happens in one step that does not yield.
	    The player gets ("ClassChanged", { Class, Rows }) or ("AttributesReset", { Refunded });
	    a refusal an honest player can meet sends ("ClassRefused", { Reason }).
	  - Combat reads the class from the "Class" attribute: P6-M3 (Riposte), P6-M4 (Lunge).
	  - P6-M5: RewardService calls UnlockClass on the Class Trial's first clear, in the same
	    step as it sets the trial flag. This service is listed above RewardService in
	    Bootstrap for that.

	Server API: GetClass(player), IsUnlocked(player, classId), UnlockClass(player, classId,
	reason) (P6-M5: the class trial's first clear; also a test tool), ClassChanged signal.
	Server-only test tool (DevCommands, docs/tests/P6-M1.md): ResetClasses(player).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ClassConfig = require(ReplicatedStorage.Shared.Config.ClassConfig)
local ClassRules = require(ReplicatedStorage.Shared.Progression.ClassRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Validate = require(ReplicatedStorage.Shared.Util.Validate)
local ProfileSchema = require(ServerScriptService.ServerModules.ProfileSchema)
local RateLimiter = require(ServerScriptService.ServerModules.RateLimiter)
local PlayerDataService = require(script.Parent.PlayerDataService)
local MovementService = require(script.Parent.MovementService)
local ProgressionService = require(script.Parent.ProgressionService)
local WorldService = require(script.Parent.WorldService)

export type UnlockStatus = ClassRules.UnlockResult | "NotLoaded"

type Profile = ProfileSchema.Profile

local PREFIX = "[VOIDRA][Class]"
local REQUEST_BURST = 4
local REQUEST_REFILL_PER_SECOND = 1
local LOG_INTERVAL_SECONDS = 1
local MAX_TEXT = 32
local MAX_LOGGED_TEXT = 20
local WORLD_WAIT_SECONDS = 10
local PROMPT_DISTANCE = 10
local TRAINER_PART = "Trainer"

-- Each action: how many values follow its name.
local ACTIONS: { [string]: number } = {
	SetClass = 1,
	ResetAttributes = 0,
}

-- Refusals an honest player can meet (the only ones they are told).
local TOLD: { [string]: boolean } = {
	TooFar = true,
	NotSafe = true,
	Locked = true,
	Already = true,
	NothingToReset = true,
}

local classes: ClassRules.Classes = ClassConfig.Classes :: any
local classRequest: RemoteEvent
local stateSync: RemoteEvent
local limiter = RateLimiter.new(REQUEST_BURST, REQUEST_REFILL_PER_SECOND)
local lastRejectLog: { [Player]: { [string]: number } } = {}
local trainerPart: BasePart? = nil

local classChanged: Signal.Signal<Player, string, string> = Signal.new()

local ClassService = {}

-- Fires after a player's class changed: (player, newClass, oldClass).
ClassService.ClassChanged = classChanged

local function rowsFor(profile: Profile): { ClassRules.Row }
	return ClassRules.rows(classes, ClassConfig.Order, profile.UnlockedClasses, profile.Class)
end

local function publish(player: Player, profile: Profile)
	player:SetAttribute("Class", profile.Class)
end

local function describeValue(value: unknown): string
	if type(value) == "string" then
		return string.format("%q", string.sub(value, 1, MAX_LOGGED_TEXT))
	elseif type(value) == "number" then
		return tostring(value)
	end
	return typeof(value)
end

-- Logs a refused request (at most once per second per player and reason) and, when an honest
-- client can meet this refusal, tells the player why.
local function reject(player: Player, reason: string, detail: string?)
	if TOLD[reason] then
		stateSync:FireClient(player, "ClassRefused", { Reason = reason })
	end
	local now = os.clock()
	local times = lastRejectLog[player]
	if not times then
		times = {}
		lastRejectLog[player] = times
	end
	local last = times[reason]
	if last and now - last < LOG_INTERVAL_SECONDS then
		return
	end
	times[reason] = now
	warn(`{PREFIX} Rejected request from {player.Name}: {reason}{detail or ""}`)
end

-- Why the player cannot use the Trainer now, or nil if they can. A character teleported to
-- the Trainer since the last movement check is pulled back first (MovementService:CheckNow).
local function trainerProblem(player: Player): string?
	if not MovementService:CheckNow(player) then
		return "TooFar"
	end
	local character = player.Character
	-- P6-M10: the header always said "alive"; a dead character (still standing there until it
	-- respawns) is refused now.
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return "NotAlive"
	end
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local part = trainerPart
	if not part or not root or not root:IsA("BasePart") then
		return "TooFar"
	end
	if (root.Position - part.Position).Magnitude > ClassConfig.TrainerRange then
		return "TooFar"
	end
	if not WorldService:IsInSafeZone(player) then
		return "NotSafe"
	end
	return nil
end

local function spentPoints(profile: Profile): number
	local spent = 0
	for _, name in ProfileSchema.ATTRIBUTE_NAMES do
		spent += profile.Attributes[name] or 0
	end
	return spent
end

local function setClass(player: Player, profile: Profile, target: unknown)
	if not Validate.isShortString(target, MAX_TEXT) then
		reject(player, "BadValue", ` class={describeValue(target)}`)
		return
	end
	local problem = trainerProblem(player)
	if problem then
		reject(player, problem)
		return
	end
	local check = ClassRules.checkChange(classes, profile.UnlockedClasses, profile.Class, target :: string)
	if check ~= "Ok" then
		reject(player, check, ` class={describeValue(target)}`)
		return
	end

	-- One step, no yield.
	local old = profile.Class
	profile.Class = target :: string
	publish(player, profile)
	print(`{PREFIX} {player.Name} changed class from {old} to {profile.Class}`)
	stateSync:FireClient(player, "ClassChanged", { Class = profile.Class, Rows = rowsFor(profile) })
	classChanged:Fire(player, profile.Class, old)
end

local function resetAttributes(player: Player, profile: Profile)
	local problem = trainerProblem(player)
	if problem then
		reject(player, problem)
		return
	end
	local spent = spentPoints(profile)
	if spent <= 0 then
		reject(player, "NothingToReset")
		return
	end
	-- ProgressionService gives the points back in one step that does not yield.
	if ProgressionService:ResetAttributes(player) then
		stateSync:FireClient(player, "AttributesReset", { Refunded = spent })
	end
end

local function onClassRequest(player: Player, ...: unknown)
	if not limiter:allow(player) then
		reject(player, "RateLimited")
		return
	end
	local count = select("#", ...)
	local actionName, first = ...
	if not Validate.isOneOf(actionName, ACTIONS, MAX_TEXT) then
		reject(player, "UnknownAction", " action=" .. describeValue(actionName))
		return
	end
	if count ~= 1 + ACTIONS[actionName :: string] then
		reject(player, "BadArgCount", ` count={count}`)
		return
	end
	local profile = PlayerDataService:GetProfile(player)
	if not profile then
		reject(player, "DataNotLoaded")
		return
	end
	if actionName == "SetClass" then
		setClass(player, profile, first)
	else
		resetAttributes(player, profile)
	end
end

local function onTrainerTriggered(player: Player)
	local profile = PlayerDataService:GetProfile(player)
	if not profile then
		return
	end
	stateSync:FireClient(player, "OpenTrainer", { Class = profile.Class, Rows = rowsFor(profile) })
end

local function onProfileLoaded(player: Player, profile: Profile)
	local class, unlocked, problems =
		ClassRules.repair(classes, ClassConfig.Base, profile.Class, profile.UnlockedClasses)
	if #problems > 0 then
		warn(`{PREFIX} {player.Name}: {table.concat(problems, "; ")}; class now {class}`)
	end
	profile.Class = class
	profile.UnlockedClasses = unlocked
	publish(player, profile)
end

-- Finds the Trainer's part and gives it its prompt. Without it, nobody can change class
-- (logged).
local function setUpTrainer()
	local overworld = workspace:WaitForChild("Overworld", WORLD_WAIT_SECONDS)
	local folder = overworld and overworld:FindFirstChild("Npcs")
	local part = folder and folder:FindFirstChild(TRAINER_PART)
	if not part or not part:IsA("BasePart") then
		warn(`{PREFIX} Workspace.Overworld.Npcs.{TRAINER_PART} not found; nobody can change class`)
		return
	end
	trainerPart = part
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TrainerPrompt"
	prompt.ActionText = "Change class"
	prompt.ObjectText = "Trainer"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(onTrainerTriggered)
	prompt.Parent = part
end

-- The player's class id, or nil before their data has loaded.
function ClassService:GetClass(player: Player): string?
	local profile = PlayerDataService:GetProfile(player)
	return if profile then profile.Class else nil
end

-- Whether the player has unlocked `classId` (false before their data has loaded).
function ClassService:IsUnlocked(player: Player, classId: string): boolean
	local profile = PlayerDataService:GetProfile(player)
	return profile ~= nil and profile.UnlockedClasses[classId] == true
end

-- Server only: unlocks `classId` for the player, once. `reason` is for the log (for example
-- "Trial:Duelist"). Does not yield, so a caller can set a quest flag in the same step. The
-- player is told with PlayerStateSync("ClassUnlocked", { Class }) and the profile is saved
-- soon after. No remote reaches this.
function ClassService:UnlockClass(player: Player, classId: string, reason: string): UnlockStatus
	local profile = PlayerDataService:GetProfile(player)
	if not profile then
		warn(`{PREFIX} {player.Name}: {tostring(classId)} not unlocked ({reason}): data not loaded`)
		return "NotLoaded"
	end
	local result, updated = ClassRules.unlock(classes, profile.UnlockedClasses, classId)
	if result ~= "Unlocked" or not updated then
		warn(`{PREFIX} {player.Name}: {tostring(classId)} not unlocked ({reason}): {result}`)
		return result
	end
	profile.UnlockedClasses = updated
	print(`{PREFIX} {player.Name} unlocked {classId} ({reason})`)
	stateSync:FireClient(player, "ClassUnlocked", { Class = classId })
	PlayerDataService:SaveSoon(player)
	return "Unlocked"
end

-- Server-only test tool: back to the Hunter with no other class unlocked. Returns false
-- before load.
function ClassService:ResetClasses(player: Player): boolean
	local profile = PlayerDataService:GetProfile(player)
	if not profile then
		return false
	end
	local old = profile.Class
	profile.Class = ClassConfig.Base
	profile.UnlockedClasses = { [ClassConfig.Base] = true }
	publish(player, profile)
	print(`{PREFIX} {player.Name}: classes reset to {ClassConfig.Base} (test)`)
	if old ~= profile.Class then
		classChanged:Fire(player, profile.Class, old)
	end
	return true
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function ClassService:Init()
	classRequest = Remotes.get("ClassRequest")
	stateSync = Remotes.get("PlayerStateSync")
end

-- Runs once after every service has finished Init(). Connect events and start loops here.
function ClassService:Start()
	for _, problem in ClassRules.checkConfig(classes, ClassConfig.Order, ClassConfig.Base) do
		warn(`{PREFIX} ClassConfig: {problem}`)
	end
	if ClassConfig.Base ~= ProfileSchema.STARTING_CLASS then
		warn(`{PREFIX} ClassConfig.Base must be {ProfileSchema.STARTING_CLASS}`)
	end
	classRequest.OnServerEvent:Connect(onClassRequest)
	PlayerDataService.ProfileLoaded:Connect(onProfileLoaded)
	-- Profiles that finished loading before this Start ran.
	for _, player in Players:GetPlayers() do
		local profile = PlayerDataService:GetProfile(player)
		if profile then
			onProfileLoaded(player, profile)
		end
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		limiter:forget(player)
		lastRejectLog[player] = nil
	end)
	task.spawn(setUpTrainer)
end

return ClassService
