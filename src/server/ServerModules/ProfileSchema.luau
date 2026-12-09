--!strict
--[[
	ProfileSchema (server)
	Roblox path: ServerScriptService.ServerModules.ProfileSchema (ModuleScript)
	File:        src/server/ServerModules/ProfileSchema.luau

	What a saved player profile looks like, and how old saves are brought up to date
	(GDD §14.7). Pure logic: no Roblox services, unit-tested with Lune.

	Rules for changing the profile later:
	  1. Add the new field to `new()`.
	  2. Raise CURRENT_VERSION by 1.
	  3. Add a step to MIGRATIONS that turns the previous version into the new one.
	  Never rename or reuse a field without a migration: players' old saves still have it.

	`normalize()` also repairs damaged values (wrong type, negative numbers) with the default,
	so one bad value can never stop a player from loading.
]]

local ProfileSchema = {}

-- Version 2 (P3a-M4): Materials and Grants.
-- Version 3 (P4-M2): HunterRank, Cores and SocketedCore.
-- Version 4 (P5-M1): Gold.
-- Version 5 (P5-M3): every Core has a Quality.
-- Version 6 (P6-M1): Class and UnlockedClasses.
ProfileSchema.CURRENT_VERSION = 6

-- The Hunter rank of a new player. Must be the first rank in RankConfig.Hunter (a unit test
-- checks it; this module loads no config so it stays pure).
ProfileSchema.STARTING_HUNTER_RANK = "Zero"

-- The class every player starts as and can always go back to (P6-M1). Must be
-- ClassConfig.Base (a unit test checks it).
ProfileSchema.STARTING_CLASS = "Hunter"

ProfileSchema.ATTRIBUTE_NAMES = table.freeze({ "STR", "AGI", "VIT", "INT" })

-- Most items a saved profile keeps: a safety limit on the size of the save. The gameplay
-- limit (ItemConfig.MaxItems) is lower.
ProfileSchema.MAX_ITEMS = 200
-- Longest item Id or item type kept (a GUID is 36 characters).
local MAX_ITEM_TEXT = 64
-- Safety limits on the save size; the gameplay limits (ItemConfig.MaxMaterialStack,
-- RewardRules.MAX_GRANTS) are lower.
ProfileSchema.MAX_MATERIAL_TYPES = 50
ProfileSchema.MAX_MATERIAL_AMOUNT = 1_000_000
ProfileSchema.MAX_GRANTS = 200
ProfileSchema.MAX_CORES = 100
-- Safety limit on Gold; the gameplay limit (EconomyConfig.MaxGold) is lower.
ProfileSchema.MAX_GOLD = 1_000_000_000
-- A Core's quality (P5-M3): a whole percent. BASE_CORE_QUALITY must equal
-- CoreConfig.BaseQuality (a unit test checks it). The save keeps any whole value from 1 to
-- MAX_CORE_QUALITY; the gameplay range (CoreConfig.MinQuality..MaxQuality) is applied where
-- the quality is used (CoreRules.quality).
ProfileSchema.BASE_CORE_QUALITY = 100
ProfileSchema.MAX_CORE_QUALITY = 1000
-- Longest rank id kept.
local MAX_RANK_TEXT = 32
-- Longest class id kept, and most unlocked classes a save keeps (P6-M1).
local MAX_CLASS_TEXT = 32
ProfileSchema.MAX_CLASSES = 50

-- An owned item (P2-M4). Id is a server-made GUID; Type is a key of ItemConfig.Items.
-- Types that are no longer in the config are kept, so changing the config never deletes items.
export type Item = { Id: string, Type: string }

-- An owned Monster Core (P4-M2, GDD §24). Like an item: a server-made GUID and a type (a key
-- of CoreConfig from P4-M4). P5-M3: its rolled quality (a whole percent).
export type Core = { Id: string, Type: string, Quality: number }

export type Profile = {
	Version: number,
	Level: number,
	Exp: number,
	StatPoints: number,
	Attributes: { [string]: number },
	-- Phase 2 inventory (P2-M4) and one-time flags (tutorial done, first Core, ...).
	Items: { Item },
	Equipped: { [string]: string },
	Flags: { [string]: boolean },
	-- Crafting materials (P3a-M4): material type → count. Unknown types are kept.
	Materials: { [string]: number },
	-- Rewards already given (P3a-M4): grant id (for example "Run:<GUID>") → os.time() when it
	-- was given. RewardService never gives a reward whose id is already here.
	Grants: { [string]: number },
	-- Hunter rank (P4-M2, GDD §6.4, §29): an id from RankConfig.Hunter, "Zero" at the start.
	-- RankService repairs an id the config does not know.
	HunterRank: string,
	-- Owned Monster Cores (P4-M2) and the Id of the one in the weapon's socket (nil = empty).
	Cores: { Core },
	SocketedCore: string?,
	-- Gold (P5-M1, GDD §17.8): earned by selling materials at the Market.
	Gold: number,
	-- Class (P6-M1, GDD §6.3, §17.9): the chosen class id (from ClassConfig), always one of
	-- UnlockedClasses. UnlockedClasses: class id → true; STARTING_CLASS is always there.
	-- ClassService repairs ids the config does not know.
	Class: string,
	UnlockedClasses: { [string]: boolean },
	Stats: {
		Joins: number,
		FirstJoinAt: number, -- os.time() of the first join
		LastJoinAt: number,
	},
}

-- A fresh profile for a new player. `now` is os.time().
function ProfileSchema.new(now: number): Profile
	local attributes = {}
	for _, name in ProfileSchema.ATTRIBUTE_NAMES do
		attributes[name] = 0
	end
	return {
		Version = ProfileSchema.CURRENT_VERSION,
		Level = 1,
		Exp = 0,
		StatPoints = 0,
		Attributes = attributes,
		Items = {},
		Equipped = {},
		Flags = {},
		Materials = {},
		Grants = {},
		HunterRank = ProfileSchema.STARTING_HUNTER_RANK,
		Cores = {},
		SocketedCore = nil,
		Gold = 0,
		Class = ProfileSchema.STARTING_CLASS,
		UnlockedClasses = { [ProfileSchema.STARTING_CLASS] = true },
		Stats = { Joins = 0, FirstJoinAt = now, LastJoinAt = now },
	}
end

-- Steps from one version to the next: MIGRATIONS[n] turns version n into version n + 1.
local MIGRATIONS: { [number]: (data: { [string]: any }) -> () } = {
	-- 1 → 2 (P3a-M4): no materials and no rewards given yet.
	[1] = function(data: { [string]: any })
		if data.Materials == nil then
			data.Materials = {}
		end
		if data.Grants == nil then
			data.Grants = {}
		end
	end,
	-- 2 → 3 (P4-M2): every player so far starts at Rank Zero with no Cores.
	[2] = function(data: { [string]: any })
		if data.HunterRank == nil then
			data.HunterRank = ProfileSchema.STARTING_HUNTER_RANK
		end
		if data.Cores == nil then
			data.Cores = {}
		end
	end,
	-- 3 → 4 (P5-M1): nobody has Gold yet.
	[3] = function(data: { [string]: any })
		if data.Gold == nil then
			data.Gold = 0
		end
	end,
	-- 4 → 5 (P5-M3): every Core owned so far has the base quality.
	[4] = function(data: { [string]: any })
		if type(data.Cores) == "table" then
			for _, entry in data.Cores do
				if type(entry) == "table" and entry.Quality == nil then
					entry.Quality = ProfileSchema.BASE_CORE_QUALITY
				end
			end
		end
	end,
	-- 5 → 6 (P6-M1): every player so far is a Hunter with no other class.
	[5] = function(data: { [string]: any })
		if data.Class == nil then
			data.Class = ProfileSchema.STARTING_CLASS
		end
		if data.UnlockedClasses == nil then
			data.UnlockedClasses = { [ProfileSchema.STARTING_CLASS] = true }
		end
	end,
}

local function isWholeNumber(value: unknown, min: number): boolean
	return type(value) == "number" and value == value and value >= min and value % 1 == 0 and value < 2 ^ 53
end

local function wholeOr(value: unknown, min: number, default: number): number
	if isWholeNumber(value, min) then
		return value :: number
	end
	return default
end

-- Turns any saved value into a valid current profile.
-- Returns (profile, problems): problems lists what had to be repaired (for the log).
-- A save from a NEWER version (written by a newer server) is refused: returns nil, so the
-- caller can stop instead of overwriting data this server does not understand.
function ProfileSchema.normalize(saved: unknown, now: number): (Profile?, { string })
	local problems: { string } = {}
	if type(saved) ~= "table" then
		if saved ~= nil then
			table.insert(problems, "profile was not a table")
		end
		return ProfileSchema.new(now), problems
	end
	local data = saved :: { [string]: any }

	local version = data.Version
	if not isWholeNumber(version, 1) then
		table.insert(problems, "missing or bad Version")
		version = 1
	end
	if version > ProfileSchema.CURRENT_VERSION then
		table.insert(problems, string.format("saved by a newer version (%d)", version))
		return nil, problems
	end
	while version < ProfileSchema.CURRENT_VERSION do
		local step = MIGRATIONS[version]
		if not step then
			table.insert(problems, string.format("no migration from version %d", version))
			return nil, problems
		end
		step(data)
		version += 1
	end

	local fresh = ProfileSchema.new(now)
	local function whole(name: string, min: number, default: number): number
		local value = data[name]
		if value ~= nil and not isWholeNumber(value, min) then
			table.insert(problems, "bad " .. name)
		end
		return wholeOr(value, min, default)
	end

	local profile: Profile = {
		Version = ProfileSchema.CURRENT_VERSION,
		Level = whole("Level", 1, fresh.Level),
		Exp = whole("Exp", 0, fresh.Exp),
		StatPoints = whole("StatPoints", 0, fresh.StatPoints),
		Attributes = fresh.Attributes,
		Items = fresh.Items,
		Equipped = fresh.Equipped,
		Flags = fresh.Flags,
		Materials = fresh.Materials,
		Grants = fresh.Grants,
		HunterRank = fresh.HunterRank,
		Cores = fresh.Cores,
		SocketedCore = nil,
		Gold = math.min(whole("Gold", 0, fresh.Gold), ProfileSchema.MAX_GOLD),
		Class = fresh.Class,
		UnlockedClasses = fresh.UnlockedClasses,
		Stats = fresh.Stats,
	}

	local attributes = data.Attributes
	if type(attributes) == "table" then
		for _, name in ProfileSchema.ATTRIBUTE_NAMES do
			profile.Attributes[name] = wholeOr(attributes[name], 0, 0)
		end
	elseif attributes ~= nil then
		table.insert(problems, "bad Attributes")
	end

	-- Items: each needs a short text Id and Type; Ids must be unique.
	local owned: { [string]: boolean } = {}
	local function isItemText(value: unknown): boolean
		return type(value) == "string" and #value > 0 and #value <= MAX_ITEM_TEXT
	end
	local items = data.Items
	if type(items) == "table" then
		for _, entry in items do
			if #profile.Items >= ProfileSchema.MAX_ITEMS then
				table.insert(problems, "too many items")
				break
			end
			if type(entry) == "table" and isItemText(entry.Id) and isItemText(entry.Type) and not owned[entry.Id] then
				owned[entry.Id] = true
				table.insert(profile.Items, { Id = entry.Id, Type = entry.Type })
			else
				table.insert(problems, "bad item")
			end
		end
	elseif items ~= nil then
		table.insert(problems, "bad Items")
	end

	-- Equipped: slot → Id of an item the player still owns.
	if type(data.Equipped) == "table" then
		for slot, itemId in data.Equipped do
			if type(slot) == "string" and type(itemId) == "string" and owned[itemId] then
				profile.Equipped[slot] = itemId
			else
				table.insert(problems, "bad equipped item")
			end
		end
	elseif data.Equipped ~= nil then
		table.insert(problems, "bad Equipped")
	end

	if type(data.Flags) == "table" then
		for name, value in data.Flags do
			if type(name) == "string" and value == true then
				profile.Flags[name] = true
			end
		end
	end

	-- Materials: short text type → whole count. Zero counts are dropped quietly.
	local materials = data.Materials
	if type(materials) == "table" then
		local kinds = 0
		for materialType, amount in materials do
			if not isItemText(materialType) or not isWholeNumber(amount, 0) then
				table.insert(problems, "bad material")
			elseif amount > 0 then
				if kinds >= ProfileSchema.MAX_MATERIAL_TYPES then
					table.insert(problems, "too many material types")
					break
				end
				kinds += 1
				profile.Materials[materialType] = math.min(amount, ProfileSchema.MAX_MATERIAL_AMOUNT)
			end
		end
	elseif materials ~= nil then
		table.insert(problems, "bad Materials")
	end

	-- Grants: short text id → os.time(). Past MAX_GRANTS only the newest are kept.
	local grants = data.Grants
	if type(grants) == "table" then
		local list: { { Id: string, At: number } } = {}
		for grantId, at in grants do
			if isItemText(grantId) and isWholeNumber(at, 0) then
				table.insert(list, { Id = grantId, At = at })
			else
				table.insert(problems, "bad grant")
			end
		end
		if #list > ProfileSchema.MAX_GRANTS then
			table.insert(problems, "too many grants")
			table.sort(list, function(a, b)
				if a.At ~= b.At then
					return a.At > b.At
				end
				return a.Id < b.Id
			end)
		end
		for index = 1, math.min(#list, ProfileSchema.MAX_GRANTS) do
			profile.Grants[list[index].Id] = list[index].At
		end
	elseif grants ~= nil then
		table.insert(problems, "bad Grants")
	end

	-- Hunter rank: a short text id. Whether the config knows it is RankService's check.
	local rank = data.HunterRank
	if type(rank) == "string" and #rank > 0 and #rank <= MAX_RANK_TEXT then
		profile.HunterRank = rank
	elseif rank ~= nil then
		table.insert(problems, "bad HunterRank")
	end

	-- Cores: like items (short text Id and Type, unique Ids). Unknown types are kept. A bad
	-- Quality is repaired to the base quality; the Core is kept.
	local ownedCores: { [string]: boolean } = {}
	local cores = data.Cores
	if type(cores) == "table" then
		for _, entry in cores do
			if #profile.Cores >= ProfileSchema.MAX_CORES then
				table.insert(problems, "too many cores")
				break
			end
			if
				type(entry) == "table"
				and isItemText(entry.Id)
				and isItemText(entry.Type)
				and not ownedCores[entry.Id]
			then
				ownedCores[entry.Id] = true
				local quality = entry.Quality
				if not isWholeNumber(quality, 1) or quality > ProfileSchema.MAX_CORE_QUALITY then
					table.insert(problems, "bad core quality")
					quality = ProfileSchema.BASE_CORE_QUALITY
				end
				table.insert(profile.Cores, { Id = entry.Id, Type = entry.Type, Quality = quality })
			else
				table.insert(problems, "bad core")
			end
		end
	elseif cores ~= nil then
		table.insert(problems, "bad Cores")
	end

	-- The socketed Core must be one the player still owns.
	local socketed = data.SocketedCore
	if type(socketed) == "string" and ownedCores[socketed] then
		profile.SocketedCore = socketed
	elseif socketed ~= nil then
		table.insert(problems, "bad SocketedCore")
	end

	-- Classes (P6-M1): short text ids → true, at most MAX_CLASSES; the starting class is always
	-- unlocked. Unknown ids are kept (ClassService's check). The chosen class must be unlocked.
	local unlocked = data.UnlockedClasses
	if type(unlocked) == "table" then
		local count = 1
		for classId, value in unlocked do
			if type(classId) ~= "string" or #classId == 0 or #classId > MAX_CLASS_TEXT or value ~= true then
				table.insert(problems, "bad unlocked class")
			elseif not profile.UnlockedClasses[classId] then
				if count >= ProfileSchema.MAX_CLASSES then
					table.insert(problems, "too many unlocked classes")
					break
				end
				count += 1
				profile.UnlockedClasses[classId] = true
			end
		end
	elseif unlocked ~= nil then
		table.insert(problems, "bad UnlockedClasses")
	end
	local class = data.Class
	if type(class) == "string" and profile.UnlockedClasses[class] then
		profile.Class = class
	elseif class ~= nil then
		table.insert(problems, "bad Class")
	end

	local stats = data.Stats
	if type(stats) == "table" then
		profile.Stats.Joins = wholeOr(stats.Joins, 0, 0)
		profile.Stats.FirstJoinAt = wholeOr(stats.FirstJoinAt, 0, now)
		profile.Stats.LastJoinAt = wholeOr(stats.LastJoinAt, 0, now)
	end

	return profile, problems
end

return ProfileSchema
