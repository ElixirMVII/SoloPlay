--!strict
--[[
	ReviveController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.ReviveController (ModuleScript)
	File:        src/client/Controllers/ReviveController.luau

	Shows the downed state and revive prompts (GDD §9.1, P3b-M3). It decides nothing: the
	server downs players, measures every revive and sets the attributes read here.

	  - While the local player's "Downed" attribute is true, a panel in the middle of the
	    screen counts down to "DownedUntil" (server time).
	  - The revive prompt on the local player's own character is hidden on this screen
	    (Enabled is changed only here; the server would refuse a self-revive anyway).
	  - A teammate's revive prompt shows the mana it costs, from DungeonConfig.Revive and the
	    local "MaxMana" attribute, and says so when the player has too little.
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DungeonConfig = require(ReplicatedStorage.Shared.Config.DungeonConfig)
local ReviveRules = require(ReplicatedStorage.Shared.Dungeon.ReviveRules)

local ReviveController = {}

local localPlayer = Players.LocalPlayer

local PROMPT_NAME = "RevivePrompt"
local TIMER_INTERVAL = 0.2
local PANEL_COLOR = Color3.fromRGB(40, 8, 12)
local TITLE_COLOR = Color3.fromRGB(255, 110, 110)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)

local panel: Frame
local timerLabel: TextLabel
local running = false

local function numberAttribute(name: string): number
	local value = localPlayer:GetAttribute(name)
	return if type(value) == "number" and value == value then value else 0
end

local function isDowned(): boolean
	return localPlayer:GetAttribute("Downed") == true
end

local function makePanel(parent: Instance)
	local frame = Instance.new("Frame")
	frame.Name = "DownedPanel"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.38)
	frame.Size = UDim2.fromOffset(320, 72)
	frame.BackgroundColor3 = PANEL_COLOR
	frame.BackgroundTransparency = 0.25
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = frame

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromOffset(0, 8)
	title.Size = UDim2.new(1, 0, 0, 28)
	title.Font = Enum.Font.BuilderSansBold
	title.TextSize = 26
	title.TextColor3 = TITLE_COLOR
	title.Text = "YOU ARE DOWN"
	title.Parent = frame

	local line = Instance.new("TextLabel")
	line.Name = "Timer"
	line.BackgroundTransparency = 1
	line.Position = UDim2.fromOffset(0, 40)
	line.Size = UDim2.new(1, 0, 0, 22)
	line.Font = Enum.Font.BuilderSans
	line.TextSize = 17
	line.TextColor3 = TEXT_COLOR
	line.Text = ""
	line.Parent = frame

	panel = frame
	timerLabel = line
end

local function refreshTimer()
	local left = ReviveRules.timeLeft(numberAttribute("DownedUntil"), workspace:GetServerTimeNow())
	timerLabel.Text = `A teammate can revive you · {math.ceil(left)} s`
end

local function onDownedChanged()
	local down = isDowned()
	panel.Visible = down
	if not down or running then
		return
	end
	running = true
	task.spawn(function()
		while isDowned() do
			refreshTimer()
			task.wait(TIMER_INTERVAL)
		end
		running = false
		panel.Visible = false
	end)
end

-- Hides the revive prompt on our own character (shown to teammates only).
local function watchCharacter(character: Model)
	local function check(descendant: Instance)
		if descendant:IsA("ProximityPrompt") and descendant.Name == PROMPT_NAME then
			descendant.Enabled = false
		end
	end
	for _, descendant in character:GetDescendants() do
		check(descendant)
	end
	character.DescendantAdded:Connect(check)
end

-- A teammate's revive prompt came on screen: show what it costs.
local function onPromptShown(prompt: ProximityPrompt)
	if prompt.Name ~= PROMPT_NAME then
		return
	end
	local cost = ReviveRules.reviveCost(numberAttribute("MaxMana"), DungeonConfig.Revive.ManaCostFraction)
	if numberAttribute("Mana") >= cost then
		prompt.ActionText = `Revive ({cost} mana)`
	else
		prompt.ActionText = `Need {cost} mana to revive`
	end
end

-- Runs once at startup, before any Start(). Must not yield.
function ReviveController:Init() end

-- Runs once after every controller has finished Init().
function ReviveController:Start()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "Downed"
	screenGui.ResetOnSpawn = false
	screenGui.DisplayOrder = 3
	screenGui.Parent = localPlayer:WaitForChild("PlayerGui")
	makePanel(screenGui)

	localPlayer:GetAttributeChangedSignal("Downed"):Connect(onDownedChanged)
	onDownedChanged()
	if localPlayer.Character then
		watchCharacter(localPlayer.Character)
	end
	localPlayer.CharacterAdded:Connect(watchCharacter)
	ProximityPromptService.PromptShown:Connect(onPromptShown)
end

return ReviveController
