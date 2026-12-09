--!strict
--[[
	ProgressionConfig (shared)
	Roblox path: ReplicatedStorage.Shared.Config.ProgressionConfig (ModuleScript)
	File:        src/shared/Config/ProgressionConfig.luau

	Levels, EXP (GDD §6.1) and attributes (GDD §6.2). Starting values, to be tuned in playtests.
	The client reads these only for the HUD; the server decides all progress and effects.
	How much EXP each enemy gives is in EnemyConfig (ExpReward).
]]

local ProgressionConfig = {}

ProgressionConfig.MaxLevel = 10

-- EXP needed to go up one level: ExpToNext[1] is level 1 → 2, ExpToNext[9] is 9 → 10.
-- Total 1 → 10: 4,170 EXP (about 105 grunts at 40 EXP each).
ProgressionConfig.ExpToNext = table.freeze({ 100, 150, 220, 300, 400, 520, 660, 820, 1000 })

-- Stat points given at each level-up (spent on attributes in P2-M3).
ProgressionConfig.StatPointsPerLevel = 3

-- Max mana grows with level (GDD §6.2): CombatConfig.Mana.Max at level 1, plus this per level.
ProgressionConfig.ManaPerLevel = 5

-- Attributes (GDD §6.2, P2-M3). Players spend stat points on them; the server applies the
-- effects. With 3 points per level a level-10 character has 27 points in total.
ProgressionConfig.Attributes = table.freeze({
	-- Order shown in the character screen. Must match ProfileSchema.ATTRIBUTE_NAMES.
	Names = table.freeze({ "STR", "VIT", "AGI", "INT" }),
	-- STR: sword (basic attack) damage +3% per point. Damage is rounded to whole numbers.
	SwordDamagePerSTR = 0.03,
	-- VIT: max HP +5 per point (CombatConfig.PlayerHealth.Max at 0 VIT).
	MaxHealthPerVIT = 5,
	-- AGI: dodge cooldown -2% per point, at most -25% (reached at 13 points).
	DodgeCooldownPerAGI = 0.02,
	MaxDodgeCooldownReduction = 0.25,
	-- INT: skill damage +3% per point.
	SkillDamagePerINT = 0.03,
	-- Server only: most points one request may spend.
	MaxSpendPerRequest = 10,
})

-- Power (GDD §6.4, §29, P2-M5): one number the server calculates. Gates need a minimum Power
-- (D 100, C 250 to start). A new character must already have the D minimum: Base does that.
--   Power = Base + PerLevel × (level − 1) + PerAttributePoint × spent points
--           + PerAttack × weapon Attack + PerDefense × armor Defense
--           + the socketed Monster Core's Power (P4-M4, CoreConfig)
-- Skills join the formula when there are more of them (Phase 6).
ProgressionConfig.Power = table.freeze({
	Base = 100,
	PerLevel = 20,
	PerAttributePoint = 5,
	PerAttack = 5,
	PerDefense = 5,
})

return table.freeze(ProgressionConfig)
