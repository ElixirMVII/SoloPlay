--!strict
-- Unit tests for src/server/ServerModules/PlayerCombatState.luau.
-- Run: lune run tests/PlayerCombatState.spec.luau

local Harness = require("./Harness")
local PlayerCombatState = require("../src/server/ServerModules/PlayerCombatState")

local test, equal = Harness.test, Harness.equal

-- A stand-in for a Player: only the attribute methods the module uses.
-- `writes` counts SetAttribute calls, to check that unchanged values are not sent again.
local function fakePlayer(attributes: { [string]: any })
	local player = { writes = 0 }
	function player.GetAttribute(_self, name: string): any
		return attributes[name]
	end
	function player.SetAttribute(self, name: string, value: any)
		attributes[name] = value
		self.writes += 1
	end
	return player :: any
end

print("PlayerCombatState")

test("not invulnerable before any dodge", function()
	local player = fakePlayer({})
	equal(PlayerCombatState.isInvulnerable(player, 10), false)
end)

test("invulnerable only until the given time", function()
	local player = fakePlayer({})
	PlayerCombatState.setInvulnerableUntil(player, 10.3)
	equal(PlayerCombatState.isInvulnerable(player, 10), true, "during")
	equal(PlayerCombatState.isInvulnerable(player, 10.29), true, "just before the end")
	equal(PlayerCombatState.isInvulnerable(player, 10.3), false, "at the end")
	equal(PlayerCombatState.isInvulnerable(player, 11), false, "after")
end)

test("players have separate invulnerability", function()
	local a, b = fakePlayer({}), fakePlayer({})
	PlayerCombatState.setInvulnerableUntil(a, 5)
	equal(PlayerCombatState.isInvulnerable(b, 4), false)
end)

test("forget ends invulnerability", function()
	local player = fakePlayer({})
	PlayerCombatState.setInvulnerableUntil(player, 5)
	PlayerCombatState.forget(player)
	equal(PlayerCombatState.isInvulnerable(player, 4), false)
end)

test("mana reads 0 when the attributes are missing or not numbers", function()
	equal(PlayerCombatState.getMana(fakePlayer({})), 0, "missing")
	equal(PlayerCombatState.getMana(fakePlayer({ Mana = "100" })), 0, "string")
	equal(PlayerCombatState.getMaxMana(fakePlayer({})), 0, "max missing")
end)

test("setMana stays between 0 and MaxMana", function()
	local player = fakePlayer({ Mana = 50, MaxMana = 100 })
	PlayerCombatState.setMana(player, 130)
	equal(PlayerCombatState.getMana(player), 100, "above max")
	PlayerCombatState.setMana(player, -20)
	equal(PlayerCombatState.getMana(player), 0, "below zero")
	PlayerCombatState.setMana(player, 42.5)
	equal(PlayerCombatState.getMana(player), 42.5, "in range")
end)

test("setMana does not write when the value is unchanged", function()
	local player = fakePlayer({ Mana = 100, MaxMana = 100 })
	PlayerCombatState.setMana(player, 120) -- clamps to 100, same as now
	equal(player.writes, 0)
end)

test("setMaxMana raises the max and keeps mana, or cuts mana down to a lower max", function()
	local player = fakePlayer({ Mana = 80, MaxMana = 100 })
	PlayerCombatState.setMaxMana(player, 120)
	equal(PlayerCombatState.getMaxMana(player), 120, "raised max")
	equal(PlayerCombatState.getMana(player), 80, "mana kept")
	PlayerCombatState.setMaxMana(player, 50)
	equal(PlayerCombatState.getMana(player), 50, "mana cut to the new max")
end)

test("getContext uses the server's ContextId attribute", function()
	equal(PlayerCombatState.getContext(fakePlayer({ ContextId = "OtherContext" }), "TestArena"), "OtherContext")
end)

test("getContext falls back to the default for missing, empty or non-string values", function()
	equal(PlayerCombatState.getContext(fakePlayer({}), "TestArena"), "TestArena", "missing")
	equal(PlayerCombatState.getContext(fakePlayer({ ContextId = "" }), "TestArena"), "TestArena", "empty")
	equal(PlayerCombatState.getContext(fakePlayer({ ContextId = 5 }), "TestArena"), "TestArena", "number")
end)

test("P6-M3: getClass reads the server's Class attribute; empty or other values are nil", function()
	equal(PlayerCombatState.getClass(fakePlayer({ Class = "Duelist" })), "Duelist", "set")
	equal(PlayerCombatState.getClass(fakePlayer({})), nil, "not loaded yet")
	equal(PlayerCombatState.getClass(fakePlayer({ Class = "" })), nil, "empty")
	equal(PlayerCombatState.getClass(fakePlayer({ Class = 3 })), nil, "not a string")
end)

test("getAttributePoints reads whole numbers and treats anything else as 0", function()
	equal(PlayerCombatState.getAttributePoints(fakePlayer({ STR = 4 }), "STR"), 4, "set")
	equal(PlayerCombatState.getAttributePoints(fakePlayer({}), "STR"), 0, "missing")
	equal(PlayerCombatState.getAttributePoints(fakePlayer({ STR = -2 }), "STR"), 0, "negative")
	equal(PlayerCombatState.getAttributePoints(fakePlayer({ STR = 1.5 }), "STR"), 0, "fraction")
	equal(PlayerCombatState.getAttributePoints(fakePlayer({ STR = 0 / 0 }), "STR"), 0, "NaN")
	equal(PlayerCombatState.getAttributePoints(fakePlayer({ STR = "9" }), "STR"), 0, "string")
end)

Harness.finish("PlayerCombatState")
