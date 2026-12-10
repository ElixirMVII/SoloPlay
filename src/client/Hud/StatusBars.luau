--!strict
--[[
	StatusBars (client, used by HudController)
	Roblox path: StarterPlayer.StarterPlayerScripts.Hud.StatusBars (ModuleScript)
	File:        src/client/Hud/StatusBars.luau

	The bottom-centre panel of the HUD (GDD §13): HP bar, mana bar, a cooldown slot for
	Dodge and Skill, and (P2-M2) the level with a thin EXP bar. It only draws what it is told;
	HudController reads the values.

	  local bars = StatusBars.create(screenGui)
	  bars.setHealth(75, 100)
	  bars.setShield(20)                   -- skill shield points after the HP text; 0 hides it (P6-M9)
	  bars.setMana(40, 100)
	  bars.setCooldown("Skill1", 2.5, 6)   -- 2.5 s of 6 s left; 0 = ready
	  bars.setLevel(3, 40, 220)            -- level 3, 40 of 220 EXP; need = nil at max level
	  bars.setPower(160)                   -- nil hides it (P2-M5)
	  bars.setRank("Rank Zero")            -- Hunter rank above the panel's left end; nil hides it (P4-M2)
	  bars.setClass("Hunter")              -- class above the panel's right end; nil hides it (P6-M1)
	  bars.setRiposte(1.2, 1.5)            -- Riposte timer above the class; 0 hides it (P6-M3)
	  bars.setSkill2("Lunge")              -- the Skill 2 slot, left of Dodge; nil hides it (P6-M4)
	  bars.showGain("+40 EXP")             -- short text above the panel that fades out
	  bars.setScale(0.8)                   -- smaller on small screens
]]

local TweenService = game:GetService("TweenService")

local StatusBars = {}

export type Bars = {
	setHealth: (current: number, max: number) -> (),
	setShield: (amount: number) -> (),
	setMana: (current: number, max: number) -> (),
	setCooldown: (slot: string, remaining: number, total: number) -> (),
	setLevel: (level: number?, exp: number, need: number?) -> (),
	setPower: (power: number?) -> (),
	setRank: (rankName: string?) -> (),
	setClass: (className: string?) -> (),
	setRiposte: (remaining: number, total: number) -> (),
	setSkill2: (name: string?) -> (),
	showGain: (text: string) -> (),
	setScale: (scale: number) -> (),
}

local WIDTH = 280
local SLOT_SIZE = Vector2.new(64, 34)
local HEALTH_COLOR = Color3.fromRGB(80, 200, 100)
local MANA_COLOR = Color3.fromRGB(70, 140, 255)
local EXP_COLOR = Color3.fromRGB(240, 200, 70)
local POWER_COLOR = Color3.fromRGB(255, 150, 90)
local RANK_COLOR = Color3.fromRGB(200, 170, 255)
local RIPOSTE_COLOR = Color3.fromRGB(110, 230, 255)
local RIPOSTE_SIZE = Vector2.new(110, 20)
local GAIN_SECONDS = 1.2
local BACK_COLOR = Color3.fromRGB(20, 22, 30)
local SLOT_READY_COLOR = Color3.fromRGB(40, 46, 66)
local SHADE_COLOR = Color3.fromRGB(0, 0, 0)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)

-- Cooldown slots: (action name, label, left edge in pixels). P6-M4: the class's Skill 2 sits
-- left of the panel, so the level and Power keep their room; it is hidden until setSkill2.
local SLOTS: { { any } } = {
	{ "Dodge", "Dodge", 0 },
	{ "Skill1", "Skill", SLOT_SIZE.X + 8 },
	{ "Skill2", "Skill 2", -(SLOT_SIZE.X + 8) },
}

local function corner(parent: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function label(parent: GuiObject, name: string, size: number): TextLabel
	local text = Instance.new("TextLabel")
	text.Name = name
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.BuilderSansBold
	text.TextSize = size
	text.TextColor3 = TEXT_COLOR
	text.TextStrokeTransparency = 0.5
	text.ZIndex = 3
	text.Parent = parent
	return text
end

-- A bar with a fill and a text on top. Returns (fill, text).
local function bar(parent: GuiObject, name: string, y: number, height: number, color: Color3): (Frame, TextLabel)
	local back = Instance.new("Frame")
	back.Name = name
	back.Position = UDim2.fromOffset(0, y)
	back.Size = UDim2.fromOffset(WIDTH, height)
	back.BackgroundColor3 = BACK_COLOR
	back.BackgroundTransparency = 0.2
	back.BorderSizePixel = 0
	corner(back, 4)
	back.Parent = parent

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.ZIndex = 2
	corner(fill, 4)
	fill.Parent = back

	return fill, label(back, "Text", height - 4)
end

function StatusBars.create(screenGui: ScreenGui): Bars
	local panel = Instance.new("Frame")
	panel.Name = "StatusBars"
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Position = UDim2.new(0.5, 0, 1, -12)
	panel.Size = UDim2.fromOffset(WIDTH, 87)
	panel.BackgroundTransparency = 1
	panel.Parent = screenGui

	local scale = Instance.new("UIScale")
	scale.Parent = panel

	-- Cooldown slots on the top row.
	local shades: { [string]: Frame } = {}
	local timers: { [string]: TextLabel } = {}
	local names: { [string]: TextLabel } = {}
	-- P7-M3: slots already drawn as ready, so an idle frame changes nothing.
	local readySlots: { [string]: boolean } = {}
	local riposteShown = false -- the timer starts hidden
	local boxes: { [string]: Frame } = {}
	for _, slot in SLOTS do
		local action, text, x = slot[1] :: string, slot[2] :: string, slot[3] :: number
		local box = Instance.new("Frame")
		box.Name = action
		box.Position = UDim2.fromOffset(x, 0)
		box.Size = UDim2.fromOffset(SLOT_SIZE.X, SLOT_SIZE.Y)
		box.BackgroundColor3 = SLOT_READY_COLOR
		box.BackgroundTransparency = 0.15
		box.BorderSizePixel = 0
		box.Visible = action ~= "Skill2"
		corner(box, 6)
		box.Parent = panel
		boxes[action] = box

		local nameLabel = label(box, "Name", 15)
		nameLabel.Text = text
		names[action] = nameLabel

		-- A dark cover that shrinks from the top as the cooldown runs out.
		local shade = Instance.new("Frame")
		shade.Name = "Cooldown"
		shade.AnchorPoint = Vector2.new(0, 1)
		shade.Position = UDim2.fromScale(0, 1)
		shade.Size = UDim2.fromScale(1, 0)
		shade.BackgroundColor3 = SHADE_COLOR
		shade.BackgroundTransparency = 0.35
		shade.BorderSizePixel = 0
		shade.ZIndex = 2
		corner(shade, 6)
		shade.Parent = box
		shades[action] = shade

		local timer = label(box, "Timer", 15)
		timer.ZIndex = 4
		timer.Text = ""
		timer.Visible = false
		timers[action] = timer
	end

	local healthFill, healthText = bar(panel, "Health", 42, 18, HEALTH_COLOR)
	local manaFill, manaText = bar(panel, "Mana", 63, 15, MANA_COLOR)

	-- Level and EXP (P2-M2): text right of the slots, a thin bar under the mana bar.
	local levelText = label(panel, "Level", 18)
	levelText.AnchorPoint = Vector2.new(1, 0)
	levelText.Position = UDim2.fromScale(1, 0)
	levelText.Size = UDim2.fromOffset(WIDTH - 2 * (SLOT_SIZE.X + 8), 20)
	levelText.TextXAlignment = Enum.TextXAlignment.Right
	levelText.Text = ""
	local expText = label(panel, "Exp", 13)
	expText.AnchorPoint = Vector2.new(1, 0)
	expText.Position = UDim2.new(1, 0, 0, 20)
	expText.Size = UDim2.fromOffset(WIDTH - 2 * (SLOT_SIZE.X + 8), 14)
	expText.TextXAlignment = Enum.TextXAlignment.Right
	expText.Text = ""
	-- Power (P2-M5): left part of the same area, on the level's line.
	local powerText = label(panel, "Power", 14)
	powerText.Position = UDim2.fromOffset(2 * (SLOT_SIZE.X + 8), 2)
	powerText.Size = UDim2.fromOffset(WIDTH - 2 * (SLOT_SIZE.X + 8), 18)
	powerText.TextXAlignment = Enum.TextXAlignment.Left
	powerText.TextColor3 = POWER_COLOR
	powerText.Text = ""
	local expBack = Instance.new("Frame")
	expBack.Name = "ExpBar"
	expBack.Position = UDim2.fromOffset(0, 81)
	expBack.Size = UDim2.fromOffset(WIDTH, 6)
	expBack.BackgroundColor3 = BACK_COLOR
	expBack.BackgroundTransparency = 0.2
	expBack.BorderSizePixel = 0
	expBack.Visible = false
	corner(expBack, 3)
	expBack.Parent = panel
	local expFill = Instance.new("Frame")
	expFill.Name = "Fill"
	expFill.Size = UDim2.fromScale(0, 1)
	expFill.BackgroundColor3 = EXP_COLOR
	expFill.BorderSizePixel = 0
	corner(expFill, 3)
	expFill.Parent = expBack

	-- Hunter rank (P4-M2): above the panel's left end, clear of the centred "+40 EXP".
	local rankText = label(panel, "Rank", 15)
	rankText.AnchorPoint = Vector2.new(0, 1)
	rankText.Position = UDim2.fromOffset(2, -6)
	rankText.Size = UDim2.fromOffset(90, 20)
	rankText.TextXAlignment = Enum.TextXAlignment.Left
	rankText.TextColor3 = RANK_COLOR
	rankText.Text = ""

	-- Class (P6-M1): above the panel's right end, so the rank, "+40 EXP" and the class never
	-- overlap.
	local classText = label(panel, "Class", 15)
	classText.AnchorPoint = Vector2.new(1, 1)
	classText.Position = UDim2.new(1, -2, 0, -6)
	classText.Size = UDim2.fromOffset(90, 20)
	classText.TextXAlignment = Enum.TextXAlignment.Right
	classText.TextTruncate = Enum.TextTruncate.AtEnd
	classText.TextColor3 = RANK_COLOR
	classText.Text = ""

	-- Riposte (P6-M3): a timer above the class while the window is open. Its fill shrinks as the
	-- window runs out.
	local riposteBack = Instance.new("Frame")
	riposteBack.Name = "Riposte"
	riposteBack.AnchorPoint = Vector2.new(1, 1)
	riposteBack.Position = UDim2.new(1, -2, 0, -30)
	riposteBack.Size = UDim2.fromOffset(RIPOSTE_SIZE.X, RIPOSTE_SIZE.Y)
	riposteBack.BackgroundColor3 = BACK_COLOR
	riposteBack.BackgroundTransparency = 0.2
	riposteBack.BorderSizePixel = 0
	riposteBack.Visible = false
	corner(riposteBack, 4)
	riposteBack.Parent = panel
	local riposteFill = Instance.new("Frame")
	riposteFill.Name = "Fill"
	riposteFill.Size = UDim2.fromScale(1, 1)
	riposteFill.BackgroundColor3 = RIPOSTE_COLOR
	riposteFill.BackgroundTransparency = 0.35
	riposteFill.BorderSizePixel = 0
	riposteFill.ZIndex = 2
	corner(riposteFill, 4)
	riposteFill.Parent = riposteBack
	local riposteText = label(riposteBack, "Text", 15)
	riposteText.Text = ""

	-- "+40 EXP" / "Level up!" above the panel.
	local gainText = label(panel, "Gain", 20)
	gainText.AnchorPoint = Vector2.new(0.5, 1)
	gainText.Position = UDim2.new(0.5, 0, 0, -6)
	gainText.Size = UDim2.fromOffset(WIDTH, 24)
	gainText.TextColor3 = EXP_COLOR
	gainText.Text = ""
	gainText.Visible = false
	local gainToken = 0

	-- P6-M9: the HP text also shows the skill shield, so it keeps the last values.
	local shownHealth, shownMaxHealth, shownShield = 0, 0, 0
	local function showHealthText()
		local text = string.format("HP %d / %d", math.ceil(shownHealth), shownMaxHealth)
		if shownShield > 0 then
			text ..= string.format("  +%d shield", math.ceil(shownShield))
		end
		healthText.Text = text
	end

	local bars: Bars = {
		setHealth = function(current: number, max: number)
			local ratio = if max > 0 then math.clamp(current / max, 0, 1) else 0
			healthFill.Size = UDim2.fromScale(ratio, 1)
			shownHealth, shownMaxHealth = current, max
			showHealthText()
		end,

		setShield = function(amount: number)
			shownShield = if amount > 0 then amount else 0
			showHealthText()
		end,

		setMana = function(current: number, max: number)
			local ratio = if max > 0 then math.clamp(current / max, 0, 1) else 0
			manaFill.Size = UDim2.fromScale(ratio, 1)
			manaText.Text = string.format("MP %d / %d", math.floor(current), max)
		end,

		setCooldown = function(slot: string, remaining: number, total: number)
			local shade, timer, nameLabel = shades[slot], timers[slot], names[slot]
			if not shade or not timer or not nameLabel then
				return
			end
			if remaining <= 0 or total <= 0 then
				if not readySlots[slot] then
					readySlots[slot] = true
					shade.Size = UDim2.fromScale(1, 0)
					timer.Visible = false
					nameLabel.Visible = true
				end
				return
			end
			readySlots[slot] = nil
			shade.Size = UDim2.fromScale(1, math.clamp(remaining / total, 0, 1))
			-- While cooling down, the seconds left replace the name.
			nameLabel.Visible = false
			timer.Visible = true
			timer.Text = string.format("%.1f", remaining)
		end,

		setLevel = function(level: number?, exp: number, need: number?)
			if not level then
				-- Profile not loaded yet.
				levelText.Text = ""
				expText.Text = ""
				expBack.Visible = false
				return
			end
			levelText.Text = string.format("Lv %d", level)
			expBack.Visible = true
			if need and need > 0 then
				expText.Text = string.format("EXP %d / %d", exp, need)
				expFill.Size = UDim2.fromScale(math.clamp(exp / need, 0, 1), 1)
			else
				expText.Text = "MAX"
				expFill.Size = UDim2.fromScale(1, 1)
			end
		end,

		setPower = function(power: number?)
			powerText.Text = if power then string.format("Power %d", power) else ""
		end,

		setRank = function(rankName: string?)
			rankText.Text = rankName or ""
		end,

		setClass = function(className: string?)
			classText.Text = className or ""
		end,

		setSkill2 = function(name: string?)
			local box, nameLabel = boxes.Skill2, names.Skill2
			if not box or not nameLabel then
				return
			end
			box.Visible = name ~= nil
			nameLabel.Text = name or ""
		end,

		setRiposte = function(remaining: number, total: number)
			if remaining <= 0 or total <= 0 then
				if riposteShown then
					riposteShown = false
					riposteBack.Visible = false
				end
				return
			end
			riposteShown = true
			riposteBack.Visible = true
			riposteFill.Size = UDim2.fromScale(math.clamp(remaining / total, 0, 1), 1)
			riposteText.Text = string.format("Riposte %.1f", remaining)
		end,

		showGain = function(text: string)
			gainToken += 1
			local token = gainToken
			gainText.Text = text
			gainText.Visible = true
			gainText.TextTransparency = 0
			gainText.TextStrokeTransparency = 0.5
			local info = TweenInfo.new(GAIN_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			TweenService:Create(gainText, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			task.delay(GAIN_SECONDS, function()
				if token == gainToken then
					gainText.Visible = false
				end
			end)
		end,

		setScale = function(value: number)
			scale.Scale = value
		end,
	}
	return bars
end

return StatusBars
