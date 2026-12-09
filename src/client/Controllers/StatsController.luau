--!strict
--[[
	StatsController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.StatsController (ModuleScript)
	File:        src/client/Controllers/StatsController.luau

	The character screen (GDD §6.2, §13, P2-M3): shows level, attributes and unspent stat
	points, and sends requests to spend them. It never changes a value itself: the server
	checks every request and the screen only shows the server's player attributes
	(Level, StatPoints, STR, VIT, AGI, INT; P4-M2: HunterRank, shown before the level; P6-M1:
	Class, after the rank).

	Opening and closing is the "ToggleStats" action (InputConfig): C on a keyboard, D-pad down
	on a controller, and the "Stats" button on the screen (mouse and touch), which forwards to
	InputController like the touch buttons do.
	Each "+" sends AttributeRequest:FireServer(name, 1).
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local RankConfig = require(ReplicatedStorage.Shared.Config.RankConfig)
local ClassConfig = require(ReplicatedStorage.Shared.Config.ClassConfig)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local AttributeRules = require(ReplicatedStorage.Shared.Progression.AttributeRules)
local RankRules = require(ReplicatedStorage.Shared.Progression.RankRules)
local ClassRules = require(ReplicatedStorage.Shared.Progression.ClassRules)
local InputController = require(script.Parent.InputController)
local StatsPanel = require(script.Parent.Parent.Hud.StatsPanel)
local Windows = require(script.Parent.Parent.Hud.Windows)

local localPlayer = Players.LocalPlayer

-- Same rule as the HUD: smaller on screens whose shorter side is at most this.
local SMALL_SCREEN_MAX_AXIS = 500
local SMALL_SCREEN_SCALE = 0.8
-- A request the server has not answered by then is forgotten (it was refused).
local PENDING_TIMEOUT_SECONDS = 2

local attributeConfig: AttributeRules.Config = ProgressionConfig.Attributes :: any
local hunterRanks: { RankRules.Rank } = RankConfig.Hunter :: any
local classes: ClassRules.Classes = ClassConfig.Classes :: any

local remote: RemoteEvent
local panel: StatsPanel.Panel? = nil
-- Points sent to the server but not yet shown back in StatPoints.
local pending = 0
local pendingToken = 0
local shownPoints: number? = nil
local refreshQueued = false

local StatsController = {}

-- The Hunter rank's display name (P4-M2) and the class (P6-M1), or nil before the server
-- has set the rank.
local function rankName(): string?
	local rank = localPlayer:GetAttribute("HunterRank")
	if type(rank) ~= "string" then
		return nil
	end
	local class = localPlayer:GetAttribute("Class")
	local text = RankRules.displayName(hunterRanks, rank)
	return if type(class) == "string" then `{text}  ·  {ClassRules.displayName(classes, class)}` else text
end

local function wholeAttribute(name: string): number?
	local value = localPlayer:GetAttribute(name)
	if type(value) == "number" and value >= 0 and value % 1 == 0 then
		return value
	end
	return nil
end

local function refresh()
	refreshQueued = false
	local view = panel
	if not view then
		return
	end
	local level = wholeAttribute("Level")
	local points = wholeAttribute("StatPoints")
	if not level or not points then
		-- Data not loaded yet (or failed to load): nothing to show.
		view.setMenuVisible(false)
		view.setOpen(false)
		return
	end

	-- Requests the server answered lowered StatPoints; level-ups and resets raise it.
	if shownPoints and points < shownPoints then
		pending = math.max(0, pending - (shownPoints - points))
	end
	shownPoints = points

	local rows: { StatsPanel.Row } = {}
	for _, name in attributeConfig.Names do
		local value = wholeAttribute(name) or 0
		table.insert(
			rows,
			{ Name = name, Value = value, Effect = AttributeRules.describe(name, value, attributeConfig) }
		)
	end
	view.setMenuVisible(true)
	view.update({
		Level = level,
		StatPoints = math.max(0, points - pending),
		Power = wholeAttribute("Power"),
		Rank = rankName(),
		Rows = rows,
	})
end

-- Several attributes change together; draw once after they have all arrived.
local function queueRefresh()
	if not refreshQueued then
		refreshQueued = true
		task.defer(refresh)
	end
end

local function setOpen(open: boolean, source: InputController.Source?)
	local view = panel
	if not view then
		return
	end
	view.setOpen(open)
	if open then
		Windows.opened("Stats")
	end
	if open and source == "Gamepad" then
		-- A controller selects the first "+" so it can be pressed with A.
		GuiService.SelectedObject = view.firstButton()
	elseif not open and view.contains(GuiService.SelectedObject) then
		GuiService.SelectedObject = nil
	end
end

local function onSpend(name: string)
	local points = wholeAttribute("StatPoints") or 0
	if points - pending <= 0 then
		return
	end
	pending += 1
	pendingToken += 1
	local token = pendingToken
	remote:FireServer(name, 1)
	queueRefresh()
	-- If the server refuses (it does not answer refusals), stop holding the point back.
	task.delay(PENDING_TIMEOUT_SECONDS, function()
		if token == pendingToken and pending > 0 then
			pending = 0
			queueRefresh()
		end
	end)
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
	if panel then
		panel.setScale(if shortSide <= SMALL_SCREEN_MAX_AXIS then SMALL_SCREEN_SCALE else 1)
	end
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function StatsController:Init()
	InputController:BindAction("ToggleStats", function(source: InputController.Source)
		-- Nothing to show before the panel exists and the player's data has loaded.
		if not panel or wholeAttribute("Level") == nil then
			return
		end
		setOpen(not panel.isOpen(), source)
	end)
	Windows.register("Stats", function()
		setOpen(false, nil)
	end)
end

-- Runs once after every controller has finished Init(). Connect events and start loops here.
function StatsController:Start()
	remote = Remotes.get("AttributeRequest")

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "Stats"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = false
	-- Above the HUD (DisplayOrder 0), so the open panel covers it.
	screenGui.DisplayOrder = 5
	screenGui.Parent = localPlayer:WaitForChild("PlayerGui")

	panel = StatsPanel.create(screenGui, {
		onMenuButton = function(input: InputObject)
			-- Like the touch buttons: screen buttons go through the input layer (GDD §13).
			InputController:Trigger("ToggleStats", sourceOf(input), "StatsButton")
		end,
		onClose = function()
			setOpen(false, nil)
		end,
		onSpend = onSpend,
	})

	local watched = { "Level", "StatPoints", "Power", "HunterRank", "Class" }
	for _, name in attributeConfig.Names do
		table.insert(watched, name)
	end
	for _, name in watched do
		localPlayer:GetAttributeChangedSignal(name):Connect(queueRefresh)
	end
	refresh()

	if not workspace.CurrentCamera then
		workspace:GetPropertyChangedSignal("CurrentCamera"):Wait()
	end
	local camera = workspace.CurrentCamera :: Camera
	refreshScale(camera)
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		refreshScale(camera)
	end)
end

return StatsController
