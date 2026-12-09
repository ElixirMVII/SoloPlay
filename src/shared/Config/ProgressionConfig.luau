--!strict
--[[
	ProgressionConfig (shared)
	Roblox path: ReplicatedStorage.Shared.Config.ProgressionConfig (ModuleScript)
	File:        src/shared/Config/ProgressionConfig.luau

	Levels and EXP (GDD §6.1). Starting values, to be tuned in playtests.
	The client reads these only to draw the EXP bar; the server decides all progress.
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

return table.freeze(ProgressionConfig)
