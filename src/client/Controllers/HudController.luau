--!strict
--[[
	HudController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.HudController (ModuleScript)
	File:        src/client/Controllers/HudController.luau

	The on-screen HUD (GDD §13). Builds a ScreenGui named "HUD" in PlayerGui at runtime.
	It only listens to other controllers; it never decides game results.

	M2:
	  - Message line: short feedback such as "Dodge is not available yet".
	  - Input debug panel (Studio only, InputConfig.DebugOverlayInStudio): the last action,
	    which device triggered it, and a count per action and device. Used for the M2 test.
	Later: HP / mana bars and cooldowns (M6), target indicator (M4).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local InputController = require(script.Parent.InputController)

local localPlayer = Players.LocalPlayer

local MESSAGE_SECONDS = 1.5
local PANEL_COLOR = Color3.fromRGB(10, 12, 18)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)

-- Words shown to the player for each action (the code names stay in English camel case).
local ACTION_LABELS: { [string]: string } = {
	BasicAttack = "Attack",
	Dodge = "Dodge",
	Skill1 = "Skill",
	LockTarget = "Lock target",
	CycleTarget = "Next target",
}

-- Count per input path: { KeyboardMouse = 0, Gamepad = 0, Touch = 0 }
type Counts = { [string]: number }

local screenGui: ScreenGui
local messageLabel: TextLabel
local debugLabel: TextLabel? = nil

-- Increases every time a message is shown, so an old timer does not hide a newer message.
local messageToken = 0
local counts: { [string]: Counts } = {}
local lastLine = "(none yet)"

local HudController = {}

local function addCorner(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function addPadding(parent: GuiObject, pixels: number)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, pixels)
	padding.PaddingRight = UDim.new(0, pixels)
	padding.PaddingTop = UDim.new(0, pixels // 2)
	padding.PaddingBottom = UDim.new(0, pixels // 2)
	padding.Parent = parent
end

local function showMessage(text: string)
	messageToken += 1
	local token = messageToken
	messageLabel.Text = text
	messageLabel.Visible = true
	task.delay(MESSAGE_SECONDS, function()
		if messageToken == token then
			messageLabel.Visible = false
		end
	end)
end

local function refreshDebug()
	local label = debugLabel
	if not label then
		return
	end
	local lines = {
		"INPUT DEBUG (Studio only)",
		"Preferred input: " .. UserInputService.PreferredInput.Name,
		"Last: " .. lastLine,
		"",
		string.format("%-12s %4s %4s %6s", "Action", "KB", "Pad", "Touch"),
	}
	for _, actionName in InputConfig.Actions do
		local c = counts[actionName]
		table.insert(lines, string.format("%-12s %4d %4d %6d", actionName, c.KeyboardMouse, c.Gamepad, c.Touch))
	end
	label.Text = table.concat(lines, "\n")
end

local function onActionTriggered(actionName: string, source: string, result: string, inputName: string)
	local c = counts[actionName]
	if c and c[source] then
		c[source] += 1
	end
	lastLine = string.format("%s <- %s (%s) = %s", actionName, source, inputName, result)
	refreshDebug()

	if result == "Unavailable" then
		showMessage(`{ACTION_LABELS[actionName] or actionName} is not available yet`)
	end
end

local function createMessageLabel(): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = "Message"
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.new(0.5, 0, 0, 24) -- top centre, below the Roblox top bar
	label.Size = UDim2.fromOffset(0, 36)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.BackgroundColor3 = PANEL_COLOR
	label.BackgroundTransparency = 0.3
	label.BorderSizePixel = 0
	label.Font = Enum.Font.BuilderSansBold
	label.TextSize = 20
	label.TextColor3 = TEXT_COLOR
	label.Text = ""
	label.Visible = false
	addCorner(label, 8)
	addPadding(label, 16)
	return label
end

local function createDebugLabel(): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = "InputDebug"
	label.Position = UDim2.fromOffset(12, 72) -- top left, below the message line
	label.Size = UDim2.fromOffset(0, 0)
	label.AutomaticSize = Enum.AutomaticSize.XY
	label.BackgroundColor3 = PANEL_COLOR
	label.BackgroundTransparency = 0.4
	label.BorderSizePixel = 0
	label.Font = Enum.Font.Code -- fixed-width, so the columns line up
	label.TextSize = 14
	label.TextColor3 = TEXT_COLOR
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.Text = ""
	addCorner(label, 6)
	addPadding(label, 10)
	return label
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function HudController:Init()
	for _, actionName in InputConfig.Actions do
		counts[actionName] = { KeyboardMouse = 0, Gamepad = 0, Touch = 0 }
	end

	screenGui = Instance.new("ScreenGui")
	screenGui.Name = "HUD"
	screenGui.ResetOnSpawn = false -- keep the HUD after the character respawns
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.DisplayOrder = 1 -- above TouchControls (0), so messages are never hidden

	messageLabel = createMessageLabel()
	messageLabel.Parent = screenGui

	if InputConfig.DebugOverlayInStudio and RunService:IsStudio() then
		local label = createDebugLabel()
		label.Parent = screenGui
		debugLabel = label
	end
end

-- Runs once after every controller has finished Init(). Connect events and start loops here.
function HudController:Start()
	InputController.ActionTriggered:Connect(onActionTriggered)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshDebug)
	refreshDebug()

	screenGui.Parent = localPlayer:WaitForChild("PlayerGui")
end

return HudController
