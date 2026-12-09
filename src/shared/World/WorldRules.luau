--!strict
--[[
	WorldRules
	Roblox path: ReplicatedStorage.Shared.World.WorldRules (ModuleScript)
	File:        src/shared/World/WorldRules.luau

	Areas of the overworld (GDD §5.1, P4-M1). WorldService reads the invisible boxes in
	Workspace.Overworld.Areas once and asks these rules where a player stands. Pure Luau (no
	Roblox objects), so tests/WorldRules.spec.luau can test it with Lune.

	  - An area is an axis-aligned box with a name for the HUD and a Safe flag. In a safe area
	    (the Hunter Hub) nobody fights: players cannot attack and enemies leave them alone.
	  - Where areas overlap, a safe one wins, then the smaller one, so a safe corner inside a
	    combat area stays safe.
	  - Positions with NaN are never inside anything.
]]

export type Area = {
	Name: string, -- shown on the HUD, for example "Hunter Hub"
	Safe: boolean,
	CenterX: number,
	CenterY: number,
	CenterZ: number,
	HalfX: number, -- half of the box's size on each axis
	HalfY: number,
	HalfZ: number,
}

local WorldRules = {}

function WorldRules.inside(area: Area, x: number, y: number, z: number): boolean
	return math.abs(x - area.CenterX) <= area.HalfX
		and math.abs(y - area.CenterY) <= area.HalfY
		and math.abs(z - area.CenterZ) <= area.HalfZ
end

local function volume(area: Area): number
	return area.HalfX * area.HalfY * area.HalfZ
end

-- The area at a position, or nil outside every area.
function WorldRules.areaAt(areas: { Area }, x: number, y: number, z: number): Area?
	local best: Area? = nil
	for _, area in areas do
		if WorldRules.inside(area, x, y, z) then
			local current = best
			if
				current == nil
				or (area.Safe and not current.Safe)
				or (area.Safe == current.Safe and volume(area) < volume(current))
			then
				best = area
			end
		end
	end
	return best
end

-- True if the position is in a safe area (no combat).
function WorldRules.isSafe(areas: { Area }, x: number, y: number, z: number): boolean
	local area = WorldRules.areaAt(areas, x, y, z)
	return area ~= nil and area.Safe
end

-- An area from a box's centre and full size; nil for a box with a strange size.
function WorldRules.fromBox(
	name: string,
	safe: boolean,
	cx: number,
	cy: number,
	cz: number,
	sx: number,
	sy: number,
	sz: number
): Area?
	if not (sx > 0 and sy > 0 and sz > 0) or sx == math.huge or sy == math.huge or sz == math.huge then
		return nil
	end
	if cx ~= cx or cy ~= cy or cz ~= cz then
		return nil
	end
	return {
		Name = name,
		Safe = safe,
		CenterX = cx,
		CenterY = cy,
		CenterZ = cz,
		HalfX = sx / 2,
		HalfY = sy / 2,
		HalfZ = sz / 2,
	}
end

return table.freeze(WorldRules)
