--!strict
--[[
	DevService (server, Roblox Studio only)
	Roblox path: ServerScriptService.Services.DevService (ModuleScript)
	File:        src/server/Services/DevService.luau

	Test commands for the developer, and for tools that drive Studio. Full guide (Thai):
	docs/tests/DEV_COMMANDS.md.

	Why a BindableFunction: code typed in Studio's Command Bar may get its own copy of a
	ModuleScript when it calls require(), not the copy the running game uses. Then
	`require(...Services.RankService):ResetRank(p)` typed there would not reach the live game.
	A BindableFunction is an object in the game, so the Command Bar (Server mode) and the
	server scripts reach the same one:

	  local D = game.ServerStorage.DevCommands
	  D:Invoke("help")
	  D:Invoke("status")         -- the first player (or pass a Player or a player name)
	  D:Invoke("fresh")          -- turn the first player into a new player, then kick them
	  D:Invoke("stats")          -- P5-M7: server load numbers; ("stats", 10) every 10 s, ("stats", 0) stops
	  D:Invoke("RankService", "ResetRank", game.Players:GetPlayers()[1])

	The last form runs any public method of a started service, as the game's own copy of the
	service. The call and its result are printed to the Output with [VOIDRA][Dev], and the
	result is also returned when a BindableFunction can carry it.

	Safety:
	  - Only in Roblox Studio. In a live server Start() returns at once and creates nothing.
	  - The BindableFunction is in ServerStorage, which clients never see. No remote reaches it.
	  - Init and Start can never be called again (DevRules.findMethod).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Stats = game:GetService("Stats")

local DevRules = require(ServerScriptService.ServerModules.DevRules)
local ProfileSchema = require(ServerScriptService.ServerModules.ProfileSchema)
local MovementService = require(script.Parent.MovementService)
local PlayerDataService = require(script.Parent.PlayerDataService)
local PowerService = require(script.Parent.PowerService)
local QuestService = require(script.Parent.QuestService)

local PREFIX = "[VOIDRA][Dev]"
local BINDABLE_NAME = "DevCommands"
local KICK_MESSAGE = "Studio test: your profile was reset to a new player. Press Stop, then Play."

local HELP = {
	`Studio test commands (Command Bar, Server mode). local D = game.ServerStorage.{BINDABLE_NAME}`,
	`  D:Invoke("status" [, player])   level, rank, Power, Gold, quest, Cores, materials, flags`,
	`  D:Invoke("fresh" [, player])    reset to a brand-new player's profile, then kick (press Stop, then Play)`,
	`  D:Invoke("stats" [, seconds])   server load: players, runs, enemies, bots, FPS, memory, network`,
	"      with seconds: repeat that often (5-120); 0 stops",
	`  D:Invoke("<Service>", "<Method>", args...)   run a service method in the live game`,
	`      e.g. D:Invoke("ProgressionService", "GrantExp", game.Players:GetPlayers()[1], 500, "test")`,
	"  player: a Player, a player's name, or nothing for the first player",
}

-- Service name -> the game's own module table (filled in Start, in Studio only).
local services: { [string]: any } = {}

-- P5-M7: server frame times, in windows of STATS_WINDOW_SECONDS (Studio only).
type FrameWindow = { Time: number, Frames: number, Worst: number }
local STATS_WINDOW_SECONDS = 10
local frameWindow: FrameWindow = { Time = 0, Frames = 0, Worst = 0 }
local lastWindow: FrameWindow? = nil
local statsThread: thread? = nil

local DevService = {}

local function say(message: string)
	print(`{PREFIX} {message}`)
end

-- A Player, a player's name, or nil for the first player in the server.
local function resolvePlayer(value: unknown): Player?
	if typeof(value) == "Instance" and (value :: Instance):IsA("Player") then
		return value :: Player
	elseif type(value) == "string" then
		local found = Players:FindFirstChild(value)
		return if found and found:IsA("Player") then found else nil
	elseif value == nil then
		return Players:GetPlayers()[1]
	end
	return nil
end

local function help(): string
	for _, line in HELP do
		say(line)
	end
	return table.concat(HELP, "\n")
end

local function status(player: Player): string?
	local profile = PlayerDataService:GetProfile(player)
	if not profile then
		say(`{player.Name}: data has not loaded`)
		return nil
	end
	local quest, step = QuestService:GetState(player)
	local lines = DevRules.describeStatus({
		Name = player.Name,
		Level = profile.Level,
		Exp = profile.Exp,
		StatPoints = profile.StatPoints,
		HunterRank = profile.HunterRank,
		Class = profile.Class,
		Power = PowerService:GetPower(player),
		Gold = profile.Gold,
		Quest = quest,
		QuestStep = step,
		Cores = profile.Cores,
		SocketedCore = profile.SocketedCore,
		Materials = profile.Materials,
		Flags = profile.Flags,
		MemoryOnly = PlayerDataService:IsMemoryOnly(),
	})
	for _, line in lines do
		say(line)
	end
	return table.concat(lines, "\n")
end

-- Every system reads the profile when the player joins, so after the reset the player is
-- kicked: the profile is saved as new on leave, and the next Play starts as a new player.
local function fresh(player: Player): boolean
	local profile = PlayerDataService:GetProfile(player)
	if not profile then
		say(`{player.Name}: data has not loaded`)
		return false
	end
	DevRules.resetInPlace(profile :: any, ProfileSchema.new(os.time()) :: any)
	say(`{player.Name}: profile reset to a new player; kicking them so every system starts fresh`)
	player:Kick(KICK_MESSAGE)
	return true
end

-- P5-M7: children of Workspace.Runtime.<name> (0 if the folder is missing).
local function runtimeCount(name: string): number
	local runtime = workspace:FindFirstChild("Runtime")
	local folder = runtime and runtime:FindFirstChild(name)
	return if folder then #folder:GetChildren() else 0
end

-- P5-M7: prints the server's load numbers (and warnings), and returns them as text.
local function printStats(): string
	local window = lastWindow or frameWindow
	local input: DevRules.ServerStats = {
		WindowSeconds = window.Time,
		Players = #Players:GetPlayers(),
		Runs = runtimeCount("DungeonSessions"),
		Enemies = runtimeCount("Enemies"),
		Bots = runtimeCount("Bots"),
		HeartbeatFps = if window.Time > 0 then window.Frames / window.Time else 0,
		WorstFrameMs = window.Worst * 1000,
		PhysicsFps = workspace:GetRealPhysicsFPS(),
		MemoryMb = Stats:GetTotalMemoryUsageMb(),
		Instances = Stats.InstanceCount,
		SendKbps = Stats.DataSendKbps,
		ReceiveKbps = Stats.DataReceiveKbps,
		PullBacks = MovementService:GetPullBacks(),
	}
	local lines = DevRules.describeServerStats(input)
	for _, line in lines do
		say(line)
	end
	for _, warning in DevRules.statsWarnings(input) do
		warn(`{PREFIX} Load warning: {warning}`)
		table.insert(lines, "Load warning: " .. warning)
	end
	return table.concat(lines, "\n")
end

-- P5-M7: "stats" once, every `value` seconds, or (0) stop repeating.
local function statsCommand(value: unknown): string?
	local interval = DevRules.statsInterval(value)
	if value ~= nil and interval == nil then
		warn(`{PREFIX} stats: give a number of seconds (or 0 to stop), not {tostring(value)}`)
		return nil
	end
	if statsThread then
		task.cancel(statsThread)
		statsThread = nil
	end
	if interval == 0 then
		say("Stats: stopped repeating")
		return "stopped"
	end
	local text = printStats()
	if interval then
		local every = interval
		say(`Stats: printing every {every} s; D:Invoke("stats", 0) stops`)
		statsThread = task.delay(every, function()
			while true do
				printStats()
				task.wait(every)
			end
		end)
	end
	return text
end

local COMMANDS: { [string]: (Player) -> any } = {
	status = status,
	fresh = fresh,
}

local function callService(serviceName: string, methodName: unknown, ...: any): ...any
	local method, problem = DevRules.findMethod(services, serviceName, methodName)
	if not method then
		warn(`{PREFIX} {problem}`)
		return nil
	end
	local label = `{serviceName}:{methodName}`
	local results = table.pack(pcall(method, services[serviceName], ...))
	if not results[1] then
		warn(`{PREFIX} {label} failed: {tostring(results[2])}`)
		return nil
	end
	print(PREFIX, label, "->", table.unpack(results, 2, results.n))
	for index = 2, results.n do
		if not DevRules.isPassable(results[index]) then
			return "(the result cannot be returned; it is printed in the Output)"
		end
	end
	return table.unpack(results, 2, results.n)
end

local function onInvoke(first: unknown, ...: any): ...any
	if type(first) == "string" and services[first] then
		return callService(first, ...)
	end
	if first == nil or first == "help" then
		return help()
	end
	if first == "stats" then
		return statsCommand(...)
	end
	local command = if type(first) == "string" then COMMANDS[first] else nil
	if not command then
		warn(`{PREFIX} unknown command {tostring(first)}; try D:Invoke("help")`)
		return nil
	end
	local target = ...
	local player = resolvePlayer(target)
	if not player then
		warn(`{PREFIX} no such player: {tostring(target)}`)
		return nil
	end
	return command(player)
end

-- Runs once at startup, before any Start(). Must not yield.
function DevService:Init() end

-- Runs once after every service has finished Init(). In Studio only: makes the commands.
function DevService:Start()
	if not RunService:IsStudio() then
		return
	end
	for _, child in script.Parent:GetChildren() do
		if child:IsA("ModuleScript") and child ~= script then
			-- Already required by the Bootstrap, so this is the game's own copy.
			services[child.Name] = require(child) :: any
		end
	end
	local old = ServerStorage:FindFirstChild(BINDABLE_NAME)
	if old then
		old:Destroy()
	end
	-- P5-M7: server frame times for "stats".
	RunService.Heartbeat:Connect(function(deltaTime: number)
		frameWindow.Time += deltaTime
		frameWindow.Frames += 1
		frameWindow.Worst = math.max(frameWindow.Worst, deltaTime)
		if frameWindow.Time >= STATS_WINDOW_SECONDS then
			lastWindow = frameWindow
			frameWindow = { Time = 0, Frames = 0, Worst = 0 }
		end
	end)
	local bindable = Instance.new("BindableFunction")
	bindable.Name = BINDABLE_NAME
	bindable.OnInvoke = onInvoke
	bindable.Parent = ServerStorage
	say(`Studio test commands ready: game.ServerStorage.{BINDABLE_NAME}:Invoke("help")`)
end

return DevService
