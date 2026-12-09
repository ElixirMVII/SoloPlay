--!strict
--[[
	PartyRules (shared)
	Roblox path: ReplicatedStorage.Shared.Party.PartyRules (ModuleScript)
	File:        src/shared/Party/PartyRules.luau

	The rules of parties (GDD §12, P3b-M1). Pure functions, unit-tested with Lune
	(tests/PartyRules.spec.luau). PartyService gathers the facts on the server and applies
	the result; the client only uses them to decide which buttons to show.

	  checkInvite(facts)            may this player invite that one?
	  checkAccept(facts)            may this player accept that invite?
	  checkKick(facts)              may the leader remove that member?
	  removeMember(members, leader, userId)   the party after someone leaves
	Players are UserIds here (numbers), so the rules do not need Player objects.
]]

local PartyRules = {}

export type Problem =
	"Self"
	| "NotLeader"
	| "Full"
	| "TargetInParty"
	| "TargetGone"
	| "TooManyInvites"
	| "InParty"
	| "NoInvite"
	| "InviteExpired"
	| "InviterGone"
	| "NotMember"

export type InviteFacts = {
	Self: boolean, -- inviting yourself
	TargetPresent: boolean, -- the target is in this server
	InviterInParty: boolean,
	InviterIsLeader: boolean,
	PartySize: number, -- the inviter's party size (0 when not in a party)
	TargetInParty: boolean,
	SentInvites: number, -- invites the inviter already has waiting (not to this target)
}

export type AcceptFacts = {
	HasInvite: boolean,
	Expired: boolean,
	AcceptorInParty: boolean,
	InviterPresent: boolean,
	InviterInParty: boolean,
	InviterIsLeader: boolean,
	PartySize: number, -- the inviter's party size (0 when not in a party)
}

export type KickFacts = {
	IsLeader: boolean,
	Self: boolean,
	TargetIsMember: boolean,
}

export type Limits = {
	MaxMembers: number,
	MaxSentInvites: number,
}

-- The first problem found is the reason.
function PartyRules.checkInvite(facts: InviteFacts, limits: Limits): (boolean, Problem?)
	if facts.Self then
		return false, "Self"
	end
	if not facts.TargetPresent then
		return false, "TargetGone"
	end
	if facts.InviterInParty and not facts.InviterIsLeader then
		return false, "NotLeader"
	end
	if facts.InviterInParty and facts.PartySize >= limits.MaxMembers then
		return false, "Full"
	end
	if facts.TargetInParty then
		return false, "TargetInParty"
	end
	if facts.SentInvites >= limits.MaxSentInvites then
		return false, "TooManyInvites"
	end
	return true, nil
end

function PartyRules.checkAccept(facts: AcceptFacts, limits: Limits): (boolean, Problem?)
	if not facts.HasInvite then
		return false, "NoInvite"
	end
	if facts.Expired then
		return false, "InviteExpired"
	end
	if facts.AcceptorInParty then
		return false, "InParty"
	end
	if not facts.InviterPresent then
		return false, "InviterGone"
	end
	-- The inviter may have joined someone else's party (or lost the lead) since inviting.
	if facts.InviterInParty and not facts.InviterIsLeader then
		return false, "NotLeader"
	end
	if facts.InviterInParty and facts.PartySize >= limits.MaxMembers then
		return false, "Full"
	end
	return true, nil
end

function PartyRules.checkKick(facts: KickFacts): (boolean, Problem?)
	if not facts.IsLeader then
		return false, "NotLeader"
	end
	if facts.Self then
		return false, "Self"
	end
	if not facts.TargetIsMember then
		return false, "NotMember"
	end
	return true, nil
end

-- The party after `userId` leaves: (members, leader). The lead passes to the member who
-- joined first. With fewer than 2 members left the party ends: ({}, nil).
-- Never changes `members`.
function PartyRules.removeMember(members: { number }, leader: number, userId: number): ({ number }, number?)
	local rest: { number } = {}
	for _, member in members do
		if member ~= userId then
			table.insert(rest, member)
		end
	end
	if #rest < 2 then
		return {}, nil
	end
	local newLeader = if leader ~= userId and table.find(rest, leader) then leader else rest[1]
	return rest, newLeader
end

-- Seconds an invite can still be accepted (0 when expired). Times are
-- workspace:GetServerTimeNow() values.
function PartyRules.inviteTimeLeft(expiresAt: number, now: number): number
	return math.max(0, expiresAt - now)
end

return table.freeze(PartyRules)
