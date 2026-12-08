--!strict
--[[
	Loader
	Roblox path: ReplicatedStorage.Shared.Util.Loader (ModuleScript)
	File:        src/shared/Util/Loader.luau

	Starts a list of modules (server services or client controllers) in a fixed order:
	  1. require() every module, in list order
	  2. call Init() on every module, in list order   -> set up state; must not yield
	  3. call Start() on every module, in list order  -> connect events, start loops

	Why two steps: by the time any Start() runs, every module has finished Init(),
	so a module can safely use any other module during Start().

	Used by:
	  ServerScriptService.Bootstrap           Loader.run("Server", ...)
	  StarterPlayerScripts.ClientBootstrap    Loader.run("Client", ...)
]]

local Loader = {}

local PREFIX = "[VOIDRA]"
local WAIT_TIMEOUT_SECONDS = 10

type LoadedModule = {
	name: string,
	module: any,
}

local function format(label: string, message: string): string
	return `{PREFIX}[{label}] {message}`
end

local function log(label: string, message: string)
	print(format(label, message))
end

-- Requires the modules named in `order` from `folder`, then runs Init() and Start() on them.
function Loader.run(label: string, folder: Instance, order: { string })
	local startedAt = os.clock()
	local count = #order
	local loaded: { LoadedModule } = {}
	local listed: { [string]: boolean } = {}

	-- 1. Require every module in the given order.
	for _, name in order do
		if listed[name] then
			error(format(label, `"{name}" is listed twice`), 0)
		end
		listed[name] = true

		local moduleScript = folder:WaitForChild(name, WAIT_TIMEOUT_SECONDS)
		if not moduleScript then
			error(format(label, `Missing module "{name}" in {folder:GetFullName()}`), 0)
		end
		if not moduleScript:IsA("ModuleScript") then
			error(format(label, `{moduleScript:GetFullName()} is not a ModuleScript`), 0)
		end

		local module = require(moduleScript :: ModuleScript) :: any
		if typeof(module) ~= "table" then
			error(format(label, `{name} must return a table`), 0)
		end

		table.insert(loaded, { name = name, module = module })
	end

	-- Warn about modules that exist in the folder but are not in the list: they will never start.
	for _, child in folder:GetChildren() do
		if child:IsA("ModuleScript") and not listed[child.Name] then
			warn(format(label, `{child.Name} is in {folder.Name} but not in the start list, so it will not start`))
		end
	end

	-- 2. Init every module. Init must not yield (no waits), so this finishes immediately.
	for index, entry in loaded do
		log(label, `Init {index}/{count} {entry.name}`)
		if entry.module.Init then
			entry.module:Init()
		end
	end

	-- 3. Start every module. Each Start runs in its own thread, so one slow Start cannot block the others.
	for index, entry in loaded do
		log(label, `Start {index}/{count} {entry.name}`)
		if entry.module.Start then
			task.spawn(entry.module.Start, entry.module)
		end
	end

	log(label, string.format("Ready: %d module(s) in %.3f s", count, os.clock() - startedAt))
end

return Loader
