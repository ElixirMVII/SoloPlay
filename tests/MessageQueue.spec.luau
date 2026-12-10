--!strict
-- Unit tests for src/shared/Ui/MessageQueue.luau. Run: lune run tests/MessageQueue.spec.luau

local Harness = require("./Harness")
local MessageQueue = require("../src/shared/Ui/MessageQueue")
local UiConfig = require("../src/shared/Config/UiConfig")

local test, equal = Harness.test, Harness.equal

-- Small numbers so the timings are easy to follow.
local CONFIG: MessageQueue.Config = { MaxWaiting = 3, BusySeconds = 2, MinResumeSeconds = 1, MinSeconds = 1 }

local function shown(queue: MessageQueue.Queue, now: number): string
	local text, kind = MessageQueue.current(queue, now, CONFIG)
	if not text then
		return "(empty)"
	end
	return `{kind}:{text}`
end

print("MessageQueue")

test("an empty line shows nothing and never changes", function()
	local queue = MessageQueue.new()
	equal(shown(queue, 0), "(empty)", "empty")
	equal(MessageQueue.nextChange(queue, CONFIG), nil, "no change")
end)

test("a notice shows for its time, then the line is empty", function()
	local queue = MessageQueue.new()
	MessageQueue.notice(queue, "Level up!", 3, 10, CONFIG)
	equal(shown(queue, 10), "Notice:Level up!", "at once")
	equal(MessageQueue.nextChange(queue, CONFIG), 13, "ends at 13")
	equal(shown(queue, 12.9), "Notice:Level up!", "still there")
	equal(shown(queue, 13), "(empty)", "gone")
end)

test("notices wait in line and each is shown in turn (none are lost)", function()
	local queue = MessageQueue.new()
	MessageQueue.notice(queue, "A", 4, 0, CONFIG)
	MessageQueue.notice(queue, "B", 4, 0.5, CONFIG)
	MessageQueue.notice(queue, "C", 4, 0.6, CONFIG)
	-- Others wait, so each shows for BusySeconds (2).
	equal(shown(queue, 1.9), "Notice:A", "A first")
	equal(shown(queue, 2), "Notice:B", "then B")
	equal(MessageQueue.nextChange(queue, CONFIG), 4, "B ends 2 s later")
	-- C is the last one: it gets its full 4 seconds.
	equal(shown(queue, 4), "Notice:C", "then C")
	equal(MessageQueue.nextChange(queue, CONFIG), 8, "C has its full time")
	equal(shown(queue, 8), "(empty)", "done")
end)

test("a notice already shown for BusySeconds gives way at once when another arrives", function()
	local queue = MessageQueue.new()
	MessageQueue.notice(queue, "A", 6, 0, CONFIG)
	equal(shown(queue, 3), "Notice:A", "A alone keeps its 6 s")
	MessageQueue.notice(queue, "B", 3, 3, CONFIG)
	equal(shown(queue, 3), "Notice:B", "A had 3 s already, B takes over")
end)

test("a late check never skips a notice", function()
	local queue = MessageQueue.new()
	MessageQueue.notice(queue, "A", 1, 0, CONFIG)
	MessageQueue.notice(queue, "B", 1, 0, CONFIG)
	-- Nobody looked until long after both would have ended.
	equal(shown(queue, 50), "Notice:B", "B is still shown")
	equal(MessageQueue.nextChange(queue, CONFIG), 51, "B starts when it is first shown")
end)

test("feedback shows at once and pauses the notice, which comes back with its time left", function()
	local queue = MessageQueue.new()
	MessageQueue.notice(queue, "Entering the Outskirts", 4, 0, CONFIG)
	MessageQueue.feedback(queue, "Skill is not ready", 1.5, 1, CONFIG)
	equal(shown(queue, 1), "Feedback:Skill is not ready", "feedback on top")
	equal(MessageQueue.nextChange(queue, CONFIG), 2.5, "feedback ends")
	-- The notice had 1 s of 4: 3 s left after the feedback.
	equal(shown(queue, 2.5), "Notice:Entering the Outskirts", "notice is back")
	equal(MessageQueue.nextChange(queue, CONFIG), 5.5, "with 3 s left")
end)

test("a paused notice comes back for at least MinResumeSeconds", function()
	local queue = MessageQueue.new()
	MessageQueue.notice(queue, "A", 2, 0, CONFIG)
	MessageQueue.feedback(queue, "No target", 1, 1.75, CONFIG)
	equal(shown(queue, 2.75), "Notice:A", "A comes back")
	equal(MessageQueue.nextChange(queue, CONFIG), 3.75, "for 1 s, not 0.25 s")
end)

test("a newer feedback replaces the older one", function()
	local queue = MessageQueue.new()
	MessageQueue.feedback(queue, "One", 2, 0, CONFIG)
	MessageQueue.feedback(queue, "Two", 2, 1, CONFIG)
	equal(shown(queue, 1), "Feedback:Two", "replaced")
	equal(shown(queue, 2.5), "Feedback:Two", "old timer does not end it")
	equal(shown(queue, 3), "(empty)", "ends on its own time")
end)

test("a notice that arrives during a feedback waits for it", function()
	local queue = MessageQueue.new()
	MessageQueue.feedback(queue, "Dodged!", 1.5, 0, CONFIG)
	MessageQueue.notice(queue, "Promoted to F Rank!", 4, 0.5, CONFIG)
	equal(shown(queue, 1), "Feedback:Dodged!", "feedback first")
	equal(shown(queue, 1.5), "Notice:Promoted to F Rank!", "then the notice")
	equal(MessageQueue.nextChange(queue, CONFIG), 5.5, "with its full time")
end)

test("the same text as the notice on the line shows it again for its full time", function()
	local queue = MessageQueue.new()
	MessageQueue.notice(queue, "Not enough Power", 3, 0, CONFIG)
	MessageQueue.notice(queue, "Not enough Power", 3, 2, CONFIG)
	equal(shown(queue, 4.9), "Notice:Not enough Power", "still shown")
	equal(MessageQueue.nextChange(queue, CONFIG), 5, "restarted at 2")
	equal(#queue.Waiting, 0, "not queued twice")
end)

test("the same text as a waiting notice is dropped", function()
	local queue = MessageQueue.new()
	MessageQueue.notice(queue, "A", 3, 0, CONFIG)
	MessageQueue.notice(queue, "B", 3, 0, CONFIG)
	MessageQueue.notice(queue, "B", 3, 0, CONFIG)
	equal(#queue.Waiting, 1, "one B")
end)

test("only MaxWaiting notices wait; the oldest waiting one is dropped", function()
	local queue = MessageQueue.new()
	for _, text in { "A", "B", "C", "D", "E" } do
		MessageQueue.notice(queue, text, 3, 0, CONFIG)
	end
	equal(#queue.Waiting, 3, "three wait")
	equal(shown(queue, 0), "Notice:A", "A stays on the line")
	equal(queue.Waiting[1].Text, "C", "B was dropped")
	equal(queue.Waiting[3].Text, "E", "the newest is kept")
end)

test("a notice shows for at least MinSeconds", function()
	local queue = MessageQueue.new()
	MessageQueue.notice(queue, "Quick", 0.1, 0, CONFIG)
	equal(MessageQueue.nextChange(queue, CONFIG), 1, "1 s")
end)

test("checkConfig accepts the HUD's values and refuses bad ones", function()
	equal(#MessageQueue.checkConfig(UiConfig.Messages :: any), 0, "UiConfig.Messages")
	equal(#MessageQueue.checkConfig(CONFIG), 0, "test config")
	local bad = MessageQueue.checkConfig({ MaxWaiting = 0, BusySeconds = 0, MinResumeSeconds = 1, MinSeconds = 1 })
	equal(#bad, 2, "two problems")
	local long = MessageQueue.checkConfig({ MaxWaiting = 2, BusySeconds = 1, MinResumeSeconds = 2, MinSeconds = 1 })
	equal(#long, 1, "resume longer than busy")
end)

Harness.finish("MessageQueue")
