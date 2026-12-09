--!strict
--[[
	ShopController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.ShopController (ModuleScript)
	File:        src/client/Controllers/ShopController.luau

	The Market screen (GDD §17.8, P5-M1). The player walks to the Market counter in the Hunter
	Hub and uses its prompt ("Sell materials"); the server answers with
	PlayerStateSync("OpenShop", { Shop = "Market" }) and this opens Hud.MarketPanel.

	  - Gold and materials come from the inventory message (PlayerStateSync "Inventory").
	  - "Sell 1" / "Sell all" send CraftingRequest("Sell", materialType, amount). The server
	    decides; its answer is PlayerStateSync("Sold", { Material, Amount, Earned, Gold }) or
	    ("SellRefused", { Reason }), shown on the screen's status line.
	  - The screen closes when the player walks away from the counter (the server would refuse
	    sales from there anyway) or presses X. Opening it closes the other windows.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local ItemConfig = require(ReplicatedStorage.Shared.Config.ItemConfig)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local MarketPanel = require(script.Parent.Parent.Hud.MarketPanel)
local Windows = require(script.Parent.Parent.Hud.Windows)

local localPlayer = Players.LocalPlayer

local WINDOW_NAME = "Market"
local MAX_TEXT = 64
local DISTANCE_CHECK_SECONDS = 0.5
local WORLD_WAIT_SECONDS = 10
-- Same rule as the other screens: smaller on screens whose shorter side is at most this.
local SMALL_SCREEN_MAX_AXIS = 500
local SMALL_SCREEN_SCALE = 0.8

local REFUSAL_TEXT: { [string]: string } = {
	TooFar = "Too far from the Market. Walk back to the counter.",
	NotEnough = "You don't have that many.",
	GoldFull = `You can't carry more {EconomyConfig.CurrencyName}.`,
}

local request: RemoteEvent
local stateSync: RemoteEvent
local panel: MarketPanel.Panel? = nil
local current: MarketPanel.View = { Gold = 0, Materials = {} }
local counter: BasePart? = nil

local ShopController = {}

local function isWhole(value: unknown): boolean
	return type(value) == "number" and value >= 0 and value % 1 == 0 and value < 2 ^ 53
end

-- Gold and materials from the inventory message (it comes from our own server, but a wrong
-- shape must not break the screen).
local function readView(payload: unknown): MarketPanel.View?
	if type(payload) ~= "table" then
		return nil
	end
	local data = payload :: { [string]: unknown }
	local materials = {}
	if type(data.Materials) == "table" then
		for materialType, amount in data.Materials :: { [unknown]: unknown } do
			if type(materialType) == "string" and #materialType <= MAX_TEXT and isWhole(amount) then
				materials[materialType] = amount :: number
			end
		end
	end
	return { Gold = if isWhole(data.Gold) then data.Gold :: number else 0, Materials = materials }
end

local function materialName(materialType: unknown): string
	local def = if type(materialType) == "string" then ItemConfig.Materials[materialType] else nil
	return if def then def.DisplayName else "materials"
end

local function setOpen(open: boolean)
	local view = panel
	if not view then
		return
	end
	view.setOpen(open)
	if open then
		Windows.opened(WINDOW_NAME)
		view.update(current)
		view.setStatus("Choose what to sell.", false)
		if string.sub(UserInputService:GetLastInputType().Name, 1, 7) == "Gamepad" then
			GuiService.SelectedObject = view.firstButton()
		end
	elseif view.contains(GuiService.SelectedObject) then
		GuiService.SelectedObject = nil
	end
end

local function onStateSync(kind: unknown, payload: unknown)
	local view = panel
	if not view then
		return
	end
	if kind == "Inventory" then
		local read = readView(payload)
		if read then
			current = read
			view.update(read)
			if view.isOpen() and GuiService.SelectedObject == nil then
				if string.sub(UserInputService:GetLastInputType().Name, 1, 7) == "Gamepad" then
					GuiService.SelectedObject = view.firstButton()
				end
			end
		end
	elseif kind == "OpenShop" then
		if type(payload) == "table" and (payload :: { [string]: unknown }).Shop == "Market" then
			setOpen(true)
		end
	elseif kind == "Sold" then
		if type(payload) ~= "table" then
			return
		end
		local data = payload :: { [string]: unknown }
		local amount = if isWhole(data.Amount) then data.Amount :: number else 0
		local earned = if isWhole(data.Earned) then data.Earned :: number else 0
		view.setStatus(`Sold {amount} {materialName(data.Material)} for {earned} {EconomyConfig.CurrencyName}`, false)
	elseif kind == "SellRefused" then
		local reason = if type(payload) == "table" then (payload :: { [string]: unknown }).Reason else nil
		local message = if type(reason) == "string" then REFUSAL_TEXT[reason] else nil
		view.setStatus(message or "The Market refused that.", true)
	end
end

-- Closes the screen when the player has walked away from the counter.
local function watchDistance()
	while true do
		task.wait(DISTANCE_CHECK_SECONDS)
		local view = panel
		local target = counter
		if view and target and view.isOpen() then
			local character = localPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local far = not root
				or not root:IsA("BasePart")
				or (root.Position - target.Position).Magnitude > EconomyConfig.MarketRange
			if far then
				setOpen(false)
			end
		end
	end
end

local function findCounter()
	local overworld = workspace:WaitForChild("Overworld", WORLD_WAIT_SECONDS)
	local shops = overworld and overworld:WaitForChild("Shops", WORLD_WAIT_SECONDS)
	local found = shops and shops:WaitForChild("MarketCounter", WORLD_WAIT_SECONDS)
	if found and found:IsA("BasePart") then
		counter = found
	end
end

local function refreshScale(camera: Camera)
	local viewport = camera.ViewportSize
	local shortSide = math.min(viewport.X, viewport.Y)
	if panel then
		panel.setScale(if shortSide <= SMALL_SCREEN_MAX_AXIS then SMALL_SCREEN_SCALE else 1)
	end
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function ShopController:Init()
	Windows.register(WINDOW_NAME, function()
		setOpen(false)
	end)
end

-- Runs once after every controller has finished Init(). Connect events and start loops here.
function ShopController:Start()
	request = Remotes.get("CraftingRequest")
	stateSync = Remotes.get("PlayerStateSync")

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "Market"
	screenGui.ResetOnSpawn = false
	-- Above the HUD, like the bag.
	screenGui.DisplayOrder = 5
	screenGui.Parent = localPlayer:WaitForChild("PlayerGui")

	panel = MarketPanel.create(screenGui, {
		onClose = function()
			setOpen(false)
		end,
		onSell = function(materialType: string, amount: number)
			request:FireServer("Sell", materialType, amount)
		end,
	})
	stateSync.OnClientEvent:Connect(onStateSync)

	task.spawn(function()
		findCounter()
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
