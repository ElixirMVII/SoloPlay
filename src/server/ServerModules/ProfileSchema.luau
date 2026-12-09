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

ProfileSchema.CURRENT_VERSION = 1

ProfileSchema.ATTRIBUTE_NAMES = table.freeze({ "STR", "AGI", "VIT", "INT" })

-- Most items a saved profile keeps: a safety limit on the size of the save. The gameplay
-- limit (ItemConfig.MaxItems) is lower.
ProfileSchema.MAX_ITEMS = 200
-- Longest item Id or item type kept (a GUID is 36 characters).
local MAX_ITEM_TEXT = 64

-- An owned item (P2-M4). Id is a server-made GUID; Type is a key of ItemConfig.Items.
-- Types that are no longer in the config are kept, so changing the config never deletes items.
export type Item = { Id: string, Type: string }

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
		Stats = { Joins = 0, FirstJoinAt = now, LastJoinAt = now },
	}
end

-- Steps from one version to the next: MIGRATIONS[n] turns version n into version n + 1.
-- Version 1 is the first saved version, so there are no steps yet.
local MIGRATIONS: { [number]: (data: { [string]: any }) -> () } = {}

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

	local stats = data.Stats
	if type(stats) == "table" then
		profile.Stats.Joins = wholeOr(stats.Joins, 0, 0)
		profile.Stats.FirstJoinAt = wholeOr(stats.FirstJoinAt, 0, now)
		profile.Stats.LastJoinAt = wholeOr(stats.LastJoinAt, 0, now)
	end

	return profile, problems
end

return ProfileSchema
