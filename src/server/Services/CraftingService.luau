--!strict
--[[
	CraftingService (server)
	Roblox path: ServerScriptService.Services.CraftingService (ModuleScript)
	File:        src/server/Services/CraftingService.luau

	The Market and the Forge in the Hunter Hub (GDD §17.8). Players sell crafting materials
	for Gold at the Market (P5-M1), craft Monster Cores at the Forge (P5-M2) and re-roll the
	quality of their socketed Core there (P5-M3).

	  - Each shop has a part in Workspace.Overworld.Shops (tools/gen_overworld.py): the Market
	    counter (MarketCounter) and the Forge's anvil (ForgeAnvil). This service puts a
	    ProximityPrompt on each ("Sell materials", "Craft Cores"). Triggering one sends
	    PlayerStateSync("OpenShop", { Shop = "Market" | "Forge" }) to that player, and the
	    client opens that screen.
	  - CraftingRequest:FireServer("Sell", materialType, amount) sells,
	    CraftingRequest:FireServer("Craft", coreType) crafts one Core, and
	    CraftingRequest:FireServer("Reroll") re-rolls the socketed Core. The server checks, in
	    order: rate limit, the action, the number of values, profile loaded, their types (a
	    short text; for Sell a whole amount from 1 to EconomyConfig.MaxSellAmount), the player
	    stands near that shop's part (EconomyConfig.MarketRange / ForgeRange; P5-M9: after
	    MovementService:CheckNow, so a teleported character does not count), then the rules:
	    SellRules.sell (for sale, enough owned, Gold limit), CraftRules.craft (a recipe in
	    EconomyConfig.CoreRecipes, below CoreConfig.MaxCores, enough materials and Gold) or
	    CraftRules.reroll (a usable Core in the socket, EconomyConfig.RerollGold).
	  - A sale takes the materials and adds the Gold in one step that does not yield; a craft
	    takes the materials and the Gold and grants the Core (InventoryService:GrantCore) in
	    one step that does not yield; a re-roll takes the Gold and sets the new quality in one
	    step. None can half-happen. A crafted Core and a re-roll get a quality from
	    CoreConfig.MinQuality to MaxQuality (CoreRules.rollQuality with a server Random). The
	    player gets PlayerStateSync("Sold", { Material, Amount, Earned, Gold }),
	    ("Crafted", { Core, Quality, Gold }) or ("Rerolled", { Core, Old, Quality, Gold }), and
	    their inventory again. A refusal an honest player can meet sends ("SellRefused" |
	    "CraftRefused" | "RerollRefused", { Reason }).
	  - Gold, materials and Cores live in the profile and are saved with it. Selling and
	    crafting are not once-ever, so the normal autosave is enough: if a server stops before
	    saving, the cost and what it bought go back together.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CoreConfig = require(ReplicatedStorage.Shared.Config.CoreConfig)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local ItemConfig = require(ReplicatedStorage.Shared.Config.ItemConfig)
local CraftRules = require(ReplicatedStorage.Shared.Economy.CraftRules)
local CoreRules = require(ReplicatedStorage.Shared.Inventory.CoreRules)
local SellRules = require(ReplicatedStorage.Shared.Economy.SellRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Validate = require(ReplicatedStorage.Shared.Util.Validate)
local ProfileSchema = require(ServerScriptService.ServerModules.ProfileSchema)
local RateLimiter = require(ServerScriptService.ServerModules.RateLimiter)
local PlayerDataService = require(script.Parent.PlayerDataService)
local InventoryService = require(script.Parent.InventoryService)
local MovementService = require(script.Parent.MovementService)

local REQUEST_BURST = 6
local REQUEST_REFILL_PER_SECOND = 3
local LOG_INTERVAL_SECONDS = 1
local MAX_TEXT = 64
local MAX_LOGGED_TEXT = 20
local WORLD_WAIT_SECONDS = 10
local PROMPT_DISTANCE = 10

type ShopName = "Market" | "Forge"

type Shop = {
	Part: string, -- its part in Workspace.Overworld.Shops
	ActionText: string,
	Range: number,
}

local SHOPS: { [ShopName]: Shop } = {
	Market = { Part = "MarketCounter", ActionText = "Sell materials", Range = EconomyConfig.MarketRange },
	Forge = { Part = "ForgeAnvil", ActionText = "Craft Cores", Range = EconomyConfig.ForgeRange },
}

-- Each action: how many values follow its name, its shop, the message that tells the player
-- about a refusal, and the refusals an honest player can meet (the only ones they are told).
type Action = {
	Values: number,
	Shop: ShopName,
	RefusedMessage: string,
	Told: { [string]: boolean },
}

local ACTIONS: { [string]: Action } = {
	Sell = {
		Values = 2,
		Shop = "Market",
		RefusedMessage = "SellRefused",
		Told = { TooFar = true, NotEnough = true, GoldFull = true },
	},
	Craft = {
		Values = 1,
		Shop = "Forge",
		RefusedMessage = "CraftRefused",
		Told = { TooFar = true, CoreLimit = true, NotEnough = true, NotEnoughGold = true },
	},
	Reroll = {
		Values = 0,
		Shop = "Forge",
		RefusedMessage = "RerollRefused",
		Told = { TooFar = true, NoCore = true, NotEnoughGold = true },
	},
}

local craftingRequest: RemoteEvent
local stateSync: RemoteEvent
local limiter = RateLimiter.new(REQUEST_BURST, REQUEST_REFILL_PER_SECOND)
local lastRejectLog: { [Player]: { [string]: number } } = {}
local shopParts: { [ShopName]: BasePart } = {}
local random = Random.new()
local coreCatalog: CoreRules.Catalog = CoreConfig.Cores :: any

local CraftingService = {}

-- A new Core quality from CoreConfig.MinQuality to MaxQuality (P5-M3).
local function rollQuality(): number
	return CoreRules.rollQuality(CoreConfig, function(min: number, max: number): number
		return random:NextInteger(min, max)
	end)
end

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

-- Logs a refused request (at most once per second per player and reason). When the action
-- is known and an honest client can meet this refusal, tells the player why.
local function reject(player: Player, action: Action?, reason: string, detail: string?)
	if action and action.Told[reason] then
		stateSync:FireClient(player, action.RefusedMessage, { Reason = reason })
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

local function isNear(player: Player, shopName: ShopName): boolean
	-- P5-M9: a character teleported to the shop since the last movement check is pulled back
	-- first, so it does not count as near.
	if not MovementService:CheckNow(player) then
		return false
	end
	local part = shopParts[shopName]
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not part or not root or not root:IsA("BasePart") then
		return false
	end
	return (root.Position - part.Position).Magnitude <= SHOPS[shopName].Range
end

local function sell(
	player: Player,
	action: Action,
	profile: ProfileSchema.Profile,
	materialType: unknown,
	amount: unknown
)
	if
		not Validate.isShortString(materialType, MAX_TEXT)
		or not Validate.isIntegerInRange(amount, 1, EconomyConfig.MaxSellAmount)
	then
		reject(player, action, "BadValue", ` material={describeValue(materialType)} amount={describeValue(amount)}`)
		return
	end
	if not isNear(player, action.Shop) then
		reject(player, action, "TooFar")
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
		reject(
			player,
			action,
			problem or "Refused",
			` material={describeValue(materialType)} amount={describeValue(amount)}`
		)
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

local function craft(player: Player, action: Action, profile: ProfileSchema.Profile, coreType: unknown)
	if not Validate.isShortString(coreType, MAX_TEXT) then
		reject(player, action, "BadValue", ` core={describeValue(coreType)}`)
		return
	end
	if not isNear(player, action.Shop) then
		reject(player, action, "TooFar")
		return
	end
	local core = CoreConfig.Cores[coreType :: string]
	-- A recipe for a Core that does not exist is a config mistake (logged at start): no recipe.
	local recipe = if core then EconomyConfig.CoreRecipes[coreType :: string] else nil
	local result, problem =
		CraftRules.craft(profile.Materials, profile.Gold, #profile.Cores, recipe, CoreConfig.MaxCores)
	if not result or not core then
		reject(player, action, problem or "Refused", ` core={describeValue(coreType)}`)
		return
	end

	-- One step, no yield: the cost goes and the Core comes together. GrantCore checks the
	-- same things again; if it still refuses, the cost is put back before anything else runs.
	local oldMaterials, oldGold = profile.Materials, profile.Gold
	profile.Materials = result.Materials
	profile.Gold = result.Gold
	local quality = rollQuality()
	local coreId = InventoryService:GrantCore(player, coreType :: string, quality)
	if not coreId then
		profile.Materials = oldMaterials
		profile.Gold = oldGold
		reject(player, action, "GrantFailed", ` core={describeValue(coreType)}`)
		InventoryService:Resync(player)
		return
	end

	print(
		`[VOIDRA][Shop] {player.Name} crafted {core.DisplayName} {quality}% ({EconomyConfig.CurrencyName} now {result.Gold})`
	)
	-- GrantCore has already sent the new inventory (Cores, materials and Gold).
	stateSync:FireClient(player, "Crafted", { Core = coreType, Quality = quality, Gold = result.Gold })
end

local function reroll(player: Player, action: Action, profile: ProfileSchema.Profile)
	if not isNear(player, action.Shop) then
		reject(player, action, "TooFar")
		return
	end
	local core = CoreRules.socketedCore(profile.Cores, profile.SocketedCore, coreCatalog)
	local gold, problem = CraftRules.reroll(profile.Gold, core ~= nil, EconomyConfig.RerollGold)
	if not gold or not core then
		reject(player, action, problem or "Refused")
		return
	end

	-- One step, no yield: the Gold goes and the new quality comes together. `core` is the
	-- profile's own entry, so changing it changes the save.
	local old = CoreRules.quality(core.Quality, CoreConfig)
	local quality = rollQuality()
	profile.Gold = gold
	core.Quality = quality

	local name = coreCatalog[core.Type].DisplayName
	print(
		`[VOIDRA][Shop] {player.Name} re-rolled {name} from {old}% to {quality}% ({EconomyConfig.CurrencyName} now {gold})`
	)
	stateSync:FireClient(player, "Rerolled", { Core = core.Type, Old = old, Quality = quality, Gold = gold })
	-- New Power and effect numbers (the CoreQuality attribute), and the new inventory.
	InventoryService:Resync(player)
end

local function onCraftingRequest(player: Player, ...: unknown)
	if not limiter:allow(player) then
		reject(player, nil, "RateLimited")
		return
	end
	local count = select("#", ...)
	local actionName, first, second = ...
	local action = if Validate.isOneOf(actionName, ACTIONS, MAX_TEXT) then ACTIONS[actionName :: string] else nil
	if not action then
		reject(player, nil, "UnknownAction", " action=" .. describeValue(actionName))
		return
	end
	if count ~= 1 + action.Values then
		reject(player, action, "BadArgCount", ` count={count}`)
		return
	end
	local profile = PlayerDataService:GetProfile(player)
	if not profile then
		reject(player, action, "DataNotLoaded")
		return
	end
	if actionName == "Sell" then
		sell(player, action, profile, first, second)
	elseif actionName == "Craft" then
		craft(player, action, profile, first)
	else
		reroll(player, action, profile)
	end
end

local function onShopTriggered(player: Player, shopName: ShopName)
	if not PlayerDataService:GetProfile(player) then
		return
	end
	stateSync:FireClient(player, "OpenShop", { Shop = shopName })
end

-- Finds each shop's part and gives it its prompt. Without its part, that shop is closed
-- (logged).
local function setUpShops()
	local overworld = workspace:WaitForChild("Overworld", WORLD_WAIT_SECONDS)
	local folder = overworld and overworld:FindFirstChild("Shops")
	for shopName, shop in SHOPS do
		local part = folder and folder:FindFirstChild(shop.Part)
		if not part or not part:IsA("BasePart") then
			warn(`[VOIDRA][Shop] Workspace.Overworld.Shops.{shop.Part} not found; the {shopName} is closed`)
			continue
		end
		shopParts[shopName] = part
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = shopName .. "Prompt"
		prompt.ActionText = shop.ActionText
		prompt.ObjectText = shopName
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = PROMPT_DISTANCE
		prompt.RequiresLineOfSight = false
		prompt.Triggered:Connect(function(player: Player)
			onShopTriggered(player, shopName)
		end)
		prompt.Parent = part
	end
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function CraftingService:Init()
	craftingRequest = Remotes.get("CraftingRequest")
	stateSync = Remotes.get("PlayerStateSync")
end

-- Runs once after every service has finished Init(). Connect events and start loops here.
function CraftingService:Start()
	local problems = SellRules.checkConfig(EconomyConfig.SellPrices, ItemConfig.Materials)
	local recipeProblems =
		CraftRules.check(EconomyConfig.CoreRecipes, EconomyConfig.RecipeOrder, CoreConfig.Cores, ItemConfig.Materials)
	table.move(recipeProblems, 1, #recipeProblems, #problems + 1, problems)
	for _, problem in problems do
		warn(`[VOIDRA][Shop] EconomyConfig: {problem}`)
	end
	craftingRequest.OnServerEvent:Connect(onCraftingRequest)
	Players.PlayerRemoving:Connect(function(player: Player)
		limiter:forget(player)
		lastRejectLog[player] = nil
	end)
	task.spawn(setUpShops)
end

return CraftingService
