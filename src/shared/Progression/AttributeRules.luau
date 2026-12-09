--!strict
--[[
	AttributeRules (shared)
	Roblox path: ReplicatedStorage.Shared.Progression.AttributeRules (ModuleScript)
	File:        src/shared/Progression/AttributeRules.luau

	The maths of attributes (GDD §6.2, P2-M3). Pure functions, unit-tested with Lune.
	The server uses them to spend stat points and to apply the effects; the client only to
	show the numbers in the character screen and to predict the dodge cooldown.

	  STR  sword (basic attack) damage
	  VIT  max HP
	  AGI  dodge cooldown
	  INT  skill damage

	Values come from ProgressionConfig.Attributes.
]]

local AttributeRules = {}

export type Config = {
	Names: { string },
	SwordDamagePerSTR: number,
	MaxHealthPerVIT: number,
	DodgeCooldownPerAGI: number,
	MaxDodgeCooldownReduction: number,
	SkillDamagePerINT: number,
	MaxSpendPerRequest: number,
}

-- Why a spend was refused.
export type SpendProblem = "UnknownAttribute" | "BadAmount" | "NotEnoughPoints"

function AttributeRules.isName(name: unknown, config: Config): boolean
	if type(name) ~= "string" then
		return false
	end
	return table.find(config.Names, name) ~= nil
end

-- Checks a spend of `amount` points on `name`. Returns (newValue, pointsLeft) if allowed, or
-- (nil, nil, problem). Does not change anything: the caller writes the result.
function AttributeRules.spend(
	current: number,
	statPoints: number,
	name: unknown,
	amount: unknown,
	config: Config
): (number?, number?, SpendProblem?)
	if not AttributeRules.isName(name, config) then
		return nil, nil, "UnknownAttribute"
	end
	if
		type(amount) ~= "number"
		or amount ~= amount
		or amount % 1 ~= 0
		or amount < 1
		or amount > config.MaxSpendPerRequest
	then
		return nil, nil, "BadAmount"
	end
	if amount > statPoints then
		return nil, nil, "NotEnoughPoints"
	end
	return current + amount, statPoints - amount, nil
end

-- A whole-number damage after a percentage bonus (rounded to the nearest whole number).
local function scaled(base: number, points: number, perPoint: number): number
	if base <= 0 then
		return 0
	end
	return math.floor(base * (1 + math.max(points, 0) * perPoint) + 0.5)
end

-- STR: sword damage for one hit whose base damage is `base`.
function AttributeRules.swordDamage(base: number, str: number, config: Config): number
	return scaled(base, str, config.SwordDamagePerSTR)
end

-- INT: skill damage for a skill whose base damage is `base`.
function AttributeRules.skillDamage(base: number, int: number, config: Config): number
	return scaled(base, int, config.SkillDamagePerINT)
end

-- VIT: max HP.
function AttributeRules.maxHealth(base: number, vit: number, config: Config): number
	return base + math.max(vit, 0) * config.MaxHealthPerVIT
end

-- AGI: how much shorter the dodge cooldown is (0.1 = 10% shorter), capped.
function AttributeRules.dodgeReduction(agi: number, config: Config): number
	return math.min(math.max(agi, 0) * config.DodgeCooldownPerAGI, config.MaxDodgeCooldownReduction)
end

-- AGI: the dodge cooldown in seconds.
function AttributeRules.dodgeCooldown(base: number, agi: number, config: Config): number
	return base * (1 - AttributeRules.dodgeReduction(agi, config))
end

-- Checks saved points against the level: spent + unspent must equal `total` (every point the
-- level gives). Too few unspent points are topped up; if more were spent than the level allows
-- (for example after a config change), every point is given back. Returns
-- (attributes, statPoints, nil) when nothing was wrong, or the fixed values and what was fixed.
function AttributeRules.repairPoints(
	attributes: { [string]: number },
	statPoints: number,
	total: number,
	config: Config
): ({ [string]: number }, number, ("StatPoints" | "Reset")?)
	local fixed: { [string]: number } = {}
	local spent = 0
	for _, name in config.Names do
		local value = attributes[name] or 0
		fixed[name] = value
		spent += value
	end
	if spent + statPoints == total then
		return fixed, statPoints, nil
	end
	if spent <= total then
		return fixed, total - spent, "StatPoints"
	end
	for _, name in config.Names do
		fixed[name] = 0
	end
	return fixed, total, "Reset"
end

-- One line describing what the points in `name` do, for the character screen.
function AttributeRules.describe(name: string, points: number, config: Config): string
	if name == "STR" then
		return string.format("Sword damage +%d%%", math.floor(points * config.SwordDamagePerSTR * 100 + 0.5))
	elseif name == "VIT" then
		return string.format("Max HP +%d", math.floor(points * config.MaxHealthPerVIT + 0.5))
	elseif name == "AGI" then
		local reduction = AttributeRules.dodgeReduction(points, config)
		local text = string.format("Dodge cooldown -%d%%", math.floor(reduction * 100 + 0.5))
		if reduction >= config.MaxDodgeCooldownReduction then
			text ..= " (max)"
		end
		return text
	elseif name == "INT" then
		return string.format("Skill damage +%d%%", math.floor(points * config.SkillDamagePerINT * 100 + 0.5))
	end
	return ""
end

return table.freeze(AttributeRules)
