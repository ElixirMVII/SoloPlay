--!strict
--[[
	PartyPanel (client, used by PartyController)
	Roblox path: StarterPlayer.StarterPlayerScripts.Hud.PartyPanel (ModuleScript)
	File:        src/client/Hud/PartyPanel.luau

	The party screen (GDD §12, §13, P3b-M1) and the "Party" button that opens it. It only
	draws what it is told and reports clicks; PartyController sends the requests and the
	server decides.

	  local panel = PartyPanel.create(screenGui, callbacks)
	  panel.update(view)        -- members, invites to answer, other players to invite
	  panel.setBadge(2)         -- invites waiting, shown on the Party button (0 hides it)
]]

local PartyPanel = {}

export type Member = { UserId: number, Name: string, IsLeader: boolean, IsSelf: boolean }
export type IncomingInvite = { FromUserId: number, FromName: string, SecondsLeft: number }
-- CanInvite: an Invite button. Invited: waiting for an answer. InParty: in another party.
-- Unavailable: not the leader, or the party is full.
export type OtherStatus = "CanInvite" | "Invited" | "InParty" | "Unavailable"
export type OtherPlayer = { UserId: number, Name: string, Status: OtherStatus }

export type View = {
	InParty: boolean,
	IsLeader: boolean,
	MaxMembers: number,
	Members: { Member },
	Incoming: { IncomingInvite },
	Others: { OtherPlayer },
}

export type Callbacks = {
	onMenuButton: (input: InputObject) -> (),
	onClose: () -> (),
	onInvite: (userId: number) -> (),
	onAccept: (userId: number) -> (),
	onDecline: (userId: number) -> (),
	onKick: (userId: number) -> (),
	onLeave: () -> (),
}

export type Panel = {
	setOpen: (open: boolean) -> (),
	isOpen: () -> boolean,
	setMenuVisible: (visible: boolean) -> (),
	update: (view: View) -> (),
	setBadge: (count: number) -> (),
	setScale: (scale: number) -> (),
	-- The first button worth pressing, else the close button.
	firstButton: () -> GuiButton,
	contains: (object: Instance?) -> boolean,
}

local WIDTH = 380
local HEIGHT = 380
local PADDING = 12
local TITLE_HEIGHT = 32
local ROW_HEIGHT = 34
local ROW_GAP = 6
local HEADER_HEIGHT = 22
local BUTTON_WIDTH = 78
local LEAVE_HEIGHT = 34

local PANEL_COLOR = Color3.fromRGB(16, 18, 26)
local ROW_COLOR = Color3.fromRGB(32, 36, 50)
local BUTTON_COLOR = Color3.fromRGB(46, 52, 74)
local GOOD_COLOR = Color3.fromRGB(70, 150, 90)
local BAD_COLOR = Color3.fromRGB(150, 80, 70)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local DIM_TEXT_COLOR = Color3.fromRGB(170, 175, 190)
local LEADER_COLOR = Color3.fromRGB(240, 200, 70)
local BADGE_COLOR = Color3.fromRGB(220, 60, 60)

local function corner(parent: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function text(parent: Instance, name: string, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.BuilderSansBold
	label.TextSize = size
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Parent = parent
	return label
end

local function button(parent: Instance, name: string, label: string, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.BackgroundColor3 = color
	b.BorderSizePixel = 0
	b.AutoButtonColor = true
	b.Font = Enum.Font.BuilderSansBold
	b.TextSize = 15
	b.TextColor3 = TEXT_COLOR
	b.Text = label
	corner(b, 6)
	b.Parent = parent
	return b
end

function PartyPanel.create(screenGui: ScreenGui, callbacks: Callbacks): Panel
	-- The "Party" button: right edge, above the "Bag" button.
	local menu = Instance.new("Frame")
	menu.Name = "PartyMenu"
	menu.AnchorPoint = Vector2.new(1, 0.5)
	menu.Position = UDim2.new(1, -12, 0.4, -96)
	menu.Size = UDim2.fromOffset(76, 40)
	menu.BackgroundTransparency = 1
	menu.Visible = false
	menu.Parent = screenGui
	local menuScale = Instance.new("UIScale")
	menuScale.Parent = menu
	local menuButton = button(menu, "PartyButton", "Party", BUTTON_COLOR)
	menuButton.Size = UDim2.fromScale(1, 1)
	menuButton.BackgroundTransparency = 0.15
	menuButton.TextSize = 18
	menuButton.Activated:Connect(function(input: InputObject)
		callbacks.onMenuButton(input)
	end)
	-- A red number on the button while invites wait for an answer.
	local badge = text(menu, "Badge", 13, TEXT_COLOR)
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.fromScale(0, 0)
	badge.Size = UDim2.fromOffset(20, 20)
	badge.BackgroundTransparency = 0
	badge.BackgroundColor3 = BADGE_COLOR
	badge.TextXAlignment = Enum.TextXAlignment.Center
	badge.Visible = false
	corner(badge, 10)

	local window = Instance.new("Frame")
	window.Name = "PartyPanel"
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	window.BackgroundColor3 = PANEL_COLOR
	window.BackgroundTransparency = 0.08
	window.BorderSizePixel = 0
	window.Active = true
	window.Visible = false
	corner(window, 10)
	window.Parent = screenGui
	local windowScale = Instance.new("UIScale")
	windowScale.Parent = window

	local inner = Instance.new("Frame")
	inner.Name = "Inner"
	inner.Position = UDim2.fromOffset(PADDING, PADDING)
	inner.Size = UDim2.new(1, -2 * PADDING, 1, -2 * PADDING)
	inner.BackgroundTransparency = 1
	inner.Parent = window

	local title = text(inner, "Title", 22, TEXT_COLOR)
	title.Size = UDim2.new(1, -40, 0, TITLE_HEIGHT)
	title.Text = "Party"

	local close = button(inner, "Close", "X", BUTTON_COLOR)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.fromScale(1, 0)
	close.Size = UDim2.fromOffset(TITLE_HEIGHT + 4, TITLE_HEIGHT)
	close.TextSize = 18
	-- While the screen is open the mouse is free, even in Shift Lock or first person.
	close.Modal = true
	close.Activated:Connect(function()
		callbacks.onClose()
	end)

	local leave = button(inner, "Leave", "Leave party", BAD_COLOR)
	leave.AnchorPoint = Vector2.new(0, 1)
	leave.Position = UDim2.fromScale(0, 1)
	leave.Size = UDim2.new(1, 0, 0, LEAVE_HEIGHT)
	leave.Visible = false
	leave.Activated:Connect(function()
		if leave.Visible then
			callbacks.onLeave()
		end
	end)

	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.Position = UDim2.fromOffset(0, TITLE_HEIGHT + ROW_GAP)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.ScrollBarThickness = 6
	list.CanvasSize = UDim2.fromOffset(0, 0)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = inner
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, ROW_GAP)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local rows: { GuiObject } = {}
	local buttons: { TextButton } = {}
	local order = 0

	local function header(label: string)
		order += 1
		local line = text(list, "Header", 15, DIM_TEXT_COLOR)
		line.LayoutOrder = order
		line.Size = UDim2.new(1, -10, 0, HEADER_HEIGHT)
		line.Text = label
		table.insert(rows, line)
	end

	type ButtonSpec = { Label: string, Color: Color3, OnClick: () -> () }

	-- A row: a name on the left, a status or up to two buttons on the right.
	local function row(name: string, nameColor: Color3, status: string?, specs: { ButtonSpec })
		order += 1
		local frame = Instance.new("Frame")
		frame.Name = "Row"
		frame.LayoutOrder = order
		frame.Size = UDim2.new(1, -10, 0, ROW_HEIGHT)
		frame.BackgroundColor3 = ROW_COLOR
		frame.BorderSizePixel = 0
		corner(frame, 6)
		frame.Parent = list
		local reserved = #specs * (BUTTON_WIDTH + 4) + (if status then 96 else 0)
		local nameLabel = text(frame, "Name", 16, nameColor)
		nameLabel.Position = UDim2.fromOffset(10, 0)
		nameLabel.Size = UDim2.new(1, -(reserved + 14), 1, 0)
		nameLabel.Text = name
		if status then
			local statusLabel = text(frame, "Status", 13, DIM_TEXT_COLOR)
			statusLabel.AnchorPoint = Vector2.new(1, 0)
			statusLabel.Position = UDim2.new(1, -(#specs * (BUTTON_WIDTH + 4) + 6), 0, 0)
			statusLabel.Size = UDim2.new(0, 92, 1, 0)
			statusLabel.TextXAlignment = Enum.TextXAlignment.Right
			statusLabel.Text = status
		end
		for index, spec in specs do
			local b = button(frame, spec.Label, spec.Label, spec.Color)
			b.AnchorPoint = Vector2.new(1, 0)
			b.Position = UDim2.new(1, -((#specs - index) * (BUTTON_WIDTH + 4)), 0, 0)
			b.Size = UDim2.new(0, BUTTON_WIDTH, 1, 0)
			b.Activated:Connect(spec.OnClick)
			table.insert(buttons, b)
		end
		table.insert(rows, frame)
	end

	local panel: Panel = {
		setOpen = function(open: boolean)
			window.Visible = open
		end,

		isOpen = function(): boolean
			return window.Visible
		end,

		setMenuVisible = function(visible: boolean)
			menu.Visible = visible
		end,

		update = function(view: View)
			for _, old in rows do
				old:Destroy()
			end
			table.clear(rows)
			table.clear(buttons)
			order = 0

			if view.InParty then
				title.Text = string.format("Party (%d / %d)", #view.Members, view.MaxMembers)
			else
				title.Text = "Party"
			end
			leave.Visible = view.InParty
			list.Size =
				UDim2.new(1, 0, 1, -(TITLE_HEIGHT + ROW_GAP + (if view.InParty then LEAVE_HEIGHT + ROW_GAP else 0)))

			if #view.Incoming > 0 then
				header("Invites")
				for _, invite in view.Incoming do
					local fromId = invite.FromUserId
					row(`{invite.FromName} invites you`, TEXT_COLOR, nil, {
						{
							Label = "Accept",
							Color = GOOD_COLOR,
							OnClick = function()
								callbacks.onAccept(fromId)
							end,
						},
						{
							Label = "Decline",
							Color = BAD_COLOR,
							OnClick = function()
								callbacks.onDecline(fromId)
							end,
						},
					})
				end
			end

			if view.InParty then
				header("Members")
				for _, member in view.Members do
					local name = member.Name .. (if member.IsSelf then " (you)" else "")
					local specs: { ButtonSpec } = {}
					if view.IsLeader and not member.IsSelf then
						local memberId = member.UserId
						table.insert(specs, {
							Label = "Remove",
							Color = BAD_COLOR,
							OnClick = function()
								callbacks.onKick(memberId)
							end,
						})
					end
					row(
						name,
						if member.IsLeader then LEADER_COLOR else TEXT_COLOR,
						if member.IsLeader then "Leader" else nil,
						specs
					)
				end
			end

			header(if view.InParty then "Other players" else "Players in this server")
			if #view.Others == 0 then
				order += 1
				local none = text(list, "None", 14, DIM_TEXT_COLOR)
				none.LayoutOrder = order
				none.Size = UDim2.new(1, -10, 0, ROW_HEIGHT)
				none.Text = "Nobody else is here yet."
				table.insert(rows, none)
			end
			for _, other in view.Others do
				local otherId = other.UserId
				if other.Status == "CanInvite" then
					row(other.Name, TEXT_COLOR, nil, {
						{
							Label = "Invite",
							Color = GOOD_COLOR,
							OnClick = function()
								callbacks.onInvite(otherId)
							end,
						},
					})
				else
					local status = if other.Status == "Invited"
						then "Invited"
						elseif other.Status == "InParty" then "In a party"
						else ""
					row(other.Name, DIM_TEXT_COLOR, status, {})
				end
			end
		end,

		setBadge = function(count: number)
			badge.Visible = count > 0
			badge.Text = tostring(count)
		end,

		setScale = function(value: number)
			menuScale.Scale = value
			windowScale.Scale = value
		end,

		firstButton = function(): GuiButton
			return buttons[1] or (if leave.Visible then leave else close)
		end,

		contains = function(object: Instance?): boolean
			return object ~= nil and object:IsDescendantOf(window)
		end,
	}
	return panel
end

return PartyPanel
