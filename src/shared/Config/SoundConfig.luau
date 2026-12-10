--!strict
--[[
	SoundConfig (shared)
	Roblox path: ReplicatedStorage.Shared.Config.SoundConfig (ModuleScript)
	File:        src/shared/Config/SoundConfig.luau

	Sound ids for short feedback sounds (P7-M5, GDD §7.6). SoundController plays them on this
	device only. Id 0 means "no sound yet": nothing plays and everything else still works.

	How to fill in an id (step by step in docs/SOUNDS.md):
	  1. Find a sound the experience may use: one from the Creator Store whose creator is
	     Roblox, or one uploaded with the Group that owns the experience as the creator.
	  2. Paste the number from the asset id here, e.g. Attack1 = { Id = 1234567890, Volume = 0.5 }.
	Volume goes from 0 to 10; 0.5 is Roblox's default. Asset ids are public numbers, not
	secrets: they are safe to commit.
]]

local SoundConfig = {}

-- Plain data (no requires), so Lune tests can load it. Same shape as SoundRules.Entry.
local sounds: { [string]: { Id: number, Volume: number } } = {
	-- Our own actions: played at once, with the animation (CombatController).
	Attack1 = { Id = 0, Volume = 0.5 }, -- combo hit 1 (a swing)
	Attack2 = { Id = 0, Volume = 0.5 }, -- combo hit 2
	Attack3 = { Id = 0, Volume = 0.6 }, -- combo hit 3 (finisher)
	Dodge = { Id = 0, Volume = 0.5 },
	SpinSlash = { Id = 0, Volume = 0.6 }, -- Skill1
	Lunge = { Id = 0, Volume = 0.6 }, -- Skill2 of the Duelist (P6-M4)
	-- What the server answered (HudController).
	Hit = { Id = 0, Volume = 0.5 }, -- our attack or skill hit something (once per attack)
	Riposte = { Id = 0, Volume = 0.6 }, -- our hit was a Riposte (P6-M3)
	Guarded = { Id = 0, Volume = 0.5 }, -- a Shield Brute's shield blocked our hit (P6-M6)
	Evaded = { Id = 0, Volume = 0.5 }, -- an enemy hit missed during our dodge
	Hurt = { Id = 0, Volume = 0.5 }, -- we lost health
	Notice = { Id = 0, Volume = 0.4 }, -- a gold notice came on the message line (level up, ...)
}
for _, entry in sounds do
	table.freeze(entry)
end
SoundConfig.Sounds = table.freeze(sounds)

-- The same sound starts at most once in this many seconds (several hits at once make one).
SoundConfig.MinGapSeconds = 0.08

return table.freeze(SoundConfig)
