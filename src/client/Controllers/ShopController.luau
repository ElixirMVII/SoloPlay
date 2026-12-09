--!strict
--[[
	ShopController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.ShopController (ModuleScript)
	File:        src/client/Controllers/ShopController.luau

	The shop screens in the Hunter Hub (GDD §17.8): the Market (sell materials for Gold, P5-M1,
	Hud.MarketPanel) and the Forge (craft Monster Cores, P5-M2, Hud.ForgePanel). The player
	walks to the Market counter or the Forge's anvil and uses its prompt; the server answers
	with PlayerStateSync("OpenShop", { Shop = "Market" | "Forge" }) and this opens that screen.
	P5-M3: the Forge also re-rolls the quality of the socketed Core.

	  - Gold, materials and Cores come from the inventory message (PlayerStateSync "Inventory").
	  - "Sell 1" / "Sell all" send CraftingRequest("Sell", materialType, amount); "Craft" sends
	    CraftingRequest("Craft", coreType); "Re-roll" sends CraftingRequest("Reroll"). The
	    server decides; its answers ("Sold", "SellRefused", "Crafted", "CraftRefused",
	    "Rerolled", "RerollRefused") are shown on the screen's status line.
	  - A screen closes when the player walks away from its shop (the server would refuse from
	    there anyway) or presses X. Opening one closes the other windows.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local CoreConfig = require(ReplicatedStorage.Shared.Config.CoreConfig)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local ItemConfig = require(ReplicatedStorage.Shared.Config.ItemConfig)
local CoreRules = require(ReplicatedStorage.Shared.Inventory.CoreRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local ForgePanel = require(script.Parent.Parent.Hud.ForgePanel)
local MarketPanel = require(script.Parent.Parent.Hud.MarketPanel)
local Windows = require(script.Parent.Parent.Hud.Windows)

local localPlayer = Players.LocalPlayer

local MAX_TEXT = 64
local MAX_ENTRIES = 500
local DISTANCE_CHECK_SECONDS = 0.5
local WORLD_WAIT_SECONDS = 10
-- Same rule as the other screens: smaller on screens whose shorter side is at most this.
local SMALL_SCREEN_MAX_AXIS = 500
local SMALL_SCREEN_SCALE = 0.8

local SELL_REFUSAL_TEXT: { [string]: string } = {
	TooFar = "Too far from the Market. Walk back to the counter.",
	NotEnough = "You don't have that many.",
	GoldFull = `You can't carry more {EconomyConfig.CurrencyName}.`,
}

local CRAFT_REFUSAL_TEXT: { [string]: string } = {
	TooFar = "Too far from the Forge. Walk back to the anvil.",
	CoreLimit = "You can't carry more Cores.",
	NotEnough = "Not enough materials.",
	NotEnoughGold = `Not enough {EconomyConfig.CurrencyName}.`,
}

local REROLL_REFUSAL_TEXT: { [string]: string } = {
	TooFar = CRAFT_REFUSAL_TEXT.TooFar,
	NoCore = "Socket a Core first (the bag's Cores screen).",
	NotEnoughGold = CRAFT_REFUSAL_TEXT.NotEnoughGold,
}

-- What the screens share; each panel module has these, plus its own update.
type CommonPanel = {
	setOpen: (open: boolean) -> (),
	isOpen: () -> boolean,
	setStatus: (message: string, isProblem: boolean) -> (),
	setScale: (scale: number) -> (),
	firstButton: () -> GuiButton,
	contains: (object: Instance?) -> boolean,
}

type Screen = {
	part: string, -- the shop's part in Workspace.Overworld.Shops
	range: number,
	intro: string, -- the status line when the screen opens
	panel: CommonPanel?,
	counter: BasePart?,
	refresh: () -> (), -- draws the latest inventory
}

type Snapshot = {
	Gold: number,
	Materials: { [string]: number },
	Owned: { [string]: number },
	CoreCount: number,
	MaxCores: number,
	Socketed: { Type: string, Quality: number }?,
}

local request: RemoteEvent
local stateSync: RemoteEvent
local marketPanel: MarketPanel.Panel? = nil
local forgePanel: ForgePanel.Panel? = nil
local current: Snapshot = { Gold = 0, Materials = {}, Owned = {}, CoreCount = 0, MaxCores = CoreConfig.MaxCores }

local screens: { [string]: Screen } = {
	Market = {
		part = "MarketCounter",
		range = EconomyConfig.MarketRange,
		intro = "Choose what to sell.",
		refresh = function()
			if marketPanel then
				marketPanel.update({ Gold = current.Gold, Materials = current.Materials })
			end
		end,
	},
	Forge = {
		part = "ForgeAnvil",
		range = EconomyConfig.ForgeRange,
		intro = "Choose a Core to craft.",
		refresh = function()
			if forgePanel then
				forgePanel.update(current)
			end
		end,
	},
}

local ShopController = {}

local function isWhole(value: unknown): boolean
	return type(value) == "number" and value >= 0 and value % 1 == 0 and value < 2 ^ 53
end

local function isShortText(value: unknown): boolean
	return type(value) == "string" and #value > 0 and #value <= MAX_TEXT
end

local function usingGamepad(): boolean
	return string.sub(UserInputService:GetLastInputType().Name, 1, 7) == "Gamepad"
end

-- Gold, materials and Cores from the inventory message (it comes from our own server, but a
-- wrong shape must not break the screens).
local function readInventory(payload: unknown): Snapshot?
	if type(payload) ~= "table" then
		return nil
	end
	local data = payload :: { [string]: unknown }
	local materials = {}
	if type(data.Materials) == "table" then
		for materialType, amount in data.Materials :: { [unknown]: unknown } do
			if isShortText(materialType) and isWhole(amount) then
				materials[materialType :: string] = amount :: number
			end
		end
	end
	local owned: { [string]: number } = {}
	local coreCount = 0
	local socketed: { Type: string, Quality: number }? = nil
	local socketedId = data.SocketedCore
	if type(data.Cores) == "table" then
		for _, entry in data.Cores :: { unknown } do
			local core = if type(entry) == "table" then entry :: { [string]: unknown } else {}
			local coreType = core.Type
			if isShortText(coreType) and coreCount < MAX_ENTRIES then
				owned[coreType :: string] = (owned[coreType :: string] or 0) + 1
				coreCount += 1
				if socketedId ~= nil and core.Id == socketedId then
					socketed = {
						Type = coreType :: string,
						Quality = CoreRules.quality(core.Quality, CoreConfig),
					}
				end
			end
		end
	end
	return {
		Gold = if isWhole(data.Gold) then data.Gold :: number else 0,
		Materials = materials,
		Owned = owned,
		CoreCount = coreCount,
		MaxCores = if isWhole(data.MaxCores) then data.MaxCores :: number else CoreConfig.MaxCores,
		Socketed = socketed,
	}
end

local function materialName(materialType: unknown): string
	local def = if type(materialType) == "string" then ItemConfig.Materials[materialType] else nil
	return if def then def.DisplayName else "materials"
end

local function coreName(coreType: unknown): string
	local core = if type(coreType) == "string" then CoreConfig.Cores[coreType] else nil
	return if core then core.DisplayName else "a Core"
end

local function setOpen(name: string, open: boolean)
	local screen = screens[name]
	local view = screen and screen.panel
	if not view then
		return
	end
	view.setOpen(open)
	if open then
		Windows.opened(name)
		screen.refresh()
		view.setStatus(screen.intro, false)
		if usingGamepad() then
			GuiService.SelectedObject = view.firstButton()
		end
	elseif view.contains(GuiService.SelectedObject) then
		GuiService.SelectedObject = nil
	end
end

local function reasonOf(payload: unknown): string?
	local reason = if type(payload) == "table" then (payload :: { [string]: unknown }).Reason else nil
	return if type(reason) == "string" then reason else nil
end

local function onStateSync(kind: unknown, payload: unknown)
	if kind == "Inventory" then
		local read = readInventory(payload)
		if not read then
			return
		end
		current = read
		for _, screen in screens do
			screen.refresh()
			local view = screen.panel
			if view and view.isOpen() and GuiService.SelectedObject == nil and usingGamepad() then
				GuiService.SelectedObject = view.firstButton()
			end
		end
	elseif kind == "OpenShop" then
		local shop = if type(payload) == "table" then (payload :: { [string]: unknown }).Shop else nil
		if type(shop) == "string" and screens[shop] then
			setOpen(shop, true)
		end
	elseif kind == "Sold" then
		if type(payload) ~= "table" or not marketPanel then
			return
		end
		local data = payload :: { [string]: unknown }
		local amount = if isWhole(data.Amount) then data.Amount :: number else 0
		local earned = if isWhole(data.Earned) then data.Earned :: number else 0
		marketPanel.setStatus(
			`Sold {amount} {materialName(data.Material)} for {earned} {EconomyConfig.CurrencyName}`,
			false
		)
	elseif kind == "SellRefused" then
		local reason = reasonOf(payload)
		if marketPanel then
			marketPanel.setStatus(reason and SELL_REFUSAL_TEXT[reason] or "The Market refused that.", true)
		end
	elseif kind == "Crafted" then
		if type(payload) ~= "table" or not forgePanel then
			return
		end
		local data = payload :: { [string]: unknown }
		local quality = CoreRules.quality(data.Quality, CoreConfig)
		forgePanel.setStatus(
			`Crafted {coreName(data.Core)} ({quality}%). Socket it from the bag's Cores screen.`,
			false
		)
	elseif kind == "CraftRefused" then
		local reason = reasonOf(payload)
		if forgePanel then
			forgePanel.setStatus(reason and CRAFT_REFUSAL_TEXT[reason] or "The Forge refused that.", true)
		end
	elseif kind == "Rerolled" then
		if type(payload) ~= "table" or not forgePanel then
			return
		end
		local data = payload :: { [string]: unknown }
		local old = CoreRules.quality(data.Old, CoreConfig)
		local quality = CoreRules.quality(data.Quality, CoreConfig)
		forgePanel.setStatus(`{coreName(data.Core)}: {old}% → {quality}%`, false)
	elseif kind == "RerollRefused" then
		local reason = reasonOf(payload)
		if forgePanel then
			forgePanel.setStatus(reason and REROLL_REFUSAL_TEXT[reason] or "The Forge refused that.", true)
		end
	end
end

-- Closes a screen when the player has walked away from its shop.
local function watchDistance()
	while true do
		task.wait(DISTANCE_CHECK_SECONDS)
		for name, screen in screens do
			local view = screen.panel
			local target = screen.counter
			if view and target and view.isOpen() then
				local character = localPlayer.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				local far = not root
					or not root:IsA("BasePart")
					or (root.Position - target.Position).Magnitude > screen.range
				if far then
					setOpen(name, false)
				end
			end
		end
	end
end

local function findCounters()
	local overworld = workspace:WaitForChild("Overworld", WORLD_WAIT_SECONDS)
	local folder = overworld and overworld:WaitForChild("Shops", WORLD_WAIT_SECONDS)
	for _, screen in screens do
		local found = folder and folder:WaitForChild(screen.part, WORLD_WAIT_SECONDS)
		if found and found:IsA("BasePart") then
			screen.counter = found
		end
	end
end

local function refreshScale(camera: Camera)
	local viewport = camera.ViewportSize
	local shortSide = math.min(viewport.X, viewport.Y)
	for _, screen in screens do
		if screen.panel then
			screen.panel.setScale(if shortSide <= SMALL_SCREEN_MAX_AXIS then SMALL_SCREEN_SCALE else 1)
		end
	end
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function ShopController:Init()
	for name in screens do
		Windows.register(name, function()
			setOpen(name, false)
		end)
	end
end

-- Runs once after every controller has finished Init(). Connect events and start loops here.
function ShopController:Start()
	request = Remotes.get("CraftingRequest")
	stateSync = Remotes.get("PlayerStateSync")

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "Shops"
	screenGui.ResetOnSpawn = false
	-- Above the HUD, like the bag.
	screenGui.DisplayOrder = 5
	screenGui.Parent = localPlayer:WaitForChild("PlayerGui")

	local market = MarketPanel.create(screenGui, {
		onClose = function()
			setOpen("Market", false)
		end,
		onSell = function(materialType: string, amount: number)
			request:FireServer("Sell", materialType, amount)
		end,
	})
	marketPanel = market
	screens.Market.panel = market

	local forge = ForgePanel.create(screenGui, {
		onClose = function()
			setOpen("Forge", false)
		end,
		onCraft = function(coreType: string)
			request:FireServer("Craft", coreType)
		end,
		onReroll = function()
			request:FireServer("Reroll")
		end,
	})
	forgePanel = forge
	screens.Forge.panel = forge

	stateSync.OnClientEvent:Connect(onStateSync)

	task.spawn(function()
		findCounters()
		watchDistance()
	end)

	if not workspace.CurrentCamera then
		workspace:GetPropertyChangedSignal("CurrentCamera"):Wait()
	end
	local camera = workspace.CurrentCamera :: Camera
	refreshScale(camera)
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		refreshScale(camera)
	end)
end

return ShopController
