--!strict
--[[
	ActionBindings
	Roblox path: ReplicatedStorage.Shared.Util.ActionBindings (ModuleScript)
	File:        src/shared/Util/ActionBindings.luau

	Checks the key bindings in InputConfig and turns them into a quick lookup table.

	  build(actions, bindings, deviceName)
	    bindings: { Dodge = { Enum.KeyCode.Q }, ... }
	    returns:  { [Enum.KeyCode.Q] = "Dodge", ... }
	    Stops with a clear error if a binding names an unknown action, or if one key is bound
	    to two actions on the same device.

	  unbound(actions, bindings, ignore?) -> list of actions with no key on that device (for
	    warnings); actions in the `ignore` set are left out (P7-M4: screen-button-only actions)

	Pure Luau (no Roblox services), so tests/ActionBindings.spec.luau can test it with Lune.
]]

local ActionBindings = {}

local function toSet(actions: { string }): { [string]: boolean }
	local set = {}
	for _, name in actions do
		set[name] = true
	end
	return set
end

function ActionBindings.build(
	actions: { string },
	bindings: { [string]: { any } },
	deviceName: string
): { [any]: string }
	local known = toSet(actions)
	local lookup: { [any]: string } = {}

	for actionName, inputs in bindings do
		if not known[actionName] then
			error(string.format("[InputConfig] %s: unknown action %q", deviceName, actionName), 0)
		end
		for _, input in inputs do
			local existing = lookup[input]
			if existing ~= nil then
				error(
					string.format(
						"[InputConfig] %s: %s is bound to both %s and %s",
						deviceName,
						tostring(input),
						existing,
						actionName
					),
					0
				)
			end
			lookup[input] = actionName
		end
	end

	return lookup
end

function ActionBindings.unbound(
	actions: { string },
	bindings: { [string]: { any } },
	ignore: { [string]: boolean }?
): { string }
	local missing = {}
	for _, name in actions do
		local inputs = bindings[name]
		if (inputs == nil or #inputs == 0) and not (ignore and ignore[name]) then
			table.insert(missing, name)
		end
	end
	return missing
end

return table.freeze(ActionBindings)
