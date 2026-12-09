--!strict
--[[
	StatsPanel (client, used by StatsController)
	Roblox path: StarterPlayer.StarterPlayerScripts.Hud.StatsPanel (ModuleScript)
	File:        src/client/Hud/StatsPanel.luau

	The character screen (GDD §13, P2-M3) and the "Stats" button that opens it. It only draws
	what it is told and reports clicks; StatsController sends the requests.

	  local panel = StatsPanel.create(screenGui, {
	      onMenuButton = function(input) end,   -- the "Stats" button was pressed
	      onClose = function() end,             -- the close button was pressed
	      onSpend = function(name) end,         -- a "+" button was pressed
	  })
	  panel.setOpen(true)
	  panel.setMenuVisible(true)
	  panel.update({ Level = 3, StatPoints = 6, Rows = { { Name = "STR", Value = 2, Effect = "Sword damage +6%" } } })
	  panel.setScale(0.8)
]]

local StatsPanel = {}

export type Row = { Name: string, Value: number, Effect: string }
-- Rank (P4-M2) is the Hunter rank's display name, for example "Rank Zero"; nil hides it.
export type View = { Level: number, StatPoints: number, Power: number?, Rank: string?, Rows: { Row } }

export type Callbacks = {
	onMenuButton: (input: InputObject) -> (),
	onClose: () -> (),
	onSpend: (name: string) -> (),
}

export type Panel = {
	setOpen: (open: boolean) -> (),
	isOpen: () -> boolean,
	setMenuVisible: (visible: boolean) -> (),
	update: (view: View) -> (),
	setScale: (scale: number) -> (),
	-- The first "+" button that can be pressed, else the close button (for gamepad selection).
	firstButton: () -> GuiButton,
	contains: (object: Instance?) -> boolean,
}

local WIDTH = 330
local ROW_HEIGHT = 34
local ROW_GAP = 6
local PADDING = 12
local TITLE_HEIGHT = 32
local INFO_HEIGHT = 24
local FOOTER_HEIGHT = 18
local PLUS_SIZE = Vector2.new(44, ROW_HEIGHT)

local PANEL_COLOR = Color3.fromRGB(16, 18, 26)
local ROW_COLOR = Color3.fromRGB(32, 36, 50)
local BUTTON_COLOR = Color3.fromRGB(46, 52, 74)
local PLUS_COLOR = Color3.fromRGB(70, 150, 90)
local DISABLED_COLOR = Color3.fromRGB(50, 52, 60)
local POINTS_COLOR = Color3.fromRGB(240, 200, 70)
local POWER_COLOR = Color3.fromRGB(255, 150, 90)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local DIM_TEXT_COLOR = Color3.fromRGB(170, 175, 190)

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
	b.TextSize = 18
	b.TextColor3 = TEXT_COLOR
	b.Text = label
	corner(b, 6)
	b.Parent = parent
	return b
end

function StatsPanel.create(screenGui: ScreenGui, callbacks: Callbacks): Panel
	-- The "Stats" button: right edge, a bit above the middle, clear of the touch buttons
	-- (bottom right), the thumbstick (bottom left) and Roblox's top bar.
	local menu = Instance.new("Frame")
	menu.Name = "StatsMenu"
	menu.AnchorPoint = Vector2.new(1, 0.5)
	menu.Position = UDim2.new(1, -12, 0.4, 0)
	menu.Size = UDim2.fromOffset(76, 40)
	menu.BackgroundTransparency = 1
	menu.Visible = false
	menu.Parent = screenGui
	local menuScale = Instance.new("UIScale")
	menuScale.Parent = menu

	local menuButton = button(menu, "StatsButton", "Stats", BUTTON_COLOR)
	menuButton.Size = UDim2.fromScale(1, 1)
	menuButton.BackgroundTransparency = 0.15
	menuButton.Activated:Connect(function(input: InputObject)
		callbacks.onMenuButton(input)
	end)

	-- A small yellow badge with the number of points to spend.
	local badge = Instance.new("TextLabel")
	badge.Name = "Points"
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.fromScale(1, 0)
	badge.Size = UDim2.fromOffset(24, 24)
	badge.BackgroundColor3 = POINTS_COLOR
	badge.Font = Enum.Font.BuilderSansBold
	badge.TextSize = 15
	badge.TextColor3 = Color3.fromRGB(20, 20, 20)
	badge.Visible = false
	badge.ZIndex = 3
	corner(badge, 12)
	badge.Parent = menu

	-- The character screen, in the middle of the screen.
	local rowsHeight = 4 * ROW_HEIGHT + 3 * ROW_GAP
	local height = PADDING * 2 + TITLE_HEIGHT + INFO_HEIGHT + 8 + rowsHeight + 8 + FOOTER_HEIGHT
	local window = Instance.new("Frame")
	window.Name = "StatsPanel"
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromOffset(WIDTH, height)
	window.BackgroundColor3 = PANEL_COLOR
	window.BackgroundTransparency = 0.08
	window.BorderSizePixel = 0
	-- Catch clicks and touches on the panel's background, so they do not reach the game.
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
	title.Text = "Character"

	-- Power (P2-M5), right of the title.
	local powerLabel = text(inner, "Power", 18, POWER_COLOR)
	powerLabel.AnchorPoint = Vector2.new(1, 0)
	powerLabel.Position = UDim2.new(1, -(TITLE_HEIGHT + 14), 0, 0)
	powerLabel.Size = UDim2.fromOffset(150, TITLE_HEIGHT)
	powerLabel.TextXAlignment = Enum.TextXAlignment.Right
	powerLabel.Text = ""

	local close = button(inner, "Close", "X", BUTTON_COLOR)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.fromScale(1, 0)
	close.Size = UDim2.fromOffset(TITLE_HEIGHT + 4, TITLE_HEIGHT)
	-- While the panel is open the mouse is free, even in Shift Lock or first person.
	close.Modal = true
	close.Activated:Connect(function()
		callbacks.onClose()
	end)

	local info = text(inner, "Info", 17, POINTS_COLOR)
	info.Position = UDim2.fromOffset(0, TITLE_HEIGHT)
	info.Size = UDim2.new(1, 0, 0, INFO_HEIGHT)
	info.Text = ""

	type RowView = { name: TextLabel, value: TextLabel, effect: TextLabel, plus: TextButton }
	local rowViews: { RowView } = {}
	-- Which attribute each row shows, and whether its "+" can be pressed (set by update()).
	local rowNames: { string } = {}
	local canSpend: { boolean } = {}
	local rowsTop = TITLE_HEIGHT + INFO_HEIGHT + 8
	for index = 1, 4 do
		local row = Instance.new("Frame")
		row.Name = "Row" .. index
		row.Position = UDim2.fromOffset(0, rowsTop + (index - 1) * (ROW_HEIGHT + ROW_GAP))
		row.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
		row.BackgroundColor3 = ROW_COLOR
		row.BorderSizePixel = 0
		corner(row, 6)
		row.Parent = inner

		local nameLabel = text(row, "Name", 18, TEXT_COLOR)
		nameLabel.Position = UDim2.fromOffset(10, 0)
		nameLabel.Size = UDim2.new(0, 44, 1, 0)

		local value = text(row, "Value", 18, TEXT_COLOR)
		value.Position = UDim2.fromOffset(54, 0)
		value.Size = UDim2.new(0, 34, 1, 0)
		value.TextXAlignment = Enum.TextXAlignment.Right

		local effect = text(row, "Effect", 14, DIM_TEXT_COLOR)
		effect.Position = UDim2.fromOffset(98, 0)
		effect.Size = UDim2.new(1, -(98 + PLUS_SIZE.X + 6), 1, 0)
		effect.TextTruncate = Enum.TextTruncate.AtEnd

		local plus = button(row, "Plus", "+", PLUS_COLOR)
		plus.AnchorPoint = Vector2.new(1, 0)
		plus.Position = UDim2.fromScale(1, 0)
		plus.Size = UDim2.fromOffset(PLUS_SIZE.X, PLUS_SIZE.Y)
		plus.TextSize = 24
		plus.Activated:Connect(function()
			local name = rowNames[index]
			if name and canSpend[index] then
				callbacks.onSpend(name)
			end
		end)

		nameLabel.Text = ""
		value.Text = ""
		rowViews[index] = { name = nameLabel, value = value, effect = effect, plus = plus }
	end

	local footer = text(inner, "Footer", 13, DIM_TEXT_COLOR)
	footer.AnchorPoint = Vector2.new(0, 1)
	footer.Position = UDim2.fromScale(0, 1)
	footer.Size = UDim2.new(1, 0, 0, FOOTER_HEIGHT)
	footer.Text = "Spent points cannot be taken back yet."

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
			powerLabel.Text = if view.Power then string.format("Power %d", view.Power) else ""
			local points = view.StatPoints
			badge.Visible = points > 0
			badge.Text = tostring(points)
			local rankPrefix = if view.Rank then view.Rank .. "  ·  " else ""
			if points > 0 then
				info.Text = rankPrefix
					.. string.format(
						"Level %d  ·  %d point%s to spend",
						view.Level,
						points,
						if points == 1 then "" else "s"
					)
				info.TextColor3 = POINTS_COLOR
			else
				info.Text = rankPrefix .. string.format("Level %d  ·  no points to spend", view.Level)
				info.TextColor3 = DIM_TEXT_COLOR
			end
			for index, rowView in rowViews do
				local row = view.Rows[index]
				if row then
					rowNames[index] = row.Name
					rowView.name.Text = row.Name
					rowView.value.Text = tostring(row.Value)
					rowView.effect.Text = row.Effect
				end
				local enabled = row ~= nil and points > 0
				canSpend[index] = enabled
				rowView.plus.AutoButtonColor = enabled
				rowView.plus.Selectable = enabled
				rowView.plus.BackgroundColor3 = if enabled then PLUS_COLOR else DISABLED_COLOR
				rowView.plus.TextTransparency = if enabled then 0 else 0.6
			end
		end,

		setScale = function(value: number)
			menuScale.Scale = value
			windowScale.Scale = value
		end,

		firstButton = function(): GuiButton
			for index, rowView in rowViews do
				if canSpend[index] then
					return rowView.plus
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

return StatsPanel
