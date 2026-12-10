--!strict
--[[
	EnemyConfig
	Roblox path: ReplicatedStorage.Shared.Config.EnemyConfig (ModuleScript)
	File:        src/shared/Config/EnemyConfig.luau

	Enemy definitions (GDD §8). The key is the EnemyType attribute on spawn markers in
	Workspace.TestArena.EnemySpawns.
	M3: TrainingDummy. M5: Grunt, the first enemy that fights back.
	P3a-M3: HollowWarden, the D Rank boss (dungeon only). It uses the Grunt's AI with several
	attacks (ServerModules.EnemyAttacks), each with its own telegraph.
	P4-M3: RiftImp and RiftWhelp (boss), the Tutorial Gate's easy enemies (dungeon only), with
	long telegraphs so new players can learn to dodge. Names are placeholders.
	P4-M5: TrialSentinel, the F Rank trial's boss (dungeon only): between the Rift Whelp and the
	Hollow Warden. Placeholder name.
	P4-M6: RiftSpitter (shoots from a distance, steps back) and RiftHound (fast, charges), the
	Outskirts' second and third kinds of enemy. Placeholder names.
	P6-M6: ShieldBrute (its shield blocks sword hits from the front) and RiftCaster (keeps its
	distance and places ground circles under its target), the C Rank enemies (GDD §17.9). They
	stand in the test arena until the C Rank dungeon (P6-M7). Placeholder names.
	P6-M8: RiftTyrant, the C Rank boss (dungeon only), the first boss with a second phase
	(Phase2, ServerModules.BossPhases): below half health it walks faster, rests less after its
	attacks and adds a new attack. Its telegraphs keep their length. Placeholder name.
	All numbers are starting values for playtesting.
]]

local EnemyConfig = {}

-- How many times per second the server's central AI loop updates every enemy (GDD §8).
EnemyConfig.AIUpdateRate = 10

-- Studio only: show each enemy's AI state (Idle, Chase, ...) under its name, for testing.
EnemyConfig.ShowAIStateInStudio = true

-- A dungeon enemy (it never respawns, P3a-M1) stays visible as defeated this long, then it
-- is removed.
EnemyConfig.DefeatedDespawnSeconds = 2

EnemyConfig.TrainingDummy = table.freeze({
	DisplayName = "Training Dummy",
	MaxHealth = 300,
	-- No EXP: a dummy never fights back and resets, so it must not be a free EXP farm.
	ExpReward = 0,
	-- After its health reaches 0, the dummy comes back with full health after this long.
	ResetSeconds = 3,
	Color = Color3.fromRGB(196, 160, 110),
	DefeatedColor = Color3.fromRGB(90, 90, 90),
})

EnemyConfig.Grunt = table.freeze({
	DisplayName = "Grunt",
	MaxHealth = 120,
	-- EXP for each player who damaged it, once per defeat (P2-M2, ProgressionConfig).
	ExpReward = 40,
	Damage = 15, -- per hit on a player (players have 100 HP)

	-- Movement (studs per second). Players walk at 16, so they can escape.
	WalkSpeed = 12,
	ReturnWalkSpeed = 18,

	-- AI ranges (studs). See ServerModules.EnemyBrain for what each state does.
	DetectRange = 30, -- notices a visible player this close
	LoseRange = 45, -- gives up if the target gets further than this
	LeashRange = 55, -- gives up if it is pulled this far from its spawn
	AttackRange = 6, -- starts an attack when the target is this close
	ReturnArriveDistance = 3, -- "home" when this close to its spawn

	-- AI timing (seconds).
	DetectSeconds = 0.5, -- "!" pause before chasing
	TelegraphSeconds = 0.6, -- the red area shows this long before the hit (GDD §7.6: 0.4-0.6+)
	RecoverSeconds = 1.0, -- pause after each hit
	RespawnSeconds = 6, -- after being defeated
	ReturnTimeoutSeconds = 8, -- if walking home takes longer (stuck on a wall), it is moved home

	-- The hit area in front of the enemy (studs), like the player's sword hit box.
	HitboxSize = Vector3.new(6, 5, 6),
	HitboxForwardOffset = 3.5,

	Color = Color3.fromRGB(120, 55, 55),
	TelegraphColor = Color3.fromRGB(255, 130, 40),
	TelegraphAreaColor = Color3.fromRGB(255, 50, 30),
	DefeatedColor = Color3.fromRGB(90, 90, 90),
})

-- The D Rank boss (P3a-M3, GDD §8: a few clearly telegraphed attacks). Only spawned in
-- dungeons; it never respawns. Defeating it clears the run.
EnemyConfig.HollowWarden = table.freeze({
	DisplayName = "Hollow Warden",
	IsBoss = true,
	MaxHealth = 700,
	ExpReward = 150,
	-- Body size compared with a grunt.
	Scale = 1.8,

	WalkSpeed = 10,
	ReturnWalkSpeed = 16,

	-- It wakes up when a player is well inside its arena, then never gives up (the arena is
	-- sealed while it fights).
	DetectRange = 30,
	LoseRange = 150,
	LeashRange = 150,
	-- It starts an attack when the target is this close (the longest attack's MaxRange).
	AttackRange = 22,
	ReturnArriveDistance = 3,

	DetectSeconds = 1.2, -- a longer "!" so the player sees the fight begin
	TelegraphSeconds = 1.0, -- defaults; each attack has its own
	RecoverSeconds = 1.2,
	RespawnSeconds = 9999, -- never used: dungeon enemies do not respawn
	ReturnTimeoutSeconds = 8,

	-- Every distance from 0 to AttackRange must have an attack (checked at startup).
	-- Width/Length/Radius in studs, Damage per hit (Defense still applies).
	Attacks = table.freeze({
		table.freeze({
			Name = "Cleave",
			Shape = "Box",
			Width = 10,
			Length = 9,
			MinRange = 0,
			MaxRange = 8,
			Damage = 22,
			TelegraphSeconds = 0.8,
			RecoverSeconds = 1.0,
			Weight = 2,
		}),
		table.freeze({
			Name = "Slam",
			Shape = "Circle",
			Radius = 11,
			MinRange = 0,
			MaxRange = 7,
			Damage = 28,
			TelegraphSeconds = 1.2,
			RecoverSeconds = 1.6,
			Weight = 1,
		}),
		table.freeze({
			Name = "Charge",
			Shape = "Line",
			Width = 7,
			Length = 26,
			MinRange = 8,
			MaxRange = 22,
			Damage = 25,
			TelegraphSeconds = 1.0,
			RecoverSeconds = 1.4,
			Weight = 1,
			Dash = true,
		}),
	}),

	Color = Color3.fromRGB(70, 50, 110),
	TelegraphColor = Color3.fromRGB(255, 130, 40),
	TelegraphAreaColor = Color3.fromRGB(255, 50, 30),
	DefeatedColor = Color3.fromRGB(90, 90, 90),
})

-- P4-M3: the Tutorial Gate's enemy. Weak, slow to attack, with a long telegraph to dodge.
EnemyConfig.RiftImp = table.freeze({
	DisplayName = "Rift Imp",
	MaxHealth = 60,
	ExpReward = 20,
	Damage = 6,
	Scale = 0.85,

	WalkSpeed = 10,
	ReturnWalkSpeed = 16,

	DetectRange = 26,
	LoseRange = 45,
	LeashRange = 55,
	AttackRange = 6,
	ReturnArriveDistance = 3,

	DetectSeconds = 0.8,
	TelegraphSeconds = 1.0, -- longer than a Grunt's 0.6 s: time to see the red area and dodge
	RecoverSeconds = 1.6,
	RespawnSeconds = 9999, -- never used: dungeon enemies do not respawn
	ReturnTimeoutSeconds = 8,

	HitboxSize = Vector3.new(6, 5, 6),
	HitboxForwardOffset = 3.5,

	Color = Color3.fromRGB(150, 90, 150),
	TelegraphColor = Color3.fromRGB(255, 130, 40),
	TelegraphAreaColor = Color3.fromRGB(255, 50, 30),
	DefeatedColor = Color3.fromRGB(90, 90, 90),
})

-- P4-M3: the Tutorial Gate's small boss: the Hollow Warden's three kinds of attack, weaker and
-- slower. Defeating it clears the tutorial.
EnemyConfig.RiftWhelp = table.freeze({
	DisplayName = "Rift Whelp",
	IsBoss = true,
	MaxHealth = 300,
	ExpReward = 80,
	Scale = 1.35,

	WalkSpeed = 9,
	ReturnWalkSpeed = 16,

	DetectRange = 24,
	LoseRange = 150,
	LeashRange = 150,
	AttackRange = 18,
	ReturnArriveDistance = 3,

	DetectSeconds = 1.2,
	TelegraphSeconds = 1.2,
	RecoverSeconds = 1.6,
	RespawnSeconds = 9999,
	ReturnTimeoutSeconds = 8,

	Attacks = table.freeze({
		table.freeze({
			Name = "Swipe",
			Shape = "Box",
			Width = 8,
			Length = 7,
			MinRange = 0,
			MaxRange = 7,
			Damage = 10,
			TelegraphSeconds = 1.0,
			RecoverSeconds = 1.4,
			Weight = 2,
		}),
		table.freeze({
			Name = "Stomp",
			Shape = "Circle",
			Radius = 9,
			MinRange = 0,
			MaxRange = 6,
			Damage = 12,
			TelegraphSeconds = 1.4,
			RecoverSeconds = 1.8,
			Weight = 1,
		}),
		table.freeze({
			Name = "Pounce",
			Shape = "Line",
			Width = 6,
			Length = 20,
			MinRange = 7,
			MaxRange = 18,
			Damage = 12,
			TelegraphSeconds = 1.3,
			RecoverSeconds = 1.8,
			Weight = 1,
			Dash = true,
		}),
	}),

	Color = Color3.fromRGB(110, 70, 140),
	TelegraphColor = Color3.fromRGB(255, 130, 40),
	TelegraphAreaColor = Color3.fromRGB(255, 50, 30),
	DefeatedColor = Color3.fromRGB(90, 90, 90),
})

-- P4-M5: the F Rank trial's boss. The Hollow Warden's three kinds of attack, a little weaker
-- and slower; harder than the Rift Whelp. Defeating it clears the trial (and promotes).
EnemyConfig.TrialSentinel = table.freeze({
	DisplayName = "Trial Sentinel",
	IsBoss = true,
	MaxHealth = 500,
	ExpReward = 120,
	Scale = 1.6,

	WalkSpeed = 10,
	ReturnWalkSpeed = 16,

	DetectRange = 28,
	LoseRange = 150,
	LeashRange = 150,
	AttackRange = 20,
	ReturnArriveDistance = 3,

	DetectSeconds = 1.2,
	TelegraphSeconds = 1.0,
	RecoverSeconds = 1.4,
	RespawnSeconds = 9999,
	ReturnTimeoutSeconds = 8,

	Attacks = table.freeze({
		table.freeze({
			Name = "Sweep",
			Shape = "Box",
			Width = 10,
			Length = 8,
			MinRange = 0,
			MaxRange = 8,
			Damage = 16,
			TelegraphSeconds = 0.9,
			RecoverSeconds = 1.2,
			Weight = 2,
		}),
		table.freeze({
			Name = "Shockring",
			Shape = "Circle",
			Radius = 10,
			MinRange = 0,
			MaxRange = 7,
			Damage = 20,
			TelegraphSeconds = 1.2,
			RecoverSeconds = 1.6,
			Weight = 1,
		}),
		table.freeze({
			Name = "Lunge",
			Shape = "Line",
			Width = 7,
			Length = 22,
			MinRange = 8,
			MaxRange = 20,
			Damage = 18,
			TelegraphSeconds = 1.1,
			RecoverSeconds = 1.5,
			Weight = 1,
			Dash = true,
		}),
	}),

	Color = Color3.fromRGB(70, 95, 135),
	TelegraphColor = Color3.fromRGB(255, 130, 40),
	TelegraphAreaColor = Color3.fromRGB(255, 50, 30),
	DefeatedColor = Color3.fromRGB(90, 90, 90),
})

-- P4-M6: a ranged enemy. It shoots a narrow bolt along a red strip from up to 26 studs away
-- (the strip stops at the first wall, and it only shoots when it can see you), swats at
-- anyone right next to it, and steps back after attacking a player who is too close. Weak:
-- close the distance between shots.
EnemyConfig.RiftSpitter = table.freeze({
	DisplayName = "Rift Spitter",
	MaxHealth = 70,
	ExpReward = 35,
	Scale = 0.9,

	WalkSpeed = 11,
	ReturnWalkSpeed = 18,

	DetectRange = 32,
	LoseRange = 50,
	LeashRange = 60,
	AttackRange = 26, -- the Bolt's MaxRange
	ReturnArriveDistance = 3,
	-- Shoots only when no wall is between it and the target (EnemyBrain).
	NeedsSightToAttack = true,
	-- After an attack it walks away while the target is closer than this (studs).
	RetreatRange = 10,

	DetectSeconds = 0.6,
	TelegraphSeconds = 0.9,
	RecoverSeconds = 1.4,
	RespawnSeconds = 8,
	ReturnTimeoutSeconds = 8,

	Attacks = table.freeze({
		table.freeze({
			Name = "Bolt",
			Shape = "Line",
			Width = 3,
			Length = 30, -- a little past AttackRange, so stepping back does not escape it
			MinRange = 7,
			MaxRange = 26,
			Damage = 12,
			TelegraphSeconds = 0.9,
			RecoverSeconds = 1.4,
			Weight = 1,
			Shot = true,
		}),
		table.freeze({
			Name = "Swat",
			Shape = "Box",
			Width = 6,
			Length = 6,
			MinRange = 0,
			MaxRange = 7,
			Damage = 8,
			TelegraphSeconds = 0.7,
			RecoverSeconds = 1.2,
			Weight = 1,
		}),
	}),

	Color = Color3.fromRGB(85, 140, 80),
	TelegraphColor = Color3.fromRGB(255, 130, 40),
	TelegraphAreaColor = Color3.fromRGB(255, 50, 30),
	DefeatedColor = Color3.fromRGB(90, 90, 90),
})

-- P4-M6: a fast enemy that charges. It runs almost as fast as a player, charges along a red
-- strip from up to 16 studs away and bites up close. Step sideways out of the strip.
EnemyConfig.RiftHound = table.freeze({
	DisplayName = "Rift Hound",
	MaxHealth = 90,
	ExpReward = 35,
	Scale = 0.9,

	WalkSpeed = 15, -- players walk at 16
	ReturnWalkSpeed = 20,

	DetectRange = 34,
	LoseRange = 50,
	LeashRange = 60,
	AttackRange = 16, -- the Charge's MaxRange
	ReturnArriveDistance = 3,

	DetectSeconds = 0.4,
	TelegraphSeconds = 0.6,
	RecoverSeconds = 1.2,
	RespawnSeconds = 8,
	ReturnTimeoutSeconds = 8,

	Attacks = table.freeze({
		table.freeze({
			Name = "Bite",
			Shape = "Box",
			Width = 5,
			Length = 6,
			MinRange = 0,
			MaxRange = 6,
			Damage = 10,
			TelegraphSeconds = 0.5,
			RecoverSeconds = 1.0,
			Weight = 1,
		}),
		table.freeze({
			Name = "Charge",
			Shape = "Line",
			Width = 5,
			Length = 20,
			MinRange = 6,
			MaxRange = 16,
			Damage = 14,
			TelegraphSeconds = 0.7,
			RecoverSeconds = 1.6,
			Weight = 1,
			Dash = true,
		}),
	}),

	Color = Color3.fromRGB(150, 100, 60),
	TelegraphColor = Color3.fromRGB(255, 130, 40),
	TelegraphAreaColor = Color3.fromRGB(255, 50, 30),
	DefeatedColor = Color3.fromRGB(90, 90, 90),
})

-- P6-M6 (C Rank): a slow, tough enemy with a shield. The shield blocks sword hits from the
-- front (Guard, ServerModules.GuardRules): hit it from the side or the back while it recovers
-- after an attack, use a skill, or break the guard with a Riposte hit (Duelist). It bashes up
-- close and rushes along a red strip from further away.
EnemyConfig.ShieldBrute = table.freeze({
	DisplayName = "Shield Brute",
	MaxHealth = 260,
	ExpReward = 70,
	Scale = 1.25,

	WalkSpeed = 10,
	ReturnWalkSpeed = 16,

	DetectRange = 30,
	LoseRange = 45,
	LeashRange = 55,
	AttackRange = 14, -- the Rush's MaxRange
	ReturnArriveDistance = 3,

	DetectSeconds = 0.6,
	TelegraphSeconds = 0.8,
	RecoverSeconds = 1.6,
	RespawnSeconds = 10,
	ReturnTimeoutSeconds = 8,

	-- Sword hits from up to 60 degrees either side of its facing are blocked. A Riposte hit
	-- from the front breaks the guard for BreakSeconds.
	Guard = table.freeze({
		HalfAngleDegrees = 60,
		BreakSeconds = 3,
	}),
	ShieldColor = Color3.fromRGB(175, 180, 195),
	-- The shield fades to this while the guard is broken.
	ShieldBrokenTransparency = 0.75,

	Attacks = table.freeze({
		table.freeze({
			Name = "Bash",
			Shape = "Box",
			Width = 7,
			Length = 7,
			MinRange = 0,
			MaxRange = 7,
			Damage = 20,
			TelegraphSeconds = 0.8,
			-- A long recovery: the moment to get behind it.
			RecoverSeconds = 1.6,
			Weight = 2,
		}),
		table.freeze({
			Name = "Rush",
			Shape = "Line",
			Width = 6,
			Length = 18,
			MinRange = 7,
			MaxRange = 14,
			Damage = 22,
			TelegraphSeconds = 1.0,
			RecoverSeconds = 1.8,
			Weight = 1,
			Dash = true,
		}),
	}),

	Color = Color3.fromRGB(95, 100, 120),
	TelegraphColor = Color3.fromRGB(255, 130, 40),
	TelegraphAreaColor = Color3.fromRGB(255, 50, 30),
	DefeatedColor = Color3.fromRGB(90, 90, 90),
})

-- P6-M6 (C Rank): a ranged enemy that keeps its distance. It places a red circle under its
-- target (AtTarget: the circle stays where the target stood, so walk out of it), pushes away
-- anyone right next to it with a circle around itself, and steps back after attacking a
-- player who is too close. Like the Rift Spitter it only casts at a target it can see.
EnemyConfig.RiftCaster = table.freeze({
	DisplayName = "Rift Caster",
	MaxHealth = 110,
	ExpReward = 60,
	Scale = 0.95,

	WalkSpeed = 11,
	ReturnWalkSpeed = 18,

	DetectRange = 34,
	LoseRange = 52,
	LeashRange = 60,
	AttackRange = 26, -- the Rift Circle's MaxRange
	ReturnArriveDistance = 3,
	NeedsSightToAttack = true,
	-- After an attack it walks away while the target is closer than this (studs).
	RetreatRange = 14,

	DetectSeconds = 0.6,
	TelegraphSeconds = 1.2,
	RecoverSeconds = 1.6,
	RespawnSeconds = 10,
	ReturnTimeoutSeconds = 8,

	Attacks = table.freeze({
		table.freeze({
			Name = "RiftCircle",
			Shape = "Circle",
			AtTarget = true,
			Radius = 6,
			MinRange = 6,
			MaxRange = 26,
			Damage = 18,
			TelegraphSeconds = 1.2,
			RecoverSeconds = 1.8,
			Weight = 1,
		}),
		table.freeze({
			Name = "Repel",
			Shape = "Circle",
			Radius = 7,
			MinRange = 0,
			MaxRange = 6,
			Damage = 10,
			TelegraphSeconds = 0.8,
			RecoverSeconds = 1.0,
			Weight = 1,
		}),
	}),

	Color = Color3.fromRGB(60, 120, 150),
	TelegraphColor = Color3.fromRGB(255, 130, 40),
	TelegraphAreaColor = Color3.fromRGB(255, 50, 30),
	DefeatedColor = Color3.fromRGB(90, 90, 90),
})

-- P6-M8: the C Rank boss (GDD §8, §17.9), in GrayboxC's Boss Arena. Three telegraphed attacks
-- like the D boss, then a second phase below half health: faster, shorter rests and Rift
-- Burst, a circle under its target, so keeping away no longer keeps you safe.
EnemyConfig.RiftTyrant = table.freeze({
	DisplayName = "Rift Tyrant",
	IsBoss = true,
	MaxHealth = 1300,
	ExpReward = 320,
	Scale = 2.0,

	WalkSpeed = 10,
	ReturnWalkSpeed = 16,

	-- Like the Hollow Warden: it wakes when a player is well inside the arena (42 studs from
	-- the way in), and the arena is sealed while it fights.
	DetectRange = 30,
	LoseRange = 150,
	LeashRange = 150,
	AttackRange = 24,
	ReturnArriveDistance = 3,

	DetectSeconds = 1.2,
	TelegraphSeconds = 1.0, -- defaults; each attack has its own
	RecoverSeconds = 1.2,
	RespawnSeconds = 9999, -- never used: dungeon enemies do not respawn
	ReturnTimeoutSeconds = 8,

	-- Phase 1 (every distance from 0 to AttackRange has an attack; checked at startup).
	Attacks = table.freeze({
		table.freeze({
			Name = "Crush",
			Shape = "Box",
			Width = 11,
			Length = 10,
			MinRange = 0,
			MaxRange = 9,
			Damage = 26,
			TelegraphSeconds = 0.9,
			RecoverSeconds = 1.2,
			Weight = 2,
		}),
		table.freeze({
			Name = "Quake",
			Shape = "Circle",
			Radius = 12,
			MinRange = 0,
			MaxRange = 7,
			Damage = 32,
			TelegraphSeconds = 1.3,
			RecoverSeconds = 1.8,
			Weight = 1,
		}),
		table.freeze({
			Name = "Rampage",
			Shape = "Line",
			Width = 8,
			Length = 28,
			MinRange = 9,
			MaxRange = 24,
			Damage = 28,
			TelegraphSeconds = 1.1,
			RecoverSeconds = 1.5,
			Weight = 1,
			Dash = true,
		}),
	}),

	-- Phase 2 (ServerModules.BossPhases): from half health until it is defeated.
	Phase2 = table.freeze({
		HealthFraction = 0.5,
		WalkSpeedMultiplier = 1.25,
		RecoverMultiplier = 0.7,
		Attacks = table.freeze({
			table.freeze({
				Name = "RiftBurst",
				Shape = "Circle",
				AtTarget = true,
				Radius = 8,
				MinRange = 10,
				MaxRange = 24,
				Damage = 24,
				TelegraphSeconds = 1.2,
				RecoverSeconds = 1.2,
				Weight = 2,
			}),
		}),
	}),
	-- Its body colour in phase 2 (the telegraph colour still shows while it winds up).
	Phase2Color = Color3.fromRGB(150, 35, 60),

	Color = Color3.fromRGB(85, 40, 120),
	TelegraphColor = Color3.fromRGB(255, 130, 40),
	TelegraphAreaColor = Color3.fromRGB(255, 50, 30),
	DefeatedColor = Color3.fromRGB(90, 90, 90),
})

return table.freeze(EnemyConfig)
