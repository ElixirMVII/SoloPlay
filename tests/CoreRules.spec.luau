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

test("the real config is valid and has three Cores", function()
	local problems = CoreRules.checkConfig(CATALOG, CoreConfig.Order :: any)
	equal(#problems, 0, "problems: " .. table.concat(problems, "; "))
	equal(#CoreConfig.Order, 3, "three Cores")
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
end)

Harness.finish("CoreRules")
