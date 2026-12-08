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
	M4:
	  - Target indicator on the locked enemy: a red outline and a marker above it.
	  - Messages when lock finds no target or a target is lost; lock line in the debug panel.
	Later: HP / mana bars and cooldowns (M6).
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
local TargetLockController = require(script.Parent.TargetLockController)

local localPlayer = Players.LocalPlayer

local MESSAGE_SECONDS = 1.5
local DAMAGE_NUMBER_SECONDS = 0.7
local DAMAGE_NUMBER_COLOR = Color3.fromRGB(255, 220, 90)
local FINISHER_COLOR = Color3.fromRGB(255, 120, 60)
local LOCK_COLOR = Color3.fromRGB(255, 70, 70)

-- Messages for lock events. Releases the player asked for show nothing.
local LOCK_MESSAGES: { [string]: string } = {
	NoTarget = "No target in front of you",
	TargetDied = "Target defeated",
	OutOfRange = "Target too far away",
	LostSight = "Target lost",
	Gone = "Target lost",
}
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
local lastLockLine = "none"

-- The current target indicator (destroyed when the target changes).
local indicatorBillboard: BillboardGui? = nil
local indicatorHighlight: Highlight? = nil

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
		"Lock: " .. lastLockLine,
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

local function clearIndicator()
	if indicatorBillboard then
		indicatorBillboard:Destroy()
		indicatorBillboard = nil
	end
	if indicatorHighlight then
		indicatorHighlight:Destroy()
		indicatorHighlight = nil
	end
end

local function showIndicator(model: Model)
	local adornee = model.PrimaryPart
	if not adornee or not playerGui then
		return
	end

	-- Outline around the whole enemy. Created only on this device: other players never see it.
	local highlight = Instance.new("Highlight")
	highlight.Name = "LockHighlight"
	highlight.Adornee = model
	highlight.FillTransparency = 1
	highlight.OutlineColor = LOCK_COLOR
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = model
	indicatorHighlight = highlight

	-- A red diamond above the enemy's health bar.
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "LockIndicator"
	billboard.Adornee = adornee
	billboard.AlwaysOnTop = true
	billboard.Size = UDim2.fromOffset(24, 24)
	billboard.StudsOffset = Vector3.new(0, 6, 0)

	local diamond = Instance.new("Frame")
	diamond.AnchorPoint = Vector2.new(0.5, 0.5)
	diamond.Position = UDim2.fromScale(0.5, 0.5)
	diamond.Size = UDim2.fromOffset(14, 14)
	diamond.Rotation = 45
	diamond.BackgroundColor3 = LOCK_COLOR
	diamond.BorderSizePixel = 0
	diamond.Parent = billboard

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = 2
	stroke.Parent = diamond

	billboard.Parent = playerGui
	indicatorBillboard = billboard
end

local function onTargetChanged(model: Model?, reason: string)
	clearIndicator()
	if model then
		showIndicator(model)
		local id = model:GetAttribute("CombatantId")
		lastLockLine = string.format("%s (%s)", tostring(id), reason)
	else
		lastLockLine = string.format("none (%s)", reason)
		local message = LOCK_MESSAGES[reason]
		if message then
			showMessage(message)
		end
	end
	refreshDebug()
end

local function onLockFailed(reason: string)
	lastLockLine = "none (" .. reason .. ")"
	showMessage(LOCK_MESSAGES[reason] or reason)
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
	TargetLockController.TargetChanged:Connect(onTargetChanged)
	TargetLockController.LockFailed:Connect(onLockFailed)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshDebug)
	refreshDebug()

	local gui = localPlayer:WaitForChild("PlayerGui")
	playerGui = gui
	screenGui.Parent = gui
end

return HudController
