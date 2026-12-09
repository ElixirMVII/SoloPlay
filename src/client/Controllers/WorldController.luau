--!strict
--[[
	WorldController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.WorldController (ModuleScript)
	File:        src/client/Controllers/WorldController.luau

	Shows where the player is in the overworld (GDD §5.1, P4-M1). It decides nothing: the
	server (WorldService) works out the area and sets two player attributes read here.

	  - "AreaName": a small label in the top left shows it ("" outside every area hides it).
	    In a safe zone ("SafeZone" true) the label adds "Safe zone".
	  - When the area changes, HudController shows "Entering <area>" for a few seconds.
	  - P4-M3: the next goal of the first session (GDD §29) under the area label, from the
	    server's "TutorialDone" and "HunterRank" attributes: first the Tutorial Gate, then the
	    F Rank trial. "New goal: ..." when it changes. QuestService replaces this in P4-M7.
	  - P4-M4: between the two, while the weapon's socket is empty (no server "Core"
	    attribute), the goal is to socket a Monster Core.
	  - P4-M5: the F Rank trial is playable (in front of the Hunter Association). After it
	    (F Rank or above) the goal is a D Rank Gate, until quests take over in P4-M7.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local HudController = require(script.Parent.HudController)

local PANEL_COLOR = Color3.fromRGB(10, 12, 18)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local SAFE_COLOR = Color3.fromRGB(120, 230, 150)
local GOAL_COLOR = Color3.fromRGB(255, 215, 120)
local NEW_GOAL_SECONDS = 4

local localPlayer = Players.LocalPlayer

local areaLabel: TextLabel
local goalLabel: TextLabel
local shownName = ""
local refreshQueued = false
local shownGoal: string? = nil -- nil until the first goal is known
local goalQueued = false

local WorldController = {}

local function currentArea(): (string, boolean)
	local name = localPlayer:GetAttribute("AreaName")
	local safe = localPlayer:GetAttribute("SafeZone") == true
	return if type(name) == "string" then name else "", safe
end

local function refresh()
	refreshQueued = false
	local name, safe = currentArea()
	areaLabel.Visible = name ~= ""
	areaLabel.Text = if safe then `{name}  ·  Safe zone` else name
	areaLabel.TextColor3 = if safe then SAFE_COLOR else TEXT_COLOR
	if name ~= shownName then
		shownName = name
		if name ~= "" then
			local text = if safe then `Entering {name} · Safe zone` else `Entering {name}`
			HudController:ShowMessage(text, WorldConfig.EnterMessageSeconds)
		end
	end
end

-- The first session's next goal, or "" when there is none (or the data has not loaded).
local function currentGoal(): string
	local done = localPlayer:GetAttribute("TutorialDone")
	if done == false then
		return "Clear the Tutorial Gate in the Hunter Hub"
	elseif done == true and localPlayer:GetAttribute("Core") == nil then
		return "Socket your Monster Core (Bag, then Cores, or press V)"
	end
	local rank = localPlayer:GetAttribute("HunterRank")
	if done == true and rank == "Zero" then
		return "Pass the F Rank trial at the Hunter Association"
	elseif done == true and type(rank) == "string" then
		return "Clear a D Rank Gate (the Outskirts, east of the Hub)"
	end
	return ""
end

local function refreshGoal()
	goalQueued = false
	local goal = currentGoal()
	goalLabel.Visible = goal ~= ""
	goalLabel.Text = `Goal: {goal}`
	if goal ~= shownGoal then
		-- The first goal after joining is shown without a message.
		if shownGoal ~= nil and goal ~= "" then
			HudController:ShowMessage(`New goal: {goal}`, NEW_GOAL_SECONDS)
		end
		shownGoal = goal
	end
end

-- Both attributes usually change together; refresh once after them.
local function queueRefresh()
	if not refreshQueued then
		refreshQueued = true
		task.defer(refresh)
	end
end

local function createAreaLabel(): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = "AreaName"
	label.Position = UDim2.fromOffset(12, 12) -- top left, below the Roblox top bar
	label.Size = UDim2.fromOffset(0, 26)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.BackgroundColor3 = PANEL_COLOR
	label.BackgroundTransparency = 0.4
	label.BorderSizePixel = 0
	label.Font = Enum.Font.BuilderSansBold
	label.TextSize = 16
	label.TextColor3 = TEXT_COLOR
	label.Text = ""
	label.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = label
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.Parent = label
	return label
end

local function createGoalLabel(): TextLabel
	local label = createAreaLabel()
	label.Name = "Goal"
	label.Position = UDim2.fromOffset(12, 42) -- under the area label
	label.TextSize = 15
	label.TextColor3 = GOAL_COLOR
	return label
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function WorldController:Init()
	areaLabel = createAreaLabel()
	goalLabel = createGoalLabel()
end

-- Runs once after every controller has finished Init(). Connect events and start loops here.
function WorldController:Start()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "World"
	screenGui.ResetOnSpawn = false -- keep it after the character respawns
	areaLabel.Parent = screenGui
	goalLabel.Parent = screenGui

	localPlayer:GetAttributeChangedSignal("AreaName"):Connect(queueRefresh)
	localPlayer:GetAttributeChangedSignal("SafeZone"):Connect(queueRefresh)
	refresh()

	-- These often change together (a profile loading): refresh once after them.
	local function queueGoal()
		if not goalQueued then
			goalQueued = true
			task.defer(refreshGoal)
		end
	end
	localPlayer:GetAttributeChangedSignal("TutorialDone"):Connect(queueGoal)
	localPlayer:GetAttributeChangedSignal("HunterRank"):Connect(queueGoal)
	localPlayer:GetAttributeChangedSignal("Core"):Connect(queueGoal)
	refreshGoal()

	screenGui.Parent = localPlayer:WaitForChild("PlayerGui")
end

return WorldController
