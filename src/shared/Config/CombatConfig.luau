--!strict
--[[
	CombatConfig
	Roblox path: ReplicatedStorage.Shared.Config.CombatConfig (ModuleScript)
	File:        src/shared/Config/CombatConfig.luau

	Combat tuning (GDD §7.1, §26). All numbers are starting values for playtesting.
	The client may read these to predict timing, but the server always decides.
	M3: basic attack combo, hit box, aim range, request limits.
	M4: soft target lock.
	M6: dodge, Spin Slash, mana, cooldowns.
	P6-M4: Skill 2, the Duelist's Lunge (a class gets its Skill 2 from ClassConfig).
]]

local CombatConfig = {}

-- Context of everyone in Phase 1 (GDD §14.5). Dungeons use their own session id later.
CombatConfig.DefaultContextId = "TestArena"

-- Actions the server accepts in CombatAction. LockTarget and CycleTarget stay on the client:
-- the server only re-checks the target that comes with an attack.
CombatConfig.ServerActions = table.freeze({
	BasicAttack = true,
	Dodge = true,
	Skill1 = true,
	Skill2 = true, -- P6-M4: the class's Skill 2 (the Duelist's Lunge)
})

-- Player HP at 0 VIT (GDD §6.2). The server sets the character's Humanoid.MaxHealth;
-- VIT adds ProgressionConfig.Attributes.MaxHealthPerVIT per point.
CombatConfig.PlayerHealth = table.freeze({
	Max = 100,
})

-- Mana (GDD §7.2). Server-owned: the server keeps it in the player's "Mana" attribute.
CombatConfig.Mana = table.freeze({
	Max = 100,
	RegenPerSecond = 5,
	-- How often the server updates mana regeneration (times per second).
	UpdateRate = 5,
})

-- Dodge: a short dash with a moment of invulnerability ("i-frames").
CombatConfig.Dodge = table.freeze({
	CooldownSeconds = 1,
	-- Invulnerable for this long from when the server accepts the dodge (seconds).
	IFrameSeconds = 0.3,
	-- Extra invulnerability for the player's network delay, at most this much (seconds).
	MaxPingAllowanceSeconds = 0.15,
	-- The dash itself is client movement (the client owns its character's movement).
	DashDistance = 12,
	DashSeconds = 0.2,
})

-- Skill 1: Spin Slash, a circular attack around the player.
CombatConfig.Skill1 = table.freeze({
	DisplayName = "Spin Slash",
	ManaCost = 30,
	CooldownSeconds = 6,
	Radius = 10,
	Damage = 25,
})

-- Skill 2 of the Duelist (P6-M4, GDD §17.9): Lunge, a dash forward that hits every enemy in
-- the line. Like the dodge, the dash is client movement; the server decides the hits from the
-- player's position when it accepts the skill.
CombatConfig.Lunge = table.freeze({
	DisplayName = "Lunge",
	ManaCost = 25,
	CooldownSeconds = 8,
	-- Raised by INT like Spin Slash (ProgressionConfig.Attributes.SkillDamagePerINT).
	Damage = 30,
	-- Dash length (studs) and time. A wall cuts the dash short, WallMargin before the wall.
	Distance = 14,
	DashSeconds = 0.25,
	WallMargin = 1.5,
	-- The hit box: this wide, from the start to Reach past the end of the dash (never through
	-- a wall).
	Width = 5,
	Reach = 2,
})

-- Server only: a cooldown may end this much early, for network timing (seconds).
CombatConfig.CooldownToleranceSeconds = 0.1

CombatConfig.BasicAttack = table.freeze({
	-- The combo (see Shared.Combat.ComboRules for how the timing works).
	Combo = table.freeze({
		HitCount = 3,
		-- Recovery after each hit before the next attack is allowed (seconds).
		HitInterval = table.freeze({ 0.35, 0.35, 0.7 }),
		-- After recovery, the next press within this time continues the combo (seconds).
		ComboWindow = 0.6,
	}),
	Damage = table.freeze({ 10, 10, 20 }),

	-- Area in front of the attacker that the server checks for hits (studs).
	-- Width, height, depth; its centre is HitboxForwardOffset in front of the character's root.
	HitboxSize = Vector3.new(6, 5, 6),
	HitboxForwardOffset = 3.5,

	-- A target sent with an attack (aim hint) must be at most this far away (studs).
	AimRange = 12,
})

-- Soft target lock (GDD §7.3). Client only: the server re-checks the target on every attack.
CombatConfig.Lock = table.freeze({
	-- Lock on to enemies up to this far away (studs).
	AcquireRange = 50,
	-- A locked target further away than this is released (studs).
	ReleaseRange = 60,
	-- Lock only picks enemies within this angle left or right of the camera's centre (degrees).
	ConeHalfAngle = 40,
	-- Cycle (next target) may pick enemies a bit further to the side (degrees).
	CycleConeHalfAngle = 75,
	-- How much distance matters compared to being near the centre of the view (0 = not at all).
	DistanceWeight = 0.5,
	-- A target hidden behind a wall for this long is released (seconds).
	LostSightSeconds = 1.5,
	-- How often the release rules and the wall check run (seconds).
	CheckInterval = 0.1,
})

-- Client only: an attack pressed this long before it is allowed is remembered and sent
-- as soon as it is allowed, so quick presses (especially on mobile) do not drop the combo.
CombatConfig.InputBufferSeconds = 0.2

-- Server only: extra time allowed for network timing when checking the combo cadence.
CombatConfig.CadenceToleranceSeconds = 0.1

-- Server only: extra distance allowed for movement during network delay (studs).
CombatConfig.RangeToleranceStuds = 3

-- Server only: CombatAction requests per player (token bucket, see ServerModules.RateLimiter).
-- Allows short bursts of Burst requests, then RefillPerSecond requests every second.
CombatConfig.RateLimit = table.freeze({
	Burst = 10,
	RefillPerSecond = 8,
})

-- Client only: show a short see-through box where the server checks for hits.
CombatConfig.ShowSwingPreview = true

return table.freeze(CombatConfig)
