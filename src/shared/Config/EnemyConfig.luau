--!strict
--[[
	EnemyConfig
	Roblox path: ReplicatedStorage.Shared.Config.EnemyConfig (ModuleScript)
	File:        src/shared/Config/EnemyConfig.luau

	Enemy definitions (GDD §8). The key is the EnemyType attribute on spawn markers in
	Workspace.TestArena.EnemySpawns.
	M3: TrainingDummy. M5 adds the first real enemy (Grunt).
]]

local EnemyConfig = {}

EnemyConfig.TrainingDummy = table.freeze({
	DisplayName = "Training Dummy",
	MaxHealth = 300,
	-- After its health reaches 0, the dummy comes back with full health after this long.
	ResetSeconds = 3,
	Color = Color3.fromRGB(196, 160, 110),
	DefeatedColor = Color3.fromRGB(90, 90, 90),
})

return table.freeze(EnemyConfig)
