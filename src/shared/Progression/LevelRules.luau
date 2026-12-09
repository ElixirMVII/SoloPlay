--!strict
--[[
	LevelRules (shared)
	Roblox path: ReplicatedStorage.Shared.Progression.LevelRules (ModuleScript)
	File:        src/shared/Progression/LevelRules.luau

	The maths of levels and EXP (GDD §6.1). Pure functions: the server uses them to change a
	profile, the client only to draw the EXP bar. Unit-tested with Lune.

	`exp` is always the EXP gathered towards the NEXT level (it starts at 0 after a level-up).
	At the max level, exp stays 0: extra EXP is not kept.
]]

local LevelRules = {}

export type Config = {
	MaxLevel: number,
	ExpToNext: { number },
	StatPointsPerLevel: number,
	ManaPerLevel: number,
}

-- EXP needed to finish `level`, or nil at the max level.
function LevelRules.expToNext(level: number, config: Config): number?
	if level >= config.MaxLevel then
		return nil
	end
	return config.ExpToNext[level]
end

-- Adds EXP. Returns (newLevel, newExp, levelsGained). Several levels at once are possible.
-- `amount` must be a whole number of at least 0 (the caller checks).
function LevelRules.addExp(level: number, exp: number, amount: number, config: Config): (number, number, number)
	local newLevel = math.clamp(level, 1, config.MaxLevel)
	local newExp = exp + amount
	local gained = 0
	while true do
		local need = LevelRules.expToNext(newLevel, config)
		if not need then
			newExp = 0 -- max level
			break
		end
		if newExp < need then
			break
		end
		newExp -= need
		newLevel += 1
		gained += 1
	end
	return newLevel, newExp, gained
end

-- Brings saved values back inside the rules (for example after ExpToNext was changed):
-- a level above the max becomes the max, and EXP beyond the next level is carried over.
function LevelRules.repair(level: number, exp: number, config: Config): (number, number)
	local newLevel, newExp = LevelRules.addExp(level, 0, math.max(exp, 0), config)
	return newLevel, newExp
end

-- All EXP earned since level 1 (used to work out how much was just gained).
function LevelRules.totalExp(level: number, exp: number, config: Config): number
	local total = exp
	for l = 1, math.min(level, config.MaxLevel) - 1 do
		total += config.ExpToNext[l]
	end
	return total
end

-- Max mana at `level`, from the level-1 value.
function LevelRules.maxMana(level: number, baseMana: number, config: Config): number
	return baseMana + (math.clamp(level, 1, config.MaxLevel) - 1) * config.ManaPerLevel
end

return LevelRules
