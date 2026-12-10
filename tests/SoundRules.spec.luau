--!strict
-- Unit tests for src/shared/Ui/SoundRules.luau and the real SoundConfig.
-- Run: lune run tests/SoundRules.spec.luau

local Harness = require("./Harness")
local SoundRules = require("../src/shared/Ui/SoundRules")
local SoundConfig = require("../src/shared/Config/SoundConfig")
local AnimationConfig = require("../src/shared/Config/AnimationConfig")

local test, equal = Harness.test, Harness.equal

print("SoundRules")

test("isAssetId: whole numbers above 0 only", function()
	equal(SoundRules.isAssetId(1234567890), true, "an id")
	equal(SoundRules.isAssetId(0), false, "0 is no sound")
	equal(SoundRules.isAssetId(-5), false, "negative")
	equal(SoundRules.isAssetId(1.5), false, "a fraction")
	equal(SoundRules.isAssetId(0 / 0), false, "NaN")
	equal(SoundRules.isAssetId(math.huge), false, "infinity")
	equal(SoundRules.isAssetId("1234"), false, "a string")
end)

test("allow: the same sound waits MinGap, others do not", function()
	local gate: SoundRules.Gate = {}
	equal(SoundRules.allow(gate, "Hit", 1, 0.125), true, "first")
	equal(SoundRules.allow(gate, "Hit", 1.0625, 0.125), false, "too soon")
	equal(SoundRules.allow(gate, "Hurt", 1.0625, 0.125), true, "another sound")
	equal(SoundRules.allow(gate, "Hit", 1.125, 0.125), true, "after the gap")
	equal(SoundRules.allow(gate, "Hit", 1.1875, 0.125), false, "the gap counts from the last start")
end)

test("allow: a gap of 0 lets every start through", function()
	local gate: SoundRules.Gate = {}
	equal(SoundRules.allow(gate, "Hit", 2, 0), true)
	equal(SoundRules.allow(gate, "Hit", 2, 0), true)
end)

test("checkConfig: finds bad ids, volumes and gaps", function()
	local problems = SoundRules.checkConfig({
		Good = { Id = 0, Volume = 0.5 },
		Loud = { Id = 12, Volume = 11 },
		Fraction = { Id = 1.5, Volume = 0.5 },
		NoVolume = { Id = 0 },
		NotATable = 5,
	}, -1)
	equal(#problems, 5, table.concat(problems, "; "))
	equal(#SoundRules.checkConfig({ A = { Id = 7, Volume = 0 } }, 0), 0, "fine")
end)

test("the real SoundConfig is sensible", function()
	local problems = SoundRules.checkConfig(SoundConfig.Sounds :: any, SoundConfig.MinGapSeconds)
	equal(#problems, 0, table.concat(problems, "; "))
	equal(SoundConfig.MinGapSeconds < 0.35, true, "shorter than the fastest combo step")
	-- Every combat animation has a sound slot with the same name (CombatController plays both).
	for name in AnimationConfig.Player do
		equal(SoundConfig.Sounds[name] ~= nil, true, `a sound slot for {name}`)
	end
	for _, name in { "Hit", "Riposte", "Guarded", "Evaded", "Hurt", "Notice" } do
		equal(SoundConfig.Sounds[name] ~= nil, true, `a sound slot for {name}`)
	end
end)

Harness.finish("SoundRules")
