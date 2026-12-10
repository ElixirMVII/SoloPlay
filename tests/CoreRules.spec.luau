--!strict
-- Unit tests for src/shared/Inventory/CoreRules.luau and the real CoreConfig.
-- Run: lune run tests/CoreRules.spec.luau

local Harness = require("./Harness")
local CoreRules = require("../src/shared/Inventory/CoreRules")
local CoreConfig = require("../src/shared/Config/CoreConfig")
local ProfileSchema = require("../src/server/ServerModules/ProfileSchema")

local test, equal = Harness.test, Harness.equal

local CATALOG: CoreRules.Catalog = CoreConfig.Cores :: any

local OWNED: { CoreRules.Core } = {
	{ Id = "a", Type = "EchoCore" },
	{ Id = "b", Type = "EmberCore" },
	{ Id = "c", Type = "RemovedCore" }, -- a type the config no longer has
}

print("CoreRules")

test("the real config is valid and has four Cores (P6-M9)", function()
	local problems = CoreRules.checkConfig(CATALOG, CoreConfig.Order :: any)
	equal(#problems, 0, "problems: " .. table.concat(problems, "; "))
	equal(#CoreConfig.Order, 4, "four Cores")
	equal(CoreConfig.Cores.BastionCore.Effect, "SkillShield", "the Bastion Core gives a skill shield")
	equal(CoreConfig.Cores.EchoCore.Effect, "DodgeMana", "the tutorial Core restores mana on a dodge")
	equal(CoreConfig.MaxCores <= ProfileSchema.MAX_CORES, true, "gameplay limit within the safety limit")
end)

test("the config check finds bad Cores and a bad order", function()
	local bad: any = {
		NoName = { DisplayName = "", Description = "x", Effect = "DodgeMana", Power = 0, Mana = 5 },
		NoMana = { DisplayName = "A", Description = "x", Effect = "DodgeMana", Power = 1 },
		BadPower = { DisplayName = "B", Description = "x", Effect = "DodgeMana", Power = 1.5, Mana = 5 },
		BadEffect = { DisplayName = "C", Description = "x", Effect = "Laser", Power = 1 },
		NanBurn = {
			DisplayName = "D",
			Description = "x",
			Effect = "BurnArea",
			Power = 1,
			Radius = 0 / 0,
			Seconds = 3,
			TickSeconds = 0.5,
			Damage = 2,
		},
	}
	local problems = CoreRules.checkConfig(bad, { "NoName", "NoName", "Ghost" })
	local text = table.concat(problems, "\n")
	for _, expected in
		{
			"NoName: no DisplayName",
			"NoMana: DodgeMana needs Mana",
			"BadPower: Power must be",
			"BadEffect: unknown Effect",
			"NanBurn: BurnArea needs Radius",
			"Order lists NoName twice",
			"Order lists unknown Core Ghost",
			"Order misses NoMana",
		}
	do
		equal(string.find(text, expected, 1, true) ~= nil, true, expected)
	end
end)

test("only an owned Core of a known type can be socketed", function()
	equal(CoreRules.checkSocket(OWNED, nil, "a", CATALOG), nil, "owned Echo Core")
	equal(CoreRules.checkSocket(OWNED, "a", "b", CATALOG), nil, "swap to another Core")
	equal(CoreRules.checkSocket(OWNED, "a", "a", CATALOG), "AlreadySocketed", "same Core again")
	equal(CoreRules.checkSocket(OWNED, nil, "zzz", CATALOG), "NotOwned", "someone else's Id")
	equal(CoreRules.checkSocket(OWNED, nil, 5, CATALOG), "NotOwned", "not text")
	equal(CoreRules.checkSocket(OWNED, nil, "c", CATALOG), "UnknownType", "removed type")
end)

test("the socketed type and the repair on load", function()
	equal(CoreRules.socketedType(OWNED, "b", CATALOG), "EmberCore", "Ember")
	equal(CoreRules.socketedType(OWNED, nil, CATALOG), nil, "empty")
	equal(CoreRules.socketedType(OWNED, "c", CATALOG), nil, "unknown type")
	equal(CoreRules.socketedType(OWNED, "zzz", CATALOG), nil, "not owned")
	local kept, changed = CoreRules.repair(OWNED, "a", CATALOG)
	equal(kept, "a", "a working Core stays")
	equal(changed, false, "nothing changed")
	kept, changed = CoreRules.repair(OWNED, "c", CATALOG)
	equal(kept, nil, "an unknown type comes out")
	equal(changed, true, "changed")
	kept, changed = CoreRules.repair(OWNED, nil, CATALOG)
	equal(kept == nil and changed == false, true, "empty stays empty")
end)

test("Power counts the socketed Core", function()
	equal(CoreRules.power("EchoCore", CATALOG), CoreConfig.Cores.EchoCore.Power, "Echo")
	equal(CoreRules.power(nil, CATALOG), 0, "none")
	equal(CoreRules.power("RemovedCore", CATALOG), 0, "unknown")
end)

test("the Echo Core pays once per dodge", function()
	local echo = CATALOG.EchoCore
	local mana = echo.Mana :: number
	equal(CoreRules.dodgeMana(echo, 1, nil), mana, "first dodge")
	equal(CoreRules.dodgeMana(echo, 1, 1), 0, "second hit avoided by the same dodge")
	equal(CoreRules.dodgeMana(echo, 2, 1), mana, "the next dodge pays again")
	equal(CoreRules.dodgeMana(CATALOG.EmberCore, 1, nil), 0, "another Core")
	equal(CoreRules.dodgeMana(nil, 1, nil), 0, "no Core")
end)

test("burn ticks and shockwave damage", function()
	equal(CoreRules.burnTicks(CATALOG.EmberCore), 6, "3 s every 0.5 s")
	equal(CoreRules.burnTicks(CATALOG.EchoCore), 0, "not a burn Core")
	local long: any = { Effect = "BurnArea", Seconds = 1000, TickSeconds = 0.01 }
	equal(CoreRules.burnTicks(long), CoreRules.MAX_BURN_TICKS, "capped")
	local short: any = { Effect = "BurnArea", Seconds = 0.1, TickSeconds = 1 }
	equal(CoreRules.burnTicks(short), 1, "at least one")
	equal(CoreRules.shockwaveDamage(CATALOG.QuakeCore, 20), 10, "half of 20")
	equal(CoreRules.shockwaveDamage(CATALOG.QuakeCore, 1), 1, "at least 1")
	equal(CoreRules.shockwaveDamage(CATALOG.QuakeCore, 0 / 0), 0, "NaN hit")
	equal(CoreRules.shockwaveDamage(CATALOG.EchoCore, 20), 0, "not a shockwave Core")
end)

test("P6-M9: the Bastion Core's skill shield", function()
	local amount, seconds = CoreRules.skillShield(CATALOG.BastionCore)
	equal(amount, 20, "20 points")
	equal(seconds, 4, "for 4 seconds")
	equal((CoreRules.skillShield(CATALOG.EmberCore)), 0, "not a shield Core")
	equal((CoreRules.skillShield(nil)), 0, "no Core")
	local long: any = { Effect = "SkillShield", Shield = 5.7, Seconds = 999 }
	local longAmount, longSeconds = CoreRules.skillShield(long)
	equal(longAmount, 5, "whole points")
	equal(longSeconds, CoreRules.MAX_SHIELD_SECONDS, "capped time")
	local bad: any = { Effect = "SkillShield", Shield = 0 / 0, Seconds = 4 }
	equal((CoreRules.skillShield(bad)), 0, "NaN shield")
	equal(CoreRules.detail(CATALOG.BastionCore), "Use a skill: 20 shield for 4s · Power +25", "detail")
	local low = CoreRules.scaled(CATALOG.BastionCore, 90)
	equal(low.Shield, 18, "shield 20 at 90%")
	equal(low.Seconds, 4, "seconds unchanged")
	equal(low.Power, 23, "power 25 at 90% (22.5 rounds up)")
	equal(CoreRules.scaled(CATALOG.BastionCore, 110).Shield, 22, "shield 20 at 110%")
	local noShield: any = {
		NoShield = { DisplayName = "A", Description = "x", Effect = "SkillShield", Power = 1, Seconds = 4 },
	}
	local problems = CoreRules.checkConfig(noShield, { "NoShield" })
	equal(problems[1], "NoShield: SkillShield needs Shield above 0", "config check")
end)

test("display helpers", function()
	equal(CoreRules.detail(CATALOG.EchoCore), "Dodge an enemy hit: +15 mana · Power +20", "Echo")
	equal(CoreRules.detail(CATALOG.EmberCore), "Burns 4 every 0.5s for 3s · Power +20", "Ember")
	equal(CoreRules.detail(CATALOG.QuakeCore), "Shockwave 14 studs, 50% damage · Power +20", "Quake")
	local sorted = CoreRules.sorted({
		{ Id = "z", Type = "QuakeCore" },
		{ Id = "y", Type = "Ghost" },
		{ Id = "x", Type = "EchoCore" },
		{ Id = "w", Type = "EchoCore" },
	}, CoreConfig.Order :: any)
	local ids = {}
	for _, core in sorted do
		table.insert(ids, core.Id)
	end
	equal(table.concat(ids, ","), "w,x,z,y", "config order, then Id, unknown last")
	-- P5-M3: within a type, the best quality first; the detail line shows scaled numbers.
	local byQuality = CoreRules.sorted({
		{ Id = "a", Type = "EchoCore", Quality = 95 },
		{ Id = "b", Type = "EchoCore", Quality = 108 },
	}, CoreConfig.Order :: any)
	equal(byQuality[1].Id, "b", "108% before 95%")
	equal(
		CoreRules.detail(CoreRules.scaled(CATALOG.EmberCore, 90)),
		"Burns 3.6 every 0.5s for 3s · Power +18",
		"scaled Ember"
	)
end)

test("P5-M3: the real quality settings are valid (90-110%, base 100)", function()
	local problems = CoreRules.checkQuality(CoreConfig :: any)
	equal(#problems, 0, table.concat(problems, "; "))
	equal(CoreConfig.MinQuality, 90, "min")
	equal(CoreConfig.MaxQuality, 110, "max")
	equal(CoreConfig.BaseQuality, 100, "base")
	equal(ProfileSchema.BASE_CORE_QUALITY, CoreConfig.BaseQuality, "the save's base matches the config")
	equal(CoreConfig.MaxQuality <= ProfileSchema.MAX_CORE_QUALITY, true, "the save keeps the whole range")
end)

test("P5-M3: quality keeps whole values in range and repairs the rest", function()
	local range = { MinQuality = 90, MaxQuality = 110, BaseQuality = 100 }
	equal(CoreRules.quality(95, range), 95, "in range")
	equal(CoreRules.quality(90, range), 90, "min")
	equal(CoreRules.quality(110, range), 110, "max")
	for _, bad in { 89, 111, 99.5, "100", 0 / 0 } do
		equal(CoreRules.quality(bad, range), 100, "repaired " .. tostring(bad))
	end
	equal(CoreRules.quality(nil, range), 100, "missing")
end)

test("P5-M3: rollQuality asks the random source for the range", function()
	local range = { MinQuality = 90, MaxQuality = 110, BaseQuality = 100 }
	local asked: { number } = {}
	local rolled = CoreRules.rollQuality(range, function(min: number, max: number): number
		asked = { min, max }
		return 107
	end)
	equal(rolled, 107, "rolled")
	equal(asked[1], 90, "min asked")
	equal(asked[2], 110, "max asked")
	equal(
		CoreRules.rollQuality(range, function(): number
			return 500
		end),
		100,
		"a bad source gives the base quality"
	)
end)

test("P5-M3: scaled changes Power and effect strength, not timings, and copies", function()
	local ember = CATALOG.EmberCore
	local low = CoreRules.scaled(ember, 90)
	equal(low.Power, 18, "power 20 at 90%")
	equal(low.Damage, 3.6, "damage 4 at 90%")
	equal(low.Radius, 8.1, "radius 9 at 90%")
	equal(low.Seconds, ember.Seconds, "seconds unchanged")
	equal(low.TickSeconds, ember.TickSeconds, "tick unchanged")
	equal(ember.Power, 20, "the config is not changed")

	local echo = CoreRules.scaled(CATALOG.EchoCore, 110)
	equal(echo.Mana, 17, "mana 15 at 110% (16.5 rounds up)")
	equal(echo.Power, 22, "power 20 at 110%")

	local quake = CoreRules.scaled(CATALOG.QuakeCore, 104)
	equal(quake.DamageScale, 0.52, "damage scale 0.5 at 104%")
	equal(quake.Length, 14.6, "length 14 at 104%")
	equal(quake.Width, CATALOG.QuakeCore.Width, "width unchanged")

	local same = CoreRules.scaled(CATALOG.QuakeCore, 100)
	equal(same.DamageScale, 0.5, "100% keeps the numbers")
	equal(same.Length, 14, "100% keeps the numbers")
end)

test("P5-M3: power uses the quality; socketedCore finds the entry", function()
	equal(CoreRules.power("EmberCore", CATALOG, 110), 22, "110%")
	equal(CoreRules.power("EmberCore", CATALOG, nil), 20, "no quality is 100%")
	equal(CoreRules.power(nil, CATALOG, 110), 0, "empty socket")
	local cores = { { Id = "a", Type = "EchoCore", Quality = 93 }, { Id = "c", Type = "RemovedCore", Quality = 100 } }
	local core = CoreRules.socketedCore(cores, "a", CATALOG)
	equal(core and core.Quality, 93, "found")
	equal(CoreRules.socketedCore(cores, "c", CATALOG), nil, "unknown type")
	equal(CoreRules.socketedCore(cores, nil, CATALOG), nil, "empty")
end)

test("P5-M3: checkQuality reports bad settings", function()
	equal(#CoreRules.checkQuality({ MinQuality = 110, MaxQuality = 90, BaseQuality = 100 }), 1, "min above max")
	equal(#CoreRules.checkQuality({ MinQuality = 0, MaxQuality = 90.5, BaseQuality = 100 }), 2, "bad numbers")
end)

Harness.finish("CoreRules")
