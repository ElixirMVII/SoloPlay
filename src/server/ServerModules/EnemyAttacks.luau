--!strict
--[[
	EnemyAttacks (server)
	Roblox path: ServerScriptService.ServerModules.EnemyAttacks (ModuleScript)
	File:        src/server/ServerModules/EnemyAttacks.luau

	Rules for enemies with several attacks (the D Rank boss, P3a-M3; GDD §8): which attack to
	use, whether a point is inside a round attack, and how far a charge may go. EnemyService
	shows the telegraph, deals the damage and moves the boss.
	P3c-M2: sidestep() tells a bot companion how to step out of a telegraphed area.
	P6-M6: a Circle with AtTarget is centred on the target (the Rift Caster's ground circles),
	not on the enemy; badAtTarget() checks the config.
	Pure Luau (no Roblox objects), so tests/EnemyAttacks.spec.luau can test it with Lune.

	Shapes (all on the ground, in front of the enemy when it starts the telegraph):
	  "Box"     Width x Length area in front of the enemy
	  "Circle"  Radius around the enemy; with AtTarget (P6-M6) around where the target stood
	            when the telegraph started
	  "Line"    Width x Length strip from the enemy forwards; with Dash the enemy charges along
	            it when the hit happens; with Shot (P4-M6) it is a ranged shot that stops at the
	            first wall (shotLength) and flashes along the strip when it hits
]]

export type Shape = "Box" | "Circle" | "Line"

export type Attack = {
	Name: string,
	Shape: Shape,
	Width: number?, -- Box, Line
	Length: number?, -- Box, Line
	Radius: number?, -- Circle
	MinRange: number, -- used when the target is at least this far...
	MaxRange: number, -- ...and at most this far
	Damage: number,
	TelegraphSeconds: number,
	RecoverSeconds: number,
	Weight: number, -- relative chance among the attacks that fit
	Dash: boolean?, -- Line only: the enemy charges to the end of the strip
	Shot: boolean?, -- Line only (P4-M6): a ranged shot; walls cut the strip short
	AtTarget: boolean?, -- Circle only (P6-M6): centred on the target, not on the enemy
}

local EnemyAttacks = {}

-- Picks an attack for a target `distance` away: one whose range fits, not the same as `last`
-- when another one fits too (so a boss mixes its attacks), chosen by Weight with `roll`
-- (a number from 0 to just under 1; math.random() in the game). nil if nothing fits.
function EnemyAttacks.choose(attacks: { Attack }, distance: number, last: string?, roll: number): Attack?
	local fits: { Attack } = {}
	for _, attack in attacks do
		if distance >= attack.MinRange and distance <= attack.MaxRange and attack.Weight > 0 then
			table.insert(fits, attack)
		end
	end
	if #fits > 1 and last ~= nil then
		local others = {}
		for _, attack in fits do
			if attack.Name ~= last then
				table.insert(others, attack)
			end
		end
		if #others > 0 then
			fits = others
		end
	end
	if #fits == 0 then
		return nil
	end

	local total = 0
	for _, attack in fits do
		total += attack.Weight
	end
	local pick = math.clamp(roll, 0, 1) * total
	for _, attack in fits do
		pick -= attack.Weight
		if pick < 0 then
			return attack
		end
	end
	return fits[#fits]
end

-- True if every distance from 0 to `attackRange` has at least one attack (a config check:
-- the brain starts an attack anywhere inside attackRange).
function EnemyAttacks.coversRange(attacks: { Attack }, attackRange: number): boolean
	local step = 0.25
	local distance = 0
	while distance <= attackRange do
		local found = false
		for _, attack in attacks do
			if distance >= attack.MinRange and distance <= attack.MaxRange and attack.Weight > 0 then
				found = true
				break
			end
		end
		if not found then
			return false
		end
		distance += step
	end
	return true
end

-- P6-M6: the name of the first attack that has AtTarget but is not a Circle (a config
-- mistake, warned at startup), or nil if there is none.
function EnemyAttacks.badAtTarget(attacks: { Attack }): string?
	for _, attack in attacks do
		if attack.AtTarget and attack.Shape ~= "Circle" then
			return attack.Name
		end
	end
	return nil
end

-- True if a point (x, z) is within `radius` of (centreX, centreZ) on the ground.
function EnemyAttacks.inCircle(centreX: number, centreZ: number, radius: number, x: number, z: number): boolean
	local dx, dz = x - centreX, z - centreZ
	return dx * dx + dz * dz <= radius * radius
end

-- How far a charge goes: its full length, but never past the target (where it stops) and
-- never into a wall (`wallDistance` is how far the first wall is, nil if none; the enemy
-- stops `margin` before it).
function EnemyAttacks.dashLength(length: number, targetDistance: number, wallDistance: number?, margin: number): number
	local limit = math.min(length, targetDistance)
	if wallDistance then
		limit = math.min(limit, wallDistance - margin)
	end
	return math.max(0, limit)
end

-- How long a shot's strip is (P4-M6): its full length, or up to the first wall
-- (`wallDistance`, nil if none), but never shorter than `minimum` (a wall right in front still
-- shows a small red area, so the player sees the shot coming).
function EnemyAttacks.shotLength(length: number, wallDistance: number?, minimum: number): number
	local limit = length
	if wallDistance and wallDistance == wallDistance then
		limit = math.min(limit, wallDistance)
	end
	return math.max(minimum, limit)
end

-- How a bot steps out of a telegraphed area (P3c-M2). The point (x, z) is in the area's own
-- space: x to the right, z along its length, (0, 0) at the centre of a strip or circle.
-- "Box" and "Line" strips (width x length): step sideways, out of the nearer long edge.
-- "Circle" (radius): step straight away from the centre.
-- Returns the step (dx, dz) in the same space, ending `margin` outside the area, or nil if
-- the point is already at least `margin` outside it.
function EnemyAttacks.sidestep(
	shape: Shape,
	x: number,
	z: number,
	width: number,
	length: number,
	radius: number,
	margin: number
): (number?, number?)
	if x ~= x or z ~= z then
		return nil, nil
	end
	if shape == "Circle" then
		local distance = math.sqrt(x * x + z * z)
		local reach = radius + margin
		if distance >= reach then
			return nil, nil
		end
		if distance < 1e-3 then
			-- Right on the centre: any way out works; step to the right.
			return reach, 0
		end
		local scale = (reach - distance) / distance
		return x * scale, z * scale
	end
	local halfWidth, halfLength = width / 2, length / 2
	if math.abs(x) >= halfWidth + margin or math.abs(z) >= halfLength + margin then
		return nil, nil
	end
	local side = if x >= 0 then 1 else -1
	return side * (halfWidth + margin - math.abs(x)), 0
end

return table.freeze(EnemyAttacks)
