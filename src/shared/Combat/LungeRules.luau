--!strict
--[[
	LungeRules (shared, pure logic: no Roblox services, so Lune can test it)
	Roblox path: ReplicatedStorage.Shared.Combat.LungeRules (ModuleScript)
	File:        src/shared/Combat/LungeRules.luau

	The Duelist's Skill 2, Lunge (GDD §17.9, P6-M4): a dash forward that hits every enemy in
	the line. CombatService works out, from a ray in the dash direction:
	  - how far the dash may go (Distance, cut short WallMargin before a wall), which is also
	    how much extra movement MovementService allows;
	  - how long the hit box is (the dash plus Reach, never through the wall).
	Numbers are in CombatConfig.Lunge.

	  local wall = workspace:Raycast(origin, flat * LungeRules.rayLength(config), params)
	  local dash = LungeRules.dashLength(config, wall and wall.Distance)
	  local hit = LungeRules.hitLength(config, dash, wall and wall.Distance)
]]

local LungeRules = {}

export type Config = {
	DisplayName: string,
	ManaCost: number,
	CooldownSeconds: number,
	Damage: number,
	Distance: number,
	DashSeconds: number,
	WallMargin: number,
	Width: number,
	Reach: number,
}

-- How far to look for a wall: the whole dash and the reach past it.
function LungeRules.rayLength(config: Config): number
	return config.Distance + config.Reach
end

-- How far the dash goes: the full distance, or up to WallMargin before a wall `wallDistance`
-- studs away (nil = no wall). Never less than 0.
function LungeRules.dashLength(config: Config, wallDistance: number?): number
	if wallDistance == nil then
		return config.Distance
	end
	return math.clamp(wallDistance - config.WallMargin, 0, config.Distance)
end

-- How long the hit box is, from the start: the dash plus Reach, but never past a wall.
function LungeRules.hitLength(config: Config, dashLength: number, wallDistance: number?): number
	local length = dashLength + config.Reach
	if wallDistance ~= nil then
		length = math.min(length, wallDistance)
	end
	return math.max(length, 0)
end

-- What is wrong with the config, if anything (shown as warnings at startup and in tests).
function LungeRules.checkConfig(config: Config): { string }
	local problems: { string } = {}
	local function positive(name: string, max: number)
		local value = (config :: any)[name]
		if type(value) ~= "number" or value ~= value or value <= 0 or value > max then
			table.insert(problems, `Lunge.{name} must be more than 0 and at most {max}`)
		end
	end
	positive("ManaCost", 1000)
	positive("CooldownSeconds", 120)
	positive("Damage", 10000)
	positive("Distance", 50)
	positive("DashSeconds", 2)
	positive("WallMargin", 10)
	positive("Width", 30)
	positive("Reach", 20)
	if type(config.DisplayName) ~= "string" or config.DisplayName == "" then
		table.insert(problems, "Lunge.DisplayName is empty")
	end
	return problems
end

return LungeRules
