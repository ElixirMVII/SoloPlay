--!strict
--[[
	PowerService (server)
	Roblox path: ServerScriptService.Services.PowerService (ModuleScript)
	File:        src/server/Services/PowerService.luau

	Power (GDD §6.4, §29, P2-M5): one number calculated on the server from level, spent
	attribute points, equipment and (P4-M4) the socketed Monster Core
	(Shared.Progression.PowerRules, weights in ProgressionConfig.Power, Core Power in
	CoreConfig). Gates check it before letting a party in (DungeonService).

	It watches the player attributes the other services set (Level, STR, VIT, AGI, INT,
	Attack, Defense, Core). On the server those are the server's own values; a client that changes
	its copy changes nothing here. The result is the "Power" player attribute, which the HUD
	and the character screen show.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CoreConfig = require(ReplicatedStorage.Shared.Config.CoreConfig)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local CoreRules = require(ReplicatedStorage.Shared.Inventory.CoreRules)
local PowerRules = require(ReplicatedStorage.Shared.Progression.PowerRules)
local PlayerCombatState = require(ServerScriptService.ServerModules.PlayerCombatState)

local config: PowerRules.Config = ProgressionConfig.Power :: any
local attributeNames: { string } = ProgressionConfig.Attributes.Names :: any

-- Player attributes that change Power.
local WATCHED = { "Level", "Attack", "Defense", "Core", "CoreQuality" }
for _, name in attributeNames do
	table.insert(WATCHED, name)
end

local queued: { [Player]: boolean } = {}

local PowerService = {}

-- The player's Power now, or nil before their data has loaded.
function PowerService:GetPower(player: Player): number?
	local level = player:GetAttribute("Level")
	if type(level) ~= "number" then
		return nil
	end
	local attributes = {}
	for _, name in attributeNames do
		attributes[name] = PlayerCombatState.getAttributePoints(player, name)
	end
	return PowerRules.calculate({
		Level = level,
		Attributes = attributes,
		Attack = PlayerCombatState.getAttributePoints(player, "Attack"),
		Defense = PlayerCombatState.getAttributePoints(player, "Defense"),
		CorePower = CoreRules.power(
			PlayerCombatState.getCore(player),
			CoreConfig.Cores :: any,
			CoreRules.quality(PlayerCombatState.getCoreQuality(player), CoreConfig)
		),
	}, config)
end

local function recalculate(player: Player)
	queued[player] = nil
	if player.Parent == nil then
		return
	end
	local power = PowerService:GetPower(player)
	if power and player:GetAttribute("Power") ~= power then
		player:SetAttribute("Power", power)
	end
end

-- Several attributes often change together (a profile loading); calculate once after them.
local function queue(player: Player)
	if not queued[player] then
		queued[player] = true
		task.defer(recalculate, player)
	end
end

local function watch(player: Player)
	for _, name in WATCHED do
		player:GetAttributeChangedSignal(name):Connect(function()
			queue(player)
		end)
	end
	queue(player)
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function PowerService:Init() end

-- Runs once after every service has finished Init(). Connect events and start loops here.
function PowerService:Start()
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(player: Player)
		queued[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return PowerService
