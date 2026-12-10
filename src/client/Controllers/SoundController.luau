--!strict
--[[
	SoundController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.SoundController (ModuleScript)
	File:        src/client/Controllers/SoundController.luau

	Plays short feedback sounds on this device (P7-M5, GDD §7.6: local feedback first). The ids
	are in Shared.Config.SoundConfig. An id of 0 plays nothing, so the game works the same before
	any sound is chosen (docs/SOUNDS.md). Sounds are only feedback: the server never uses them.

	  SoundController:Play("Attack1")

	Other controllers call Play next to the visual it goes with:
	  CombatController  Attack1-3, Dodge, SpinSlash, Lunge (when the action starts)
	  HudController     Hit, Riposte, Guarded, Evaded (the server's answers), Hurt (our health
	                    drops), Notice (a gold notice comes on the message line)
	The sounds are made on this device, in SoundService, so only this player hears them. The
	same sound starts at most once every SoundConfig.MinGapSeconds.
]]

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local SoundConfig = require(ReplicatedStorage.Shared.Config.SoundConfig)
local SoundRules = require(ReplicatedStorage.Shared.Ui.SoundRules)

local PREFIX = "[VOIDRA][Sound]"

-- Sounds with an id, by name.
local sounds: { [string]: Sound } = {}
local gate: SoundRules.Gate = {}

local SoundController = {}

-- Plays one sound from the start. Does nothing if it has no id yet or just started.
function SoundController:Play(name: string)
	local sound = sounds[name]
	if not sound or not SoundRules.allow(gate, name, os.clock(), SoundConfig.MinGapSeconds) then
		return
	end
	sound.TimePosition = 0
	sound:Play()
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function SoundController:Init()
	for _, problem in SoundRules.checkConfig(SoundConfig.Sounds :: any, SoundConfig.MinGapSeconds) do
		warn(PREFIX, "SoundConfig:", problem)
	end
	local folder = Instance.new("Folder")
	folder.Name = "VoidraSounds"
	for name, entry in SoundConfig.Sounds do
		if SoundRules.isAssetId(entry.Id) and type(entry.Volume) == "number" then
			local sound = Instance.new("Sound")
			sound.Name = name
			sound.SoundId = "rbxassetid://" .. string.format("%d", entry.Id)
			sound.Volume = math.clamp(entry.Volume, 0, SoundRules.MaxVolume)
			sound.Parent = folder
			sounds[name] = sound
		end
	end
	folder.Parent = SoundService
end

-- Runs once after every controller has finished Init(). Connect events and start loops here.
function SoundController:Start()
	local list: { Instance } = {}
	local nameOf: { [string]: string } = {}
	for name, sound in sounds do
		table.insert(list, sound)
		nameOf[sound.SoundId] = name
	end
	if #list == 0 then
		return
	end
	-- Load the sounds now so the first swing is not silent. A sound that cannot load (a wrong
	-- id, or one this experience may not use) is named in the Output.
	task.spawn(function()
		local ok, problem = pcall(function()
			ContentProvider:PreloadAsync(list, function(contentId: string, status: Enum.AssetFetchStatus)
				if status == Enum.AssetFetchStatus.Failure then
					warn(PREFIX, `Could not load {nameOf[contentId] or "?"} ({contentId}): see docs/SOUNDS.md`)
				end
			end)
		end)
		if not ok then
			warn(PREFIX, "Could not preload sounds:", problem)
		end
	end)
end

return SoundController
