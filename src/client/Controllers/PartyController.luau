--!strict
--[[
	PartyController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.PartyController (ModuleScript)
	File:        src/client/Controllers/PartyController.luau

	The party screen and the teammate list (GDD §12, §13, P3b-M1). It decides nothing: it
	sends PartyRequest and shows what the server sends back:
	  PlayerStateSync("Party", { Id, LeaderUserId, Members, Sent, Incoming, MaxMembers })
	  PlayerStateSync("PartyNotice", { Reason, Name })
	Which buttons to show is worked out here from that state, the player list and each
	player's "PartyId" attribute; the server checks every request again (PartyRules).

	Opening and closing is the "ToggleParty" action (InputConfig): P on a keyboard, the left
	trigger (L2) on a controller, and the "Party" button on the screen.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local InputController = require(script.Parent.InputController)
local HudController = require(script.Parent.HudController)
local PartyList = require(script.Parent.Parent.Hud.PartyList)
local PartyPanel = require(script.Parent.Parent.Hud.PartyPanel)
local Windows = require(script.Parent.Parent.Hud.Windows)

local localPlayer = Players.LocalPlayer

local WINDOW_NAME = "Party"
local NOTICE_SECONDS = 3
local LIST_INTERVAL = 0.25
local SMALL_SCREEN_MAX_AXIS = 500
local SMALL_SCREEN_SCALE = 0.8
local MAX_TEXT = 64

-- What the server's notices mean. {Name} is replaced with the other player's name.
local NOTICES: { [string]: string } = {
	-- Refusals (PartyRules.Problem and a few more).
	Self = "You cannot do that to yourself",
	NotLeader = "Only the party leader can do that",
	Full = "The party is full",
	TargetInParty = "That player is already in a party",
	TargetGone = "That player is not here any more",
	TooManyInvites = "Wait for your invites to be answered",
	InParty = "Leave your party first",
	NoInvite = "That invite is no longer there",
	InviteExpired = "That invite has expired",
	InviterGone = "That player has left",
	NotMember = "That player is not in your party",
	NotInParty = "You are not in a party",
	-- Events.
	InviteSent = "Invite sent to {Name}",
	Invited = "{Name} invites you to a party (open Party to answer)",
	Joined = "{Name} joined the party",
	YouJoined = "You joined {Name}'s party",
	Left = "{Name} left the party",
	Removed = "{Name} was removed from the party",
	Kicked = "You were removed from the party",
	YouLeft = "You left the party",
	Disbanded = "The party ended",
	NewLeader = "{Name} now leads the party",
	Declined = "{Name} declined your invite",
}

-- P7-M4: party events are HUD notices (they wait their turn and are never replaced); the
-- refusals and "Invite sent" answer the player's own action and are quick feedback.
local EVENT_NOTICES: { [string]: boolean } = {
	Invited = true,
	Joined = true,
	YouJoined = true,
	Left = true,
	Removed = true,
	Kicked = true,
	YouLeft = true,
	Disbanded = true,
	NewLeader = true,
	Declined = true,
}

type MemberInfo = { UserId: number, Name: string }
type IncomingInfo = { FromUserId: number, FromName: string, ExpiresAt: number }
type State = {
	Id: string?,
	LeaderUserId: number?,
	Members: { MemberInfo },
	Sent: { number },
	Incoming: { IncomingInfo },
	MaxMembers: number,
}

local request: RemoteEvent
local panel: PartyPanel.Panel? = nil
local partyList: PartyList.List? = nil
local state: State? = nil
local openedWithGamepad = false
local shownInvites = 0 -- live invites when the panel was last drawn

local PartyController = {}

local function isText(value: unknown): boolean
	return type(value) == "string" and #value > 0 and #value <= MAX_TEXT
end

local function isWhole(value: unknown): boolean
	return type(value) == "number" and value == value and value % 1 == 0
end

-- Checks the shape of the server's message (our own server, but a wrong shape must not
-- break the screen).
local function readState(payload: unknown): State?
	if type(payload) ~= "table" then
		return nil
	end
	local data = payload :: { [string]: unknown }
	local members: { MemberInfo } = {}
	if type(data.Members) == "table" then
		for _, entry in data.Members :: { unknown } do
			if type(entry) == "table" then
				local m = entry :: { [string]: unknown }
				if isWhole(m.UserId) and isText(m.Name) then
					table.insert(members, { UserId = m.UserId :: number, Name = m.Name :: string })
				end
			end
		end
	end
	local sent: { number } = {}
	if type(data.Sent) == "table" then
		for _, id in data.Sent :: { unknown } do
			if isWhole(id) then
				table.insert(sent, id :: number)
			end
		end
	end
	local incoming: { IncomingInfo } = {}
	if type(data.Incoming) == "table" then
		for _, entry in data.Incoming :: { unknown } do
			if type(entry) == "table" then
				local i = entry :: { [string]: unknown }
				if isWhole(i.FromUserId) and isText(i.FromName) and type(i.ExpiresAt) == "number" then
					table.insert(incoming, {
						FromUserId = i.FromUserId :: number,
						FromName = i.FromName :: string,
						ExpiresAt = i.ExpiresAt :: number,
					})
				end
			end
		end
	end
	return {
		Id = if isText(data.Id) then data.Id :: string else nil,
		LeaderUserId = if isWhole(data.LeaderUserId) then data.LeaderUserId :: number else nil,
		Members = members,
		Sent = sent,
		Incoming = incoming,
		MaxMembers = if isWhole(data.MaxMembers) then data.MaxMembers :: number else 4,
	}
end

local function liveIncoming(current: State): { PartyPanel.IncomingInvite }
	local now = workspace:GetServerTimeNow()
	local list = {}
	for _, invite in current.Incoming do
		local left = invite.ExpiresAt - now
		if left > 0 then
			table.insert(list, { FromUserId = invite.FromUserId, FromName = invite.FromName, SecondsLeft = left })
		end
	end
	return list
end

local function buildView(current: State): PartyPanel.View
	local inParty = current.Id ~= nil
	local isLeader = inParty and current.LeaderUserId == localPlayer.UserId
	local memberIds: { [number]: boolean } = {}
	local members: { PartyPanel.Member } = {}
	for _, member in current.Members do
		memberIds[member.UserId] = true
		table.insert(members, {
			UserId = member.UserId,
			Name = member.Name,
			IsLeader = member.UserId == current.LeaderUserId,
			IsSelf = member.UserId == localPlayer.UserId,
		})
	end
	local canInvite = not inParty or (isLeader and #current.Members < current.MaxMembers)
	local others: { PartyPanel.OtherPlayer } = {}
	for _, player in Players:GetPlayers() do
		if player ~= localPlayer and not memberIds[player.UserId] then
			local status: PartyPanel.OtherStatus
			if table.find(current.Sent, player.UserId) then
				status = "Invited"
			elseif player:GetAttribute("PartyId") ~= nil then
				status = "InParty"
			elseif canInvite then
				status = "CanInvite"
			else
				status = "Unavailable"
			end
			table.insert(others, { UserId = player.UserId, Name = player.DisplayName, Status = status })
		end
	end
	table.sort(others, function(a, b)
		return a.Name < b.Name
	end)
	return {
		InParty = inParty,
		IsLeader = isLeader,
		MaxMembers = current.MaxMembers,
		Members = members,
		Incoming = liveIncoming(current),
		Others = others,
	}
end

local function selectFirstButton()
	local view = panel
	if view and view.isOpen() and openedWithGamepad then
		GuiService.SelectedObject = view.firstButton()
	end
end

local function refreshPanel()
	local view, current = panel, state
	if not view or not current then
		return
	end
	shownInvites = #liveIncoming(current)
	view.setBadge(shownInvites)
	if view.isOpen() then
		view.update(buildView(current))
		if GuiService.SelectedObject == nil then
			selectFirstButton()
		end
	end
end

-- Teammates' names and health. A character that is not streamed in shows no health.
local function refreshList()
	local list, current = partyList, state
	if not list then
		return
	end
	local rows: { PartyList.Row } = {}
	if current and current.Id then
		for _, member in current.Members do
			if member.UserId ~= localPlayer.UserId then
				local player = Players:GetPlayerByUserId(member.UserId)
				local character = player and player.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				table.insert(rows, {
					Name = member.Name,
					Health = if humanoid then humanoid.Health else nil,
					MaxHealth = if humanoid then humanoid.MaxHealth else nil,
					IsLeader = member.UserId == current.LeaderUserId,
					Status = if player and player:GetAttribute("Downed") == true
						then "Downed"
						elseif humanoid then nil
						else "Far away",
				})
			end
		end
	end
	list.update(rows)
end

local function setOpen(open: boolean, source: InputController.Source?)
	local view = panel
	if not view then
		return
	end
	view.setOpen(open)
	if open then
		Windows.opened(WINDOW_NAME)
		openedWithGamepad = source == "Gamepad"
		refreshPanel()
		selectFirstButton()
	elseif view.contains(GuiService.SelectedObject) then
		GuiService.SelectedObject = nil
	end
end

local function onStateSync(kind: unknown, payload: unknown)
	if kind == "Party" then
		local current = readState(payload)
		if not current then
			return
		end
		state = current
		if panel then
			panel.setMenuVisible(true)
		end
		refreshPanel()
		refreshList()
	elseif kind == "PartyNotice" then
		if type(payload) ~= "table" then
			return
		end
		local data = payload :: { [string]: unknown }
		local reason = data.Reason
		local text = if type(reason) == "string" then NOTICES[reason] else nil
		if text then
			local name = if isText(data.Name) then data.Name :: string else "A player"
			local line = (string.gsub(text, "{Name}", name))
			if EVENT_NOTICES[reason :: string] then
				HudController:ShowNotice(line, NOTICE_SECONDS)
			else
				HudController:ShowMessage(line, NOTICE_SECONDS)
			end
		end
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
	local scale = if math.min(viewport.X, viewport.Y) <= SMALL_SCREEN_MAX_AXIS then SMALL_SCREEN_SCALE else 1
	if panel then
		panel.setScale(scale)
	end
	if partyList then
		partyList.setScale(scale)
	end
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function PartyController:Init()
	InputController:BindAction("ToggleParty", function(source: InputController.Source)
		local view = panel
		if not view or not state then
			return
		end
		setOpen(not view.isOpen(), source)
	end)
	Windows.register(WINDOW_NAME, function()
		setOpen(false, nil)
	end)
end

-- Runs once after every controller has finished Init(). Connect events and start loops here.
function PartyController:Start()
	request = Remotes.get("PartyRequest")
	local stateSync = Remotes.get("PlayerStateSync")

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "Party"
	screenGui.ResetOnSpawn = false
	-- Above the HUD (DisplayOrder 0), so the open panel covers it.
	screenGui.DisplayOrder = 5
	screenGui.Parent = localPlayer:WaitForChild("PlayerGui")

	partyList = PartyList.create(screenGui)
	panel = PartyPanel.create(screenGui, {
		onMenuButton = function(input: InputObject)
			InputController:Trigger("ToggleParty", sourceOf(input), "PartyButton")
		end,
		onClose = function()
			setOpen(false, nil)
		end,
		onInvite = function(userId: number)
			request:FireServer("Invite", userId)
		end,
		onAccept = function(userId: number)
			request:FireServer("Accept", userId)
		end,
		onDecline = function(userId: number)
			request:FireServer("Decline", userId)
		end,
		onKick = function(userId: number)
			request:FireServer("Kick", userId)
		end,
		onLeave = function()
			request:FireServer("Leave")
		end,
	})

	stateSync.OnClientEvent:Connect(onStateSync)
	-- Ask once, in case the server sent the state before this listener existed.
	request:FireServer("Sync")

	-- Other players joining, leaving or joining parties change the Invite buttons.
	local function watch(player: Player)
		player:GetAttributeChangedSignal("PartyId"):Connect(refreshPanel)
	end
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(function(player: Player)
		watch(player)
		refreshPanel()
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(refreshPanel)
	end)

	task.spawn(function()
		while true do
			task.wait(LIST_INTERVAL)
			refreshList()
			-- Redraw only when an invite expired: redrawing every tick would lose the
			-- button a controller has selected.
			local current = state
			if current and #liveIncoming(current) ~= shownInvites then
				refreshPanel()
			end
		end
	end)

	if not workspace.CurrentCamera then
		workspace:GetPropertyChangedSignal("CurrentCamera"):Wait()
	end
	local camera = workspace.CurrentCamera :: Camera
	refreshScale(camera)
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		refreshScale(camera)
	end)
end

return PartyController
