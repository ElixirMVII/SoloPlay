--!strict
--[[
	AnimationConfig (shared)
	Roblox path: ReplicatedStorage.Shared.Config.AnimationConfig (ModuleScript)
	File:        src/shared/Config/AnimationConfig.luau

	Animation asset ids for the player character's combat actions (GDD §7.6, §21).
	0 means "not uploaded yet": that action plays no animation and everything else still works.

	How to fill in an id (step by step in docs/ANIMATIONS.md):
	  1. Make the animation in Studio's Animation Editor on an R15 rig. Do not tick Loop.
	  2. Publish it with the Group that owns the experience as the creator (GDD §20.1).
	     Roblox only plays animations owned by the experience's owner.
	  3. Paste the number from the asset id here, e.g. Attack1 = 1234567890.
	Asset ids are public numbers, not secrets: they are safe to commit.
]]

local AnimationConfig = {}

-- Played on the player's own character. Roblox shows them to every other player.
AnimationConfig.Player = table.freeze({
	Attack1 = 0, -- combo hit 1
	Attack2 = 0, -- combo hit 2
	Attack3 = 0, -- combo hit 3 (finisher)
	Dodge = 0,
	SpinSlash = 0, -- Skill1
	Lunge = 0, -- Skill2 of the Duelist (P6-M4)
})

-- Seconds to blend from one animation to the next.
AnimationConfig.FadeSeconds = 0.08

return table.freeze(AnimationConfig)
