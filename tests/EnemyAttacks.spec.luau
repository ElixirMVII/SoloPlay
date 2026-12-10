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

test("a shot stops at the first wall, never shorter than the minimum (P4-M6)", function()
	equal(EnemyAttacks.shotLength(30, nil, 2), 30, "no wall")
	equal(EnemyAttacks.shotLength(30, 12.5, 2), 12.5, "wall at 12.5")
	equal(EnemyAttacks.shotLength(30, 45, 2), 30, "wall past the end")
	equal(EnemyAttacks.shotLength(30, 0.5, 2), 2, "wall right in front")
	equal(EnemyAttacks.shotLength(30, 0 / 0, 2), 30, "NaN distance is ignored")
end)

test("a bot steps sideways out of a strip, out of the nearer edge", function()
	local dx, dz = EnemyAttacks.sidestep("Box", 1, 0, 6, 6, 0, 2)
	equal(dx, 4, "from x=1 to x=5 (half width 3 + margin 2)")
	equal(dz, 0, "no step along the strip")
	local lx = EnemyAttacks.sidestep("Line", -2, 10, 6, 26, 0, 2)
	equal(lx, -3, "left edge is nearer")
	local cx = EnemyAttacks.sidestep("Box", 0, 0, 6, 6, 0, 2)
	equal(cx, 5, "from the middle: to the right")
	equal(EnemyAttacks.sidestep("Box", 6, 0, 6, 6, 0, 2), nil, "already outside (beside)")
	equal(EnemyAttacks.sidestep("Line", 0, 20, 6, 26, 0, 2), nil, "already outside (past the end)")
end)

test("a bot steps straight away from a circle's centre", function()
	local dx, dz = EnemyAttacks.sidestep("Circle", 3, 4, 0, 0, 10, 2)
	-- From distance 5 to distance 12: 7 more studs along (0.6, 0.8).
	equal(math.abs((dx :: number) - 4.2) < 1e-9, true, "dx")
	equal(math.abs((dz :: number) - 5.6) < 1e-9, true, "dz")
	local ox = EnemyAttacks.sidestep("Circle", 0, 0, 0, 0, 10, 2)
	equal(ox, 12, "from the centre: to the right")
	equal(EnemyAttacks.sidestep("Circle", 12, 0, 0, 0, 10, 2), nil, "already outside")
	equal(EnemyAttacks.sidestep("Circle", 0 / 0, 0, 0, 0, 10, 2), nil, "NaN: no step")
end)

test("AtTarget only belongs on a Circle (P6-M6)", function()
	local circle = attack("RiftCircle", 6, 26, 1)
	circle.Shape = "Circle"
	circle.Radius = 6
	circle.AtTarget = true
	local repel = attack("Repel", 0, 6, 1)
	repel.Shape = "Circle"
	repel.Radius = 7
	equal(EnemyAttacks.badAtTarget({ circle, repel }), nil, "the Rift Caster's attacks")
	equal(EnemyAttacks.badAtTarget(BOSS), nil, "no AtTarget at all")
	local wrong = attack("Strip", 0, 6, 1)
	wrong.AtTarget = true
	equal(EnemyAttacks.badAtTarget({ circle, wrong }), "Strip", "a Box with AtTarget")
end)

Harness.finish("EnemyAttacks")
