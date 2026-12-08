--!strict
--[[
	AnimationController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.AnimationController (ModuleScript)
	File:        src/client/Controllers/AnimationController.luau

	Plays combat animations on this player's own character (GDD §7.6: local animation first,
	so the game feels instant). Roblox copies animations played on your own character to every
	other player, so friends see your attacks without any extra network code.

	The ids are in Shared.Config.AnimationConfig. An id of 0 plays nothing, so the game works
	the same before any animation is uploaded. Animations are only looks: the server never uses
	them to decide hits or damage.

	  AnimationController:Play("Attack1")   -- stops the previous combat animation, plays this one
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AnimationConfig = require(ReplicatedStorage.Shared.Config.AnimationConfig)

local localPlayer = Players.LocalPlayer

local WAIT_SECONDS = 10

-- Tracks for the current character, by name (only the ones with an id).
local tracks: { [string]: AnimationTrack } = {}
local warnedRigType = false

local AnimationController = {}

-- A usable asset id: a whole number above 0.
local function isAssetId(value: unknown): boolean
	return type(value) == "number" and value > 0 and value % 1 == 0 and value < 2 ^ 53
end

local function loadTracks(character: Model)
	tracks = {} -- the old tracks belonged to the old character
	local humanoid = character:WaitForChild("Humanoid", WAIT_SECONDS)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	if humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		-- Our animations are made for R15 bodies; an R6 body cannot play them.
		if not warnedRigType then
			warnedRigType = true
			warn("[VOIDRA][Animation] The character is not R15, so combat animations are off (see docs/ANIMATIONS.md)")
		end
		return
	end
	local animator = humanoid:WaitForChild("Animator", WAIT_SECONDS)
	-- Skip if this character was already replaced while we waited.
	if character ~= localPlayer.Character or not animator or not animator:IsA("Animator") then
		return
	end

	local loaded: { [string]: AnimationTrack } = {}
	for name, id in AnimationConfig.Player do
		if isAssetId(id) then
			local animation = Instance.new("Animation")
			animation.Name = name
			animation.AnimationId = "rbxassetid://" .. string.format("%d", id)
			local track = animator:LoadAnimation(animation)
			track.Priority = Enum.AnimationPriority.Action
			loaded[name] = track
		end
	end
	tracks = loaded
end

-- Plays one combat animation. Any other combat animation that is still playing fades out first.
-- Does nothing if the animation has no id yet.
function AnimationController:Play(name: string)
	local track = tracks[name]
	if not track then
		return
	end
	local fade = AnimationConfig.FadeSeconds
	for otherName, other in tracks do
		if otherName ~= name and other.IsPlaying then
			other:Stop(fade)
		end
	end
	track:Play(fade)
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function AnimationController:Init() end

-- Runs once after every controller has finished Init(). Connect events and start loops here.
function AnimationController:Start()
	localPlayer.CharacterAdded:Connect(loadTracks)
	local character = localPlayer.Character
	if character then
		task.spawn(loadTracks, character)
	end
end

return AnimationController
