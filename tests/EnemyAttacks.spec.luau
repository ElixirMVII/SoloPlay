--!strict
-- Unit tests for src/server/ServerModules/EnemyAttacks.luau.
-- Run: lune run tests/EnemyAttacks.spec.luau

local Harness = require("./Harness")
local EnemyAttacks = require("../src/server/ServerModules/EnemyAttacks")

local test, equal = Harness.test, Harness.equal

local function attack(name: string, minRange: number, maxRange: number, weight: number): EnemyAttacks.Attack
	return {
		Name = name,
		Shape = "Box",
		Width = 6,
		Length = 6,
		MinRange = minRange,
		MaxRange = maxRange,
		Damage = 10,
		TelegraphSeconds = 1,
		RecoverSeconds = 1,
		Weight = weight,
	}
end

-- Same shape as the boss in EnemyConfig: two close attacks, one far.
local BOSS = {
	attack("Cleave", 0, 8, 2),
	attack("Slam", 0, 7, 1),
	attack("Charge", 8, 22, 1),
}

print("EnemyAttacks")

test("only attacks whose range fits are chosen", function()
	for _, roll in { 0, 0.3, 0.6, 0.99 } do
		local far = EnemyAttacks.choose(BOSS, 15, nil, roll)
		equal(far and far.Name, "Charge", "far, roll " .. roll)
	end
	local near = EnemyAttacks.choose(BOSS, 3, nil, 0)
	equal(near ~= nil and near.Name ~= "Charge", true, "near")
end)

test("the weight decides the chance", function()
	-- Cleave weight 2, Slam weight 1: rolls below 2/3 pick Cleave.
	equal((EnemyAttacks.choose(BOSS, 3, nil, 0) :: any).Name, "Cleave", "roll 0")
	equal((EnemyAttacks.choose(BOSS, 3, nil, 0.6) :: any).Name, "Cleave", "roll 0.6")
	equal((EnemyAttacks.choose(BOSS, 3, nil, 0.7) :: any).Name, "Slam", "roll 0.7")
	equal((EnemyAttacks.choose(BOSS, 3, nil, 0.999) :: any).Name, "Slam", "roll 0.999")
end)

test("the last attack is skipped when another one fits", function()
	for _, roll in { 0, 0.5, 0.99 } do
		equal((EnemyAttacks.choose(BOSS, 3, "Cleave", roll) :: any).Name, "Slam", "after Cleave")
		equal((EnemyAttacks.choose(BOSS, 3, "Slam", roll) :: any).Name, "Cleave", "after Slam")
	end
	-- Only Charge fits far away, so it may repeat.
	equal((EnemyAttacks.choose(BOSS, 15, "Charge", 0.5) :: any).Name, "Charge", "only one fits")
end)

test("nothing fits outside every range; zero weight never fits", function()
	equal(EnemyAttacks.choose(BOSS, 30, nil, 0.5), nil, "too far")
	equal(EnemyAttacks.choose({ attack("Off", 0, 10, 0) }, 5, nil, 0.5), nil, "weight 0")
	equal(EnemyAttacks.choose({}, 5, nil, 0.5), nil, "no attacks")
end)

test("strange rolls are clamped", function()
	equal((EnemyAttacks.choose(BOSS, 3, nil, -5) :: any).Name, "Cleave", "below 0")
	equal((EnemyAttacks.choose(BOSS, 3, nil, 5) :: any).Name, "Slam", "above 1")
end)

test("range coverage check", function()
	equal(EnemyAttacks.coversRange(BOSS, 22), true, "boss covers 0-22")
	equal(EnemyAttacks.coversRange(BOSS, 23), false, "not 23")
	equal(EnemyAttacks.coversRange({ attack("A", 0, 5, 1), attack("B", 6, 10, 1) }, 10), false, "gap 5-6")
end)

test("inside a round attack", function()
	equal(EnemyAttacks.inCircle(0, 0, 10, 6, 8), true, "on the edge")
	equal(EnemyAttacks.inCircle(0, 0, 10, 6, 8.1), false, "just outside")
	equal(EnemyAttacks.inCircle(5, 5, 2, 5, 5), true, "centre")
end)

test("a charge stops at the target and before walls", function()
	equal(EnemyAttacks.dashLength(26, 15, nil, 3), 15, "stops at the target")
	equal(EnemyAttacks.dashLength(26, 40, nil, 3), 26, "full length")
	equal(EnemyAttacks.dashLength(26, 40, 10, 3), 7, "before the wall")
	equal(EnemyAttacks.dashLength(26, 40, 2, 3), 0, "wall right in front")
end)

Harness.finish("EnemyAttacks")
