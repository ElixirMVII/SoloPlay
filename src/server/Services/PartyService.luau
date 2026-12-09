--!strict
--[[
	PartyService (server)
	Roblox path: ServerScriptService.Services.PartyService (ModuleScript)
	File:        src/server/Services/PartyService.luau

	Parties in one server (GDD §12, P3b-M1). Only the server makes, changes and ends parties.

	  PartyRequest:FireServer("Invite", userId)   invite a player in this server
	  PartyRequest:FireServer("Accept", userId)   accept the invite from that player
	  PartyRequest:FireServer("Decline", userId)  refuse it
	  PartyRequest:FireServer("Leave")
	  PartyRequest:FireServer("Kick", userId)     the leader removes a member
	  PartyRequest:FireServer("Sync")             asks for the party state again

	Every request is checked, in order: rate limit, 1 or 2 values, a known action, the value's
	type, then the rules (PartyRules) with facts the server gathers itself. A refusal changes
	nothing; the player gets PlayerStateSync("PartyNotice", { Reason }) and it is logged (at
	most once per second per player and reason).

	  - An invite waits PartyConfig.InviteSeconds. Accepting it makes a party of two, or joins
	    the inviter's party. A party has 2 to PartyConfig.MaxMembers players and ends when only
	    one is left. When the leader leaves, the member who joined first leads.
	  - Each player whose party or invites change gets PlayerStateSync("Party", { Id,
	    LeaderUserId, Members, Sent, Incoming, MaxMembers }) (their own view only).
	  - Members carry the player attribute "PartyId" (set by the server), so every client can
	    show who is already in a party.
	  - Leaving the game leaves the party and drops the player's invites.

	Other services: PartyService:GetParty(player) (a copy).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PartyConfig = require(ReplicatedStorage.Shared.Config.PartyConfig)
local PartyRules = require(ReplicatedStorage.Shared.Party.PartyRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Validate = require(ReplicatedStorage.Shared.Util.Validate)
local RateLimiter = require(ServerScriptService.ServerModules.RateLimiter)

type Party = {
	Id: string,
	Leader: Player,
	Members: { Player }, -- in the order they joined
}

type Invite = {
	From: Player,
	To: Player,
	ExpiresAt: number, -- workspace:GetServerTimeNow() time
}

export type PartyInfo = {
	Id: string,
	Leader: Player,
	Members: { Player },
}

local REQUEST_BURST = 6
local REQUEST_REFILL_PER_SECOND = 2
local LOG_INTERVAL_SECONDS = 1
local MAX_TEXT = 16
-- UserIds are whole numbers; Studio test players have negative ones.
local MAX_USER_ID = 2 ^ 53
local PRUNE_INTERVAL_SECONDS = 2

local ACTIONS: { [string]: boolean } = {
	Invite = true,
	Accept = true,
	Decline = true,
	Leave = true,
	Kick = true,
	Sync = true,
}
-- Actions that need a UserId after them.
local NEEDS_USER: { [string]: boolean } = { Invite = true, Accept = true, Decline = true, Kick = true }

local LIMITS: PartyRules.Limits = {
	MaxMembers = PartyConfig.MaxMembers,
	MaxSentInvites = PartyConfig.MaxSentInvites,
}

local partyRequest: RemoteEvent
local stateSync: RemoteEvent
local limiter = RateLimiter.new(REQUEST_BURST, REQUEST_REFILL_PER_SECOND)
local lastRejectLog: { [Player]: { [string]: number } } = {}

local parties: { [string]: Party } = {}
local partyOf: { [Player]: Party } = {}
local invites: { Invite } = {}
local nextPartyNumber = 0

local PartyService = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function isPresent(player: Player?): boolean
	return player ~= nil and player.Parent == Players
end

local function reject(player: Player, reason: string, detail: string?)
	local clock = os.clock()
	local times = lastRejectLog[player]
	if not times then
		times = {}
		lastRejectLog[player] = times
	end
	local last = times[reason]
	if not last or clock - last >= LOG_INTERVAL_SECONDS then
		times[reason] = clock
		print(`[VOIDRA][Party] Refused {player.Name}: {reason}{detail or ""}`)
	end
end

local function notice(player: Player, reason: string, name: string?)
	if isPresent(player) then
		stateSync:FireClient(player, "PartyNotice", { Reason = reason, Name = name or "" })
	end
end

local function findInvite(from: Player?, to: Player?): (number?, Invite?)
	for index, invite in invites do
		if invite.From == from and invite.To == to then
			return index, invite
		end
	end
	return nil, nil
end

-- The party state as `player` sees it.
local function viewFor(player: Player): { [string]: any }
	local party = partyOf[player]
	local members = {}
	if party then
		for _, member in party.Members do
			table.insert(members, { UserId = member.UserId, Name = member.DisplayName })
		end
	end
	local sent, incoming = {}, {}
	for _, invite in invites do
		if invite.From == player then
			table.insert(sent, invite.To.UserId)
		elseif invite.To == player then
			table.insert(incoming, {
				FromUserId = invite.From.UserId,
				FromName = invite.From.DisplayName,
				ExpiresAt = invite.ExpiresAt,
			})
		end
	end
	return {
		Id = if party then party.Id else nil,
		LeaderUserId = if party then party.Leader.UserId else nil,
		Members = members,
		Sent = sent,
		Incoming = incoming,
		MaxMembers = PartyConfig.MaxMembers,
	}
end

local function sync(player: Player)
	if isPresent(player) then
		stateSync:FireClient(player, "Party", viewFor(player))
	end
end

local function syncAll(players: { [Player]: boolean })
	for player in players do
		sync(player)
	end
end

local function setPartyAttribute(player: Player, party: Party?)
	if isPresent(player) then
		player:SetAttribute("PartyId", if party then party.Id else nil)
	end
end

-- Removes every invite that matches; adds both ends of each to `touched`.
local function dropInvites(match: (invite: Invite) -> boolean, touched: { [Player]: boolean })
	for index = #invites, 1, -1 do
		local invite = invites[index]
		if match(invite) then
			table.remove(invites, index)
			touched[invite.From] = true
			touched[invite.To] = true
		end
	end
end

-- Takes `player` out of their party. Adds everyone who needs a new view to `touched`.
-- Returns the party they were in (or nil) and the new leader when the leader changed. The
-- callers send the notices, "NewLeader" last so it is the message that stays on screen.
local function removeFromParty(player: Player, touched: { [Player]: boolean }): (Party?, Player?)
	local party = partyOf[player]
	if not party then
		return nil, nil
	end
	local ids: { number } = {}
	local byId: { [number]: Player } = {}
	for _, member in party.Members do
		table.insert(ids, member.UserId)
		byId[member.UserId] = member
	end
	local restIds, leaderId = PartyRules.removeMember(ids, party.Leader.UserId, player.UserId)

	partyOf[player] = nil
	setPartyAttribute(player, nil)
	touched[player] = true

	if #restIds == 0 then
		-- Only one member was left: the party ends.
		for _, member in party.Members do
			if member ~= player then
				partyOf[member] = nil
				setPartyAttribute(member, nil)
				touched[member] = true
				notice(member, "Disbanded")
			end
		end
		parties[party.Id] = nil
		print(`[VOIDRA][Party] {party.Id} ended`)
		return party, nil
	end

	local oldLeader = party.Leader
	local rest: { Player } = {}
	for _, id in restIds do
		table.insert(rest, byId[id])
	end
	party.Members = rest
	party.Leader = byId[leaderId :: number]
	for _, member in rest do
		touched[member] = true
	end
	if party.Leader == oldLeader then
		return party, nil
	end
	-- Invites sent by the old leader no longer speak for this party.
	dropInvites(function(invite: Invite): boolean
		return invite.From == oldLeader
	end, touched)
	return party, party.Leader
end

local function noticeAll(party: Party, reason: string, name: string?)
	for _, member in party.Members do
		notice(member, reason, name)
	end
end

local function onInvite(player: Player, userId: number)
	local target = Players:GetPlayerByUserId(userId)
	local party = partyOf[player]
	local sent = 0
	for _, invite in invites do
		if invite.From == player and invite.To ~= target then
			sent += 1
		end
	end
	local ok, problem = PartyRules.checkInvite({
		Self = target == player,
		TargetPresent = isPresent(target),
		InviterInParty = party ~= nil,
		InviterIsLeader = party ~= nil and party.Leader == player,
		PartySize = if party then #party.Members else 0,
		TargetInParty = target ~= nil and partyOf[target] ~= nil,
		SentInvites = sent,
	}, LIMITS)
	if not ok or not target then
		reject(player, problem or "TargetGone", ` invite={userId}`)
		notice(player, problem or "TargetGone")
		return
	end
	local _, existing = findInvite(player, target)
	if existing then
		existing.ExpiresAt = now() + PartyConfig.InviteSeconds
	else
		table.insert(invites, { From = player, To = target, ExpiresAt = now() + PartyConfig.InviteSeconds })
	end
	print(`[VOIDRA][Party] {player.Name} invited {target.Name}`)
	notice(player, "InviteSent", target.DisplayName)
	notice(target, "Invited", player.DisplayName)
	syncAll({ [player] = true, [target] = true })
end

local function onAccept(player: Player, userId: number)
	local inviter = Players:GetPlayerByUserId(userId)
	local index, invite = findInvite(inviter, player)
	local party = if inviter then partyOf[inviter] else nil
	local ok, problem = PartyRules.checkAccept({
		HasInvite = invite ~= nil,
		Expired = invite ~= nil and invite.ExpiresAt <= now(),
		AcceptorInParty = partyOf[player] ~= nil,
		InviterPresent = isPresent(inviter),
		InviterInParty = party ~= nil,
		InviterIsLeader = party ~= nil and party.Leader == inviter,
		PartySize = if party then #party.Members else 0,
	}, LIMITS)
	if not ok or not inviter or not index then
		reject(player, problem or "NoInvite", ` from={userId}`)
		notice(player, problem or "NoInvite")
		return
	end
	table.remove(invites, index)
	local touched: { [Player]: boolean } = { [player] = true, [inviter] = true }

	local joined: Party
	if party then
		table.insert(party.Members, player)
		joined = party
	else
		nextPartyNumber += 1
		joined = { Id = "Party" .. nextPartyNumber, Leader = inviter, Members = { inviter, player } }
		parties[joined.Id] = joined
		partyOf[inviter] = joined
		setPartyAttribute(inviter, joined)
		print(`[VOIDRA][Party] {inviter.Name} made {joined.Id}`)
	end
	partyOf[player] = joined
	setPartyAttribute(player, joined)

	-- A member cannot invite, and cannot accept another party's invite.
	dropInvites(function(other: Invite): boolean
		return other.From == player or other.To == player
	end, touched)
	-- A full party's other invites cannot be accepted any more.
	if #joined.Members >= PartyConfig.MaxMembers then
		dropInvites(function(other: Invite): boolean
			return other.From == joined.Leader
		end, touched)
	end

	print(`[VOIDRA][Party] {player.Name} joined {joined.Id} ({#joined.Members}/{PartyConfig.MaxMembers})`)
	for _, member in joined.Members do
		touched[member] = true
		if member == player then
			notice(member, "YouJoined", joined.Leader.DisplayName)
		else
			notice(member, "Joined", player.DisplayName)
		end
	end
	syncAll(touched)
end

local function onDecline(player: Player, userId: number)
	local inviter = Players:GetPlayerByUserId(userId)
	local index = findInvite(inviter, player)
	if not index or not inviter then
		reject(player, "NoInvite", ` from={userId}`)
		notice(player, "NoInvite")
		return
	end
	table.remove(invites, index)
	notice(inviter, "Declined", player.DisplayName)
	syncAll({ [player] = true, [inviter] = true })
end

local function onLeave(player: Player)
	if not partyOf[player] then
		reject(player, "NotInParty")
		notice(player, "NotInParty")
		return
	end
	local touched: { [Player]: boolean } = {}
	local party, newLeader = removeFromParty(player, touched)
	print(`[VOIDRA][Party] {player.Name} left {party and party.Id or "?"}`)
	notice(player, "YouLeft")
	if party and parties[party.Id] then
		noticeAll(party, "Left", player.DisplayName)
		if newLeader then
			noticeAll(party, "NewLeader", newLeader.DisplayName)
		end
	end
	syncAll(touched)
end

local function onKick(player: Player, userId: number)
	local party = partyOf[player]
	local target = Players:GetPlayerByUserId(userId)
	local ok, problem = PartyRules.checkKick({
		IsLeader = party ~= nil and party.Leader == player,
		Self = target == player,
		TargetIsMember = party ~= nil and target ~= nil and partyOf[target] == party,
	})
	if not ok or not target or not party then
		reject(player, problem or "NotMember", ` kick={userId}`)
		notice(player, problem or "NotMember")
		return
	end
	local touched: { [Player]: boolean } = {}
	removeFromParty(target, touched)
	print(`[VOIDRA][Party] {player.Name} removed {target.Name} from {party.Id}`)
	notice(target, "Kicked")
	if parties[party.Id] then
		noticeAll(party, "Removed", target.DisplayName)
	end
	syncAll(touched)
end

-- A short, safe description of a value a client sent, for the log.
local function describeValue(value: unknown): string
	if type(value) == "string" then
		return string.format("%q", string.sub(value, 1, MAX_TEXT))
	end
	return typeof(value)
end

local function onPartyRequest(player: Player, ...: unknown)
	if not limiter:allow(player) then
		reject(player, "RateLimited")
		return
	end
	local count = select("#", ...)
	if not Validate.argCountInRange(count, 1, 2) then
		reject(player, "BadArgCount", ` count={count}`)
		return
	end
	local action, value = ...
	if not Validate.isOneOf(action, ACTIONS, MAX_TEXT) then
		reject(player, "UnknownAction", " action=" .. describeValue(action))
		return
	end
	local name = action :: string
	if NEEDS_USER[name] then
		if count ~= 2 or not Validate.isIntegerInRange(value, -MAX_USER_ID, MAX_USER_ID) then
			reject(player, "BadValue", ` action={name} value={describeValue(value)}`)
			return
		end
	elseif count ~= 1 then
		reject(player, "BadArgCount", ` action={name}`)
		return
	end

	if name == "Invite" then
		onInvite(player, value :: number)
	elseif name == "Accept" then
		onAccept(player, value :: number)
	elseif name == "Decline" then
		onDecline(player, value :: number)
	elseif name == "Leave" then
		onLeave(player)
	elseif name == "Kick" then
		onKick(player, value :: number)
	else
		sync(player)
	end
end

local function onPlayerRemoving(player: Player)
	local touched: { [Player]: boolean } = {}
	local party, newLeader = removeFromParty(player, touched)
	if party and parties[party.Id] then
		noticeAll(party, "Left", player.DisplayName)
		if newLeader then
			noticeAll(party, "NewLeader", newLeader.DisplayName)
		end
	end
	dropInvites(function(invite: Invite): boolean
		return invite.From == player or invite.To == player
	end, touched)
	touched[player] = nil
	syncAll(touched)
	limiter:forget(player)
	lastRejectLog[player] = nil
end

local function pruneExpired()
	local time = now()
	local touched: { [Player]: boolean } = {}
	dropInvites(function(invite: Invite): boolean
		return invite.ExpiresAt <= time
	end, touched)
	syncAll(touched)
end

-- The player's party, or nil. A copy: changing it changes nothing.
function PartyService:GetParty(player: Player): PartyInfo?
	local party = partyOf[player]
	if not party then
		return nil
	end
	return { Id = party.Id, Leader = party.Leader, Members = table.clone(party.Members) }
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function PartyService:Init()
	partyRequest = Remotes.get("PartyRequest")
	stateSync = Remotes.get("PlayerStateSync")
end

-- Runs once after every service has finished Init(). Connect events and start loops here.
function PartyService:Start()
	partyRequest.OnServerEvent:Connect(onPartyRequest)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	task.spawn(function()
		while true do
			task.wait(PRUNE_INTERVAL_SECONDS)
			pruneExpired()
		end
	end)
end

return PartyService
