--!strict
--[[
	DungeonController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.DungeonController (ModuleScript)
	File:        src/client/Controllers/DungeonController.luau

	Shows Gates and dungeon runs (GDD §13, §29; P3a-M1). It decides nothing: entering and
	leaving are ProximityPrompts that the server checks, and the server sends the results.

	  - Gate card: while a Gate's prompt is on screen, shows the rank, the required Power and
	    the player's own Power (from the server's "Power" attribute). Display only; the server
	    checks again when the prompt is used.
	  - Run banner: PlayerStateSync("Dungeon", { Active, State, Name, Rank, Room, Rooms,
	    RoomName, EnemiesLeft, EndsAt, Result }) shows the dungeon name, the room (P3a-M2),
	    enemies left in it and the time left. After clearing, it counts down to the Gate
	    closing. P3a-M3: while the boss fights (BossId, BossName), a boss health bar reads
	    the boss model's Health / MaxHealth attributes (copies of the server's values).
	  - Messages: PlayerStateSync("DungeonNotice", { Reason, Power, Required }) when a Gate
	    refuses the player or something happens in the run (a door opens, the run is
	    cleared), and a line when a run ends. P3b-M2 adds party messages: Name (a teammate
	    who left the run), Detail (why the player stayed behind) and Count (how many
	    teammates stayed behind).
	  - Rewards (P3a-M4): PlayerStateSync("Rewards", { Materials, Item, BagFull, Core }) shows
	    what the server gave for a cleared run, for REWARD_SECONDS. The server already added
	    them to the profile; this is only the message. P4-M3: Core is the first Monster Core
	    (Tutorial Gate, first clear only).
	  - Room hints (P4-M3): the run view's Hint is shown under the banner until the boss bar
	    takes its place.
	  - Special rules (P5-M5): the Gate card shows the Gate's rule (the panel's GateRule
	    attribute), the run banner adds the run's Rule to its title and, when the room has no
	    hint, says what the rule does; the rewards card says when the rule added materials.
	    Unknown rule ids are ignored (display only).
	  - Bots (P3c-M1): the Gate's second prompt ("BotsPrompt") changes how many bot
	    companions come along. The server keeps the choice and copies it to the player's
	    BotChoice attribute; this shows it on the prompt (a local text change only) and on
	    the Gate card. In a party (PartyId attribute) the card says bots are for solo runs.
	  - Gate needs (P6-M5): a Gate whose panel has GateMinLevel or GateMinRank (the Class
	    Trial) shows a "Needs level 8 and F Rank" line on its card, green when the player's
	    Level and HunterRank attributes are enough. The refusals LowLevel and LowRank say
	    what is missing. The rewards card says when a class was unlocked (Class).
	  - Boss phases (P6-M8): when the boss model's BossPhase attribute is 2 (set by the
	    server), the boss bar says "Phase 2" and a message says the boss is enraged, once per
	    boss. Display only.
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClassConfig = require(ReplicatedStorage.Shared.Config.ClassConfig)
local CoreConfig = require(ReplicatedStorage.Shared.Config.CoreConfig)
local DungeonConfig = require(ReplicatedStorage.Shared.Config.DungeonConfig)
local ItemConfig = require(ReplicatedStorage.Shared.Config.ItemConfig)
local RankConfig = require(ReplicatedStorage.Shared.Config.RankConfig)
local DungeonRules = require(ReplicatedStorage.Shared.Dungeon.DungeonRules)
local ClassRules = require(ReplicatedStorage.Shared.Progression.ClassRules)
local RankRules = require(ReplicatedStorage.Shared.Progression.RankRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local HudController = require(script.Parent.HudController)
local DungeonHud = require(script.Parent.Parent.Hud.DungeonHud)

local localPlayer = Players.LocalPlayer

local NOTICE_SECONDS = 3
local TIMER_INTERVAL = 0.25
local REWARD_SECONDS = 12
-- Same rule as the HUD: smaller on screens whose shorter side is at most this.
local SMALL_SCREEN_MAX_AXIS = 500
local SMALL_SCREEN_SCALE = 0.8
local MAX_TEXT = 64
local BOTS_PROMPT_NAME = "BotsPrompt"

-- Why a Gate refused the player (DungeonRules.EntryRefusal, plus "OpenFailed").
local NOTICES: { [string]: string } = {
	NotLoaded = "Your data is still loading",
	InRun = "You are already in a dungeon",
	Dead = "You cannot enter while defeated",
	TooFar = "Move closer to the Gate",
	Cooldown = "Wait a moment before entering again",
	Full = "All dungeon areas are busy. Try again soon",
	NotLeader = "Only your party leader can open the Gate",
	BotsSoloOnly = "Bots come only into solo runs. Leave your party first",
	OpenFailed = "The Gate could not open. Try again",
	-- Events in a run (P3a-M2).
	DoorOpened = "The door is open",
	RunCleared = "Dungeon cleared! Leave through the portal",
	BossAwake = "The boss awakens! The way back is sealed",
	-- Revive (P3b-M3).
	ReviveBusy = "Someone is already reviving them",
	ReviveTooFar = "Move closer to revive",
	ClearedRevived = "Dungeon cleared: you are back up",
}

-- P7-M4: run events are HUD notices (they wait their turn and are never replaced); the
-- refusals answer the player's own action and are quick feedback.
local EVENT_NOTICES: { [string]: boolean } = {
	DoorOpened = true,
	RunCleared = true,
	BossAwake = true,
	ClearedRevived = true,
}

-- How a run ended.
local RESULTS: { [string]: string } = {
	Left = "You left the dungeon",
	Failed = "Run failed. You can try again at the Gate",
	TimedOut = "Time is up. You were sent back",
	Cancelled = "The run was cancelled",
	Closed = "The Gate closed. You were sent back",
	-- The run goes on without the player (P3b-M2).
	Defeated = "You were defeated. Your party fights on",
	Missed = "You could not enter the dungeon",
}

-- Why the party entered without the player (DungeonRules.EntryRefusal, P3b-M2).
local LEFT_BEHIND: { [string]: string } = {
	NotLoaded = "your data is still loading",
	InRun = "you are in another dungeon",
	Dead = "you were defeated",
	TooFar = "you were too far from the Gate",
	Cooldown = "you entered a moment ago",
	LowLevel = "your level is too low for this Gate", -- P6-M5
	LowRank = "your Hunter rank is too low for this Gate", -- P6-M5
}

-- Party events in a run (P3b-M2, P3b-M3). {Name} is the teammate's display name.
local MEMBER_NOTICES: { [string]: string } = {
	MemberDefeated = "{Name} was defeated",
	MemberLeft = "{Name} left the dungeon",
	MemberDown = "{Name} is down! Hold F near them to revive",
	Revived = "{Name} revived you",
	YouRevived = "You revived {Name}",
	MemberRevived = "{Name} is back up",
	-- Bot companions (P3c-M2, P3c-M3). {Name} is the bot's name.
	BotDown = "{Name} (bot) is down! Hold F near it to revive",
	BotOut = "{Name} (bot) is out of the dungeon",
	BotBackUp = "{Name} (bot) is back up",
	BotRevivedYou = "{Name} (bot) revived you",
	YouRevivedBot = "You revived {Name} (bot)",
}

type RunView = {
	Active: boolean,
	State: string,
	Name: string,
	Rank: string,
	Room: number,
	Rooms: number,
	RoomName: string,
	EnemiesLeft: number,
	EndsAt: number,
	Result: string?,
	BossId: string?,
	BossName: string?,
	Hint: string?, -- P4-M3
	Rule: string?, -- P5-M5: a DungeonConfig.SpecialRules key
}

local hud: DungeonHud.Hud
local screenGui: ScreenGui
local run: RunView? = nil
local shownGate: BasePart? = nil
-- Gate prompts on screen now (a Gate has two: Enter and Bots), and every Bots prompt seen.
local shownPrompts: { [ProximityPrompt]: BasePart } = {}
local botsPrompts: { [ProximityPrompt]: boolean } = {}
-- Gate panels whose GateRule attribute is watched (P5-M5).
local watchedPanels: { [BasePart]: boolean } = {}
local bossModel: Model? = nil -- the boss's model, found by its CombatantId
local enragedBossId: string? = nil -- P6-M8: the boss whose phase 2 message was shown
local rewardShownAt = 0 -- os.clock() of the latest rewards message

local DungeonController = {}

-- P5-M5: a known special rule (DungeonConfig.SpecialRules), or nil.
local function ruleOf(value: unknown): DungeonConfig.SpecialRule?
	if type(value) ~= "string" then
		return nil
	end
	return DungeonConfig.SpecialRules[value]
end

-- P5-M5: "Frenzy: Enemies move 20% faster · Materials +50%".
local function ruleLine(rule: DungeonConfig.SpecialRule): string
	return `{rule.DisplayName}: {DungeonRules.describeRule(rule)}`
end

local function isText(value: unknown): boolean
	return type(value) == "string" and #value > 0 and #value <= MAX_TEXT
end

-- Checks the shape of the server's message (our own server, but a wrong shape must not break
-- the HUD).
local function readRun(payload: unknown): RunView?
	if type(payload) ~= "table" then
		return nil
	end
	local data = payload :: { [string]: unknown }
	if type(data.Active) ~= "boolean" then
		return nil
	end
	local result = data.Result
	local function whole(value: unknown): number
		return if type(value) == "number" and value >= 0 and value % 1 == 0 then value else 0
	end
	return {
		Active = data.Active :: boolean,
		State = if isText(data.State) then data.State :: string else "",
		Name = if isText(data.Name) then data.Name :: string else "Dungeon",
		Rank = if isText(data.Rank) then data.Rank :: string else "",
		Room = whole(data.Room),
		Rooms = whole(data.Rooms),
		RoomName = if isText(data.RoomName) then data.RoomName :: string else "",
		EnemiesLeft = if type(data.EnemiesLeft) == "number" then data.EnemiesLeft :: number else 0,
		EndsAt = if type(data.EndsAt) == "number" then data.EndsAt :: number else 0,
		Result = if isText(result) then result :: string else nil,
		BossId = if isText(data.BossId) then data.BossId :: string else nil,
		BossName = if isText(data.BossName) then data.BossName :: string else nil,
		Hint = if type(data.Hint) == "string"
				and #data.Hint > 0
				and #data.Hint <= DungeonConfig.MaxHintLength
			then data.Hint :: string
			else nil,
		Rule = if ruleOf(data.Rule) then data.Rule :: string else nil,
	}
end

-- The boss bar. The model may not have streamed in yet; then it waits for the next update.
local function refreshBoss()
	local view = run
	local bossId = view and view.Active and view.BossId
	if not bossId then
		bossModel = nil
		hud.setBoss(nil, 0, 0)
		return
	end
	local model = bossModel
	if not model or model.Parent == nil or model:GetAttribute("CombatantId") ~= bossId then
		model = nil
		local runtime = workspace:FindFirstChild("Runtime")
		local folder = runtime and runtime:FindFirstChild("Enemies")
		if folder then
			for _, child in folder:GetChildren() do
				if child:IsA("Model") and child:GetAttribute("CombatantId") == bossId then
					model = child
					break
				end
			end
		end
		bossModel = model
	end
	if not model then
		hud.setBoss(nil, 0, 0)
		return
	end
	local health = model:GetAttribute("Health")
	local maxHealth = model:GetAttribute("MaxHealth")
	-- P6-M8: a boss in its second phase.
	local name = (view :: RunView).BossName or "Boss"
	if model:GetAttribute("BossPhase") == 2 then
		if enragedBossId ~= bossId then
			enragedBossId = bossId
			HudController:ShowNotice(`{name} is enraged! It moves faster now`, NOTICE_SECONDS)
		end
		name = `{name} · Phase 2`
	end
	hud.setBoss(
		name,
		if type(health) == "number" then health else 0,
		if type(maxHealth) == "number" then maxHealth else 1
	)
end

local function refreshRun()
	refreshBoss()
	local view = run
	if not view or not view.Active then
		hud.setRun(nil, nil)
		return
	end
	local clock = DungeonRules.formatClock(DungeonRules.timeLeft(view.EndsAt, workspace:GetServerTimeNow()))
	local title = if view.Rank ~= "" then `{view.Rank} · {view.Name}` else view.Name
	-- P5-M5: the run's special rule, in the title for the whole run.
	local rule = ruleOf(view.Rule)
	if rule then
		title = `{title} · {rule.DisplayName}`
	end
	if view.State == "Cleared" then
		hud.setRun(title, `Cleared! Exit portal open · closes in {clock}`)
	elseif view.Rooms > 0 then
		local room = `{view.RoomName} ({view.Room}/{view.Rooms})`
		-- The hint makes way for the boss bar (P4-M3). P5-M5: with no room hint, the rule's.
		local hint = if view.BossId then nil else view.Hint or (if rule then ruleLine(rule) else nil)
		hud.setRun(title, `{room} · Enemies left {view.EnemiesLeft} · {clock}`, hint)
	else
		hud.setRun(title, `Enemies left {view.EnemiesLeft} · {clock}`)
	end
end

-- The player's bot choice, as the server copied it to their BotChoice attribute (P3c-M1).
local function botChoice(): number
	local value = localPlayer:GetAttribute("BotChoice")
	return if type(value) == "number" and value >= 0 and value % 1 == 0 then value else 0
end

local function botsText(count: number): string
	if count <= 0 then
		return "none"
	end
	return if count == 1 then "1 bot" else `{count} bots`
end

local function refreshGate()
	local panel = shownGate
	if not panel then
		hud.setGate(nil)
		return
	end
	local rank = panel:GetAttribute("GateRank")
	local name = panel:GetAttribute("GateName")
	local required = panel:GetAttribute("GateMinPower")
	local power = localPlayer:GetAttribute("Power")
	local inParty = localPlayer:GetAttribute("PartyId") ~= nil
	-- P5-M5: the Gate's special rule right now (it can change while the card is shown).
	local rule = ruleOf(panel:GetAttribute("GateRule"))
	-- P6-M5: what else the Gate needs. Display only: the server checks again on entry.
	local minLevel = panel:GetAttribute("GateMinLevel")
	local minRank = panel:GetAttribute("GateMinRank")
	local needParts: { string } = {}
	local needsMet = true
	if type(minLevel) == "number" then
		table.insert(needParts, `level {minLevel}`)
		local level = localPlayer:GetAttribute("Level")
		if not (type(level) == "number" and level >= minLevel) then
			needsMet = false
		end
	end
	if isText(minRank) then
		local ranks: any = RankConfig.Hunter
		table.insert(needParts, RankRules.displayName(ranks, minRank :: string))
		local mine = RankRules.indexOf(ranks, localPlayer:GetAttribute("HunterRank"))
		local needed = RankRules.indexOf(ranks, minRank)
		if not (mine and needed and mine >= needed) then
			needsMet = false
		end
	end
	hud.setGate({
		Title = if isText(rank) then `{rank} Gate` else "Gate",
		Name = if isText(name) then name :: string else "",
		Required = if type(required) == "number" then required else 0,
		Power = if type(power) == "number" then power else nil,
		Bots = if inParty then "Bots: solo runs only" else `Bots: {botsText(botChoice())}`,
		Rule = if rule then ruleLine(rule) else nil,
		Needs = if #needParts > 0 then `Needs {table.concat(needParts, " and ")}` else nil,
		NeedsMet = needsMet,
	})
end

-- The Bots prompt shows this player's own choice (a local change; the server's text stays).
local function refreshBotsPrompts()
	local text = `Bots: {botsText(botChoice())}`
	for prompt in botsPrompts do
		if prompt.Parent then
			prompt.ActionText = text
		else
			botsPrompts[prompt] = nil
		end
	end
end

-- The lines of the rewards card, from the server's message (checked: a wrong shape shows
-- nothing rather than breaking the HUD).
local function rewardLines(payload: { [string]: unknown }): { string }
	local lines: { string } = {}
	-- P4-M5: a trial's promotion comes first.
	local promoted = payload.Promoted
	if isText(promoted) then
		table.insert(lines, `Promoted to {RankRules.displayName(RankConfig.Hunter :: any, promoted :: string)}!`)
	end
	local materials = payload.Materials
	if type(materials) == "table" then
		local counts = materials :: { [unknown]: unknown }
		for _, materialType in ItemConfig.MaterialOrder do
			local amount = counts[materialType]
			if type(amount) == "number" and amount > 0 then
				table.insert(lines, `{ItemConfig.Materials[materialType].DisplayName} x{math.floor(amount)}`)
			end
		end
	end
	local core = payload.Core
	if isText(core) then
		local def = CoreConfig.Cores[core :: string]
		table.insert(lines, `{if def then def.DisplayName else core :: string} (your first Monster Core!)`)
	end
	local item = payload.Item
	if isText(item) then
		local def = ItemConfig.Items[item :: string]
		table.insert(lines, if def then `{def.DisplayName} ({def.Rarity})` else item :: string)
	end
	if payload.BagFull == true then
		table.insert(lines, "Bag full: materials instead of an item")
	end
	-- P5-M5: the special rule added materials.
	local rule = ruleOf(payload.Rule)
	if rule then
		table.insert(lines, `{rule.DisplayName} bonus: materials +{math.floor(rule.MaterialBonus * 100 + 0.5)}%`)
	end
	-- P6-M5: the Class Trial's first clear.
	local class = payload.Class
	if isText(class) then
		table.insert(lines, `{ClassRules.displayName(ClassConfig.Classes :: any, class :: string)} class unlocked!`)
	end
	if #lines == 0 then
		table.insert(lines, "Nothing this time")
	end
	return lines
end

local function showRewards(payload: unknown)
	if type(payload) ~= "table" then
		return
	end
	hud.setRewards(rewardLines(payload :: { [string]: unknown }))
	local shownAt = os.clock()
	rewardShownAt = shownAt
	task.delay(REWARD_SECONDS, function()
		-- A newer message keeps its own time on screen.
		if rewardShownAt == shownAt then
			hud.setRewards(nil)
		end
	end)
end

local function onStateSync(kind: unknown, payload: unknown)
	if kind == "Dungeon" then
		local view = readRun(payload)
		if not view then
			return
		end
		run = view
		refreshRun()
		if not view.Active and view.Result then
			HudController:ShowNotice(RESULTS[view.Result] or "The run ended", NOTICE_SECONDS)
		end
	elseif kind == "DungeonNotice" then
		if type(payload) ~= "table" then
			return
		end
		local data = payload :: { [string]: unknown }
		local reason = data.Reason
		local power = if type(data.Power) == "number" then data.Power else 0
		local required = if type(data.Required) == "number" then data.Required else 0
		if reason == "LowPower" then
			HudController:ShowMessage(`Not enough Power: {power} / {required}`, NOTICE_SECONDS)
		elseif reason == "LowLevel" then
			-- P6-M5
			local level = if type(data.Level) == "number" then data.Level else 0
			HudController:ShowMessage(`This Gate needs level {required} (you are level {level})`, NOTICE_SECONDS)
		elseif reason == "LowRank" then
			local rank = if isText(data.Rank)
				then RankRules.displayName(RankConfig.Hunter :: any, data.Rank :: string)
				else "a higher Hunter rank"
			HudController:ShowMessage(`This Gate needs {rank} or higher`, NOTICE_SECONDS)
		elseif reason == "ReviveLowMana" then
			HudController:ShowMessage(`Not enough mana to revive: {power} / {required}`, NOTICE_SECONDS)
		elseif reason == "LeftBehind" then
			local detail = data.Detail
			local why = if detail == "LowPower"
				then `your Power is {power} / {required}`
				elseif type(detail) == "string" and LEFT_BEHIND[detail] then LEFT_BEHIND[detail]
				else "you could not come along"
			HudController:ShowNotice(`Your party entered without you: {why}`, NOTICE_SECONDS * 2)
		elseif reason == "BotChoice" then
			local count = if type(data.Count) == "number" then math.floor(data.Count) else 0
			local text = if count > 0 then `You will enter with {botsText(count)}` else "You will enter alone"
			HudController:ShowMessage(text, NOTICE_SECONDS)
		elseif reason == "PartyLeftBehind" then
			local count = if type(data.Count) == "number" then math.floor(data.Count) else 0
			if count > 0 then
				local who = if count == 1 then "1 teammate" else `{count} teammates`
				HudController:ShowNotice(`{who} could not come along`, NOTICE_SECONDS)
			end
		elseif type(reason) == "string" and MEMBER_NOTICES[reason] then
			local name = if isText(data.Name) then data.Name :: string else "A teammate"
			HudController:ShowNotice((string.gsub(MEMBER_NOTICES[reason], "{Name}", name)), NOTICE_SECONDS)
		elseif type(reason) == "string" and NOTICES[reason] then
			if EVENT_NOTICES[reason] then
				HudController:ShowNotice(NOTICES[reason], NOTICE_SECONDS)
			else
				HudController:ShowMessage(NOTICES[reason], NOTICE_SECONDS)
			end
		end
	elseif kind == "Rewards" then
		showRewards(payload)
	end
end

local function gatePanelOf(prompt: ProximityPrompt): BasePart?
	local parent = prompt.Parent
	if parent and parent:IsA("BasePart") and parent:GetAttribute("GateRank") ~= nil then
		return parent
	end
	return nil
end

local function refreshScale(camera: Camera)
	local viewport = camera.ViewportSize
	local small = math.min(viewport.X, viewport.Y) <= SMALL_SCREEN_MAX_AXIS
	hud.setScale(if small then SMALL_SCREEN_SCALE else 1)
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function DungeonController:Init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "DungeonHud"
	gui.ResetOnSpawn = false -- keep it after the character respawns
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 1
	screenGui = gui
	hud = DungeonHud.create(gui)
end

-- Runs once after every controller has finished Init(). Connect events and start loops here.
function DungeonController:Start()
	Remotes.get("PlayerStateSync").OnClientEvent:Connect(onStateSync)

	ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt)
		local panel = gatePanelOf(prompt)
		if panel then
			if prompt.Name == BOTS_PROMPT_NAME then
				botsPrompts[prompt] = true
				refreshBotsPrompts()
			end
			shownPrompts[prompt] = panel
			shownGate = panel
			-- P5-M5: the Gate's rule can change while its card is on screen.
			if not watchedPanels[panel] then
				watchedPanels[panel] = true
				panel:GetAttributeChangedSignal("GateRule"):Connect(function()
					if shownGate == panel then
						refreshGate()
					end
				end)
			end
			refreshGate()
		end
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt: ProximityPrompt)
		if not shownPrompts[prompt] then
			return
		end
		shownPrompts[prompt] = nil
		-- The card stays while any prompt of a Gate is still on screen.
		local still: BasePart? = nil
		for _, panel in shownPrompts do
			still = panel
			break
		end
		shownGate = still
		refreshGate()
	end)
	localPlayer:GetAttributeChangedSignal("Power"):Connect(refreshGate)
	localPlayer:GetAttributeChangedSignal("PartyId"):Connect(refreshGate)
	-- P6-M5: Gate needs.
	localPlayer:GetAttributeChangedSignal("Level"):Connect(refreshGate)
	localPlayer:GetAttributeChangedSignal("HunterRank"):Connect(refreshGate)
	localPlayer:GetAttributeChangedSignal("BotChoice"):Connect(function()
		refreshBotsPrompts()
		refreshGate()
	end)

	-- The timer only needs a few updates per second.
	task.spawn(function()
		while true do
			task.wait(TIMER_INTERVAL)
			if run and run.Active then
				refreshRun()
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

	screenGui.Parent = localPlayer:WaitForChild("PlayerGui")
end

return DungeonController
