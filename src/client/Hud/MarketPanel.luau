--!strict
--[[
	MarketPanel (client, used by ShopController)
	Roblox path: StarterPlayer.StarterPlayerScripts.Hud.MarketPanel (ModuleScript)
	File:        src/client/Hud/MarketPanel.luau

	The Market screen (GDD §17.8, P5-M1): the player's Gold and one row per material with its
	price and "Sell 1" / "Sell all" buttons. It only draws what it is told and reports clicks;
	ShopController sends the requests and the server decides every sale.

	  local panel = MarketPanel.create(screenGui, {
	      onClose = function() end,
	      onSell = function(materialType, amount) end,
	  })
	  panel.update({ Gold = 120, Materials = { MagicStone = 6 } })
	  panel.setStatus("Sold 6 Magic Stone for 30 Gold", false)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local ItemConfig = require(ReplicatedStorage.Shared.Config.ItemConfig)
local SellRules = require(ReplicatedStorage.Shared.Economy.SellRules)

local MarketPanel = {}

export type View = {
	Gold: number,
	Materials: { [string]: number },
}

export type Callbacks = {
	onClose: () -> (),
	onSell: (materialType: string, amount: number) -> (),
}

export type Panel = {
	setOpen: (open: boolean) -> (),
	isOpen: () -> boolean,
	update: (view: View) -> (),
	setStatus: (message: string, isProblem: boolean) -> (),
	setScale: (scale: number) -> (),
	-- The first Sell button that can be pressed, else the close button.
	firstButton: () -> GuiButton,
	contains: (object: Instance?) -> boolean,
}

local WIDTH = 440
local PADDING = 12
local TITLE_HEIGHT = 32
local LINE_HEIGHT = 24
local ROW_HEIGHT = 46
local ROW_GAP = 6
local BUTTON_WIDTH = 74
local BUTTON_GAP = 6

local PANEL_COLOR = Color3.fromRGB(16, 18, 26)
local ROW_COLOR = Color3.fromRGB(32, 36, 50)
local BUTTON_COLOR = Color3.fromRGB(46, 52, 74)
local SELL_COLOR = Color3.fromRGB(60, 130, 80)
local DISABLED_COLOR = Color3.fromRGB(60, 62, 70)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local DIM_TEXT_COLOR = Color3.fromRGB(170, 175, 190)
local GOLD_COLOR = Color3.fromRGB(240, 200, 70)
local DONE_COLOR = Color3.fromRGB(120, 220, 140)
local PROBLEM_COLOR = Color3.fromRGB(240, 120, 110)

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

type Row = {
	title: TextLabel,
	detail: TextLabel,
	sellOne: TextButton,
	sellAll: TextButton,
	materialType: string,
	have: number,
}

function MarketPanel.create(screenGui: ScreenGui, callbacks: Callbacks): Panel
	local materialTypes = ItemConfig.MaterialOrder
	local height = PADDING * 2 + TITLE_HEIGHT + LINE_HEIGHT + #materialTypes * (ROW_HEIGHT + ROW_GAP) + LINE_HEIGHT
	local window = Instance.new("Frame")
	window.Name = "MarketPanel"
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
	title.Text = "Market"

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

	local y = TITLE_HEIGHT
	local goldLine = text(inner, "Gold", 17, GOLD_COLOR)
	goldLine.Position = UDim2.fromOffset(0, y)
	goldLine.Size = UDim2.new(1, 0, 0, LINE_HEIGHT)
	y += LINE_HEIGHT

	local rows: { Row } = {}
	for order, materialType in materialTypes do
		local frame = Instance.new("Frame")
		frame.Name = materialType
		frame.Position = UDim2.fromOffset(0, y)
		frame.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
		frame.BackgroundColor3 = ROW_COLOR
		frame.BorderSizePixel = 0
		frame.LayoutOrder = order
		corner(frame, 6)
		frame.Parent = inner
		local actionsWidth = 2 * BUTTON_WIDTH + BUTTON_GAP + 6
		local rowTitle = text(frame, "Title", 16, TEXT_COLOR)
		rowTitle.Position = UDim2.fromOffset(10, 4)
		rowTitle.Size = UDim2.new(1, -(actionsWidth + 14), 0, 20)
		local detail = text(frame, "Detail", 13, DIM_TEXT_COLOR)
		detail.Position = UDim2.fromOffset(10, 24)
		detail.Size = UDim2.new(1, -(actionsWidth + 14), 0, 18)

		local sellAll = button(frame, "SellAll", "Sell all", SELL_COLOR)
		sellAll.AnchorPoint = Vector2.new(1, 0.5)
		sellAll.Position = UDim2.new(1, -6, 0.5, 0)
		sellAll.Size = UDim2.fromOffset(BUTTON_WIDTH, ROW_HEIGHT - 12)
		local sellOne = button(frame, "SellOne", "Sell 1", SELL_COLOR)
		sellOne.AnchorPoint = Vector2.new(1, 0.5)
		sellOne.Position = UDim2.new(1, -(6 + BUTTON_WIDTH + BUTTON_GAP), 0.5, 0)
		sellOne.Size = UDim2.fromOffset(BUTTON_WIDTH, ROW_HEIGHT - 12)

		local row: Row = {
			title = rowTitle,
			detail = detail,
			sellOne = sellOne,
			sellAll = sellAll,
			materialType = materialType,
			have = 0,
		}
		sellOne.Activated:Connect(function()
			if row.have >= 1 then
				callbacks.onSell(row.materialType, 1)
			end
		end)
		sellAll.Activated:Connect(function()
			if row.have >= 1 then
				callbacks.onSell(row.materialType, math.min(row.have, EconomyConfig.MaxSellAmount))
			end
		end)
		table.insert(rows, row)
		y += ROW_HEIGHT + ROW_GAP
	end

	local status = text(inner, "Status", 15, DIM_TEXT_COLOR)
	status.Position = UDim2.fromOffset(0, y)
	status.Size = UDim2.new(1, 0, 0, LINE_HEIGHT)
	status.Text = "Choose what to sell."

	local function setEnabled(target: TextButton, enabled: boolean)
		target.AutoButtonColor = enabled
		target.BackgroundColor3 = if enabled then SELL_COLOR else DISABLED_COLOR
		target.TextColor3 = if enabled then TEXT_COLOR else DIM_TEXT_COLOR
	end

	local panel: Panel = {
		setOpen = function(open: boolean)
			window.Visible = open
		end,

		isOpen = function(): boolean
			return window.Visible
		end,

		update = function(view: View)
			goldLine.Text = `{EconomyConfig.CurrencyName}: {view.Gold}`
			for _, row in rows do
				local def = ItemConfig.Materials[row.materialType]
				local have = view.Materials[row.materialType] or 0
				local price = EconomyConfig.SellPrices[row.materialType]
				row.have = if price then have else 0
				row.title.Text = `{if def then def.DisplayName else row.materialType}  x{have}`
				if price then
					local all = SellRules.value(EconomyConfig.SellPrices, row.materialType, have) or 0
					row.detail.Text = `{price} {EconomyConfig.CurrencyName} each  ·  all: {all}`
				else
					row.detail.Text = "The Market does not buy this"
				end
				setEnabled(row.sellOne, row.have >= 1)
				setEnabled(row.sellAll, row.have >= 1)
			end
		end,

		setStatus = function(message: string, isProblem: boolean)
			status.Text = message
			status.TextColor3 = if isProblem then PROBLEM_COLOR else DONE_COLOR
		end,

		setScale = function(value: number)
			windowScale.Scale = value
		end,

		firstButton = function(): GuiButton
			for _, row in rows do
				if row.have >= 1 then
					return row.sellOne
				end
			end
			return close
		end,

		contains = function(object: Instance?): boolean
			return object ~= nil and object:IsDescendantOf(window)
		end,
	}
	return panel
end

return MarketPanel
