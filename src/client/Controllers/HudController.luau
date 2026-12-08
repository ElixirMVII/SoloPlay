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
	M3:
	  - Damage numbers above enemies, only when the server confirms a hit.
	  - Debug panel line with the last combat result or rejection from the server.
	Later: HP / mana bars and cooldowns (M6), target indicator (M4).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local CombatController = require(script.Parent.CombatController)
local InputController = require(script.Parent.InputController)

local localPlayer = Players.LocalPlayer

local MESSAGE_SECONDS = 1.5
local DAMAGE_NUMBER_SECONDS = 0.7
local DAMAGE_NUMBER_COLOR = Color3.fromRGB(255, 220, 90)
local FINISHER_COLOR = Color3.fromRGB(255, 120, 60)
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
local playerGui: Instance? = nil
local messageLabel: TextLabel
local debugLabel: TextLabel? = nil

-- Increases every time a message is shown, so an old timer does not hide a newer message.
local messageToken = 0
local counts: { [string]: Counts } = {}
local lastLine = "(none yet)"
local lastCombatLine = "(none yet)"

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
		"Combat: " .. lastCombatLine,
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

-- A number that floats up from the enemy and fades out. Shown only for server-confirmed hits.
local function showDamageNumber(model: Model, damage: number, isFinisher: boolean)
	local adornee = model.PrimaryPart
	if not adornee or not playerGui then
		return
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "DamageNumber"
	billboard.Adornee = adornee
	billboard.AlwaysOnTop = true
	billboard.Size = UDim2.fromOffset(90, 36)
	-- A little sideways jitter so quick hits do not cover each other.
	local startOffset = Vector3.new((math.random() - 0.5) * 2, 3, 0)
	billboard.StudsOffset = startOffset

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.BuilderSansBold
	label.TextSize = if isFinisher then 30 else 24
	label.TextColor3 = if isFinisher then FINISHER_COLOR else DAMAGE_NUMBER_COLOR
	label.TextStrokeTransparency = 0.3
	label.Text = tostring(damage)
	label.Parent = billboard
	-- A BillboardGui shows in PlayerGui when its Adornee is set.
	billboard.Parent = playerGui

	local info = TweenInfo.new(DAMAGE_NUMBER_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(billboard, info, { StudsOffset = startOffset + Vector3.new(0, 2, 0) }):Play()
	TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(DAMAGE_NUMBER_SECONDS, function()
		billboard:Destroy()
	end)
end

local function onAttackResult(step: number, hits: { CombatController.Hit })
	local parts = {}
	for _, hit in hits do
		if typeof(hit.Model) == "Instance" and hit.Model:IsA("Model") and type(hit.Damage) == "number" then
			showDamageNumber(hit.Model, hit.Damage, step == CombatConfig.BasicAttack.Combo.HitCount)
		end
		table.insert(parts, string.format("%s -%s", tostring(hit.TargetId), tostring(hit.Damage)))
	end
	local summary = if #parts > 0 then table.concat(parts, ", ") else "no hit"
	lastCombatLine = string.format("hit %d: %s", step, summary)
	refreshDebug()
end

local function onRejected(reason: string)
	lastCombatLine = "rejected " .. reason
	refreshDebug()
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
	CombatController.AttackResult:Connect(onAttackResult)
	CombatController.Rejected:Connect(onRejected)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshDebug)
	refreshDebug()

	local gui = localPlayer:WaitForChild("PlayerGui")
	playerGui = gui
	screenGui.Parent = gui
end

return HudController
