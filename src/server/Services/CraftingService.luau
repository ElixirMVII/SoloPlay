--!strict
--[[
	CraftingService (server)
	Roblox path: ServerScriptService.Services.CraftingService (ModuleScript)
	File:        src/server/Services/CraftingService.luau

	The Market (GDD §17.8, P5-M1): players sell crafting materials for Gold. Core crafting at
	the Forge comes in P5-M2.

	  - The Market counter is Workspace.Overworld.Shops.MarketCounter (tools/gen_overworld.py).
	    This service puts a ProximityPrompt ("Sell materials") on it. Triggering it sends
	    PlayerStateSync("OpenShop", { Shop = "Market" }) to that player, and the client opens
	    the Market screen.
	  - CraftingRequest:FireServer("Sell", materialType, amount) sells. The server checks, in
	    order: rate limit, exactly 3 values, the action, a short text and a whole amount from 1
	    to EconomyConfig.MaxSellAmount, profile loaded, the player stands near the counter
	    (EconomyConfig.MarketRange), then SellRules.sell (for sale, enough owned, Gold limit).
	  - A sale takes the materials and adds the Gold in one step that does not yield, so it can
	    never give Gold without taking the materials. The player gets
	    PlayerStateSync("Sold", { Material, Amount, Earned, Gold }) and their inventory again
	    (InventoryService:Resync, which carries Gold). A refusal an honest player can meet
	    (too far away, not enough, Gold full) sends PlayerStateSync("SellRefused", { Reason }).
	  - Gold lives in the profile (version 4) and is saved with it. Selling is not once-ever,
	    so the normal autosave is enough: if a server stops before saving, the materials and
	    the Gold go back together.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local ItemConfig = require(ReplicatedStorage.Shared.Config.ItemConfig)
local SellRules = require(ReplicatedStorage.Shared.Economy.SellRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Validate = require(ReplicatedStorage.Shared.Util.Validate)
local RateLimiter = require(ServerScriptService.ServerModules.RateLimiter)
local PlayerDataService = require(script.Parent.PlayerDataService)
local InventoryService = require(script.Parent.InventoryService)

local REQUEST_BURST = 6
local REQUEST_REFILL_PER_SECOND = 3
local LOG_INTERVAL_SECONDS = 1
local MAX_TEXT = 64
local MAX_LOGGED_TEXT = 20
local WORLD_WAIT_SECONDS = 10
local PROMPT_DISTANCE = 10

local ACTIONS: { [string]: boolean } = { Sell = true }
-- Refusals an honest player can meet: the client is told, so the Market screen can say why.
local TOLD_REASONS: { [string]: boolean } = { TooFar = true, NotEnough = true, GoldFull = true }

local craftingRequest: RemoteEvent
local stateSync: RemoteEvent
local limiter = RateLimiter.new(REQUEST_BURST, REQUEST_REFILL_PER_SECOND)
local lastRejectLog: { [Player]: { [string]: number } } = {}
local marketCounter: BasePart? = nil

local CraftingService = {}

local function materialName(materialType: string): string
	local def = ItemConfig.Materials[materialType]
	return if def then def.DisplayName else materialType
end

-- A short, safe description of a value a client sent, for the log.
local function describeValue(value: unknown): string
	if type(value) == "string" then
		return string.format("%q", string.sub(value, 1, MAX_LOGGED_TEXT))
	elseif type(value) == "number" then
		return tostring(value)
	end
	return typeof(value)
end

-- Logs a refused request (at most once per second per player and reason), and tells the
-- player when an honest client can meet this refusal.
local function reject(player: Player, reason: string, detail: string?)
	if TOLD_REASONS[reason] then
		stateSync:FireClient(player, "SellRefused", { Reason = reason })
	end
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
	warn(`[VOIDRA][Shop] Rejected request from {player.Name}: {reason}{detail or ""}`)
end

local function isNearMarket(player: Player): boolean
	local counter = marketCounter
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not counter or not root or not root:IsA("BasePart") then
		return false
	end
	return (root.Position - counter.Position).Magnitude <= EconomyConfig.MarketRange
end

local function onCraftingRequest(player: Player, ...: unknown)
	if not limiter:allow(player) then
		reject(player, "RateLimited")
		return
	end
	local count = select("#", ...)
	if count ~= 3 then
		reject(player, "BadArgCount", ` count={count}`)
		return
	end
	local action, materialType, amount = ...
	if not Validate.isOneOf(action, ACTIONS, MAX_TEXT) then
		reject(player, "UnknownAction", " action=" .. describeValue(action))
		return
	end
	if
		not Validate.isShortString(materialType, MAX_TEXT)
		or not Validate.isIntegerInRange(amount, 1, EconomyConfig.MaxSellAmount)
	then
		reject(player, "BadValue", ` material={describeValue(materialType)} amount={describeValue(amount)}`)
		return
	end
	local profile = PlayerDataService:GetProfile(player)
	if not profile then
		reject(player, "DataNotLoaded")
		return
	end
	if not isNearMarket(player) then
		reject(player, "TooFar")
		return
	end

	local result, problem = SellRules.sell(
		profile.Materials,
		profile.Gold,
		materialType :: string,
		amount :: number,
		EconomyConfig.SellPrices,
		EconomyConfig.MaxGold
	)
	if not result then
		reject(player, problem or "Refused", ` material={describeValue(materialType)} amount={describeValue(amount)}`)
		return
	end

	-- One step, no yield: the materials go and the Gold comes together.
	profile.Materials = result.Materials
	profile.Gold = result.Gold

	local name = materialName(materialType :: string)
	print(
		`[VOIDRA][Shop] {player.Name} sold {amount} {name} for {result.Earned} {EconomyConfig.CurrencyName} (now {result.Gold})`
	)
	stateSync:FireClient(player, "Sold", {
		Material = materialType,
		Amount = amount,
		Earned = result.Earned,
		Gold = result.Gold,
	})
	InventoryService:Resync(player)
end

local function onMarketTriggered(player: Player)
	if not PlayerDataService:GetProfile(player) then
		return
	end
	stateSync:FireClient(player, "OpenShop", { Shop = "Market" })
end

-- Finds the Market counter and gives it its prompt. Without it, nobody can sell (logged).
local function setUpMarket()
	local overworld = workspace:WaitForChild("Overworld", WORLD_WAIT_SECONDS)
	local shops = overworld and overworld:FindFirstChild("Shops")
	local counter = shops and shops:FindFirstChild("MarketCounter")
	if not counter or not counter:IsA("BasePart") then
		warn("[VOIDRA][Shop] Workspace.Overworld.Shops.MarketCounter not found; nobody can sell")
		return
	end
	marketCounter = counter
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "MarketPrompt"
	prompt.ActionText = "Sell materials"
	prompt.ObjectText = "Market"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(onMarketTriggered)
	prompt.Parent = counter
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function CraftingService:Init()
	craftingRequest = Remotes.get("CraftingRequest")
	stateSync = Remotes.get("PlayerStateSync")
end

-- Runs once after every service has finished Init(). Connect events and start loops here.
function CraftingService:Start()
	for _, problem in SellRules.checkConfig(EconomyConfig.SellPrices, ItemConfig.Materials) do
		warn(`[VOIDRA][Shop] EconomyConfig: {problem}`)
	end
	craftingRequest.OnServerEvent:Connect(onCraftingRequest)
	Players.PlayerRemoving:Connect(function(player: Player)
		limiter:forget(player)
		lastRejectLog[player] = nil
	end)
	task.spawn(setUpMarket)
end

return CraftingService
