--!strict
--[[
	ClassRules (shared, pure logic: no Roblox services, so Lune can test it)
	Roblox path: ReplicatedStorage.Shared.Progression.ClassRules (ModuleScript)
	File:        src/shared/Progression/ClassRules.luau

	Classes (GDD §6.3, §17.9; P6-M1). ClassService runs these on the server; the client uses
	`displayName` and `rows` to draw the HUD and the Trainer screen.

	  local class, unlocked, problems = ClassRules.repair(ClassConfig.Classes, ClassConfig.Base,
	      profile.Class, profile.UnlockedClasses)
	  local check = ClassRules.checkChange(ClassConfig.Classes, profile.UnlockedClasses,
	      profile.Class, "Duelist")      --> "Ok" | "UnknownClass" | "Locked" | "Already"
]]

local ClassRules = {}

export type ClassDef = {
	DisplayName: string,
	Description: string,
	UnlockHint: string?,
	Passive: string?, -- P6-M3
	Skill2: string?, -- P6-M4
}

export type Classes = { [string]: ClassDef }

export type ChangeCheck = "Ok" | "UnknownClass" | "Locked" | "Already"
export type UnlockResult = "Unlocked" | "Already" | "UnknownClass"

-- One line of the Trainer screen.
export type Row = {
	Id: string,
	DisplayName: string,
	Description: string,
	UnlockHint: string?,
	Unlocked: boolean,
	Current: boolean,
}

-- P6-M3: the passive abilities the game knows. A class's Passive must be one of these.
ClassRules.PASSIVES = table.freeze({ Riposte = true })

-- The class's passive ability (P6-M3), or nil (no passive, or a class the config does not
-- know). `classId` may be anything: a player attribute that is not set yet is nil.
function ClassRules.passive(classes: Classes, classId: unknown): string?
	if type(classId) ~= "string" then
		return nil
	end
	local def = classes[classId]
	return if def then def.Passive else nil
end

-- P6-M4: the Skill 2 abilities the game knows. A class's Skill2 must be one of these.
ClassRules.SKILLS = table.freeze({ Lunge = true })

-- The class's Skill 2 (P6-M4), or nil (none, or a class the config does not know).
function ClassRules.skill2(classes: Classes, classId: unknown): string?
	if type(classId) ~= "string" then
		return nil
	end
	local def = classes[classId]
	return if def then def.Skill2 else nil
end

-- The class's display name, or the id itself for a class the config does not know.
function ClassRules.displayName(classes: Classes, classId: string): string
	local def = classes[classId]
	return if def then def.DisplayName else classId
end

-- A saved class and unlocked set, made valid for the current config. Returns the class to use
-- (the saved one if the config knows it and it is unlocked, else `base`), a new unlocked
-- table that always has `base` (ids the config does not know are kept, so a class removed
-- from the config and added back is still unlocked), and what was repaired (for the log).
function ClassRules.repair(
	classes: Classes,
	base: string,
	current: string,
	unlocked: { [string]: boolean }
): (string, { [string]: boolean }, { string })
	local problems: { string } = {}
	local fixed = table.clone(unlocked)
	if not fixed[base] then
		fixed[base] = true
		table.insert(problems, `base class {base} was not unlocked`)
	end
	local class = current
	if classes[class] == nil then
		table.insert(problems, `unknown class {class}`)
		class = base
	elseif not fixed[class] then
		table.insert(problems, `class {class} was not unlocked`)
		class = base
	end
	return class, fixed, problems
end

-- Whether a player whose class is `current` may change to `target`.
function ClassRules.checkChange(
	classes: Classes,
	unlocked: { [string]: boolean },
	current: string,
	target: string
): ChangeCheck
	if classes[target] == nil then
		return "UnknownClass"
	end
	if not unlocked[target] then
		return "Locked"
	end
	if target == current then
		return "Already"
	end
	return "Ok"
end

-- P6-M5: the profile flag set with the unlock on a class trial's first clear (RewardService).
-- It is saved in profiles, so never change the text. Main quest 4 waits for it (QuestConfig).
function ClassRules.trialFlag(classId: string): string
	return "ClassTrial:" .. classId
end

-- Unlocks `classId`. Returns what happened and, when it was "Unlocked", a new unlocked table
-- (the old one is not changed).
function ClassRules.unlock(
	classes: Classes,
	unlocked: { [string]: boolean },
	classId: string
): (UnlockResult, { [string]: boolean }?)
	if classes[classId] == nil then
		return "UnknownClass", nil
	end
	if unlocked[classId] then
		return "Already", nil
	end
	local updated = table.clone(unlocked)
	updated[classId] = true
	return "Unlocked", updated
end

-- The Trainer screen's lines, in `order`.
function ClassRules.rows(classes: Classes, order: { string }, unlocked: { [string]: boolean }, current: string): { Row }
	local rows: { Row } = {}
	for _, classId in order do
		local def = classes[classId]
		if def then
			table.insert(rows, {
				Id = classId,
				DisplayName = def.DisplayName,
				Description = def.Description,
				UnlockHint = def.UnlockHint,
				Unlocked = unlocked[classId] == true,
				Current = classId == current,
			})
		end
	end
	return rows
end

-- Mistakes in ClassConfig (empty when fine).
function ClassRules.checkConfig(classes: Classes, order: { string }, base: string): { string }
	local problems: { string } = {}
	if classes[base] == nil then
		table.insert(problems, `Base {base} is not in Classes`)
	end
	for classId, def in classes do
		if type(def.DisplayName) ~= "string" or def.DisplayName == "" then
			table.insert(problems, `Classes.{classId}: DisplayName is empty`)
		end
		if type(def.Description) ~= "string" or def.Description == "" then
			table.insert(problems, `Classes.{classId}: Description is empty`)
		end
		if classId ~= base and (type(def.UnlockHint) ~= "string" or def.UnlockHint == "") then
			table.insert(problems, `Classes.{classId}: a class that must be unlocked needs an UnlockHint`)
		end
		local passive = def.Passive
		if passive ~= nil and not (type(passive) == "string" and ClassRules.PASSIVES[passive]) then
			table.insert(problems, `Classes.{classId}: unknown Passive {tostring(passive)}`)
		end
		local skill2 = def.Skill2
		if skill2 ~= nil and not (type(skill2) == "string" and ClassRules.SKILLS[skill2]) then
			table.insert(problems, `Classes.{classId}: unknown Skill2 {tostring(skill2)}`)
		end
	end
	local listed: { [string]: boolean } = {}
	for _, classId in order do
		if listed[classId] then
			table.insert(problems, `Order: {classId} is listed twice`)
		elseif classes[classId] == nil then
			table.insert(problems, `Order: {classId} is not in Classes`)
		end
		listed[classId] = true
	end
	for classId in classes do
		if not listed[classId] then
			table.insert(problems, `Order: {classId} is missing`)
		end
	end
	return problems
end

return ClassRules
