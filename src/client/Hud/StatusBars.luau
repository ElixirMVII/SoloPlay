--!strict
--[[
	StatusBars (client, used by HudController)
	Roblox path: StarterPlayer.StarterPlayerScripts.Hud.StatusBars (ModuleScript)
	File:        src/client/Hud/StatusBars.luau

	The bottom-centre panel of the HUD (GDD §13): HP bar, mana bar, and a cooldown slot for
	Dodge and Skill. It only draws what it is told; HudController reads the values.

	  local bars = StatusBars.create(screenGui)
	  bars.setHealth(75, 100)
	  bars.setMana(40, 100)
	  bars.setCooldown("Skill1", 2.5, 6)   -- 2.5 s of 6 s left; 0 = ready
	  bars.setScale(0.8)                   -- smaller on small screens
]]

local StatusBars = {}

export type Bars = {
	setHealth: (current: number, max: number) -> (),
	setMana: (current: number, max: number) -> (),
	setCooldown: (slot: string, remaining: number, total: number) -> (),
	setScale: (scale: number) -> (),
}

local WIDTH = 280
local SLOT_SIZE = Vector2.new(64, 34)
local HEALTH_COLOR = Color3.fromRGB(80, 200, 100)
local MANA_COLOR = Color3.fromRGB(70, 140, 255)
local BACK_COLOR = Color3.fromRGB(20, 22, 30)
local SLOT_READY_COLOR = Color3.fromRGB(40, 46, 66)
local SHADE_COLOR = Color3.fromRGB(0, 0, 0)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)

-- Slots shown, left to right: (action name, label).
local SLOTS = {
	{ "Dodge", "Dodge" },
	{ "Skill1", "Skill" },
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
	panel.Size = UDim2.fromOffset(WIDTH, 78)
	panel.BackgroundTransparency = 1
	panel.Parent = screenGui

	local scale = Instance.new("UIScale")
	scale.Parent = panel

	-- Cooldown slots on the top row.
	local shades: { [string]: Frame } = {}
	local timers: { [string]: TextLabel } = {}
	local names: { [string]: TextLabel } = {}
	for index, slot in SLOTS do
		local action, text = slot[1], slot[2]
		local box = Instance.new("Frame")
		box.Name = action
		box.Position = UDim2.fromOffset((index - 1) * (SLOT_SIZE.X + 8), 0)
		box.Size = UDim2.fromOffset(SLOT_SIZE.X, SLOT_SIZE.Y)
		box.BackgroundColor3 = SLOT_READY_COLOR
		box.BackgroundTransparency = 0.15
		box.BorderSizePixel = 0
		corner(box, 6)
		box.Parent = panel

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

	local bars: Bars = {
		setHealth = function(current: number, max: number)
			local ratio = if max > 0 then math.clamp(current / max, 0, 1) else 0
			healthFill.Size = UDim2.fromScale(ratio, 1)
			healthText.Text = string.format("HP %d / %d", math.ceil(current), max)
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
				shade.Size = UDim2.fromScale(1, 0)
				timer.Visible = false
				nameLabel.Visible = true
				return
			end
			shade.Size = UDim2.fromScale(1, math.clamp(remaining / total, 0, 1))
			-- While cooling down, the seconds left replace the name.
			nameLabel.Visible = false
			timer.Visible = true
			timer.Text = string.format("%.1f", remaining)
		end,

		setScale = function(value: number)
			scale.Scale = value
		end,
	}
	return bars
end

return StatusBars
