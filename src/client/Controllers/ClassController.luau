--!strict
--[[
	ClassController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.ClassController (ModuleScript)
	File:        src/client/Controllers/ClassController.luau

	The Trainer screen in the Hunter Hub (GDD §17.9, P6-M1, Hud.TrainerPanel). The player walks
	to the Trainer and uses its prompt; the server answers with
	PlayerStateSync("OpenTrainer", { Class, Rows }) and this opens the screen.

	  - "Choose" sends ClassRequest("SetClass", classId); "Reset" sends
	    ClassRequest("ResetAttributes"). The server decides; its answers ("ClassChanged",
	    "AttributesReset", "ClassRefused") are shown on the screen's status line.
	  - Spent attribute points come from the server's STR / VIT / AGI / INT player attributes.
	  - "ClassUnlocked" (P6-M5: the class trial) shows a HUD message.
	  - The screen closes when the player walks away from the Trainer (the server would refuse
	    from there anyway) or presses X. Opening it closes the other windows.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local ClassConfig = require(ReplicatedStorage.Shared.Config.ClassConfig)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local ClassRules = require(ReplicatedStorage.Shared.Progression.ClassRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local TrainerPanel = require(script.Parent.Parent.Hud.TrainerPanel)
local Windows = require(script.Parent.Parent.Hud.Windows)
local HudController = require(script.Parent.HudController)

local localPlayer = Players.LocalPlayer

local WINDOW_NAME = "Trainer"
local MAX_TEXT = 32
local MAX_ROWS = 20
local DISTANCE_CHECK_SECONDS = 0.5
local WORLD_WAIT_SECONDS = 10
local UNLOCK_MESSAGE_SECONDS = 5
-- Same rule as the other screens: smaller on screens whose shorter side is at most this.
local SMALL_SCREEN_MAX_AXIS = 500
local SMALL_SCREEN_SCALE = 0.8

local REFUSAL_TEXT: { [string]: string } = {
	TooFar = "Too far from the Trainer. Walk back to it.",
	NotSafe = "Only in the Hunter Hub.",
	Locked = "You have not unlocked that class yet.",
	Already = "You already are that class.",
	NothingToReset = "You have no spent points to get back.",
}

local classes: ClassRules.Classes = ClassConfig.Classes :: any
local attributeNames: { string } = (ProgressionConfig.Attributes :: any).Names
local request: RemoteEvent
local panel: TrainerPanel.Panel? = nil
local trainer: BasePart? = nil
local rows: { TrainerPanel.Row } = {}

local ClassController = {}

local function usingGamepad(): boolean
	return string.sub(UserInputService:GetLastInputType().Name, 1, 7) == "Gamepad"
end

local function isShortText(value: unknown): boolean
	return type(value) == "string" and #value > 0 and #value <= MAX_TEXT
end

local function spentPoints(): number
	local spent = 0
	for _, name in attributeNames do
		local value = localPlayer:GetAttribute(name)
		if type(value) == "number" and value >= 0 and value % 1 == 0 then
			spent += value
		end
	end
	return spent
end

-- The class rows the server sent (our own server, but a wrong shape must not break the screen).
local function readRows(payload: unknown): { TrainerPanel.Row }?
	local list = if type(payload) == "table" then (payload :: { [string]: unknown }).Rows else nil
	if type(list) ~= "table" then
		return nil
	end
	local read: { TrainerPanel.Row } = {}
	for _, entry in list :: { unknown } do
		if #read >= MAX_ROWS then
			break
		end
		local row = if type(entry) == "table" then entry :: { [string]: unknown } else nil
		if row and isShortText(row.Id) then
			local id = row.Id :: string
			local def = classes[id]
			table.insert(read, {
				Id = id,
				-- Names and texts from the shared config when it knows the class.
				DisplayName = if def then def.DisplayName else id,
				Description = if def then def.Description else "",
				UnlockHint = if def then def.UnlockHint else nil,
				Unlocked = row.Unlocked == true,
				Current = row.Current == true,
			})
		end
	end
	return read
end

local function refresh()
	if panel then
		panel.update({ Rows = rows, Spent = spentPoints() })
	end
end

local function setOpen(open: boolean)
	local view = panel
	if not view then
		return
	end
	view.setOpen(open)
	if open then
		Windows.opened(WINDOW_NAME)
		refresh()
		view.setStatus("Choose a class. Changing is free here in the Hub.", false)
		if usingGamepad() then
			GuiService.SelectedObject = view.firstButton()
		end
	elseif view.contains(GuiService.SelectedObject) then
		GuiService.SelectedObject = nil
	end
end

local function reasonOf(payload: unknown): string?
	local reason = if type(payload) == "table" then (payload :: { [string]: unknown }).Reason else nil
	return if type(reason) == "string" then reason else nil
end

local function onStateSync(kind: unknown, payload: unknown)
	if kind == "OpenTrainer" then
		local read = readRows(payload)
		if read then
			rows = read
			setOpen(true)
		end
	elseif kind == "ClassChanged" then
		local read = readRows(payload)
		if read then
			rows = read
			refresh()
		end
		local class = if type(payload) == "table" then (payload :: { [string]: unknown }).Class else nil
		if panel and isShortText(class) then
			panel.setStatus(`You are now a {ClassRules.displayName(classes, class :: string)}.`, false)
		end
	elseif kind == "AttributesReset" then
		local refunded = if type(payload) == "table" then (payload :: { [string]: unknown }).Refunded else nil
		if panel and type(refunded) == "number" then
			panel.setStatus(`{refunded} point(s) back. Spend them in the character screen.`, false)
		end
	elseif kind == "ClassRefused" then
		local reason = reasonOf(payload)
		if panel then
			panel.setStatus(reason and REFUSAL_TEXT[reason] or "The Trainer refused that.", true)
		end
	elseif kind == "ClassUnlocked" then
		local class = if type(payload) == "table" then (payload :: { [string]: unknown }).Class else nil
		if isShortText(class) then
			local name = ClassRules.displayName(classes, class :: string)
			HudController:ShowMessage(`{name} unlocked! Choose it at the Trainer in the Hub.`, UNLOCK_MESSAGE_SECONDS)
		end
	end
end

-- Closes the screen when the player has walked away from the Trainer.
local function watchDistance()
	while true do
		task.wait(DISTANCE_CHECK_SECONDS)
		local view = panel
		local target = trainer
		if view and target and view.isOpen() then
			local character = localPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local far = not root
				or not root:IsA("BasePart")
				or (root.Position - target.Position).Magnitude > ClassConfig.TrainerRange
			if far then
				setOpen(false)
			end
		end
	end
end

local function findTrainer()
	local overworld = workspace:WaitForChild("Overworld", WORLD_WAIT_SECONDS)
	local folder = overworld and overworld:WaitForChild("Npcs", WORLD_WAIT_SECONDS)
	local found = folder and folder:WaitForChild("Trainer", WORLD_WAIT_SECONDS)
	if found and found:IsA("BasePart") then
		trainer = found
	end
end

local function refreshScale(camera: Camera)
	local viewport = camera.ViewportSize
	local shortSide = math.min(viewport.X, viewport.Y)
	if panel then
		panel.setScale(if shortSide <= SMALL_SCREEN_MAX_AXIS then SMALL_SCREEN_SCALE else 1)
	end
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function ClassController:Init()
	Windows.register(WINDOW_NAME, function()
		setOpen(false)
	end)
end

-- Runs once after every controller has finished Init(). Connect events and start loops here.
function ClassController:Start()
	request = Remotes.get("ClassRequest")

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "Trainer"
	screenGui.ResetOnSpawn = false
	-- Above the HUD, like the bag.
	screenGui.DisplayOrder = 5
	screenGui.Parent = localPlayer:WaitForChild("PlayerGui")

	panel = TrainerPanel.create(screenGui, {
		onClose = function()
			setOpen(false)
		end,
		onChoose = function(classId: string)
			request:FireServer("SetClass", classId)
		end,
		onReset = function()
			request:FireServer("ResetAttributes")
		end,
	})

	Remotes.get("PlayerStateSync").OnClientEvent:Connect(onStateSync)
	for _, name in attributeNames do
		localPlayer:GetAttributeChangedSignal(name):Connect(refresh)
	end

	task.spawn(function()
		findTrainer()
		watchDistance()
	end)

	if not workspace.CurrentCamera then
		workspace:GetPropertyChangedSignal("CurrentCamera"):Wait()
	end
	local camera = workspace.CurrentCamera :: Camera
	refreshScale(camera)
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		refreshScale(camera)
	end)
end

return ClassController
