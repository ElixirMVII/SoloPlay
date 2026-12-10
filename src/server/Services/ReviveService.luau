--!strict
--[[
	ReviveService (server)
	Roblox path: ServerScriptService.Services.ReviveService (ModuleScript)
	File:        src/server/Services/ReviveService.luau

	Downed and revive in a party run (GDD §9.1, §12; P3b-M3). Every decision is made here with
	Shared/Dungeon/ReviveRules and facts the server measures itself.

	  - Downed: an enemy hit that would bring a player to 0 HP in an active run with two or
	    more players, or (P3c-M3) with a bot companion still standing, downs them instead
	    (EnemyService asks through SetLethalHitHandler). A downed player has 1 HP, cannot move
	    or act, and enemies ignore them. Their "Downed" and "DownedUntil" (server time)
	    attributes tell every client. Truly alone, HP 0 still fails the run, as in Phase 3a.
	  - Revive: a ProximityPrompt on the downed character (ServerModules/RevivePrompt, which
	    measures the hold on the server). The server checks when the hold starts
	    (ReviveRules.checkStart) and again when it completes (checkFinish): a client that
	    fires Triggered without holding is refused. The reviver pays DungeonConfig.Revive
	    ManaCostFraction of their max mana only on success; the revived player gets
	    HealthFraction of their max HP.
	  - Bots (P3c-M3): a bot companion revives its player by the same checks with its own
	    mana (BotService), then calls the handler this service gives it.
	  - Bleed-out: after BleedOutSeconds a downed player is defeated and leaves the run
	    (DungeonService treats it like any other defeat; the others go on).
	  - Everyone down: when every player still in a run is down and no bot is standing, the
	    run fails (DungeonService:FailRun) and the downed players are defeated, as in a solo
	    failure. BotService.TeamChanged says when a bot went down or out.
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
local RevivePrompt = require(ServerScriptService.ServerModules.RevivePrompt)
local BotService = require(script.Parent.BotService)
local DungeonService = require(script.Parent.DungeonService)
local EnemyService = require(script.Parent.EnemyService)
local MovementService = require(script.Parent.MovementService)

type Downed = {
	Player: Player,
	Humanoid: Humanoid,
	SessionId: string,
	Prompt: RevivePrompt.Handle,
	Marker: BillboardGui,
	Token: number,
	WalkSpeed: number,
	JumpPower: number,
	JumpHeight: number,
}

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

-- Takes the downed state away (revived, bled out or out of the run). Does not change HP.
local function standUp(entry: Downed)
	if downed[entry.Player] ~= entry then
		return
	end
	downed[entry.Player] = nil
	entry.Prompt.Destroy()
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

-- Revives a downed player with part of their HP. `reviver` is the player who revived them,
-- `botName` the bot that did (P3c-M3); both nil for a free revive.
local function revive(entry: Downed, reviver: Player?, botName: string?)
	local player = entry.Player
	standUp(entry)
	local humanoid = entry.Humanoid
	if humanoid.Parent and humanoid.Health > 0 then
		humanoid.Health = math.max(humanoid.Health, ReviveRules.reviveHealth(humanoid.MaxHealth, REVIVE.HealthFraction))
	end
	if botName then
		print(`[VOIDRA][Revive] Bot {botName} revived {player.Name} in {entry.SessionId}`)
		notice(player, "BotRevivedYou", { Name = botName })
	elseif reviver then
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

-- Fails the run if every player still in it is down and no bot is standing. Returns true if
-- it did.
local function failIfEveryoneDown(sessionId: string): boolean
	local players = DungeonService:GetRunPlayers(sessionId)
	local flags = {}
	for _, player in players do
		table.insert(flags, downed[player] ~= nil)
	end
	if not ReviveRules.everyoneDown(flags, BotService:CountStanding(sessionId)) then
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

local function measure(entry: Downed, reviver: Player, held: number?, other: boolean): ReviveRules.ReviveFacts
	local reviverHumanoid, reviverRoot = livingParts(reviver)
	local _, targetRoot = livingParts(entry.Player)
	-- P7-M2: a reviver moved too far since the last movement check (a teleport cheat) is
	-- pulled back first, and counts as too far away.
	local trusted = MovementService:CheckNow(reviver)
	local distance = if trusted
			and reviverRoot
			and targetRoot
		then (reviverRoot.Position - targetRoot.Position).Magnitude
		else math.huge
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

local function allow(reviver: Player): boolean
	if limiter:allow(reviver) then
		return true
	end
	logRefusal(reviver, "RateLimited")
	return false
end

local function onHoldBegan(entry: Downed, reviver: Player, other: boolean): boolean
	local facts = measure(entry, reviver, nil, other)
	local ok, problem = ReviveRules.checkStart(facts, LIMITS)
	if not ok then
		refuse(reviver, problem or "NotStarted", facts)
		return false
	end
	return true
end

local function onHoldFinished(entry: Downed, reviver: Player, held: number?)
	local facts = measure(entry, reviver, held, false)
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
	local entry: Downed
	entry = {
		Player = player,
		Humanoid = humanoid,
		SessionId = sessionId,
		Prompt = RevivePrompt.create(root, player.DisplayName, {
			Allow = allow,
			Start = function(reviver: Player, other: boolean): boolean
				return onHoldBegan(entry, reviver, other)
			end,
			Finish = function(reviver: Player, held: number?)
				onHoldFinished(entry, reviver, held)
			end,
		}),
		Marker = makeMarker(character),
		Token = nextToken,
		WalkSpeed = humanoid.WalkSpeed,
		JumpPower = humanoid.JumpPower,
		JumpHeight = humanoid.JumpHeight,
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
		BotsStanding = if run then BotService:CountStanding(run.Id) else 0,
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
		other.Prompt.Forget(player)
	end
	-- The players still in that run may all be down now.
	failIfEveryoneDown(sessionId)
end

-- A bot companion finished reviving its player (BotService checked the hold and the bot's
-- mana with ReviveRules). True if the player was downed in that run and is now back up.
local function reviveByBot(player: Player, sessionId: string, botName: string): boolean
	local entry = downed[player]
	if not entry or entry.SessionId ~= sessionId or runIdOf(player) ~= sessionId then
		return false
	end
	revive(entry, nil, botName)
	return true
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
	BotService:SetReviveHandler(reviveByBot)
	BotService.TeamChanged:Connect(function(sessionId: string)
		failIfEveryoneDown(sessionId)
	end)
	DungeonService.PlayerLeftRun:Connect(onPlayerLeftRun)
	DungeonService.RunCleared:Connect(onRunCleared)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
end

-- True if the player is downed (for other services and the Command Bar).
function ReviveService:IsDowned(player: Player): boolean
	return downed[player] ~= nil
end

return ReviveService
