--!strict
-- Unit tests for src/shared/Combat/RiposteRules.luau and ClassConfig.Riposte.
-- Run: lune run tests/RiposteRules.spec.luau

local Harness = require("./Harness")
local RiposteRules = require("../src/shared/Combat/RiposteRules")
local ClassConfig = require("../src/shared/Config/ClassConfig")

local test, equal = Harness.test, Harness.equal

local CONFIG: RiposteRules.Config = { WindowSeconds = 1.5, DamageBonus = 0.5 }

print("RiposteRules")

test("the real config is valid and matches GDD 17.9 (1.5 s, +50%)", function()
	local config: RiposteRules.Config = ClassConfig.Riposte :: any
	local problems = RiposteRules.checkConfig(config)
	equal(#problems, 0, table.concat(problems, "; "))
	equal(config.WindowSeconds, 1.5, "window")
	equal(config.DamageBonus, 0.5, "bonus")
end)

test("a window is open until its end and closed after it", function()
	local untilTime = RiposteRules.openUntil(100, CONFIG)
	equal(untilTime, 101.5, "end")
	equal(RiposteRules.isOpen(untilTime, 100), true, "at the start")
	equal(RiposteRules.isOpen(untilTime, 101.5), true, "at the end")
	equal(RiposteRules.isOpen(untilTime, 101.6), false, "after")
	equal(RiposteRules.isOpen(nil, 100), false, "no window")
end)

test("remaining counts down to 0 and never goes below it", function()
	equal(RiposteRules.remaining(101.5, 100), 1.5, "full")
	equal(RiposteRules.remaining(101.5, 101), 0.5, "half way")
	equal(RiposteRules.remaining(101.5, 105), 0, "closed")
	equal(RiposteRules.remaining(nil, 100), 0, "none")
end)

test("damage adds the bonus and rounds to a whole number", function()
	equal(RiposteRules.damage(10, CONFIG), 15, "10 -> 15")
	equal(RiposteRules.damage(11, CONFIG), 17, "16.5 rounds up")
	equal(RiposteRules.damage(1, CONFIG), 2, "1.5 rounds up")
	equal(RiposteRules.damage(0, CONFIG), 0, "no damage stays 0")
	equal(RiposteRules.damage(10, { WindowSeconds = 1, DamageBonus = 0.01 }), 10, "never less than the base")
end)

test("checkConfig refuses bad numbers", function()
	local bad: any = { WindowSeconds = 0, DamageBonus = 0 / 0 }
	equal(#RiposteRules.checkConfig(bad), 2, "zero window and NaN bonus")
	bad = { WindowSeconds = "1.5", DamageBonus = 10 }
	equal(#RiposteRules.checkConfig(bad), 2, "text window and a huge bonus")
end)

Harness.finish("RiposteRules")
