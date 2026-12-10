--!strict
--[[
	SettingsController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.SettingsController (ModuleScript)
	File:        src/client/Controllers/SettingsController.luau

	The Settings screen (GDD §13, P7-M4), opened by the "ToggleSettings" action (K on a
	keyboard, the "Settings" button on the screen for every device). Only this player's device
	changes; nothing is sent to the server.

	  - Mouse camera speed: "-" and "+" change UserInputService.MouseDeltaSensitivity one
	    UiConfig.CameraSensitivity.Step at a time. It is kept for this visit only (GDD §17.10).
	    Phones and controllers turn the camera with Roblox's own Camera Sensitivity setting.
	  - Controls: every action with its keyboard / mouse and controller inputs, read from
	    InputConfig (Shared.Ui.ControlsList), so the list is never out of date.
	  - P7-M3: "Frame rate" On / Off shows the frames per second and the slowest frame in the
	    top right corner (Shared.Ui.FrameMeter), for the phone test (docs/tests/P7-M3.md). Off
	    at every join; while off, nothing runs every frame.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local ControlsList = require(ReplicatedStorage.Shared.Ui.ControlsList)
local FrameMeter = require(ReplicatedStorage.Shared.Ui.FrameMeter)
local InputController = require(script.Parent.InputController)
local MenuWindow = require(script.Parent.Parent.Hud.MenuWindow)
local Windows = require(script.Parent.Parent.Hud.Windows)

local localPlayer = Players.LocalPlayer

local WINDOW_SIZE = Vector2.new(380, 320)
local ROW_HEIGHT = 36
local CONTROL_ROW_HEIGHT = 22
local STEP_BUTTON_SIZE = Vector2.new(44, 32)
-- Same rule as the HUD: smaller on screens whose shorter side is at most this.
local SMALL_SCREEN_MAX_AXIS = 500
local SMALL_SCREEN_SCALE = 0.8

local HEADER_COLOR = Color3.fromRGB(255, 215, 120)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local DIM_TEXT_COLOR = Color3.fromRGB(170, 175, 190)
local ROW_COLOR = Color3.fromRGB(32, 36, 50)
local BUTTON_COLOR = Color3.fromRGB(46, 52, 74)
local ON_COLOR = Color3.fromRGB(70, 150, 90)
local READOUT_COLOR = Color3.fromRGB(10, 12, 18)

local sensitivityConfig: ControlsList.SensitivityConfig = UiConfig.CameraSensitivity :: any

local window: MenuWindow.Window? = nil
local valueLabel: TextLabel? = nil
local plusButton: TextButton? = nil
-- P7-M3: the frame rate readout and its On / Off button.
local readout: TextLabel? = nil
local frameButton: TextButton? = nil
local frameConnection: RBXScriptConnection? = nil

local SettingsController = {}

local function refreshValue()
	local label = valueLabel
	if label then
		label.Text = string.format("%.2fx", UserInputService.MouseDeltaSensitivity)
	end
end

local function step(direction: number)
	UserInputService.MouseDeltaSensitivity =
		ControlsList.stepSensitivity(UserInputService.MouseDeltaSensitivity, direction, sensitivityConfig)
	refreshValue()
end

local function text(parent: Instance, name: string, size: number, color: Color3, bold: boolean): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = if bold then Enum.Font.BuilderSansBold else Enum.Font.BuilderSans
	label.TextSize = size
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Parent = parent
	return label
end

-- "Mouse camera speed   [-] 1.00x [+]"
local function sensitivityRow(list: ScrollingFrame, order: number)
	local row = Instance.new("Frame")
	row.Name = "CameraSensitivity"
	row.LayoutOrder = order
	row.Size = UDim2.new(1, -10, 0, ROW_HEIGHT)
	row.BackgroundColor3 = ROW_COLOR
	row.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = row
	row.Parent = list

	local name = text(row, "Name", 16, TEXT_COLOR, true)
	name.Position = UDim2.fromOffset(10, 0)
	name.Size = UDim2.new(1, -(10 + STEP_BUTTON_SIZE.X * 2 + 70), 1, 0)
	name.Text = "Mouse camera speed"

	local plus = MenuWindow.button(row, "Plus", "+", BUTTON_COLOR)
	plus.AnchorPoint = Vector2.new(1, 0.5)
	plus.Position = UDim2.new(1, -2, 0.5, 0)
	plus.Size = UDim2.fromOffset(STEP_BUTTON_SIZE.X, STEP_BUTTON_SIZE.Y)
	plus.TextSize = 22
	plus.Activated:Connect(function()
		step(1)
	end)

	local value = text(row, "Value", 16, TEXT_COLOR, true)
	value.AnchorPoint = Vector2.new(1, 0)
	value.Position = UDim2.new(1, -(STEP_BUTTON_SIZE.X + 2), 0, 0)
	value.Size = UDim2.new(0, 66, 1, 0)
	value.TextXAlignment = Enum.TextXAlignment.Center

	local minus = MenuWindow.button(row, "Minus", "-", BUTTON_COLOR)
	minus.AnchorPoint = Vector2.new(1, 0.5)
	minus.Position = UDim2.new(1, -(STEP_BUTTON_SIZE.X + 68), 0.5, 0)
	minus.Size = UDim2.fromOffset(STEP_BUTTON_SIZE.X, STEP_BUTTON_SIZE.Y)
	minus.TextSize = 22
	minus.Activated:Connect(function()
		step(-1)
	end)

	valueLabel = value
	plusButton = plus
	refreshValue()
end

-- P7-M3: turns the frame rate readout on or off. While off, nothing runs every frame.
local function setFrameRate(on: boolean)
	local label = readout
	if frameConnection then
		frameConnection:Disconnect()
		frameConnection = nil
	end
	if label then
		label.Visible = on
		label.Text = "Measuring..."
	end
	local toggle = frameButton
	if toggle then
		toggle.Text = if on then "On" else "Off"
		toggle.BackgroundColor3 = if on then ON_COLOR else BUTTON_COLOR
	end
	if on and label then
		local meter = FrameMeter.new(UiConfig.FrameMeter.WindowSeconds)
		frameConnection = RunService.RenderStepped:Connect(function(deltaTime: number)
			local report = FrameMeter.add(meter, deltaTime)
			if report then
				label.Text = FrameMeter.describe(report)
			end
		end)
	end
end

-- "Frame rate   [Off]"
local function frameRateRow(list: ScrollingFrame, order: number)
	local row = Instance.new("Frame")
	row.Name = "FrameRate"
	row.LayoutOrder = order
	row.Size = UDim2.new(1, -10, 0, ROW_HEIGHT)
	row.BackgroundColor3 = ROW_COLOR
	row.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = row
	row.Parent = list

	local name = text(row, "Name", 16, TEXT_COLOR, true)
	name.Position = UDim2.fromOffset(10, 0)
	name.Size = UDim2.new(1, -(10 + 80), 1, 0)
	name.Text = "Frame rate"

	local toggle = MenuWindow.button(row, "Toggle", "Off", BUTTON_COLOR)
	toggle.AnchorPoint = Vector2.new(1, 0.5)
	toggle.Position = UDim2.new(1, -2, 0.5, 0)
	toggle.Size = UDim2.fromOffset(72, STEP_BUTTON_SIZE.Y)
	toggle.Activated:Connect(function()
		setFrameRate(frameConnection == nil)
	end)
	frameButton = toggle
end

-- One line of the controls table: action, keyboard / mouse, controller.
local function controlRow(list: ScrollingFrame, order: number, cells: { string }, color: Color3, bold: boolean)
	local row = Instance.new("Frame")
	row.Name = "Control" .. order
	row.LayoutOrder = order
	row.Size = UDim2.new(1, -10, 0, CONTROL_ROW_HEIGHT)
	row.BackgroundTransparency = 1
	row.Parent = list
	local widths = { 0.36, 0.34, 0.3 }
	local x = 0
	for index, cell in cells do
		local label = text(row, "Cell" .. index, 14, color, bold)
		label.Position = UDim2.fromScale(x, 0)
		label.Size = UDim2.fromScale(widths[index], 1)
		label.Text = cell
		x += widths[index]
	end
end

local function inputNames(bindings: { [string]: { EnumItem } }): { [string]: { string } }
	local names: { [string]: { string } } = {}
	for action, inputs in bindings do
		local list: { string } = {}
		for _, input in inputs do
			table.insert(list, input.Name)
		end
		names[action] = list
	end
	return names
end

local function build(list: ScrollingFrame)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	MenuWindow.label(list, nextOrder(), "Camera", HEADER_COLOR, 17, true)
	sensitivityRow(list, nextOrder())
	MenuWindow.label(
		list,
		nextOrder(),
		"Kept until you leave the game. Phones and controllers: use Camera Sensitivity in the Roblox menu.",
		DIM_TEXT_COLOR,
		14,
		false
	)

	MenuWindow.label(list, nextOrder(), "Performance", HEADER_COLOR, 17, true)
	frameRateRow(list, nextOrder())
	MenuWindow.label(
		list,
		nextOrder(),
		"Shows frames per second and the slowest frame in the top right corner.",
		DIM_TEXT_COLOR,
		14,
		false
	)

	MenuWindow.label(list, nextOrder(), "Controls", HEADER_COLOR, 17, true)
	controlRow(list, nextOrder(), { "Action", "Keyboard", "Controller" }, DIM_TEXT_COLOR, true)
	local rows = ControlsList.rows(
		InputConfig.Actions,
		InputConfig.Labels :: any,
		inputNames(InputConfig.KeyboardMouse :: any),
		inputNames(InputConfig.Gamepad :: any)
	)
	for _, row in rows do
		controlRow(list, nextOrder(), { row.Label, row.Keyboard, row.Gamepad }, TEXT_COLOR, false)
	end
	MenuWindow.label(
		list,
		nextOrder(),
		"Touch: use the buttons on the screen. Controller: press Select (View) to move between the screen buttons.",
		DIM_TEXT_COLOR,
		14,
		false
	)
end

local function setOpen(open: boolean, source: InputController.Source?)
	local view = window
	if not view then
		return
	end
	if open then
		refreshValue()
		Windows.opened("Settings")
	end
	view.setOpen(open)
	if open and source == "Gamepad" then
		GuiService.SelectedObject = plusButton or view.closeButton
	elseif not open and view.contains(GuiService.SelectedObject) then
		GuiService.SelectedObject = nil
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
	if window then
		window.setScale(if shortSide <= SMALL_SCREEN_MAX_AXIS then SMALL_SCREEN_SCALE else 1)
	end
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function SettingsController:Init()
	InputController:BindAction("ToggleSettings", function(source: InputController.Source)
		local view = window
		if view then
			setOpen(not view.isOpen(), source)
		end
	end)
	Windows.register("Settings", function()
		setOpen(false, nil)
	end)
end

-- Runs once after every controller has finished Init(). Connect events and start loops here.
function SettingsController:Start()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "Settings"
	screenGui.ResetOnSpawn = false
	-- Above the HUD (DisplayOrder 1), like the other windows.
	screenGui.DisplayOrder = 5

	local view = MenuWindow.create(screenGui, {
		Name = "Settings",
		Title = "Settings",
		MenuLabel = "Settings",
		MenuRow = 1,
		Size = WINDOW_SIZE,
	}, {
		onMenuButton = function(input: InputObject)
			-- Like the other screen buttons: they go through the input layer (GDD §13).
			InputController:Trigger("ToggleSettings", sourceOf(input), "SettingsButton")
		end,
		onClose = function()
			setOpen(false, nil)
		end,
	})
	-- P7-M3: the frame rate readout, top right under Roblox's top bar.
	local label = Instance.new("TextLabel")
	label.Name = "FrameRate"
	label.AnchorPoint = Vector2.new(1, 0)
	label.Position = UDim2.new(1, -12, 0, 8)
	label.Size = UDim2.fromOffset(0, 24)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.BackgroundColor3 = READOUT_COLOR
	label.BackgroundTransparency = 0.35
	label.BorderSizePixel = 0
	label.Font = Enum.Font.Code
	label.TextSize = 15
	label.TextColor3 = TEXT_COLOR
	label.Visible = false
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = label
	local labelCorner = Instance.new("UICorner")
	labelCorner.CornerRadius = UDim.new(0, 6)
	labelCorner.Parent = label
	label.Parent = screenGui
	readout = label

	-- Every visit starts at the default speed (GDD §17.10: not saved).
	UserInputService.MouseDeltaSensitivity = sensitivityConfig.Default
	build(view.list)
	-- Nothing here depends on saved data, so the button shows at once.
	view.setMenuVisible(true)
	window = view

	screenGui.Parent = localPlayer:WaitForChild("PlayerGui")

	if not workspace.CurrentCamera then
		workspace:GetPropertyChangedSignal("CurrentCamera"):Wait()
	end
	local camera = workspace.CurrentCamera :: Camera
	refreshScale(camera)
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		refreshScale(camera)
	end)
end

return SettingsController
