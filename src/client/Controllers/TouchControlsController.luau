--!strict
--[[
	TouchControlsController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.TouchControlsController (ModuleScript)
	File:        src/client/Controllers/TouchControlsController.luau

	On-screen buttons for phones and tablets (GDD §13): Attack, Dodge, Skill, Lock, Next.
	Each button only calls InputController:Trigger(); no gameplay code lives in a button.

	Builds a ScreenGui named "TouchControls" in PlayerGui at runtime (no Studio UI needed).
	  - Shown only while the player is using touch (UserInputService.PreferredInput).
	  - Layout and labels come from InputConfig.Touch.
	  - Smaller on small screens, like Roblox's own jump button.
	  - P6-M4: a button marked Hidden (Skill 2) shows only when a controller asks:
	    TouchControlsController:SetActionButton("Skill2", true, "Lunge") (CombatController,
	    when the class has a Skill 2).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local InputController = require(script.Parent.InputController)

local localPlayer = Players.LocalPlayer

local BUTTON_COLOR = Color3.fromRGB(20, 22, 30)
local BUTTON_TRANSPARENCY = 0.35
local STROKE_COLOR = Color3.fromRGB(150, 170, 255)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local MAX_TEXT_SIZE = 24

local screenGui: ScreenGui
local uiScale: UIScale
local buttons: { [string]: TextButton } = {}

local TouchControlsController = {}

local function createButton(actionName: string, layout: InputConfig.TouchButton): TextButton
	local button = Instance.new("TextButton")
	button.Name = actionName
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	-- Measured from the bottom-right corner of the container (which sits in the screen corner).
	button.Position = UDim2.new(1, -layout.Offset.X, 1, -layout.Offset.Y)
	button.Size = UDim2.fromOffset(layout.Size, layout.Size)
	button.BackgroundColor3 = BUTTON_COLOR
	button.BackgroundTransparency = BUTTON_TRANSPARENCY
	button.BorderSizePixel = 0
	button.AutoButtonColor = true -- darkens while pressed
	button.Text = layout.Label
	button.TextColor3 = TEXT_COLOR
	button.TextScaled = true
	button.Font = Enum.Font.BuilderSansBold

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0) -- round button
	corner.Parent = button

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = STROKE_COLOR
	stroke.Thickness = 2
	stroke.Transparency = 0.3
	stroke.Parent = button

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0.15, 0)
	padding.PaddingRight = UDim.new(0.15, 0)
	padding.Parent = button

	local textSize = Instance.new("UITextSizeConstraint")
	textSize.MaxTextSize = MAX_TEXT_SIZE
	textSize.Parent = button

	-- React when the finger touches the button (not when it lifts), so attacks feel instant.
	-- MouseButton1 is accepted too, so the buttons also work if clicked in Studio.
	button.InputBegan:Connect(function(input: InputObject)
		if input.UserInputState ~= Enum.UserInputState.Begin then
			return
		end
		local inputType = input.UserInputType
		if inputType == Enum.UserInputType.Touch or inputType == Enum.UserInputType.MouseButton1 then
			InputController:Trigger(actionName, "Touch", "TouchButton")
		end
	end)

	return button
end

local function updateVisibility()
	screenGui.Enabled = UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

local function updateScale(camera: Camera)
	local viewport = camera.ViewportSize
	local shortSide = math.min(viewport.X, viewport.Y)
	if shortSide <= InputConfig.Touch.SmallScreenMaxAxis then
		uiScale.Scale = InputConfig.Touch.SmallScreenScale
	else
		uiScale.Scale = 1
	end
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function TouchControlsController:Init()
	screenGui = Instance.new("ScreenGui")
	screenGui.Name = "TouchControls"
	screenGui.ResetOnSpawn = false -- keep the buttons after the character respawns
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Enabled = false

	-- Invisible container in the bottom-right corner. UIScale shrinks it towards that corner.
	local container = Instance.new("Frame")
	container.Name = "Buttons"
	container.AnchorPoint = Vector2.new(1, 1)
	container.Position = UDim2.fromScale(1, 1)
	container.Size = UDim2.fromOffset(420, 320)
	container.BackgroundTransparency = 1
	container.Parent = screenGui

	uiScale = Instance.new("UIScale")
	uiScale.Parent = container

	-- Create the buttons in InputConfig.Actions order, so the order never changes between runs.
	for _, actionName in InputConfig.Actions do
		local layout = InputConfig.Touch.Buttons[actionName]
		if layout then
			local button = createButton(actionName, layout)
			button.Visible = not layout.Hidden
			button.Parent = container
			buttons[actionName] = button
		elseif not InputConfig.Touch.ScreenButtonActions[actionName] then
			warn(`[VOIDRA][Touch] {actionName} has no touch button in InputConfig.Touch.Buttons`)
		end
	end
	for actionName in InputConfig.Touch.Buttons do
		if not table.find(InputConfig.Actions, actionName) then
			warn(`[VOIDRA][Touch] InputConfig.Touch.Buttons has unknown action "{actionName}"`)
		end
	end
end

-- P6-M4: shows or hides an action's button and, if `label` is given, changes its text.
function TouchControlsController:SetActionButton(actionName: string, visible: boolean, label: string?)
	local button = buttons[actionName]
	if not button then
		return
	end
	button.Visible = visible
	if label then
		button.Text = label
	end
end

-- Runs once after every controller has finished Init(). Connect events and start loops here.
function TouchControlsController:Start()
	-- The camera normally exists by now; wait for it just in case.
	if not workspace.CurrentCamera then
		workspace:GetPropertyChangedSignal("CurrentCamera"):Wait()
	end
	local camera = workspace.CurrentCamera
	updateScale(camera)
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		updateScale(camera)
	end)

	updateVisibility()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateVisibility)

	screenGui.Parent = localPlayer:WaitForChild("PlayerGui")
end

return TouchControlsController
