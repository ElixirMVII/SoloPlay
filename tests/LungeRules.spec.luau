--!strict
-- Unit tests for src/shared/Combat/LungeRules.luau.
-- Run: lune run tests/LungeRules.spec.luau

local Harness = require("./Harness")
local LungeRules = require("../src/shared/Combat/LungeRules")

local test, equal = Harness.test, Harness.equal

-- Same numbers as CombatConfig.Lunge (CombatConfig uses Roblox types, so Lune cannot load it;
-- CombatService checks the real one with checkConfig at startup).
local CONFIG: LungeRules.Config = {
	DisplayName = "Lunge",
	ManaCost = 25,
	CooldownSeconds = 8,
	Damage = 30,
	Distance = 14,
	DashSeconds = 0.25,
	WallMargin = 1.5,
	Width = 5,
	Reach = 2,
}

print("LungeRules")

test("the config used here is valid and matches GDD 17.9 (14 studs, 25 mana, 8 s)", function()
	local problems = LungeRules.checkConfig(CONFIG)
	equal(#problems, 0, table.concat(problems, "; "))
	equal(CONFIG.Distance, 14, "distance")
	equal(CONFIG.ManaCost, 25, "mana")
	equal(CONFIG.CooldownSeconds, 8, "cooldown")
end)

test("rayLength looks for walls along the dash and its reach", function()
	equal(LungeRules.rayLength(CONFIG), 16, "14 + 2")
end)

test("no wall: the full dash, and the hit box reaches past it", function()
	equal(LungeRules.dashLength(CONFIG, nil), 14, "dash")
	equal(LungeRules.hitLength(CONFIG, 14, nil), 16, "hit")
end)

test("a wall cuts the dash short and the hit box stops at the wall", function()
	local dash = LungeRules.dashLength(CONFIG, 10)
	equal(dash, 8.5, "stops WallMargin before the wall")
	equal(LungeRules.hitLength(CONFIG, dash, 10), 10, "hit box ends at the wall")
	-- A wall just past the dash: the full dash, the hit box ends at the wall.
	equal(LungeRules.dashLength(CONFIG, 15.5), 14, "full dash")
	equal(LungeRules.hitLength(CONFIG, 14, 15.5), 15.5, "hit box ends at the wall")
end)

test("a wall right in front: no dash, the hit box still covers the gap", function()
	equal(LungeRules.dashLength(CONFIG, 1), 0, "no dash")
	equal(LungeRules.hitLength(CONFIG, 0, 1), 1, "up to the wall")
	equal(LungeRules.dashLength(CONFIG, 0), 0, "touching the wall")
	equal(LungeRules.hitLength(CONFIG, 0, 0), 0, "nothing to hit")
end)

test("checkConfig refuses bad numbers and an empty name", function()
	local bad: any = table.clone(CONFIG)
	bad.Distance = 0
	bad.Width = 0 / 0
	bad.DisplayName = ""
	local problems = LungeRules.checkConfig(bad)
	equal(#problems, 3, table.concat(problems, "; "))
end)

Harness.finish("LungeRules")
