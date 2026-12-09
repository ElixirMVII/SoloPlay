--!strict
--[[
	CombatService (server)
	Roblox path: ServerScriptService.Services.CombatService (ModuleScript)
	File:        src/server/Services/CombatService.luau

	Receives CombatAction requests and decides everything on the server (GDD §7.5, §14.6):
	  CombatAction:FireServer(actionName, targetId?)
	The client only says what it wants to do. It never sends damage, hits, or positions.

	Every request goes through these checks, in order; the first failure refuses it, logs the
	reason (at most once per second per player and reason), and deals no damage:
	  1. rate limit              RateLimited
	  2. argument count          BadArgCount     (1 or 2 values; an extra "damage" value fails)
	  3. action name             BadAction / UnknownAction
	  4. target id type          BadTargetId     (nil or a short string; numbers, NaN, tables fail)
	  5. character alive         NoCharacter / Dead / Downed
	     not in a safe zone      SafeZone        (P4-M1; BasicAttack and Skill1 only)
	  6. action rules
	       BasicAttack: TooSoon, then the target checks
	                    (UnknownTarget, TargetDead, WrongContext, TargetOutOfRange)
	       Dodge:       UnexpectedTarget, OnCooldown
	       Skill1:      UnexpectedTarget, OnCooldown, NotEnoughMana
	Then the server finds hits itself (HitQuery) and EnemyService applies the damage.

	Actions:
	  BasicAttack (M3)  3-hit sword combo in front of the player.
	  Dodge (M6)        the dash is client movement; the server opens the invulnerability window
	                    (i-frames, PlayerCombatState), sets the cooldown, and ends the combo.
	  Skill1 (M6)       Spin Slash: costs mana, has a cooldown, hits everything around the player.
	Mana and cooldowns are server-owned. Clients see them as player attributes:
	  Mana, MaxMana, DodgeReadyAt, Skill1ReadyAt (ReadyAt = workspace:GetServerTimeNow() time).
	Attributes (P2-M3, set by ProgressionService): STR raises sword damage, INT skill damage,
	AGI shortens the dodge cooldown (Shared.Progression.AttributeRules).
	Equipment (P2-M4, set by InventoryService): the weapon's Attack is added to each sword hit
	before the STR bonus: (base + Attack) × (1 + STR bonus).
	The player's context is the "ContextId" player attribute (GDD §14.5): attacks only find and
	accept enemies in the same context.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local ComboRules = require(ReplicatedStorage.Shared.Combat.ComboRules)
local AttributeRules = require(ReplicatedStorage.Shared.Progression.AttributeRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Validate = require(ReplicatedStorage.Shared.Util.Validate)
local HitQuery = require(ServerScriptService.ServerModules.HitQuery)
local PlayerCombatState = require(ServerScriptService.ServerModules.PlayerCombatState)
local RateLimiter = require(ServerScriptService.ServerModules.RateLimiter)
local TargetValidator = require(ServerScriptService.ServerModules.TargetValidator)
local EnemyService = require(script.Parent.EnemyService)
local WorldService = require(script.Parent.WorldService)

local MAX_ACTION_NAME_LENGTH = 32
local MAX_TARGET_ID_LENGTH = 16
local LOG_INTERVAL_SECONDS = 1

type PlayerState = {
	combo: ComboRules.State,
	-- When each action with a cooldown may be used again (os.clock time).
	readyAt: { [string]: number },
	-- Rejection logging: last log time and how many were not logged since, per reason.
	lastLog: { [string]: number },
	suppressed: { [string]: number },
}

local combatAction: RemoteEvent
local combatFeedback: RemoteEvent
local limiter = RateLimiter.new(CombatConfig.RateLimit.Burst, CombatConfig.RateLimit.RefillPerSecond)
local attributeConfig: AttributeRules.Config = ProgressionConfig.Attributes :: any
local playerStates: { [Player]: PlayerState } = {}
local manaTimer = 0

local CombatService = {}

local function getState(player: Player): PlayerState
	local state = playerStates[player]
	if not state then
		state = { combo = ComboRules.newState(), readyAt = {}, lastLog = {}, suppressed = {} }
		playerStates[player] = state
	end
	return state
end

-- Logs a refused request and tells the client why. Limited to once per second per player and
-- reason, so a spamming client cannot flood the log or the network.
local function reject(player: Player, reason: string, detail: string?)
	local state = getState(player)
	local now = os.clock()
	local last = state.lastLog[reason]
	if last and now - last < LOG_INTERVAL_SECONDS then
		state.suppressed[reason] = (state.suppressed[reason] or 0) + 1
		return
	end
	local skipped = state.suppressed[reason] or 0
	state.lastLog[reason] = now
	state.suppressed[reason] = 0

	local extra = if skipped > 0 then string.format(" (+%d more not shown)", skipped) else ""
	warn(string.format("[VOIDRA][Combat] Rejected %s: %s%s%s", player.Name, reason, detail or "", extra))
	combatFeedback:FireClient(player, "Rejected", { Reason = reason })
end

-- The player's character root, if the character exists and is alive.
local function getLivingRoot(player: Player): (BasePart?, string?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		return nil, "NoCharacter"
	end
	if humanoid.Health <= 0 then
		return nil, "Dead"
	end
	return root, nil
end

local function contextOf(player: Player): string
	return PlayerCombatState.getContext(player, CombatConfig.DefaultContextId)
end

local function basicAttack(player: Player, root: BasePart, targetId: string?)
	local config = CombatConfig.BasicAttack
	local state = getState(player)
	local now = os.clock()

	local allowed, result = ComboRules.tryAttack(state.combo, now, config.Combo, CombatConfig.CadenceToleranceSeconds)
	if not allowed then
		reject(player, result :: string)
		return
	end
	local newCombo = result :: ComboRules.State

	local contextId = contextOf(player)
	local rootPosition = root.Position

	-- Face the attack: towards the aim target if one was sent and is valid, else where the
	-- character faces. Only the horizontal direction is used.
	local direction = root.CFrame.LookVector
	if targetId ~= nil then
		local target, reason =
			TargetValidator.check(targetId, contextId, rootPosition, config.AimRange + CombatConfig.RangeToleranceStuds)
		if not target then
			reject(player, reason or "BadTarget", string.format(" target=%q", targetId))
			return
		end
		direction = target.Model:GetPivot().Position - rootPosition
	end
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	end
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(0, 0, -1)
	end
	flat = flat.Unit

	-- Accepted: remember this hit for the combo timing.
	state.combo = newCombo
	local step = newCombo.Step
	local base = config.Damage[step] + PlayerCombatState.getAttributePoints(player, "Attack")
	local damage =
		AttributeRules.swordDamage(base, PlayerCombatState.getAttributePoints(player, "STR"), attributeConfig)

	local boxCFrame = CFrame.lookAt(rootPosition, rootPosition + flat) * CFrame.new(0, 0, -config.HitboxForwardOffset)
	local hits = {}
	for _, target in HitQuery.box(boxCFrame, config.HitboxSize, contextId) do
		local dealt = EnemyService:ApplyDamage(target, damage, player)
		if dealt > 0 then
			table.insert(hits, { TargetId = target.Id, Model = target.Model, Damage = dealt })
		end
	end

	combatFeedback:FireClient(player, "AttackResult", { Action = "BasicAttack", Step = step, Hits = hits })
end

-- True if `action` is off cooldown (with a small network tolerance).
local function isReady(state: PlayerState, action: string, now: number): boolean
	local readyAt = state.readyAt[action]
	return readyAt == nil or now >= readyAt - CombatConfig.CooldownToleranceSeconds
end

-- Starts a cooldown and tells clients when it ends (in shared server time).
local function startCooldown(player: Player, state: PlayerState, action: string, seconds: number, now: number)
	state.readyAt[action] = now + seconds
	player:SetAttribute(action .. "ReadyAt", workspace:GetServerTimeNow() + seconds)
end

local function dodge(player: Player, targetId: string?)
	if targetId ~= nil then
		reject(player, "UnexpectedTarget", " action=Dodge")
		return
	end
	local config = CombatConfig.Dodge
	local state = getState(player)
	local now = os.clock()
	if not isReady(state, "Dodge", now) then
		reject(player, "OnCooldown", " action=Dodge")
		return
	end

	-- Invulnerable from now, plus a little for the player's network delay (capped).
	local allowance = math.clamp(player:GetNetworkPing(), 0, config.MaxPingAllowanceSeconds)
	PlayerCombatState.setInvulnerableUntil(player, now + config.IFrameSeconds + allowance)
	local agi = PlayerCombatState.getAttributePoints(player, "AGI")
	startCooldown(
		player,
		state,
		"Dodge",
		AttributeRules.dodgeCooldown(config.CooldownSeconds, agi, attributeConfig),
		now
	)
	-- A dodge cancels the attack recovery: the next attack starts a new combo (GDD §26).
	state.combo = ComboRules.newState()
end

local function spinSlash(player: Player, root: BasePart, targetId: string?)
	if targetId ~= nil then
		reject(player, "UnexpectedTarget", " action=Skill1")
		return
	end
	local config = CombatConfig.Skill1
	local state = getState(player)
	local now = os.clock()
	if not isReady(state, "Skill1", now) then
		reject(player, "OnCooldown", " action=Skill1")
		return
	end
	local mana = PlayerCombatState.getMana(player)
	if mana < config.ManaCost then
		reject(player, "NotEnoughMana", string.format(" mana=%d", math.floor(mana)))
		return
	end

	PlayerCombatState.setMana(player, mana - config.ManaCost)
	startCooldown(player, state, "Skill1", config.CooldownSeconds, now)

	local damage =
		AttributeRules.skillDamage(config.Damage, PlayerCombatState.getAttributePoints(player, "INT"), attributeConfig)
	local hits = {}
	for _, target in HitQuery.radius(root.Position, config.Radius, contextOf(player)) do
		local dealt = EnemyService:ApplyDamage(target, damage, player)
		if dealt > 0 then
			table.insert(hits, { TargetId = target.Id, Model = target.Model, Damage = dealt })
		end
	end
	combatFeedback:FireClient(player, "AttackResult", { Action = "Skill1", Step = 0, Hits = hits })
end

local function setUpPlayer(player: Player)
	PlayerCombatState.setContext(player, CombatConfig.DefaultContextId)
	-- ProgressionService may already have set MaxMana from the player's level (P2-M2).
	if player:GetAttribute("MaxMana") == nil then
		player:SetAttribute("MaxMana", CombatConfig.Mana.Max)
	end
	if player:GetAttribute("Mana") == nil then
		player:SetAttribute("Mana", PlayerCombatState.getMaxMana(player))
	end
	player:SetAttribute("DodgeReadyAt", 0)
	player:SetAttribute("Skill1ReadyAt", 0)
end

-- Mana comes back over time, a few updates per second.
local function regenerateMana(deltaTime: number)
	manaTimer += deltaTime
	local interval = 1 / CombatConfig.Mana.UpdateRate
	if manaTimer < interval then
		return
	end
	local elapsed = manaTimer
	manaTimer = 0
	for _, player in Players:GetPlayers() do
		local mana = PlayerCombatState.getMana(player)
		if mana < PlayerCombatState.getMaxMana(player) then
			PlayerCombatState.setMana(player, mana + CombatConfig.Mana.RegenPerSecond * elapsed)
		end
	end
end

local function onCombatAction(player: Player, ...: unknown)
	-- 1. Rate limit, before any other work.
	if not limiter:allow(player) then
		reject(player, "RateLimited")
		return
	end

	-- 2. Exactly (actionName) or (actionName, targetId). Anything else is a modified client.
	local count = select("#", ...)
	if not Validate.argCountInRange(count, 1, 2) then
		reject(player, "BadArgCount", string.format(" count=%d", count))
		return
	end
	local actionName, targetId = ...

	-- 3. A known action name.
	if not Validate.isShortString(actionName, MAX_ACTION_NAME_LENGTH) then
		reject(player, "BadAction", " type=" .. typeof(actionName))
		return
	end
	if not Validate.isOneOf(actionName, CombatConfig.ServerActions, MAX_ACTION_NAME_LENGTH) then
		reject(player, "UnknownAction", string.format(" action=%q", actionName :: string))
		return
	end

	-- 4. Target id: nil, or a short string. Numbers (including NaN and infinity) are refused.
	if targetId ~= nil and not Validate.isShortString(targetId, MAX_TARGET_ID_LENGTH) then
		reject(player, "BadTargetId", " type=" .. typeof(targetId))
		return
	end

	-- 5. The character exists and is alive (server values only).
	local root, reason = getLivingRoot(player)
	if not root then
		reject(player, reason or "NoCharacter")
		return
	end
	-- A downed player cannot act (P3b-M3).
	if PlayerCombatState.isDowned(player) then
		reject(player, "Downed")
		return
	end

	-- Nobody fights in a safe zone (P4-M1, the Hunter Hub). Dodging is still allowed.
	if actionName ~= "Dodge" and WorldService:IsSafePosition(root.Position) then
		reject(player, "SafeZone", string.format(" action=%q", actionName :: string))
		return
	end

	-- 6. The action itself.
	if actionName == "BasicAttack" then
		basicAttack(player, root, targetId :: string?)
	elseif actionName == "Dodge" then
		dodge(player, targetId :: string?)
	elseif actionName == "Skill1" then
		spinSlash(player, root, targetId :: string?)
	else
		reject(player, "NotImplemented", string.format(" action=%q", actionName :: string))
	end
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function CombatService:Init()
	combatAction = Remotes.get("CombatAction")
	combatFeedback = Remotes.get("CombatFeedback")
end

-- Runs once after every service has finished Init(). Connect events and start loops here.
function CombatService:Start()
	combatAction.OnServerEvent:Connect(onCombatAction)
	Players.PlayerAdded:Connect(setUpPlayer)
	for _, player in Players:GetPlayers() do
		setUpPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		playerStates[player] = nil
		limiter:forget(player)
		PlayerCombatState.forget(player)
	end)
	RunService.Heartbeat:Connect(regenerateMana)
end

return CombatService
