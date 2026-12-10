--!strict
-- Unit tests for src/server/ServerModules/BossPhases.luau (P6-M8: the C boss's second phase).
-- Run: lune run tests/BossPhases.spec.luau

local Harness = require("./Harness")
local BossPhases = require("../src/server/ServerModules/BossPhases")
local EnemyAttacks = require("../src/server/ServerModules/EnemyAttacks")
local DungeonConfig = require("../src/shared/Config/DungeonConfig")

local test, equal = Harness.test, Harness.equal

-- Same shape and numbers as the Rift Tyrant in EnemyConfig (EnemyConfig cannot be loaded
-- here: it uses Roblox types).
local BASE: { any } = {
	{ Name = "Crush", Shape = "Box", MinRange = 0, MaxRange = 9, Weight = 2 },
	{ Name = "Quake", Shape = "Circle", MinRange = 0, MaxRange = 7, Weight = 1 },
	{ Name = "Rampage", Shape = "Line", MinRange = 9, MaxRange = 24, Weight = 1, Dash = true },
}
local PHASE2: BossPhases.Phase2 = {
	HealthFraction = 0.5,
	WalkSpeedMultiplier = 1.25,
	RecoverMultiplier = 0.7,
	Attacks = {
		{ Name = "RiftBurst", Shape = "Circle", AtTarget = true, MinRange = 10, MaxRange = 24, Weight = 2 },
	},
}

print("BossPhases")

test("phase 2 starts at or below half health, once", function()
	equal(BossPhases.shouldEnter(1, 1000, 1000, PHASE2), false, "full health")
	equal(BossPhases.shouldEnter(1, 501, 1000, PHASE2), false, "just above half")
	equal(BossPhases.shouldEnter(1, 500, 1000, PHASE2), true, "exactly half")
	equal(BossPhases.shouldEnter(1, 120, 1000, PHASE2), true, "well below (one big hit)")
	equal(BossPhases.shouldEnter(2, 120, 1000, PHASE2), false, "already in phase 2")
	equal(BossPhases.shouldEnter(1, 0, 1000, PHASE2), false, "defeated: no phase change")
end)

test("scaled bosses use their own max health; bad numbers never change the phase", function()
	-- P3b-M4: a party run raises MaxHealth; half of that counts.
	equal(BossPhases.shouldEnter(1, 960, 1920, PHASE2), true, "half of a scaled boss")
	equal(BossPhases.shouldEnter(1, 961, 1920, PHASE2), false, "above half of a scaled boss")
	local nan = 0 / 0
	equal(BossPhases.shouldEnter(1, nan, 1000, PHASE2), false, "NaN health")
	equal(BossPhases.shouldEnter(1, 100, 0, PHASE2), false, "no max health")
	equal(BossPhases.shouldEnter(1, 100, math.huge, PHASE2), false, "infinite max health")
end)

test("phase 2 adds its attacks to the boss's own", function()
	equal(BossPhases.attacks(BASE, PHASE2, 1), BASE, "phase 1: the same list")
	equal(BossPhases.attacks(BASE, nil, 2), BASE, "no Phase2: the same list")
	local all = BossPhases.attacks(BASE, PHASE2, 2)
	equal(#all, 4, "four attacks")
	equal(all[4].Name, "RiftBurst", "the new attack last")
	equal(#BASE, 3, "the config list is not changed")
	-- Every distance still has an attack, and the new one is used at its ranges.
	equal(EnemyAttacks.coversRange(all :: any, 24), true, "covers 0-24")
	local picked = EnemyAttacks.choose(all :: any, 15, "Rampage", 0.99)
	equal(picked and picked.Name, "RiftBurst", "at 15 studs, after a Rampage")
end)

test("phase 2 walks faster, but a player can still walk away", function()
	equal(BossPhases.walkSpeed(10, 1.25, DungeonConfig.MaxEnemyWalkSpeed), 12.5, "10 -> 12.5")
	-- A Frenzy boss (12) would reach 15; the cap keeps it at 15.
	equal(BossPhases.walkSpeed(12, 1.5, DungeonConfig.MaxEnemyWalkSpeed), 15, "capped at 15")
	-- Never slower than before, even if it already walked faster than the cap.
	equal(BossPhases.walkSpeed(16, 1.25, 15), 16, "not slowed down")
	equal(DungeonConfig.MaxEnemyWalkSpeed < 16, true, "the cap is below a player's walk speed")
end)

test("phase 2 rests less after an attack; telegraphs are not changed here", function()
	equal(BossPhases.recoverSeconds(2, 1, PHASE2), 2, "phase 1")
	equal(math.abs(BossPhases.recoverSeconds(2, 2, PHASE2) - 1.4) < 1e-9, true, "phase 2: 70%")
	equal(BossPhases.recoverSeconds(2, 2, nil), 2, "no Phase2")
end)

test("checkConfig accepts the boss's config and finds mistakes", function()
	equal(BossPhases.checkConfig(PHASE2, BASE :: any), nil, "the real numbers")
	local function with(field: string, value: any): any
		local copy = table.clone(PHASE2 :: any)
		copy[field] = value
		return copy
	end
	equal(BossPhases.checkConfig("no", BASE :: any) ~= nil, true, "not a table")
	equal(BossPhases.checkConfig(with("HealthFraction", 1), BASE :: any) ~= nil, true, "fraction 1")
	equal(BossPhases.checkConfig(with("HealthFraction", 0), BASE :: any) ~= nil, true, "fraction 0")
	equal(BossPhases.checkConfig(with("WalkSpeedMultiplier", 0.8), BASE :: any) ~= nil, true, "slower")
	equal(BossPhases.checkConfig(with("RecoverMultiplier", 1.5), BASE :: any) ~= nil, true, "longer rests")
	equal(BossPhases.checkConfig(with("RecoverMultiplier", 0), BASE :: any) ~= nil, true, "no rests")
	equal(BossPhases.checkConfig(with("Attacks", {}), BASE :: any) ~= nil, true, "no new attack")
	local twice = with("Attacks", { { Name = "Crush", MinRange = 0, MaxRange = 9 } })
	equal(BossPhases.checkConfig(twice, BASE :: any) ~= nil, true, "a name used in phase 1")
	equal(BossPhases.checkConfig(with("HealthFraction", 0 / 0), BASE :: any) ~= nil, true, "NaN")
end)

Harness.finish("BossPhases")
