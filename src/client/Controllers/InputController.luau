--!strict
--[[
	InputController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.InputController (ModuleScript)
	File:        src/client/Controllers/InputController.luau

	Turns player input into game actions (GDD §7.1, §7.7, §13). Every input path ends in
	InputController:Trigger(), so an action behaves the same on every device:
	  keyboard / mouse and controller -> read here with UserInputService
	  on-screen touch buttons         -> TouchControlsController calls Trigger()

	How other controllers use it:
	  -- The controller that owns an action handles it (one owner per action):
	  InputController:BindAction("Dodge", function(source) ... end)
	  -- Anyone can listen to every action (the HUD does, for feedback and the debug panel):
	  InputController.ActionTriggered:Connect(function(actionName, source, result, inputName) end)

	An action with no owner yet has result "Unavailable", and the HUD shows a short message.
	M2: no action has an owner yet. M3 binds BasicAttack, M4 the lock actions, M6 Dodge and Skill1.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

-- ClientBootstrap waits for game.Loaded, so ReplicatedStorage.Shared is already here.
local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local ActionBindings = require(ReplicatedStorage.Shared.Util.ActionBindings)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

-- Which input path triggered an action.
export type Source = "KeyboardMouse" | "Gamepad" | "Touch"
-- "Handled": the owning controller received it. "Unavailable": no owner yet.
export type Result = "Handled" | "Unavailable"
export type Handler = (source: Source) -> ()

local MOUSE_BUTTONS: { [EnumItem]: boolean } = {
	[Enum.UserInputType.MouseButton1] = true,
	[Enum.UserInputType.MouseButton2] = true,
	[Enum.UserInputType.MouseButton3] = true,
}

local GAMEPADS: { [EnumItem]: boolean } = {
	[Enum.UserInputType.Gamepad1] = true,
	[Enum.UserInputType.Gamepad2] = true,
	[Enum.UserInputType.Gamepad3] = true,
	[Enum.UserInputType.Gamepad4] = true,
	[Enum.UserInputType.Gamepad5] = true,
	[Enum.UserInputType.Gamepad6] = true,
	[Enum.UserInputType.Gamepad7] = true,
	[Enum.UserInputType.Gamepad8] = true,
}

local actionTriggered: Signal.Signal<string, Source, Result, string> = Signal.new()

local knownActions: { [string]: boolean } = {}
local handlers: { [string]: Handler } = {}
local keyboardMouseLookup: { [any]: string } = {}
local gamepadLookup: { [any]: string } = {}

local InputController = {}

-- Fires for every triggered action, handled or not: (actionName, source, result, inputName).
InputController.ActionTriggered = actionTriggered

local function warnUnbound(deviceName: string, bindings: { [string]: { any } }, ignore: { [string]: boolean }?)
	for _, actionName in ActionBindings.unbound(InputConfig.Actions, bindings, ignore) do
		warn(`[VOIDRA][Input] {actionName} has no {deviceName} binding in InputConfig`)
	end
end

local function onInputBegan(input: InputObject, gameProcessedEvent: boolean)
	-- gameProcessedEvent is true when Roblox or a UI already used this input: typing in chat,
	-- pressing a UI button (including our touch buttons), the Roblox menu. Ignore those.
	if gameProcessedEvent then
		return
	end

	local inputType = input.UserInputType
	if inputType == Enum.UserInputType.Keyboard then
		local actionName = keyboardMouseLookup[input.KeyCode]
		if actionName then
			InputController:Trigger(actionName, "KeyboardMouse", input.KeyCode.Name)
		end
	elseif MOUSE_BUTTONS[inputType] then
		local actionName = keyboardMouseLookup[inputType]
		if actionName then
			InputController:Trigger(actionName, "KeyboardMouse", inputType.Name)
		end
	elseif GAMEPADS[inputType] then
		local actionName = gamepadLookup[input.KeyCode]
		if actionName then
			InputController:Trigger(actionName, "Gamepad", input.KeyCode.Name)
		end
	end
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function InputController:Init()
	for _, actionName in InputConfig.Actions do
		knownActions[actionName] = true
	end

	-- Stops the game with a clear error if InputConfig has a typo or a key bound twice.
	keyboardMouseLookup = ActionBindings.build(InputConfig.Actions, InputConfig.KeyboardMouse, "KeyboardMouse")
	gamepadLookup = ActionBindings.build(InputConfig.Actions, InputConfig.Gamepad, "Gamepad")
	warnUnbound("KeyboardMouse", InputConfig.KeyboardMouse)
	warnUnbound("Gamepad", InputConfig.Gamepad, InputConfig.GamepadScreenOnly)
end

-- Runs once after every controller has finished Init(). Connect events and start loops here.
function InputController:Start()
	UserInputService.InputBegan:Connect(onInputBegan)
end

-- Makes `handler` the owner of `actionName`. Call it from another controller's Init() or Start().
function InputController:BindAction(actionName: string, handler: Handler)
	if not knownActions[actionName] then
		error(`[VOIDRA][Input] BindAction: unknown action "{actionName}"`, 2)
	end
	if handlers[actionName] then
		error(`[VOIDRA][Input] BindAction: "{actionName}" already has an owner`, 2)
	end
	handlers[actionName] = handler
end

-- The single entry point for every input path.
-- inputName is only for display, for example "Q", "ButtonX" or "TouchButton".
function InputController:Trigger(actionName: string, source: Source, inputName: string)
	if not knownActions[actionName] then
		warn(`[VOIDRA][Input] Trigger: unknown action "{actionName}" from {source}`)
		return
	end

	local handler = handlers[actionName]
	local result: Result = if handler then "Handled" else "Unavailable"
	if handler then
		-- task.spawn: if the handler errors, the error is shown but input keeps working.
		task.spawn(handler, source)
	end
	actionTriggered:Fire(actionName, source, result, inputName)
end

return InputController
