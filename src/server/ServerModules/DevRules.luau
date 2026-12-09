--!strict
--[[
	DevRules (pure logic: no Roblox services, so Lune can test it)
	Roblox path: ServerScriptService.ServerModules.DevRules (ModuleScript)
	File:        src/server/ServerModules/DevRules.luau

	Rules for DevService, the Studio-only test commands (docs/tests/DEV_COMMANDS.md):
	  - findMethod: which service method a test call may run (never Init or Start)
	  - resetInPlace: turn a profile into a new player's profile without replacing the table
	  - describeStatus: the lines the "status" command prints
	  - isPassable: whether a result can go back through a BindableFunction
	  - P5-M7: describeServerStats and statsWarnings: the lines the "stats" command prints
	    (load tests, docs/tests/P5-M7.md); statsInterval: how often it repeats
]]

local DevRules = {}

-- The Loader runs these once at startup; running them again would break the service.
local BLOCKED_METHODS: { [string]: boolean } = table.freeze({ Init = true, Start = true })

-- Deepest table isPassable looks into.
local MAX_DEPTH = 8

export type Method = (...any) -> ...any

export type StatusInput = {
	Name: string,
	Level: number,
	Exp: number,
	StatPoints: number,
	HunterRank: string,
	Class: string?, -- P6-M1
	Power: number?,
	Gold: number, -- P5-M1
	Quest: string?, -- nil when every main quest is done
	QuestStep: number,
	Cores: { { Id: string, Type: string, Quality: number? } }, -- Quality: P5-M3
	SocketedCore: string?,
	Materials: { [string]: number },
	Flags: { [string]: boolean },
	MemoryOnly: boolean,
}

-- P5-M7: what the "stats" command measured (DevService fills it in).
export type ServerStats = {
	WindowSeconds: number, -- the heartbeat numbers cover this long
	Players: number,
	Runs: number, -- dungeon runs open now
	Enemies: number,
	Bots: number,
	HeartbeatFps: number, -- server frames per second over the window
	WorstFrameMs: number, -- the longest server frame in the window
	PhysicsFps: number,
	MemoryMb: number,
	Instances: number,
	SendKbps: number, -- Stats.DataSendKbps
	ReceiveKbps: number, -- Stats.DataReceiveKbps
	PullBacks: number, -- MovementService pull backs since the server started
}

-- P5-M7: below or above these, statsWarnings says so (starting values for the load test).
DevRules.STATS_LIMITS = table.freeze({
	MinHeartbeatFps = 50,
	MaxWorstFrameMs = 100,
	MinPhysicsFps = 50,
})

-- P5-M7: shortest and longest repeat of the "stats" command (seconds).
DevRules.STATS_MIN_INTERVAL = 5
DevRules.STATS_MAX_INTERVAL = 120

-- The method a test call names, or nil and the reason. `services` maps a service name to its
-- module table. Only functions count, so signals and other fields cannot be called.
function DevRules.findMethod(services: { [string]: any }, serviceName: unknown, methodName: unknown): (Method?, string?)
	if type(serviceName) ~= "string" or type(methodName) ~= "string" then
		return nil, 'give the service and the method as names, e.g. ("RankService", "GetRank", player)'
	end
	local service = services[serviceName]
	if type(service) ~= "table" then
		return nil, `unknown service "{serviceName}"`
	end
	if BLOCKED_METHODS[methodName] then
		return nil, `{methodName} runs once at startup and cannot be called again`
	end
	local method = service[methodName]
	if type(method) ~= "function" then
		return nil, `{serviceName} has no method "{methodName}"`
	end
	return method, nil
end

-- Copies a new player's profile (`fresh`, from ProfileSchema.new) into `profile`, in place:
-- every server table that holds this profile sees the reset. The join statistics stay.
function DevRules.resetInPlace(profile: { [string]: any }, fresh: { [string]: any })
	local stats = profile.Stats
	table.clear(profile)
	for key, value in fresh do
		profile[key] = value
	end
	if type(stats) == "table" then
		profile.Stats = stats
	end
end

local function sortedKeys(map: { [string]: any }, keep: (any) -> boolean): { string }
	local keys = {}
	for key, value in map do
		if keep(value) then
			table.insert(keys, key)
		end
	end
	table.sort(keys)
	return keys
end

-- The lines the "status" command prints, in a fixed order.
function DevRules.describeStatus(input: StatusInput): { string }
	local lines = {}
	local power = if input.Power then tostring(input.Power) else "?"
	local progress = `level {input.Level} ({input.Exp} EXP, {input.StatPoints} stat point(s))`
	local class = if input.Class then `, class {input.Class}` else ""
	table.insert(lines, `{input.Name}: {progress}, rank {input.HunterRank}{class}, Power {power}, Gold {input.Gold}`)

	if input.Quest then
		table.insert(lines, `Quest: {input.Quest}, step {input.QuestStep}`)
	else
		table.insert(lines, "Quest: every main quest is done")
	end

	local cores = {}
	for _, core in input.Cores do
		local text = if core.Quality then `{core.Type} {core.Quality}%` else core.Type
		table.insert(cores, if core.Id == input.SocketedCore then `{text} (socketed)` else text)
	end
	table.insert(lines, `Cores: {if #cores > 0 then table.concat(cores, ", ") else "none"}`)

	local materials = {}
	for _, id in
		sortedKeys(input.Materials, function(amount)
			return type(amount) == "number" and amount > 0
		end)
	do
		table.insert(materials, `{id} {input.Materials[id]}`)
	end
	table.insert(lines, `Materials: {if #materials > 0 then table.concat(materials, ", ") else "none"}`)

	local flags = sortedKeys(input.Flags, function(value)
		return value == true
	end)
	table.insert(lines, `Flags: {if #flags > 0 then table.concat(flags, ", ") else "none"}`)

	table.insert(
		lines,
		if input.MemoryOnly
			then "Saving: memory only (nothing is saved after Stop)"
			else "Saving: DataStore (changes are saved)"
	)
	return lines
end

local function passable(value: any, depth: number, seen: { [any]: boolean }): boolean
	local kind = type(value)
	if kind == "nil" or kind == "boolean" or kind == "number" or kind == "string" or kind == "userdata" then
		-- Roblox values (Instances, Vector3, CFrame, ...) are userdata; BindableFunctions pass them.
		return true
	end
	if kind ~= "table" or depth > MAX_DEPTH or seen[value] then
		return false
	end
	seen[value] = true
	for key, item in value do
		local keyKind = type(key)
		if (keyKind ~= "string" and keyKind ~= "number") or not passable(item, depth + 1, seen) then
			return false
		end
	end
	seen[value] = nil
	return true
end

-- Whether a value can be returned through a BindableFunction as it is: no functions, no
-- threads, no loops, and table keys that are strings or numbers.
function DevRules.isPassable(value: any): boolean
	return passable(value, 1, {})
end

-- P5-M7: the lines the "stats" command prints.
function DevRules.describeServerStats(input: ServerStats): { string }
	return {
		string.format(
			"Server stats (last %d s): %d player(s), %d run(s), %d enemies, %d bot(s)",
			math.floor(input.WindowSeconds + 0.5),
			input.Players,
			input.Runs,
			input.Enemies,
			input.Bots
		),
		string.format(
			"Heartbeat %.1f FPS (worst frame %d ms), physics %.1f FPS",
			input.HeartbeatFps,
			math.floor(input.WorstFrameMs + 0.5),
			input.PhysicsFps
		),
		string.format(
			"Memory %d MB, %d instances, DataSendKbps %.1f, DataReceiveKbps %.1f",
			math.floor(input.MemoryMb + 0.5),
			input.Instances,
			input.SendKbps,
			input.ReceiveKbps
		),
		`Movement pull backs since start: {input.PullBacks}`,
	}
end

-- P5-M7: what looks wrong in `input` (empty when everything is within STATS_LIMITS).
function DevRules.statsWarnings(input: ServerStats): { string }
	local limits = DevRules.STATS_LIMITS
	local warnings: { string } = {}
	-- No heartbeat numbers yet (the first frame after Start): nothing to judge.
	if input.WindowSeconds > 0 and input.HeartbeatFps < limits.MinHeartbeatFps then
		table.insert(
			warnings,
			string.format("heartbeat %.1f FPS is below %d", input.HeartbeatFps, limits.MinHeartbeatFps)
		)
	end
	if input.WorstFrameMs > limits.MaxWorstFrameMs then
		table.insert(
			warnings,
			string.format("a frame took %d ms (over %d)", math.floor(input.WorstFrameMs + 0.5), limits.MaxWorstFrameMs)
		)
	end
	if input.PhysicsFps < limits.MinPhysicsFps then
		table.insert(warnings, string.format("physics %.1f FPS is below %d", input.PhysicsFps, limits.MinPhysicsFps))
	end
	return warnings
end

-- P5-M7: the "stats" command's second value. nil: print once (returns nil). 0 or less: stop
-- repeating (returns 0). A number: repeat every that many seconds, kept within
-- STATS_MIN_INTERVAL..STATS_MAX_INTERVAL. Anything else: nil.
function DevRules.statsInterval(value: unknown): number?
	if type(value) ~= "number" or value ~= value then
		return nil
	end
	if value <= 0 then
		return 0
	end
	return math.clamp(math.floor(value), DevRules.STATS_MIN_INTERVAL, DevRules.STATS_MAX_INTERVAL)
end

return DevRules
