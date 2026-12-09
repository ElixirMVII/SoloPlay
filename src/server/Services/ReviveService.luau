--!strict
--[[
	ReviveService (server)
	Roblox path: ServerScriptService.Services.ReviveService (ModuleScript)
	File:        src/server/Services/ReviveService.luau

	Downed and revive in a party run (GDD §9.1, §12; P3b-M3). Every decision is made here with
	Shared/Dungeon/ReviveRules and facts the server measures itself.

	  - Downed: an enemy hit that would bring a player to 0 HP in an active run with two or
	    more players downs them instead (EnemyService asks through SetLethalHitHandler). A
	    downed player has 1 HP, cannot move or act, and enemies ignore them. Their "Downed"
	    and "DownedUntil" (server time) attributes tell every client. Alone, HP 0 still fails
	    the run, as in Phase 3a.
	  - Revive: a ProximityPrompt on the downed character. Roblox tells the server who holds
	    it (PromptButtonHoldBegan / PromptButtonHoldEnded / Triggered), so no custom remote is
	    needed. The server checks when the hold starts (ReviveRules.checkStart) and again when
	    it completes (checkFinish), measuring the hold time itself: a client that fires
	    Triggered without holding is refused. The reviver pays DungeonConfig.Revive
	    ManaCostFraction of their max mana only on success; the revived player gets
	    HealthFraction of their max HP.
	  - Bleed-out: after BleedOutSeconds a downed player is defeated and leaves the run
	    (DungeonService treats it like any other defeat; the others go on).
	  - Everyone down: when every player still in a run is down, the run fails
	    (DungeonService:FailRun) and the downed players are defeated, as in a solo failure.
	  - A cleared run stands every downed player back up for free.
	  - Messages go to players as PlayerStateSync("DungeonNotice", { Reason, Name, ... }).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local DungeonConfig = require(ReplicatedStorage.Shared.Config.DungeonConfig)
local ReviveRules = require(ReplicatedStorage.Shared.Dungeon.ReviveRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local PlayerCombatState = require(ServerScriptService.ServerModules.PlayerCombatState)
local RateLimiter = require(ServerScriptService.ServerModules.RateLimiter)
local DungeonService = require(script.Parent.DungeonService)
local EnemyService = require(script.Parent.EnemyService)

type Hold = {
	Reviver: Player,
	StartedAt: number, -- os.clock()
	EndedAt: number?, -- set when the button is released
}

type Downed = {
	Player: Player,
	Humanoid: Humanoid,
	SessionId: string,
	Prompt: ProximityPrompt,
	Marker: BillboardGui,
	Token: number,
	WalkSpeed: number,
	JumpPower: number,
	JumpHeight: number,
	Hold: Hold?,
	Connections: { RBXScriptConnection },
}

local PROMPT_NAME = "RevivePrompt"
-- A released hold still counts for a Triggered that arrives this soon after (the two events
-- can arrive in either order when the hold completes).
local HOLD_GRACE_SECONDS = 1
local LOG_INTERVAL_SECONDS = 1

local REVIVE = DungeonConfig.Revive
local LIMITS: ReviveRules.Limits = {
	MaxDistance = REVIVE.Distance + REVIVE.DistanceSlack,
	HoldSeconds = REVIVE.HoldSeconds,
	HoldSlackSeconds = REVIVE.HoldSlackSeconds,
}

-- Problems the reviver is told about; the others are only logged.
local TOLD: { [string]: string } = {
	LowMana = "ReviveLowMana",
	Busy = "ReviveBusy",
	TooFar = "ReviveTooFar",
}

local stateSync: RemoteEvent
local downed: { [Player]: Downed } = {}
local nextToken = 0
local limiter = RateLimiter.new(6, 3)
local lastLogAt: { [string]: number } = {}

local ReviveService = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function notice(player: Player, reason: string, extra: { [string]: any }?)
	if player.Parent ~= Players then
		return
	end
	local data: { [string]: any } = { Reason = reason, Power = 0, Required = 0 }
	if extra then
		for key, value in extra do
			data[key] = value
		end
	end
	stateSync:FireClient(player, "DungeonNotice", data)
end

local function logRefusal(player: Player, reason: string, detail: string?)
	local key = `{player.UserId}:{reason}`
	local clock = os.clock()
	if (lastLogAt[key] or -math.huge) + LOG_INTERVAL_SECONDS <= clock then
		lastLogAt[key] = clock
		print(`[VOIDRA][Revive] Refused {player.Name}: {reason}{detail or ""}`)
	end
end

local function keyCode(name: string): Enum.KeyCode
	local ok, value = pcall(function()
		return (Enum.KeyCode :: any)[name]
	end)
	return if ok and typeof(value) == "EnumItem" then value :: Enum.KeyCode else Enum.KeyCode.F
end

-- The player's living character parts (alive means HP above 0; a downed player has 1).
local function livingParts(player: Player): (Humanoid?, BasePart?)
	if player.Parent ~= Players then
		return nil, nil
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return humanoid, root
	end
	return nil, nil
end

local function runIdOf(player: Player): string?
	local run = DungeonService:GetRun(player)
	return if run then run.Id else nil
end

local function makeMarker(character: Model): BillboardGui
	local marker = Instance.new("BillboardGui")
	marker.Name = "DownedMarker"
	marker.Size = UDim2.fromOffset(120, 28)
	marker.StudsOffset = Vector3.new(0, 3.5, 0)
	marker.AlwaysOnTop = true
	marker.MaxDistance = 80
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.BuilderSansBold
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 90, 90)
	label.TextStrokeTransparency = 0.4
	label.Text = "DOWNED"
	label.Parent = marker
	marker.Adornee = character:FindFirstChild("Head") or character.PrimaryPart
	marker.Parent = character
	return marker
end

local function makePrompt(player: Player, root: BasePart): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = PROMPT_NAME
	prompt.ActionText = "Revive"
	prompt.ObjectText = player.DisplayName
	prompt.HoldDuration = REVIVE.HoldSeconds
	prompt.MaxActivationDistance = REVIVE.Distance
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = keyCode(DungeonConfig.Gate.KeyboardKey)
	prompt.GamepadKeyCode = keyCode(DungeonConfig.Gate.GamepadKey)
	prompt.Parent = root
	return prompt
end

-- Takes the downed state away (revived, bled out or out of the run). Does not change HP.
local function standUp(entry: Downed)
	if downed[entry.Player] ~= entry then
		return
	end
	downed[entry.Player] = nil
	for _, connection in entry.Connections do
		connection:Disconnect()
	end
	entry.Prompt:Destroy()
	entry.Marker:Destroy()
	local humanoid = entry.Humanoid
	if humanoid.Parent then
		humanoid.WalkSpeed = entry.WalkSpeed
		humanoid.JumpPower = entry.JumpPower
		humanoid.JumpHeight = entry.JumpHeight
	end
	PlayerCombatState.setDowned(entry.Player, false)
	if entry.Player:GetAttribute("DownedUntil") ~= nil then
		entry.Player:SetAttribute("DownedUntil", nil)
	end
end

-- Revives a downed player with part of their HP. `reviver` is nil for a free revive.
local function revive(entry: Downed, reviver: Player?)
	local player = entry.Player
	standUp(entry)
	local humanoid = entry.Humanoid
	if humanoid.Parent and humanoid.Health > 0 then
		humanoid.Health = math.max(humanoid.Health, ReviveRules.reviveHealth(humanoid.MaxHealth, REVIVE.HealthFraction))
	end
	if reviver then
		print(`[VOIDRA][Revive] {reviver.Name} revived {player.Name} in {entry.SessionId}`)
		notice(player, "Revived", { Name = reviver.DisplayName })
		notice(reviver, "YouRevived", { Name = player.DisplayName })
		for _, other in DungeonService:GetRunPlayers(entry.SessionId) do
			if other ~= player and other ~= reviver then
				notice(other, "MemberRevived", { Name = player.DisplayName })
			end
		end
	else
		print(`[VOIDRA][Revive] {player.Name} stood up (run cleared)`)
		notice(player, "ClearedRevived")
	end
end

-- Fails the run if every player still in it is down. Returns true if it did.
local function failIfEveryoneDown(sessionId: string): boolean
	local players = DungeonService:GetRunPlayers(sessionId)
	local flags = {}
	for _, player in players do
		table.insert(flags, downed[player] ~= nil)
	end
	if not ReviveRules.everyoneDown(flags) then
		return false
	end
	print(`[VOIDRA][Revive] Everyone is down in {sessionId}; the run fails`)
	-- DungeonService fires PlayerLeftRun for each player; onPlayerLeftRun defeats the
	-- downed ones.
	DungeonService:FailRun(sessionId)
	return true
end

local function bleedOut(entry: Downed)
	local player = entry.Player
	print(`[VOIDRA][Revive] {player.Name} bled out in {entry.SessionId}`)
	standUp(entry)
	-- Defeated: DungeonService takes them out of the run and the others go on.
	if entry.Humanoid.Parent then
		entry.Humanoid.Health = 0
	end
end

local function measure(entry: Downed, reviver: Player, held: number?): ReviveRules.ReviveFacts
	local reviverHumanoid, reviverRoot = livingParts(reviver)
	local _, targetRoot = livingParts(entry.Player)
	local distance = if reviverRoot and targetRoot
		then (reviverRoot.Position - targetRoot.Position).Magnitude
		else math.huge
	local hold = entry.Hold
	local other = hold ~= nil
		and hold.Reviver ~= reviver
		and hold.EndedAt == nil
		and os.clock() - hold.StartedAt < REVIVE.HoldSeconds + HOLD_GRACE_SECONDS
	return {
		Self = reviver == entry.Player,
		TargetDowned = downed[entry.Player] == entry,
		SameRun = runIdOf(reviver) == entry.SessionId and runIdOf(entry.Player) == entry.SessionId,
		ReviverAlive = reviverHumanoid ~= nil,
		ReviverDowned = PlayerCombatState.isDowned(reviver),
		Distance = distance,
		Mana = PlayerCombatState.getMana(reviver),
		Cost = ReviveRules.reviveCost(PlayerCombatState.getMaxMana(reviver), REVIVE.ManaCostFraction),
		OtherReviver = other,
		HeldSeconds = held,
	}
end

local function refuse(reviver: Player, problem: ReviveRules.Problem, facts: ReviveRules.ReviveFacts)
	logRefusal(
		reviver,
		problem,
		if problem == "LowMana" then ` mana={math.floor(facts.Mana)} need={facts.Cost}` else nil
	)
	local told = TOLD[problem]
	if told then
		notice(reviver, told, { Power = math.floor(facts.Mana), Required = facts.Cost })
	end
end

local function onHoldBegan(entry: Downed, reviver: Player)
	if not limiter:allow(reviver) then
		logRefusal(reviver, "RateLimited")
		return
	end
	local facts = measure(entry, reviver, nil)
	local ok, problem = ReviveRules.checkStart(facts, LIMITS)
	if not ok then
		refuse(reviver, problem or "NotStarted", facts)
		return
	end
	entry.Hold = { Reviver = reviver, StartedAt = os.clock(), EndedAt = nil }
end

local function onHoldEnded(entry: Downed, reviver: Player)
	local hold = entry.Hold
	if hold and hold.Reviver == reviver and hold.EndedAt == nil then
		hold.EndedAt = os.clock()
	end
end

local function onTriggered(entry: Downed, reviver: Player)
	if not limiter:allow(reviver) then
		logRefusal(reviver, "RateLimited")
		return
	end
	-- How long this reviver held, as the server saw it.
	local hold = entry.Hold
	local held: number? = nil
	if hold and hold.Reviver == reviver then
		local clock = os.clock()
		local endedAt = hold.EndedAt
		if endedAt == nil then
			held = clock - hold.StartedAt
		elseif clock - endedAt <= HOLD_GRACE_SECONDS then
			held = endedAt - hold.StartedAt
		end
		entry.Hold = nil
	end
	local facts = measure(entry, reviver, held)
	local ok, problem = ReviveRules.checkFinish(facts, LIMITS)
	if not ok then
		refuse(reviver, problem or "NotStarted", facts)
		return
	end
	-- Checked again just now; paid only on success.
	PlayerCombatState.setMana(reviver, facts.Mana - facts.Cost)
	revive(entry, reviver)
end

local function goDown(player: Player, humanoid: Humanoid, sessionId: string)
	local character = player.Character :: Model
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart
	nextToken += 1
	local entry: Downed = {
		Player = player,
		Humanoid = humanoid,
		SessionId = sessionId,
		Prompt = makePrompt(player, root),
		Marker = makeMarker(character),
		Token = nextToken,
		WalkSpeed = humanoid.WalkSpeed,
		JumpPower = humanoid.JumpPower,
		JumpHeight = humanoid.JumpHeight,
		Hold = nil,
		Connections = {},
	}
	downed[player] = entry
	humanoid.Health = 1
	-- Movement is the client's, so a changed client could still crawl; it cannot act, and
	-- every revive check uses the server's positions.
	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0
	humanoid.JumpHeight = 0
	PlayerCombatState.setDowned(player, true)
	player:SetAttribute("DownedUntil", now() + REVIVE.BleedOutSeconds)

	local prompt = entry.Prompt
	table.insert(
		entry.Connections,
		prompt.PromptButtonHoldBegan:Connect(function(who: Player)
			onHoldBegan(entry, who)
		end)
	)
	table.insert(
		entry.Connections,
		prompt.PromptButtonHoldEnded:Connect(function(who: Player)
			onHoldEnded(entry, who)
		end)
	)
	table.insert(
		entry.Connections,
		prompt.Triggered:Connect(function(who: Player)
			onTriggered(entry, who)
		end)
	)
	local token = entry.Token
	task.delay(REVIVE.BleedOutSeconds, function()
		if downed[player] == entry and entry.Token == token then
			bleedOut(entry)
		end
	end)

	print(`[VOIDRA][Revive] {player.Name} is down in {sessionId}`)
	for _, other in DungeonService:GetRunPlayers(sessionId) do
		if other ~= player then
			notice(other, "MemberDown", { Name = player.DisplayName })
		end
	end
	failIfEveryoneDown(sessionId)
end

-- EnemyService asks this before a hit would bring `player` to 0 HP. True means the player
-- was downed instead and the hit does nothing more.
local function onLethalHit(player: Player, humanoid: Humanoid): boolean
	if downed[player] then
		return true
	end
	local run = DungeonService:GetRun(player)
	local players = if run then DungeonService:GetRunPlayers(run.Id) else {}
	local canDown = ReviveRules.canBeDowned({
		InRun = run ~= nil,
		RunActive = run ~= nil and run.State == "Active",
		PlayersInRun = #players,
	})
	local _, root = livingParts(player)
	if not canDown or not run or not root or player:GetAttribute("ContextId") ~= run.Id then
		return false
	end
	goDown(player, humanoid, run.Id)
	return true
end

local function onPlayerLeftRun(player: Player, sessionId: string, outcome: string)
	local entry = downed[player]
	if entry then
		standUp(entry)
		local humanoid = entry.Humanoid
		if player.Parent == Players and humanoid.Parent and humanoid.Health > 0 then
			if outcome == "Failed" then
				-- The run failed with them down: defeated, as in a solo failure.
				humanoid.Health = 0
			else
				humanoid.Health =
					math.max(humanoid.Health, ReviveRules.reviveHealth(humanoid.MaxHealth, REVIVE.HealthFraction))
			end
		end
	end
	-- Holds this player had started on others end with them.
	for _, other in downed do
		local hold = other.Hold
		if hold and hold.Reviver == player then
			other.Hold = nil
		end
	end
	-- The players still in that run may all be down now.
	failIfEveryoneDown(sessionId)
end

local function onRunCleared(_sessionId: string, _runId: string, _dungeonId: string, players: { Player })
	for _, player in players do
		local entry = downed[player]
		if entry then
			revive(entry, nil)
		end
	end
end

local function onPlayerRemoving(player: Player)
	local entry = downed[player]
	if entry then
		standUp(entry)
	end
	limiter:forget(player)
	local prefix = `{player.UserId}:`
	for key in lastLogAt do
		if string.sub(key, 1, #prefix) == prefix then
			lastLogAt[key] = nil
		end
	end
end

-- Runs once at startup, before any Start(). Must not yield.
function ReviveService:Init()
	stateSync = Remotes.get("PlayerStateSync")
end

-- Runs once after every service has finished Init().
function ReviveService:Start()
	EnemyService:SetLethalHitHandler(onLethalHit)
	DungeonService.PlayerLeftRun:Connect(onPlayerLeftRun)
	DungeonService.RunCleared:Connect(onRunCleared)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
end

-- True if the player is downed (for other services and the Command Bar).
function ReviveService:IsDowned(player: Player): boolean
	return downed[player] ~= nil
end

return ReviveService
