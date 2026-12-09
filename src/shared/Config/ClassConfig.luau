--!strict
--[[
	ClassConfig (shared)
	Roblox path: ReplicatedStorage.Shared.Config.ClassConfig (ModuleScript)
	File:        src/shared/Config/ClassConfig.luau

	Classes (GDD §6.3, §17.9; P6-M1). Every player starts as the Base class and can always go
	back to it; other classes are unlocked once (P6-M5: the Duelist, by the class trial) and
	then chosen for free at the Trainer in the Hunter Hub (ClassService). The client reads this
	to show names on the HUD and the Trainer screen; the server decides every change. Every
	name and number is a placeholder to tune in playtests.

	  Base          the class every player starts as (must equal ProfileSchema.STARTING_CLASS)
	  Classes       class id → DisplayName, Description (one line for the Trainer screen) and
	                UnlockHint (shown while it is locked)
	  Order         the order the Trainer screen lists the classes in (every class once)
	  TrainerRange  how close (studs) to the Trainer a player must stand to change class or
	                reset attribute points; a bit more than the prompt's reach

	tests/ClassRules.spec.luau checks this file.
]]

export type ClassDef = {
	DisplayName: string,
	Description: string,
	UnlockHint: string?,
}

local ClassConfig = {}

ClassConfig.Base = "Hunter"

ClassConfig.Classes = table.freeze({
	Hunter = table.freeze({
		DisplayName = "Hunter",
		Description = "Sword, 3-hit combo, dodge and Spin Slash: every Hunter starts here.",
	}),
	-- P6-M3 adds Riposte, P6-M4 adds Lunge; until then the Duelist plays like the Hunter.
	Duelist = table.freeze({
		DisplayName = "Duelist",
		Description = "Riposte: dodge an attack to make your next sword hit stronger. Skill 2: Lunge.",
		UnlockHint = "Unlocked by the Class Trial (main quest 4).",
	}),
} :: { [string]: ClassDef })

ClassConfig.Order = table.freeze({ "Hunter", "Duelist" })

ClassConfig.TrainerRange = 16

return table.freeze(ClassConfig)
