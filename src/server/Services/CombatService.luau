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
	     where it really is      PulledBack      (P7-M2; not for Dodge: MovementService:CheckNow
	                                              pulls back a character moved too far since the
	                                              last movement check, so a teleport cannot
	                                              reach an enemy for one hit)
	  6. action rules
	       BasicAttack: TooSoon, then the target checks
	                    (UnknownTarget, TargetDead, WrongContext, TargetOutOfRange)
	       Dodge:       UnexpectedTarget, OnCooldown
	       Skill1:      UnexpectedTarget, OnCooldown, NotEnoughMana
	       Skill2:      NoSkill (the class has no Skill 2), OnCooldown, NotEnoughMana, then the
	                    target checks if a target was sent (P6-M4)
	Then the server finds hits itself (HitQuery) and EnemyService applies the damage.

	Actions:
	  BasicAttack (M3)  3-hit sword combo in front of the player.
	  Dodge (M6)        the dash is client movement; the server opens the invulnerability window
	                    (i-frames, PlayerCombatState), sets the cooldown, and ends the combo.
	  Skill1 (M6)       Spin Slash: costs mana, has a cooldown, hits everything around the player.
	  Skill2 (P6-M4)    the class's Skill 2 (ClassConfig). The Duelist's Lunge: costs mana, has a
	                    cooldown, and hits every enemy in a line in front of the player (towards
	                    the aim target if one was sent); a wall cuts the line short
	                    (Shared.Combat.LungeRules). The dash itself is client movement, like the
	                    dodge; MovementService allows the extra distance. Ends the combo.
	Mana and cooldowns are server-owned. Clients see them as player attributes:
	  Mana, MaxMana, DodgeReadyAt, Skill1ReadyAt, Skill2ReadyAt (ReadyAt = workspace:GetServerTimeNow()
	  time).
	Attributes (P2-M3, set by ProgressionService): STR raises sword damage, INT skill damage,
	AGI shortens the dodge cooldown (Shared.Progression.AttributeRules).
	Equipment (P2-M4, set by InventoryService): the weapon's Attack is added to each sword hit
	before the STR bonus: (base + Attack) × (1 + STR bonus).
	The player's context is the "ContextId" player attribute (GDD §14.5): attacks only find and
	accept enemies in the same context.

	Monster Cores (P4-M4, GDD §24): the socketed Core is the server-set "Core" player attribute
	(InventoryService); P5-M3: its "CoreQuality" attribute scales the effect's numbers
	(CoreRules.scaled). Its effect (CoreConfig, Shared.Inventory.CoreRules) is applied here:
	  DodgeMana (Echo)  an enemy hit that lands during the dodge (EnemyService.PlayerEvaded)
	                    gives Mana back, at most once per dodge. Feedback "CoreEffect".
	  BurnArea (Ember)  Spin Slash leaves a burning circle on the ground (a server part in
	                    Workspace.Runtime.CoreEffects, seen by everyone); it burns enemies in the
	                    same context each tick and stops early if the player leaves or changes
	                    context. Feedback AttackResult with Action "CoreBurn".
	  Shockwave (Quake) the last combo hit also hits a strip in front of the hit box, cut short
	                    by the first wall; enemies the hit struck are not hit twice. Feedback
	                    AttackResult with Action "CoreShockwave".
	  SkillShield (Bastion, P6-M9) a skill that is used (Spin Slash or Lunge, hit or miss) gives
	                    a shield (PlayerCombatState.setShield); EnemyService takes enemy hits
	                    from it first. The HUD shows the "SkillShield" player attribute.
	Class passives (P6-M3, GDD §17.9): the class is the server-set "Class" player attribute
	(ClassService); its Passive is in ClassConfig.
	  Riposte (Duelist) an enemy hit that lands during the dodge (EnemyService.PlayerEvaded)
	                    opens a window (ClassConfig.Riposte.WindowSeconds, plus the player's
	                    ping like the dodge, capped). The next sword swing that hits something
	                    deals DamageBonus more and closes it; a swing that hits nothing keeps it.
	                    Clients see the window as the "RiposteUntil" player attribute (server
	                    time; 0 = closed), and the swing's AttackResult carries Riposte = true.
	                    The Quake shockwave uses the hit's damage without the bonus.
	P6-M6: basic sword hits go to EnemyService with a HitInfo (Kind "Sword", the player's
	position, BreaksGuard when the Riposte bonus is open), so the Shield Brute's guard can block
	them from the front, or break on a Riposte hit. Skills and Core effects send none and are
	never blocked. A blocked hit deals 0 and is not in the AttackResult's Hits.
	All damage is calculated here; the client only sees the results.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local ClassConfig = require(ReplicatedStorage.Shared.Config.ClassConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local CoreConfig = require(ReplicatedStorage.Shared.Config.CoreConfig)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local ComboRules = require(ReplicatedStorage.Shared.Combat.ComboRules)
local RiposteRules = require(ReplicatedStorage.Shared.Combat.RiposteRules)
local LungeRules = require(ReplicatedStorage.Shared.Combat.LungeRules)
local ClassRules = require(ReplicatedStorage.Shared.Progression.ClassRules)
local CoreRules = require(ReplicatedStorage.Shared.Inventory.CoreRules)
local AttributeRules = require(ReplicatedStorage.Shared.Progression.AttributeRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Validate = require(ReplicatedStorage.Shared.Util.Validate)
local CombatantRegistry = require(ServerScriptService.ServerModules.CombatantRegistry)
local HitQuery = require(ServerScriptService.ServerModules.HitQuery)
local PlayerCombatState = require(ServerScriptService.ServerModules.PlayerCombatState)
local RateLimiter = require(ServerScriptService.ServerModules.RateLimiter)
local TargetValidator = require(ServerScriptService.ServerModules.TargetValidator)
local EnemyService = require(script.Parent.EnemyService)
local MovementService = require(script.Parent.MovementService)
local WorldService = require(script.Parent.WorldService)

local MAX_ACTION_NAME_LENGTH = 32
local MAX_TARGET_ID_LENGTH = 16
local LOG_INTERVAL_SECONDS = 1
-- Core effects (P4-M4): how far down to look for the ground under a burning area, where the
-- burn checks for enemies above the ground (about an enemy's root height), and the thinnest
-- shockwave worth sending (studs).
local GROUND_RAY_LENGTH = 12
local BURN_QUERY_HEIGHT = 2.5
local MIN_SHOCKWAVE_LENGTH = 1
-- P6-M4: a Lunge hit line shorter than this (a wall right in front) hits nothing (studs).
local MIN_LUNGE_HIT_LENGTH = 1

type PlayerState = {
	combo: ComboRules.State,
	-- When each action with a cooldown may be used again (os.clock time).
	readyAt: { [string]: number },
	-- Accepted dodges so far, and the last one the Echo Core paid mana for (P4-M4).
	dodges: number,
	echoPaidFor: number?,
	-- P6-M3: when the Riposte window closes (os.clock time), or nil when it is closed.
	riposteUntil: number?,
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
local coreCatalog: CoreRules.Catalog = CoreConfig.Cores :: any
local classes: ClassRules.Classes = ClassConfig.Classes :: any
local riposteConfig: RiposteRules.Config = ClassConfig.Riposte :: any
local lungeConfig: LungeRules.Config = CombatConfig.Lunge :: any
local effectsFolder: Folder

local CombatService = {}

local function getState(player: Player): PlayerState
	local state = playerStates[player]
	if not state then
		state = { combo = ComboRules.newState(), readyAt = {}, dodges = 0, lastLog = {}, suppressed = {} }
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

-- ===== Monster Core effects (P4-M4) =====

-- The socketed Core's definition scaled by its quality (P5-M3), or nil (empty socket or
-- unknown type).
local function socketedCore(player: Player): CoreRules.Definition?
	local coreType = PlayerCombatState.getCore(player)
	local def = if coreType then coreCatalog[coreType] else nil
	if not def then
		return nil
	end
	return CoreRules.scaled(def, CoreRules.quality(PlayerCombatState.getCoreQuality(player), CoreConfig))
end

local function rgb(values: { number }): Color3
	return Color3.fromRGB(values[1], values[2], values[3])
end

-- A see-through effect part that nothing collides with, touches or finds.
local function effectPart(name: string, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = 0.55
	return part
end

-- Rays for Core effects stop at walls and the ground, not at fighters or effects.
local function wallRayParams(): RaycastParams
	local exclude: { Instance } = { effectsFolder }
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(exclude, other.Character)
		end
	end
	local runtime = workspace:FindFirstChild("Runtime")
	if runtime then
		for _, name in { "Enemies", "Bots" } do
			local folder = runtime:FindFirstChild(name)
			if folder then
				table.insert(exclude, folder)
			end
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	return params
end

local function hitAll(
	player: Player,
	targets: { CombatantRegistry.Combatant },
	damage: number,
	skip: { [any]: boolean }?,
	hit: EnemyService.HitInfo? -- P6-M6: basic sword hits only (a guard may block them)
): { { TargetId: string, Model: Model, Damage: number } }
	local hits = {}
	for _, target in targets do
		if not (skip and skip[target]) then
			local dealt = EnemyService:ApplyDamage(target, damage, player, nil, hit)
			if dealt > 0 then
				table.insert(hits, { TargetId = target.Id, Model = target.Model, Damage = dealt })
			end
		end
	end
	return hits
end

-- ===== Class passives (P6-M3) =====

local function hasRiposte(player: Player): boolean
	return ClassRules.passive(classes, PlayerCombatState.getClass(player)) == "Riposte"
end

-- An evaded hit opens (or restarts) the window. The player's ping is added on the server, as
-- for the dodge, so the window feels as long on their screen as the HUD shows.
local function openRiposte(player: Player, state: PlayerState)
	if not hasRiposte(player) then
		return
	end
	local allowance = math.clamp(player:GetNetworkPing(), 0, CombatConfig.Dodge.MaxPingAllowanceSeconds)
	state.riposteUntil = RiposteRules.openUntil(os.clock(), riposteConfig) + allowance
	player:SetAttribute("RiposteUntil", workspace:GetServerTimeNow() + riposteConfig.WindowSeconds)
end

local function closeRiposte(player: Player, state: PlayerState)
	state.riposteUntil = nil
	player:SetAttribute("RiposteUntil", 0)
end

-- An enemy hit landed during this player's dodge: the Duelist's Riposte, then the Echo
-- Core's mana (once per dodge).
local function onPlayerEvaded(player: Player)
	local state = playerStates[player]
	if not state then
		return
	end
	openRiposte(player, state)
	local amount = CoreRules.dodgeMana(socketedCore(player), state.dodges, state.echoPaidFor)
	if amount <= 0 then
		return
	end
	state.echoPaidFor = state.dodges
	local before = PlayerCombatState.getMana(player)
	PlayerCombatState.setMana(player, before + amount)
	local gained = PlayerCombatState.getMana(player) - before
	if gained > 0 then
		combatFeedback:FireClient(player, "CoreEffect", { Core = PlayerCombatState.getCore(player), Mana = gained })
	end
end

-- Ember Core: Spin Slash leaves a burning circle where the player stood.
local function startBurn(player: Player, root: BasePart, def: CoreRules.Definition, contextId: string)
	local ticks = CoreRules.burnTicks(def)
	if ticks <= 0 then
		return
	end
	local radius = def.Radius :: number
	local tickSeconds = def.TickSeconds :: number
	local damage = AttributeRules.skillDamage(
		def.Damage :: number,
		PlayerCombatState.getAttributePoints(player, "INT"),
		attributeConfig
	)
	local ground = workspace:Raycast(root.Position, Vector3.new(0, -GROUND_RAY_LENGTH, 0), wallRayParams())
	local center = if ground then ground.Position else root.Position - Vector3.new(0, 3, 0)

	local area = effectPart("BurnArea", rgb(CoreConfig.Look.BurnColor :: any))
	area.Shape = Enum.PartType.Cylinder
	area.Size = Vector3.new(0.2, radius * 2, radius * 2)
	-- A cylinder's round faces point along its X axis: turn it to lie flat.
	area.CFrame = CFrame.new(center + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	area.Parent = effectsFolder

	task.spawn(function()
		for _ = 1, ticks do
			task.wait(tickSeconds)
			if player.Parent ~= Players or contextOf(player) ~= contextId then
				break
			end
			local targets = HitQuery.radius(center + Vector3.new(0, BURN_QUERY_HEIGHT, 0), radius, contextId)
			local hits = hitAll(player, targets, damage, nil)
			if #hits > 0 then
				combatFeedback:FireClient(player, "AttackResult", { Action = "CoreBurn", Step = 0, Hits = hits })
			end
		end
		area:Destroy()
	end)
end

-- Quake Core: the last combo hit sends a shockwave along `flat` from the end of the hit box.
local function shockwave(
	player: Player,
	rootPosition: Vector3,
	flat: Vector3,
	def: CoreRules.Definition,
	hitDamage: number,
	struck: { [any]: boolean },
	contextId: string
)
	local damage = CoreRules.shockwaveDamage(def, hitDamage)
	if damage <= 0 then
		return
	end
	local config = CombatConfig.BasicAttack
	local start = config.HitboxForwardOffset + config.HitboxSize.Z / 2
	local fullLength = def.Length :: number
	-- A wall in the way cuts the wave short, so it never hits through walls or closed doors.
	local wall = workspace:Raycast(rootPosition, flat * (start + fullLength), wallRayParams())
	local length = math.min(fullLength, (if wall then wall.Distance else start + fullLength) - start)
	if length < MIN_SHOCKWAVE_LENGTH then
		return
	end
	local cframe = CFrame.lookAt(rootPosition, rootPosition + flat) * CFrame.new(0, 0, -(start + length / 2))
	local size = Vector3.new(def.Width :: number, config.HitboxSize.Y, length)
	local hits = hitAll(player, HitQuery.box(cframe, size, contextId), damage, struck)

	local wave = effectPart("Shockwave", rgb(CoreConfig.Look.ShockwaveColor :: any))
	wave.Size = Vector3.new(size.X, 0.4, size.Z)
	wave.CFrame = cframe * CFrame.new(0, -config.HitboxSize.Y / 2, 0)
	wave.Parent = effectsFolder
	task.delay(CoreConfig.Look.ShockwaveShowSeconds, function()
		wave:Destroy()
	end)

	if #hits > 0 then
		combatFeedback:FireClient(
			player,
			"AttackResult",
			{ Action = "CoreShockwave", Step = config.Combo.HitCount, Hits = hits }
		)
	end
end

-- `direction` made horizontal and one stud long; where the character faces if it is too
-- short, and -Z if that is too.
local function flatDirection(root: BasePart, direction: Vector3): Vector3
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	end
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(0, 0, -1)
	end
	return flat.Unit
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
	local flat = flatDirection(root, direction)

	-- Accepted: remember this hit for the combo timing.
	state.combo = newCombo
	local step = newCombo.Step
	local base = config.Damage[step] + PlayerCombatState.getAttributePoints(player, "Attack")
	local damage =
		AttributeRules.swordDamage(base, PlayerCombatState.getAttributePoints(player, "STR"), attributeConfig)

	-- P6-M3: an open Riposte window adds its bonus; it closes only when the swing hits.
	local riposte = RiposteRules.isOpen(state.riposteUntil, now) and hasRiposte(player)
	local hitDamage = if riposte then RiposteRules.damage(damage, riposteConfig) else damage

	local boxCFrame = CFrame.lookAt(rootPosition, rootPosition + flat) * CFrame.new(0, 0, -config.HitboxForwardOffset)
	local targets = HitQuery.box(boxCFrame, config.HitboxSize, contextId)
	-- P6-M6: a sword hit; the Shield Brute blocks it from the front unless it is a Riposte hit.
	local hits = hitAll(player, targets, hitDamage, nil, { Kind = "Sword", From = rootPosition, BreaksGuard = riposte })
	local riposteLanded = riposte and #hits > 0
	if riposteLanded then
		closeRiposte(player, state)
	end

	combatFeedback:FireClient(
		player,
		"AttackResult",
		{ Action = "BasicAttack", Step = step, Hits = hits, Riposte = if riposteLanded then true else nil }
	)

	-- P4-M4: the Quake Core's shockwave on the last hit of the combo.
	local core = socketedCore(player)
	if core and core.Effect == "Shockwave" and step == config.Combo.HitCount then
		local struck: { [any]: boolean } = {}
		for _, target in targets do
			struck[target] = true
		end
		shockwave(player, rootPosition, flat, core, damage, struck, contextId)
	end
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
	-- P4-M4: a new dodge the Echo Core can pay for once.
	state.dodges += 1
	-- P5-M6: the dash is a fast move the server allowed.
	MovementService:AllowDodge(player)
end

-- P6-M9: the Bastion Core's shield, after a skill was accepted. It is taken off when its time
-- is up (a little later than that, so the clock has surely passed it).
local function giveSkillShield(player: Player, core: CoreRules.Definition?, now: number)
	local amount, seconds = CoreRules.skillShield(core)
	if amount <= 0 then
		return
	end
	PlayerCombatState.setShield(player, amount, now + seconds)
	task.delay(seconds + 0.1, function()
		PlayerCombatState.clearShieldIfOver(player, os.clock())
	end)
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
	local contextId = contextOf(player)
	local hits = hitAll(player, HitQuery.radius(root.Position, config.Radius, contextId), damage, nil)
	combatFeedback:FireClient(player, "AttackResult", { Action = "Skill1", Step = 0, Hits = hits })

	-- P4-M4: the Ember Core's burning area.
	local core = socketedCore(player)
	if core and core.Effect == "BurnArea" then
		startBurn(player, root, core, contextId)
	end
	giveSkillShield(player, core, now)
end

-- P6-M4: the Duelist's Lunge (Skill 2).
local function lunge(player: Player, root: BasePart, targetId: string?)
	local config = lungeConfig
	local state = getState(player)
	local now = os.clock()
	if not isReady(state, "Skill2", now) then
		reject(player, "OnCooldown", " action=Skill2")
		return
	end
	local mana = PlayerCombatState.getMana(player)
	if mana < config.ManaCost then
		reject(player, "NotEnoughMana", string.format(" mana=%d", math.floor(mana)))
		return
	end

	-- Towards the aim target if one was sent and is valid, else where the character faces.
	local contextId = contextOf(player)
	local rootPosition = root.Position
	local direction = root.CFrame.LookVector
	if targetId ~= nil then
		local target, reason = TargetValidator.check(
			targetId,
			contextId,
			rootPosition,
			LungeRules.rayLength(config) + CombatConfig.RangeToleranceStuds
		)
		if not target then
			reject(player, reason or "BadTarget", string.format(" action=Skill2 target=%q", targetId))
			return
		end
		direction = target.Model:GetPivot().Position - rootPosition
	end
	local flat = flatDirection(root, direction)

	-- Accepted.
	PlayerCombatState.setMana(player, mana - config.ManaCost)
	startCooldown(player, state, "Skill2", config.CooldownSeconds, now)
	state.combo = ComboRules.newState()

	-- A wall cuts the dash and the hit line short, so the Lunge never hits through walls.
	local wall = workspace:Raycast(rootPosition, flat * LungeRules.rayLength(config), wallRayParams())
	local wallDistance = if wall then wall.Distance else nil
	local dashLength = LungeRules.dashLength(config, wallDistance)
	local hitLength = LungeRules.hitLength(config, dashLength, wallDistance)
	MovementService:AllowDash(player, dashLength)

	local hits: { { TargetId: string, Model: Model, Damage: number } } = {}
	if hitLength >= MIN_LUNGE_HIT_LENGTH then
		local cframe = CFrame.lookAt(rootPosition, rootPosition + flat) * CFrame.new(0, 0, -hitLength / 2)
		local size = Vector3.new(config.Width, CombatConfig.BasicAttack.HitboxSize.Y, hitLength)
		local damage = AttributeRules.skillDamage(
			config.Damage,
			PlayerCombatState.getAttributePoints(player, "INT"),
			attributeConfig
		)
		hits = hitAll(player, HitQuery.box(cframe, size, contextId), damage, nil)
	end
	combatFeedback:FireClient(player, "AttackResult", { Action = "Skill2", Step = 0, Hits = hits })
	giveSkillShield(player, socketedCore(player), now)
end

-- P6-M4: Skill 2 is whatever the player's class has (ClassConfig); none for the Hunter.
local function skill2(player: Player, root: BasePart, targetId: string?)
	local skill = ClassRules.skill2(classes, PlayerCombatState.getClass(player))
	if skill == "Lunge" then
		lunge(player, root, targetId)
	else
		reject(
			player,
			"NoSkill",
			string.format(" action=Skill2 class=%s", tostring(PlayerCombatState.getClass(player)))
		)
	end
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
	player:SetAttribute("Skill2ReadyAt", 0) -- P6-M4
	player:SetAttribute("RiposteUntil", 0) -- P6-M3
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

	-- P7-M2: an attack counts from where the character really is. A character moved too far
	-- since the last movement check (a teleport cheat) is pulled back now, and the attack is
	-- refused instead of landing from the teleported spot.
	if actionName ~= "Dodge" and not MovementService:CheckNow(player) then
		reject(player, "PulledBack", string.format(" action=%q", actionName :: string))
		return
	end

	-- 6. The action itself.
	if actionName == "BasicAttack" then
		basicAttack(player, root, targetId :: string?)
	elseif actionName == "Dodge" then
		dodge(player, targetId :: string?)
	elseif actionName == "Skill1" then
		spinSlash(player, root, targetId :: string?)
	elseif actionName == "Skill2" then
		skill2(player, root, targetId :: string?)
	else
		reject(player, "NotImplemented", string.format(" action=%q", actionName :: string))
	end
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function CombatService:Init()
	combatAction = Remotes.get("CombatAction")
	combatFeedback = Remotes.get("CombatFeedback")
	local runtime = workspace:FindFirstChild("Runtime")
	if not runtime then
		runtime = Instance.new("Folder")
		runtime.Name = "Runtime"
		runtime.Parent = workspace
	end
	local folder = Instance.new("Folder")
	folder.Name = "CoreEffects"
	folder.Parent = runtime
	effectsFolder = folder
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
	EnemyService.PlayerEvaded:Connect(onPlayerEvaded)
	for _, problem in RiposteRules.checkConfig(riposteConfig) do
		warn(`[VOIDRA][Combat] ClassConfig: {problem}`)
	end
	for _, problem in LungeRules.checkConfig(lungeConfig) do
		warn(`[VOIDRA][Combat] CombatConfig: {problem}`)
	end
end

return CombatService
