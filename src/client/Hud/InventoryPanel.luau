--!strict
--[[
	InventoryPanel (client, used by InventoryController)
	Roblox path: StarterPlayer.StarterPlayerScripts.Hud.InventoryPanel (ModuleScript)
	File:        src/client/Hud/InventoryPanel.luau

	The bag screen (GDD §13, P2-M4) and the "Bag" button that opens it. It only draws what it
	is told and reports clicks; InventoryController sends the requests.

	  local panel = InventoryPanel.create(screenGui, {
	      onMenuButton = function(input) end,
	      onClose = function() end,
	      onEquip = function(itemId) end,
	      onUnequip = function(slot) end,
	      onCoresButton = function(input) end,   -- P4-M4: the "Cores" button at the top
	  })
	  panel.update({ Items = { { Id = "...", Type = "HunterBlade" } }, Equipped = { Weapon = "..." }, MaxItems = 60,
	      Materials = { MagicStone = 3 } })
	P3a-M4: a line under the equipment totals lists the player's crafting materials.
	P5-M1: the same line starts with the player's Gold.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local ItemConfig = require(ReplicatedStorage.Shared.Config.ItemConfig)
local InventoryRules = require(ReplicatedStorage.Shared.Inventory.InventoryRules)

local InventoryPanel = {}

export type View = {
	Items: { InventoryRules.Item },
	Equipped: { [string]: string },
	MaxItems: number,
	Materials: { [string]: number },
	Gold: number, -- P5-M1
}

export type Callbacks = {
	onMenuButton: (input: InputObject) -> (),
	onClose: () -> (),
	onEquip: (itemId: string) -> (),
	onUnequip: (slot: string) -> (),
	onCoresButton: (input: InputObject) -> (),
}

export type Panel = {
	setOpen: (open: boolean) -> (),
	isOpen: () -> boolean,
	setMenuVisible: (visible: boolean) -> (),
	update: (view: View) -> (),
	setScale: (scale: number) -> (),
	-- The first button worth pressing (an Equip button), else the close button.
	firstButton: () -> GuiButton,
	contains: (object: Instance?) -> boolean,
}

-- P6-M9: wider for a third material and the Rare items' two stats.
local WIDTH = 420
local PADDING = 12
local TITLE_HEIGHT = 32
local ROW_HEIGHT = 34
local ROW_GAP = 6
local LINE_HEIGHT = 22
local VISIBLE_ROWS = 4
local ACTION_WIDTH = 84
local CORES_BUTTON_WIDTH = 72

local PANEL_COLOR = Color3.fromRGB(16, 18, 26)
local ROW_COLOR = Color3.fromRGB(32, 36, 50)
local BUTTON_COLOR = Color3.fromRGB(46, 52, 74)
local EQUIP_COLOR = Color3.fromRGB(70, 150, 90)
local REMOVE_COLOR = Color3.fromRGB(150, 80, 70)
local CORES_COLOR = Color3.fromRGB(120, 80, 190)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local DIM_TEXT_COLOR = Color3.fromRGB(170, 175, 190)
local TOTALS_COLOR = Color3.fromRGB(240, 200, 70)
local MATERIALS_COLOR = Color3.fromRGB(150, 210, 230)

-- Name colours by rarity (GDD §10).
local RARITY_COLORS: { [string]: Color3 } = {
	Common = Color3.fromRGB(210, 210, 210),
	Uncommon = Color3.fromRGB(100, 210, 120),
	Rare = Color3.fromRGB(90, 160, 255),
	Epic = Color3.fromRGB(185, 110, 255),
	Legendary = Color3.fromRGB(255, 170, 60),
}

local config: InventoryRules.Config = ItemConfig :: any

local function corner(parent: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function text(parent: GuiObject, name: string, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.BuilderSansBold
	label.TextSize = size
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Parent = parent
	return label
end

local function button(parent: GuiObject, name: string, label: string, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.BackgroundColor3 = color
	b.BorderSizePixel = 0
	b.AutoButtonColor = true
	b.Font = Enum.Font.BuilderSansBold
	b.TextSize = 16
	b.TextColor3 = TEXT_COLOR
	b.Text = label
	corner(b, 6)
	b.Parent = parent
	return b
end

-- A row frame with a name (left), a detail line (middle) and room for a button (right).
local function row(parent: GuiObject, name: string): (Frame, TextLabel, TextLabel)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
	frame.BackgroundColor3 = ROW_COLOR
	frame.BorderSizePixel = 0
	corner(frame, 6)
	frame.Parent = parent
	local title = text(frame, "Title", 16, TEXT_COLOR)
	title.Position = UDim2.fromOffset(10, 0)
	title.Size = UDim2.new(0.5, -10, 1, 0)
	local detail = text(frame, "Detail", 13, DIM_TEXT_COLOR)
	detail.Position = UDim2.fromScale(0.5, 0)
	detail.Size = UDim2.new(0.5, -(ACTION_WIDTH + 6), 1, 0)
	return frame, title, detail
end

local function nameAndColor(item: InventoryRules.Item?): (string, Color3, string)
	if not item then
		return "Empty", DIM_TEXT_COLOR, ""
	end
	local def = InventoryRules.definition(item, config)
	if not def then
		-- A type removed from ItemConfig: kept in the bag, but it does nothing.
		return "Unknown item", DIM_TEXT_COLOR, item.Type
	end
	return def.DisplayName, RARITY_COLORS[def.Rarity] or TEXT_COLOR, InventoryRules.describe(def)
end

function InventoryPanel.create(screenGui: ScreenGui, callbacks: Callbacks): Panel
	-- The "Bag" button: right edge, just above the "Stats" button.
	local menu = Instance.new("Frame")
	menu.Name = "BagMenu"
	menu.AnchorPoint = Vector2.new(1, 0.5)
	menu.Position = UDim2.new(1, -12, 0.4, -48)
	menu.Size = UDim2.fromOffset(76, 40)
	menu.BackgroundTransparency = 1
	menu.Visible = false
	menu.Parent = screenGui
	local menuScale = Instance.new("UIScale")
	menuScale.Parent = menu
	local menuButton = button(menu, "BagButton", "Bag", BUTTON_COLOR)
	menuButton.Size = UDim2.fromScale(1, 1)
	menuButton.BackgroundTransparency = 0.15
	menuButton.TextSize = 18
	menuButton.Activated:Connect(function(input: InputObject)
		callbacks.onMenuButton(input)
	end)

	-- The bag screen, in the middle of the screen.
	local equippedHeight = #config.Slots * (ROW_HEIGHT + ROW_GAP)
	local listHeight = VISIBLE_ROWS * (ROW_HEIGHT + ROW_GAP)
	local height = PADDING * 2 + TITLE_HEIGHT + equippedHeight + LINE_HEIGHT * 3 + listHeight
	local window = Instance.new("Frame")
	window.Name = "InventoryPanel"
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromOffset(WIDTH, height)
	window.BackgroundColor3 = PANEL_COLOR
	window.BackgroundTransparency = 0.08
	window.BorderSizePixel = 0
	window.Active = true
	window.Visible = false
	corner(window, 10)
	window.Parent = screenGui
	local windowScale = Instance.new("UIScale")
	windowScale.Parent = window

	local inner = Instance.new("Frame")
	inner.Name = "Inner"
	inner.Position = UDim2.fromOffset(PADDING, PADDING)
	inner.Size = UDim2.new(1, -2 * PADDING, 1, -2 * PADDING)
	inner.BackgroundTransparency = 1
	inner.Parent = window

	local title = text(inner, "Title", 22, TEXT_COLOR)
	title.Size = UDim2.new(1, -(CORES_BUTTON_WIDTH + TITLE_HEIGHT + 16), 0, TITLE_HEIGHT)
	title.Text = "Bag"

	-- P4-M4: opens the Monster Core screen (the ToggleCores action).
	local coresButton = button(inner, "CoresButton", "Cores", CORES_COLOR)
	coresButton.AnchorPoint = Vector2.new(1, 0)
	coresButton.Position = UDim2.new(1, -(TITLE_HEIGHT + 10), 0, 0)
	coresButton.Size = UDim2.fromOffset(CORES_BUTTON_WIDTH, TITLE_HEIGHT)
	coresButton.Activated:Connect(function(input: InputObject)
		callbacks.onCoresButton(input)
	end)

	local close = button(inner, "Close", "X", BUTTON_COLOR)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.fromScale(1, 0)
	close.Size = UDim2.fromOffset(TITLE_HEIGHT + 4, TITLE_HEIGHT)
	close.TextSize = 18
	-- While the bag is open the mouse is free, even in Shift Lock or first person.
	close.Modal = true
	close.Activated:Connect(function()
		callbacks.onClose()
	end)

	-- Equipped: one row per slot with a "Remove" button.
	type SlotView = { title: TextLabel, detail: TextLabel, remove: TextButton }
	local slotViews: { [string]: SlotView } = {}
	local y = TITLE_HEIGHT
	for _, slot in config.Slots do
		local frame, slotTitle, detail = row(inner, slot)
		frame.Position = UDim2.fromOffset(0, y)
		local remove = button(frame, "Remove", "Remove", REMOVE_COLOR)
		remove.AnchorPoint = Vector2.new(1, 0)
		remove.Position = UDim2.fromScale(1, 0)
		remove.Size = UDim2.new(0, ACTION_WIDTH, 1, 0)
		remove.Activated:Connect(function()
			if remove.Visible then
				callbacks.onUnequip(slot)
			end
		end)
		slotViews[slot] = { title = slotTitle, detail = detail, remove = remove }
		y += ROW_HEIGHT + ROW_GAP
	end

	local totals = text(inner, "Totals", 15, TOTALS_COLOR)
	totals.Position = UDim2.fromOffset(0, y)
	totals.Size = UDim2.new(1, 0, 0, LINE_HEIGHT)
	y += LINE_HEIGHT
	local materialsLine = text(inner, "Materials", 15, MATERIALS_COLOR)
	materialsLine.Position = UDim2.fromOffset(0, y)
	materialsLine.Size = UDim2.new(1, 0, 0, LINE_HEIGHT)
	y += LINE_HEIGHT
	local header = text(inner, "Header", 15, DIM_TEXT_COLOR)
	header.Position = UDim2.fromOffset(0, y)
	header.Size = UDim2.new(1, 0, 0, LINE_HEIGHT)
	y += LINE_HEIGHT

	-- The item list scrolls when there are more items than fit.
	local list = Instance.new("ScrollingFrame")
	list.Name = "Items"
	list.Position = UDim2.fromOffset(0, y)
	list.Size = UDim2.new(1, 0, 0, listHeight)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.ScrollBarThickness = 6
	list.CanvasSize = UDim2.fromOffset(0, 0)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = inner
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, ROW_GAP)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local empty = text(list, "Empty", 14, DIM_TEXT_COLOR)
	empty.Size = UDim2.new(1, -10, 0, ROW_HEIGHT)
	empty.Text = "No items yet."

	local itemRows: { Frame } = {}
	local equipButtons: { TextButton } = {}

	local panel: Panel = {
		setOpen = function(open: boolean)
			window.Visible = open
		end,

		isOpen = function(): boolean
			return window.Visible
		end,

		setMenuVisible = function(visible: boolean)
			menu.Visible = visible
		end,

		update = function(view: View)
			local equippedIds: { [string]: boolean } = {}
			for slot, slotView in slotViews do
				local id = view.Equipped[slot]
				local item = if id then InventoryRules.find(view.Items, id) else nil
				local name, color, detail = nameAndColor(item)
				slotView.title.Text = string.format("%s: %s", slot, name)
				slotView.title.TextColor3 = if item then color else DIM_TEXT_COLOR
				slotView.detail.Text = detail
				slotView.remove.Visible = item ~= nil
				if id then
					equippedIds[id] = true
				end
			end

			local sum = InventoryRules.totals(view.Items, view.Equipped, config)
			-- P6-M9: Gold moved to this line, so three materials fit on the next one.
			totals.Text = string.format(
				"Attack +%d  ·  Defense +%d  ·  %s %d",
				sum.Attack,
				sum.Defense,
				EconomyConfig.CurrencyName,
				view.Gold
			)
			local parts: { string } = {}
			for _, materialType in ItemConfig.MaterialOrder do
				local def = ItemConfig.Materials[materialType]
				table.insert(parts, string.format("%s %d", def.DisplayName, view.Materials[materialType] or 0))
			end
			materialsLine.Text = table.concat(parts, "  ·  ")
			header.Text = string.format("Items (%d / %d)", #view.Items, view.MaxItems)

			for _, old in itemRows do
				old:Destroy()
			end
			table.clear(itemRows)
			table.clear(equipButtons)
			empty.Visible = #view.Items == 0

			for order, item in InventoryRules.sorted(view.Items, config) do
				local frame, itemTitle, detail = row(list, "Item" .. order)
				frame.LayoutOrder = order
				local name, color, stat = nameAndColor(item)
				local def = InventoryRules.definition(item, config)
				itemTitle.Text = name
				itemTitle.TextColor3 = color
				detail.Text = if def then string.format("%s · %s", def.Slot, stat) else stat
				if equippedIds[item.Id] then
					local tag = text(frame, "Equipped", 14, TOTALS_COLOR)
					tag.AnchorPoint = Vector2.new(1, 0)
					tag.Position = UDim2.fromScale(1, 0)
					tag.Size = UDim2.new(0, ACTION_WIDTH, 1, 0)
					tag.TextXAlignment = Enum.TextXAlignment.Center
					tag.Text = "Equipped"
				elseif def then
					local equip = button(frame, "Equip", "Equip", EQUIP_COLOR)
					equip.AnchorPoint = Vector2.new(1, 0)
					equip.Position = UDim2.fromScale(1, 0)
					equip.Size = UDim2.new(0, ACTION_WIDTH, 1, 0)
					local itemId = item.Id
					equip.Activated:Connect(function()
						callbacks.onEquip(itemId)
					end)
					table.insert(equipButtons, equip)
				end
				table.insert(itemRows, frame)
			end
		end,

		setScale = function(value: number)
			menuScale.Scale = value
			windowScale.Scale = value
		end,

		firstButton = function(): GuiButton
			return equipButtons[1] or close
		end,

		contains = function(object: Instance?): boolean
			return object ~= nil and object:IsDescendantOf(window)
		end,
	}
	return panel
end

return InventoryPanel
