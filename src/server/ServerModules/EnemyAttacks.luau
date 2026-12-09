--!strict
--[[
	EnemyAttacks (server)
	Roblox path: ServerScriptService.ServerModules.EnemyAttacks (ModuleScript)
	File:        src/server/ServerModules/EnemyAttacks.luau

	Rules for enemies with several attacks (the D Rank boss, P3a-M3; GDD §8): which attack to
	use, whether a point is inside a round attack, and how far a charge may go. EnemyService
	shows the telegraph, deals the damage and moves the boss.
	Pure Luau (no Roblox objects), so tests/EnemyAttacks.spec.luau can test it with Lune.

	Shapes (all on the ground, in front of the enemy when it starts the telegraph):
	  "Box"     Width x Length area in front of the enemy
	  "Circle"  Radius around the enemy
	  "Line"    Width x Length strip from the enemy forwards; with Dash the enemy charges along
	            it when the hit happens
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

return table.freeze(EnemyAttacks)
