--!strict
--[[
	RewardRules (server)
	Roblox path: ServerScriptService.ServerModules.RewardRules (ModuleScript)
	File:        src/server/ServerModules/RewardRules.luau

	Reward maths for RewardService (GDD §10, §14.6; P3a-M4). Pure logic: no Roblox services,
	unit-tested with Lune (tests/RewardRules.spec.luau).

	  roll(loot, random)              one player's reward for a run; random() gives 0 <= x < 1
	  replaceItem(reward, loot)       the reward when the item does not fit in the bag
	  runGrantId(runId)               the id stored in the profile when a run's reward is given
	  hasGrant / recordGrant          exactly once: an id already stored is never granted again
	  checkLoot(runs, catalog, cores?) mistakes in LootConfig (tests and server startup)
	  firstClearCore(loot, flags)     P4-M3: the Core a first clear gives, or nil if already given
	  describe(reward, catalog)       "Magic Stone x3, Monster Remains x1, Hunter Blade" for logs
]]

local RewardRules = {}

-- Same shapes as LootConfig (repeated here so this module needs no Roblox paths).
export type MaterialRoll = { Type: string, Min: number, Max: number }
export type ItemDrop = { Type: string, Weight: number }
export type FirstClearReward = { Core: string, Flag: string }
export type RunLoot = {
	Materials: { MaterialRoll },
	ItemChance: number,
	Items: { ItemDrop },
	BagFull: { Type: string, Amount: number },
	FirstClear: FirstClearReward?,
}

-- What one player gets: material counts by type and at most one item type.
export type Reward = {
	Materials: { [string]: number },
	Item: string?,
}

-- The parts of ItemConfig these rules read.
export type Catalog = {
	Items: { [string]: { DisplayName: string } },
	Materials: { [string]: { DisplayName: string } },
	MaterialOrder: { string },
}

-- Grant ids one profile keeps. A run's id is only checked while that run is being cleared,
-- and a run lasts minutes, so dropping the oldest ids can never let a run pay out twice.
RewardRules.MAX_GRANTS = 100

local function isWhole(value: unknown, min: number): boolean
	return type(value) == "number" and value == value and value >= min and value % 1 == 0 and value < 2 ^ 31
end

function RewardRules.runGrantId(runId: string): string
	return "Run:" .. runId
end

-- A whole number from min to max, both included. r is 0 <= r < 1.
function RewardRules.rollAmount(min: number, max: number, r: number): number
	if max <= min then
		return min
	end
	return math.clamp(min + math.floor(r * (max - min + 1)), min, max)
end

-- One entry picked by Weight (entries with no weight are never picked). r is 0 <= r < 1.
-- nil when nothing can be picked.
function RewardRules.pickWeighted(entries: { ItemDrop }, r: number): ItemDrop?
	local total = 0
	local last: ItemDrop? = nil
	for _, entry in entries do
		if entry.Weight > 0 then
			total += entry.Weight
			last = entry
		end
	end
	if total <= 0 then
		return nil
	end
	local point = r * total
	for _, entry in entries do
		if entry.Weight > 0 then
			point -= entry.Weight
			if point < 0 then
				return entry
			end
		end
	end
	-- Rounding left nothing (r very close to 1): the last entry that has a weight.
	return last
end

-- One player's reward. Every call to random() is one roll, in this order: each material,
-- the item chance, then which item.
function RewardRules.roll(loot: RunLoot, random: () -> number): Reward
	local materials: { [string]: number } = {}
	for _, entry in loot.Materials do
		local amount = RewardRules.rollAmount(entry.Min, entry.Max, random())
		if amount > 0 then
			materials[entry.Type] = (materials[entry.Type] or 0) + amount
		end
	end
	local item: string? = nil
	if random() < loot.ItemChance then
		local picked = RewardRules.pickWeighted(loot.Items, random())
		item = if picked then picked.Type else nil
	end
	return { Materials = materials, Item = item }
end

-- P5-M5: the materials with a special rule's `bonus` share added (0.5 = +50%), each amount
-- rounded to the nearest whole number (half up). A new table; a bonus of 0 or less changes
-- nothing.
function RewardRules.withBonus(materials: { [string]: number }, bonus: number): { [string]: number }
	local result: { [string]: number } = {}
	for materialType, amount in materials do
		result[materialType] = if bonus > 0 then math.floor(amount * (1 + bonus) + 0.5) else amount
	end
	return result
end

-- The bag was full: the item is replaced with loot.BagFull materials. Returns a new reward.
function RewardRules.replaceItem(reward: Reward, loot: RunLoot): Reward
	local materials = table.clone(reward.Materials)
	local bagFull = loot.BagFull
	if bagFull.Amount > 0 then
		materials[bagFull.Type] = (materials[bagFull.Type] or 0) + bagFull.Amount
	end
	return { Materials = materials, Item = nil }
end

function RewardRules.hasGrant(grants: { [string]: number }, grantId: string): boolean
	return grants[grantId] ~= nil
end

-- A copy of grants with grantId recorded at `now` (os.time()). Past maxGrants, the oldest
-- other ids are dropped (equal times: by id, so the result never depends on table order).
-- The new id is always kept.
function RewardRules.recordGrant(
	grants: { [string]: number },
	grantId: string,
	now: number,
	maxGrants: number
): { [string]: number }
	local others: { { Id: string, At: number } } = {}
	for id, at in grants do
		if id ~= grantId then
			table.insert(others, { Id = id, At = at })
		end
	end
	local result: { [string]: number } = { [grantId] = now }
	if #others < maxGrants then
		for _, entry in others do
			result[entry.Id] = entry.At
		end
		return result
	end
	table.sort(others, function(a, b)
		if a.At ~= b.At then
			return a.At > b.At
		end
		return a.Id < b.Id
	end)
	for index = 1, math.max(0, maxGrants - 1) do
		local entry = others[index]
		result[entry.Id] = entry.At
	end
	return result
end

-- Mistakes in the loot tables, as readable lines. Empty when everything is fine.
-- `cores` (CoreConfig.Cores) is needed to check a FirstClear reward (P4-M3).
function RewardRules.checkLoot(runs: { [string]: RunLoot }, catalog: Catalog, cores: { [string]: any }?): { string }
	local problems: { string } = {}
	local function problem(dungeonId: string, text: string)
		table.insert(problems, `{dungeonId}: {text}`)
	end
	for dungeonId, loot in runs do
		for _, entry in loot.Materials do
			if not catalog.Materials[entry.Type] then
				problem(dungeonId, `unknown material {entry.Type}`)
			end
			if not isWhole(entry.Min, 0) or not isWhole(entry.Max, 0) or entry.Max < entry.Min then
				problem(dungeonId, `bad amount range for {entry.Type}`)
			end
		end
		if type(loot.ItemChance) ~= "number" or not (loot.ItemChance >= 0 and loot.ItemChance <= 1) then
			problem(dungeonId, "ItemChance must be from 0 to 1")
		end
		local totalWeight = 0
		for _, entry in loot.Items do
			if not catalog.Items[entry.Type] then
				problem(dungeonId, `unknown item {entry.Type}`)
			end
			if type(entry.Weight) ~= "number" or not (entry.Weight > 0) then
				problem(dungeonId, `weight of {entry.Type} must be above 0`)
			else
				totalWeight += entry.Weight
			end
		end
		if type(loot.ItemChance) == "number" and loot.ItemChance > 0 and totalWeight <= 0 then
			problem(dungeonId, "ItemChance above 0 but no items to pick")
		end
		if not catalog.Materials[loot.BagFull.Type] then
			problem(dungeonId, `unknown BagFull material {loot.BagFull.Type}`)
		end
		if not isWhole(loot.BagFull.Amount, 0) then
			problem(dungeonId, "bad BagFull amount")
		end
		local firstClear = loot.FirstClear
		if firstClear then
			if not (cores and cores[firstClear.Core]) then
				problem(dungeonId, `unknown FirstClear Core {firstClear.Core}`)
			end
			if type(firstClear.Flag) ~= "string" or firstClear.Flag == "" then
				problem(dungeonId, "FirstClear needs a Flag")
			end
		end
	end
	return problems
end

-- P4-M3: the Core type a clear of this dungeon gives, or nil when the dungeon has no
-- first-clear reward or the player's flag says it was already given. The second value is the
-- flag to set together with the Core.
function RewardRules.firstClearCore(loot: RunLoot, flags: { [string]: boolean }): (string?, string?)
	local firstClear = loot.FirstClear
	if not firstClear or flags[firstClear.Flag] then
		return nil, nil
	end
	return firstClear.Core, firstClear.Flag
end

-- The materials of a reward in display order, then any types not in the order list (sorted).
function RewardRules.materialList(
	materials: { [string]: number },
	order: { string }
): { { Type: string, Amount: number } }
	local list: { { Type: string, Amount: number } } = {}
	local listed: { [string]: boolean } = {}
	for _, materialType in order do
		listed[materialType] = true
		local amount = materials[materialType]
		if amount and amount > 0 then
			table.insert(list, { Type = materialType, Amount = amount })
		end
	end
	local others: { string } = {}
	for materialType, amount in materials do
		if not listed[materialType] and amount > 0 then
			table.insert(others, materialType)
		end
	end
	table.sort(others)
	for _, materialType in others do
		table.insert(list, { Type = materialType, Amount = materials[materialType] })
	end
	return list
end

-- A short description for the server log, for example "Magic Stone x3, Hunter Blade".
function RewardRules.describe(reward: Reward, catalog: Catalog): string
	local parts: { string } = {}
	for _, entry in RewardRules.materialList(reward.Materials, catalog.MaterialOrder) do
		local def = catalog.Materials[entry.Type]
		table.insert(parts, `{if def then def.DisplayName else entry.Type} x{entry.Amount}`)
	end
	if reward.Item then
		local def = catalog.Items[reward.Item]
		table.insert(parts, if def then def.DisplayName else reward.Item)
	end
	return if #parts > 0 then table.concat(parts, ", ") else "nothing"
end

return RewardRules
