--!strict
--[[
	InventoryController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.InventoryController (ModuleScript)
	File:        src/client/Controllers/InventoryController.luau

	The bag screen (GDD §10, §13, P2-M4): shows the player's items and equipment and sends
	equip / unequip requests. It never changes items itself: the server checks every request
	and sends the result back through PlayerStateSync ("Inventory", { Items, Equipped,
	MaxItems, Materials }).

	Opening and closing is the "ToggleInventory" action (InputConfig): B on a keyboard,
	D-pad right on a controller, and the "Bag" button on the screen.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local InputController = require(script.Parent.InputController)
local InventoryPanel = require(script.Parent.Parent.Hud.InventoryPanel)
local Windows = require(script.Parent.Parent.Hud.Windows)

local localPlayer = Players.LocalPlayer

local WINDOW_NAME = "Bag"
-- Same rule as the HUD: smaller on screens whose shorter side is at most this.
local SMALL_SCREEN_MAX_AXIS = 500
local SMALL_SCREEN_SCALE = 0.8
-- Longest item Id or type accepted from the server's message (a GUID is 36 characters).
local MAX_TEXT = 64

local request: RemoteEvent
local stateSync: RemoteEvent
local panel: InventoryPanel.Panel? = nil
local current: InventoryPanel.View? = nil
local openedWithGamepad = false

local InventoryController = {}

-- Checks the shape of the server's inventory message (it comes from our own server, but a
-- wrong shape must not break the screen).
local function readView(payload: unknown): InventoryPanel.View?
	if type(payload) ~= "table" then
		return nil
	end
	local data = payload :: { [string]: unknown }
	local rawItems, rawEquipped, maxItems = data.Items, data.Equipped, data.MaxItems
	if type(rawItems) ~= "table" or type(rawEquipped) ~= "table" or type(maxItems) ~= "number" then
		return nil
	end
	local function isText(value: unknown): boolean
		return type(value) == "string" and #value > 0 and #value <= MAX_TEXT
	end
	local items = {}
	for _, entry in rawItems :: { unknown } do
		if type(entry) == "table" then
			local item = entry :: { [string]: unknown }
			if isText(item.Id) and isText(item.Type) then
				table.insert(items, { Id = item.Id :: string, Type = item.Type :: string })
			end
		end
	end
	local equipped = {}
	for slot, id in rawEquipped :: { [unknown]: unknown } do
		if isText(slot) and isText(id) then
			equipped[slot :: string] = id :: string
		end
	end
	-- Materials (P3a-M4): type → whole count above 0.
	local materials = {}
	if type(data.Materials) == "table" then
		for materialType, amount in data.Materials :: { [unknown]: unknown } do
			if isText(materialType) and type(amount) == "number" and amount > 0 and amount % 1 == 0 then
				materials[materialType :: string] = amount :: number
			end
		end
	end
	return { Items = items, Equipped = equipped, MaxItems = maxItems, Materials = materials }
end

local function selectFirstButton()
	local view = panel
	if view and view.isOpen() and openedWithGamepad then
		GuiService.SelectedObject = view.firstButton()
	end
end

local function setOpen(open: boolean, source: InputController.Source?)
	local view = panel
	if not view then
		return
	end
	view.setOpen(open)
	if open then
		Windows.opened(WINDOW_NAME)
		openedWithGamepad = source == "Gamepad"
		selectFirstButton()
	elseif view.contains(GuiService.SelectedObject) then
		GuiService.SelectedObject = nil
	end
end

local function onStateSync(kind: unknown, payload: unknown)
	if kind ~= "Inventory" then
		return
	end
	local view = readView(payload)
	local ui = panel
	if not view or not ui then
		return
	end
	current = view
	ui.setMenuVisible(true)
	ui.update(view)
	-- The rows were rebuilt, so a selected Equip button may be gone.
	if GuiService.SelectedObject == nil then
		selectFirstButton()
	end
end

local function sourceOf(input: InputObject): InputController.Source
	local kind = input.UserInputType
	if kind == Enum.UserInputType.Touch then
		return "Touch"
	elseif string.sub(kind.Name, 1, 7) == "Gamepad" then
		return "Gamepad"
	end
	return "KeyboardMouse"
end

local function refreshScale(camera: Camera)
	local viewport = camera.ViewportSize
	local shortSide = math.min(viewport.X, viewport.Y)
	if panel then
		panel.setScale(if shortSide <= SMALL_SCREEN_MAX_AXIS then SMALL_SCREEN_SCALE else 1)
	end
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function InventoryController:Init()
	InputController:BindAction("ToggleInventory", function(source: InputController.Source)
		-- Nothing to show before the panel exists and the server has sent the items.
		local view = panel
		if not view or not current then
			return
		end
		setOpen(not view.isOpen(), source)
	end)
	Windows.register(WINDOW_NAME, function()
		setOpen(false, nil)
	end)
end

-- Runs once after every controller has finished Init(). Connect events and start loops here.
function InventoryController:Start()
	request = Remotes.get("InventoryRequest")
	stateSync = Remotes.get("PlayerStateSync")

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "Bag"
	screenGui.ResetOnSpawn = false
	-- Above the HUD (DisplayOrder 0), so the open panel covers it.
	screenGui.DisplayOrder = 5
	screenGui.Parent = localPlayer:WaitForChild("PlayerGui")

	panel = InventoryPanel.create(screenGui, {
		onMenuButton = function(input: InputObject)
			-- Like the touch buttons: screen buttons go through the input layer (GDD §13).
			InputController:Trigger("ToggleInventory", sourceOf(input), "BagButton")
		end,
		onClose = function()
			setOpen(false, nil)
		end,
		onEquip = function(itemId: string)
			request:FireServer("Equip", itemId)
		end,
		onUnequip = function(slot: string)
			request:FireServer("Unequip", slot)
		end,
	})

	stateSync.OnClientEvent:Connect(onStateSync)
	-- Ask once, in case the server sent the items before this listener existed.
	request:FireServer("Sync")

	if not workspace.CurrentCamera then
		workspace:GetPropertyChangedSignal("CurrentCamera"):Wait()
	end
	local camera = workspace.CurrentCamera :: Camera
	refreshScale(camera)
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		refreshScale(camera)
	end)
end

return InventoryController
