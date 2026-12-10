--!strict
--[[
	BossPhases
	Roblox path: ServerScriptService.ServerModules.BossPhases (ModuleScript)
	File:        src/server/ServerModules/BossPhases.luau

	P6-M8: a boss's second phase (GDD §8, §17.9: the C boss gets faster below half health and
	gains one new attack). Pure rules: EnemyService keeps the phase of each boss and calls
	these; tests/BossPhases.spec.luau checks them.

	An EnemyConfig boss entry may have Phase2:
	  HealthFraction       the boss enters phase 2 once its health is at or below this share of
	                       its max health (0 < x < 1); it never goes back to phase 1
	  WalkSpeedMultiplier  it walks this much faster (at least 1), but never above the cap
	                       (DungeonConfig.MaxEnemyWalkSpeed) unless it already walked faster
	  RecoverMultiplier    its pauses after an attack get this much shorter (0 < x <= 1);
	                       telegraphs keep their length, so every attack stays as readable
	  Attacks              attacks it can also use in phase 2 (EnemyAttacks.Attack shape),
	                       with names that differ from its phase 1 attacks
]]

local BossPhases = {}

export type Attack = {
	Name: string,
	MinRange: number,
	MaxRange: number,
	[string]: any,
}

export type Phase2 = {
	HealthFraction: number,
	WalkSpeedMultiplier: number,
	RecoverMultiplier: number,
	Attacks: { Attack },
}

local function isNumber(value: unknown): boolean
	return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

-- True when a boss still in phase 1 has dropped to the phase 2 health.
function BossPhases.shouldEnter(phase: number, health: number, maxHealth: number, phase2: Phase2): boolean
	if phase ~= 1 or not isNumber(health) or not isNumber(maxHealth) or maxHealth <= 0 then
		return false
	end
	return health > 0 and health <= maxHealth * phase2.HealthFraction
end

-- The attacks the boss chooses from in `phase`: its own, plus phase 2's from phase 2 on.
function BossPhases.attacks(base: { Attack }, phase2: Phase2?, phase: number): { Attack }
	if phase < 2 or phase2 == nil then
		return base
	end
	local all = table.clone(base)
	for _, attack in phase2.Attacks do
		table.insert(all, attack)
	end
	return all
end

-- Walk speed in phase 2: faster, but never above `cap` unless it already walked faster.
function BossPhases.walkSpeed(current: number, multiplier: number, cap: number): number
	return math.min(current * multiplier, math.max(current, cap))
end

-- The pause after an attack in `phase`.
function BossPhases.recoverSeconds(seconds: number, phase: number, phase2: Phase2?): number
	if phase < 2 or phase2 == nil then
		return seconds
	end
	return seconds * phase2.RecoverMultiplier
end

-- What is wrong with a Phase2 config, or nil when it is fine. `base` is the boss's phase 1
-- attacks (a phase 2 attack with the same name would break "do not repeat the last attack").
function BossPhases.checkConfig(phase2: unknown, base: { Attack }): string?
	if type(phase2) ~= "table" then
		return "Phase2 is not a table"
	end
	local config = phase2 :: { [string]: unknown }
	local fraction = config.HealthFraction
	if not isNumber(fraction) or (fraction :: number) <= 0 or (fraction :: number) >= 1 then
		return "HealthFraction must be between 0 and 1"
	end
	local walk = config.WalkSpeedMultiplier
	if not isNumber(walk) or (walk :: number) < 1 or (walk :: number) > 3 then
		return "WalkSpeedMultiplier must be from 1 to 3"
	end
	local recover = config.RecoverMultiplier
	if not isNumber(recover) or (recover :: number) <= 0 or (recover :: number) > 1 then
		return "RecoverMultiplier must be above 0 and at most 1"
	end
	local attacks = config.Attacks
	if type(attacks) ~= "table" or #(attacks :: { unknown }) == 0 then
		return "Attacks must list at least one attack"
	end
	local names: { [string]: boolean } = {}
	for _, attack in base do
		names[attack.Name] = true
	end
	for index, attack in attacks :: { unknown } do
		if type(attack) ~= "table" or type((attack :: { [string]: unknown }).Name) ~= "string" then
			return `attack {index} has no Name`
		end
		local name = (attack :: { [string]: unknown }).Name :: string
		if names[name] then
			return `attack {name} is listed twice`
		end
		names[name] = true
	end
	return nil
end

return table.freeze(BossPhases)
