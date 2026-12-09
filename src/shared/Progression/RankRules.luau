--!strict
--[[
	RankRules
	Roblox path: ReplicatedStorage.Shared.Progression.RankRules (ModuleScript)
	File:        src/shared/Progression/RankRules.luau

	Hunter rank rules (GDD §6.4, §29, P4-M2). RankService (server) decides; the client uses
	displayName only. Pure Luau (the rank list is passed in), so tests/RankRules.spec.luau can
	test it with Lune.

	  - Ranks go up one at a time: a promotion must be to the very next rank.
	  - A saved rank the config does not know becomes the first rank (repair).
	  - Because a promotion must start from the rank just below, the same promotion can never
	    be given twice: a second "promote to F" finds the player already at F ("AlreadyThere").
]]

export type Rank = {
	Id: string,
	DisplayName: string,
	Hidden: boolean?,
}

export type PromotionCheck = "Ok" | "UnknownRank" | "AlreadyThere" | "NotNext"

local RankRules = {}

-- The rank's place in the list (1 = lowest), or nil if the list does not have it.
function RankRules.indexOf(ranks: { Rank }, id: unknown): number?
	if type(id) ~= "string" then
		return nil
	end
	for index, rank in ranks do
		if rank.Id == id then
			return index
		end
	end
	return nil
end

-- A known rank id: `id` itself, or the first rank if `id` is not in the list.
-- The second value is true when it had to be repaired.
function RankRules.repair(ranks: { Rank }, id: unknown): (string, boolean)
	if RankRules.indexOf(ranks, id) then
		return id :: string, false
	end
	return ranks[1].Id, true
end

-- The rank after `id`, or nil at the top (or for an unknown rank).
function RankRules.nextRank(ranks: { Rank }, id: string): string?
	local index = RankRules.indexOf(ranks, id)
	local nextOne = if index then ranks[index + 1] else nil
	return if nextOne then nextOne.Id else nil
end

-- Can a player at `current` be promoted to `target`? Only to the very next rank.
function RankRules.checkPromotion(ranks: { Rank }, current: string, target: unknown): PromotionCheck
	local from = RankRules.indexOf(ranks, current)
	local to = RankRules.indexOf(ranks, target)
	if not from or not to then
		return "UnknownRank"
	end
	if to <= from then
		return "AlreadyThere"
	end
	if to ~= from + 1 then
		return "NotNext"
	end
	return "Ok"
end

-- The name shown to players ("Rank Zero", "F Rank"); the id itself for an unknown rank.
function RankRules.displayName(ranks: { Rank }, id: string): string
	local index = RankRules.indexOf(ranks, id)
	return if index then ranks[index].DisplayName else id
end

-- Problems in a rank list (empty when it is fine), for a warning at startup.
function RankRules.checkConfig(ranks: { Rank }): { string }
	local problems = {}
	if #ranks == 0 then
		table.insert(problems, "no Hunter ranks")
	end
	local seen: { [string]: boolean } = {}
	for index, rank in ranks do
		if type(rank.Id) ~= "string" or rank.Id == "" then
			table.insert(problems, `rank {index} has no Id`)
		elseif seen[rank.Id] then
			table.insert(problems, `rank {rank.Id} is listed twice`)
		else
			seen[rank.Id] = true
		end
		if type(rank.DisplayName) ~= "string" or rank.DisplayName == "" then
			table.insert(problems, `rank {index} has no DisplayName`)
		end
	end
	return problems
end

return table.freeze(RankRules)
