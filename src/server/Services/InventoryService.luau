--!strict
--[[
	InventoryService (server)
	Roblox path: ServerScriptService.Services.InventoryService (ModuleScript)
	File:        src/server/Services/InventoryService.luau

	Items and equipment (GDD §10, P2-M4). Items live in the player's profile
	(PlayerDataService), so they are saved with it. Only the server creates items and changes
	what is equipped:
	  - InventoryService:GrantItem(player, itemType)  server only (later: loot, rewards).
	    Phase 2 has no loot yet, so the test checklist uses it from the Command Bar.
	  - InventoryService:ClearItems(player)            server-only test tool.
	  - InventoryService:GrantMaterials(player, { MagicStone = 3 })  server only (P3a-M4,
	    RewardService). Each material stops at ItemConfig.MaxMaterialStack.
	  - InventoryService:GrantCore(player, coreType)  server only (P4-M3, RewardService): a new
	    Monster Core (a CoreConfig key) with its own GUID, up to CoreConfig.MaxCores.
	  - InventoryRequest:FireServer("Equip", itemId)
	    InventoryRequest:FireServer("Unequip", slot)
	    InventoryRequest:FireServer("Sync")        asks for the list again
	The server checks every request, in order: rate limit, 1 or 2 values, a known action,
	profile loaded, then the action's rules (InventoryRules). A refused request changes
	nothing and is logged (at most once per second per player and reason).

	The owner gets their items through PlayerStateSync ("Inventory", { Items, Equipped,
	MaxItems, Materials, Cores, SocketedCore }) after loading and after every change. Equipment totals are player attributes
	(Attack, Defense) that CombatService and EnemyService read.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CoreConfig = require(ReplicatedStorage.Shared.Config.CoreConfig)
local ItemConfig = require(ReplicatedStorage.Shared.Config.ItemConfig)
local InventoryRules = require(ReplicatedStorage.Shared.Inventory.InventoryRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Validate = require(ReplicatedStorage.Shared.Util.Validate)
local ProfileSchema = require(ServerScriptService.ServerModules.ProfileSchema)
local RateLimiter = require(ServerScriptService.ServerModules.RateLimiter)
local PlayerDataService = require(script.Parent.PlayerDataService)

local REQUEST_BURST = 6
local REQUEST_REFILL_PER_SECOND = 3
local LOG_INTERVAL_SECONDS = 1
-- Longest action name, item Id or slot name accepted (a GUID is 36 characters).
local MAX_TEXT = 64
local MAX_LOGGED_TEXT = 20

local ACTIONS: { [string]: boolean } = { Equip = true, Unequip = true, Sync = true }

local config: InventoryRules.Config = ItemConfig :: any

local inventoryRequest: RemoteEvent
local playerStateSync: RemoteEvent
local limiter = RateLimiter.new(REQUEST_BURST, REQUEST_REFILL_PER_SECOND)
local lastRejectLog: { [Player]: { [string]: number } } = {}

local InventoryService = {}

local function displayName(itemType: string): string
	local def = config.Items[itemType]
	return if def then def.DisplayName else itemType
end

-- Sends the player's own items and equipment to that player only.
local function sync(player: Player, profile: ProfileSchema.Profile)
	local items = {}
	for _, item in profile.Items do
		table.insert(items, { Id = item.Id, Type = item.Type })
	end
	local equipped = table.clone(profile.Equipped)
	local cores = {}
	for _, core in profile.Cores do
		table.insert(cores, { Id = core.Id, Type = core.Type })
	end
	playerStateSync:FireClient(player, "Inventory", {
		Items = items,
		Equipped = equipped,
		MaxItems = config.MaxItems,
		Materials = table.clone(profile.Materials),
		Cores = cores,
		SocketedCore = profile.SocketedCore,
	})
end

-- Equipment totals as player attributes (read by CombatService and EnemyService).
local function publish(player: Player, profile: ProfileSchema.Profile)
	local totals = InventoryRules.totals(profile.Items, profile.Equipped, config)
	player:SetAttribute("Attack", totals.Attack)
	player:SetAttribute("Defense", totals.Defense)
end

local function onProfileLoaded(player: Player, profile: ProfileSchema.Profile)
	-- Equipment that no longer makes sense (for example an item type removed from the
	-- config) is taken off. The items themselves are kept.
	local equipped, removed = InventoryRules.repair(profile.Items, profile.Equipped, config)
	if removed > 0 then
		warn(string.format("[VOIDRA][Inventory] %s: %d equipped item(s) could not stay equipped", player.Name, removed))
		profile.Equipped = equipped
	end
	publish(player, profile)
	sync(player, profile)
end

-- Server only: gives a new item of `itemType` (a key of ItemConfig.Items). Returns the new
-- item's Id, or nil if the player's data has not loaded, the type is unknown or the bag is full.
function InventoryService:GrantItem(player: Player, itemType: string): string?
	local profile = PlayerDataService:GetProfile(player)
	if not profile then
		warn(string.format("[VOIDRA][Inventory] %s gets no %s: data not loaded", player.Name, tostring(itemType)))
		return nil
	end
	local item = { Id = HttpService:GenerateGUID(false), Type = itemType }
	local items, problem = InventoryRules.add(profile.Items, item, config)
	if not items then
		warn(
			string.format(
				"[VOIDRA][Inventory] Could not give %s to %s: %s",
				tostring(itemType),
				player.Name,
				problem or "?"
			)
		)
		return nil
	end
	profile.Items = items
	print(string.format("[VOIDRA][Inventory] %s got %s", player.Name, displayName(itemType)))
	sync(player, profile)
	return item.Id
end

-- Server only: adds materials (material type → whole count). Returns (added, lost): what was
-- really added per type and how much did not fit (stack limit), or nil if the player's data
-- has not loaded.
function InventoryService:GrantMaterials(player: Player, amounts: { [string]: number }): ({ [string]: number }?, number)
	local profile = PlayerDataService:GetProfile(player)
	if not profile then
		warn(string.format("[VOIDRA][Inventory] %s gets no materials: data not loaded", player.Name))
		return nil, 0
	end
	local materials, added, lost = InventoryRules.addMaterials(profile.Materials, amounts, ItemConfig.MaxMaterialStack)
	profile.Materials = materials
	if lost > 0 then
		warn(string.format("[VOIDRA][Inventory] %s: %d material(s) did not fit (stack limit)", player.Name, lost))
	end
	sync(player, profile)
	return added, lost
end

-- Server only (P4-M3): gives a new Monster Core of `coreType` (a key of CoreConfig.Cores).
-- Returns the new Core's Id, or nil if the data has not loaded, the type is unknown or the
-- player already owns CoreConfig.MaxCores Cores.
function InventoryService:GrantCore(player: Player, coreType: string): string?
	local profile = PlayerDataService:GetProfile(player)
	local problem = if not profile
		then "data not loaded"
		elseif not CoreConfig.Cores[coreType] then "unknown Core type"
		elseif #profile.Cores >= CoreConfig.MaxCores then "too many Cores"
		else nil
	if problem or not profile then
		warn(`[VOIDRA][Inventory] Could not give Core {tostring(coreType)} to {player.Name}: {problem}`)
		return nil
	end
	local id = HttpService:GenerateGUID(false)
	table.insert(profile.Cores, { Id = id, Type = coreType })
	print(`[VOIDRA][Inventory] {player.Name} got {CoreConfig.Cores[coreType].DisplayName}`)
	sync(player, profile)
	return id
end

-- Server only: sends the player's inventory again after another service changed the profile
-- (P4-M3: RewardService's test tool). Does nothing before load.
function InventoryService:Resync(player: Player)
	local profile = PlayerDataService:GetProfile(player)
	if profile then
		sync(player, profile)
	end
end

-- Server only, a test tool (no remote reaches it): removes every item and empties every slot.
-- Returns false if the player's data has not loaded.
function InventoryService:ClearItems(player: Player): boolean
	local profile = PlayerDataService:GetProfile(player)
	if not profile then
		return false
	end
	local count = #profile.Items
	profile.Items = {}
	profile.Equipped = {}
	print(string.format("[VOIDRA][Inventory] %s: bag cleared, %d item(s) removed", player.Name, count))
	publish(player, profile)
	sync(player, profile)
	return true
end

-- Logs a refused InventoryRequest, at most once per second per player and reason.
local function reject(player: Player, reason: string, detail: string?)
	local now = os.clock()
	local times = lastRejectLog[player]
	if not times then
		times = {}
		lastRejectLog[player] = times
	end
	local last = times[reason]
	if last and now - last < LOG_INTERVAL_SECONDS then
		return
	end
	times[reason] = now
	warn(string.format("[VOIDRA][Inventory] Rejected request from %s: %s%s", player.Name, reason, detail or ""))
end

-- A short, safe description of a value a client sent, for the log.
local function describeValue(value: unknown): string
	if type(value) == "string" then
		return string.format("%q", string.sub(value, 1, MAX_LOGGED_TEXT))
	end
	return typeof(value)
end

local function onInventoryRequest(player: Player, ...: unknown)
	if not limiter:allow(player) then
		reject(player, "RateLimited")
		return
	end
	local count = select("#", ...)
	if not Validate.argCountInRange(count, 1, 2) then
		reject(player, "BadArgCount", string.format(" count=%d", count))
		return
	end
	local action, value = ...
	if not Validate.isOneOf(action, ACTIONS, MAX_TEXT) then
		reject(player, "UnknownAction", " action=" .. describeValue(action))
		return
	end
	local profile = PlayerDataService:GetProfile(player)
	if not profile then
		-- A client asks for a Sync as it starts, often before its data has loaded. Not an
		-- error: the server sends the items itself once they have loaded.
		if action ~= "Sync" then
			reject(player, "DataNotLoaded")
		end
		return
	end

	if action == "Sync" then
		if count ~= 1 then
			reject(player, "BadArgCount", " action=Sync")
			return
		end
		sync(player, profile)
		return
	end

	if count ~= 2 or not Validate.isShortString(value, MAX_TEXT) then
		reject(player, "BadValue", string.format(" action=%s value=%s", action :: string, describeValue(value)))
		return
	end

	local equipped, problem
	if action == "Equip" then
		equipped, problem = InventoryRules.equip(profile.Items, profile.Equipped, value, config)
	else
		equipped, problem = InventoryRules.unequip(profile.Equipped, value, config)
	end
	if not equipped then
		reject(
			player,
			problem or "Refused",
			string.format(" action=%s value=%s", action :: string, describeValue(value))
		)
		return
	end

	profile.Equipped = equipped
	if action == "Equip" then
		local item = InventoryRules.find(profile.Items, value)
		print(
			string.format(
				"[VOIDRA][Inventory] %s equipped %s",
				player.Name,
				displayName(if item then item.Type else "?")
			)
		)
	else
		print(string.format("[VOIDRA][Inventory] %s emptied the %s slot", player.Name, value :: string))
	end
	publish(player, profile)
	sync(player, profile)
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function InventoryService:Init()
	inventoryRequest = Remotes.get("InventoryRequest")
	playerStateSync = Remotes.get("PlayerStateSync")
end

-- Runs once after every service has finished Init(). Connect events and start loops here.
function InventoryService:Start()
	PlayerDataService.ProfileLoaded:Connect(onProfileLoaded)
	inventoryRequest.OnServerEvent:Connect(onInventoryRequest)
	Players.PlayerRemoving:Connect(function(player: Player)
		limiter:forget(player)
		lastRejectLog[player] = nil
	end)
	-- Profiles that finished loading before this Start ran.
	for _, player in Players:GetPlayers() do
		local profile = PlayerDataService:GetProfile(player)
		if profile then
			onProfileLoaded(player, profile)
		end
	end
end

return InventoryService
