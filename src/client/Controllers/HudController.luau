--!strict
--[[
	HudController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.HudController (ModuleScript)
	File:        src/client/Controllers/HudController.luau

	The on-screen HUD (GDD §13). Builds a ScreenGui named "HUD" in PlayerGui at runtime.
	It only listens to other controllers; it never decides game results.

	M2:
	  - Message line: short feedback such as "No target in front of you".
	  - Input debug panel (Studio only, InputConfig.DebugOverlayInStudio): the last action,
	    which device triggered it, and a count per action and device. Used for the M2 test.
	M3:
	  - Damage numbers above enemies, only when the server confirms a hit.
	  - Debug panel line with the last combat result or rejection from the server.
	M4:
	  - Target indicator on the locked enemy: a red outline and a marker above it.
	  - Messages when lock finds no target or a target is lost; lock line in the debug panel.
	M6:
	  - HP bar, mana bar and Dodge / Skill cooldowns at the bottom centre (Hud.StatusBars).
	    Roblox's own health bar (top right) is turned off.
	  - Messages: "Not enough mana", "Skill is not ready", "Dodged!".
	P2-M2:
	  - Level and EXP bar (from the server's Level / Exp player attributes), "+40 EXP" and
	    "Level up!" when they grow.
	P2-M3:
	  - The HP bar follows max HP changes (VIT); the Dodge cooldown shade uses the AGI cooldown.
	    The character screen itself is StatsController.
	P2-M5:
	  - Power (the server's "Power" player attribute) next to the level.
	P3a-M1:
	  - ShowMessage lets other controllers (DungeonController) use the message line.
	P4-M2:
	  - Hunter rank (the server's "HunterRank" player attribute) above the panel's left end;
	    "Promoted to F Rank!" when the server sends PlayerStateSync("RankUp", { Rank }).
	P4-M4:
	  - Monster Cores: "Dodged! +15 mana (Echo Core)"; damage numbers for the Ember Core's
	    burn (small) and the Quake Core's shockwave (big).
	P6-M1:
	  - The class (the server's "Class" player attribute) above the panel's right end.
	P6-M4:
	  - The class's Skill 2 slot (the Duelist's "Lunge", R) left of Dodge, only for a class
	    that has one; "Skill 2 is not ready" and "Your class has no Skill 2" messages.
	P6-M3:
	  - Riposte (Duelist): "Dodged! Riposte ready" after an evaded hit, a "Riposte" timer above
	    the class while the server's "RiposteUntil" window is open, and a "Riposte!" message
	    with bigger cyan damage numbers when the bonus hit lands.
	P6-M6:
	  - The Shield Brute's guard: "Blocked! Hit it from the side or back" when its shield stops
	    our sword hit, "Guard broken! Strike now" when our Riposte hit breaks it.
	P7-M4:
	  - The message line uses Shared.Ui.MessageQueue, so messages never overlap or get lost:
	    ShowMessage is quick feedback to the player's own action (white, replaced by newer
	    feedback); ShowNotice is something that happened (gold, waits its turn: "Level up!",
	    "Promoted to F Rank!", "Entering ...", "New goal: ..."). Feedback pauses a notice.
	  - Action labels come from InputConfig.Labels.
	P7-M3 (phones):
	  - At most UiConfig.Effects.MaxDamageNumbers damage numbers at once (the oldest goes first).
	  - The Riposte window is read when its attribute changes, not every frame.
	P7-M5:
	  - Sounds (SoundController; silent until SoundConfig has ids): Hit or Riposte when the
	    server confirms our attack hit something (not for each Ember burn tick), Guarded,
	    Evaded, Hurt when our health drops, Notice when a gold notice comes on the line.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local CoreConfig = require(ReplicatedStorage.Shared.Config.CoreConfig)
local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local MessageQueue = require(ReplicatedStorage.Shared.Ui.MessageQueue)
local FifoLimit = require(ReplicatedStorage.Shared.Util.FifoLimit)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local RankConfig = require(ReplicatedStorage.Shared.Config.RankConfig)
local ClassConfig = require(ReplicatedStorage.Shared.Config.ClassConfig)
local LevelRules = require(ReplicatedStorage.Shared.Progression.LevelRules)
local RankRules = require(ReplicatedStorage.Shared.Progression.RankRules)
local ClassRules = require(ReplicatedStorage.Shared.Progression.ClassRules)
local RiposteRules = require(ReplicatedStorage.Shared.Combat.RiposteRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local CombatController = require(script.Parent.CombatController)
local InputController = require(script.Parent.InputController)
local TargetLockController = require(script.Parent.TargetLockController)
local SoundController = require(script.Parent.SoundController)
local StatusBars = require(script.Parent.Parent.Hud.StatusBars)

local localPlayer = Players.LocalPlayer

local RANK_UP_SECONDS = 4
local DAMAGE_NUMBER_SECONDS = 0.7
local DAMAGE_NUMBER_COLOR = Color3.fromRGB(255, 220, 90)
local FINISHER_COLOR = Color3.fromRGB(255, 120, 60)
local RIPOSTE_NUMBER_COLOR = Color3.fromRGB(110, 230, 255) -- P6-M3
local LOCK_COLOR = Color3.fromRGB(255, 70, 70)

-- Same rule as the touch buttons: smaller HUD when the shorter screen side is at most this.
local SMALL_SCREEN_MAX_AXIS = 500
local SMALL_SCREEN_SCALE = 0.8

-- Messages for combat actions the client or the server refused.
local COMBAT_MESSAGES: { [string]: string } = {
	NotEnoughMana = "Not enough mana",
	DodgeCooldown = "Dodge is not ready",
	Skill1Cooldown = "Skill is not ready",
	Skill2Cooldown = "Skill 2 is not ready", -- P6-M4
	NoSkill = "Your class has no Skill 2 (change class at the Trainer)", -- P6-M4
	SafeZone = "No fighting in a safe zone", -- P4-M1: the client or the server refused
}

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
local NOTICE_COLOR = Color3.fromRGB(255, 215, 120) -- P7-M4: notices are gold, feedback white

-- Words shown to the player for each action (the code names stay in English camel case).
local ACTION_LABELS: { [string]: string } = InputConfig.Labels :: any
local messageConfig: MessageQueue.Config = UiConfig.Messages :: any

-- Count per input path: { KeyboardMouse = 0, Gamepad = 0, Touch = 0 }
type Counts = { [string]: number }

local screenGui: ScreenGui
local bars: StatusBars.Bars
local healthConnections: { RBXScriptConnection } = {}
-- Last level / EXP shown, to work out how much was gained (nil until the profile loads).
local shownLevel: number? = nil
local shownExp = 0
local progressRefreshQueued = false
local playerGui: Instance? = nil
local messageLabel: TextLabel
local debugLabel: TextLabel? = nil

-- P7-M4: what the message line shows (notices in line, the latest feedback).
local messages = MessageQueue.new()
-- Increases every time the line is redrawn, so an old timer does not redraw it again.
local messageTimer = 0
-- P7-M5: the notice whose sound has played (a paused notice coming back plays no sound).
local soundedNotice: MessageQueue.Entry? = nil
local counts: { [string]: Counts } = {}
local lastLine = "(none yet)"
local lastCombatLine = "(none yet)"
local lastLockLine = "none"

-- The current target indicator (destroyed when the target changes).
local indicatorBillboard: BillboardGui? = nil
local indicatorHighlight: Highlight? = nil

-- P7-M3: damage numbers on screen (the oldest goes when there are too many).
local damageNumbers = FifoLimit.new(UiConfig.Effects.MaxDamageNumbers)
-- P6-M3 / P7-M3: the server's "RiposteUntil" attribute, kept up to date by its change signal.
local riposteUntil: number? = nil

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

-- Draws what the line shows now and sets a timer for its next change.
local function refreshMessage()
	local now = os.clock()
	local text, kind = MessageQueue.current(messages, now, messageConfig)
	if kind == "Notice" and messages.Notice ~= soundedNotice then
		soundedNotice = messages.Notice
		SoundController:Play("Notice")
	end
	messageLabel.Visible = text ~= nil
	messageLabel.Text = text or ""
	messageLabel.TextColor3 = if kind == "Notice" then NOTICE_COLOR else TEXT_COLOR
	messageTimer += 1
	local token = messageTimer
	local changeAt = MessageQueue.nextChange(messages, messageConfig)
	if changeAt then
		task.delay(math.max(0, changeAt - now), function()
			if token == messageTimer then
				refreshMessage()
			end
		end)
	end
end

-- Quick feedback to the player's own action: shown at once, replaces older feedback.
local function showMessage(text: string, seconds: number?)
	MessageQueue.feedback(messages, text, seconds or UiConfig.Messages.FeedbackSeconds, os.clock(), messageConfig)
	refreshMessage()
end

-- P7-M4: something that happened: waits its turn and is never replaced.
local function showNotice(text: string, seconds: number?)
	MessageQueue.notice(messages, text, seconds or UiConfig.Messages.NoticeSeconds, os.clock(), messageConfig)
	refreshMessage()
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
local function showDamageNumber(model: Model, damage: number, isFinisher: boolean, isRiposte: boolean?)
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
	label.TextSize = if isRiposte then 32 elseif isFinisher then 30 else 24
	label.TextColor3 = if isRiposte
		then RIPOSTE_NUMBER_COLOR
		elseif isFinisher then FINISHER_COLOR
		else DAMAGE_NUMBER_COLOR
	label.TextStrokeTransparency = 0.3
	label.Text = tostring(damage)
	label.Parent = billboard
	-- A BillboardGui shows in PlayerGui when its Adornee is set.
	billboard.Parent = playerGui
	local oldest = FifoLimit.add(damageNumbers, billboard)
	if oldest then
		(oldest :: BillboardGui):Destroy()
	end

	local info = TweenInfo.new(DAMAGE_NUMBER_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(billboard, info, { StudsOffset = startOffset + Vector3.new(0, 2, 0) }):Play()
	TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(DAMAGE_NUMBER_SECONDS, function()
		FifoLimit.remove(damageNumbers, billboard)
		billboard:Destroy()
	end)
end

local function onAttackResult(action: string, step: number, hits: { CombatController.Hit }, riposte: boolean)
	-- Big orange numbers for the combo finisher and for the skill; bigger cyan ones for a
	-- Riposte hit (P6-M3).
	local isBig = action ~= "CoreBurn"
		and (action == "Skill1" or action == "Skill2" or step == CombatConfig.BasicAttack.Combo.HitCount)
	local parts = {}
	for _, hit in hits do
		if typeof(hit.Model) == "Instance" and hit.Model:IsA("Model") and type(hit.Damage) == "number" then
			showDamageNumber(hit.Model, hit.Damage, isBig, riposte)
		end
		table.insert(parts, string.format("%s -%s", tostring(hit.TargetId), tostring(hit.Damage)))
	end
	local summary = if #parts > 0 then table.concat(parts, ", ") else "no hit"
	if action == "Skill1" then
		lastCombatLine = "Spin Slash: " .. summary
	elseif action == "Skill2" then
		lastCombatLine = `{CombatController:GetSkill2Name() or "Skill 2"}: {summary}`
	elseif action == "CoreBurn" then
		lastCombatLine = "Ember burn: " .. summary
	elseif action == "CoreShockwave" then
		lastCombatLine = "Quake shockwave: " .. summary
	else
		lastCombatLine = string.format("hit %d: %s%s", step, if riposte then "Riposte! " else "", summary)
	end
	if riposte then
		showMessage("Riposte!")
	end
	-- P7-M5: one sound per attack. The Ember burn ticks often, so it has none.
	if #hits > 0 and action ~= "CoreBurn" then
		SoundController:Play(if riposte then "Riposte" else "Hit")
	end
	refreshDebug()
end

local function onRejected(reason: string)
	lastCombatLine = "rejected " .. reason
	local message = COMBAT_MESSAGES[reason]
	if message then
		showMessage(message)
	end
	refreshDebug()
end

-- The client did not send the request (cooldown or mana known in advance).
local function onBlocked(action: string, reason: string)
	local key = if reason == "Cooldown" then action .. "Cooldown" else reason
	showMessage(COMBAT_MESSAGES[key] or reason)
end

local function onEvaded()
	-- P6-M3: the server opens the Duelist's Riposte window on this same hit.
	local class = localPlayer:GetAttribute("Class")
	local hasRiposte = ClassRules.passive(ClassConfig.Classes :: any, class) == "Riposte"
	showMessage(if hasRiposte then "Dodged! Riposte ready: strike now" else "Dodged!")
	SoundController:Play("Evaded")
	lastCombatLine = "dodged an enemy hit"
	refreshDebug()
end

-- P4-M4: the socketed Core gave mana back (the Echo Core after a dodge).
local function onCoreEffect(coreType: string, mana: number)
	local def = CoreConfig.Cores[coreType]
	local name = if def then def.DisplayName else "Core"
	showMessage(`Dodged! +{math.floor(mana + 0.5)} mana ({name})`)
	lastCombatLine = `{name}: +{mana} mana`
	refreshDebug()
end

-- P6-M6: the Shield Brute's shield stopped our sword hit, or our Riposte hit broke it.
local function onGuarded(result: string)
	if result == "Broken" then
		showMessage("Guard broken! Strike now")
		lastCombatLine = "guard broken"
	else
		showMessage("Blocked! Hit it from the side or back")
		SoundController:Play("Guarded")
		lastCombatLine = "blocked by a shield"
	end
	refreshDebug()
end

-- ===== HP, mana and cooldown bars =====

local function numberAttribute(name: string): number
	local value = localPlayer:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function refreshMana()
	bars.setMana(numberAttribute("Mana"), numberAttribute("MaxMana"))
end

-- Level and Exp change as two attributes; wait one moment so both have arrived, then draw.
local function refreshProgress()
	progressRefreshQueued = false
	local level = localPlayer:GetAttribute("Level")
	local exp = localPlayer:GetAttribute("Exp")
	if type(level) ~= "number" or type(exp) ~= "number" then
		bars.setLevel(nil, 0, nil)
		return
	end
	local levelConfig: LevelRules.Config = ProgressionConfig :: any
	bars.setLevel(level, exp, LevelRules.expToNext(level, levelConfig))

	local previousLevel = shownLevel
	if previousLevel then
		local gained = LevelRules.totalExp(level, exp, levelConfig)
			- LevelRules.totalExp(previousLevel, shownExp, levelConfig)
		if level > previousLevel then
			bars.showGain(string.format("Level up!  Lv %d", level))
			showNotice(string.format("Level up! You are now level %d", level))
		elseif gained > 0 then
			bars.showGain(string.format("+%d EXP", gained))
		end
	end
	shownLevel, shownExp = level, exp
end

local function queueProgressRefresh()
	if not progressRefreshQueued then
		progressRefreshQueued = true
		task.defer(refreshProgress)
	end
end

local function watchHealth(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	-- Skip if this character was already replaced while we waited.
	if character ~= localPlayer.Character or not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	for _, connection in healthConnections do
		connection:Disconnect()
	end
	table.clear(healthConnections)
	local function show()
		bars.setHealth(humanoid.Health, humanoid.MaxHealth)
	end
	show()
	-- P7-M5: a sound when our health drops (not when it grows back).
	local lastHealth = humanoid.Health
	table.insert(
		healthConnections,
		humanoid.HealthChanged:Connect(function(health: number)
			if health < lastHealth then
				SoundController:Play("Hurt")
			end
			lastHealth = health
			show()
		end)
	)
	-- Max HP changes with VIT (P2-M3), sometimes without a change in HP.
	table.insert(healthConnections, humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(show))
end

-- Every frame: how long until Dodge and Skill are ready (server time, so it matches the server).
local function refreshCooldowns()
	local now = workspace:GetServerTimeNow()
	bars.setCooldown("Dodge", CombatController:GetReadyAt("Dodge") - now, CombatController:GetCooldownSeconds("Dodge"))
	bars.setCooldown(
		"Skill1",
		CombatController:GetReadyAt("Skill1") - now,
		CombatController:GetCooldownSeconds("Skill1")
	)
	bars.setCooldown(
		"Skill2",
		CombatController:GetReadyAt("Skill2") - now,
		CombatController:GetCooldownSeconds("Skill2")
	)
	-- P6-M3: the Duelist's Riposte window (server time; 0 = closed).
	bars.setRiposte(RiposteRules.remaining(riposteUntil, now), ClassConfig.Riposte.WindowSeconds)
end

local function refreshScale(camera: Camera)
	local viewport = camera.ViewportSize
	local small = math.min(viewport.X, viewport.Y) <= SMALL_SCREEN_MAX_AXIS
	bars.setScale(if small then SMALL_SCREEN_SCALE else 1)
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
	-- Top left, below the area name and the quest tracker (P4-M8: was 72, under the old goal line).
	label.Position = UDim2.fromOffset(12, 100)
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
	for _, problem in MessageQueue.checkConfig(messageConfig) do
		warn(`[VOIDRA][Hud] UiConfig.Messages: {problem}`)
	end

	screenGui = Instance.new("ScreenGui")
	screenGui.Name = "HUD"
	screenGui.ResetOnSpawn = false -- keep the HUD after the character respawns
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.DisplayOrder = 1 -- above TouchControls (0), so messages are never hidden

	messageLabel = createMessageLabel()
	messageLabel.Parent = screenGui

	bars = StatusBars.create(screenGui)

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
	CombatController.Blocked:Connect(onBlocked)
	CombatController.Evaded:Connect(onEvaded)
	CombatController.CoreEffect:Connect(onCoreEffect)
	CombatController.Guarded:Connect(onGuarded)
	TargetLockController.TargetChanged:Connect(onTargetChanged)
	TargetLockController.LockFailed:Connect(onLockFailed)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshDebug)
	refreshDebug()

	-- Our HP bar replaces Roblox's health bar in the top right. SetCoreGuiEnabled can fail if
	-- the core scripts are not ready yet; the game still works then, with two health bars.
	local ok, err = pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	end)
	if not ok then
		warn("[HudController] Could not hide the Roblox health bar: " .. tostring(err))
	end

	-- Mana comes from attributes the server sets on our Player.
	refreshMana()
	localPlayer:GetAttributeChangedSignal("Mana"):Connect(refreshMana)
	localPlayer:GetAttributeChangedSignal("MaxMana"):Connect(refreshMana)

	-- P6-M9: the Bastion Core's skill shield (the server sets it; nil means none).
	local function refreshShield()
		local shield = localPlayer:GetAttribute("SkillShield")
		bars.setShield(if type(shield) == "number" then shield else 0)
	end
	refreshShield()
	localPlayer:GetAttributeChangedSignal("SkillShield"):Connect(refreshShield)

	-- Level and EXP come from attributes the server sets once the profile has loaded.
	refreshProgress()
	localPlayer:GetAttributeChangedSignal("Level"):Connect(queueProgressRefresh)
	localPlayer:GetAttributeChangedSignal("Exp"):Connect(queueProgressRefresh)

	-- Power (P2-M5) is calculated by the server; shown next to the level.
	local function refreshPower()
		local power = localPlayer:GetAttribute("Power")
		bars.setPower(if type(power) == "number" then power else nil)
	end
	refreshPower()
	localPlayer:GetAttributeChangedSignal("Power"):Connect(refreshPower)

	-- Hunter rank (P4-M2) and class (P6-M1) are the server's; shown above the panel.
	local hunterRanks: { RankRules.Rank } = RankConfig.Hunter :: any
	local classes: ClassRules.Classes = ClassConfig.Classes :: any
	local function refreshRank()
		local rank = localPlayer:GetAttribute("HunterRank")
		bars.setRank(if type(rank) == "string" then RankRules.displayName(hunterRanks, rank) else nil)
	end
	local function refreshClass()
		local class = localPlayer:GetAttribute("Class")
		bars.setClass(if type(class) == "string" then ClassRules.displayName(classes, class) else nil)
		bars.setSkill2(CombatController:GetSkill2Name()) -- P6-M4
	end
	refreshRank()
	refreshClass()
	localPlayer:GetAttributeChangedSignal("HunterRank"):Connect(refreshRank)
	localPlayer:GetAttributeChangedSignal("Class"):Connect(refreshClass)
	Remotes.get("PlayerStateSync").OnClientEvent:Connect(function(kind: unknown, payload: unknown)
		if kind ~= "RankUp" or type(payload) ~= "table" then
			return
		end
		local rank = (payload :: { [string]: unknown }).Rank
		if type(rank) == "string" and RankRules.indexOf(hunterRanks, rank) then
			showNotice(`Promoted to {RankRules.displayName(hunterRanks, rank)}!`, RANK_UP_SECONDS)
		end
	end)

	-- HP comes from the Humanoid of the current character (a new one after each respawn).
	localPlayer.CharacterAdded:Connect(watchHealth)
	local character = localPlayer.Character
	if character then
		task.spawn(watchHealth, character)
	end

	local function readRiposte()
		local value = localPlayer:GetAttribute("RiposteUntil")
		riposteUntil = if type(value) == "number" then value else nil
	end
	readRiposte()
	localPlayer:GetAttributeChangedSignal("RiposteUntil"):Connect(readRiposte)
	RunService.RenderStepped:Connect(refreshCooldowns)

	-- The camera normally exists by now; wait for it just in case.
	if not workspace.CurrentCamera then
		workspace:GetPropertyChangedSignal("CurrentCamera"):Wait()
	end
	local camera = workspace.CurrentCamera
	refreshScale(camera)
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		refreshScale(camera)
	end)

	local gui = localPlayer:WaitForChild("PlayerGui")
	playerGui = gui
	screenGui.Parent = gui
end

-- Quick feedback to the player's own action ("Not enough Power"), on the line at the top of
-- the screen for `seconds` (default UiConfig.Messages.FeedbackSeconds). Shown at once and
-- replaced by newer feedback. Safe to call from any controller listed below this one.
function HudController:ShowMessage(text: string, seconds: number?)
	if messageLabel then
		showMessage(text, seconds)
	end
end

-- P7-M4: something that happened ("Entering the Outskirts", "New goal: ..."), for `seconds`
-- (default UiConfig.Messages.NoticeSeconds). Waits its turn behind other notices and is never
-- replaced, so the player sees every one. Safe to call from any controller listed below this one.
function HudController:ShowNotice(text: string, seconds: number?)
	if messageLabel then
		showNotice(text, seconds)
	end
end

return HudController
