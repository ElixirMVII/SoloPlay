--!strict
--[[
	ClientBootstrap (LocalScript, runs on each player's device)
	Roblox path: StarterPlayer.StarterPlayerScripts.ClientBootstrap
	             (Roblox copies it to Player.PlayerScripts when the player joins)
	File:        src/client/ClientBootstrap.client.luau

	The single entry point for every client system. Do not add other LocalScripts that start
	systems; add a ModuleScript to Controllers and list it below instead.

	Rule: a controller may only use controllers listed ABOVE it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- On the client, objects may still be arriving from the server. Wait until the first full
-- copy of the game has arrived, so controllers can use ReplicatedStorage.Shared directly.
if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Loader = require(Shared:WaitForChild("Util"):WaitForChild("Loader") :: ModuleScript)

local playerScripts = Players.LocalPlayer:WaitForChild("PlayerScripts")

Loader.run("Client", playerScripts:WaitForChild("Controllers"), {
	"InputController",
	"TouchControlsController",
	"CameraController",
	"TargetLockController",
	"AnimationController",
	"SoundController", -- short sounds on this device (P7-M5); used by CombatController and HudController
	"CombatController",
	"HudController",
	"WorldController", -- area label and "Entering ..." messages (Phase 4); uses HudController
	"StatsController", -- character screen; uses InputController
	"InventoryController", -- bag screen; uses InputController
	"DungeonController", -- Gate card and dungeon run banner; uses HudController
	"PartyController", -- party screen and teammate list; uses InputController and HudController
	"ReviveController", -- downed panel and revive prompts (Phase 3b)
	"QuestController", -- main quest tracker (Phase 4), quest log (P7-M4); uses InputController and HudController
	"ShopController", -- the Market screen: sell materials for Gold (Phase 5)
	"ClassController", -- the Trainer screen: change class, reset points (Phase 6); uses HudController
	"SettingsController", -- the Settings screen: camera speed, controls (P7-M4), frame rate (P7-M3); uses InputController
})
