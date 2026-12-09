--!strict
--[[
	TrainerPanel (client, used by ClassController)
	Roblox path: StarterPlayer.StarterPlayerScripts.Hud.TrainerPanel (ModuleScript)
	File:        src/client/Hud/TrainerPanel.luau

	The Trainer screen (GDD §17.9, P6-M1): one row per class (name, what it does or how to
	unlock it, and a "Choose" button), and a row that gives back every spent attribute point.
	It only draws what it is told and reports clicks; ClassController sends the requests and
	the server decides.

	  local panel = TrainerPanel.create(screenGui, {
	      onClose = function() end,
	      onChoose = function(classId) end,
	      onReset = function() end,
	  })
	  panel.update({ Rows = rows, Spent = 6 })
	  panel.setStatus("You are now a Duelist.", false)
]]

local TrainerPanel = {}

export type Row = {
	Id: string,
	DisplayName: string,
	Description: string,
	UnlockHint: string?,
	Unlocked: boolean,
	Current: boolean,
}

export type View = {
	Rows: { Row },
	Spent: number, -- attribute points spent now
}

export type Callbacks = {
	onClose: () -> (),
	onChoose: (classId: string) -> (),
	onReset: () -> (),
}

export type Panel = {
	setOpen: (open: boolean) -> (),
	isOpen: () -> boolean,
	update: (view: View) -> (),
	setStatus: (message: string, isProblem: boolean) -> (),
	setScale: (scale: number) -> (),
	-- The first button that can be pressed, else the close button.
	firstButton: () -> GuiButton,
	contains: (object: Instance?) -> boolean,
}

-- Most class rows the screen has room for (ClassConfig has 2 for now).
local MAX_ROWS = 6

local WIDTH = 460
local PADDING = 12
local TITLE_HEIGHT = 32
local LINE_HEIGHT = 24
local ROW_HEIGHT = 52
local ROW_GAP = 6
local BUTTON_WIDTH = 96

local PANEL_COLOR = Color3.fromRGB(16, 18, 26)
local ROW_COLOR = Color3.fromRGB(32, 36, 50)
local CURRENT_ROW_COLOR = Color3.fromRGB(36, 52, 78)
local BUTTON_COLOR = Color3.fromRGB(46, 52, 74)
local CHOOSE_COLOR = Color3.fromRGB(60, 110, 170)
local RESET_COLOR = Color3.fromRGB(150, 100, 50)
local DISABLED_COLOR = Color3.fromRGB(60, 62, 70)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local DIM_TEXT_COLOR = Color3.fromRGB(170, 175, 190)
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

type RowView = {
	frame: Frame,
	title: TextLabel,
	detail: TextLabel,
	choose: TextButton,
	classId: string?,
	canChoose: boolean,
}

local function makeRow(inner: Frame, name: string, y: number): (Frame, TextLabel, TextLabel, TextButton)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Position = UDim2.fromOffset(0, y)
	frame.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
	frame.BackgroundColor3 = ROW_COLOR
	frame.BorderSizePixel = 0
	corner(frame, 6)
	frame.Parent = inner
	local title = text(frame, "Title", 16, TEXT_COLOR)
	title.Position = UDim2.fromOffset(10, 5)
	title.Size = UDim2.new(1, -(BUTTON_WIDTH + 24), 0, 20)
	local detail = text(frame, "Detail", 13, DIM_TEXT_COLOR)
	detail.Position = UDim2.fromOffset(10, 26)
	detail.Size = UDim2.new(1, -(BUTTON_WIDTH + 24), 0, 20)
	local action = button(frame, "Action", "", CHOOSE_COLOR)
	action.AnchorPoint = Vector2.new(1, 0.5)
	action.Position = UDim2.new(1, -6, 0.5, 0)
	action.Size = UDim2.fromOffset(BUTTON_WIDTH, ROW_HEIGHT - 14)
	return frame, title, detail, action
end

function TrainerPanel.create(screenGui: ScreenGui, callbacks: Callbacks): Panel
	local height = PADDING * 2 + TITLE_HEIGHT + MAX_ROWS * (ROW_HEIGHT + ROW_GAP) + ROW_HEIGHT + ROW_GAP + LINE_HEIGHT
	local window = Instance.new("Frame")
	window.Name = "TrainerPanel"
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
	title.Text = "Trainer"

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
	local rows: { RowView } = {}
	for index = 1, MAX_ROWS do
		local frame, rowTitle, detail, choose = makeRow(inner, "Class" .. index, y)
		frame.Visible = false
		local row: RowView = {
			frame = frame,
			title = rowTitle,
			detail = detail,
			choose = choose,
			classId = nil,
			canChoose = false,
		}
		choose.Activated:Connect(function()
			if row.canChoose and row.classId then
				callbacks.onChoose(row.classId)
			end
		end)
		table.insert(rows, row)
		y += ROW_HEIGHT + ROW_GAP
	end

	local resetFrame, resetTitle, resetDetail, resetButton = makeRow(inner, "Reset", y)
	resetTitle.Text = "Reset attribute points"
	resetButton.Text = "Reset"
	local canReset = false
	resetButton.Activated:Connect(function()
		if canReset then
			callbacks.onReset()
		end
	end)
	y += ROW_HEIGHT + ROW_GAP

	local status = text(inner, "Status", 15, DIM_TEXT_COLOR)
	status.Position = UDim2.fromOffset(0, y)
	status.Size = UDim2.new(1, 0, 0, LINE_HEIGHT)
	status.Text = "Choose a class. Changing is free here in the Hub."

	local function setEnabled(target: TextButton, enabled: boolean, color: Color3)
		target.AutoButtonColor = enabled
		target.BackgroundColor3 = if enabled then color else DISABLED_COLOR
		target.TextColor3 = if enabled then TEXT_COLOR else DIM_TEXT_COLOR
	end

	-- Rows that are not used are hidden, so the window is only as tall as it needs to be.
	local function layout(shown: number)
		local top = TITLE_HEIGHT + shown * (ROW_HEIGHT + ROW_GAP)
		resetFrame.Position = UDim2.fromOffset(0, top)
		status.Position = UDim2.fromOffset(0, top + ROW_HEIGHT + ROW_GAP)
		local contentHeight = top + ROW_HEIGHT + ROW_GAP + LINE_HEIGHT
		window.Size = UDim2.fromOffset(WIDTH, contentHeight + PADDING * 2)
	end

	local panel: Panel = {
		setOpen = function(open: boolean)
			window.Visible = open
		end,

		isOpen = function(): boolean
			return window.Visible
		end,

		update = function(view: View)
			local shown = 0
			for index, row in rows do
				local data = view.Rows[index]
				row.frame.Visible = data ~= nil
				row.classId = if data then data.Id else nil
				row.canChoose = data ~= nil and data.Unlocked and not data.Current
				if data then
					shown += 1
					row.frame.BackgroundColor3 = if data.Current then CURRENT_ROW_COLOR else ROW_COLOR
					row.title.Text = if data.Current then `{data.DisplayName}  (current)` else data.DisplayName
					if data.Unlocked then
						row.detail.Text = data.Description
						row.choose.Text = if data.Current then "Current" else "Choose"
					else
						row.detail.Text = data.UnlockHint or "Locked"
						row.choose.Text = "Locked"
					end
					setEnabled(row.choose, row.canChoose, CHOOSE_COLOR)
				end
			end
			canReset = view.Spent > 0
			resetDetail.Text = if canReset
				then `Free here: get back the {view.Spent} point(s) you spent, then spend them again.`
				else "You have no spent points to get back."
			setEnabled(resetButton, canReset, RESET_COLOR)
			layout(shown)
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
				if row.canChoose then
					return row.choose
				end
			end
			return if canReset then resetButton else close
		end,

		contains = function(object: Instance?): boolean
			return object ~= nil and object:IsDescendantOf(window)
		end,
	}
	return panel
end

return TrainerPanel
