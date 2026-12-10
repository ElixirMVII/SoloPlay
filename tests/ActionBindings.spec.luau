--!strict
-- Unit tests for src/shared/Util/ActionBindings.luau. Run: lune run tests/ActionBindings.spec.luau
-- Strings stand in for Roblox Enum values; the module only uses them as table keys.

local Harness = require("./Harness")
local ActionBindings = require("../src/shared/Util/ActionBindings")

local test, equal, throws = Harness.test, Harness.equal, Harness.throws

local ACTIONS = { "BasicAttack", "Dodge", "Skill1" }

print("ActionBindings")

test("build maps every input to its action", function()
	local lookup = ActionBindings.build(ACTIONS, {
		BasicAttack = { "MouseButton1" },
		Dodge = { "Q", "LeftControl" },
	}, "Test")
	equal(lookup.MouseButton1, "BasicAttack", "MouseButton1")
	equal(lookup.Q, "Dodge", "Q")
	equal(lookup.LeftControl, "Dodge", "LeftControl")
	equal(lookup.E, nil, "unbound key")
end)

test("build rejects an unknown action name", function()
	throws(function()
		ActionBindings.build(ACTIONS, { Dodg = { "Q" } }, "Keyboard")
	end, 'Keyboard: unknown action "Dodg"')
end)

test("build rejects one key bound to two actions", function()
	throws(function()
		ActionBindings.build(ACTIONS, { Dodge = { "Q" }, Skill1 = { "Q" } }, "Keyboard")
	end, "Keyboard: Q is bound to both")
end)

test("build rejects the same key listed twice for one action", function()
	throws(function()
		ActionBindings.build(ACTIONS, { Dodge = { "Q", "Q" } }, "Keyboard")
	end, "Q is bound to both Dodge and Dodge")
end)

test("unbound lists actions with no key, in action-list order", function()
	local missing = ActionBindings.unbound(ACTIONS, { Dodge = { "Q" }, Skill1 = {} })
	equal(table.concat(missing, ","), "BasicAttack,Skill1", "missing")
end)

test("unbound is empty when every action has a key", function()
	local missing = ActionBindings.unbound(ACTIONS, { BasicAttack = { "M1" }, Dodge = { "Q" }, Skill1 = { "E" } })
	equal(#missing, 0, "missing count")
end)

test("unbound leaves out the actions in the ignore set (P7-M4)", function()
	local missing = ActionBindings.unbound(ACTIONS, { Dodge = { "Q" } }, { BasicAttack = true })
	equal(table.concat(missing, ","), "Skill1", "missing")
end)

Harness.finish("ActionBindings")
