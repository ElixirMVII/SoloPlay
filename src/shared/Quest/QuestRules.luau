--!strict
--[[
	QuestRules
	Roblox path: ReplicatedStorage.Shared.Quest.QuestRules (ModuleScript)
	File:        src/shared/Quest/QuestRules.luau

	Main quest progress (GDD §29, P4-M7). Pure Luau (no Roblox objects), so
	tests/QuestRules.spec.luau can test it with Lune.

	QuestService (server) calls advance() whenever something a step depends on may have
	changed. advance() walks the quests in order and returns:
	  NewFlags   profile flags to set: steps met for the first time ("QuestStep:<Id>") and quests
	             finished ("QuestDone:<Id>")
	  Completed  quests finished just now, in order: the server gives each one's reward once,
	             in the same step as it sets the "QuestDone" flag
	  Current    the first quest that is not done (nil when all are done) and Step, the index
	             of its first step that is not done (0 when all are done)
	A quest already marked done is never completed again, so its reward cannot be given twice.

	The client uses find() and the text helpers to show the tracker, and log() (P7-M4) for the
	quest log screen.
]]

local QuestRules = {}

export type Step = {
	Id: string,
	Text: string,
	Kind: string,
	Flag: string?,
	Rank: string?,
	Level: number?, -- P6-M5
}

export type Reward = {
	Exp: number,
	Materials: { [string]: number }?,
}

export type Quest = {
	Id: string,
	Title: string,
	Steps: { Step },
	Reward: Reward,
}

-- What the server knows about the player.
export type Facts = {
	Flags: { [string]: boolean }, -- the profile's one-time flags (never changed by advance)
	CoreSocketed: boolean,
	RankIndex: number, -- position of the player's Hunter rank in RankConfig.Hunter (1 = first)
	RankIndexOf: { [string]: number }, -- Hunter rank id → position
	Level: number, -- P6-M5: the player's level
}

export type Result = {
	NewFlags: { string },
	Completed: { string },
	Current: string?,
	Step: number,
}

-- P7-M4: one quest or step on the quest log screen.
export type LogState = "Done" | "Now" | "Later"
export type LogStep = { Text: string, State: LogState }
export type LogEntry = { Id: string, Title: string, State: LogState, Steps: { LogStep }, Reward: Reward }

local KINDS = { Flag = true, CoreSocketed = true, RankAtLeast = true, ClearedGate = true, LevelAtLeast = true }

function QuestRules.stepFlag(stepId: string): string
	return "QuestStep:" .. stepId
end

function QuestRules.doneFlag(questId: string): string
	return "QuestDone:" .. questId
end

-- Set when the player clears a run of a Gate of `gateRank` (QuestService, on RunCleared).
function QuestRules.clearedFlag(gateRank: string): string
	return "ClearedGate:" .. gateRank
end

-- True if the step's condition holds right now.
function QuestRules.isMet(step: Step, facts: Facts): boolean
	local kind = step.Kind
	if kind == "Flag" then
		return step.Flag ~= nil and facts.Flags[step.Flag] == true
	elseif kind == "CoreSocketed" then
		return facts.CoreSocketed == true
	elseif kind == "RankAtLeast" then
		local needed = if step.Rank then facts.RankIndexOf[step.Rank] else nil
		return needed ~= nil and facts.RankIndex >= needed
	elseif kind == "ClearedGate" then
		return step.Rank ~= nil and facts.Flags[QuestRules.clearedFlag(step.Rank)] == true
	elseif kind == "LevelAtLeast" then
		-- P6-M5. Written so that a missing level is not met.
		return step.Level ~= nil and (facts.Level or 0) >= step.Level
	end
	return false
end

-- See the header. Never changes `facts`.
function QuestRules.advance(quests: { Quest }, facts: Facts): Result
	local set: { [string]: boolean } = {}
	local result: Result = { NewFlags = {}, Completed = {}, Current = nil, Step = 0 }
	local function has(flag: string): boolean
		return facts.Flags[flag] == true or set[flag] == true
	end
	local function add(flag: string)
		if not has(flag) then
			set[flag] = true
			table.insert(result.NewFlags, flag)
		end
	end

	for _, quest in quests do
		if has(QuestRules.doneFlag(quest.Id)) then
			continue
		end
		for index, step in quest.Steps do
			local flag = QuestRules.stepFlag(step.Id)
			if not has(flag) then
				if not QuestRules.isMet(step, facts) then
					result.Current = quest.Id
					result.Step = index
					return result
				end
				add(flag)
			end
		end
		add(QuestRules.doneFlag(quest.Id))
		table.insert(result.Completed, quest.Id)
	end
	return result
end

-- The quest with this id, or nil.
function QuestRules.find(quests: { Quest }, questId: unknown): Quest?
	for _, quest in quests do
		if quest.Id == questId then
			return quest
		end
	end
	return nil
end

-- "+60 EXP, 2 Magic Stone" (`materialNames`: material type → display name; the order of
-- `materialOrder` first, then any others by name).
function QuestRules.describeReward(
	reward: Reward,
	materialNames: { [string]: string },
	materialOrder: { string }
): string
	local parts: { string } = {}
	if reward.Exp > 0 then
		table.insert(parts, `+{reward.Exp} EXP`)
	end
	local materials = reward.Materials or {}
	local listed: { [string]: boolean } = {}
	local order = table.clone(materialOrder)
	local others: { string } = {}
	for materialType in materials do
		if not table.find(order, materialType) then
			table.insert(others, materialType)
		end
	end
	table.sort(others)
	for _, materialType in others do
		table.insert(order, materialType)
	end
	for _, materialType in order do
		local amount = materials[materialType]
		if amount and amount > 0 and not listed[materialType] then
			listed[materialType] = true
			table.insert(parts, `{amount} {materialNames[materialType] or materialType}`)
		end
	end
	return table.concat(parts, ", ")
end

-- Problems with a quest list (warned at startup; a unit test checks the real config).
-- `hunterRanks`: Hunter rank ids; `gateRanks`: Gate rank → anything; `materials`: material
-- type → anything; `maxLevel` (P6-M5): the level cap, for "LevelAtLeast" steps.
function QuestRules.checkConfig(
	quests: { Quest },
	hunterRanks: { string },
	gateRanks: { [string]: any },
	materials: { [string]: any },
	maxText: number,
	maxLevel: number?
): { string }
	local problems: { string } = {}
	local questIds: { [string]: boolean } = {}
	local stepIds: { [string]: boolean } = {}
	local function text(value: unknown, what: string)
		if type(value) ~= "string" or #value == 0 then
			table.insert(problems, `{what} has no text`)
		elseif #value > maxText then
			table.insert(problems, `{what} is longer than {maxText} characters`)
		end
	end
	for index, quest in quests do
		local name = if type(quest.Id) == "string" then quest.Id else `quest {index}`
		if type(quest.Id) ~= "string" or #quest.Id == 0 then
			table.insert(problems, `quest {index} has no Id`)
		elseif questIds[quest.Id] then
			table.insert(problems, `quest Id {quest.Id} is used twice`)
		else
			questIds[quest.Id] = true
		end
		text(quest.Title, `{name} title`)
		if type(quest.Steps) ~= "table" or #quest.Steps == 0 then
			table.insert(problems, `{name} has no steps`)
		else
			for stepIndex, step in quest.Steps do
				local stepName = if type(step.Id) == "string" then `{name}.{step.Id}` else `{name} step {stepIndex}`
				if type(step.Id) ~= "string" or #step.Id == 0 then
					table.insert(problems, `{stepName} has no Id`)
				elseif stepIds[step.Id] then
					table.insert(problems, `step Id {step.Id} is used twice`)
				else
					stepIds[step.Id] = true
				end
				text(step.Text, `{stepName} text`)
				if not KINDS[step.Kind] then
					table.insert(problems, `{stepName} has an unknown Kind {tostring(step.Kind)}`)
				elseif step.Kind == "Flag" and (type(step.Flag) ~= "string" or #step.Flag == 0) then
					table.insert(problems, `{stepName} needs a Flag`)
				elseif step.Kind == "RankAtLeast" and not table.find(hunterRanks, step.Rank :: any) then
					table.insert(problems, `{stepName} has an unknown Hunter rank {tostring(step.Rank)}`)
				elseif step.Kind == "ClearedGate" and (type(step.Rank) ~= "string" or gateRanks[step.Rank] == nil) then
					table.insert(problems, `{stepName} has an unknown Gate rank {tostring(step.Rank)}`)
				elseif step.Kind == "LevelAtLeast" then
					local level: unknown = step.Level
					local cap = maxLevel or math.huge
					if type(level) ~= "number" or level ~= level or level % 1 ~= 0 or level < 1 or level > cap then
						table.insert(problems, `{stepName} needs a Level from 1 to {tostring(cap)}`)
					end
				end
			end
		end
		local reward = quest.Reward
		if type(reward) ~= "table" then
			table.insert(problems, `{name} has no Reward`)
		else
			local exp = reward.Exp
			if type(exp) ~= "number" or exp ~= exp or exp < 0 or exp % 1 ~= 0 then
				table.insert(problems, `{name} reward Exp must be a whole number, 0 or more`)
			end
			for materialType, amount in reward.Materials or {} do
				if materials[materialType] == nil then
					table.insert(problems, `{name} reward has an unknown material {tostring(materialType)}`)
				elseif type(amount) ~= "number" or amount ~= amount or amount < 1 or amount % 1 ~= 0 then
					table.insert(problems, `{name} reward {materialType} must be a whole number, 1 or more`)
				end
			end
		end
	end
	return problems
end

-- P7-M4: the quest log, from the two player attributes the client has ("Quest": the current
-- quest's Id, "" when every quest is done; "QuestStep": its step). Main quests are done in
-- order, so the ones before the current quest are done and the ones after it are still to
-- come. nil when the data has not loaded (or names a quest this list does not have).
function QuestRules.log(quests: { Quest }, questId: unknown, stepIndex: unknown): { LogEntry }?
	if type(questId) ~= "string" then
		return nil
	end
	local currentIndex: number? = nil
	if questId ~= "" then
		for index, quest in quests do
			if quest.Id == questId then
				currentIndex = index
				break
			end
		end
		if not currentIndex then
			return nil
		end
	end
	local entries: { LogEntry } = {}
	for index, quest in quests do
		local state: LogState = if currentIndex == nil or index < currentIndex
			then "Done"
			elseif index == currentIndex then "Now"
			else "Later"
		-- A step index out of range is read as the nearest real step.
		local step = if type(stepIndex) == "number"
			then math.clamp(math.floor(stepIndex), 1, math.max(1, #quest.Steps))
			else 1
		local steps: { LogStep } = {}
		for stepNumber, questStep in quest.Steps do
			local stepState: LogState = if state ~= "Now"
				then state
				elseif stepNumber < step then "Done"
				elseif stepNumber == step then "Now"
				else "Later"
			table.insert(steps, { Text = questStep.Text, State = stepState })
		end
		table.insert(
			entries,
			{ Id = quest.Id, Title = quest.Title, State = state, Steps = steps, Reward = quest.Reward }
		)
	end
	return entries
end

return table.freeze(QuestRules)
