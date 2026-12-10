--!strict
--[[
	MenuWindow (client, used by QuestController and SettingsController)
	Roblox path: StarterPlayer.StarterPlayerScripts.Hud.MenuWindow (ModuleScript)
	File:        src/client/Hud/MenuWindow.luau

	A menu button on the right edge and the simple window it opens (GDD §13, P7-M4): a title, a
	close button and a list that scrolls. It only draws and reports clicks.

	The first column of menu buttons ("Stats", "Bag", "Party") is 12 px from the right edge.
	These buttons are a second column just left of it, so they stay clear of the touch buttons
	(bottom right) and the top bar on small phones. MenuRow 0 is level with "Stats", 1 with "Bag".

	  local window = MenuWindow.create(screenGui, {
	      Name = "QuestLog", Title = "Quests", MenuLabel = "Quests", MenuRow = 0,
	      Size = Vector2.new(360, 300),
	  }, {
	      onMenuButton = function(input) end,   -- the menu button was pressed
	      onClose = function() end,             -- the close button was pressed
	  })
	  MenuWindow.label(window.list, 1, "Some text", Color3.new(1, 1, 1), 16, true)
	  window.setOpen(true)
]]

local MenuWindow = {}

export type Options = {
	Name: string,
	Title: string,
	MenuLabel: string,
	MenuRow: number,
	Size: Vector2,
}

export type Callbacks = {
	onMenuButton: (input: InputObject) -> (),
	onClose: () -> (),
}

export type Window = {
	-- Content goes here, top to bottom by LayoutOrder. clear() removes it.
	list: ScrollingFrame,
	closeButton: TextButton,
	setOpen: (open: boolean) -> (),
	isOpen: () -> boolean,
	setMenuVisible: (visible: boolean) -> (),
	setScale: (scale: number) -> (),
	clear: () -> (),
	contains: (object: Instance?) -> boolean,
}

-- Same size and spacing as the first column (StatsPanel, InventoryPanel, PartyPanel).
local MENU_SIZE = Vector2.new(76, 40)
local MENU_EDGE = 12
local MENU_GAP = 8
local MENU_ROW_HEIGHT = 48
local PADDING = 12
local TITLE_HEIGHT = 32

local PANEL_COLOR = Color3.fromRGB(16, 18, 26)
local BUTTON_COLOR = Color3.fromRGB(46, 52, 74)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local SCROLL_COLOR = Color3.fromRGB(120, 125, 140)

local function corner(parent: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

function MenuWindow.button(parent: Instance, name: string, label: string, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.BackgroundColor3 = color
	b.BorderSizePixel = 0
	b.AutoButtonColor = true
	b.Font = Enum.Font.BuilderSansBold
	b.TextSize = 18
	b.TextColor3 = TEXT_COLOR
	b.Text = label
	corner(b, 6)
	b.Parent = parent
	return b
end

-- A line of text in a list: full width, wrapped, as tall as its text.
function MenuWindow.label(
	parent: Instance,
	order: number,
	text: string,
	color: Color3,
	size: number,
	bold: boolean
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = "Line" .. order
	label.LayoutOrder = order
	label.Size = UDim2.new(1, -10, 0, 0) -- room for the scroll bar
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.BackgroundTransparency = 1
	label.Font = if bold then Enum.Font.BuilderSansBold else Enum.Font.BuilderSans
	label.TextSize = size
	label.TextColor3 = color
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = text
	label.Parent = parent
	return label
end

function MenuWindow.create(screenGui: ScreenGui, options: Options, callbacks: Callbacks): Window
	local menuY = -MENU_ROW_HEIGHT * options.MenuRow
	local menu = Instance.new("Frame")
	menu.Name = options.Name .. "Menu"
	menu.AnchorPoint = Vector2.new(1, 0.5)
	menu.Position = UDim2.new(1, -(MENU_EDGE + MENU_SIZE.X + MENU_GAP), 0.4, menuY)
	menu.Size = UDim2.fromOffset(MENU_SIZE.X, MENU_SIZE.Y)
	menu.BackgroundTransparency = 1
	menu.Visible = false
	menu.Parent = screenGui
	local menuScale = Instance.new("UIScale")
	menuScale.Parent = menu
	local menuButton = MenuWindow.button(menu, options.Name .. "Button", options.MenuLabel, BUTTON_COLOR)
	menuButton.Size = UDim2.fromScale(1, 1)
	menuButton.BackgroundTransparency = 0.15
	menuButton.TextSize = if #options.MenuLabel > 6 then 16 else 18
	menuButton.Activated:Connect(function(input: InputObject)
		callbacks.onMenuButton(input)
	end)

	local window = Instance.new("Frame")
	window.Name = options.Name
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromOffset(options.Size.X, options.Size.Y)
	window.BackgroundColor3 = PANEL_COLOR
	window.BackgroundTransparency = 0.08
	window.BorderSizePixel = 0
	-- Catch clicks and touches on the window's background, so they do not reach the game.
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

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(1, -40, 0, TITLE_HEIGHT)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.BuilderSansBold
	title.TextSize = 22
	title.TextColor3 = TEXT_COLOR
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = options.Title
	title.Parent = inner

	local close = MenuWindow.button(inner, "Close", "X", BUTTON_COLOR)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.fromScale(1, 0)
	close.Size = UDim2.fromOffset(TITLE_HEIGHT + 4, TITLE_HEIGHT)
	-- While the window is open the mouse is free, even in Shift Lock or first person.
	close.Modal = true
	close.Activated:Connect(function()
		callbacks.onClose()
	end)

	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.Position = UDim2.fromOffset(0, TITLE_HEIGHT + 8)
	list.Size = UDim2.new(1, 0, 1, -(TITLE_HEIGHT + 8))
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.ScrollBarImageColor3 = SCROLL_COLOR
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.CanvasSize = UDim2.fromOffset(0, 0)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = inner
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = list

	local result: Window = {
		list = list,
		closeButton = close,

		setOpen = function(open: boolean)
			window.Visible = open
		end,

		isOpen = function(): boolean
			return window.Visible
		end,

		setMenuVisible = function(visible: boolean)
			menu.Visible = visible
		end,

		setScale = function(scale: number)
			menuScale.Scale = scale
			windowScale.Scale = scale
			-- Keep the same gap to the scaled first column.
			menu.Position = UDim2.new(1, -(MENU_EDGE + (MENU_SIZE.X + MENU_GAP) * scale), 0.4, menuY)
		end,

		clear = function()
			for _, child in list:GetChildren() do
				if child ~= layout then
					child:Destroy()
				end
			end
		end,

		contains = function(object: Instance?): boolean
			return object ~= nil and object:IsDescendantOf(window)
		end,
	}
	return result
end

return MenuWindow
