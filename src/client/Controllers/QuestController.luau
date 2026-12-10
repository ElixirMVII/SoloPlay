--!strict
--[[
	QuestController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.QuestController (ModuleScript)
	File:        src/client/Controllers/QuestController.luau

	The main quest tracker (GDD §29, P4-M7), in the top left under the area name. It decides
	nothing: the server (QuestService) checks every step and sets two player attributes read
	here, and the text comes from Shared.Config.QuestConfig.

	  "Quest"      the current main quest's Id ("" when every main quest is done: no tracker)
	  "QuestStep"  the index of its current step

	  - The tracker shows "Quest · <title>" and the step's text, with (1/2) on quests that have
	    more than one step.
	  - A new step in the same quest shows "New goal: <text>" on the HUD message line.
	  - When the server sends PlayerStateSync("QuestComplete", { Quest, Exp, Materials }) the
	    tracker shows "Quest complete: <title>" and the reward for a few seconds, then the next
	    quest. Several at once are shown one after another.

	Replaces WorldController's goal line (P4-M3 to P4-M5).

	P7-M4: the quest log, a window opened by the "ToggleQuests" action (J on a keyboard, the
	"Quests" button on the screen for every device). It lists the main quests: the ones done,
	the current one with every step and its reward, and the ones still to come
	(QuestRules.log). It shows the same two attributes as the tracker.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemConfig = require(ReplicatedStorage.Shared.Config.ItemConfig)
local QuestConfig = require(ReplicatedStorage.Shared.Config.QuestConfig)
local QuestRules = require(ReplicatedStorage.Shared.Quest.QuestRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local InputController = require(script.Parent.InputController)
local HudController = require(script.Parent.HudController)
local MenuWindow = require(script.Parent.Parent.Hud.MenuWindow)
local Windows = require(script.Parent.Parent.Hud.Windows)

local PANEL_COLOR = Color3.fromRGB(10, 12, 18)
local TITLE_COLOR = Color3.fromRGB(255, 215, 120)
local STEP_COLOR = Color3.fromRGB(255, 255, 255)
local DONE_COLOR = Color3.fromRGB(120, 230, 150)
-- Under WorldController's area label (12, 12, 26 high).
local PANEL_POSITION = UDim2.fromOffset(12, 42)
local TITLE_HEIGHT = 20
local STEP_HEIGHT = 18
-- P7-M4: the quest log.
local LATER_COLOR = Color3.fromRGB(150, 155, 170)
local REWARD_COLOR = Color3.fromRGB(240, 200, 70)
local LOG_SIZE = Vector2.new(360, 300)
-- Same rule as the HUD: smaller on screens whose shorter side is at most this.
local SMALL_SCREEN_MAX_AXIS = 500
local SMALL_SCREEN_SCALE = 0.8

type Completion = { Title: string, Reward: string }

local localPlayer = Players.LocalPlayer
local quests: { QuestRules.Quest } = QuestConfig.Main :: any
local materialNames: { [string]: string } = {}
for materialType, material in ItemConfig.Materials do
	materialNames[materialType] = material.DisplayName
end

local panel: Frame
local titleLabel: TextLabel
local stepLabel: TextLabel
local shownQuest: string? = nil
local shownStep = 0
local loaded = false
local refreshQueued = false
local completions: { Completion } = {}
local showingCompletion = false
local logWindow: MenuWindow.Window? = nil

local QuestController = {}

local function currentQuest(): (string?, number)
	local quest = localPlayer:GetAttribute("Quest")
	local step = localPlayer:GetAttribute("QuestStep")
	return if type(quest) == "string" then quest else nil, if type(step) == "number" then step else 0
end

-- The current quest and step, or nothing when there is none (or the data has not loaded).
local function render()
	if showingCompletion then
		return
	end
	local questId, stepIndex = currentQuest()
	local quest = QuestRules.find(quests, questId)
	local step = if quest then quest.Steps[stepIndex] else nil
	if not quest or not step then
		panel.Visible = false
		return
	end
	titleLabel.Text = `Quest · {quest.Title}`
	titleLabel.TextColor3 = TITLE_COLOR
	stepLabel.Text = if #quest.Steps > 1 then `{step.Text} ({stepIndex}/{#quest.Steps})` else step.Text
	panel.Visible = true
end

-- P7-M4: fills the quest log from the current quest and step.
local function renderLog()
	local window = logWindow
	if not window then
		return
	end
	window.clear()
	local questId, stepIndex = currentQuest()
	local entries = QuestRules.log(quests, questId, stepIndex)
	local list = window.list
	if not entries then
		MenuWindow.label(list, 1, "Your quests are still loading.", LATER_COLOR, 16, false)
		return
	end
	local order = 0
	local function add(text: string, color: Color3, size: number, bold: boolean)
		order += 1
		MenuWindow.label(list, order, text, color, size, bold)
	end
	if questId == "" then
		add("Every main quest is done. More are coming.", DONE_COLOR, 16, true)
	end
	for _, entry in entries do
		if entry.State == "Done" then
			add(`Done · {entry.Title}`, DONE_COLOR, 15, false)
		elseif entry.State == "Later" then
			add(`Later · {entry.Title}`, LATER_COLOR, 15, false)
		else
			add(entry.Title, TITLE_COLOR, 18, true)
			for number, step in entry.Steps do
				if step.State == "Done" then
					add(`  {number}. {step.Text} (done)`, DONE_COLOR, 15, false)
				elseif step.State == "Now" then
					add(`  {number}. {step.Text}`, STEP_COLOR, 15, true)
				else
					add(`  {number}. {step.Text}`, LATER_COLOR, 15, false)
				end
			end
			local reward = QuestRules.describeReward(entry.Reward, materialNames, ItemConfig.MaterialOrder)
			if reward ~= "" then
				add(`  Reward: {reward}`, REWARD_COLOR, 15, false)
			end
		end
	end
end

local function setLogOpen(open: boolean, source: InputController.Source?)
	local window = logWindow
	if not window then
		return
	end
	if open then
		renderLog()
		Windows.opened("Quests")
	end
	window.setOpen(open)
	if open and source == "Gamepad" then
		-- A controller selects the close button; the list scrolls with the stick.
		GuiService.SelectedObject = window.closeButton
	elseif not open and window.contains(GuiService.SelectedObject) then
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
	if logWindow then
		logWindow.setScale(if shortSide <= SMALL_SCREEN_MAX_AXIS then SMALL_SCREEN_SCALE else 1)
	end
end

local function refresh()
	refreshQueued = false
	local questId, stepIndex = currentQuest()
	-- A new step in the same quest (the first state after joining shows no message).
	if loaded and questId ~= nil and questId == shownQuest and stepIndex ~= shownStep then
		local quest = QuestRules.find(quests, questId)
		local step = if quest then quest.Steps[stepIndex] else nil
		if step then
			HudController:ShowNotice(`New goal: {step.Text}`, QuestConfig.NewStepMessageSeconds)
		end
	end
	if questId ~= nil then
		loaded = true
	end
	shownQuest, shownStep = questId, stepIndex
	render()
	-- P7-M4: the "Quests" button appears once the quest data has loaded.
	local window = logWindow
	if window then
		window.setMenuVisible(questId ~= nil)
		if window.isOpen() then
			renderLog()
		end
	end
end

-- Both attributes usually change together; refresh once after them.
local function queueRefresh()
	if not refreshQueued then
		refreshQueued = true
		task.defer(refresh)
	end
end

local function showNextCompletion()
	local entry = table.remove(completions, 1)
	if not entry then
		showingCompletion = false
		render()
		return
	end
	showingCompletion = true
	titleLabel.Text = `Quest complete: {entry.Title}`
	titleLabel.TextColor3 = DONE_COLOR
	stepLabel.Text = entry.Reward
	panel.Visible = true
	task.delay(QuestConfig.CompleteMessageSeconds, showNextCompletion)
end

local function onStateSync(kind: unknown, payload: unknown)
	if kind ~= "QuestComplete" or type(payload) ~= "table" then
		return
	end
	local data = payload :: { [string]: unknown }
	local quest = QuestRules.find(quests, data.Quest)
	if not quest then
		return
	end
	local exp = if type(data.Exp) == "number" then data.Exp else 0
	local materials: { [string]: number } = {}
	if type(data.Materials) == "table" then
		for materialType, amount in data.Materials :: { [unknown]: unknown } do
			if type(materialType) == "string" and type(amount) == "number" then
				materials[materialType] = amount
			end
		end
	end
	local reward =
		QuestRules.describeReward({ Exp = exp, Materials = materials }, materialNames, ItemConfig.MaterialOrder)
	table.insert(completions, { Title = quest.Title, Reward = if reward ~= "" then reward else "Reward received" })
	if not showingCompletion then
		showNextCompletion()
	end
end

local function makeLabel(name: string, height: number, size: number, color: Color3, order: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Size = UDim2.fromOffset(0, height)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.BackgroundTransparency = 1
	label.Font = if order == 1 then Enum.Font.BuilderSansBold else Enum.Font.BuilderSans
	label.TextSize = size
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.LayoutOrder = order
	label.Text = ""
	return label
end

local function createPanel(): Frame
	local frame = Instance.new("Frame")
	frame.Name = "QuestTracker"
	frame.Position = PANEL_POSITION
	frame.Size = UDim2.fromOffset(0, 0)
	frame.AutomaticSize = Enum.AutomaticSize.XY
	frame.BackgroundColor3 = PANEL_COLOR
	frame.BackgroundTransparency = 0.4
	frame.BorderSizePixel = 0
	frame.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = frame
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.PaddingTop = UDim.new(0, 3)
	padding.PaddingBottom = UDim.new(0, 4)
	padding.Parent = frame
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame

	titleLabel = makeLabel("Title", TITLE_HEIGHT, 15, TITLE_COLOR, 1)
	titleLabel.Parent = frame
	stepLabel = makeLabel("Step", STEP_HEIGHT, 14, STEP_COLOR, 2)
	stepLabel.Parent = frame
	return frame
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function QuestController:Init()
	panel = createPanel()
	InputController:BindAction("ToggleQuests", function(source: InputController.Source)
		local window = logWindow
		if window then
			setLogOpen(not window.isOpen(), source)
		end
	end)
	Windows.register("Quests", function()
		setLogOpen(false, nil)
	end)
end

-- Runs once after every controller has finished Init(). Connect events and start loops here.
function QuestController:Start()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "Quests"
	screenGui.ResetOnSpawn = false -- keep it after the character respawns
	panel.Parent = screenGui

	-- P7-M4: the quest log and its button, above the HUD like the other windows.
	local logGui = Instance.new("ScreenGui")
	logGui.Name = "QuestLog"
	logGui.ResetOnSpawn = false
	logGui.DisplayOrder = 5
	logWindow = MenuWindow.create(logGui, {
		Name = "QuestLog",
		Title = "Quests",
		MenuLabel = "Quests",
		MenuRow = 0,
		Size = LOG_SIZE,
	}, {
		onMenuButton = function(input: InputObject)
			-- Like the other screen buttons: they go through the input layer (GDD §13).
			InputController:Trigger("ToggleQuests", sourceOf(input), "QuestsButton")
		end,
		onClose = function()
			setLogOpen(false, nil)
		end,
	})

	localPlayer:GetAttributeChangedSignal("Quest"):Connect(queueRefresh)
	localPlayer:GetAttributeChangedSignal("QuestStep"):Connect(queueRefresh)
	Remotes.get("PlayerStateSync").OnClientEvent:Connect(onStateSync)
	refresh()

	local playerGui = localPlayer:WaitForChild("PlayerGui")
	screenGui.Parent = playerGui
	logGui.Parent = playerGui

	if not workspace.CurrentCamera then
		workspace:GetPropertyChangedSignal("CurrentCamera"):Wait()
	end
	local camera = workspace.CurrentCamera :: Camera
	refreshScale(camera)
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		refreshScale(camera)
	end)
end

return QuestController
