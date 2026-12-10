--!strict
--[[
	MessageQueue
	Roblox path: ReplicatedStorage.Shared.Ui.MessageQueue (ModuleScript)
	File:        src/shared/Ui/MessageQueue.luau

	Decides what the HUD's single message line at the top of the screen shows (GDD §13,
	P7-M4), so messages never overlap and important ones are never lost.

	Two kinds of message:
	  Notice    something that happened: "Level up!", "Entering the Outskirts", "New goal: ...".
	            Notices wait in line (first in, first out) and each is shown in turn.
	  Feedback  a quick answer to the player's own action: "Skill is not ready".
	            Shown at once; a newer feedback replaces an older one. While a feedback shows,
	            the notice on the line is paused and comes back afterwards with the time it had
	            left (at least MinResumeSeconds).

	Rules for notices:
	  - The same text as the notice on the line shows it again for its full time; the same
	    text as a waiting notice is dropped (no repeats).
	  - While other notices wait, each is shown for at most BusySeconds, so the line moves on.
	  - At most MaxWaiting notices wait; when one more arrives, the oldest waiting one is
	    dropped.

	  local queue = MessageQueue.new()
	  MessageQueue.notice(queue, "Level up!", 3, now, config)
	  MessageQueue.feedback(queue, "Skill is not ready", 1.5, now, config)
	  local text, kind = MessageQueue.current(queue, now, config)   -- what to show now
	  local at = MessageQueue.nextChange(queue, config)             -- when to ask again

	Times are seconds from any clock (the client uses os.clock()). Pure Luau, so
	tests/MessageQueue.spec.luau tests it with Lune.
]]

local MessageQueue = {}

export type Kind = "Notice" | "Feedback"

export type Config = {
	MaxWaiting: number, -- notices that may wait behind the one on the line
	BusySeconds: number, -- longest a notice shows while others wait
	MinResumeSeconds: number, -- shortest a paused notice shows when it comes back
	MinSeconds: number, -- shortest time a notice is asked to show
}

export type Entry = { Text: string, Seconds: number }

export type Queue = {
	Feedback: Entry?,
	FeedbackEndsAt: number,
	-- The notice at the front of the line (on screen unless a feedback covers it).
	Notice: Entry?,
	NoticeShown: number, -- seconds it has been on screen so far
	NoticeSince: number?, -- when it last came on screen; nil while paused
	Waiting: { Entry },
}

function MessageQueue.new(): Queue
	return {
		Feedback = nil,
		FeedbackEndsAt = 0,
		Notice = nil,
		NoticeShown = 0,
		NoticeSince = nil,
		Waiting = {},
	}
end

-- How long the front notice may stay on screen in all.
local function noticeLimit(queue: Queue, notice: Entry, config: Config): number
	return if #queue.Waiting > 0 then math.min(notice.Seconds, config.BusySeconds) else notice.Seconds
end

-- The front notice comes back on screen after a feedback.
local function resume(queue: Queue, notice: Entry, now: number, config: Config)
	local limit = noticeLimit(queue, notice, config)
	queue.NoticeShown = math.min(queue.NoticeShown, math.max(0, limit - config.MinResumeSeconds))
	queue.NoticeSince = now
end

-- Ends the feedback and notices whose time is up. A late call never skips a notice: the
-- next one starts at `now`.
local function advance(queue: Queue, now: number, config: Config)
	if queue.Feedback and now >= queue.FeedbackEndsAt then
		queue.Feedback = nil
		local notice = queue.Notice
		if notice then
			resume(queue, notice, now, config)
		end
	end
	local notice = queue.Notice
	local since = queue.NoticeSince
	if notice and since and now >= since + noticeLimit(queue, notice, config) - queue.NoticeShown then
		local nextNotice = table.remove(queue.Waiting, 1)
		queue.Notice = nextNotice
		queue.NoticeShown = 0
		queue.NoticeSince = if nextNotice then now else nil
	end
end

-- Shows `text` now for `seconds`, in place of any older feedback.
function MessageQueue.feedback(queue: Queue, text: string, seconds: number, now: number, config: Config)
	advance(queue, now, config)
	local since = queue.NoticeSince
	if queue.Notice and since then
		-- Pause the notice; it keeps the time it has left.
		queue.NoticeShown += now - since
		queue.NoticeSince = nil
	end
	queue.Feedback = { Text = text, Seconds = seconds }
	queue.FeedbackEndsAt = now + math.max(0, seconds)
end

-- Puts `text` in line for `seconds` (at least config.MinSeconds).
function MessageQueue.notice(queue: Queue, text: string, seconds: number, now: number, config: Config)
	advance(queue, now, config)
	local entry: Entry = { Text = text, Seconds = math.max(seconds, config.MinSeconds) }
	local front = queue.Notice
	if front and front.Text == text then
		-- Already on the line: show it again for its full time.
		queue.Notice = entry
		queue.NoticeShown = 0
		if queue.NoticeSince then
			queue.NoticeSince = now
		end
		return
	end
	for _, waiting in queue.Waiting do
		if waiting.Text == text then
			return
		end
	end
	if not front then
		queue.Notice = entry
		queue.NoticeShown = 0
		queue.NoticeSince = if queue.Feedback then nil else now
		return
	end
	table.insert(queue.Waiting, entry)
	while #queue.Waiting > config.MaxWaiting do
		table.remove(queue.Waiting, 1)
	end
end

-- The text on the line at `now` and its kind, or nil when the line is empty.
function MessageQueue.current(queue: Queue, now: number, config: Config): (string?, Kind?)
	advance(queue, now, config)
	local feedback = queue.Feedback
	if feedback then
		return feedback.Text, "Feedback"
	end
	local notice = queue.Notice
	if notice then
		return notice.Text, "Notice"
	end
	return nil, nil
end

-- When the line next changes on its own (call current() then), or nil when it is empty.
-- Call it after current(), notice() or feedback().
function MessageQueue.nextChange(queue: Queue, config: Config): number?
	if queue.Feedback then
		return queue.FeedbackEndsAt
	end
	local notice = queue.Notice
	local since = queue.NoticeSince
	if notice and since then
		return since + noticeLimit(queue, notice, config) - queue.NoticeShown
	end
	return nil
end

-- Problems with a config (warned at startup; a unit test checks the HUD's values).
function MessageQueue.checkConfig(config: Config): { string }
	local problems: { string } = {}
	local function positive(value: unknown, name: string)
		if type(value) ~= "number" or value <= 0 then
			table.insert(problems, `{name} must be a positive number`)
		end
	end
	positive(config.BusySeconds, "BusySeconds")
	positive(config.MinResumeSeconds, "MinResumeSeconds")
	positive(config.MinSeconds, "MinSeconds")
	if type(config.MaxWaiting) ~= "number" or config.MaxWaiting < 1 or config.MaxWaiting % 1 ~= 0 then
		table.insert(problems, "MaxWaiting must be a whole number of at least 1")
	end
	if #problems == 0 and config.MinResumeSeconds > config.BusySeconds then
		table.insert(problems, "MinResumeSeconds must not be longer than BusySeconds")
	end
	return problems
end

return table.freeze(MessageQueue)
