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

print("Skill shield (P6-M9)")

test("no shield before any skill", function()
	local player = fakePlayer({})
	equal(PlayerCombatState.getShield(player, 0), 0, "none")
	equal(PlayerCombatState.absorbHit(player, 12, 0), 12, "the hit goes through")
end)

test("a shield takes hits first and shows its points", function()
	local attributes = {}
	local player = fakePlayer(attributes)
	PlayerCombatState.setShield(player, 20, 14)
	equal(attributes.SkillShield, 20, "shown")
	equal(PlayerCombatState.absorbHit(player, 8, 10), 0, "all of a small hit")
	equal(attributes.SkillShield, 12, "12 left")
	equal(PlayerCombatState.absorbHit(player, 15, 11), 3, "the rest goes through")
	equal(attributes.SkillShield, nil, "used up")
	equal(PlayerCombatState.getShield(player, 11), 0, "gone")
	equal(PlayerCombatState.absorbHit(player, 15, 11), 15, "no shield now")
end)

test("a hit exactly the shield's size uses it up", function()
	local attributes = {}
	local player = fakePlayer(attributes)
	PlayerCombatState.setShield(player, 10, 14)
	equal(PlayerCombatState.absorbHit(player, 10, 10), 0, "taken")
	equal(attributes.SkillShield, nil, "used up")
end)

test("an old shield does nothing and is cleared", function()
	local attributes = {}
	local player = fakePlayer(attributes)
	PlayerCombatState.setShield(player, 20, 14)
	equal(PlayerCombatState.getShield(player, 14), 0, "over at its time")
	equal(PlayerCombatState.absorbHit(player, 8, 14.5), 8, "an old shield takes nothing")
	equal(attributes.SkillShield, nil, "cleared")
end)

test("a new shield replaces the old one and is not cleared by the old one's end", function()
	local attributes = {}
	local player = fakePlayer(attributes)
	PlayerCombatState.setShield(player, 5, 4)
	PlayerCombatState.setShield(player, 20, 7)
	equal(PlayerCombatState.getShield(player, 3), 20, "replaced, not added")
	PlayerCombatState.clearShieldIfOver(player, 4.1)
	equal(attributes.SkillShield, 20, "the old shield's end keeps the new one")
	PlayerCombatState.clearShieldIfOver(player, 7.1)
	equal(attributes.SkillShield, nil, "the new one ends at its time")
end)

test("bad shields are refused and forget clears the shield", function()
	local attributes = {}
	local player = fakePlayer(attributes)
	PlayerCombatState.setShield(player, 0 / 0, 10)
	PlayerCombatState.setShield(player, -5, 10)
	equal(PlayerCombatState.getShield(player, 1), 0, "refused")
	PlayerCombatState.setShield(player, 9, 10)
	equal(PlayerCombatState.absorbHit(player, 0 / 0, 1) ~= 0, true, "a NaN hit is not absorbed")
	equal(PlayerCombatState.getShield(player, 1), 9, "and does not change the shield")
	PlayerCombatState.forget(player)
	equal(PlayerCombatState.getShield(player, 1), 0, "forgotten")
end)

Harness.finish("PlayerCombatState")
