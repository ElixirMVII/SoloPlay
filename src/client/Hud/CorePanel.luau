--!strict
--[[
	CorePanel (client, used by InventoryController)
	Roblox path: StarterPlayer.StarterPlayerScripts.Hud.CorePanel (ModuleScript)
	File:        src/client/Hud/CorePanel.luau

	The Monster Core screen (GDD §24, P4-M4): the weapon's one socket, what the socketed Core
	does, and every owned Core with a "Socket" button. P5-M3: each Core shows its quality, and
	its numbers are scaled by it (CoreRules.scaled). It only draws what it is told and
	reports clicks; InventoryController sends the requests and the server decides.

	  local panel = CorePanel.create(screenGui, {
	      onClose = function() end,
	      onSocket = function(coreId) end,
	      onUnsocket = function() end,
	  })
	  panel.update({ Cores = { { Id = "...", Type = "EchoCore", Quality = 100 } }, SocketedCore = "...",
	      MaxCores = 50 })
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CoreConfig = require(ReplicatedStorage.Shared.Config.CoreConfig)
local CoreRules = require(ReplicatedStorage.Shared.Inventory.CoreRules)

local CorePanel = {}

export type View = {
	Cores: { CoreRules.Core },
	SocketedCore: string?,
	MaxCores: number,
}

export type Callbacks = {
	onClose: () -> (),
	onSocket: (coreId: string) -> (),
	onUnsocket: () -> (),
}

export type Panel = {
	setOpen: (open: boolean) -> (),
	isOpen: () -> boolean,
	update: (view: View) -> (),
	setScale: (scale: number) -> (),
	-- The first button worth pressing (a Socket button), else the close button.
	firstButton: () -> GuiButton,
	contains: (object: Instance?) -> boolean,
}

local WIDTH = 420
local PADDING = 12
local TITLE_HEIGHT = 32
local ROW_HEIGHT = 46
local ROW_GAP = 6
local LINE_HEIGHT = 22
local DESCRIPTION_HEIGHT = 36
local VISIBLE_ROWS = 4
local ACTION_WIDTH = 84

local PANEL_COLOR = Color3.fromRGB(16, 18, 26)
local ROW_COLOR = Color3.fromRGB(32, 36, 50)
local SOCKET_ROW_COLOR = Color3.fromRGB(44, 34, 60)
local BUTTON_COLOR = Color3.fromRGB(46, 52, 74)
local SOCKET_COLOR = Color3.fromRGB(120, 80, 190)
local REMOVE_COLOR = Color3.fromRGB(150, 80, 70)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local DIM_TEXT_COLOR = Color3.fromRGB(170, 175, 190)
local CORE_COLOR = Color3.fromRGB(205, 160, 255)
local TAG_COLOR = Color3.fromRGB(240, 200, 70)

local catalog: CoreRules.Catalog = CoreConfig.Cores :: any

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

-- A row with a name (top line), a detail (bottom line) and room for a button on the right.
local function row(parent: GuiObject, name: string, color: Color3): (Frame, TextLabel, TextLabel)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	corner(frame, 6)
	frame.Parent = parent
	local title = text(frame, "Title", 16, TEXT_COLOR)
	title.Position = UDim2.fromOffset(10, 4)
	title.Size = UDim2.new(1, -(ACTION_WIDTH + 20), 0, 20)
	local detail = text(frame, "Detail", 13, DIM_TEXT_COLOR)
	detail.Position = UDim2.fromOffset(10, 24)
	detail.Size = UDim2.new(1, -(ACTION_WIDTH + 20), 0, 18)
	return frame, title, detail
end

local function actionSlot(frame: Frame, target: GuiObject)
	target.AnchorPoint = Vector2.new(1, 0.5)
	target.Position = UDim2.new(1, -6, 0.5, 0)
	target.Size = UDim2.fromOffset(ACTION_WIDTH, ROW_HEIGHT - 12)
	target.Parent = frame
end

function CorePanel.create(screenGui: ScreenGui, callbacks: Callbacks): Panel
	local listHeight = VISIBLE_ROWS * (ROW_HEIGHT + ROW_GAP)
	local height = PADDING * 2 + TITLE_HEIGHT + ROW_HEIGHT + ROW_GAP + DESCRIPTION_HEIGHT + LINE_HEIGHT + listHeight
	local window = Instance.new("Frame")
	window.Name = "CorePanel"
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
	title.Size = UDim2.new(1, -40, 0, TITLE_HEIGHT)
	title.Text = "Monster Cores"

	local close = button(inner, "Close", "X", BUTTON_COLOR)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.fromScale(1, 0)
	close.Size = UDim2.fromOffset(TITLE_HEIGHT + 4, TITLE_HEIGHT)
	close.TextSize = 18
	-- While the screen is open the mouse is free, even in Shift Lock or first person.
	close.Modal = true
	close.Activated:Connect(function()
		callbacks.onClose()
	end)

	-- The weapon's socket.
	local y = TITLE_HEIGHT
	local socketFrame, socketTitle, socketDetail = row(inner, "Socket", SOCKET_ROW_COLOR)
	socketFrame.Position = UDim2.fromOffset(0, y)
	local remove = button(socketFrame, "Remove", "Remove", REMOVE_COLOR)
	actionSlot(socketFrame, remove)
	remove.Activated:Connect(function()
		if remove.Visible then
			callbacks.onUnsocket()
		end
	end)
	y += ROW_HEIGHT + ROW_GAP

	local description = text(inner, "Description", 14, DIM_TEXT_COLOR)
	description.Position = UDim2.fromOffset(4, y)
	description.Size = UDim2.new(1, -8, 0, DESCRIPTION_HEIGHT)
	description.TextWrapped = true
	description.TextTruncate = Enum.TextTruncate.None
	description.TextYAlignment = Enum.TextYAlignment.Top
	y += DESCRIPTION_HEIGHT

	local header = text(inner, "Header", 15, DIM_TEXT_COLOR)
	header.Position = UDim2.fromOffset(0, y)
	header.Size = UDim2.new(1, 0, 0, LINE_HEIGHT)
	y += LINE_HEIGHT

	-- The Core list scrolls when there are more Cores than fit.
	local list = Instance.new("ScrollingFrame")
	list.Name = "Cores"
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
	empty.TextWrapped = true
	empty.TextTruncate = Enum.TextTruncate.None
	empty.Text = "No Cores yet. Clear the Tutorial Gate in the Hunter Hub."

	local coreRows: { Frame } = {}
	local socketButtons: { TextButton } = {}

	local panel: Panel = {
		setOpen = function(open: boolean)
			window.Visible = open
		end,

		isOpen = function(): boolean
			return window.Visible
		end,

		update = function(view: View)
			local socketed = CoreRules.socketedCore(view.Cores, view.SocketedCore, catalog)
			local socketedDef = if socketed then catalog[socketed.Type] else nil
			if socketed and socketedDef then
				local quality = CoreRules.quality(socketed.Quality, CoreConfig)
				socketTitle.Text = `Socket: {socketedDef.DisplayName}  ·  {quality}%`
				socketTitle.TextColor3 = CORE_COLOR
				socketDetail.Text = CoreRules.detail(CoreRules.scaled(socketedDef, quality))
				description.Text = socketedDef.Description
			else
				socketTitle.Text = "Socket: Empty"
				socketTitle.TextColor3 = DIM_TEXT_COLOR
				socketDetail.Text = "Socket a Core below to change how your weapon plays."
				description.Text = ""
			end
			remove.Visible = view.SocketedCore ~= nil
			header.Text = `Cores ({#view.Cores} / {view.MaxCores})`

			for _, old in coreRows do
				old:Destroy()
			end
			table.clear(coreRows)
			table.clear(socketButtons)
			empty.Visible = #view.Cores == 0

			for order, core in CoreRules.sorted(view.Cores, CoreConfig.Order :: any) do
				local def = catalog[core.Type]
				local frame, coreTitle, detail = row(list, "Core" .. order, ROW_COLOR)
				frame.LayoutOrder = order
				if def then
					local quality = CoreRules.quality(core.Quality, CoreConfig)
					coreTitle.Text = `{def.DisplayName}  ·  {quality}%`
					coreTitle.TextColor3 = CORE_COLOR
					detail.Text = CoreRules.detail(CoreRules.scaled(def, quality))
				else
					-- A type removed from CoreConfig: kept, but it does nothing.
					coreTitle.Text = "Unknown Core"
					coreTitle.TextColor3 = DIM_TEXT_COLOR
					detail.Text = core.Type
				end
				if core.Id == view.SocketedCore then
					local tag = text(frame, "Socketed", 14, TAG_COLOR)
					tag.TextXAlignment = Enum.TextXAlignment.Center
					tag.Text = "Socketed"
					actionSlot(frame, tag)
				elseif def then
					local socket = button(frame, "Socket", "Socket", SOCKET_COLOR)
					actionSlot(frame, socket)
					local coreId = core.Id
					socket.Activated:Connect(function()
						callbacks.onSocket(coreId)
					end)
					table.insert(socketButtons, socket)
				end
				table.insert(coreRows, frame)
			end
		end,

		setScale = function(value: number)
			windowScale.Scale = value
		end,

		firstButton = function(): GuiButton
			return socketButtons[1] or close
		end,

		contains = function(object: Instance?): boolean
			return object ~= nil and object:IsDescendantOf(window)
		end,
	}
	return panel
end

return CorePanel
