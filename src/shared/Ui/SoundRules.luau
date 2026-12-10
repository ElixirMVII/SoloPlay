--!strict
--[[
	SoundRules
	Roblox path: ReplicatedStorage.Shared.Ui.SoundRules (ModuleScript)
	File:        src/shared/Ui/SoundRules.luau

	Pure rules for SoundController (P7-M5): which SoundConfig entries can play, mistakes in the
	config, and how often one sound may start, so a burst of hits makes one sound, not ten.
	Pure Luau, tested by tests/SoundRules.spec.luau.
]]

export type Entry = { Id: number, Volume: number }

-- When each sound last started (os.clock seconds), by name.
export type Gate = { [string]: number }

-- Roblox's Sound.Volume goes from 0 to 10 (0.5 is its default).
local MAX_VOLUME = 10

local SoundRules = {}

SoundRules.MaxVolume = MAX_VOLUME

-- A usable asset id: a whole number above 0. (0 means "no sound yet".)
function SoundRules.isAssetId(value: unknown): boolean
	return type(value) == "number" and value > 0 and value % 1 == 0 and value < 2 ^ 53
end

-- Mistakes in SoundConfig.Sounds and MinGapSeconds (empty when fine), sorted.
function SoundRules.checkConfig(sounds: { [string]: unknown }, minGap: unknown): { string }
	local problems: { string } = {}
	for name, entry in sounds do
		if type(entry) ~= "table" then
			table.insert(problems, "Sounds." .. name .. " must be a table like { Id = 0, Volume = 0.5 }")
			continue
		end
		local fields = entry :: { [string]: unknown }
		local id = fields.Id
		if id ~= 0 and not SoundRules.isAssetId(id) then
			table.insert(problems, `Sounds.{name}.Id {tostring(id)} must be 0 or a whole asset id`)
		end
		local volume = fields.Volume
		if type(volume) ~= "number" or volume ~= volume or volume < 0 or volume > MAX_VOLUME then
			table.insert(problems, `Sounds.{name}.Volume {tostring(volume)} must be from 0 to {MAX_VOLUME}`)
		end
	end
	if type(minGap) ~= "number" or minGap ~= minGap or minGap < 0 then
		table.insert(problems, `MinGapSeconds {tostring(minGap)} must not be below 0`)
	end
	table.sort(problems)
	return problems
end

-- Whether sound `name` may start at `now`: not if it started less than `minGap` seconds ago.
-- Records the start when it may.
function SoundRules.allow(gate: Gate, name: string, now: number, minGap: number): boolean
	local last = gate[name]
	if last ~= nil and now - last < minGap then
		return false
	end
	gate[name] = now
	return true
end

return table.freeze(SoundRules)
