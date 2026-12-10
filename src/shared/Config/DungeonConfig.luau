--!strict
--[[
	DungeonConfig
	Roblox path: ReplicatedStorage.Shared.Config.DungeonConfig (ModuleScript)
	File:        src/shared/Config/DungeonConfig.luau

	Gates and dungeon runs (GDD §5.2, §9, §29; Phase 3a). DungeonService reads it on the
	server; the client reads names for the HUD. Nothing here is secret: drop tables live in
	the server-only LootConfig (P3a-M4).

	Positions in a layout are studs, relative to the room's centre on its floor:
	  X = left (-) / right (+) when you walk in, Z = towards the entrance (+) / further in (-).
	Rooms follow each other in a straight line, joined by short corridors (GDD §9).
	P3a-M2: a room with enemies has a sealed door on its far side; the door opens when every
	enemy in the room is defeated. The first room (exit portal) must stay empty.
	P3a-M3: the last room holds the boss; defeating it clears the run.
	P4-M3: a room may have a Hint, a short line the run banner shows while the player is in it
	(the Tutorial Gate teaches attack and dodge this way).
	P4-M5: a dungeon may have PromotesTo, a Hunter rank id (RankConfig.Hunter): clearing it
	promotes each player in the run to that rank if it is their very next one (RewardService
	calls RankService:Promote, which refuses anything else).
	P5-M4: random layouts. A dungeon with MiddleRooms keeps its first and last rooms, and each
	run gets that many of the rooms between them, all different, in a random order. A room
	with Groups (and empty Enemies) gets one of its enemy groups each run. The server rolls
	once when the run opens (DungeonRules.rollRooms); everyone in the run shares the layout.
	P5-M5: special dungeons. A dungeon with Special gives each of its Gates a rule now and then:
	every Special.RollSeconds the server rolls each Gate, and with Special.Chance it gets one of
	Special.Rules (a SpecialRules key) until the next roll. The Gate's sign and card show the
	rule; a run takes the rule its Gate has when it opens, and keeps it.
	P6-M5: a dungeon may need a level (MinLevel) and a Hunter rank (MinHunterRank, a
	RankConfig.Hunter id) on top of its Power; the server checks both when the Gate is used
	(DungeonRules.checkEntry). A dungeon with UnlocksClass (a ClassConfig.Classes id) unlocks
	that class on each player's first clear, exactly once (RewardService and ClassService).
	P6-M7: GrayboxC, the C Rank dungeon (GDD §17.9): 3 of its 4 middle rooms per run, with the
	C Rank enemies (Shield Brute, Rift Caster) among the regular ones. Its Gate stands in the
	Outskirts. P6-M8: its arena holds the C boss, the Rift Tyrant (a second phase below half
	health).
	Plain data (no Roblox types), so Lune tests can check the layout.
	All numbers are starting values for playtesting.
]]

export type EnemyPlacement = {
	Type: string, -- an EnemyConfig key
	X: number,
	Z: number,
}

export type Room = {
	Name: string,
	Size: { X: number, Z: number },
	Enemies: { EnemyPlacement },
	Hint: string?, -- P4-M3: at most DungeonConfig.MaxHintLength characters
	Groups: { { EnemyPlacement } }?, -- P5-M4: one is picked per run; Enemies stays empty
}

-- P5-M5: a special dungeon rule (DungeonConfig.SpecialRules).
export type SpecialRule = {
	DisplayName: string,
	EnemySpeed: number, -- enemies' walk speed multiplier (never above MaxEnemyWalkSpeed)
	MaterialBonus: number, -- extra share of the run's materials (0.5 = +50%)
}

-- P5-M5: how often a dungeon's Gates get a special rule.
export type Special = {
	Chance: number, -- 0..1, per roll
	Rules: { string }, -- SpecialRules keys; one is picked when the roll succeeds
}

export type Dungeon = {
	DisplayName: string,
	Rank: string, -- a RankConfig.Gates key
	Rooms: { Room },
	PromotesTo: string?, -- P4-M5: a RankConfig.Hunter id
	MiddleRooms: number?, -- P5-M4: rooms picked per run from those between the first and last
	Special: Special?, -- P5-M5: special rules for this dungeon's Gates
	MinLevel: number?, -- P6-M5: the lowest level that may enter
	MinHunterRank: string?, -- P6-M5: the lowest Hunter rank that may enter (RankConfig.Hunter id)
	UnlocksClass: string?, -- P6-M5: a ClassConfig.Classes id, unlocked on the first clear
}

local DungeonConfig = {}

-- Longest room Hint (P4-M3); the client shows nothing longer.
DungeonConfig.MaxHintLength = 120

-- The Gate in the test arena and the exit portal inside a dungeon (ProximityPrompts).
DungeonConfig.Gate = table.freeze({
	-- E and gamepad X are combat buttons (InputConfig), so prompts use other keys.
	KeyboardKey = "F",
	GamepadKey = "DPadLeft",
	-- The Gate's second prompt chooses 0-2 bot companions (P3c-M1). A tap, no hold.
	-- G and the right trigger are not used by combat (InputConfig).
	BotsKeyboardKey = "G",
	BotsGamepadKey = "ButtonR2",
	EnterHoldSeconds = 0.5,
	-- Leaving ends the run, so it needs a longer hold.
	LeaveHoldSeconds = 1,
	PromptDistance = 10,
	-- The server allows this much more than PromptDistance (lag between client and server).
	DistanceSlack = 6,
	-- Players who leave appear this far in front of the Gate.
	ReturnDistance = 8,
	-- When a party leader opens the Gate, members within this distance of it come along
	-- (P3b-M2). The server adds DistanceSlack, as for the leader.
	PartyGatherDistance = 40,
})

DungeonConfig.Session = table.freeze({
	-- Runs that can exist at once in one server (each needs its own area).
	MaxSessions = 12,
	-- Where the first run's area is built: far from the test arena and off the baseplate.
	AreaOrigin = table.freeze({ X = 3000, Y = 100, Z = 0 }),
	-- Distance between two runs' areas along X.
	SlotSpacing = 800,
	-- A run that lasts longer than this ends and the players are sent back (D target: 3-5 min).
	MaxRunSeconds = 15 * 60,
	-- After the boss is defeated, the players have this long to leave before being sent out.
	ClearedCloseSeconds = 60,
	-- A player must wait this long between two Gate entries.
	EnterCooldownSeconds = 3,
	-- Longest wait for the dungeon to stream in around the player before moving them.
	StreamTimeoutSeconds = 5,
})

-- Enemies in a run get stronger with more players (GDD §8, §25; P3b-M4). Set once, when
-- the run opens, from the players who entered.
DungeonConfig.Scaling = table.freeze({
	-- Each player after the first adds this share of an enemy's base health and damage.
	HealthPerExtraPlayer = 0.6,
	DamagePerExtraPlayer = 0.1,
	-- A bot companion (Phase 3c) counts as this much of a player.
	BotWeight = 0.5,
})

-- Special dungeon rules (GDD §17.8, P5-M5). Names and numbers are placeholders.
DungeonConfig.SpecialRules = table.freeze({
	Frenzy = table.freeze({
		DisplayName = "Frenzy",
		EnemySpeed = 1.2,
		MaterialBonus = 0.5,
	}),
}) :: { [string]: SpecialRule }

-- Every this many seconds, each Gate of a dungeon with Special rolls its rule again (P5-M5).
-- A timer, not each run, so leaving and entering again does not roll a new rule.
DungeonConfig.SpecialRollSeconds = 300
-- A faster rule never makes an enemy walk faster than this: players walk at 16, so a player
-- can always walk away (P5-M5).
DungeonConfig.MaxEnemyWalkSpeed = 15

-- Downed and revive in a party run (GDD §9.1, P3b-M3).
DungeonConfig.Revive = table.freeze({
	-- A downed player is out of the run after this long unless a teammate revives them.
	BleedOutSeconds = 20,
	-- The teammate holds the revive prompt this long, this close.
	HoldSeconds = 3,
	Distance = 6,
	-- The server allows this much more distance, and a hold this much shorter (lag).
	DistanceSlack = 3,
	HoldSlackSeconds = 0.3,
	-- The reviver pays this share of their max mana, only when the revive succeeds.
	ManaCostFraction = 0.3,
	-- The revived player gets this share of their max HP back.
	HealthFraction = 0.3,
})

-- Graybox building sizes (studs).
DungeonConfig.Build = table.freeze({
	WallHeight = 16,
	WallThickness = 2,
	FloorThickness = 1,
	CorridorWidth = 12,
	CorridorLength = 16,
	-- Enemies must stand at least this far inside a room's walls.
	SpawnMargin = 4,
})

local dungeons: { [string]: Dungeon } = {
	-- Target length 3-5 minutes (GDD §29): two fights, then the boss (P3a-M3).
	-- P5-M4: each run picks 2 of the 3 middle rooms in a random order, and one enemy group in
	-- each. Every group mixes the regular enemy types (P4-M6) differently.
	GrayboxD = {
		DisplayName = "Graybox Gate",
		Rank = "D",
		MiddleRooms = 2,
		-- P5-M5: about one roll in ten makes the Gate a Frenzy Gate for the next 5 minutes.
		Special = { Chance = 0.1, Rules = { "Frenzy" } },
		Rooms = {
			{ Name = "Entry", Size = { X = 36, Z = 36 }, Enemies = {} },
			-- A small room: two enemies.
			{
				Name = "Hall",
				Size = { X = 44, Z = 48 },
				Enemies = {},
				Groups = {
					-- A grunt and a Rift Hound that charges (the P4-M6 layout).
					{
						{ Type = "Grunt", X = -8, Z = -6 },
						{ Type = "RiftHound", X = 8, Z = -12 },
					},
					{
						{ Type = "Grunt", X = -10, Z = -8 },
						{ Type = "Grunt", X = 10, Z = -8 },
					},
					{
						{ Type = "RiftHound", X = -8, Z = -10 },
						{ Type = "RiftHound", X = 8, Z = -10 },
					},
				},
			},
			-- The big combat room: grunts in front, Rift Spitters at the back that shoot over them.
			{
				Name = "Barracks",
				Size = { X = 56, Z = 60 },
				Enemies = {},
				Groups = {
					-- The P4-M6 layout.
					{
						{ Type = "Grunt", X = -12, Z = 6 },
						{ Type = "Grunt", X = 12, Z = 6 },
						{ Type = "RiftSpitter", X = -10, Z = -18 },
						{ Type = "RiftSpitter", X = 10, Z = -18 },
					},
					{
						{ Type = "Grunt", X = -12, Z = 6 },
						{ Type = "RiftHound", X = 12, Z = 0 },
						{ Type = "RiftSpitter", X = 0, Z = -18 },
					},
					{
						{ Type = "Grunt", X = -14, Z = 4 },
						{ Type = "Grunt", X = 0, Z = -4 },
						{ Type = "Grunt", X = 14, Z = 4 },
						{ Type = "RiftSpitter", X = 0, Z = -20 },
					},
				},
			},
			-- A middle-sized room: three enemies.
			{
				Name = "Guard Post",
				Size = { X = 48, Z = 52 },
				Enemies = {},
				Groups = {
					{
						{ Type = "RiftSpitter", X = -12, Z = -16 },
						{ Type = "RiftSpitter", X = 12, Z = -16 },
						{ Type = "RiftHound", X = 0, Z = -4 },
					},
					{
						{ Type = "Grunt", X = -10, Z = 0 },
						{ Type = "Grunt", X = 10, Z = 0 },
						{ Type = "RiftHound", X = 0, Z = -16 },
					},
				},
			},
			-- The boss stands in the far half, so it only wakes up when the player is well inside
			-- (its DetectRange is 30; the way in is 42 studs from it). Then the arena is sealed.
			{
				Name = "Boss Arena",
				Size = { X = 64, Z = 64 },
				Enemies = { { Type = "HollowWarden", X = 0, Z = -10 } },
			},
		},
	},

	-- P6-M7: the C Rank dungeon (GDD §17.9, §29: 5-8 minutes). Each run picks 3 of the 4 middle
	-- rooms in a random order, and one enemy group in each. Every group has a Shield Brute or a
	-- Rift Caster, so every room asks for flanking or moving out of circles.
	GrayboxC = {
		DisplayName = "Rift Hollow",
		Rank = "C",
		MiddleRooms = 3,
		-- Frenzy is allowed here too, as often as at the D Gates (P5-M5).
		Special = { Chance = 0.1, Rules = { "Frenzy" } },
		Rooms = {
			{
				Name = "Entry",
				Size = { X = 36, Z = 36 },
				Enemies = {},
				Hint = "C Rank: Shield Brutes block sword hits from the front. Rift Casters place red circles under you.",
			},
			-- A Shield Brute holds the front while ranged enemies shoot past it.
			{
				Name = "Shield Wall",
				Size = { X = 56, Z = 60 },
				Enemies = {},
				Hint = "Walk round the Shield Brute while it rests after an attack, then strike its side or back.",
				Groups = {
					{
						{ Type = "ShieldBrute", X = 0, Z = 2 },
						{ Type = "RiftCaster", X = -12, Z = -20 },
						{ Type = "RiftCaster", X = 12, Z = -20 },
					},
					{
						{ Type = "ShieldBrute", X = -10, Z = 2 },
						{ Type = "ShieldBrute", X = 10, Z = 2 },
						{ Type = "RiftSpitter", X = 0, Z = -20 },
					},
				},
			},
			-- Casters at the back, something fast in front to keep the player busy.
			{
				Name = "Caster Hall",
				Size = { X = 60, Z = 64 },
				Enemies = {},
				Hint = "A red circle under you bursts soon: step out of it. Rift Casters back away, so chase them down.",
				Groups = {
					{
						{ Type = "RiftCaster", X = -16, Z = -18 },
						{ Type = "RiftCaster", X = 16, Z = -18 },
						{ Type = "RiftHound", X = 0, Z = -2 },
					},
					{
						{ Type = "RiftCaster", X = 0, Z = -22 },
						{ Type = "Grunt", X = -12, Z = 4 },
						{ Type = "Grunt", X = 12, Z = 4 },
						{ Type = "RiftHound", X = 0, Z = -6 },
					},
				},
			},
			-- A smaller room: a Shield Brute with helpers that punish standing in front of it.
			{
				Name = "Brute Pen",
				Size = { X = 52, Z = 56 },
				Enemies = {},
				Groups = {
					{
						{ Type = "ShieldBrute", X = 0, Z = -8 },
						{ Type = "Grunt", X = -12, Z = 4 },
						{ Type = "Grunt", X = 12, Z = 4 },
					},
					{
						{ Type = "ShieldBrute", X = -10, Z = -6 },
						{ Type = "RiftHound", X = 10, Z = -10 },
						{ Type = "RiftCaster", X = 0, Z = -20 },
					},
				},
			},
			-- Ranged enemies on both sides: keep moving.
			{
				Name = "Crossfire",
				Size = { X = 60, Z = 60 },
				Enemies = {},
				Groups = {
					{
						{ Type = "ShieldBrute", X = 0, Z = 0 },
						{ Type = "RiftSpitter", X = -16, Z = -18 },
						{ Type = "RiftSpitter", X = 16, Z = -18 },
						{ Type = "RiftCaster", X = 0, Z = -22 },
					},
					{
						{ Type = "RiftCaster", X = -14, Z = -20 },
						{ Type = "RiftCaster", X = 14, Z = -20 },
						{ Type = "Grunt", X = -8, Z = 4 },
						{ Type = "Grunt", X = 8, Z = 4 },
					},
				},
			},
			-- P6-M8: the C boss, deep in the arena like at the D Gate (its DetectRange is 30; the
			-- way in is 42 studs from it). Then the arena is sealed.
			{
				Name = "Boss Arena",
				Size = { X = 64, Z = 64 },
				Enemies = { { Type = "RiftTyrant", X = 0, Z = -10 } },
				Hint = "The Rift Tyrant gets faster at half health and places circles under you. Keep moving.",
			},
		},
	},

	-- P4-M3, the first 5 minutes (GDD §29): an easy unranked Gate in the Hub. Short rooms teach
	-- attack, then dodge, then a small boss; the first clear gives the first Monster Core
	-- (LootConfig, exactly once). Names are placeholders.
	Tutorial = {
		DisplayName = "Tutorial Gate",
		Rank = "Unranked",
		Rooms = {
			{
				Name = "Entry",
				Size = { X = 32, Z = 32 },
				Enemies = {},
				Hint = "Walk through the door ahead. The portal behind you leads back to the Hub.",
			},
			{
				Name = "Sword Practice",
				Size = { X = 40, Z = 40 },
				Enemies = { { Type = "RiftImp", X = 0, Z = -8 } },
				Hint = "Attack: click, X or the Attack button. Press it three times in a row for a combo.",
			},
			{
				Name = "Dodge Practice",
				Size = { X = 44, Z = 44 },
				Enemies = {
					{ Type = "RiftImp", X = -8, Z = -8 },
					{ Type = "RiftImp", X = 8, Z = -12 },
				},
				Hint = "A red area means a hit is coming. Dodge out of it: Q, B or the Dodge button.",
			},
			-- The boss stands deep in the room: DetectRange 24, 36 studs from the way in.
			{
				Name = "Whelp's Den",
				Size = { X = 56, Z = 56 },
				Enemies = { { Type = "RiftWhelp", X = 0, Z = -8 } },
				Hint = "Defeat the boss. Watch for its red areas and dodge. E is Spin Slash.",
			},
		},
	},

	-- P4-M5: the F Rank trial (GDD §29), in front of the Hunter Association. One fight, then a
	-- trial boss in an arena like the D Rank boss's. Clearing it promotes Rank Zero hunters to
	-- F, once (RankService). It can be replayed for a little loot. Names are placeholders.
	TrialF = {
		DisplayName = "F Rank Trial",
		Rank = "F",
		PromotesTo = "F",
		Rooms = {
			{
				Name = "Entry",
				Size = { X = 32, Z = 32 },
				Enemies = {},
				Hint = "Defeat the trial boss to become an F Rank Hunter. The portal behind you leads back.",
			},
			{
				Name = "Proving Hall",
				Size = { X = 44, Z = 48 },
				Enemies = {
					{ Type = "Grunt", X = -8, Z = -6 },
					{ Type = "Grunt", X = 8, Z = -12 },
				},
				Hint = "Clear the hall. Your Monster Core helps: open the Core screen with V.",
			},
			-- The boss stands deep in the arena: DetectRange 28, 42 studs from the way in.
			{
				Name = "Trial Arena",
				Size = { X = 64, Z = 64 },
				Enemies = { { Type = "TrialSentinel", X = 0, Z = -10 } },
				Hint = "Defeat the Trial Sentinel. Its long red line is a charge: step to the side.",
			},
		},
	},

	-- P6-M5: the Class Trial (GDD §17.9, main quest 4), next to the Trainer in the Hub. Level 8
	-- and F Rank hunters only. Its rooms teach Riposte, the Duelist's passive: dodge as a hit
	-- lands, then strike back. The first clear unlocks the Duelist, once (RewardService). It
	-- can be replayed, for nothing (no farming in the Hub). Names are placeholders.
	TrialClass = {
		DisplayName = "Class Trial",
		Rank = "F",
		MinLevel = 8,
		MinHunterRank = "F",
		UnlocksClass = "Duelist",
		Rooms = {
			{
				Name = "Entry",
				Size = { X = 32, Z = 32 },
				Enemies = {},
				Hint = "Pass the trial to unlock the Duelist class. The portal behind you leads back.",
			},
			{
				Name = "Timing Hall",
				Size = { X = 44, Z = 48 },
				Enemies = {
					{ Type = "Grunt", X = -8, Z = -6 },
					{ Type = "Grunt", X = 8, Z = -12 },
				},
				Hint = "Duelists strike back: dodge just as a hit lands, then attack at once for +50% damage.",
			},
			{
				Name = "Hound Run",
				Size = { X = 48, Z = 52 },
				Enemies = {
					{ Type = "RiftHound", X = -10, Z = -10 },
					{ Type = "RiftHound", X = 10, Z = -14 },
				},
				Hint = "Rift Hounds charge in a straight line. Dodge through the charge, then hit back.",
			},
			-- The boss stands deep in the arena: DetectRange 28, 42 studs from the way in.
			{
				Name = "Duel Arena",
				Size = { X = 64, Z = 64 },
				Enemies = { { Type = "TrialSentinel", X = 0, Z = -10 } },
				Hint = "Defeat the Trial Sentinel. Dodge its charge at the last moment, then strike.",
			},
		},
	},
}
DungeonConfig.Dungeons = dungeons

return table.freeze(DungeonConfig)
