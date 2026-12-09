--!strict
-- Unit tests for src/shared/Party/PartyRules.luau and the real PartyConfig.
-- Run: lune run tests/PartyRules.spec.luau

local Harness = require("./Harness")
local PartyRules = require("../src/shared/Party/PartyRules")
local PartyConfig = require("../src/shared/Config/PartyConfig")

local test, equal = Harness.test, Harness.equal

local LIMITS: PartyRules.Limits = { MaxMembers = 4, MaxSentInvites = 3 }

local function inviteFacts(): PartyRules.InviteFacts
	return {
		Self = false,
		TargetPresent = true,
		InviterInParty = false,
		InviterIsLeader = false,
		PartySize = 0,
		TargetInParty = false,
		SentInvites = 0,
	}
end

local function acceptFacts(): PartyRules.AcceptFacts
	return {
		HasInvite = true,
		Expired = false,
		AcceptorInParty = false,
		InviterPresent = true,
		InviterInParty = false,
		InviterIsLeader = false,
		PartySize = 0,
	}
end

print("PartyRules")

test("a player without a party may invite another free player", function()
	local ok, problem = PartyRules.checkInvite(inviteFacts(), LIMITS)
	equal(ok, true, "ok")
	equal(problem, nil, "problem")
end)

test("a leader with room may invite", function()
	local facts = inviteFacts()
	facts.InviterInParty = true
	facts.InviterIsLeader = true
	facts.PartySize = 3
	equal((PartyRules.checkInvite(facts, LIMITS)), true)
end)

test("invite refusals, each with its reason", function()
	type Case = { Reason: string, Change: (facts: PartyRules.InviteFacts) -> () }
	local cases: { Case } = {
		{
			Reason = "Self",
			Change = function(f)
				f.Self = true
			end,
		},
		{
			Reason = "TargetGone",
			Change = function(f)
				f.TargetPresent = false
			end,
		},
		{
			Reason = "NotLeader",
			Change = function(f)
				f.InviterInParty = true
				f.PartySize = 2
			end,
		},
		{
			Reason = "Full",
			Change = function(f)
				f.InviterInParty = true
				f.InviterIsLeader = true
				f.PartySize = 4
			end,
		},
		{
			Reason = "TargetInParty",
			Change = function(f)
				f.TargetInParty = true
			end,
		},
		{
			Reason = "TooManyInvites",
			Change = function(f)
				f.SentInvites = 3
			end,
		},
	}
	for _, case in cases do
		local facts = inviteFacts()
		case.Change(facts)
		local ok, problem = PartyRules.checkInvite(facts, LIMITS)
		equal(ok, false, case.Reason .. " ok")
		equal(problem, case.Reason, case.Reason)
	end
end)

test("inviting yourself is reported before anything else", function()
	local facts = inviteFacts()
	facts.Self = true
	facts.TargetInParty = true
	facts.SentInvites = 9
	equal(select(2, PartyRules.checkInvite(facts, LIMITS)), "Self")
end)

test("accepting an invite from a free player is allowed (a new party of two)", function()
	equal((PartyRules.checkAccept(acceptFacts(), LIMITS)), true)
end)

test("accepting into a leader's party with room is allowed", function()
	local facts = acceptFacts()
	facts.InviterInParty = true
	facts.InviterIsLeader = true
	facts.PartySize = 3
	equal((PartyRules.checkAccept(facts, LIMITS)), true)
end)

test("accept refusals, each with its reason", function()
	type Case = { Reason: string, Change: (facts: PartyRules.AcceptFacts) -> () }
	local cases: { Case } = {
		{
			Reason = "NoInvite",
			Change = function(f)
				f.HasInvite = false
			end,
		},
		{
			Reason = "InviteExpired",
			Change = function(f)
				f.Expired = true
			end,
		},
		{
			Reason = "InParty",
			Change = function(f)
				f.AcceptorInParty = true
			end,
		},
		{
			Reason = "InviterGone",
			Change = function(f)
				f.InviterPresent = false
			end,
		},
		{
			Reason = "NotLeader",
			Change = function(f)
				-- The inviter joined someone else's party after inviting.
				f.InviterInParty = true
				f.PartySize = 2
			end,
		},
		{
			Reason = "Full",
			Change = function(f)
				f.InviterInParty = true
				f.InviterIsLeader = true
				f.PartySize = 4
			end,
		},
	}
	for _, case in cases do
		local facts = acceptFacts()
		case.Change(facts)
		local ok, problem = PartyRules.checkAccept(facts, LIMITS)
		equal(ok, false, case.Reason .. " ok")
		equal(problem, case.Reason, case.Reason)
	end
end)

test("only the leader may remove, never themselves, only members", function()
	equal((PartyRules.checkKick({ IsLeader = true, Self = false, TargetIsMember = true })), true, "ok")
	equal(select(2, PartyRules.checkKick({ IsLeader = false, Self = false, TargetIsMember = true })), "NotLeader")
	equal(select(2, PartyRules.checkKick({ IsLeader = true, Self = true, TargetIsMember = true })), "Self")
	equal(select(2, PartyRules.checkKick({ IsLeader = true, Self = false, TargetIsMember = false })), "NotMember")
end)

test("when the leader leaves, the member who joined first leads", function()
	local members = { 10, 20, 30 }
	local rest, leader = PartyRules.removeMember(members, 10, 10)
	equal(table.concat(rest, ","), "20,30", "members")
	equal(leader, 20, "new leader")
	equal(#members, 3, "input unchanged")
end)

test("when a member leaves, the leader stays", function()
	local rest, leader = PartyRules.removeMember({ 10, 20, 30 }, 10, 20)
	equal(table.concat(rest, ","), "10,30", "members")
	equal(leader, 10, "leader")
end)

test("a party with one member left ends", function()
	local rest, leader = PartyRules.removeMember({ 10, 20 }, 10, 20)
	equal(#rest, 0, "no members")
	equal(leader, nil, "no leader")
end)

test("removing someone who is not a member changes nothing", function()
	local rest, leader = PartyRules.removeMember({ 10, 20, 30 }, 20, 99)
	equal(table.concat(rest, ","), "10,20,30", "members")
	equal(leader, 20, "leader")
end)

test("negative UserIds (Studio test players) work like any other", function()
	local rest, leader = PartyRules.removeMember({ -1, -2, -3 }, -1, -1)
	equal(table.concat(rest, ","), "-2,-3", "members")
	equal(leader, -2, "leader")
end)

test("inviteTimeLeft never goes below 0", function()
	equal(PartyRules.inviteTimeLeft(100, 40), 60, "left")
	equal(PartyRules.inviteTimeLeft(100, 140), 0, "expired")
end)

test("the real PartyConfig fits GDD §12 (parties of up to 4)", function()
	equal(PartyConfig.MaxMembers >= 2 and PartyConfig.MaxMembers <= 4, true, "MaxMembers")
	equal(PartyConfig.InviteSeconds > 0, true, "InviteSeconds")
	equal(PartyConfig.MaxSentInvites >= 1, true, "MaxSentInvites")
	equal(PartyConfig.MaxSentInvites < PartyConfig.MaxMembers, true, "no more invites than free places")
end)

Harness.finish("PartyRules")
