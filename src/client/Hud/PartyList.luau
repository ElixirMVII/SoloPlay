--!strict
--[[
	PartyList (client, used by PartyController)
	Roblox path: StarterPlayer.StarterPlayerScripts.Hud.PartyList (ModuleScript)
	File:        src/client/Hud/PartyList.luau

	Teammates on the left of the screen (GDD §12, §13, P3b-M1): name and health bar for each
	other party member. It only draws what it is told.

	  local list = PartyList.create(screenGui)
	  list.update({ { Name = "Mali", Health = 80, MaxHealth = 100, IsLeader = true } })
	  list.update({})   -- hides it
	Health nil means the teammate's character is not near enough to be streamed in.
]]

local PartyList = {}

export type Row = {
	Name: string,
	Health: number?,
	MaxHealth: number?,
	IsLeader: boolean,
	Status: string?, -- a short word instead of the health numbers, for example "Far away"
}

export type List = {
	update: (rows: { Row }) -> (),
	setScale: (scale: number) -> (),
}

-- At most this many teammates are shown (a full party minus the player).
local MAX_ROWS = 3
local ROW_WIDTH = 170
local NAME_HEIGHT = 18
local BAR_HEIGHT = 8
local ROW_GAP = 6

local PANEL_COLOR = Color3.fromRGB(10, 12, 18)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local DIM_TEXT_COLOR = Color3.fromRGB(170, 175, 190)
local LEADER_COLOR = Color3.fromRGB(240, 200, 70)
local HEALTH_COLOR = Color3.fromRGB(80, 200, 100)
local LOW_HEALTH_COLOR = Color3.fromRGB(220, 70, 60)
local BAR_BACK_COLOR = Color3.fromRGB(30, 30, 36)

function PartyList.create(parent: Instance): List
	local frame = Instance.new("Frame")
	frame.Name = "PartyList"
	frame.AnchorPoint = Vector2.new(0, 0.5)
	frame.Position = UDim2.new(0, 12, 0.42, 0)
	frame.Size = UDim2.fromOffset(ROW_WIDTH + 16, 0)
	frame.BackgroundColor3 = PANEL_COLOR
	frame.BackgroundTransparency = 0.35
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = frame
	local scale = Instance.new("UIScale")
	scale.Parent = frame

	type RowView = { name: TextLabel, status: TextLabel, back: Frame, fill: Frame }
	local views: { RowView } = {}
	for index = 1, MAX_ROWS do
		local top = 6 + (index - 1) * (NAME_HEIGHT + BAR_HEIGHT + ROW_GAP)
		local name = Instance.new("TextLabel")
		name.Name = "Name" .. index
		name.BackgroundTransparency = 1
		name.Font = Enum.Font.BuilderSansBold
		name.TextSize = 15
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.TextTruncate = Enum.TextTruncate.AtEnd
		name.Position = UDim2.fromOffset(8, top)
		name.Size = UDim2.fromOffset(ROW_WIDTH - 60, NAME_HEIGHT)
		name.Parent = frame
		local status = Instance.new("TextLabel")
		status.Name = "Status" .. index
		status.BackgroundTransparency = 1
		status.Font = Enum.Font.BuilderSans
		status.TextSize = 13
		status.TextColor3 = DIM_TEXT_COLOR
		status.TextXAlignment = Enum.TextXAlignment.Right
		status.Position = UDim2.fromOffset(ROW_WIDTH - 52, top)
		status.Size = UDim2.fromOffset(60, NAME_HEIGHT)
		status.Parent = frame
		local back = Instance.new("Frame")
		back.Name = "Bar" .. index
		back.Position = UDim2.fromOffset(8, top + NAME_HEIGHT)
		back.Size = UDim2.fromOffset(ROW_WIDTH, BAR_HEIGHT)
		back.BackgroundColor3 = BAR_BACK_COLOR
		back.BorderSizePixel = 0
		back.Parent = frame
		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(1, 1)
		fill.BackgroundColor3 = HEALTH_COLOR
		fill.BorderSizePixel = 0
		fill.Parent = back
		table.insert(views, { name = name, status = status, back = back, fill = fill })
	end

	local list: List = {
		update = function(rows: { Row })
			frame.Visible = #rows > 0
			local shown = math.min(#rows, MAX_ROWS)
			frame.Size = UDim2.fromOffset(ROW_WIDTH + 16, 6 + shown * (NAME_HEIGHT + BAR_HEIGHT + ROW_GAP))
			for index, view in views do
				local row = rows[index]
				view.name.Visible = row ~= nil
				view.status.Visible = row ~= nil
				view.back.Visible = row ~= nil
				if row then
					view.name.Text = (if row.IsLeader then "★ " else "") .. row.Name
					view.name.TextColor3 = if row.IsLeader then LEADER_COLOR else TEXT_COLOR
					local health, maxHealth = row.Health, row.MaxHealth
					if health and maxHealth and maxHealth > 0 then
						local fraction = math.clamp(health / maxHealth, 0, 1)
						view.fill.Size = UDim2.fromScale(fraction, 1)
						view.fill.BackgroundColor3 = if fraction <= 0.3 then LOW_HEALTH_COLOR else HEALTH_COLOR
						view.status.Text = row.Status or tostring(math.ceil(health))
					else
						view.fill.Size = UDim2.fromScale(0, 1)
						view.status.Text = row.Status or ""
					end
				end
			end
		end,

		setScale = function(value: number)
			scale.Scale = value
		end,
	}
	return list
end

return PartyList
