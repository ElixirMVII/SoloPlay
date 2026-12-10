--!strict
--[[
	DungeonHud (client, used by DungeonController)
	Roblox path: StarterPlayer.StarterPlayerScripts.Hud.DungeonHud (ModuleScript)
	File:        src/client/Hud/DungeonHud.luau

	Dungeon pieces of the HUD (GDD §13, §29; P3a-M1). It only draws what it is told;
	DungeonController reads the server's messages.

	  local hud = DungeonHud.create(screenGui)
	  hud.setRun("D Rank · Graybox Gate", "Enemies left 2 · 14:32")   -- nil hides it
	  hud.setRun(title, info, "Dodge out of red areas")               -- P4-M3: a room hint line
	  hud.setGate({ Title = "D Rank Gate", Name = "Graybox Gate", Required = 100, Power = 120,
	                Bots = "Bots: 2 bots",                            -- Bots: P3c-M1, optional
	                Rule = "Frenzy: Enemies move 20% faster",         -- Rule: P5-M5, optional
	                Needs = "Needs level 8 and F Rank", NeedsMet = true })  -- P6-M5, optional
	  hud.setGate(nil)                                                -- hides the Gate card
	  hud.setBoss("Hollow Warden", 520, 700)                          -- P3a-M3; nil name hides it
	  hud.setRewards({ "Magic Stone x3", "Hunter Blade" })            -- P3a-M4; nil hides it
	  hud.setScale(0.8)
]]

local DungeonHud = {}

export type GateCard = {
	Title: string,
	Name: string,
	Required: number,
	Power: number?, -- nil while the player's data is loading
	Bots: string?, -- the bot choice line (P3c-M1); nil hides it
	Rule: string?, -- the Gate's special rule line (P5-M5); nil hides it
	Needs: string?, -- P6-M5: what else the Gate needs (level, Hunter rank); nil hides it
	NeedsMet: boolean?, -- P6-M5: green when true, red otherwise
}

export type Hud = {
	setRun: (title: string?, info: string?, hint: string?) -> (),
	setGate: (card: GateCard?) -> (),
	setBoss: (name: string?, health: number, maxHealth: number) -> (),
	setRewards: (lines: { string }?) -> (),
	setScale: (scale: number) -> (),
}

local PANEL_COLOR = Color3.fromRGB(10, 12, 18)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local MUTED_COLOR = Color3.fromRGB(190, 195, 210)
local GATE_COLOR = Color3.fromRGB(180, 130, 255)
local OK_COLOR = Color3.fromRGB(110, 220, 120)
local SHORT_COLOR = Color3.fromRGB(255, 110, 100)
local BOSS_BAR_COLOR = Color3.fromRGB(200, 60, 70)
local BAR_BACK_COLOR = Color3.fromRGB(30, 30, 36)
local BOSS_BAR_SIZE = Vector2.new(360, 14)
local REWARD_COLOR = Color3.fromRGB(240, 200, 70)
local HINT_COLOR = Color3.fromRGB(150, 220, 255)
local RULE_COLOR = Color3.fromRGB(255, 150, 60) -- P5-M5: a special rule (as the Gate's sign)
-- A hint longer than this wraps onto a second line.
local HINT_MAX_WIDTH = 420
-- Most reward lines shown (materials, an item, a note).
local MAX_REWARD_LINES = 5

local function corner(parent: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function padding(parent: GuiObject, pixels: number)
	local p = Instance.new("UIPadding")
	p.PaddingLeft = UDim.new(0, pixels)
	p.PaddingRight = UDim.new(0, pixels)
	p.PaddingTop = UDim.new(0, pixels // 2)
	p.PaddingBottom = UDim.new(0, pixels // 2)
	p.Parent = parent
end

local function panel(name: string): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AutomaticSize = Enum.AutomaticSize.XY
	frame.Size = UDim2.fromOffset(0, 0)
	frame.BackgroundColor3 = PANEL_COLOR
	frame.BackgroundTransparency = 0.25
	frame.BorderSizePixel = 0
	frame.Visible = false
	corner(frame, 8)
	padding(frame, 14)
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 2)
	list.Parent = frame
	return frame
end

local function line(parent: Frame, order: number, size: number, color: Color3, bold: boolean): TextLabel
	local label = Instance.new("TextLabel")
	label.LayoutOrder = order
	label.AutomaticSize = Enum.AutomaticSize.XY
	label.Size = UDim2.fromOffset(0, 0)
	label.BackgroundTransparency = 1
	label.Font = if bold then Enum.Font.BuilderSansBold else Enum.Font.BuilderSans
	label.TextSize = size
	label.TextColor3 = color
	label.Text = ""
	label.Parent = parent
	return label
end

function DungeonHud.create(parent: Instance): Hud
	local scaleObject = Instance.new("UIScale")
	scaleObject.Parent = parent

	-- Top centre, under HudController's message line.
	local run = panel("DungeonRun")
	run.AnchorPoint = Vector2.new(0.5, 0)
	run.Position = UDim2.new(0.5, 0, 0, 68)
	run.Parent = parent
	local runTitle = line(run, 1, 18, GATE_COLOR, true)
	local runInfo = line(run, 2, 16, TEXT_COLOR, false)
	-- P4-M3: the room's hint (Tutorial Gate), wrapped if long.
	local runHint = line(run, 3, 15, HINT_COLOR, false)
	runHint.AutomaticSize = Enum.AutomaticSize.Y
	runHint.Size = UDim2.fromOffset(HINT_MAX_WIDTH, 0)
	runHint.TextWrapped = true
	runHint.Visible = false

	-- Above the bottom HUD, while the Gate's prompt is on screen.
	local gate = panel("GateCard")
	gate.AnchorPoint = Vector2.new(0.5, 1)
	gate.Position = UDim2.new(0.5, 0, 1, -190)
	gate.Parent = parent
	local gateTitle = line(gate, 1, 20, GATE_COLOR, true)
	local gateName = line(gate, 2, 15, MUTED_COLOR, false)
	local gateRule = line(gate, 3, 15, RULE_COLOR, true) -- P5-M5
	local gateRequired = line(gate, 4, 16, TEXT_COLOR, false)
	local gatePower = line(gate, 5, 16, TEXT_COLOR, true)
	local gateNeeds = line(gate, 6, 16, TEXT_COLOR, true) -- P6-M5
	local gateBots = line(gate, 7, 15, MUTED_COLOR, false)

	-- Under the run banner, while the boss fights (P3a-M3).
	local boss = panel("BossBar")
	boss.AnchorPoint = Vector2.new(0.5, 0)
	boss.Position = UDim2.new(0.5, 0, 0, 132)
	boss.Parent = parent
	local bossName = line(boss, 1, 18, BOSS_BAR_COLOR, true)
	local back = Instance.new("Frame")
	back.LayoutOrder = 2
	back.Size = UDim2.fromOffset(BOSS_BAR_SIZE.X, BOSS_BAR_SIZE.Y)
	back.BackgroundColor3 = BAR_BACK_COLOR
	back.BorderSizePixel = 0
	corner(back, 4)
	back.Parent = boss
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = BOSS_BAR_COLOR
	fill.BorderSizePixel = 0
	corner(fill, 4)
	fill.Parent = back
	local bossHealth = line(boss, 3, 14, MUTED_COLOR, false)

	-- Rewards of a cleared run (P3a-M4), in the boss bar's place (the boss is defeated by then).
	local rewards = panel("Rewards")
	rewards.AnchorPoint = Vector2.new(0.5, 0)
	rewards.Position = UDim2.new(0.5, 0, 0, 132)
	rewards.Parent = parent
	local rewardsTitle = line(rewards, 1, 18, REWARD_COLOR, true)
	rewardsTitle.Text = "Rewards"
	local rewardLines: { TextLabel } = {}
	for index = 1, MAX_REWARD_LINES do
		table.insert(rewardLines, line(rewards, index + 1, 16, TEXT_COLOR, false))
	end

	local hud: Hud = {
		setRun = function(title: string?, info: string?, hint: string?)
			run.Visible = title ~= nil
			runTitle.Text = title or ""
			runInfo.Text = info or ""
			runInfo.Visible = info ~= nil and info ~= ""
			runHint.Text = hint or ""
			runHint.Visible = hint ~= nil and hint ~= ""
		end,

		setGate = function(card: GateCard?)
			if not card then
				gate.Visible = false
				return
			end
			gateTitle.Text = card.Title
			gateName.Text = card.Name
			gateRequired.Text = `Required Power: {card.Required}`
			local power = card.Power
			if power == nil then
				gatePower.Text = "Your Power: loading..."
				gatePower.TextColor3 = MUTED_COLOR
			elseif power >= card.Required then
				gatePower.Text = `Your Power: {power}  (enough)`
				gatePower.TextColor3 = OK_COLOR
			else
				gatePower.Text = `Your Power: {power}  (need {card.Required - power} more)`
				gatePower.TextColor3 = SHORT_COLOR
			end
			gateBots.Text = card.Bots or ""
			gateBots.Visible = card.Bots ~= nil
			gateRule.Text = card.Rule or ""
			gateRule.Visible = card.Rule ~= nil
			gateNeeds.Text = card.Needs or ""
			gateNeeds.Visible = card.Needs ~= nil
			gateNeeds.TextColor3 = if card.NeedsMet then OK_COLOR else SHORT_COLOR
			gate.Visible = true
		end,

		setBoss = function(name: string?, health: number, maxHealth: number)
			if not name then
				boss.Visible = false
				return
			end
			local max = math.max(1, maxHealth)
			local current = math.clamp(health, 0, max)
			bossName.Text = name
			fill.Size = UDim2.fromScale(current / max, 1)
			bossHealth.Text = string.format("%d / %d", math.floor(current), math.floor(max))
			boss.Visible = true
		end,

		setRewards = function(lines: { string }?)
			if not lines then
				rewards.Visible = false
				return
			end
			for index, label in rewardLines do
				local text = lines[index]
				label.Text = text or ""
				label.Visible = text ~= nil
			end
			rewards.Visible = true
		end,

		setScale = function(scale: number)
			scaleObject.Scale = scale
		end,
	}
	return hud
end

return DungeonHud
