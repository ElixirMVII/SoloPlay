# VOIDRA: Rank Zero — Game Design Document (GDD)

**Document version:** 0.12.5
**Date:** December 2026
**Platform:** Roblox
**Genre:** Multiplayer Action RPG / Dungeon Crawler / Adventure
**Development approach:** Small playable prototype first, then expand
**Working title:** VOIDRA: Rank Zero (formerly SoloPlay)
**Project type:** Personal hobby project, intended for public release on Roblox

> **What changed in v0.4:** new name, signature system (Monster Cores),
> bot companions, parties and revive moved to Phase 3, setting defined.
>
> **v0.4.1 (consolidation):** the v0.4 additions (§2.1, §24–§29) are now
> merged into the earlier sections and every conflict is resolved, so no
> section overrides another. C Rank is built in Phase 6; the F Rank trial
> is built in Phase 4. See §23.

------------------------------------------------------------------------

## 1. Instructions for Claude

You are acting as a senior Roblox game designer, technical game
architect, and Luau development assistant.

Your task is to help plan and build **VOIDRA**, an original Roblox
multiplayer Action RPG inspired by the broad progression fantasy and
dungeon-hunting appeal of *Solo Leveling*. Do not copy its protected
characters, names, story, dialogue, art, or distinctive assets. Create
original worldbuilding, enemies, quests, and visual identity.

### 1.1 Developer profile and working agreement

- The developer is a **beginner** in Roblox Studio and Luau.
- Explain every step: what to click, where an object lives in Explorer,
  what each script does, and why. Do not assume prior knowledge of
  client/server, RemoteEvents, or ModuleScripts; explain them the first
  time they appear.
- Explanations to the developer are written in **Thai**. Code,
  identifiers, file names, and code comments are written in **English**.
- Workflow is **Rojo + Git** (see §15). Claude writes files in the Git
  repository; the developer pulls the changes, syncs them into Roblox
  Studio with the Rojo plugin, tests, and reports back (Output window
  logs, screenshots, or a description of what happened).
- Claude cannot open Roblox Studio. Every milestone must therefore come
  with exact setup steps and a test checklist the developer can follow.
- Keep milestones small enough to finish and test in one sitting.

### 1.2 How to work

1.  Treat this document as the current project baseline.
2.  Work in small, testable milestones (§17). Explain what each system
    does, why it is needed, where its files belong, and how to test it.
3.  Prefer maintainable, modular Luau over large monolithic scripts.
4.  Keep server authority for gameplay-critical logic. Never trust the
    client for damage, rewards, currency, mana, cooldowns, inventory
    ownership, or progression.
5.  Do not invent Roblox APIs. Verify API usage against current Roblox
    Creator Documentation when implementing (see §14.9).
6.  Before making a breaking change, explain the impact and propose a
    migration path.
7.  Keep `docs/CHANGELOG.md` and `docs/TASKS.md` (completed, pending,
    blocked) up to date as the project evolves.
8.  When providing code, specify the exact Roblox service and object
    path (and the matching Rojo file path) of each Script, LocalScript,
    ModuleScript, RemoteEvent, or RemoteFunction.
9.  Include setup steps and a test checklist with every implementation
    milestone.
10. Do not silently add major features that are not in this GDD. Suggest
    them separately.
11. If a requirement is ambiguous and materially affects architecture,
    ask a focused question before implementation. Otherwise, state a
    reasonable assumption and proceed.
12. Never commit secrets (Roblox cookies, Open Cloud API keys, webhook
    URLs, passwords). The GitHub repository is public.

### 1.3 Current status

- **Phase 0 (pre-production): complete.** Decisions are recorded in §3
  and §20.
- **Phases 1 to 3c are written and wait for Studio tests** (the developer
  asked to keep building with the recommended options). M0 Tests 1 and 3
  passed in Studio. Phase 3c (bots) was built at the developer's request
  before the Phase 3b tests (§17.6); its review draft is
  `docs/PHASE3C_REVIEW.md`. Live milestone status is in `docs/TASKS.md`;
  setup steps are in `docs/SETUP.md`; test checklists are in
  `docs/tests/`.
- **Phase 4 (vertical slice) is in progress** at the developer's request
  while the Phase 3 tests wait (§17.7). P4-M1 (the overworld graybox) is
  written: players now spawn in the Hunter Hub south of the test arena.
  P4-M2 (Hunter rank, profile version 3), P4-M3 (Tutorial Gate, first
  Monster Core), P4-M4 (Core socketing, three Cores), P4-M5 (F Rank
  trial and promotion), P4-M6 (three regular enemy types) and P4-M7
  (main quests 1–3, `QuestService`) are written. The P4-M8 review draft
  is `docs/PHASE4_REVIEW.md`; the vertical slice is complete in code and
  waits for the Studio tests (`docs/tests/P4-M8.md`: a new player's first
  session from spawn to the third quest).
- **Phase 5 has started** at the developer's request while the Phase 1–4
  tests wait (§17.8). P5-M1 (Gold and selling at the Market, profile
  version 4), P5-M2 (Core crafting at the Forge), P5-M3 (Core quality
  and re-rolls, profile version 5), P5-M4 (random room order and enemy
  groups in D runs), P5-M5 (the Frenzy special dungeon), P5-M6
  (movement sanity checks, `MovementService`) and P5-M7 (Studio load
  test tools: DevCommands `stats`, `DungeonService:DevOpenRun`) are
  written. P5-M8 (daily quests) is **skipped for now**: no playtest has
  shown that the core loop is fun yet (§17.8). The P5-M9 review draft is
  `docs/PHASE5_REVIEW.md`; **Phase 5 is complete in code** and waits for
  the Studio tests (`docs/tests/P5-M9.md`: the economy loop from a D run
  to a crafted Core, saves after a rejoin).
- **Phase 6 is planned** (§17.9) with the developer: one class first (the
  Duelist), unlocked by main quest 4 and a class trial, changed for free
  at a Trainer in the Hub; levels to 20; the C Rank dungeon. Phase 7 is
  outlined (§17.10). The developer asked to start Phase 6 while the
  Phase 1–5 tests wait.
- **Phase 6 is complete in code** and waits for the Studio tests
  (`docs/tests/P6-M10.md`: the Class Trial, the Trainer's checks, a C
  loop to the Bastion Core, saves after a rejoin). The P6-M10 review
  draft is `docs/PHASE6_REVIEW.md`. Phase 7 (§17.10) is outlined only and
  is detailed after the Phase 1–6 tests and a first playtest.
- P6-M1 (class framework and the Trainer:
  `ClassService`, profile version 6, everyone starts as Hunter) is
  written. P6-M2 (level cap 20), P6-M3 (the Duelist's Riposte) and
  P6-M4 (Skill 2: the Duelist's Lunge) are written: the Duelist's kit
  is complete. P6-M5 (the Class Trial Gate in the Hub and main quest 4)
  is written: players unlock the Duelist in play now, once, by the
  trial's first clear. P6-M6 (two C Rank enemies: the Shield Brute and
  the Rift Caster, in the test arena for now) and P6-M7 (the C Rank
  dungeon `GrayboxC` and its Gate in the Outskirts, minimum Power 350)
  and P6-M8 (the C boss, the Rift Tyrant, the first boss with a second
  phase) and P6-M9 (C loot: Rift Crystal, Rare items with a bonus stat,
  the Bastion Core; main quest 5) are written, then the P6-M10 review.
- **Phase 7 has started** (§17.10, detailed in v0.12.0) under the
  developer's standing instruction, while the Phase 1–6 tests wait. The
  code milestones come first, in order of risk: P7-M1 (persistence
  failures) → P7-M2 (anti-exploit) → P7-M4 (UI polish) → the code part of
  P7-M3 (mobile performance). P7-M5 to P7-M10 need the developer. P7-M1
  is written: a failed leave save is kept and tried again, and a player
  who comes back to the same server gets their newest data back
  (`docs/tests/P7-M1.md`). P7-M2 is written: flying and walking through
  walls are pulled back, attacks and revives check the position first,
  and every remote that changes a profile is fuzzed (`docs/tests/P7-M2.md`).
  P7-M4 is written: messages wait their turn on one line, a quest log
  and a Settings screen (`docs/tests/P7-M4.md`). The code part of P7-M3
  is written: an audit of every per-frame loop and effect, a limit on
  damage numbers, and a frame rate readout for the phone test
  (`docs/tests/P7-M3.md`). Every code milestone of Phase 7 is now
  written; P7-M3's phone test and P7-M5 to P7-M10 wait for the developer.
  Claude's part of P7-M10 is drafted: the Phase 7 review
  (`docs/PHASE7_REVIEW.md`, no new bugs found) and the launch checklist
  (`docs/RELEASE_CHECKLIST.md`). The code part of P7-M5 is written while
  the developer has no time to test: climbing a TrussPart (or a part
  tagged `Climbable`) is no longer pulled back as flying, and sounds are
  supported (`SoundController`, silent until the developer adds sound ids
  with `docs/SOUNDS.md`; `docs/tests/P7-M5.md`).

------------------------------------------------------------------------

## 2. High Concept

VOIDRA is a modern-fantasy multiplayer Action RPG with dark-fantasy undertones in which players
become hunters, enter dangerous dungeons through gates, defeat monsters
and bosses, collect equipment, complete quests, and steadily improve
their characters.

The central player fantasy is:

> Become stronger through effort, discover increasingly dangerous
> challenges, and earn access to places and enemies that were once
> beyond your ability.

The game should emphasize:

- **Growth:** character power increases in clear, satisfying ways.
- **Discovery:** new dungeons, enemies, equipment, and secrets are
  revealed over time.
- **Challenge:** players prepare, learn enemy patterns, and cooperate to
  overcome difficult encounters.
- **Replayability:** dungeon runs provide useful rewards and reasons to
  return.

The game should have its own original setting, characters, factions,
story, and mechanics.

### 2.1 Identity and Setting
- **Rank Zero:** every player starts as an unranked Hunter, below E
  Rank, and climbs from there. It is a story status, not a dungeon rank.
- **Signature system:** Monster Cores (§24).
- **Experience goal:** easy to enjoy casually, including for younger
  players; deeper play (builds, cores, enemy patterns) adds more fun.
- **Memorable for:** combat, progression, varied dungeons, builds, and
  the Monster Core system.
- **Setting:** modern-day world where Gates appear (mainly Modern
  Fantasy), with dark-fantasy gods working behind the scenes. Dark tone
  must stay suitable for a young audience.

------------------------------------------------------------------------

## 3. Product Direction and Approved Design Decisions

| Category | Decision |
|---|---|
| Platform | Roblox |
| Genre | Multiplayer Action RPG / Adventure / Dungeon Crawler |
| Audience | Public release (start testing with friends) |
| Devices | **PC and Mobile with equal priority** from Phase 1; controller supported through the input layer |
| Player mode | Multiplayer co-op, no PvP |
| Server size | 12 players per server (initial value, tune after testing) |
| Party size | 1–4 players for instanced content, same-server parties only |
| Combat | Hybrid Combat: real-time action + **soft target lock** |
| First weapon | **One-handed sword**, 3-hit basic combo |
| Dodge | **Short dash with brief invulnerability (i-frames)** and a cooldown |
| Skill resource | **Mana + cooldown** |
| First skill | **Spin Slash** – circular area attack around the player |
| Camera | Third person, over-the-shoulder |
| Death (dungeon) | **Downed state; party members can revive.** Revive costs mana. Whole party downed = run failed. Solo without bots: HP 0 = run failed |
| Death (overworld) | Respawn at the Hub, no penalty (MVP) |
| Bots | Optional bot companions for players without a party (up to 2, one-player runs only); true solo also allowed (§25) |
| Signature system | Monster Cores socketed into the weapon (§24) |
| Hunter rank | Zero → F → … → SSS → Absolute Zero; separate from Level; promotion by trial boss (§29) |
| Dungeon ranks | D (lowest Gate) in Phase 3, C in Phase 6, higher ranks after release testing (§29) |
| Gate entry | Minimum **Power** per Gate rank, calculated by the server for every party member (§29) |
| Tone | Suitable for younger players; dark elements stay mild |
| Class system | Shared baseline; classes unlock later |
| World structure | Open World + instanced Dungeons (same-server sessions first) |
| Phase order | **Dungeon loop (graybox) before the Open World build** |
| Art direction | Original Modern Fantasy with Dark Fantasy elements |
| Progression | Character levels, attributes, skills, equipment, class unlocks |
| Business model | Free-to-play; optional cosmetics later; no pay-to-win |
| Dev workflow | **Rojo + Git**; map/terrain lives in the place file |

**Scope rule:** "Open World" describes the long-term world structure,
not a requirement to build a huge seamless map in the first milestone.
The first playable version uses one compact overworld zone connected to
a small dungeon instance. Keep world content data-driven so more regions
can be added later.

------------------------------------------------------------------------

## 4. Core Gameplay Loop

1. Spawn in the shared Open World / safe settlement (Hunter Hub).
2. Explore, discover points of interest, accept quests, and meet other
   players.
3. Improve equipment, socket a Monster Core, and raise Power.
4. Enter an overworld encounter or a Gate whose minimum Power the party
   meets (solo players may bring bots).
5. Fight using Hybrid Combat: movement, sword combo, dodge, soft target
   lock, and mana-based skills.
6. Complete objectives and defeat enemies or a boss. Revive downed party
   members.
7. Receive server-validated EXP, currency, materials (magic stones,
   monster remains), and possible equipment.
8. Return to the world, allocate progression, craft or sell materials,
   take Hunter rank trials, and unlock new challenges.
9. At a later milestone, meet class-unlock requirements and choose a
   class specialization.

The loop must work for a solo player while rewarding cooperative play.
The first short play session should teach movement, combat, exploration,
and one meaningful reward.

------------------------------------------------------------------------

## 5. World Structure

The long-term structure combines a shared overworld with isolated
dungeon sessions. Do not attempt a huge seamless world in the MVP.

### 5.1 Open World

The Open World is the main exploration and social space. It may contain:

- A compact settlement / Hunter Hub with NPCs and services (safe zone,
  no combat)
- Traversable wilderness and enemy encounter areas
- Quest givers and discoverable points of interest
- Dungeon gates
- Resource nodes or world activities (later)
- Clearly communicated safe areas and combat-enabled areas

For the first vertical slice, build one small connected region with one
settlement and one nearby combat/exploration area. Avoid world streaming
complexity beyond Roblox's default `StreamingEnabled` behavior until
profiling shows a need.

**P4-M1 implementation (graybox, placeholder names).**
`Workspace.Overworld` is a Rojo model (`src/world/Overworld.model.json`,
generated by `tools/gen_overworld.py`) south of the test arena:

| Part | Where (studs) | What |
|---|---|---|
| Path | x −8..8, z 71..100 | from the test arena's new south doorway to the Hub |
| Hunter Hub | x −60..60, z 100..220 | safe zone and spawn (`HubSpawn`); fenced; graybox Hunter Association, Market, Forge, houses (no NPCs yet) |
| Road | x 61..100, z 152..168 | from the Hub's east gap to the Outskirts |
| Outskirts | x 100..340, z 40..280 | combat area behind cliffs: rocks, trees, 6 respawning Grunts in three groups, the D Rank Gate in the far corner; P6-M7: the C Rank Gate on the same east side, 100 studs north |

- Areas are invisible, unrotated boxes in `Overworld/Areas` with an
  `AreaName` and a `Safe` attribute. `WorldService` reads them once and
  sets the player attributes `AreaName` and `SafeZone` five times a
  second; the HUD shows the area's name and "Entering …".
- In a safe area nobody fights. The server checks the character's
  position at that moment: `CombatService` refuses `BasicAttack` and
  `Skill1` (Reason `SafeZone`; dodging is allowed), and enemies neither
  notice, chase nor hit a player there, so a chasing enemy gives up when
  the player reaches the Hub. The client skips attacks it knows would be
  refused.
- Every player spawns and respawns at `HubSpawn`
  (`Player.RespawnLocation`).
- The overworld shares the open-world context with the test arena
  (`CombatConfig.DefaultContextId`, `"TestArena"`); dungeon runs keep
  their own (§14.5).

### 5.2 Dungeon Instances

Dungeons are separate sessions for a solo player or a party of up to
four players, isolated from unrelated parties, with a clear start,
objective flow, boss encounter, reward phase, and exit.

Dungeon flow:

1. Player or party leader interacts with a gate (`ProximityPrompt`). A
   player without a party chooses true solo or up to 2 bots.
2. Server validates party membership, distance to the gate, capacity,
   and the Gate's minimum Power for every party member (bots excluded).
   A Gate may also need a level and a Hunter rank (P6-M5: the Class
   Trial needs level 8 and F Rank), checked the same way.
3. Server creates a dungeon session with a unique `SessionId` and clones
   a dungeon template from `ServerStorage` into
   `Workspace.Runtime.DungeonSessions`, far away from the overworld.
4. Server requests streaming around the dungeon spawn
   (`Player:RequestStreamAroundAsync`) and then moves the players in.
5. Server controls enemy state, objectives, boss state, downed/revive
   state, and completion.
6. Server validates and grants rewards exactly once per player per
   session.
7. Players return to the gate area in the overworld. The session is
   destroyed and cleaned up when empty or finished.

**Architecture decision:** Use a dungeon instance inside the same server
for the MVP. Consider separate Places and `TeleportService` only when
isolation, scale, or session management justifies the complexity.

**Phase 3a implementation (v0.6.0, P3a-M1):**
- The Gate and the dungeon exit are `ProximityPrompt`s (key F, gamepad
  D-pad left, because E and gamepad X are combat buttons; hold 0.5 s to
  enter, 1 s to leave). Roblox fires `Triggered` on the server with the
  player, so solo runs need no `DungeonRequest` remote. The server checks
  rate limit, loaded profile, not already in a run, alive, distance to
  the Gate, a 3 s entry cooldown, the rank's minimum Power and a free
  area (`DungeonRules.checkEntry`).
- The graybox layout is built in code (`DungeonBuilder`) into
  `Workspace.Runtime.DungeonSessions`, one area per run, 800 studs apart,
  starting at X 3000 (off the baseplate). Templates in `ServerStorage`
  replace it when real art exists.
- A run's id is its `ContextId` (§14.5). Players enter with full HP and
  mana. A run ends exactly once (`DungeonRules.nextState`): exit
  ("Left"), death ("Failed", §9.1), leaving the game ("Disconnected") or
  a 15-minute limit ("TimedOut"; the D target is 3–5 minutes; a cleared
  run closes on its own 60 s timer instead). Living players return in
  front of the Gate; a dead player respawns at the spawn. The area and
  its enemies are removed.
- If any enemy of the layout cannot be spawned, the run is cancelled
  ("The Gate could not open"), so a broken layout never gives an easy or
  free clear.
- Up to 12 runs at once per server (one per player in Phase 3a).

### 5.3 Future World Expansion

Add new regions, dungeons, elite zones, raid arenas, and world bosses
only after the first overworld-to-dungeon loop is stable. World design
should be expandable through configuration and reusable environment
modules.

------------------------------------------------------------------------

## 6. Player Progression and Unlockable Classes

### 6.1 Level and Experience

Players earn EXP from server-validated activities such as defeating
enemies, completing quests, exploring milestones, and finishing
dungeons.

Initial prototype target:

- Level range: 1–10 (Phase 2); 1–20 from P6-M2
- Configurable EXP curve
- Level-up feedback
- Stat points granted on level-up

Keep balance values in configuration modules. The server owns all
progression changes.

P2-M2 implementation (values in `ProgressionConfig`, tuned after
playtests):

- EXP to the next level: 100, 150, 220, 300, 400, 520, 660, 820, 1000
  (levels 1→10). Extra EXP carries over; several levels can be gained at
  once. At the max level EXP stays at 0.
- P6-M2: the cap is **20**. EXP for 10→11 … 19→20: 1200, 1400, 1650,
  1900, 2200, 2500, 2850, 3200, 3600, 4000 (24,500 more; 28,670 in all
  from level 1). A level 10 save keeps its level and earns towards 11
  from 0 EXP; no migration is needed. Each level still gives 3 stat
  points (57 at level 20) and +5 max mana; Power keeps its formula.
- Enemies have an `ExpReward` in `EnemyConfig` (Grunt 40, training
  dummies 0 so they cannot be farmed). Every player who damaged the
  enemy during its current fight gets the full reward exactly once when
  it is defeated. Damage done before the enemy returned home and healed
  does not count, and players who left get nothing.
- Each level-up gives 3 stat points (spent in P2-M3) and +5 max mana,
  and refills mana.
- `Level`, `Exp` and `StatPoints` are player attributes set only by the
  server, like `Mana` (§7.2); the saved profile is the truth.

### 6.2 Attributes

| Attribute | Effect (P2-M3 starting values, in `ProgressionConfig.Attributes`) |
|---|---|
| STR | Sword (basic attack) damage +3% per point |
| VIT | Max HP +5 per point (100 at 0 VIT) |
| AGI | Dodge cooldown −2% per point, at most −25% (decided v0.5.2) |
| INT | Skill damage +3% per point |

Max mana and mana regeneration scale with **level** in the MVP, not with
an attribute, to avoid stacking several effects on INT.

P2-M3 implementation:

- Damage after a bonus is rounded to a whole number.
- **AGI = dodge cooldown**, not attack speed. Attack speed would change
  the combo timing that the client predicts and the server checks
  (`ComboRules`) and the animation speed, and it would overlap with STR
  (both raise damage per second). Dodge cooldown gives AGI its own,
  defensive role. The cap keeps dodge spam from making the player
  untouchable (i-frames last 0.3 s plus up to 0.15 s for ping).
- Players spend points in the character screen (`StatsController`,
  key C, D-pad down, or the "Stats" button). Each request goes through
  the `AttributeRequest` remote and is checked on the server: rate
  limit, argument count, profile loaded, known attribute, whole amount
  1–10, enough points.
- Spent + unspent points must equal `(level − 1) × 3`; the server
  repairs saved data that does not match (for example after a config
  change) and logs it.
- Players cannot take points back yet (§20.2). A server-only
  `ProgressionService:ResetAttributes` exists for testing.

### 6.3 Class Unlock System

All players begin with a common baseline. Classes become available
later through progression milestones, quests, trials, or other in-world
requirements.

Design principles:

- Early game must be enjoyable before a class is unlocked.
- Class unlocks should feel earned and understandable.
- A class should meaningfully change playstyle, not only provide larger
  numbers.
- Do not permanently lock a player into a class without a clearly
  designed respec policy.
- Keep class definitions data-driven so new classes can be added without
  rewriting core combat.

Full class roster, class quests, and advanced class trees are post-MVP
(Phase 6).

**Planned class roster (v0.11.0).** The developer asked whether players
should pick from many classes (assassin, swordsman, tank, mage, archer,
greatsword or axe, healer). That is the long-term roster. Classes are
built **one at a time**, cheapest and most tested first, so each one can
be tested and balanced before the next. Everyone starts as a Hunter
(sword) and chooses a class later at the Trainer in the Hub. All names
are placeholders:

| Class (role) | Weapon | Idea | Cost to build | When |
|---|---|---|---|---|
| Duelist (swordsman) | One-handed sword | Riposte after a well-timed dodge; Lunge | Low: same weapon, Cores and animations | Phase 6 (§17.9) |
| Vanguard (tank) | Sword and shield | Guard, pull enemies onto itself | Medium: enemy target choice changes | After Phase 6 playtests |
| Berserker (greatsword or axe) | Two-handed | Slow, heavy hits that break guards | Medium: new weapon, combo timing and animations | After Phase 6 playtests |
| Shade (assassin) | Daggers | Fast hits, bonus damage from behind | Medium: new animations | After Phase 6 playtests |
| Ranger (archer) | Bow | Ranged shots | High: aiming on phones, server-checked projectiles, Cores reworked for ranged attacks | After release testing |
| Arcanist (mage) | Staff | Spells, INT first | High: like the Ranger, plus spell effects | After release testing |
| Cleric (healer) | Mace or staff | Heals and shields allies | High: healing, party balance; solo players need another way to play | Last |

The order after the Duelist is decided by playtests. Before a ranged class,
Core effects move to class-agnostic triggers (basic attack, skill, dodge).

### 6.4 Hunter Rank and Power

- **Hunter rank** (Zero → F → E → …) is a separate progression from
  Level. Promotion requires clearing a server-validated trial boss
  (§29). The rank system and the F Rank trial are built in Phase 4.
- **Power** is one number the server calculates from level, attributes,
  equipment, socketed Core, and skills. It is used for Gate entry (§29)
  and shown on the HUD. The formula is defined in Phase 2 and must give
  a new character at least the D Rank minimum.
- P2-M5 formula (weights in `ProgressionConfig.Power`, tuned later):
  `Power = 100 + 20 × (level − 1) + 5 × spent attribute points
  + 5 × Attack + 5 × Defense`. Unspent points do not count. A new
  character has 100 (D minimum); a level-10 character with every point
  spent and the best Phase 2 items has 455 (above C 350). Monster Cores
  and skills join the formula when they exist. `PowerService` keeps the
  result in the server-set `Power` player attribute; the HUD and the
  character screen show it.
- P4-M2 Hunter rank: the ranks are listed lowest first in
  `RankConfig.Hunter` (ids `Zero`, `F`, `E`, … `SSS`, `AbsoluteZero`;
  shown as "Rank Zero", "F Rank", …, "Absolute Zero"). The rank is saved
  in the profile (`HunterRank`, version 3). `RankService` repairs a saved
  rank the config does not know to Rank Zero, copies the rank to the
  `HunterRank` player attribute, and promotes only to the very next rank
  (`RankRules.checkPromotion`), so the same promotion can never happen
  twice. The F Rank trial (P4-M5) calls `RankService:Promote`; no remote
  reaches it. The HUD shows the rank above the status panel and
  "Promoted to F Rank!"; the character screen shows it before the level.
- P4-M4 Core Power: the socketed Monster Core adds its `Power` from
  `CoreConfig` (20 for each of the first three Cores) through
  `CoreRules.power`; an empty socket adds 0. A new character with the
  Echo Core socketed has 120. `PowerService` watches the server-set
  `Core` player attribute.

------------------------------------------------------------------------

## 7. Hybrid Combat System

Combat is real-time and action-oriented, with a soft target lock and
skill targeting. The player stays in control of movement and timing;
target lock helps attacks behave consistently.

### 7.1 Core Actions (Phase 1)

| Action | Description | Resource | Initial tuning (CombatConfig) |
|---|---|---|---|
| Basic Attack | One-handed sword, 3-hit combo chain | none | each hit has a short recovery; the next hit within ~0.6 s after it continues the combo; input buffered ~0.2 s; per-hit damage in config |
| Dodge | Short dash in movement direction (or backwards if standing still) with i-frames; can cancel an attack's recovery | cooldown | ~0.3 s i-frames, ~1 s cooldown, ~12 studs |
| Skill 1 – Spin Slash | Circular area attack around the player | mana + cooldown | ~30 mana, ~6 s cooldown, radius ~10 studs |
| Lock Target | Toggle soft lock on the best target | — | acquire range ~50 studs, auto-release ~60 studs |
| Cycle Target | Switch to the next valid target while locked | — | — |

All numbers are starting values to be tuned during playtesting. Combat
feel rules are in §26: mashing Attack is enough for D Rank; timing and
skills pay off at higher ranks.

Later (not Phase 1): heavy/charged attack, block/guard, more skills,
ultimate ability.

M6 implementation:
- Dodge: the dash is client movement (Roblox characters move on the
  player's device), 12 studs in 0.2 s, horizontal only. The server owns
  the i-frames: 0.3 s from when it accepts the dodge, plus the player's
  ping capped at 0.15 s. Enemy hits during i-frames do no damage and the
  player sees "Dodged!". A dodge ends the current combo.
- Spin Slash: damage 25 to every enemy within 10 studs in the player's
  context.
- Cooldowns are kept on the server. Their end times are shared with the
  client as player attributes (`DodgeReadyAt`, `Skill1ReadyAt`) in
  `workspace:GetServerTimeNow()` time, so the HUD matches the server.

### 7.2 Mana

- Mana is **server-owned**. The server deducts mana when it accepts a
  skill and regenerates mana over time.
- The client shows a mana bar from replicated values and may predict the
  bar locally, but the server's value is authoritative.
- Basic attacks and dodge do not cost mana.
- M6 implementation: max 100 (+5 per level from P2-M2, §6.1), +5 per second, stored in the player's
  `Mana` / `MaxMana` attributes (set only by the server; a client that
  changes its own copy changes nothing). With one skill, regeneration
  during the cooldown equals the cost, so mana matters once more skills
  exist.

### 7.3 Soft Target Lock

- Locking does **not** take over the camera. The player keeps full
  camera control.
- While locked, the character turns to face the target, and attacks and
  skills are oriented toward it.
- Target selection: alive, within range, inside the camera's forward
  cone, in the player's current context (same dungeon session or the
  overworld), and not blocked by walls where appropriate.
- Automatic release when the target dies, moves out of range, is lost
  from view for a short time, or stops existing on the client (streamed
  out).
- Clear target indicator on the locked enemy.
- PC: middle mouse or `Z`; mobile: on-screen Lock button; controller:
  `R1`. Full bindings are in §7.7.
- A hard-lock camera mode may be added later as an optional setting, but
  it is not in the MVP.
- M4 implementation: the camera cone is ±40° (±75° for Cycle Target),
  acquire range 50, release range 60, release after 1.5 s hidden behind
  a wall. Cycle Target moves to the next enemy on the right and wraps.
  While locked, the character's automatic turning is switched off and
  the character faces the target, so moving sideways circles it. Values
  are in `CombatConfig.Lock`; rules in `Shared.Combat.TargetSelection`.

### 7.4 Third-Person Camera

Third-person, over-the-shoulder camera built on Roblox's default camera
(`Humanoid.CameraOffset` plus an optional mouse-lock mode on PC). Keep
the default camera's wall collision. Do not replace the default camera
system in the MVP. Tune distance, shoulder offset, and sensitivity on
both PC and mobile.

M1 implementation: `Humanoid.CameraOffset` turns with the character, so a
sideways (shoulder) offset would swing left and right whenever the
character turns. M1 therefore lifts the focus slightly (Y only) and uses
Roblox's built-in **Shift Lock** for the over-the-shoulder view on PC.
Whether to add an always-on shoulder view is decided after the M1
playtest (§20.2). Values live in `CameraConfig`.

### 7.5 Server-Authoritative Combat

- Client handles input, camera, target-lock presentation, and immediate
  local animation/VFX.
- Client sends **intent only**: `CombatAction:FireServer(actionName,
  targetId?)`. It never sends damage, hit lists, positions of targets, or
  "cooldown finished".
- Server validates: payload types (including NaN/infinity), action
  whitelist, character state (alive, not downed), combo cadence,
  cooldown, mana, target validity (exists, alive, same context, within
  range with tolerance).
- Server performs hit detection itself with spatial queries in front of
  or around the attacker's server-side position (`OverlapParams` +
  `GetPartBoundsInBox` / `GetPartBoundsInRadius`). The `targetId` is
  only an aim hint for orientation and single-target skills.
- Server calculates damage and updates authoritative health.
- Every remote has per-player rate limiting.
- Dodge i-frames: the server opens the invulnerability window when it
  accepts the dodge request, with a small capped allowance for player
  latency (`Player:GetNetworkPing()`).
- Dodge may cancel attack recovery (§26). The server accepts it, ends the
  attack, and never undoes a hit it has already resolved.
- The input buffer (~0.2 s) is client-side only; the server still checks
  combo cadence.

### 7.6 Combat Feel vs Latency

- Play attack animations and swing VFX on the client immediately; show
  damage numbers and hit reactions when the server confirms.
- Enemy attacks use readable telegraphs of at least ~0.4–0.6 s so players
  on mobile networks can dodge.
- Test with simulated network lag in Studio before tuning.

### 7.7 Input Bindings (decided in M2)

| Action | Keyboard / mouse | Controller | Touch button |
|---|---|---|---|
| Basic Attack | Left mouse | `ButtonX` (PS: Square) | Attack |
| Dodge | `Q` | `ButtonB` (PS: Circle) | Dodge |
| Skill 1 | `E` | `ButtonY` (PS: Triangle) | Skill |
| Skill 2 (P6-M4; only for a class that has one) | `R` | right trigger `R2` | the skill's name (left of Attack), hidden otherwise |
| Lock Target | Middle mouse or `Z` | `R1` | Lock |
| Cycle Target | `X` | `L1` | Next |
| Stats screen (P2-M3) | `C` | D-pad down | "Stats" button |
| Bag (P2-M4) | `B` | D-pad right | "Bag" button |
| Gate / exit prompt (P3a-M1) | hold `F` | hold D-pad left | tap and hold the prompt |
| Party screen (P3b-M1) | `P` | `L2` | "Party" button |
| Core screen (P4-M4) | `V` | press the left stick (`L3`) | "Cores" button at the top of the bag |

- Keys Roblox already uses are left alone: movement, `Space` (jump),
  `Shift` (Shift Lock), `I`/`O` and the mouse wheel (zoom), `Tab`, `/`,
  `Esc`, `1`–`9` and `` ` ``; on a controller, `ButtonA` (jump) and the
  right-stick click (camera zoom). The right-stick click was the first
  idea for Lock Target (§7.3); `R1` is used instead to avoid that clash.
- Touch buttons sit in the bottom-right corner for the right thumb,
  clear of Roblox's jump button and the thumbstick, and are shown only
  while the player is using touch.
- Later: Phase 3b revive and other `ProximityPrompt` interactions must
  not use `E` (Skill 1); use `F` or another free key.
- All bindings live in `InputConfig`; combat code only sees action
  names.

------------------------------------------------------------------------

## 8. Enemies and Bosses

### MVP content

- One regular enemy type in Phase 1, expanding to three by the end of
  Phase 4
- One boss (Phase 3)

Enemy behavior should be simple and reliable before becoming
sophisticated.

Basic AI states: Idle → Detect target → Chase → Attack (telegraph) →
Recover → Return to spawn → Defeated.

Technical rules:

- Enemies are server-owned: call `SetNetworkOwner(nil)` on enemy parts so
  clients cannot move or fling them.
- One central server AI loop updating all enemies at a controlled rate
  (about 5–10 times per second), not one script per enemy.
- Each enemy has a server-assigned `CombatantId` and `ContextId`
  (attributes) and an entry in the server's combatant registry.
- Health and state are replicated with attributes; clients only read
  them.
- The "Defeated" transition happens exactly once per death.
- Dungeon enemies scale with the number of players; each bot counts as a
  partial player (`DungeonConfig`, §25). P3b-M4 (v0.7.3): each player
  after the first adds 60% of an enemy's base health and 10% of its
  damage (`DungeonConfig.Scaling`, `DungeonRules.enemyScale`); a bot
  counts as half a player. Set once when the run opens, from the players
  who entered, so a player leaving does not weaken the enemies.
- Bot companions (§25) run in the same central AI loop and follow the
  same `ContextId` rules.

Bosses use a small number of clearly telegraphed attacks. Prioritize
readable behavior, fair hitboxes, and reliable multiplayer
synchronization over complex AI.

M5 implementation (Grunt, the Phase 1 enemy):

- States in `ServerModules/EnemyBrain`: Idle, Detect (a "!" for 0.5 s),
  Chase, Telegraph (orange body and a red area on the ground where the
  hit will land, 0.6 s), Recover (1 s), Return, Defeated (respawn after
  6 s). The attack area is fixed when the telegraph starts, so stepping
  out of it avoids the hit.
- Return: the grunt gives up when the target is more than 45 studs away
  or it is pulled 55 studs from its spawn. It ignores players on the way
  home and is healed when it arrives; if stuck for 8 s it is moved home.
  Since P3c-M2, when its target is lost while chasing or after an attack
  (a teammate or bot went down or left), it turns to whoever hit it or
  the nearest visible fighter within 30 studs instead, as long as it is
  within 55 studs of its spawn; only with nobody else does it go home.
- Graybox body built in code (`ServerModules/EnemyFactory`), a Humanoid
  for walking, no animations yet. It walks straight at its target (no
  pathfinding), so it can get stuck behind obstacles.
- Values are in `EnemyConfig.Grunt`.

P3a-M3 implementation (Hollow Warden, the D Rank boss):

- Same brain and AI loop as the Grunt, with an `Attacks` list in
  `EnemyConfig.HollowWarden`: each attack has a shape (Box, Circle or
  Line), the range it is used at, damage, and its own telegraph and
  recover times (`EnemyBrain` reads them through `State.Duration`).
- Attacks: **Cleave** (box 10×9 in front, 0–8 studs, 0.8 s warning),
  **Slam** (circle of radius 11 around it, 0–7 studs, 1.2 s) and
  **Charge** (strip 7×26, 8–22 studs, 1.0 s; after the hit it dashes
  along the strip, stopping at the target's distance and before walls
  and doors). It picks by range and weight and avoids repeating the last
  attack when another fits (`ServerModules/EnemyAttacks`). At startup the
  server warns if the attacks leave any distance up to `AttackRange`
  uncovered.
- 700 HP, 150 EXP, 1.8× grunt size, never respawns. It wakes only when a
  player is well inside the arena (detect range 30 studs, placed so that
  the player is at least 12 studs past the doorway); waking seals the
  arena behind the players (`EnemyEngaged` → `DungeonService`), so the
  fight cannot be reset by walking out. The HUD shows a boss health bar
  read from the boss model's attributes.
- Defeating it clears the last room and so the run (§9). Solo HP 0 fails
  the run (§9.1); a new run builds a new boss at full health.

P4-M3 implementation (Tutorial Gate enemies, placeholder names; dungeon
only, they never respawn):

- **Rift Imp** (`EnemyConfig.RiftImp`): the Grunt's brain with 60 HP,
  6 damage, 20 EXP and a 1.0 s telegraph (Grunt 0.6 s), so a new player
  has time to see the red area and dodge.
- **Rift Whelp** (`EnemyConfig.RiftWhelp`, boss): the Hollow Warden's
  three kinds of attack, weaker and slower: Swipe (box 8×7, 0–7 studs,
  1.0 s), Stomp (circle radius 9, 0–6, 1.4 s), Pounce (line 6×20, 7–18,
  1.3 s, dash). 300 HP, 80 EXP, detect range 24.

P4-M5 implementation (F Rank trial boss, placeholder name; dungeon only):

- **Trial Sentinel** (`EnemyConfig.TrialSentinel`, boss): between the
  Rift Whelp and the Hollow Warden. Sweep (box 10×8, 0–8 studs, 0.9 s,
  16 damage), Shockring (circle radius 10, 0–7, 1.2 s, 20), Lunge (line
  7×22, 8–20, 1.1 s, 18, dash). 500 HP, 120 EXP, 1.6× grunt size, detect
  range 28.

P4-M6 implementation (three regular enemy types, placeholder names;
they respawn after 8 s in the Outskirts and appear in the D Rank Gate):

- **Rift Spitter** (`EnemyConfig.RiftSpitter`, ranged): Bolt (line 3×30,
  7–26 studs, 0.9 s, 12 damage) is a **Shot**: the server cuts the strip
  at the first wall or door (`EnemyAttacks.shotLength`, a raycast when
  the telegraph starts), and an orange bolt flashes along it for 0.15 s
  when it hits. Swat (box 6×6, 0–7, 0.7 s, 8) up close. It only starts
  an attack when it can see its target (`NeedsSightToAttack`; the
  perception's `TargetVisible`, one raycast while chasing within attack
  range); otherwise it keeps walking closer. During Recover it steps
  back while the target is within 10 studs (`RetreatRange`,
  `EnemyBrain.shouldRetreat`), so the player has to close the gap
  between shots. 70 HP, 35 EXP, detect range 32, walk speed 11.
- **Rift Hound** (`EnemyConfig.RiftHound`, fast charger): walk speed 15
  (players 16), detect range 34. Charge (line 5×20, 6–16 studs, 0.7 s,
  14, dash: it charges along the strip and stops at the target's
  distance and before walls) and Bite (box 5×6, 0–6, 0.5 s, 10). 90 HP,
  35 EXP.
- Both use the existing `Attacks` list (§8, P3a-M3), so bots step out of
  their red areas through `EnemyService:DangerAt` with no change.
  `EnemyService` now spawns any non-boss fighter from an `EnemySpawns`
  marker (it warns about unknown or boss types) and logs the count per
  type.
- Placement: Outskirts — a Spitter next to the middle rock, a Spitter
  near the D Gate (more than 32 studs from where players come out), two
  Hounds in the open field to the left of the way in. D Rank Gate — Hall:
  Grunt + Rift Hound; Barracks: two Grunts in front, two Rift Spitters
  behind them.

P6-M6 implementation (two C Rank enemies, placeholder names; they
respawn after 10 s; only in the test arena until the C Rank dungeon,
P6-M7, and never in the Outskirts; P6-M10: they stay in the test arena
for the Studio tests, and Phase 7 decides whether the test arena ships):

- **Shield Brute** (`EnemyConfig.ShieldBrute`, slow and tough): 260 HP,
  70 EXP, 1.25× grunt size, walk speed 10, detect range 30. Bash (box
  7×7, 0–7 studs, 0.8 s, 20 damage) and Rush (line 6×18, 7–14, 1.0 s,
  22, dash). Recover 1.6–1.8 s after each attack: the moment to walk
  round it. A grey **shield** part in front of its body
  (`EnemyFactory.addShield`).
- Its **guard** (`Guard` in its config, pure rules in
  `ServerModules/GuardRules`): a **basic sword hit** from the front
  (within 60° either side of where it faces, judged on the server from
  the attacker's position) is **blocked**: no damage, but it still turns
  on the attacker, and the player sees `Blocked! Hit it from the side or
  back`. Sword hits from the side or back, skills (Spin Slash, Lunge)
  and Core effects always land. A Duelist's **Riposte** sword hit from
  the front **breaks the guard** for 3 s: that hit deals its damage, the
  shield fades, and front hits land until the guard is back. Bots'
  swords are blocked from the front too (bots do not flank yet).
  `EnemyService:ApplyDamage` takes a `HitInfo` (`Kind`, `From`,
  `BreaksGuard`) from `CombatService` (the sword) and `BotService`;
  the result goes to the swinging player as `CombatFeedback` kind
  `Guard` (information only, no new remote).
- **Rift Caster** (`EnemyConfig.RiftCaster`, ranged, keeps its
  distance): 110 HP, 60 EXP, walk speed 11, detect range 34. RiftCircle
  (circle radius 6, 6–26 studs, 1.2 s, 18 damage) is placed **on the
  ground where its target stands** when the telegraph starts
  (`AtTarget`, Circle only; `EnemyService` finds the ground with a
  downward raycast) and stays there, so walking out avoids it. Repel
  (circle radius 7 around itself, 0–6 studs, 0.8 s, 10) up close. Like
  the Rift Spitter it needs sight to attack and steps back during
  Recover while the target is within 14 studs.
- Placement: the two south corners of the test arena, about 60 studs
  from the doorway and more than their detect range from the older test
  spots (`tools/gen_test_arena.py`).

P6-M8 implementation (the C boss, placeholder name; in `GrayboxC`'s Boss
Arena, never respawns):

- **Rift Tyrant** (`EnemyConfig.RiftTyrant`, boss): 1300 HP, 320 EXP,
  2.0× grunt size, walk speed 10, detect range 30 (42 studs from the way
  in). Phase 1: Crush (box 11×10, 0–9 studs, 0.9 s, 26 damage), Quake
  (circle radius 12 around it, 0–7, 1.3 s, 32) and Rampage (line 8×28,
  9–24, 1.1 s, 28, dash).
- **Phase 2** (`Phase2`, pure rules in `ServerModules/BossPhases`): the
  first time a hit leaves it at or below **50%** of its max health (the
  scaled max health in a party run), it walks 25% faster (never above
  `DungeonConfig.MaxEnemyWalkSpeed`, so a player can always walk away),
  rests 30% less after each attack, turns dark red (`Phase2Color`) and
  adds **Rift Burst** (circle radius 8 on the ground under its target,
  10–24 studs, 1.2 s, 24; the P6-M6 `AtTarget` circle). Telegraph times
  stay the same, so every attack stays as readable. It never goes back
  to phase 1.
- The server sets the boss model's `BossPhase` attribute (1, then 2) for
  the client only: the boss bar says `Rift Tyrant · Phase 2` and a
  message says it is enraged, once. The Output logs
  `... enters phase 2 (walk speed 12.5)`. No new remote.
- At startup the server warns about a broken `Phase2`
  (`BossPhases.checkConfig`) or an `AtTarget` attack that is not a
  Circle.

------------------------------------------------------------------------

## 9. Dungeon Design

The first dungeon should be short and reusable for testing. It is built
first as a **graybox** (simple blocks, no final art) reachable from the
test hub.

MVP structure:

1. Entry area
2. First enemy encounter
3. Main combat room
4. Short objective or gate condition (e.g. defeat all enemies to open the
   door)
5. Boss arena
6. Completion and reward sequence, then exit

Difficulty ranks follow §29. Build only **D Rank** first (lowest Gate,
Phase 3). **C Rank** follows in Phase 6, after the first dungeon is fun
and stable. Two more Gate types are built in Phase 4: the unranked
**tutorial Gate** and the **F Rank trial** Gate (§29).

**First D Rank layout (v0.6.1, P3a-M2):** `DungeonConfig.Dungeons.GrayboxD`,
four rooms in a straight line joined by short corridors:

| # | Room | Enemies | Role in the structure above |
|---|---|---|---|
| 1 | Entry | none; exit portal | 1. Entry area |
| 2 | Hall | 2 Grunts | 2. First enemy encounter |
| 3 | Barracks | 4 Grunts (front pair, back pair) | 3. Main combat room |
| 4 | Boss Arena | Hollow Warden (§8), sealed when it wakes | 5. Boss arena |

- 4. Objective: a room with enemies is sealed on its far side. The
  defeat that brings the room to 0 opens the door exactly once (server
  count per room, `DungeonRules.enemyDefeated`).
- 6. When every room is cleared, the run is **Cleared**: an exit portal
  appears in the last room and the players have 60 s to leave before the
  run is **Closed** and they are sent back to the Gate. Rewards are
  granted at the moment of clearing (P3a-M4).
- The HUD shows the room to clear (`Hall (2/4)`), enemies left in it and
  the time left.

**P5-M4 random layout (v0.10.3):** `GrayboxD` now lists five rooms: the
Entry, three middle rooms (Hall, Barracks, Guard Post) and the Boss
Arena, with `MiddleRooms = 2`. When a run opens, `DungeonService` rolls
the layout once with a server `Random` (`DungeonRules.rollRooms`): the
Entry stays first and the Boss Arena last, and two different middle rooms
come between them in a random order. Each middle room has `Groups` (2–3
enemy groups that mix Grunts, Rift Spitters and Rift Hounds) and gets one
of them. Everyone in the run shares the layout, and the area, the enemies
and the HUD all use it. The Output names the rooms
(`Dungeon1 rooms: Entry (0) > Guard Post (3) > Hall (2) > Boss Arena (1)`).
`DungeonRules.checkLayouts` warns at startup about a broken layout.
Gates without `MiddleRooms` or `Groups` (Tutorial, F Rank trial) keep
their fixed layout.

**P5-M5 special dungeon (v0.10.4):** `GrayboxD` has
`Special = { Chance = 0.1, Rules = { "Frenzy" } }`. At startup and every
`SpecialRollSeconds` (300 s) `DungeonService` rolls each of its Gates
(`DungeonRules.rollRule`, server `Random`). A Frenzy Gate has an orange
`FRENZY` sign above its usual sign, and its Gate card says
`Frenzy: Enemies move 20% faster · Materials +50%` (panel attribute
`GateRule`). A run takes the Gate's rule when it opens: its enemies walk
20% faster (`DungeonRules.ruleWalkSpeed`, at most
`MaxEnemyWalkSpeed` = 15), the run banner shows `... · Frenzy` and the
rule's line, and `RewardService` adds 50% to the rolled materials
(`RewardRules.withBonus`). Studio only:
`DungeonService:SetGateRule("GrayboxD", "Frenzy")` keeps the rule for
tests.

**P6-M7 C Rank layout (v0.11.7):** `DungeonConfig.Dungeons.GrayboxC`
(placeholder name "Rift Hollow"), minimum Power **350**
(`RankConfig.Gates.C`; no level or Hunter rank need). Its Gate (`GateC1`)
stands on the east side of the Outskirts, 100 studs north of the D Gate,
facing the way in. Six rooms: the Entry (a hint about the two C
enemies), four middle rooms of which each run uses **3** in a random
order (`MiddleRooms = 3`), and the Boss Arena:

| Room | Size | Enemy groups (one per run) |
|---|---|---|
| Shield Wall | 56 × 60 | Shield Brute + 2 Rift Casters; 2 Shield Brutes + a Rift Spitter |
| Caster Hall | 60 × 64 | 2 Rift Casters + a Rift Hound; a Rift Caster + 2 Grunts + a Rift Hound |
| Brute Pen | 52 × 56 | Shield Brute + 2 Grunts; Shield Brute + a Rift Hound + a Rift Caster |
| Crossfire | 60 × 60 | Shield Brute + 2 Rift Spitters + a Rift Caster; 2 Rift Casters + 2 Grunts |
| Boss Arena | 64 × 64 | the Rift Tyrant (P6-M8, §8; the Hollow Warden stood in until then), with a hint |

Every group has a Shield Brute or a Rift Caster. Shield Wall and Caster
Hall have hints on how to beat them. Frenzy is allowed
(`Special = { Chance = 0.1, Rules = { "Frenzy" } }`, its own roll per
Gate). Loot (`LootConfig.Runs.GrayboxC`, P6-M9, §10): Magic Stone 4–7,
Monster Remains 3–5, Rift Crystal 1–2, and a 50% chance of an item:
Hunter Blade or Leather Coat (weight 3 each), Rift Edge or Rift Mail
(Rare, weight 1 each). Target length 5–8 minutes (§29), to check
in the Studio test.

### 9.1 Death, Downed State, and Revive (dungeon)

| Situation | Result |
|---|---|
| Player's HP reaches 0 in a party | Player becomes **Downed** (cannot act, bleed-out timer ~20 s) |
| Teammate with enough mana holds the revive interaction near a downed player (~3 s, within ~6 studs) | Mana is deducted on success; player is revived with partial HP |
| Teammate does not have enough mana | Revive cannot start |
| Bleed-out timer ends | Player is out for the rest of the run (spectates or waits at the dungeon entrance) |
| Every party member (and every bot) is downed or out | **Run failed** |
| Solo player without bots reaches 0 HP | **Run failed** |
| Player with bot companions reaches 0 HP | Downed; a bot may revive (same rules) |
| Run failed | No dungeon completion rewards; players return to the gate area and can retry |

**P3b-M3 implementation (v0.7.2):** `ReviveService` with
`Shared/Dungeon/ReviveRules` and `DungeonConfig.Revive` (bleed-out 20 s,
hold 3 s within 6 studs, 30% of the reviver's max mana, 30% of max HP
back). Roblox cannot bring back a Humanoid that has died, so an enemy hit
that would bring a player to 0 HP in an active run with two or more
players downs them at 1 HP instead (`EnemyService:SetLethalHitHandler`).
A downed player cannot move or act and enemies ignore them. The revive is
a ProximityPrompt on the downed character; the server measures the hold
itself and checks it when it starts and when it completes, and takes the
mana only on success. Bleed-out takes the player out of the run like a
defeat. When everyone still in a run is down, the run fails. A cleared run
stands every downed player back up. Other ways to reach 0 HP (resetting,
falling out) still defeat the player.

**P3c-M3 implementation (v0.8.2):** a solo player with at least one bot
still standing is downed instead of failing (`ReviveRules.canBeDowned`
counts standing bots), and a bot revives them by the same checks with its
own mana (§25). The run fails when the player and every bot are down or
out. The prompt and the server-measured hold moved to
`ServerModules/RevivePrompt`, shared by players and bots.

All timers and values are in `DungeonConfig`. Downed/revive state is
server-owned. Build order: Phase 3a solo run (HP 0 = run failed),
Phase 3b downed/revive for parties, Phase 3c bot revive. Revive
cost starts at 30% of max mana (tunable). The server checks mana when the
revive starts and again when it completes. An interrupted revive costs
nothing.

------------------------------------------------------------------------

## 10. Equipment and Loot

Equipment gives players goals beyond leveling.

Rarity tiers: Common, Uncommon, Rare, Epic, Legendary.

MVP uses a small, controlled item pool. Each item has a clear purpose and
balanced stats.

Equipment slots: Weapon (with one Monster Core socket, §24), Armor,
Accessory (future).

Item stats: one main stat; Rare and above may add one bonus stat (§27).
Dungeons also drop crafting materials: magic stones and monster remains
(§24).

Rewards are calculated and granted by the server, rolled individually
per player (no shared or stolen loot), and protected against duplicate
grants (exactly-once per player per session/enemy). Drop rates live in
server-only config and are never replicated to clients.

Avoid pay-to-win monetization.

**P3a-M4 implementation (v0.6.3):**
- Rewards are given when a run is cleared (`DungeonService.RunCleared`),
  to each player still in the run, by `RewardService`. Each player rolls
  separately from `ServerScriptService.ServerConfig.LootConfig`
  (server-only). D Rank (`GrayboxD`): 2–4 magic stones, 1–3 monster
  remains, and a 40% chance of one of the four starter items (weights
  3/3/2/2: Training Sword, Cloth Vest, Hunter Blade, Leather Coat).
- A full bag gets 2 extra magic stones instead of the item. A material
  stops at 9,999 (`ItemConfig.MaxMaterialStack`).
- Exactly once: the run's grant id (`Run:<RunId GUID>`) is stored in the
  profile's `Grants` together with the reward. A grant id already there
  gives nothing; the newest 100 ids are kept (a run is only checked while
  it is being cleared).
- A run that ends before it is cleared (failed, left, timed out) gives
  no completion reward (§9.1); EXP from enemies defeated on the way is
  kept.
- The player sees a Rewards card under the run banner and materials in
  the bag screen. Pure rules in `ServerModules/RewardRules`.

P2-M4 implementation (values in `ItemConfig`, tuned after playtests):

- Main stat by slot: **Weapon → Attack** (added to each sword hit before
  the STR bonus: `(base + Attack) × (1 + STR bonus)`), **Armor →
  Defense** (taken off each enemy hit; a hit always does at least 1).
  Weapons do not raise skill damage; INT does.
- Starting items: Training Sword (Common, Attack 2), Hunter Blade
  (Uncommon, Attack 4), Cloth Vest (Common, Defense 2), Leather Coat
  (Uncommon, Defense 4). Bonus stats on Rare+ items come with loot.
- Each owned item has a server-made GUID and a type key; the bag holds
  60 items. The saved profile drops broken entries, keeps item types
  that were removed from the config (they cannot be equipped), and only
  keeps equipment that points to an owned item.
- Players equip and unequip through the `InventoryRequest` remote (rate
  limit, argument count, action whitelist, profile loaded, ownership,
  slot). The owner receives the item list through `PlayerStateSync`.
- No item sources in Phase 2: items are granted by the server only
  (`InventoryService:GrantItem`, used by the test checklist). Loot and
  rewards (Phase 3a) will call it.

P6-M9 implementation (Rare items, values in `ItemConfig`):

- A Rare item has **one bonus stat: the other slot's stat**, fixed for its
  type (no random roll). The profile still keeps only `{ Id, Type }`, so
  no schema change. `InventoryRules.totals` already adds Attack and
  Defense from every equipped item, so the bonus works everywhere
  (damage, Defense, Power) with no other code.
- **Rift Edge** (Weapon, Rare): Attack 7, Defense 2. **Rift Mail**
  (Armor, Rare): Defense 7, Attack 2. Only the C Rank Gate drops them
  (one item drop in four, §9). The bag shows the main stat first, then
  the bonus (`Attack +7 · Defense +2`).
- New material **Rift Crystal** (C Gate only, 1–2 a run; sells for 25
  Gold), needed for the Bastion Core (§24).

------------------------------------------------------------------------

## 11. Quest System

Quest categories:

- Main quests: guide the player through core progression.
- Daily and weekly quests: repeatable objectives using server time, each
  reward claimed once (Phase 5 or later, §29).
- Hidden quests: optional discoveries and secret conditions (future).

For the MVP, implement only a few straightforward quests (Phase 4) that
explain the dungeon loop. Do not build a large quest framework before the
core loop works.

P4-M7 implementation (main quests 1–3, placeholder names):

- `Shared/Config/QuestConfig.Main`, in order: **A Hunter's First Steps**
  (clear the Tutorial Gate, then socket the Monster Core; +60 EXP, 2 Magic
  Stone), **Prove Yourself** (pass the F Rank trial; +100 EXP, 3 Magic
  Stone), **Into the Gate** (clear a D Rank Gate; +150 EXP, 4 Magic Stone,
  2 Monster Remains). Fixed rewards, so they live in shared config.
  P6-M5 adds quest 4 **A Class of Your Own** (§17.9) and P6-M9 quest 5
  **Into the Rift** (clear a C Rank Gate; +600 EXP, 6 Magic Stone, 3 Rift
  Crystal). A C Gate cleared earlier counts as soon as quest 5 comes up.
- Step kinds the server checks from the profile: `Flag` (a one-time flag,
  here `TutorialDone`), `CoreSocketed`, `RankAtLeast` (a Hunter rank or
  higher) and `ClearedGate` (a cleared run of a Gate rank, remembered as
  the flag `ClearedGate:<rank>` on `DungeonService.RunCleared`). Steps go
  in order; a step met once stays done (`QuestStep:<Id>` flag), so taking
  the Core out does not undo it, and a D Gate cleared earlier counts as
  soon as its quest comes up.
- `Shared/Quest/QuestRules.advance` (pure, unit-tested) returns the new
  flags, the quests finished just now and the current quest and step.
  `QuestService` runs it when the profile loads and when a run is
  cleared, the rank changes (`RankService.RankChanged`) or the server sets
  the `Core` or `TutorialDone` attribute. A finished quest's
  `QuestDone:<Id>` flag and its reward change the profile in one step with
  nothing that yields in between, and `advance` never completes a quest
  whose flag is set: each reward is given once. The profile is saved soon
  after (`SaveSoon`). Quest progress uses the existing `Flags` table, so
  the profile version stays 3.
- No remote reaches `QuestService`. The client reads the `Quest` (current
  quest id, "" when all are done) and `QuestStep` attributes and gets
  `PlayerStateSync("QuestComplete", { Quest, Exp, Materials })`.
- HUD (`QuestController`, replaces `WorldController`'s goal line): a
  tracker under the area name — "Quest · <title>" and the step text, with
  (1/2) for multi-step quests; "New goal: …" for a new step in the same
  quest; "Quest complete: <title>" and the reward for 6 s, one after
  another when several finish at once; hidden when all are done.
- Server-only test tools: `QuestService:GetState`, `QuestService:ResetQuests`.

------------------------------------------------------------------------

## 12. Multiplayer and Party System

MVP target:

- 12 players per server
- 1–4 players per dungeon party, same-server only
- Create a party, invite players in the same server, accept, leave, kick
  (leader)
- Party enters the same dungeon session
- Cooperate against enemies and boss; revive downed members
- Individually validated rewards

Rules for the MVP:

- **Joining a dungeon already in progress:** not allowed.
- **Disconnect during a dungeon:** the player is removed from the
  session; the session continues for the remaining members. On rejoin,
  the player starts in the overworld. No reward for an incomplete run.
- **Empty session:** destroyed and cleaned up immediately.
- **Bots:** only in one-player runs (up to 2). Bots do not count toward
  the Power check, receive no rewards, and count as partial players for
  enemy scaling (§25).
- **Build order:** parties, downed/revive, and disconnect handling are
  Phase 3b; bots are Phase 3c.
- Friends in other servers join through Roblox's normal "Join" feature;
  no cross-server invites or matchmaking in the MVP.

**P3b-M1 implementation (v0.7.0):**
- `PartyService` owns parties; clients ask through `PartyRequest`
  (`Invite`, `Accept`, `Decline`, `Leave`, `Kick`, `Sync`), checked in
  the usual order (rate limit, argument count, action, value type, then
  `Shared/Party/PartyRules` with facts gathered on the server).
- A party always has 2–4 players: it is made when the first invite is
  accepted and ends when one member is left, so a lone player is simply
  "not in a party". Invites wait 60 s; a player has at most 3 waiting.
  Only the leader invites and removes members; when the leader leaves,
  the member who joined first leads (and the old leader's invites are
  dropped).
- Each player gets only their own view (`PlayerStateSync("Party")`);
  members carry the server-set `PartyId` player attribute so everyone
  can see who is already in a party.
- Client: the party screen (`P` / `L2` / "Party" button) and a teammate
  list with health on the left of the screen.

**P3b-M2 implementation (v0.7.1):**
- In a party only the leader opens a Gate. The leader is checked as
  before; every other member is checked the same way from their own
  position and data, within 40 studs of the Gate
  (`DungeonConfig.Gate.PartyGatherDistance`, `DungeonRules.splitParty`).
  Members who pass enter the same run; the others stay behind and are
  told why. Nobody joins a run after it opens.
- A player who dies, uses an exit portal or leaves the game leaves the
  run alone and the others go on; the last player out ends the run with
  their outcome (so a disconnect already follows the rule above). Until
  downed/revive (P3b-M3), HP 0 in a party takes the player out of the
  run.
- When the boss arena seals, living teammates still outside it are
  brought in, so nobody is shut out of the boss fight.
- Every player still in the run when it is cleared gets their own reward
  once (one grant per profile, §10). Changing the party during a run
  does not change who is in the run.

Important concerns: party ownership and membership validation, dungeon
cleanup, respawn/downed behavior, exploit resistance, network ownership
and NPC replication.

------------------------------------------------------------------------

## 13. UI / UX

MVP interface:

- Health bar
- **Mana bar** (required: skills cost mana)
- EXP and level display
- Skill bar with cooldowns
- Target indicator
- Quest tracker
- Character/status screen
- Inventory and equipment screen
- Party status (including downed state and bots)
- Dungeon objective and boss health
- Power display [P2] and Hunter rank display [P4]
- Gate panel: required vs current Power, names of members who are
  short, solo / bot choice [P3]
- Monster Core socket screen [P4-M4: the bag's "Cores" button or `V`];
  crafting and selling screens [P5]
- [P7-M4] One message line at the top: notices (something happened)
  wait their turn and are never replaced; feedback (an answer to the
  player's own action) shows at once and pauses the notice
- [P7-M4] Quest log (`J` or the "Quests" button) and Settings screen
  (`K` or the "Settings" button: mouse camera speed, the controls list)

**PC and mobile have equal priority.** From Phase 1:

- On-screen touch buttons for Attack, Dodge, Skill 1, Lock Target, and
  Cycle Target, placed for right-thumb use and not covering Roblox's
  default jump button or thumbstick.
- UI scales correctly on small phone screens (test with Studio's device
  emulator).
- Gameplay actions are never coded directly inside UI button callbacks;
  buttons forward to the input layer.

------------------------------------------------------------------------

## 14. Technical Architecture

Modular, server-authoritative architecture. Client code handles input
and presentation; gameplay state and rewards live on the server.
Content is data-driven.

### 14.1 High-Level Runtime Model

**Client responsibilities**

- Input mapping for keyboard/mouse, touch, and controller
- Third-person camera and soft-lock presentation
- Local UI, HUD, menus, and feedback
- Local animation / VFX presentation
- Sending action intent to the server

**Server responsibilities**

- Player profile, progression, and persistence
- Combat validation, hit detection, damage, mana, cooldowns, i-frames
- Enemy AI and authoritative enemy health
- Quest state and reward eligibility
- Party membership, dungeon sessions, downed/revive state
- Inventory, equipment, currency, and item grants
- Power calculation, Hunter rank, and trials
- Bot companion AI
- Monster Core drops, socketing, crafting, and selling
- Class unlock validation and assignment
- Anti-exploit validation and rate limits

**Important Roblox fact:** each client has network ownership of its own
character, so player movement is effectively client-controlled. The
server must sanity-check positions (range checks with tolerance; movement
speed checks before public release) and must never decide session access
or rewards from position or `Touched` events alone.

### 14.2 Explorer Hierarchy (target for the MVP)

Create only what the current milestone needs. Phase tags show when each
item appears (3a / 3b / 3c are the Phase 3 sub-steps).

```text
ReplicatedStorage
├─ Shared/                               ModuleScripts used by both sides (no secrets, no drop rates)
│  ├─ Config/
│  │  ├─ CombatConfig                    [P1] combo, input buffer, dodge, skill, mana, lock-on values; [P6-M4] Lunge
│  │  ├─ InputConfig                     [P1] action list, device bindings, touch button layout; [P6-M4] Skill2 (R, R2, a hidden touch button)
│  │  ├─ CameraConfig                    [P1] zoom limits, camera focus offset
│  │  ├─ AnimationConfig                 [P1] combat animation asset ids (0 = not uploaded yet)
│  │  ├─ EnemyConfig                     [P1] enemy definitions; [P4-M3] Rift Imp, Rift Whelp; [P4-M5] Trial Sentinel; [P4-M6] Rift Spitter, Rift Hound; [P6-M6] Shield Brute (Guard), Rift Caster; [P6-M8] Rift Tyrant (Phase2)
│  │  ├─ ProgressionConfig               [P2] EXP curve, stat points, mana per level; [P2-M5] Power weights
│  │  ├─ ItemConfig                      [P2] item display data and stats (no drop rates); [P6-M9] Rare items with a bonus stat, Rift Crystal
│  │  ├─ DungeonConfig                   [P3a] Gate prompts, run limits, layouts; [P3b] party gather distance, revive, enemy scaling; [P4-M3] Tutorial Gate, room hints; [P4-M5] F Rank trial, PromotesTo; [P5-M4] MiddleRooms, enemy Groups; [P5-M5] Special, SpecialRules (Frenzy), roll time, enemy speed cap; [P6-M5] the Class Trial, MinLevel, MinHunterRank, UnlocksClass; [P6-M7] GrayboxC (the C Rank dungeon)
│  │  ├─ RankConfig                      [P3a] Gate ranks and minimum Power; [P4-M2] Hunter ranks (lowest first); [P4-M5] F Gate rank (Power 110); [P6-M7] C Power 350
│  │  ├─ PartyConfig                     [P3b] party size, invite time and limits
│  │  ├─ BotConfig                       [P3c] bot count, damage share, behaviour values
│  │  ├─ CoreConfig                      [P4-M3] Core types (name, description), MaxCores; [P4-M4] three Cores, effect and numbers, Power; [P5-M3] quality range (90–110%, base 100); [P6-M9] Bastion Core (SkillShield)
│  │  ├─ WorldConfig                     [P4-M1] area update rate, startup wait, "Entering" message time
│  │  ├─ QuestConfig                     [P4-M7] main quests in order: steps (kind, text) and fixed rewards; [P6-M5] quest 4 (the Class Trial), LevelAtLeast steps; [P6-M9] quest 5 (a C Gate)
│  │  ├─ EconomyConfig                   [P5-M1] Gold name and limit, material sell prices, Market range; [P5-M2] Core recipes, Forge range; [P5-M3] re-roll cost; [P6-M9] Rift Crystal price, Bastion Core recipe
│  │  └─ ClassConfig                     [P6-M1] classes (name, description, unlock hint), Base class, Trainer order and range; [P6-M3] Passive, Riposte window and bonus; [P6-M4] Skill2
│  ├─ Net/Remotes                        [P1] single place declaring remote names & directions
│  ├─ Combat/ComboRules                  [P1] combo timing, shared by server (decides) and client (predicts)
│  ├─ Combat/TargetSelection             [P1] soft lock rules: best target, next target, release
│  ├─ Combat/RiposteRules                [P6-M3] the Duelist's Riposte window and bonus damage, config check (pure)
│  ├─ Combat/LungeRules                  [P6-M4] the Duelist's Lunge: dash and hit lengths cut by a wall, config check (pure)
│  ├─ Progression/LevelRules             [P2] EXP curve: level-ups, repairs, max mana per level
│  ├─ Progression/AttributeRules         [P2] spending points, attribute effects, point repairs
│  ├─ Inventory/InventoryRules           [P2] add, equip, unequip, repairs, Attack/Defense totals
│  ├─ Inventory/CoreRules                [P4-M4] socket checks, socket repair, Core Power, effect maths, config check, display line; [P5-M3] quality: check, roll, scaled numbers (pure); [P6-M9] skill shield
│  ├─ Progression/PowerRules             [P2] the Power formula
│  ├─ Progression/RankRules              [P4-M2] Hunter rank: one step at a time, repair, display name (pure)
│  ├─ Quest/QuestRules                   [P4-M7] main quest progress (advance), config check, reward text (pure); [P6-M5] LevelAtLeast
│  ├─ Progression/ClassRules             [P6-M1] class repair, change check, unlock, Trainer rows, config check (pure); [P6-M3] passive; [P6-M4] skill2; [P6-M5] trialFlag
│  ├─ Economy/SellRules                  [P5-M1] selling materials for Gold in one result, price checks (pure)
│  ├─ Economy/CraftRules                 [P5-M2] paying for a Core (Core limit, materials, Gold) in one result, recipe checks; [P5-M3] paying for a re-roll (pure)
│  ├─ Dungeon/DungeonRules               [P3a] Gate entry checks, run states, layout maths, timer text; [P3b] party entry (splitParty); [P3c] bot choice; [P4-M5] PromotesTo check; [P5-M4] layout roll (rollRooms), layout check; [P5-M5] special rule roll, walk speed, rule text, rule check; [P6-M5] Gate needs (level, Hunter rank: gateNeeds, checkNeeds), UnlocksClass check
│  ├─ Party/PartyRules                   [P3b] invite, accept and remove checks; leader hand-over
│  ├─ Dungeon/ReviveRules                [P3b] who can be downed, revive start/finish checks, mana cost, everyone down
│  ├─ World/WorldRules                   [P4-M1] overworld areas: which area a position is in, safe or not (pure)
│  └─ Util/
│     ├─ Loader                          [P1] fixed-order Init() / Start() for services and controllers
│     ├─ Signal                          [P1] events between our own modules
│     ├─ ActionBindings                  [P1] checks InputConfig bindings (no key bound twice)
│     └─ Validate                        [P1] type / NaN / range helpers
└─ Remotes/  (Folder, created by the server at startup)
   ├─ CombatAction      RemoteEvent C→S  [P1] (actionName, targetId?)
   ├─ CombatFeedback    RemoteEvent S→C  [P1] hit confirm, rejection, telegraph; [P4-M4] ("CoreEffect", { Core, Mana }), Core hits as AttackResult ("CoreBurn", "CoreShockwave"); [P6-M3] AttackResult Riposte = true
   ├─ PlayerStateSync   RemoteEvent S→C  [P2] the player's own data: ("Inventory", {...}); [P3a] ("Dungeon", {...}), ("DungeonNotice", {...}), ("Rewards", {...}); [P4-M2] ("RankUp", { Rank })
   ├─ AttributeRequest  RemoteEvent C→S  [P2] spend stat points (attributeName, amount)
   ├─ InventoryRequest  RemoteEvent C→S  [P2] ("Equip", itemId) / ("Unequip", slot) / ("Sync"); [P4-M4] ("SocketCore", coreId) / ("UnsocketCore")
   ├─ DungeonRequest    RemoteEvent C→S  not needed so far: Gate entry, party entry and the bot choice (P3c) are ProximityPrompts
   ├─ PartyRequest      RemoteEvent C→S  [P3b] invite / accept / decline / leave / kick / sync
   ├─ CraftingRequest   RemoteEvent C→S  [P5-M1] ("Sell", materialType, amount); [P5-M2] ("Craft", coreType); [P5-M3] ("Reroll")
   └─ ClassRequest      RemoteEvent C→S  [P6-M1] ("SetClass", classId) / ("ResetAttributes") at the Trainer

ServerScriptService
├─ Bootstrap (Script)                    [P1] requires services in a fixed order; Init() all, then Start() all
├─ ServerConfig/
│  ├─ LootConfig                         [P3a] drop rates (server-only, never replicated); [P4-M3] FirstClear Core; [P6-M5] the Class Trial (nothing per run); [P6-M7] GrayboxC; [P6-M9] Rift Crystal, Rare items
│  └─ MovementConfig                     [P5-M6] movement check slack, allowance, grace times (server-only)
├─ Services/
│  ├─ CombatService                      [P1] validation, hit detection, damage, mana, cooldowns, i-frames; [P4-M4] Core effects (dodge mana, burning area, shockwave); [P6-M3] Riposte (RiposteUntil attribute); [P6-M4] Skill2: the Lunge (Skill2ReadyAt)
│  ├─ EnemyService                       [P1] registry, central AI loop, health, death, respawn; [P4-M4] PlayerEvaded signal; [P5-M5] faster walk speed for special runs; [P6-M6] guard (HitInfo, blocked / broken feedback), circles at the target; [P6-M8] boss phase 2 (BossPhase attribute)
│  ├─ PlayerDataService                  [P2] load/save, schema version, session lock; [P4-M5] SaveSoon (early save after a promotion or a once-ever Core)
│  ├─ ProgressionService                 [P2] EXP, level, attributes
│  ├─ InventoryService                   [P2] items, equipment; [P4-M3] GrantCore, Cores in the sync; [P4-M4] Core socketing
│  ├─ PowerService                       [P2] server-side Power calculation; [P4-M4] socketed Core
│  ├─ DungeonService                     [P3a] sessions, Gate Power check, objectives, cleanup; [P5-M4] rolls each run's layout; [P5-M5] Gates' special rules, run rule; [P5-M7] DevOpenRun (Studio); [P6-M5] Gate level and Hunter rank needs (from the profile)
│  ├─ RewardService                      [P3a] exactly-once grants; [P4-M3] first-clear Core with a profile flag, TutorialDone attribute; [P4-M5] trial promotion (PromotesTo); [P5-M5] special rule material bonus; [P6-M5] the Class Trial's first clear unlocks its class (ClassService, trial flag, one step); listed after ClassService
│  ├─ PartyService                       [P3b]
│  ├─ ReviveService                      [P3b] downed / revive (mana cost) / bleed-out; [P3c] solo player with bots, revive by a bot
│  ├─ BotService                         [P3c] bot companions: spawn, follow, fight, revive, downed bots (one loop for all bots)
│  ├─ RankService                        [P4-M2] Hunter rank in the profile, HunterRank attribute, promotion one step at a time; [P4-M5] trial results
│  ├─ WorldService                       [P4-M1] overworld areas, safe zone, Hub spawn; AreaName / SafeZone player attributes
│  ├─ MovementService                    [P5-M6] movement sanity checks (pull back, log), server teleports (Teleport), dodge allowance; [P5-M9] CheckNow before shop and Gate range checks; [P6-M4] AllowDash (Lunge)
│  ├─ QuestService                       [P4-M7] main quests checked from the profile, rewards once (QuestDone flags), Quest / QuestStep attributes; [P6-M5] level steps (Level attribute, deferred); [P5+] daily / weekly
│  ├─ DevService                         [Tools] Studio only: ServerStorage.DevCommands test commands (status, fresh, stats [P5-M7], call a service method); listed last
│  ├─ CraftingService                    [P5-M1] the Market prompt and selling materials for Gold (atomic, rate-limited); [P5-M2] the Forge prompt and Core crafting (atomic); [P5-M3] rolled quality, re-roll of the socketed Core
│  └─ ClassService                       [P6-M1] class in the profile, Class attribute, unlocks (server only), the Trainer prompt: class change and free attribute respec (Hub only, CheckNow, rate-limited); [P6-M5] listed before RewardService (the Class Trial unlock)
└─ ServerModules/
   ├─ CombatantRegistry                  [P1] CombatantId → record (enemies; players and bots later)
   ├─ RateLimiter                        [P1] token bucket per player per remote
   ├─ EnemyBrain                         [P1] enemy state machine (pure, unit-tested); [P4-M6] sight to attack, retreat
   ├─ EnemyFactory                       [P1] builds graybox enemy models and their health display; [P6-M6] shield
   ├─ EnemyAttacks                       [P3a] boss attack choice, range coverage, dash length (pure); [P4-M6] shot length; [P6-M6] AtTarget check
   ├─ GuardRules                         [P6-M6] the Shield Brute's guard: front check, blocked / broken / hit, config check (pure)
   ├─ BossPhases                         [P6-M8] a boss's second phase: when it starts, attacks, walk speed, rests, config check (pure)
   ├─ BotBrain                           [P3c] bot decisions: follow (stand, walk, run, jump, move next to the player), target, attack, dodge, hit damage, whom to revive (pure)
   ├─ RevivePrompt                       [P3c] the revive ProximityPrompt and the hold the server measures (downed players and bots)
   ├─ RewardRules                        [P3a] loot rolls, grant ids, loot config checks; [P5-M5] material bonus (pure)
   ├─ MovementRules                      [P5-M6] movement allowance: step, grace, grant, config check; [P5-M9] isAccepted (pure)
   ├─ PlayerCombatState                  [P1] dodge i-frames and server-owned mana, shared by services; [P3b] downed flag; [P4-M4] socketed Core (Core attribute); [P6-M3] class (Class attribute); [P6-M9] skill shield (SkillShield attribute)
   ├─ ProfileSchema                      [P2] profile fields, defaults, repairs, version migrations (pure)
   ├─ DevRules                           [Tools] DevService rules: allowed calls, profile reset in place, status lines, server stats lines and warnings [P5-M7] (pure)
   ├─ SessionLock                        [P2] lock rules run inside UpdateAsync (pure)
   ├─ ProfileSession                     [P2] load / save one profile with retries (pure, store passed in)
   ├─ MemoryStore                        [P2] in-memory store: Studio without DataStore access, Lune tests
   ├─ TargetValidator                    [P1] exists, alive, same context, in range
   ├─ HitQuery                           [P1] wrapper around spatial queries
   └─ DungeonBuilder                     [P3a] builds the graybox Gate and run areas in code; [P5-M5] rule sign above a Gate; [P6-M5] GateMinLevel / GateMinRank, level on the sign

ServerStorage
├─ DevCommands (BindableFunction)       [Tools] Studio only, made by DevService; never in live servers
├─ EnemyTemplates/                       [P1] not used yet: Phase 1 enemies are built in code (EnemyFactory)
├─ DungeonTemplates/                     [P4+] when real art exists (Phase 3a areas are built in code); tutorial, F Rank trial
└─ ItemAssets/                           [P2]

StarterPlayer
├─ StarterPlayerScripts/
│  ├─ ClientBootstrap (LocalScript)      [P1] requires controllers in a fixed order
│  ├─ Controllers/
│  │  ├─ InputController                 [P1] action ↔ device bindings
│  │  ├─ TouchControlsController         [P1] on-screen buttons → InputController; [P6-M4] SetActionButton (the Skill 2 button)
│  │  ├─ CameraController                [P1]
│  │  ├─ TargetLockController            [P1]
│  │  ├─ AnimationController             [P1] plays combat animations on the player's own character
│  │  ├─ CombatController                [P1]; [P6-M6] Guarded signal (feedback kind Guard)
│  │  ├─ HudController                   [P1] HP, mana, cooldowns, target indicator; [P2] level, EXP, Power; [P4-M2] Hunter rank, "Promoted" message; [P6-M3] Riposte timer, "Riposte!" and its damage numbers; [P6-M4] Skill 2 slot and messages; [P6-M6] "Blocked!" and "Guard broken!" messages
│  │  ├─ WorldController                 [P4-M1] area name label, "Entering …" message; [P4-M3–M5] next goal line (moved to QuestController in P4-M7)
│  │  ├─ StatsController                 [P2] character screen: attributes, spend stat points
│  │  ├─ InventoryController             [P2] bag screen: items, equip / unequip; [P4-M4] Core screen: socket / unsocket
│  │  ├─ DungeonController               [P3a] Gate card, run banner, Gate and run messages; [P5-M5] special rule on the card, banner and rewards; [P6-M5] Gate needs line, LowLevel / LowRank messages, class unlock on the rewards card; [P6-M8] "Phase 2" on the boss bar
│  │  ├─ PartyController                 [P3b] party screen, teammate list, party messages
│  │  ├─ ReviveController                [P3b] downed panel with bleed-out timer, revive prompt labels
│  │  ├─ QuestController                 [P4-M7] main quest tracker, "New goal" and "Quest complete" 
│  │  ├─ ShopController                  [P5-M1] Market screen: sell materials, sale results; closes when walking away; [P5-M2] Forge screen
│  │  └─ ClassController                 [P6-M1] Trainer screen: change class, reset attribute points, "unlocked" message; closes when walking away
│  └─ Hud/
│     ├─ StatusBars                      [P1] HP bar, mana bar, cooldown slots (drawn for HudController); [P6-M1] class label; [P6-M3] Riposte timer; [P6-M4] Skill 2 slot left of Dodge
│     ├─ StatsPanel                      [P2] character screen and "Stats" button (drawn for StatsController)
│     ├─ InventoryPanel                  [P2] bag screen and "Bag" button (drawn for InventoryController); [P4-M4] "Cores" button
│     ├─ CorePanel                       [P4-M4] Monster Core screen: socket, owned Cores (drawn for InventoryController); [P5-M3] quality and scaled numbers
│     ├─ MarketPanel                     [P5-M1] Market screen: Gold, prices, Sell 1 / Sell all (drawn for ShopController)
│     ├─ ForgePanel                      [P5-M2] Forge screen: Gold, materials, Core count, recipes and Craft buttons (drawn for ShopController); [P5-M3] re-roll row
│     ├─ TrainerPanel                    [P6-M1] Trainer screen: class rows (Choose / Current / Locked), reset row (drawn for ClassController)
│     ├─ Windows                         [P2] one full screen open at a time
│     ├─ DungeonHud                      [P3a] Gate card and run banner (drawn for DungeonController); [P5-M5] rule line; [P6-M5] needs line
│     ├─ PartyPanel                      [P3b] party screen and "Party" button (drawn for PartyController)
│     └─ PartyList                       [P3b] teammates' names and health (drawn for PartyController)
└─ StarterCharacterScripts/
   └─ Health (empty Script)              [P1] disables Roblox's default HP regeneration

PlayerGui  (built at runtime by controllers; no StarterGui UI in Phase 1)
├─ HUD (ScreenGui)                       [P1] HudController
├─ Stats (ScreenGui)                     [P2] StatsController
├─ Bag (ScreenGui)                       [P2] InventoryController
├─ DungeonHud (ScreenGui)                [P3a] DungeonController
├─ Party (ScreenGui)                     [P3b] PartyController
├─ World (ScreenGui)                     [P4-M1] WorldController
├─ Quests (ScreenGui)                    [P4-M7] QuestController
├─ Shops (ScreenGui)                     [P5-M1] ShopController: Market screen; [P5-M2] Forge screen
├─ Trainer (ScreenGui)                   [P6-M1] ClassController
└─ TouchControls (ScreenGui)             [P1] TouchControlsController

Workspace                                (graybox from Rojo models in src/world; real art will live in the place file)
├─ TestArena/  (+ EnemySpawns/, Gates/)  [P1] graybox, built by Rojo from src/world; [P3a] Gate marker
├─ Overworld/  (Ground, Walls, Buildings, Obstacles, Areas, EnemySpawns, Gates, Shops, Npcs, HubSpawn)
│                                        [P4-M1] graybox Hub and Outskirts, built by Rojo from src/world; [P4-M6] Spitter and Hound spawns; [P5-M1] Shops/MarketCounter; [P5-M2] Shops/ForgeAnvil; [P6-M1] Npcs/Trainer
└─ Runtime/
   ├─ Enemies/                           [P1] spawned by the server (dungeon enemies too)
   ├─ Gates/                             [P3a] Gate portals built at the TestArena markers; [P4-M1] and the Overworld markers
   ├─ DungeonSessions/                   [P3a] one graybox area per run, built in code
   └─ CoreEffects/                       [P4-M4] the Ember Core's burning areas and the Quake Core's shockwaves (server parts)
```

Notes:

- `ItemConfig` and `CoreConfig` are shared because the client displays
  them. Core value ranges are shown to players (§29), but the server
  always rolls the value. Drop rates stay in `ServerConfig/LootConfig`.
- The revive interaction uses a `ProximityPrompt` on the downed player;
  the server re-validates distance, mana, and state (§14.9).
- Tutorial and trial Gates are Gates with a different dungeon id; no
  extra remote is needed.
- Kept from v0.3: one LocalScript bootstrap per side, specific remotes
  instead of a generic `UIUpdate`, no `TargetRequest`.

### 14.3 Rojo Project Layout

```text
SoloPlay/                    (Git repository; game name: VOIDRA)
├─ default.project.json        Rojo mapping
├─ rokit.toml                  pinned tool versions (Rojo, selene, StyLua)
├─ selene.toml, stylua.toml    lint / format settings
├─ src/
│  ├─ shared/      → ReplicatedStorage.Shared
│  ├─ server/      → ServerScriptService
│  ├─ client/      → StarterPlayer.StarterPlayerScripts
│  ├─ character/   → StarterPlayer.StarterCharacterScripts
│  └─ world/       → Workspace.TestArena (Phase 1), Workspace.Overworld (P4-M1 graybox)
├─ docs/           GDD, CHANGELOG.md, TASKS.md, SETUP.md, tests/ (Thai test checklists)
├─ tests/          unit tests for pure logic (Lune)
└─ tools/          helper scripts Claude uses (e.g. TestArena generator)
```

- Rojo manages only the folders mapped in `default.project.json`.
  Workspace geometry, terrain, and UI layout built in Studio are saved in
  the place file and published to Roblox; they are not in Git.
- Place files (`*.rbxl`, `*.rbxlx`) are git-ignored.
- Exception: the Phase 1 graybox `TestArena` and the P4-M1 graybox
  `Overworld` are Rojo models (`src/world/*.model.json`, generated by
  `tools/gen_*.py`) so they are versioned and Claude can build them.
  Real maps with art will stay in the place file.

### 14.4 Core Service Boundaries

- `CombatService`: action validation, hit detection, damage, mana,
  cooldowns, i-frames.
- `EnemyService`: enemy lifecycle, AI state, health, death.
- `PlayerDataService`: load, validate, version, session-lock, and save
  player profiles.
- `ProgressionService`: EXP, levels, stat points, attribute changes.
- `InventoryService`: item ownership, equipment, Core socketing,
  inventory validation.
- `PowerService`: calculates Power from level, attributes, equipment,
  Core, and skills; read by `DungeonService` for Gate checks.
- `DungeonService`: dungeon lifecycle, session state, objectives,
  cleanup.
- `RewardService`: reward calculation and exactly-once grant safeguards,
  including one-time grants (tutorial Core; P6-M5 the Class Trial's
  class unlock, through `ClassService`) and quest reward claims.
- `WorldService`: overworld areas, safe zones, spawn rules (P4-M1);
  later world interactions.
- `MovementService`: movement sanity checks; every server teleport of a
  player goes through `MovementService:Teleport` (P5-M6).
- `QuestService`: quest progress and completion validation.
- `PartyService`: party ownership, membership, capacity.
- `ReviveService`: downed state, revive interaction (mana cost),
  bleed-out.
- `BotService`: bot companions: spawn, follow, attack, dodge clear
  telegraphs, revive; runs in the central AI loop.
- `RankService`: Hunter rank, trial results, promotion.
- `CraftingService`: Core crafting and material selling as atomic,
  non-replayable transactions.
- `ClassService`: the class in the profile, unlocks (only server code
  unlocks a class), class change and the free attribute respec at the
  Trainer (P6-M1). Listed before `RewardService` (P6-M5), which calls
  `UnlockClass` on the Class Trial's first clear.

Services expose `Init()` and `Start()`. `Bootstrap` requires them in a
fixed order, calls `Init()` on all, then `Start()` on all. No circular
dependencies (for example: `PlayerDataService` ← `ProgressionService` /
`InventoryService` ← `PowerService` ← `DungeonService`). No third-party
framework is required for the MVP.

### 14.5 Context and Session Scoping (from Phase 1)

Every combatant has a `ContextId` attribute: `"Overworld"` (or
`"TestArena"` in Phase 1) or a dungeon `SessionId`. The server rejects
any action where attacker and target are in different contexts. This is
cheap in Phase 1 and prevents cross-session bugs and exploits in
Phase 3+.

M7 implementation: players have a `ContextId` attribute on their
`Player`, set only by the server (`TestArena` on join; later
`DungeonService` sets it). Attacks only find and accept enemies in the
attacker's context, enemies only notice and hit players in their own
context, and target lock only offers enemies in the player's context
(the server checks again). A client that changes its own copy changes
nothing on the server. The M7 test moves a player to `OtherContext`
from the server Command Bar.

P3a-M1: `DungeonService` moves a player into a run's context (the run
id, for example `Dungeon3`) when they enter and back to `TestArena` when
the run ends. Dungeon enemies are spawned in that context and removed
with it (`EnemyService:SpawnEnemy`, `DespawnContext`).

P4-M1: the overworld uses the same open-world context as the test arena
(`TestArena`, `CombatConfig.DefaultContextId`), so the two are one
connected space. Renaming it to `Overworld` is a one-line config change
for later.

### 14.6 Networking and Security

- Treat every client request as untrusted input.
- Validate argument types, NaN/infinity, ranges, ownership, state, and
  permissions.
- Server decides hit results, damage, mana, cooldowns, EXP, item drops,
  currency, quest completion.
- Rate-limit every remote per player.
- Do not expose server-only data or templates to clients.
- `ProximityPrompt` and `Touched` triggers are re-validated on the
  server (distance, state, membership).
- Keep `LoadStringEnabled` off. Keep `HttpService` disabled until a
  feature needs it.
- Do not insert Toolbox models or plugins that contain scripts without
  reviewing them (backdoor risk).
- Any player-entered text shown to others must be filtered with
  `TextService`. The MVP avoids custom player text.
- Drop rates are server-only. Power is calculated only on the server;
  the client value is for display.
- Crafting, selling, socketing, and reward claims are atomic and
  idempotent: each request is checked against the current profile state,
  so a repeated or replayed request cannot grant twice.

### 14.7 Data Persistence

Persistence is introduced in **Phase 2** (moved from Phase 7 in v0.2),
because inventory and rewards depend on it.

- Profile schema with `Version` and safe defaults. Planned contents:
  level, EXP, attributes, equipment and items (with rolled stats),
  materials, Monster Cores (with rolled values) and the socketed Core,
  Hunter rank, one-time flags (tutorial done, first Core granted), quest
  progress and claim times.
- **Session locking** to prevent item duplication across servers.
  Decided in v0.5.0: a custom `UpdateAsync`-based lock, not
  ProfileStore. All the code stays in this repository where it can be
  reviewed, and the pure parts are unit-tested with Lune (another server
  holding the lock, a crashed server, DataStore errors, damaged and
  newer saves). Implemented in P2-M1:
  - Record per player (`Player_<UserId>` in the `PlayerProfiles`
    DataStore): `{ Format, Data, Session, SavedAt }`. `Session` names
    the server using it (a GUID per server, because `game.JobId` is
    empty in Studio) and its last heartbeat.
  - Join: take the lock in one `UpdateAsync`. If another live server
    holds it, retry every 3 s for about 30 s, then ask the player to
    rejoin. A lock whose heartbeat is older than three autosaves
    (180 s) belongs to a crashed server and is taken over.
  - Every save checks the lock first; a server that lost the lock stops
    saving and removes the player, so data never exists on two servers.
  - A save from a newer game version is never overwritten.
  - The player's UserId is attached to each write, for data-removal
    requests.
  - Studio without DataStore access runs on an in-memory store and says
    so; a live server never does (a failed load asks the player to
    rejoin rather than risk overwriting their save).
  - Schema version 2 (P3a-M4) adds `Materials` (type → count) and
    `Grants` (reward grant id → time given). Version 1 saves are
    migrated on load; a server running older code refuses a version 2
    save instead of overwriting it.
  - Schema version 3 (P4-M2) adds `HunterRank` (a rank id, `Zero` at
    the start), `Cores` (owned Monster Cores: `{ Id, Type }`, like items)
    and `SocketedCore` (the Id of an owned Core, or nothing). Version 2
    saves are migrated to Rank Zero with no Cores. One-time flags use
    `Flags` (never trimmed); `Grants` keeps only the newest 100, so it is
    for per-run rewards, not for once-ever grants.
  - Schema version 4 (P5-M1) adds `Gold` (a whole number, 0 at the
    start). Version 3 saves are migrated with no Gold.
  - Schema version 5 (P5-M3) adds `Quality` to every Core
    (`{ Id, Type, Quality }`, a whole percent). Version 4 saves are
    migrated with every Core at the base quality (100). A bad value is
    repaired to 100 and the Core is kept.
  - Schema version 6 (P6-M1) adds `Class` (a class id, `Hunter` at the
    start) and `UnlockedClasses` (class id → true; always holds
    `Hunter`). Version 5 saves are migrated as Hunter. A class that is
    not unlocked, or that the game no longer knows, is repaired to
    Hunter; unlocked ids the game no longer knows are kept, so a later
    update can bring them back.
- Autosave cadence, save on leave, save on shutdown (`game:BindToClose`).
  P4-M5: `PlayerDataService:SaveSoon(player)` saves early after a
  promotion or a once-ever Core (at most once per player every 15 s), so
  those are not lost to a crash before the next autosave.
- P7-M1: a leave save that fails is not dropped. The server still holds
  the lock, so it keeps the profile and tries again in the background
  (about 5 minutes). A player who comes back to the same server first
  gets that newest profile back: `ProfileSession.resume` writes it only
  if the lock is still this server's, else the saved data is loaded as
  usual. The close makes one last try and also waits for loads in
  progress. The biggest profile the save keeps is about 107,000
  characters (budget 256 KB; a DataStore value holds 4,194,304);
  `tests/ProfileSize.spec.luau` checks it.
- Retries and request-budget awareness.
- Migration between schema versions.
- Test DataStore failure cases in a separate development experience.
- Phase 7 hardens and stress-tests persistence before release. Never
  claim persistence is reliable until failure cases are tested. P7-M1
  tests them in Lune; the Studio checks are `docs/tests/P7-M1.md`.

### 14.8 Performance and Scalability

- Profile before optimizing.
- Keep active NPC counts and AI update frequency controlled.
- Avoid expensive per-frame server loops.
- `StreamingEnabled` stays on (Roblox default). Client code must handle
  instances that are not streamed in (nil checks, `WaitForChild` with
  care). Enemy models use atomic streaming.
- Test with multiple clients and on mobile devices.
- No complex world streaming, cross-server matchmaking, or raid
  infrastructure before the MVP is stable.

### 14.9 APIs to Verify During Implementation

Check these against current Roblox Creator Documentation before coding:

- Input: Roblox's Input Action System vs `ContextActionService`
  (choose one behind `InputController`). **Decided in M2:**
  `UserInputService` events behind `InputController` (neither of the
  two is needed yet; either can replace it later without touching
  combat code). Touch buttons follow `UserInputService.PreferredInput`.
- `UnreliableRemoteEvent` payload limits (only if used for cosmetic
  effects).
- ProfileStore API and limits.
- Animation asset permissions (animations generally must be owned by the
  experience owner).
- Streaming behaviour of models and `RequestStreamAroundAsync`.
- `ProximityPrompt` hold events on the server (for the ~3 s revive with
  mana checks at start and completion).

------------------------------------------------------------------------

## 15. Development Tools and Setup

| Tool | Purpose | When |
|---|---|---|
| Roblox Studio | Main editor, testing | M0 |
| Git + GitHub Desktop | Version control; GitHub Desktop is the easiest way for a beginner to pull changes | M0 |
| Rokit | Installs pinned versions of Rojo, selene, StyLua | M0 |
| Rojo (CLI + Studio plugin) | Syncs code files from the repo into Studio | M0 |
| selene / StyLua | Lint and format Luau (run by Claude) | M0 |
| Lune | Optional: unit tests for pure-logic modules outside Studio | Optional |
| VS Code + Luau LSP | Optional: reading/editing code locally | Optional |
| Roblox Animation Editor | Sword and enemy animations | M5–M6 |
| Blender | Optional custom 3D models | Later |

Daily loop for the developer:

1. Pull the latest changes (GitHub Desktop → Fetch/Pull).
2. Run `rojo serve` in the project folder.
3. In Studio, click **Connect** in the Rojo plugin.
4. Test (Play, or Test → Clients and Servers for multiplayer).
5. Report results to Claude.

**Experience owner: a Roblox Group** (decided in v0.4.9). Animations,
the development experience and the later release experience are all
created under the Group. The owner account uses 2-Step Verification;
helpers get Group roles with only the permissions they need, never the
owner's account. Steps are in `docs/SETUP.md` §1.5 and
`docs/ANIMATIONS.md`.

------------------------------------------------------------------------

## 16. MVP / First Vertical Slice Scope and Acceptance Criteria

The vertical slice is complete at the end of Phase 4; the MVP public
release is the end of Phase 7 (§28).

### Vertical slice content (end of Phase 4)

- Test arena (Phase 1), then a graybox dungeon reachable from a test hub
  (Phase 3)
- One compact overworld region with a safe Hub and one encounter area
  (Phase 4)
- Tutorial Gate with the first-5-minutes flow and a fixed first Monster
  Core that can be socketed (Phase 4)
- One D Rank dungeon (fixed layout) entered through a Gate with a
  minimum Power check
- F Rank trial Gate and Hunter rank promotion (Phase 4)
- One regular enemy type initially, expanding to three
- One dungeon boss and one trial boss
- One weapon: one-handed sword
- Hybrid combat: 3-hit combo, dash dodge, Spin Slash skill (mana +
  cooldown), soft target lock
- Third-person camera, PC and mobile controls
- Basic EXP, level, and Power
- Small inventory, one or two equipment drops, and saved material drops
- Persistence with session locking
- Party up to four players with downed/revive (mana cost)
- Up to 2 bot companions for one-player runs

### After the vertical slice (Phase 5–6, before public release)

- Monster Core crafting, selling, and random Core values
- Random room order and special dungeons
- Daily and weekly quests (once the core loop is fun)
- More enemy types and weapon types
- First class unlock path
- C Rank dungeon

### Acceptance criteria (vertical slice)

A test group should be able to:

1. Join and spawn in the overworld.
2. Explore the first region without major performance or collision
   issues, on PC and mobile.
3. Engage an enemy using third-person Hybrid Combat.
4. Use soft target lock, switch targets, and release reliably.
5. Dodge with i-frames and use Spin Slash (mana is consumed and
   cooldown enforced by the server).
6. Defeat an enemy with server-validated damage.
7. Enter a dungeon session and complete its objective and boss.
8. Receive a valid reward once, not multiple times from repeated
   requests.
9. Play with 2–4 players in the same party/session and revive a downed
   teammate (revive costs mana).
10. Leave and rejoin without losing saved progression.
11. Play a one-player run with bots; a bot revives the downed player
    under the same mana rule; bots receive no rewards.
12. Be refused at a Gate when a party member's Power is below the
    minimum, with the Gate panel naming who is short.
13. Finish the tutorial Gate, receive the first Monster Core exactly
    once, and socket it.
14. Clear the F Rank trial and be promoted exactly once.

Test solo play, disconnects, malformed remote requests, repeated reward
requests, failed data saves, and mobile input usability.

------------------------------------------------------------------------

## 17. Development Roadmap

The roadmap is dependency-driven. Time estimates are added after the
first milestones reveal the actual pace.

### 17.1 Phases (revised order)

| Phase | Focus | Main deliverable |
|---|---|---|
| 0 | Pre-production | ✅ Complete (this document) |
| 1 | Foundation + Combat Prototype | Third-person character, PC + mobile input, soft lock, sword combo, dodge, Spin Slash with mana, one enemy, test arena |
| 2 | RPG Core + Persistence Foundation | Profile schema + session lock, EXP/levels 1–10, attributes, inventory and equipment basics, server-side Power |
| 3 | Dungeon Loop (graybox), split into 3a–3c | 3a: D Rank Gate with Power check, fixed-layout solo run, boss, exactly-once rewards, saved material drops. 3b: same-server party, downed/revive with mana cost, enemy scaling, disconnect handling, session isolation. 3c: bot companions |
| 4 | World Vertical Slice | Hub settlement, one encounter area, gate placement, tutorial Gate and first-5-minutes flow, minimal Core socketing, Hunter rank system and F Rank trial, 1–3 quests, enemy roster to three types. **Vertical slice complete.** |
| 5 | Depth and Multiplayer Polish | Monster Core crafting, selling, random Core values, random rooms and special dungeons, daily/weekly quests (if the core loop is fun), movement sanity checks, load tests |
| 6 | Class Unlock + Content | First unlockable class, class-specific skill, C Rank dungeon |
| 7 | Hardening, Polish, Public Release | Persistence failure tests, anti-exploit audit, mobile performance, UI polish, Roblox maturity/compliance questionnaire, playtests, release candidate |

### 17.2 Phase 1 — Detailed Milestones

**Phase 1 goal:** a small, testable combat sandbox proving third-person
movement/camera, PC + mobile input, soft target lock, server-validated
combat with mana, and one enemy that fights back. No open world,
progression, inventory, classes, or dungeons in this phase.

| # | Milestone | Depends on | Done when |
|---|---|---|---|
| M0 | Project foundation | — | See below |
| M1 | Test arena, movement, camera | M0 | See below |
| M2 | Input abstraction + touch controls | M1 | See below |
| M3 | Server combat core + training dummy | M0, M2 | See below |
| M4 | Soft target lock | M2, M3 | See below |
| M5 | Enemy AI (one enemy) | M3 | See below |
| M6 | Dodge, Spin Slash, mana, HUD bars | M2, M3, M5 | See below |
| M7 | Multiplayer smoke test | M4, M5, M6 | See below |
| M8 | Phase 1 review and hardening | M7 | See below |

#### M0. Project foundation
- Beginner setup guide: install Git/GitHub Desktop, clone the repo,
  install Rokit, install Rojo CLI and the Rojo Studio plugin.
- Rojo project (`default.project.json`), `rokit.toml`, selene/StyLua
  config, `.gitignore` (place files, secrets, OS files).
- Folder skeleton for Phase 1 only. `Bootstrap` and `ClientBootstrap`
  that log the start order of services/controllers.
- `docs/CHANGELOG.md` and `docs/TASKS.md`.
- **Done when:** `rojo serve` syncs into Studio; pressing Play prints the
  expected start order on server and client; lint passes; a change can
  be reverted with Git.

#### M1. Test arena, movement, camera
- Graybox test arena as a Rojo model on the Baseplate template: walls,
  a corridor with a low ceiling, obstacles, a ramp, enemy spawn markers.
- Third-person camera with zoom limits and `Humanoid.CameraOffset`;
  Shift Lock on PC for the over-the-shoulder view (§7.4).
- Disable default HP regeneration. Jump enabled.
- **Done when:** the player can move, jump, and rotate on PC and in the
  phone emulator; the camera does not clip through walls; control is
  intact after respawn.

#### M2. Input abstraction + touch controls
- Actions: `BasicAttack`, `Dodge`, `Skill1`, `LockTarget`, `CycleTarget`.
- Bindings for keyboard/mouse, touch buttons, and controller, kept
  separate from combat logic.
- Touch button layout that does not overlap Roblox's jump button or
  thumbstick.
- **Done when:** every action fires the same handler from all three
  input paths (shown on screen for testing); an unavailable action gives
  clear feedback.

#### M3. Server combat core + training dummy
- `Remotes` folder, `CombatAction` / `CombatFeedback`, `Validate`,
  `RateLimiter`, `CombatantRegistry`, `TargetValidator`, `HitQuery`.
- `CombatService` handles the 3-hit sword combo (next hit within ~0.6 s)
  with server-side cadence checks and hit detection. The client buffers
  attack input for ~0.2 s.
- A static training dummy with server-owned health shown above it.
- **Done when:** attacking the dummy reduces its health; exploit tests
  from the Studio command bar (wrong types, NaN, unknown action,
  `targetId` from another context, out-of-range target, 50 requests per
  second, an extra "damage" argument) all cause **zero damage**, are
  logged, and do not error the server.

#### M4. Soft target lock
- Acquire best target (range, camera cone, line of sight, same context),
  cycle, release, auto-release, target indicator, character faces
  target.
- Server re-validates the target on every action.
- **Done when:** selection is stable, switching and releasing work on PC
  and mobile, invalid/distant targets are rejected, the indicator always
  matches the current target.

#### M5. Enemy AI (one enemy)
- One enemy with the seven-state machine, server network ownership,
  central AI loop, readable telegraph, attacks players, takes damage,
  dies, respawns.
- Player death uses Roblox's default respawn in Phase 1.
- **Done when:** the enemy detects, chases, telegraphs, attacks, recovers,
  returns to spawn when the player escapes, and is defeated exactly once
  per death.

#### M6. Dodge, Spin Slash, mana, HUD bars
- Dash dodge (client movement) with server-side i-frame window and
  cooldown; dodge can cancel an attack's recovery.
- Spin Slash: server checks mana and cooldown, deducts mana, performs an
  area hit query.
- Server-owned mana with regeneration.
- HUD: HP bar, mana bar, skill cooldown display.
- **Done when:** dodging through an enemy telegraph during the i-frame
  window takes no damage; spamming dodge beyond the cooldown gives no
  extra i-frames; Spin Slash fails without enough mana even if the
  client UI is modified; cooldowns are enforced by the server.

#### M7. Multiplayer smoke test
- Studio Test → Clients and Servers with 2–3 players.
- **Done when:** all clients see the same enemy health and death; no
  duplicate death events; one player's actions cannot affect enemies in
  another context.

#### M8. Phase 1 review and hardening
- Record bugs, performance and input observations, and architecture
  changes. Prioritized task list for Phase 2.
- **Done when:** the Phase 1 checklist below passes.

### Phase 1 acceptance checklist
- [ ] Rojo + Git workflow works for the developer.
- [ ] Third-person movement and camera are usable on PC and mobile.
- [ ] Input actions are separated from combat implementation.
- [ ] Soft target lock, cycle, and release work.
- [ ] 3-hit sword combo and dash dodge work.
- [ ] Spin Slash consumes server-owned mana and respects cooldown.
- [ ] Server validates all actions and calculates damage.
- [ ] One enemy can fight and be defeated.
- [ ] Two or more clients see consistent enemy state.
- [ ] Malformed and spammed requests cause no damage and no server errors.

### 17.3 Phase 2 — Detailed Milestones

Phase 2 started (v0.5.0) at the developer's request while Phase 1 was
still waiting for Studio tests. Each milestone has a Thai test
checklist in `docs/tests/`. Balance numbers start in config modules and
are tuned in playtests.

| # | Milestone | Done when |
|---|---|---|
| P2-M1 | `PlayerDataService`: profile schema v1, session lock, autosave, save on leave and on close | Data survives rejoining in Studio with DataStore access; the lock and failure cases pass the unit tests; a second server cannot open a profile in use |
| P2-M2 | EXP and levels 1–10 (`ProgressionService`) | Defeating an enemy grants EXP exactly once to each player who damaged it; level-up feedback; level and EXP are saved |
| P2-M3 | Attributes and stat points | Points granted on level-up are spent through a validated remote; STR, VIT, INT effects on the server; AGI decided (§20.2) |
| P2-M4 | Inventory and equipment basics (`InventoryService`) | Items are owned and equipped only through validated server requests; equipment changes stats; saved |
| P2-M5 | Server-side Power (`PowerService`) | Power from level, attributes and equipment; shown in the HUD; a new character meets the D Rank minimum (§29) |
| P2-M6 | Phase 2 review | Data-loss and duplication tests pass in the development experience |

### 17.4 Phase 3a — Detailed Milestones

Phase 3a started (v0.6.0) at the developer's request while Phases 1–2
wait for Studio tests; decisions follow the recommended options and are
recorded in §5.2 and §20.1. Each milestone has a Thai test checklist in
`docs/tests/`.

| # | Milestone | Done when |
|---|---|---|
| P3a-M1 | Gate and dungeon session (`DungeonService`, `RankConfig`) | A player with enough Power enters a run in its own context and area; leaving, death, disconnect and the time limit end it exactly once and remove its area and enemies |
| P3a-M2 | Fixed graybox layout | Rooms in a fixed order, an enemy group per room, doors that open when the room is cleared |
| P3a-M3 | Boss | One D Rank boss with telegraphed attacks; defeating it clears the run; solo HP 0 = run failed |
| P3a-M4 | Rewards (`RewardService`) | Per-player rolls from server-only `LootConfig`, granted exactly once with stored grant ids; materials saved |
| P3a-M5 | Phase 3a review | Session isolation, cleanup and duplicate-reward checks |

### 17.5 Phase 3b — Detailed Milestones

Proposed in the Phase 3a review (v0.6.4, `docs/PHASE3A_REVIEW.md` §9).
Same-server parties only (§12); downed and revive follow §9.1.

| # | Milestone | Done when |
|---|---|---|
| P3b-M1 | Parties (`PartyService`, `PartyRequest`) | Create, invite players in the same server, accept, leave, kick (leader); 1–4 members; every request validated on the server; party shown in the HUD |
| P3b-M2 | Party runs | The leader's Gate press takes every member near the Gate who passes the Power check into one run; no joining in progress; each member's rewards exactly once |
| P3b-M3 | Downed and revive (`ReviveService`) | HP 0 in a party → Downed with a bleed-out timer; a teammate's held revive costs 30% of max mana (checked at start and end); all down = run failed |
| P3b-M4 | Scaling and disconnects | Enemy health and damage scale with party size (`DungeonConfig`); a member who leaves is removed and the run continues; an empty run is cleaned up at once |
| P3b-M5 | Phase 3b review | Two- to four-player tests: isolation between parties, cleanup, rewards for each member exactly once |

### 17.6 Phase 3c — Detailed Milestones

Proposed in the Phase 3b review (v0.7.4, `docs/PHASE3B_REVIEW.md` §9).
The phase gate asks for the Phase 3b tests first; Phase 3c started (v0.8.0)
at the developer's request while those tests wait, as Phases 2 to 3b did.
Decisions follow the recommended options; each milestone has a Thai test
checklist in `docs/tests/`.

| # | Milestone | Done when |
|---|---|---|
| P3c-M1 | Bots: spawn and follow (`BotService`) | Up to 2 bots in a one-player run only (chosen at the Gate); server-owned, same `ContextId`, follow the player in the central AI loop |
| P3c-M2 | Bot combat | Bots attack with ~50% of a player's damage and step out of clear telegraphs; they cannot clear the dungeon for the player |
| P3c-M3 | Bot revive, downed bots | Same mana rule; downed bots can be revived; player and all bots down = failed; a bot counts as 0.5 player for scaling; no rewards and no Power check for bots |
| P3c-M4 | Phase 3c review | Solo with 0, 1 and 2 bots: difficulty, cleanup, no rewards for bots |

### 17.7 Phase 4 — Detailed Milestones

Planned in v0.9.0. The phase gates ask for the Phase 3 tests first; Phase 4
started at the developer's request while those tests wait, as Phases 2 to
3c did. Decisions follow the recommended options. Every name of a place,
enemy, boss or Core in Phase 4 is a **placeholder** until the story is
written (§20.2): change them freely in config. Each milestone has a Thai
test checklist in `docs/tests/`.

| # | Milestone | Done when |
|---|---|---|
| P4-M1 | Overworld graybox: Hub and Outskirts (`WorldService`) | One compact region next to the test arena: a safe Hub where players spawn (no combat; enemies give up at its edge) and one combat area with respawning Grunts and the D Rank Gate; the area's name on the HUD |
| P4-M2 | Hunter rank and profile version 3 | Profile v3: Hunter rank (starts at Zero), one-time flags, owned Cores and the socketed Core, migrated from v2; `RankService`; rank on the HUD and character screen |
| P4-M3 | Tutorial Gate and the first Core | An easy unranked Gate in the Hub: short rooms that teach attack and dodge, a small boss, the first Monster Core granted exactly once; the next goal (F Rank trial) shown |
| P4-M4 | Core socketing | `CoreConfig` with three Cores (§24); socket and unsocket through `InventoryRequest`; the tutorial Core works (a well-timed dodge restores mana); Power counts the socketed Core; a Core screen |
| P4-M5 | F Rank trial and promotion | A trial Gate in the Hub; a trial boss in the boss arena; clearing it promotes Zero to F exactly once; the HUD shows the new rank |
| P4-M6 | Enemy roster to three types | Two more regular enemies with clear telegraphs (a ranged one and a fast charger) in the Outskirts and the D dungeon |
| P4-M7 | Main quests 1–3 (`QuestService`) | Three main quests that explain the loop (tutorial, socket the Core, F Rank trial, a D Gate); progress checked on the server; each reward once; quest tracker on the HUD |
| P4-M8 | Phase 4 review | Vertical slice acceptance criteria (§16) |

### 17.8 Phase 5 — Detailed Milestones (proposed)

Planned in v0.9.9 with the recommended options, while the Phase 1–4
Studio tests wait (the developer asked to keep building). The phase gates
still apply: if the tests find exploit, replication or data-loss bugs,
those are fixed before more Phase 5 content. Every name and number is a
placeholder to tune in playtests.

**Decisions (recommended options):**

| Question | Decision | Why |
|---|---|---|
| What do materials sell for? | A new currency, **Gold** (placeholder name), saved in the profile (version 4, starts at 0) | Selling needs something to receive; one currency keeps it simple |
| Where? | The graybox **Market** sells materials; the graybox **Forge** crafts Cores (both already stand in the Hub). Each opens its screen with a `ProximityPrompt` | Uses buildings that exist; prompts work on PC and mobile |
| Sell prices | Magic Stone 5 Gold, Monster Remains 8 Gold (a D run's materials: about 30 Gold) | First guesses |
| Craft cost | Any of the three Cores: 9 Magic Stone + 6 Monster Remains + 60 Gold (about 3–4 D runs) | A new Core every 15–20 minutes of play |
| Gold sinks | Crafting, and re-rolling a Core's value (P5-M3) | Gold must have a use; respec for Gold stays a separate suggestion (§20.2) |
| Random Core values | Each crafted Core rolls a **quality** of 90–110% that scales its effect and Power; the tutorial Echo Core is fixed at 100% | Gives a reason to craft again without new effect code |
| Re-roll (P5-M3) | At the Forge, for 40 Gold, re-roll the quality of the **socketed** Core (any Core, the tutorial's too); the new roll replaces the old one even if it is lower | One row on the Forge screen, no Core picker; a cheaper Gold sink than crafting |
| Random rooms | Handmade rooms in a random order, random enemy groups per room, the boss room always last; rolled on the server per run | Matches §27; fair for parties because everyone shares the run |
| Random rooms, details (P5-M4) | The D Gate has 3 middle rooms (Hall, Barracks, Guard Post) and each run uses **2 of them**, all different, in a random order; each middle room has 2–3 enemy groups. The entry and the boss arena never move. The Tutorial Gate and the F Rank trial stay fixed | Keeps the run length (two fights, then the boss; §29) while every run differs; fixed teaching Gates stay predictable |
| Special dungeons | A rare (10%) D run with one rule (first rule: "Frenzy": enemies move 20% faster and drop 50% more materials) | One rule first; more after playtests |
| Special dungeons, details (P5-M5) | Each D **Gate** rolls its rule every **5 minutes** (10% Frenzy) instead of each run; the Gate shows it on an orange sign and on the Gate card; a run keeps the rule it opened with. Frenzy enemies (the boss too) walk 20% faster but **never above 15** (players walk at 16); attack timings stay the same. +50% applies to the run's rolled materials (rounded half up), not to items or the bag-full swap | A timer stops "leave and enter again" fishing for Frenzy; players see the rule before they choose; walking away must stay possible |
| Daily / weekly quests | Last, and only if playtests show the core loop is fun (§17.1) | Avoid building chores on an unproven loop |
| Daily quests, P5-M8 (v0.10.7) | **Skipped for now.** Phase 5 was built while the Phase 1–4 Studio tests wait, so no playtest has judged the loop yet. Revisit after the Phase 4–5 tests and a first playtest: build them then (reusing `QuestRules`, reset by date on the server, each reward once through profile `Flags`) only if testers want to come back for the loop itself | The developer's standing instruction (recommended option): the condition in this table is not met, so the milestone waits rather than adding chores to an untested loop |
| Movement sanity checks | Server compares each character's movement with its allowed speed (walk, run, dodge) and pulls back impossible moves; logs only, no bans | Anti-exploit basics before public tests |
| Movement checks, details (P5-M6) | Every 0.25 s each character spends its horizontal distance from an allowance that grows at the **server's** WalkSpeed × 1.25 + 4 studs/s, kept up to 1.5 s' worth (lag spikes); an accepted dodge adds 18 studs; server teleports go through `MovementService:Teleport` (1 s grace); height is never checked. Too far = pulled back to the last good spot and logged (one line per player per 2 s); no kick or ban. The numbers live in server-only `ServerConfig/MovementConfig`. P5-M9: a sale, a craft, a re-roll and a Gate entry first call `MovementService:CheckNow`, which runs the check at once | Catches speed and teleport cheats without flagging dodge, lag, falls or server teleports; the on-demand check closes the gap between two regular checks (teleport, then request at once); flying and noclip are later work (done in P7-M2, §17.10) |
| Load tests | A Studio-only server stats readout and a 12-player test checklist (Studio Local Server with players) | Server size question (§20.2) |
| Load tests, details (P5-M7) | DevCommands `stats` prints players, runs, enemies, bots, server heartbeat FPS and the worst frame (10 s windows), physics FPS, memory, instances, network and movement pull backs; it warns below **50 FPS** or over **100 ms** a frame, and repeats every 5–120 s. `DungeonService:DevOpenRun` (Studio only) opens a run with 0–2 bots for one player without the Gate checks, so the checklist can fill every slot: Hub, all in runs, back in the Hub, at 4, 8 and the most players Studio allows (target 12) | All in the existing DevCommands, so no new remote or live-server code; Studio puts every client on one computer, so the numbers show trends and leaks, and the server size (§20.2) stays 12 until real playtests |

| # | Milestone | Done when |
|---|---|---|
| P5-M1 | Gold and selling (`CraftingService`, `CraftingRequest`) | Profile v4 with Gold (migrated from v3); the Market prompt opens a sell screen; selling is atomic on the server (materials down, Gold up, in one step) and rate-limited; Gold in the bag and on the Market screen |
| P5-M2 | Core crafting at the Forge | Recipes in config; crafting checks materials, Gold and the Core limit, then takes them and grants the Core in one step; a Forge screen |
| P5-M3 | Random Core values | Crafted Cores roll a quality; effects and Power scale with it; the Core screen shows it; re-roll for Gold |
| P5-M4 | Random room order and enemy groups | D runs pick the order of handmade rooms and the enemy groups on the server; always connected, the boss last; unit tests for the rules |
| P5-M5 | Special dungeon | A rare D run with the Frenzy rule, shown at the Gate and in the run |
| P5-M6 | Movement sanity checks | Impossible moves are pulled back and logged; normal play (dodge, knockback, teleports by the server) is never flagged |
| P5-M7 | Load test tools | Server stats in Studio; a 12-player test checklist with bots and runs |
| P5-M8 | Daily quests (only if the loop is fun) | Simple daily quests that reuse `QuestRules`; reset by date on the server. **Skipped for now** (v0.10.7): no playtests yet |
| P5-M9 | Phase 5 review | Exactly-once and atomic checks for every transaction; economy numbers from playtests |

### 17.9 Phase 6 — Detailed Milestones (proposed)

Planned in v0.11.0 with the developer (unlock by quest and trial, free
class change and respec in the Hub) and the recommended options for the
rest, while the Phase 1–5 Studio tests wait (the developer asked to keep
building). The phase gates still apply: exploit, replication or data-loss
bugs found in the tests are fixed before more Phase 6 content. Every name
and number is a placeholder to tune in playtests.

**Decisions:**

| Question | Decision | Why |
|---|---|---|
| How many classes in Phase 6? | **One: the Duelist** (placeholder name). The developer asked about a bigger roster (assassin, swordsman, tank, mage, archer, greatsword or axe, healer): that is the long-term roster (§6.3), built one class at a time after playtests | One class proves the class system (unlock, switch, skills, Power) without multiplying test work; §17.1 |
| What does everyone start as? | **Hunter**: today's kit (sword, 3-hit combo, dodge, Spin Slash). It stays available forever; a class is chosen on top of it | §6.3 shared baseline |
| The Duelist | Same one-handed sword, so every Core still works. Passive **Riposte**: a dodge that avoids an enemy hit opens a 1.5 s window in which the next sword hit deals +50% damage. Class skill **Lunge** (Skill 2): dash 14 studs forward and hit every enemy in that line; 25 mana, 8 s cooldown, raised by INT. Keeps Spin Slash as Skill 1 | Rewards timing, which C Rank asks for (§26), with the least new tech: no new weapon or animation set, Cores unchanged |
| Unlock (developer's choice) | Main quest 4, offered at **level 8 and F Rank**: clear the **Class Trial** Gate in the Hub, which teaches Riposte. The first clear unlocks the Duelist forever: `UnlockedClasses` and the quest flag change in one step that does not yield | §6.3: earned and understandable |
| Class change and respec (developer's choice) | **Free, at the Trainer in the Hub only** (the safe zone): pick any unlocked class, or take back every spent attribute point. Never in a dungeon or the Outskirts | Trying a class costs nothing while there is only one; the safe-area rule keeps fights fair (§20.2) |
| Profile | Version 6 adds `Class` (default `Hunter`) and `UnlockedClasses` (`{ Hunter = true }`), migrated from version 5 | Server-owned like the Hunter rank |
| Skill 2 controls | Keyboard **R**, controller **right trigger** (ButtonR2, the only free button), a second skill button on phones. Only shown for a class that has a Skill 2 | Same input layer as Skill 1 (§7.7) |
| Levels | Level cap **10 → 20**. EXP for 10→11 … 19→20: 1200, 1400, 1650, 1900, 2200, 2500, 2850, 3200, 3600, 4000. Each level still gives 3 attribute points and +5 max mana | C content needs room to grow; Power from levels keeps Gate checks meaningful |
| C Gate minimum Power | **250 → 350** (about level 8 with a Core, or level 9) | The Phase 4 review found about 260 Power after quest 3 (level 5); 350 puts the C Gate after the class trial |
| C Rank dungeon | `GrayboxC`: entry, **3 of 4** middle rooms (random order and enemy groups, P5-M4), boss arena; 5–8 minutes (§29); Frenzy allowed (P5-M5). Its Gate stands in the Outskirts | Reuses the Phase 5 dungeon rules |
| New enemies (C only) | **Shield Brute**: blocks sword hits from the front (flank it, or a Riposte hit breaks the guard). **Rift Caster**: keeps its distance and places telegraphed ground circles | Positioning and timing matter at C (§26) |
| C boss | One boss with 3 telegraphed attacks and a **second phase below 50% health** (faster, one new attack) | The first phased boss; readable first (§8) |
| C loot | More materials, a new material **Rift Crystal**, **Rare** equipment with one bonus stat (§10, §27), and a fourth Core, **Bastion Core**: using any skill gives a short shield. Its recipe needs Rift Crystals | New reasons to run C; a Core that works for every class |
| Quests | Main quest 4: the class trial. Main quest 5: clear the C Gate | Points the way through Phase 6 content |
| Bots | Bots keep the Hunter kit and work in C runs as in D | No new bot AI in Phase 6 |

| # | Milestone | Done when |
|---|---|---|
| P6-M1 | Class framework and the Trainer (`ClassService`, `ClassRequest`) | `ClassConfig` (Hunter, Duelist); profile v6; a Trainer in the Hub opens a class screen: switch to an unlocked class, reset attribute points, only in the safe zone; the class on the HUD |
| P6-M2 | Levels 11–20 | Level cap 20 with the EXP curve above; Power, mana and the character screen handle it |
| P6-M3 | Duelist: Riposte | A dodge that avoids a hit opens the Riposte window; the next sword hit deals +50%; shown on the HUD |
| P6-M4 | Skill 2 and Lunge | A Skill 2 slot for classes that have one (input, phone button, cooldown on the HUD); Lunge checked and dealt on the server; the movement check allows the dash |
| P6-M5 | Class trial and main quest 4 | The Class Trial Gate in the Hub; the first clear unlocks the Duelist exactly once; quest 4 points to it |
| P6-M6 | Two C enemies | Shield Brute and Rift Caster with their telegraphs, tested in the test arena |
| P6-M7 | C Rank dungeon | `GrayboxC` with random rooms, its Gate in the Outskirts, minimum Power 350 |
| P6-M8 | C boss | A phased boss in the C arena |
| P6-M9 | C loot and main quest 5 | Rift Crystal, Rare items with a bonus stat, the Bastion Core recipe; quest 5 |
| P6-M10 | Phase 6 review | Class unlock and switch exactly once and safe; C balance numbers; review draft |

### 17.10 Phase 7 — Detailed Milestones (proposed)

Hardening, polish and the public release (§17.1, §28). Detailed in
v0.12.0 under the developer's standing instruction (keep building with
the recommended option, record it here, skip the Studio tests for now)
while the Phase 1–6 tests wait. The milestones that need only code come
first, in order of risk; the others need the developer (assets, names,
real players, Roblox forms). The phase gates still apply: data-loss,
exploit and replication bugs found in the tests are fixed first.

**Decisions:**

| Question | Decision | Why |
|---|---|---|
| Order while the tests wait | P7-M1 (persistence) → P7-M2 (anti-exploit) → P7-M4 (UI polish) → the code part of P7-M3 (mobile performance). P7-M5 to P7-M10 wait for the developer | Lost data and exploits are the hardest problems to fix after release; the rest needs assets, decisions or players |
| A leave save fails (P7-M1) | The server keeps the profile (it still holds the lock) and tries again in the background after 5, 10, 20, 30, 60, 60, 60 and 60 s (about 5 minutes; each try asks the DataStore up to 3 times). A player who comes back to the same server first gets that profile back (`ProfileSession.resume`). The server closing makes one last try | Before, the progress since the last autosave was lost, and a rejoin to the same server loaded the older autosave (the lock was still this server's) |
| When the tries stop | Saved and released; the lock is no longer this server's (another server took it after 180 s, or a save that "failed" had been written and only the reply was lost); a damaged record. After the last try the profile stays kept until the player comes back or the server closes | Every write still checks the lock, so a late try can never overwrite another server's data |
| A load during the close | The close waits for loads too, and a load stops waiting for another server's lock once the server is closing | A load that ended after the close would hold the lock for 3 minutes |
| Profile size | Budget: 256 KB per stored record, 1/16 of a DataStore value (4,194,304 characters). The biggest profile the save keeps (every list at its limit, 500 flags) is about 107,000 characters; a Lune test encodes it as JSON like Roblox does | Room for later content without a migration |
| A count limit on `Flags` and `Equipped` | **No.** Only server code adds them, with names from the configs. Dropping a flag could give a once-ever reward again | A limit would risk more than it saves |
| Studio failure test | `PlayerDataService:DevFailRequests(n)` (Studio only): the next n DataStore requests fail | The developer can watch the retries in the Output (`docs/tests/P7-M1.md`) |
| Flying (P7-M2) | At every movement check a ray looks down for solid ground. A root more than **12 studs** above it must drop **20 studs every 2.5 s**; one that does not is pulled back to where it last stood | A jump stays under 12 studs, and a real fall drops hundreds of studs in 2.5 s, so only hovering is caught |
| Walking through walls (P7-M2) | **Every frame** a ray follows the line from the last position known to be clear to the current one. A line that goes **0.5 studs** into or through a solid part (one players collide with) is pulled back to the clear position. Characters, enemies, bots and parts players walk through (zones, open doors) are ignored | A character's centre stays about a stud from any wall; tracing every frame keeps the line short, so turning a corner never counts |
| Attacks and revives (P7-M2) | `MovementService:CheckNow` before every attack and skill (not the dodge) and every revive check; a character pulled back is refused (`PulledBack`) or counts as too far | Closes the gap between two regular checks: teleport, hit (or revive), teleport back |
| Remote fuzzing (P7-M2) | A Lune test sends 3,000+ bad and random values through each remote's checks and rules (every remote that changes a profile); the Studio half is a client snippet that fires junk at all six request remotes (`docs/tests/P7-M2.md`) | The handlers need Roblox; their checks and rules are pure and fully covered |
| Kicks and bans | **Still none**: every movement check logs and pulls back only | False positives must be measured in real play first (P7-M8) |
| Message line (P7-M4) | **One line** at the top (`Shared.Ui.MessageQueue`). Notices (level up, promotion, entering an area, a new quest goal, party and run events) wait in line and are never replaced; while others wait each shows at most 2.5 s; at most 5 wait (the oldest waiting one is dropped); a repeat of a waiting notice is dropped. Feedback (refusals, cooldowns, lock messages) shows at once, replaces older feedback and pauses the notice, which comes back with the time it had left (at least 1 s) | A second line would sit on the dungeon run banner; pausing keeps both kinds readable without losing a notice |
| Quest log (P7-M4) | A window built on the client from the two quest attributes and `QuestConfig` (`QuestRules.log`): done quests, the current quest with every step and its reward, and the quests still to come (titles only). No server change | Main quests are done in order, so the attributes already say everything |
| Settings (P7-M4) | Mouse camera speed (`UserInputService.MouseDeltaSensitivity`, 0.25 to 2 in steps of 0.25, starts at 1 each visit) and a controls list read from `InputConfig`. **Not saved**: saving needs a profile version 7 and a remote, for one number. Phones and controllers use Roblox's own Camera Sensitivity setting | Roblox's menu already covers touch and controller camera speed; saving can come later if players ask |
| Per-frame work (P7-M3) | Audited. On the client only three things run every frame: the HUD cooldowns (they change nothing while no cooldown runs), turning to face a locked target (only while locked; the release check runs every 0.1 s) and the frame rate readout (only while it is on). Timers (run clock, party list, revive panel, shop distance) run every 0.2 to 0.5 s. The Riposte window is read when its attribute changes, not every frame. Server loops are measured with the P5-M7 load tools | A phone spends its frame on drawing; the scripts already leave it alone |
| Effects and parts (P7-M3) | Every effect part (bot swings, telegraphs, Core burns and shockwaves, the client's previews) is anchored, does not collide, touch, cast shadows or show up in rays, and is removed after a fixed time. Billboards are drawn up to 80 to 120 studs only (the enemy "!" alert now too). At most **10** damage numbers at once (the oldest goes first). The graybox world is about 100 parts | Nothing piles up during a long fight; the numbers still read well with a full party |
| Release candidate prep (P7-M10) | Claude drafts `docs/PHASE7_REVIEW.md` (a second reading of every Phase 7 path) and `docs/RELEASE_CHECKLIST.md` (tests, the developer's milestones, place setup, security, launch day, rollback) now; the developer finishes them after the tests and P7-M5 to P7-M9. New art with ladders, moving platforms, seats or jump pads needs a movement rule first | The launch steps are the developer's; writing them down early shows what still blocks the release |
| Measuring on a phone (P7-M3) | Settings → "Frame rate" On shows frames per second and the slowest frame (over 1 s) in the top right corner. Off at every join; while off nothing runs every frame | The developer needs a number to report from a real phone; Roblox's own stats are not on every device |
| New menu buttons (P7-M4) | "Quests" and "Settings" are a second column left of "Stats" and "Bag"; keys `J` and `K`. No controller button (all are taken): a controller reaches them with Roblox's UI selection (Select / View) | Above "Party" the buttons would leave the screen on small phones; below "Stats" they would sit on the touch buttons |
| P7-M5 code part | Claude writes the code the art needs before the developer starts: climbing (below) and sound support (below). The art, animations and sounds themselves stay the developer's | Recommended option under the standing instruction while the tests wait; nothing new for players until the developer adds assets |
| Climbing (P7-M5) | A character in the air with a **TrussPart, or a part tagged `Climbable`**, within **3 studs** of its root (the server's own `GetPartBoundsInRadius`) is held up like on the ground: not flying, and a pull back returns to that spot. A ladder built from plain parts needs the tag. The test arena gets a 30-stud TrussPart (`ClimbTower`). Moving platforms, seats that move and jump pads still need their own rule | Roblox characters climb trusses on their own; the client's Humanoid state is never trusted. A cheat could only hover right next to a ladder |
| Sounds (P7-M5) | `SoundController` plays short sounds **on the player's own device** (nobody else hears them): the six combat actions with their animation, and Hit, Riposte, Guarded, Evaded, Hurt and Notice (when a gold notice comes on the line, once). Ids in `SoundConfig` (0 = silent); the same sound starts at most every 0.08 s; a sound that cannot load is named in the Output. Sounds from the Creator Store made by Roblox, or uploaded under the Group (`docs/SOUNDS.md`) | Same pattern as animations: the game works before any asset exists. Sounds everyone hears (enemy warnings, teammates' swings) need the server and are only suggested |

| # | Milestone | Who | Done when |
|---|---|---|---|
| P7-M1 | Persistence failure tests | Code | DataStore errors, a lost reply, a server shutting down, a lock held by another server, the biggest profile: no loss beyond the last save and no duplication (Lune tests); Studio checks in `docs/tests/P7-M1.md` |
| P7-M2 | Anti-exploit audit | Code | Flying and walking through walls caught (`MovementService`); combat ranges use the on-demand movement check; every remote fuzzed with bad payloads in Lune |
| P7-M3 | Mobile performance | Code, then the developer on a phone | Code part: limits on effects and parts, fewer per-frame loops. Then a low-end phone holds a steady frame rate in the Hub, the Outskirts and a full party run |
| P7-M4 | UI polish | Code | A message queue (messages never overlap), a quest log, a settings screen (camera sensitivity, controls) |
| P7-M5 | Art, animation and sound | Code part by Claude, then the developer | Code part: climbing is not flying, sound support (`docs/tests/P7-M5.md`). Then the graybox replaced; assets uploaded under the Group by the developer (§21) |
| P7-M6 | Names and story | Developer | Placeholder names replaced; story and tutorial texts written with the developer |
| P7-M7 | Daily quests, if wanted | Developer decides | The P5-M8 decision revisited with playtest results |
| P7-M8 | Friends playtest | Developer | A test round with friends; balance and fun notes acted on; whether the test arena ships |
| P7-M9 | Roblox requirements | Developer | Maturity questionnaire and community standards (the developer answers them) |
| P7-M10 | Release candidate | Both | Launch checklist; the MVP is public (§28) |

### Phase gates
- Do not build the dungeon until the combat sandbox is fun and stable.
- Do not build the Open World until the graybox dungeon loop works.
- Do not build many enemies before one enemy AI is reliable.
- Do not build bots (3c) before parties and revive (3b) work.
- Do not build Core crafting or selling before socketing the tutorial
  Core works.
- Do not add class progression before base combat and stats are defined.
- Do not introduce separate Places / `TeleportService` until same-server
  dungeon sessions have been evaluated.
- Do not expand content while critical exploit, replication, or data-loss
  issues remain.

------------------------------------------------------------------------

## 18. Future Expansion (Not MVP)

- More weapon types
- Class specialization and evolution
- Dungeon ranks B and above (§29)
- Elite and hidden dungeons
- Original summon / companion system (parked, §18.1; separate from bot
  companions in §25)
- Larger explorable regions
- Raid bosses
- Guilds
- Trading (only with strong anti-exploit and economy safeguards)
- Seasonal content
- Cosmetic progression
- Optional hard-lock camera mode

Removed in v0.3: shadow-themed summon mechanic.

Prioritize these only after the MVP has a fun and stable core loop.

------------------------------------------------------------------------

### 18.1 Parked ideas (kept, not scheduled)
- **God pacts per class:** a pact with one of the hidden gods.
- **Summon / companion system:** the old shadow summon stays removed
  because it resembled an existing IP; an original design may return.

## 19. Monetization Principles

Potential optional monetization: character cosmetics, weapon skins,
emotes, cosmetic effects, private servers, optional battle pass (later).

Principles:

- No pay-to-win advantages.
- Do not sell combat power that invalidates earned progression.
- Make paid and earned rewards clearly distinguishable.
- Keep the core gameplay loop enjoyable without spending Robux.

------------------------------------------------------------------------

## 20. Confirmed Decisions and Remaining Questions

### 20.1 Confirmed (v0.4.1)

| Area | Decision |
|---|---|
| Developer level | Beginner; step-by-step explanations in Thai |
| Workflow | Rojo + Git |
| Devices | PC + Mobile, equal priority |
| Audience | Public release; 12 players per server |
| Combat | Hybrid, soft target lock |
| Camera | Third person, default camera + shoulder offset |
| First weapon | One-handed sword, 3-hit combo |
| Dodge | Dash + i-frames + cooldown |
| Skill resource | Mana + cooldown |
| First skill | Spin Slash (area around player) |
| Death in dungeon | Downed → teammate or bot revive (costs 30% of max mana); all down = fail; true solo = fail |
| Death in overworld | Respawn at Hub, no penalty |
| AGI effect (v0.5.2) | Dodge cooldown (§6.2) |
| Power formula (v0.5.4) | Level, spent attribute points, Attack, Defense (§6.4) |
| Dungeon runs (v0.6.0) | Same server; graybox areas built in code, one per run; Gate and exit are server-checked `ProximityPrompt`s (§5.2) |
| D run length (v0.6.0) | Target 3–5 minutes; hard limit 15 minutes |
| Dungeon rewards (v0.6.3) | Per-player rolls on clear from server-only `LootConfig`; grant id stored in the profile; full bag → materials; no completion reward for a failed run (§10) |
| Terminology | Keep Hunter / Gate / letter ranks (§29); shadow summon removed |
| Name (v0.4) | VOIDRA |
| Signature system (v0.4) | Monster Cores |
| Combat feel (v0.4) | Mix of action, timing and skills; simple on mobile |
| Dungeons (v0.4) | Room-to-boss, randomized, normal and special |
| Growth (v0.4) | Level, equipment and skills matter about equally |
| Bots (v0.4) | Up to 2 in one-player runs, Phase 3c |
| Hunter ranks (v0.4) | Zero → … → Absolute Zero; promotion by trial boss |
| Gate entry (v0.4) | Minimum Power, server-calculated; D 100, C 250 to start (C 350 since v0.11.7, P6-M7) |
| Dungeon rank order (v0.4.1) | D in Phase 3, C in Phase 6 |
| F Rank trial (v0.4.1) | Built in Phase 4 with the tutorial |
| Phase order | Graybox dungeon loop before Open World |
| Party | Same-server only; no join-in-progress |
| Class system | Unlock later through progression |
| PvP | Disabled |
| Persistence | Phase 2, with session locking |
| Experience owner (v0.4.9) | A Roblox Group (Community); 100 Robux once |

### 20.2 Remaining questions (not blocking Phase 1)

| Decision | Current proposal | Decide by |
|---|---|---|
| Exact PC / controller key bindings | Proposed in M2, tuned in playtest | M2 |
| Attribute reset (respec) for players | Decided v0.11.0: free at the Trainer in the Hub (safe zone only), with class change (§17.9) | P6-M1 |
| Power weights for Cores and skills | Cores: each socketed Core adds its `Power` from `CoreConfig` (20 for now, P4-M4, §6.4); skills when more exist | Cores: done (tune in playtest); skills: Phase 6 |
| Enemy scaling per player and per bot | +60% health and +10% damage per extra player; bot = 0.5 player (P3b-M4, P3c-M3; tune in playtest) | Phase 3b–3c |
| Final names and effects of the first three Cores | Effects built in P4-M4 (§24): dodge restores mana, Spin Slash burns, last combo hit sends a shockwave; names Echo / Ember / Quake are placeholders | Names: with the story (Phase 4) |
| F Rank trial boss design | Built in P4-M5: the Trial Sentinel in a 64 × 64 arena like the D boss's (§8, §29); tune in playtest | Done (tune later) |
| Death penalty in overworld beyond MVP | None | Phase 4 |
| Story, factions, god and enemy names | To be written | Phase 4 |
| Class roster | Decided v0.11.0: the Duelist in Phase 6; the long-term roster in §6.3, one class at a time after playtests | Order after playtests |
| Class switching / respec | Decided v0.11.0: free, safe-area rule (the Trainer in the Hub) | P6-M1 |
| Server size | 12, tune after load testing | Phase 5 |
| World size and streaming strategy | One compact region | Phase 4 |
| Always-on shoulder camera | Shift Lock on PC; centred focus elsewhere | After the M1 playtest |

------------------------------------------------------------------------

## 21. Risk Register

| Risk | Mitigation |
|---|---|
| Latency makes combat feel delayed; dodges feel unfair | Local animation/VFX first; telegraphs ≥ ~0.4–0.6 s; capped ping allowance for i-frames; test with simulated lag |
| Client-owned character movement (teleport/speed exploits) | Range checks with tolerance; movement sanity checks (P5-M6: `MovementService` pulls back and logs impossible horizontal moves); session access from membership, never from position or `Touched` |
| Enemies controlled by a client | `SetNetworkOwner(nil)` on enemy parts |
| Remote abuse (spam, NaN, fake references, huge payloads) | `Validate` + `RateLimiter` on every remote; action whitelist; ID lookup in server registry |
| `StreamingEnabled` removes instances from clients | Nil-safe client code from Phase 1; atomic enemy models; `RequestStreamAroundAsync` before moving players |
| Camera / lock-on complexity on mobile | Soft lock only; keep the default camera |
| Data loss or item duplication | Session-locked profiles in Phase 2; schema versioning; test failures in a dev experience |
| Dungeon sessions leaking state or memory | `ContextId` everywhere; strict cleanup on session end; test empty-session cleanup |
| Animations failing to load | Upload under the Group that owns the experience (decided v0.4.9); `docs/ANIMATIONS.md` |
| Sounds failing to load | Sounds made by Roblox, or uploaded under the Group; `SoundController` names a sound that cannot load in the Output (P7-M5); `docs/SOUNDS.md` |
| Beginner workflow friction (Rojo, Git) | Step-by-step setup guide in M0; GitHub Desktop; small milestones |
| Claude cannot run Studio | Detailed test checklists; unit tests for pure logic with Lune where possible |
| Malicious Toolbox models/plugins | Do not use script-containing free models without review; `LoadStringEnabled` off |
| Bot companion AI is the most complex AI in the game | Build after parties/revive work (3c); add behaviours one at a time: follow → attack → revive → dodge; reuse the central AI loop |
| Duplication through crafting, selling, or replayed reward requests | Atomic, idempotent server transactions on the session-locked profile; no trading |
| Power formula imbalance (new players blocked, or Gates trivial) | Data-driven weights; test that a new character meets the D minimum; tune after Phase 3 playtests |
| Content suitability for younger players | Keep dark themes mild; answer the Roblox maturity questionnaire accurately in Phase 7 |
| Terminology resembling an existing IP (Hunter / Gate / letter ranks) | Accepted by the developer for now; shadow summon removed; revisit before public launch if needed |
| Roblox publishing requirements | Complete the maturity/compliance questionnaire and review Roblox community standards in Phase 7 |

------------------------------------------------------------------------

## 22. Project Guiding Principle

**Build Small, Scale Smart.**

The first version does not need a huge world, dozens of classes, or
hundreds of items. It needs one satisfying gameplay loop that works
reliably with multiple players.

> Every dungeon run should give the player a reason to believe they are
> getting stronger — and a reason to discover what lies beyond their
> current limits.

------------------------------------------------------------------------

## 23. Changelog

### v0.12.5
- P7-M5 (code part): **climbing** (§17.10): a TrussPart or a part tagged
  `Climbable` within 3 studs holds a character up, so ladders are not
  pulled back as flying (`MovementRules.airStep` "Climbing",
  `MovementConfig.ClimbReach`); a TrussPart in the test arena.
  **Sound support** (§17.10): `SoundController`, `SoundConfig` (all ids
  0, so the game is still silent), `Shared.Ui.SoundRules`, called by
  `CombatController` and `HudController`; guide `docs/SOUNDS.md`. No
  change to saved data. §1.3, §17.10, §21.

### v0.12.4
- P7-M10 (prep): **Phase 7 review draft** (`docs/PHASE7_REVIEW.md`):
  persistence, movement checks, UI and performance read again; no new
  bugs, no code change. Hardening candidates listed, the most important
  for P7-M5: ladders, moving platforms, seats and jump pads need a
  movement rule before the art ships. **Launch checklist draft**
  (`docs/RELEASE_CHECKLIST.md`, Thai) for the developer. §1.3, §17.10.

### v0.12.3
- P7-M3 (code part): **mobile performance** (§17.10). Audit of every
  per-frame loop and effect (recorded in §17.10). Changes: at most 10
  damage numbers at once (`Shared.Util.FifoLimit`); the HUD changes
  nothing on frames without a cooldown and reads the Riposte window on
  change; the target lock sets `AutoRotate` once; the enemy alert
  billboard is drawn up to 80 studs. New Settings toggle "Frame rate"
  (`Shared.Ui.FrameMeter`) for the phone test (`docs/tests/P7-M3.md`).
  No server rule change and no change to saved data. Every Phase 7 code
  milestone is written. §1.3, §17.10.

### v0.12.2
- P7-M4: **UI polish** (§13, §17.10). The HUD message line goes through
  `Shared.Ui.MessageQueue`: notices wait their turn and are never
  replaced, feedback shows at once and pauses the notice
  (`HudController:ShowNotice` next to `ShowMessage`). A quest log
  (`QuestRules.log`, `J` or the "Quests" button) and a Settings screen
  (`SettingsController`: mouse camera speed, the controls list from
  `InputConfig`). New shared modules `UiConfig`, `MessageQueue` and
  `ControlsList`, a second column of menu buttons (`Hud.MenuWindow`). No
  server change and no change to saved data. Decided (recommended
  option): one message line, settings not saved. §1.3, §13, §17.10.

### v0.12.1
- P7-M2: **anti-exploit audit** (§17.10). `MovementService` now catches
  flying (more than 12 studs above solid ground without dropping 20
  studs every 2.5 s: pulled back to the last ground spot) and walking
  through walls (every frame, the line from the last clear position may
  not go 0.5 studs into or through a solid part: pulled back to the
  clear position). Attacks, skills and revive checks call
  `MovementService:CheckNow` first, so a teleport cannot land one hit
  or revive. New Lune fuzz test `tests/RemoteFuzz.spec.luau` (every
  remote that changes a profile, 3,000+ values per argument). Still no
  kicks or bans. §1.3, §17.10.

### v0.12.0
- **Phase 7 has started** under the developer's standing instruction:
  §17.10 is detailed (the order of the code milestones, who does what,
  the P7-M1 decisions). §1.3, §17.10.
- P7-M1: **persistence failure handling** (§14.7). A failed leave save
  is kept and tried again in the background for about 5 minutes; a
  player who comes back to the same server gets the newest profile back
  (`ProfileSession.resume`); the close makes one last try for kept
  profiles and waits for loads; a load stops waiting for another
  server's lock once the server closes. New Lune tests: failed leave
  saves, a lost reply, a takeover after a failure, the retry loop, and
  the biggest profile (about 107,000 characters, budget 256 KB). Studio
  test command `PlayerDataService:DevFailRequests(n)`. Decided
  (recommended option): no count limit on `Flags` and `Equipped`. No
  change to saved data.

### v0.11.10
- P6-M10: **Phase 6 review draft** (`docs/PHASE6_REVIEW.md`) and the
  Phase 6 loop test (`docs/tests/P6-M10.md`). Phase 6 is complete in
  code. The review checked every Phase 6 path (class change and respec,
  the Duelist unlock, Riposte, Lunge, the guard, the C Gate, the boss
  phase, the skill shield, quests 4 and 5): each changes the profile in
  one step that does not yield and checks every client value. Fixed: the
  Trainer now refuses a dead character (`NotAlive`), as `ClassService`'s
  header always said. C balance numbers worked out from the configs
  (about 850 EXP and 97 Gold per C run, a Bastion Core in about 4 runs, a
  Rare item in about 8; with gear the C Gate's 350 Power is reached at
  level 7, one level earlier than §17.9 planned: kept until playtests).
  Decided under the developer's standing instruction (recommended
  option): the Shield Brute and Rift Caster **stay in the test arena**
  while the Phase 6 tests run (tests/P6-M6.md uses them); whether the test
  arena ships at all is a Phase 7 decision. §1.3, §8.

### v0.11.9
- P6-M9: **C loot and main quest 5** (§10, §17.9, §24, §29). New material
  **Rift Crystal** (C Gate only, sells for 25 Gold). **Rare items** with a
  fixed bonus stat, the other slot's stat: Rift Edge (Attack 7, Defense 2)
  and Rift Mail (Defense 7, Attack 2), one C item drop in four. A fourth
  Core, **Bastion Core** (`SkillShield`): using a skill gives a 20-point
  shield for 4 seconds that enemy hits use up before health; recipe 12
  Magic Stone, 8 Monster Remains, 4 Rift Crystal, 120 Gold. Main quest 5
  **Into the Rift**: clear a C Rank Gate (+600 EXP, 6 Magic Stone, 3 Rift
  Crystal). No profile change (still version 6). Decided under the
  developer's standing instruction (recommended options): the bonus stat
  is fixed per type, not rolled (no profile change, easy to read); the
  shield comes on every skill use, hit or miss, and a new one replaces
  the old one; quality scales the shield's points, not its time; Rift
  Crystal only drops in the C Gate; quest 5 has one step because the C
  Gate needs Power only. The bag and Forge screens are wider, Gold moved
  to the bag's totals line, and the Forge screen shrinks to fit short
  screens. §1.3, §9, §10, §11, §24, §27.

### v0.11.8
- P6-M8: the **C boss**, the **Rift Tyrant** (§8, §17.9), replaces the
  Hollow Warden in `GrayboxC`'s Boss Arena. Three telegraphed attacks
  (Crush, Quake, Rampage), then a **second phase** at or below half
  health (`Phase2`, pure `ServerModules/BossPhases`): faster, shorter
  rests, dark red, and a new attack, Rift Burst (a circle under its
  target). The `BossPhase` model attribute lets the boss bar show
  `Phase 2` and a one-time "enraged" message. Decided under the
  developer's standing instruction (recommended options): telegraphs
  keep their length in phase 2 (readable first, §8), so "faster" means
  walk speed +25% and rests −30%; the phase 2 walk speed never exceeds
  the dungeon cap (15, players walk 16), also under Frenzy; the new
  attack reuses the Rift Caster's circle under the target, so there is no
  new tech; phase 2 starts at half of the scaled health in party runs and
  never ends; the phase change itself has no pause or invulnerability
  (no new animation yet); a hint in the Boss Arena warns about phase 2.
  §1.3, §8, §9, §14.2.

### v0.11.7
- P6-M7: the **C Rank dungeon** (§9, §17.9). `GrayboxC` ("Rift Hollow"):
  the Entry, 3 of 4 middle rooms (Shield Wall, Caster Hall, Brute Pen,
  Crossfire) in a random order with random enemy groups (P5-M4), and the
  Boss Arena; Frenzy allowed. Its Gate stands in the Outskirts (`GateC1`
  in `tools/gen_overworld.py`). The C Gate's minimum Power goes from 250
  to **350** (`RankConfig`). Loot `LootConfig.Runs.GrayboxC`. Decided
  under the developer's standing instruction (recommended options): the
  Hollow Warden stands in as the boss until P6-M8, so the dungeon can be
  played and tested now; every middle-room group has a Shield Brute or a
  Rift Caster; the C Gate needs Power only (Hunter rank does not block
  entry, §29); its Gate is 100 studs north of the D Gate on the same
  east side, more than 50 studs from the nearest enemy; the loot is a
  placeholder (more materials, the Uncommon starter items) until P6-M9;
  the C enemies still do not appear in the Outskirts; the test arena
  keeps its Shield Brute and Rift Caster for testing until the Phase 6
  review (P6-M10) decides. §1.3, §5, §6.4, §9, §14.2, §20, §29.

### v0.11.6
- P6-M6: two **C Rank enemies** (§8, §17.9). **Shield Brute**: 260 HP,
  Bash (box) and Rush (line, dash), a long recover after each attack, and
  a **guard** (`Guard`, pure `ServerModules/GuardRules`): basic sword
  hits from within 60° of its front are blocked (no damage, message
  `Blocked! Hit it from the side or back`); a Duelist's Riposte hit from
  the front breaks the guard for 3 s. **Rift Caster**: 110 HP, keeps its
  distance, RiftCircle (radius 6) on the ground where its target stands
  (`AtTarget`, checked by `EnemyAttacks.badAtTarget`) and Repel up close.
  `EnemyService:ApplyDamage` takes an optional `HitInfo` from the sword
  (`CombatService`) and bots (`BotService`); feedback reaches the player
  as `CombatFeedback` kind `Guard` (no new remote). Decided under the
  developer's standing instruction (recommended options): only basic
  sword hits are blocked (skills and Core effects get through, so every
  class has an answer); the front is 60° either side; the Riposte hit
  that breaks the guard also deals its damage; bots' swords are blocked
  too (they do not flank yet, a known limit); the caster's circle stays
  where the target stood (walking out avoids it); both enemies stand in
  the test arena only until the C Rank dungeon (P6-M7) and never in the
  Outskirts (C content only). §1.3, §8, §14.2.

### v0.11.5
- P6-M5: the **Class Trial** and main quest 4 (§17.9). A new Gate in the
  Hub (`TrialClass`, F Rank, behind the Trainer) that needs **level 8 and
  F Rank**: `DungeonConfig` gains `MinLevel`, `MinHunterRank` and
  `UnlocksClass`, and `DungeonRules.checkEntry` / `splitParty` refuse
  `LowRank` and `LowLevel` from the profile (party members too). Its
  rooms teach Riposte (two Grunts, two Rift Hounds, the Trial Sentinel).
  The first clear unlocks the Duelist: `RewardService` calls
  `ClassService:UnlockClass` and sets the flag `ClassTrial:Duelist`
  (`ClassRules.trialFlag`) in one step that does not yield. Main quest 4
  `A Class of Your Own`: reach level 8 (new step kind `LevelAtLeast`),
  then clear the Class Trial; +300 EXP, 5 Magic Stone, 3 Monster
  Remains. Decided under the developer's standing instruction
  (recommended options): the Gate itself checks level and rank, so the
  unlock is safe whatever the quest state, and the quest's level step
  only explains why; replays give nothing (no farming in the Hub); a
  player who already has the class (test tool) gets the flag only;
  `ClassService` moves before `RewardService` in Bootstrap (a service
  may only use services above it); a level change re-checks quests a
  moment later (`task.defer`), because a quest's own EXP reward can
  change the level. New test tool `RewardService:ResetClassTrial`.
  §1.3, §5.2, §14.2, §14.4.

### v0.11.4
- P6-M4: Skill 2 and the Duelist's **Lunge** (§7.7, §17.9). New action
  `Skill2` (`R`, right trigger, a phone button left of Attack that is
  hidden unless the class has a Skill 2); `ClassConfig` `Skill2`,
  `ClassRules.skill2`. Lunge (`CombatConfig.Lunge`): 25 mana, 8 s, 30
  damage raised by INT, a 14-stud dash towards the aim target or where
  the character faces, hitting every enemy in a 5-stud-wide line. Decided
  under the developer's standing instruction (recommended options): the
  dash is client movement like the dodge, and `MovementService:AllowDash`
  allows it once the server accepts the skill; a wall cuts the dash and
  the hit line short (never through walls); the Lunge ends the combo; it
  gets no Riposte bonus (sword hits only); the HUD slot sits left of
  Dodge so the level and Power keep their room. Pure
  `Combat/LungeRules` (with tests). §1.3, §7.7, §14.2.

### v0.11.3
- P6-M3: the Duelist's passive **Riposte** (§17.9). An enemy hit that
  lands during the dodge opens a 1.5 s window (plus the player's ping,
  capped, as for the dodge); the next sword swing that hits deals +50%
  and closes it. Decided under the developer's standing instruction
  (recommended options): a swing that hits nothing keeps the window, so
  a miss does not waste it; every enemy the swing hits gets the bonus;
  Spin Slash and the Ember burn get no bonus; the Quake shockwave uses
  the hit's damage without the bonus; a new evaded hit restarts the
  window. `ClassConfig` gains `Passive` and `Riposte`, pure
  `Combat/RiposteRules` and `ClassRules.passive` (with tests),
  `CombatService` (the `RiposteUntil` attribute, `AttackResult`
  `Riposte`), HUD timer and cyan damage numbers. §1.3, §14.2.

### v0.11.2
- P6-M2: levels 11–20 (§6.1, §17.9). `ProgressionConfig.MaxLevel` 20
  and the Phase 6 EXP steps; level 10 saves carry on without a
  migration. New tests: the real curve and totals, a level 10 save
  earning towards 11, max mana and Power at level 20. Until the C Rank
  content (P6-M6 to P6-M9), levels past 10 come slowly from D runs and
  quests. §1.3.

### v0.11.1
- P6-M1: class framework and the Trainer (§17.9). Profile version 6
  (`Class`, `UnlockedClasses`; migration from v5, repairs, tests).
  `ClassConfig` (Hunter, Duelist), pure `Progression/ClassRules` (with
  tests), `ClassService` (Class attribute, `UnlockClass` from server
  code only, `ClassRequest("SetClass", classId)` and
  `ClassRequest("ResetAttributes")` at the Trainer: rate limit, value
  checks, `MovementService:CheckNow`, range, Hub safe zone, one step),
  the Trainer post in the Hub (`Overworld/Npcs/Trainer`),
  `ClassController` and `TrainerPanel`, the class on the HUD and the
  character screen, the class in DevCommands `status`. §1.3, §14.2,
  §14.4, §14.7.

### v0.11.0
- Phase 6 plan (§17.9), with the developer: one class first, the
  **Duelist** (Riposte after a well-timed dodge, Lunge as Skill 2),
  unlocked by main quest 4 and a Class Trial Gate (level 8, F Rank);
  class change and attribute respec free at a Trainer in the Hub (safe
  zone only); profile version 6. Recommended options for the rest:
  levels to 20, the C Gate at 350 Power, the C Rank dungeon with two new
  enemies, a phased boss, Rare items, Rift Crystal and the Bastion Core.
  The long-term class roster (§6.3) answers the developer's question
  about many classes. Phase 7 outline (§17.10). §1.3, §20.2, §29.

### v0.10.8
- P5-M9: Phase 5 review draft (`docs/PHASE5_REVIEW.md`) and the economy
  loop test (`docs/tests/P5-M9.md`). Phase 5 is complete in code (P5-M8
  skipped for now). Fixed in the review: a cheat could teleport to a
  shop or a Gate and send the request before the next movement check
  (every 0.25 s). `CraftingService` (sell, craft, re-roll) and
  `DungeonService` (Gate entry) now call `MovementService:CheckNow`
  first (pure `MovementRules.isAccepted`, with tests). §1.3, §14.2,
  §17.8 table.

### v0.10.7
- P5-M8 (daily quests) skipped for now (§17.8): its condition, playtests
  showing the core loop is fun, is not met while the Phase 1–4 Studio
  tests wait. Recorded under the developer's standing instruction
  (recommended option). Revisit after the Phase 4–5 tests and a first
  playtest. §1.3.

### v0.10.6
- P5-M7: load test tools (§17.8, Studio only): DevCommands `stats`
  (server load lines and warnings; `DevRules.describeServerStats`,
  `statsWarnings`, `statsInterval`, with tests) and
  `DungeonService:DevOpenRun` (a run with bots for one player, without
  the Gate checks); a 12-player load test checklist with a results table
  (`docs/tests/P5-M7.md`). The server size stays 12 until the results
  come in (§20.2) (decision details added to the §17.8 table). §1.3,
  §14.2.

### v0.10.5
- P5-M6: movement sanity checks (§17.8, §21): `MovementService` (after
  `WorldService` in the start order), server-only
  `ServerConfig/MovementConfig`, pure `ServerModules/MovementRules`. An
  allowance from the server's WalkSpeed (with slack, kept 1.5 s for lag)
  is spent by horizontal moves; impossible moves are pulled back and
  logged, nobody is kicked. Dodges add allowance (`CombatService`); every
  server teleport uses `MovementService:Teleport` (`DungeonService`); test
  checklists use it through DevCommands instead of Command Bar `PivotTo`
  (decision details added to the §17.8 table). §1.3, §14.2, §14.4.

### v0.10.4
- P5-M5: special dungeon (§9, §17.8): `DungeonConfig.SpecialRules`
  (Frenzy: enemies walk 20% faster, at most 15; materials +50%),
  `Special` on the D Gate (10% every 5 minutes, rolled per Gate, not per
  run), the rule sign and Gate card line, the run banner, faster enemies
  (`EnemyScale.Speed`), the material bonus in `RewardService`
  (`RewardRules.withBonus`), `DungeonRules.rollRule`, `ruleWalkSpeed`,
  `describeRule`, `checkSpecial`; Studio-only
  `DungeonService:SetGateRule` (decision details added to the §17.8
  table). §1.3, §14.2, §27.

### v0.10.3
- P5-M4: random room order and enemy groups (§9, §17.8): `DungeonConfig`
  `MiddleRooms` and room `Groups`; the D Gate picks 2 of 3 middle rooms
  (Hall, Barracks, new Guard Post) in a random order and one enemy group
  in each, rolled once per run on the server (`DungeonRules.rollRooms`,
  `session.Layout` in `DungeonService`); `DungeonRules.checkLayouts` at
  startup; the boss room and the entry never move (decision details
  added to the §17.8 table). §1.3, §14.2, §27.

### v0.10.2
- P5-M3: random Core values (§14.7, §17.8, §24): profile version 5
  (`Quality` on every Core, migrated at 100), quality 90–110% rolled for
  crafted Cores and scaling Power and effect strength (`CoreRules`),
  the `CoreQuality` player attribute, the Core screen shows quality,
  `CraftingRequest("Reroll")` at the Forge for 40 Gold (decision added
  to the §17.8 table). §1.3, §14.2.

### v0.10.1
- P5-M2: Core crafting at the Forge (§17.8, §24): `EconomyConfig`
  recipes (every Core: 9 Magic Stone, 6 Monster Remains, 60 Gold),
  `Economy/CraftRules`, `CraftingRequest("Craft", coreType)` (atomic with
  the Core grant, rate-limited, distance-checked), the Forge's anvil in
  `Overworld/Shops`, the client Forge screen (`ForgePanel`); the shop
  screens' ScreenGui is now `Shops`. §1.3, §14.2.

### v0.10.0
- P5-M1: Gold and selling (§17.8, §24): profile version 4 (`Gold`,
  migrated from v3), `EconomyConfig` (prices, Gold limit, Market range),
  `Economy/SellRules`, `CraftingService` (Market prompt, `CraftingRequest`
  "Sell": atomic, rate-limited, distance-checked), the client
  `ShopController` and `MarketPanel`, Gold in the bag, the Market counter
  in `Overworld/Shops`. 16 server services and 15 client controllers.
  §1.3, §14.2, §14.7.

### v0.9.9
- Phase 5 plan (§17.8), with the recommended options: Gold from selling
  materials at the Market (profile version 4), Core crafting at the
  Forge, random Core quality (90–110%) with a Gold re-roll, random room
  order and enemy groups, a rare Frenzy dungeon, movement sanity checks,
  load test tools, daily quests only if the loop is fun, and a review.
  Started at the developer's request while the Phase 1–4 tests wait.

### v0.9.8
- Test tools: `DevService` (Studio only) makes
  `ServerStorage.DevCommands`, a BindableFunction the Command Bar uses
  to reach the running game: `status`, `fresh` (reset to a new player's
  profile, then kick) and calls to any started service's public method
  (never Init or Start). Reason: the Command Bar may require its own
  copy of a ModuleScript, so the old `require(...)` test commands might
  not reach the live services. Every test checklist now uses it
  (`docs/tests/DEV_COMMANDS.md`). Pure rules in `DevRules` with unit
  tests. 15 server services. §14.2.
- Tooling: `tools/check.sh` (all offline checks), `tools/api_check.py`
  (Roblox API names), `CLAUDE.md` (working notes and the pre-commit
  security checklist for Claude sessions).

### v0.9.7
- P4-M8: Phase 4 review draft (`docs/PHASE4_REVIEW.md`): vertical slice
  acceptance (§16) mapped to milestones and tests, trust and
  exactly-once review, persistence review, first-session numbers (about
  level 5 and 260 Power after the three quests: past the C Gate's 250,
  to tune with the C dungeon in Phase 6), known limits. The Studio input
  debug panel moved below the quest tracker. §1.3.

### v0.9.6
- P4-M7: main quests 1–3 (§11, §29): `QuestConfig.Main` (A Hunter's
  First Steps, Prove Yourself, Into the Gate), `Quest/QuestRules`
  (`advance`, `checkConfig`, `describeReward`), `QuestService` (checks
  from the profile, `ClearedGate:<rank>` flags, rewards once with
  `QuestDone` flags, `Quest` / `QuestStep` attributes,
  `PlayerStateSync("QuestComplete")`), the client `QuestController`
  tracker replacing the goal line. 14 server services and 14 client
  controllers. §14.2, §1.3.

### v0.9.5
- P4-M6: enemy roster to three types (§8, §17.7): the Rift Spitter
  (ranged Shot that stops at walls, attacks only with sight of its
  target, steps back after attacking) and the Rift Hound (fast, charges);
  `EnemyBrain` `NeedsSightToAttack` / `TargetVisible` / `RetreatRange` /
  `shouldRetreat`, `EnemyAttacks` `Shot` / `shotLength`; any non-boss
  fighter can spawn from an `EnemySpawns` marker; placed in the Outskirts
  and the D Rank Gate. §14.2, §1.3.

### v0.9.4
- P4-M5: F Rank trial and promotion (§29, §8, §6.4, §14.7): the F Rank
  Trial Gate in the Hub (Gate rank F, Power 110), the Trial Sentinel
  boss, `DungeonConfig` `PromotesTo` (`RewardService` →
  `RankService:Promote`, once), `DungeonRules.checkPromotions`,
  `PlayerDataService:SaveSoon` after a promotion or a once-ever Core,
  "Promoted to F Rank!" on the rewards card, new goal lines. §14.2,
  §20.2, §1.3.

### v0.9.3
- P4-M4: Core socketing (§24, §6.4, §7.7, §13): three Cores in
  `CoreConfig` (Echo: dodge restores mana; Ember: Spin Slash burns;
  Quake: last combo hit sends a shockwave), `Inventory/CoreRules`,
  `InventoryRequest` `SocketCore` / `UnsocketCore`, the `Core` player
  attribute, effects in `CombatService` (`EnemyService.PlayerEvaded`),
  Power counts the socketed Core, the Core screen (`Hud/CorePanel`, `V` /
  `L3` / the bag's "Cores" button), a "socket your Core" goal (§29).
  §14.2, §20.2, §1.3.

### v0.9.2
- P4-M3: Tutorial Gate and the first Monster Core (§29, §24, §8): an
  unranked Gate in the Hub with four short rooms (attack, dodge, a small
  boss) and a hint in each; Rift Imp and Rift Whelp; the first clear
  gives the Echo Core once (`LootConfig` `FirstClear`, `Flags.TutorialDone`,
  `InventoryService:GrantCore`); no per-run loot; the HUD shows the next
  goal. `CoreConfig` (§14.2). §1.3.

### v0.9.1
- P4-M2: Hunter rank and profile version 3 (§6.4, §14.7): `HunterRank`,
  `Cores`, `SocketedCore`, migrated from version 2; `RankConfig.Hunter`,
  `Progression/RankRules`, `RankService` (§14.2); promotion only to the
  next rank; rank on the HUD and the character screen. Once-ever grants
  use `Flags`, because `Grants` keeps only the newest 100. §1.3.

### v0.9.0
- Phase 4 planned (§17.7): eight milestones from the overworld graybox
  to the vertical slice review; every Phase 4 name is a placeholder.
- P4-M1: overworld graybox (§5.1): `Workspace.Overworld` with the Hunter
  Hub (safe zone, spawn), a road and the Outskirts (respawning Grunts,
  a second D Rank Gate); the test arena gets a south doorway. New
  `WorldService`, `World/WorldRules`, `WorldConfig`, `WorldController`
  (§14.2); enemies also spawn from `Overworld/EnemySpawns` (with
  `FacingDegrees`) and Gates from `Overworld/Gates`; no combat in safe
  areas (Reason `SafeZone`). §1.3, §14.3–§14.5.

### v0.8.3
- P3c-M4: Phase 3c review draft (`docs/PHASE3C_REVIEW.md`): isolation,
  cleanup, no rewards for bots, difficulty with 0, 1 and 2 bots, known
  limits. Fix: a bot going to revive someone moves like following (jumps
  when stuck, appears next to them when stuck longer or far away), so a
  wall cannot keep it away until they bleed out (§25). §1.3 status.

### v0.8.2
- P3c-M3: bot revive and downed bots (§9.1, §25): a solo player with a
  bot standing is downed instead of failing; bots revive the player and
  each other with their own mana by the players' rules; the player
  revives downed bots; downed bots bleed out after 20 s; the run fails
  when the player and every bot are down or out; each bot counts as half
  a player for enemy scaling. `ServerModules/RevivePrompt` (§14.2).

### v0.8.1
- P3c-M2: bot combat (§25): bots are enemy targets with 100 HP and are
  down at 0; they pick targets near the player, hit for half the
  player's sword damage per second and step out of red areas (75%).
  `EnemyService` allies (`AddAlly`, `GetFighters`, `DangerAt`),
  `EnemyAttacks.sidestep`, `BotBrain` combat decisions (§14.2).
- Enemies whose target is lost turn to another fighter nearby instead of
  walking home to heal (§8, M5 notes).

### v0.8.0
- Phase 3c started at the developer's request before the Phase 3b tests
  (§17.6). P3c-M1: bot companions spawn and follow (§25): the Gate's
  **Bots** prompt chooses 0-2 bots for a solo run with no party;
  `BotService`, `ServerModules/BotBrain`, `Config/BotConfig`,
  `DungeonRules.nextBotChoice` / `botsForRun`,
  `DungeonService.PlayerEnteredRun` (§14.2). Bots do not fight yet.
- `DungeonRequest` is not planned any more: the Gate uses ProximityPrompts
  for entry, party entry and the bot choice (§14.2).
- Docs: setup guide fixes from the first Studio session (Test 2 steps,
  Output lines from Studio itself, a table for the new Studio layout).

### v0.7.4
- P3b-M5: Phase 3b review drafted (`docs/PHASE3B_REVIEW.md`). An enemy
  attack now stops when its run fails in the middle of it. Phase 3c
  milestones proposed (§17.6); they start after the Phase 3b tests pass
  (phase gates).

### v0.7.3
- P3b-M4: enemy scaling (§8): +60% health and +10% damage per extra
  player, set when the run opens (`DungeonConfig.Scaling`,
  `DungeonRules.enemyScale`). Disconnects already follow §12 since
  P3b-M2 (the player leaves the run alone; the last one out ends it and
  the area is removed at once).

### v0.7.2
- P3b-M3: downed and revive (§9.1): `ReviveService`, `Dungeon/ReviveRules`,
  `DungeonConfig.Revive`, client `ReviveController` (§14.2). A lethal enemy
  hit in a party run downs the player at 1 HP; a teammate's 3 s held
  revive costs 30% of their max mana, checked at start and end; bleed-out
  after 20 s; everyone down fails the run.

### v0.7.1
- P3b-M2: party runs (§12). The party leader opens the Gate for every
  member near it who passes the checks; the others stay behind with the
  reason. A player who dies, leaves or disconnects leaves the run alone;
  the last one out ends it. Teammates are brought into the boss arena
  when it seals. `DungeonConfig.Gate.PartyGatherDistance`,
  `DungeonRules.splitParty` (§14.2).

### v0.7.0
- Phase 3b started (§17.5) with the recommended options while earlier
  phases wait for Studio tests. P3b-M1: parties (§12): `PartyService`,
  `PartyRequest`, `PartyConfig`, `Party/PartyRules`, client
  `PartyController`, `PartyPanel`, `PartyList` (§14.2). Parties have 2–4
  players; the party screen is `P` / `L2` (§7.7, which now lists the
  window and prompt keys too).

### v0.6.4
- P3a-M5: Phase 3a review drafted (`docs/PHASE3A_REVIEW.md`). A run
  whose enemies cannot all be spawned is cancelled instead of being
  cleared at once (no free rewards, §5.2); the time limit no longer ends
  a cleared run. Phase 3b milestones proposed (§17.5).

### v0.6.3
- P3a-M4: dungeon rewards (§10): `RewardService`, server-only
  `ServerConfig/LootConfig`, `ServerModules/RewardRules` (§14.2).
  Per-player rolls when a run is cleared, exactly once through grant ids
  stored in the profile; materials saved (profile schema version 2,
  §14.7); full bag → materials. "Partial rewards on failed run" decided:
  none (§20.1).

### v0.6.2
- P3a-M3: D Rank boss Hollow Warden (§8): three telegraphed attacks
  (Cleave, Slam, Charge with a dash), the arena seals when it wakes,
  boss health bar, defeating it clears the run (§9).
  `ServerModules/EnemyAttacks` added (§14.2).

### v0.6.1
- P3a-M2: first D Rank layout (§9): four rooms, sealed doors that open
  when a room is cleared, run cleared when every room is, exit portal in
  the last room, 60 s before the run closes.

### v0.6.0
- Phase 3a started (§17.4). P3a-M1: Gates and dungeon runs (§5.2):
  `DungeonService`, `RankConfig` (D 100, C 250), `DungeonConfig`,
  `Dungeon/DungeonRules`, `DungeonBuilder`, client `DungeonController`.
  Gate and exit are `ProximityPrompt`s checked on the server, so
  `DungeonRequest` moves to Phase 3b parties (§14.2). Graybox areas are
  built in code instead of `ServerStorage` templates for now. Decisions
  added to §20.1.

### v0.5.4
- P2-M5: Power formula decided and implemented (§6.4, §20.1):
  `PowerService`, `Progression/PowerRules` (§14.2), shown in the HUD and
  the character screen. Core and skill weights stay open (§20.2).

### v0.5.3
- P2-M4: equipment basics (§10): Weapon → Attack, Armor → Defense, four
  starting items, 60-item bag, `InventoryRequest` / `PlayerStateSync`
  in use, no item sources until loot (Phase 3a). `InventoryRules`,
  `InventoryController`, `InventoryPanel` and `Windows` added (§14.2).

### v0.5.2
- P2-M3: attribute effects and values (§6.2). AGI decided: dodge
  cooldown (§20.1). Stat points are spent through the `AttributeRequest`
  remote in a new character screen (`StatsController`, `StatsPanel`);
  `Progression/AttributeRules` added (§14.2). Player attribute reset
  added to the open questions (§20.2).

### v0.5.1
- P2-M2: EXP and levels 1–10 (§6.1): EXP curve, `ExpReward` per enemy,
  exactly-once EXP to every player who damaged the enemy, 3 stat points
  and +5 max mana per level. `Progression/LevelRules` added to §14.2.

### v0.5.0
- Phase 2 started; milestones in §17.3.
- Session lock decided: a custom `UpdateAsync` lock instead of
  ProfileStore (§14.7), implemented in P2-M1 with `ProfileSchema`,
  `SessionLock`, `ProfileSession` and `MemoryStore` (§14.2).

### v0.4.9
- Experience owner decided: a Roblox Group (§15, §20.1, §21).
- `AnimationConfig` and `AnimationController` added to §14.2: combat
  animations play on the player's own character (replicated by Roblox);
  ids are filled in after uploading under the Group.

### v0.4.8
- M7: players have a server-set `ContextId` attribute (§14.5), so the
  multiplayer test can check that players in different contexts cannot
  affect each other's enemies.

### v0.4.7
- M6 implementation notes for Dodge, Spin Slash and cooldowns (§7.1)
  and mana (§7.2); `PlayerCombatState` and `Hud/StatusBars` added to
  §14.2. Roblox's default health bar is replaced by the HUD's HP bar.

### v0.4.6
- M5 implementation notes for the Grunt (§8); `EnemyBrain` and
  `EnemyFactory` added to §14.2.

### v0.4.5
- M4 implementation notes for soft target lock (§7.3);
  `Combat/TargetSelection` added to §14.2.

### v0.4.4
- M3 implementation notes: combo timing is "recovery, then a ~0.6 s
  window" (§7.1, §26), in `Shared.Combat.ComboRules`; `tools/` folder
  added to the layout (§14.3).
- TestArena has a purple dummy in another context (`OtherContext`) to
  test context checks (§14.5).

### v0.4.3
- Input bindings decided in M2 (§7.7). Lock Target on a controller is
  `R1`, not the right-stick click, which Roblox's camera already uses.
- §14.2: `InputConfig`, `CameraConfig`, `Util/Signal`,
  `Util/ActionBindings` added; HUD and touch buttons are built at
  runtime in `PlayerGui` instead of `StarterGui`.
- §14.9: input approach decided (`UserInputService`).

### v0.4.2
- M1 implementation notes: camera uses zoom limits, a lifted focus, and
  Shift Lock for the shoulder view (§7.4); always-on shoulder view added
  to open questions (§20.2).
- The Phase 1 graybox TestArena is a Rojo model in `src/world` (§14.3).

### v0.4.1
- Consolidation only, no new features: merged §2.1 and §24–§29 into the
  earlier sections and removed the "newer sections win" rule.
- Resolved conflicts: the C Rank dungeon is Phase 6 (§29 previously put
  it in the vertical slice); the Hunter rank system and F Rank trial are
  Phase 4 (previously unscheduled).
- §3: added Monster Cores, Hunter rank, dungeon ranks, Gate Power, tone.
- §6.4: added Hunter Rank and Power.
- §7, M3, M6: added combo window, input buffer, and dodge-cancel (§26).
- §9.1: build order for solo fail (3a), party revive (3b), bot revive (3c).
- §10, §14.6: drop rates moved to server-only config (`ItemConfig` was
  shared); atomic, idempotent transactions.
- §14.2, §14.4: added `PowerService`, `RankService`, `RankConfig`,
  `BotConfig`, `CoreConfig`, `LootConfig`, `CraftingRequest`; Core
  socketing in `InventoryService`; sub-phase tags 3a–3c.
- §14.7: listed planned profile contents.
- §16: vertical slice content and acceptance criteria now cover the
  tutorial Core, Power gate, F Rank trial, and bots.
- §17.1: phase rows match the above; new phase gates for bots and
  crafting.
- §20, §21: new decisions, open questions, and risks.
- Repository file is now `docs/GDD.md` (version in the header).

### v0.4
- Renamed SoloPlay to VOIDRA: Rank Zero.
- Added Rank Zero as the player's starting story status (§2.1).
- Added rank ladder, tutorial Gate, random Core values and
  daily/weekly quests (§29).
- Added identity and setting (§2.1) and Monster Cores (§24).
- Added bot companions (§25) and mana-cost revive (§9.1).
- Moved parties and revive from Phase 5 to Phase 3.
- Added combat feel, dungeon variety, loot and scope rules (§26–§28).
- Parked god pacts and an original summon system (§18.1).

### v0.3
- Added developer profile and working agreement (beginner, Thai
  explanations, Rojo + Git, Claude cannot run Studio) (§1.1).
- Marked Phase 0 complete; next work item is M0 (§1.3).
- Confirmed: PC + Mobile equal priority, public release, 12 players per
  server (§3).
- Confirmed combat details: one-handed sword 3-hit combo, dash + i-frames
  dodge, mana + cooldown, Spin Slash first skill, soft target lock (§7).
- Added mana rules (§7.2) and soft-lock rules (§7.3).
- Added server-side hit detection model and latency guidance (§7.5–7.6).
- Added enemy technical rules: network ownership, central AI loop,
  `CombatantId` / `ContextId` (§8).
- Added death, downed, and revive rules (§9.1, §12).
- Defined MVP party rules: same-server, no join-in-progress, disconnect
  handling (§12).
- Mana bar and touch controls required from Phase 1 (§13).
- Revised Explorer hierarchy: single client bootstrap, specific remotes,
  removed `TargetRequest` and `UIUpdate`, added `ReviveService`,
  `TouchControlsController`, phase tags (§14.2).
- Added Rojo project layout (§14.3), context scoping (§14.5), API
  verification list (§14.9).
- Moved persistence with session locking from Phase 7 to Phase 2 (§14.7).
- Swapped phase order: Dungeon Loop (graybox) now Phase 3, World Vertical
  Slice now Phase 4 (§17.1).
- Rewrote Phase 1 as milestones M0–M8 with dependencies and acceptance
  criteria (§17.2).
- Removed shadow-themed summon mechanic from future expansion (§18).
- Added Risk Register (§21).

### v0.2
- Initial baseline with approved Hybrid Combat, Third Person,
  unlockable classes, and Open World + Dungeon.

------------------------------------------------------------------------

## 24. Monster Cores (signature system)
Dungeons drop **magic stones** and **monster remains**. Players sell them
or craft them into **Cores** that are socketed into a weapon and change
how it plays, not only its numbers.

Starting proposal (tune later): one socket; three Cores (e.g. Spin Slash
leaves a burn area; a well-timed dodge restores mana; third combo hit
sends a shockwave). Casual players can equip any Core and benefit;
deeper players combine Cores with stats and skills.

Server owns drops, crafting, selling and socketing. Each transaction is
atomic and cannot be replayed. No trading and no paid Cores.
Phase 3a drops and saves materials; socketing arrives in Phase 4 (tutorial
Core, §29); crafting and selling arrive in Phase 5.

**P4-M3 implementation:** `CoreConfig` lists Core types (display name and
description); the first is **Echo Core** ("A well-timed dodge restores
mana", placeholder name). Cores are owned like items (`{ Id, Type }` in
the profile, version 3, a server GUID each; at most `CoreConfig.MaxCores`
= 50). Only the server grants them (`InventoryService:GrantCore`); the
player's own `Inventory` sync lists them. Socketing and the effect come in
P4-M4.

**P4-M4 implementation:** three Cores in `CoreConfig`, each with one
effect, its numbers and a Power value (placeholder names; numbers to tune
in playtest):

| Core | Effect | Numbers |
|---|---|---|
| Echo Core | A dodge that avoids an enemy hit gives mana back | +15 mana, at most once per dodge |
| Ember Core | Spin Slash leaves a burning circle where the player stood | radius 9, 4 damage (raised by INT) every 0.5 s for 3 s |
| Quake Core | The last hit of the sword combo sends a shockwave forward | a 6 × 14 stud strip in front of the hit box, 50% of that hit's damage, cut short by walls; an enemy the hit already struck is not hit again |

The weapon has one socket. `InventoryRequest` `("SocketCore", coreId)`
puts an owned Core of a known type in (swapping the old one out) and
`("UnsocketCore")` empties it; the server checks ownership with
`CoreRules.checkSocket`, saves `SocketedCore` in the profile and sets the
`Core` player attribute. `CombatService` applies the effect: the Echo
Core listens to `EnemyService.PlayerEvaded` and counts dodges so it pays
once per dodge; the Ember Core's area and the Quake Core's shockwave are
server parts in `Workspace.Runtime.CoreEffects` that everyone sees, and
all their damage is calculated on the server. The socketed Core adds its
Power (§6.4). A socketed Core whose type the config no longer knows is
taken out on load (the Core is kept). The Core screen (`Hud/CorePanel`)
opens with the bag's "Cores" button, `V` or the left-stick press (`L3`)
and shows the socket, what the socketed Core does and every owned Core.
Only the Echo Core can be earned so far (the Tutorial Gate); the other
two have no drop until crafting (Phase 5) and are granted from the
Command Bar for tests.

**P5-M1 implementation:** players sell materials for **Gold** (placeholder
name, profile version 4) at the Market counter in the Hunter Hub
(`Overworld/Shops/MarketCounter`). Its `ProximityPrompt` ("Sell
materials") opens the Market screen; `CraftingRequest("Sell",
materialType, amount)` sells. The server checks the rate limit, the
values, that the player stands within `EconomyConfig.MarketRange` (16
studs) of the counter, and `SellRules.sell` (the Market buys it, the
player has enough, Gold stays under `EconomyConfig.MaxGold`), then takes
the materials and adds the Gold in one step that does not yield. Prices:
Magic Stone 5, Monster Remains 8. Gold shows in the bag's materials line
and on the Market screen. Crafting at the Forge comes in P5-M2.

**P5-M2 implementation:** players craft Monster Cores at the Forge's
anvil in the Hunter Hub (`Overworld/Shops/ForgeAnvil`, outside the
Forge's east wall). Its `ProximityPrompt` ("Craft Cores") opens the Forge
screen, which lists every recipe (`EconomyConfig.CoreRecipes`, in
`RecipeOrder`); `CraftingRequest("Craft", coreType)` crafts one. Every
Core costs 9 Magic Stone, 6 Monster Remains and 60 Gold for now (the
tutorial's Echo Core can be crafted again too). The server checks the rate
limit, the values, that the player stands within
`EconomyConfig.ForgeRange` (16 studs) of the anvil, and
`CraftRules.craft` (a recipe exists, fewer than `CoreConfig.MaxCores`
Cores, enough materials and Gold). Then, in one step that does not
yield, it takes the cost and grants the Core with
`InventoryService:GrantCore`; if that still refuses, the cost is put back
before anything else runs. Crafted Cores are the same as the tutorial's
until P5-M3 adds quality. The client greys out Craft buttons it cannot
use with the same `CraftRules.craft`, but the server decides.

**P5-M3 implementation:** every owned Core has a **quality**, a whole
percent from `CoreConfig.MinQuality` to `MaxQuality` (90–110; profile
version 5). Crafted Cores roll it on the server (`CoreRules.rollQuality`
with a server `Random`); the tutorial's Echo Core and Cores saved before
P5-M3 have the base quality (100). `CoreRules.scaled` multiplies Power
and the effect's strength by quality / 100: Echo's Mana, Ember's Damage
and Radius, Quake's DamageScale and Length (timings and widths stay the
same). `InventoryService` publishes the socketed Core's quality as the
`CoreQuality` player attribute (set before `Core`); `CombatService`
applies the scaled effect and `PowerService` the scaled Power. The Core
screen shows each Core's quality and scaled numbers, best quality first.
At the Forge, `CraftingRequest("Reroll")` re-rolls the socketed Core
for `EconomyConfig.RerollGold` (40): the server checks the rate limit,
the distance, a usable Core in the socket and the Gold
(`CraftRules.reroll`), then takes the Gold and sets the new quality in
one step, and sends `PlayerStateSync("Rerolled", { Core, Old, Quality,
Gold })`.

**P6-M9 implementation:** a fourth Core, **Bastion Core** (Effect
`SkillShield`, Power 25): using a skill (Spin Slash or the Duelist's
Lunge, hit or miss) gives a **shield of 20 points for 4 seconds**. Enemy
hits take Defense off first, then take from the shield before health
(`PlayerCombatState.absorbHit`, in `EnemyService`'s one place where
enemies damage players). A new skill sets the shield again; shields do
not add up. Quality scales the shield's points and Power, not its time
(`CoreRules.scaled`, `CoreRules.skillShield`, at most 30 s for a bad
config). The HUD shows the `SkillShield` player attribute after the HP
text (`HP 80 / 100  +20 shield`); the server never reads it back. Recipe
(`EconomyConfig.CoreRecipes.BastionCore`): 12 Magic Stone, 8 Monster
Remains, 4 Rift Crystal and 120 Gold. Decided under the developer's
standing instruction (recommended options): a shield rather than a heal
or damage boost, because it works for every class and rewards using
skills; a skill that misses still gives it, so it helps a player who is
learning; a fixed bonus stat per Rare type instead of a random one (no
profile change and easy to read; random rolls can come later with Epic
items); Rift Crystal only from the C Gate so the Bastion Core is the C
Gate's reward. The Forge and bag screens are wider for the third
material; the Forge screen shrinks to fit a short screen.

## 25. Bot Companions (Phase 3c)
- Optional. A player with no party may add bots or play true solo.
- Target difficulty: easier than true solo, but bots must not clear the
  dungeon for the player.
- Starting proposal: up to 2 bots, only in a one-player run; bot damage
  about 50% of a player's.
- Bots follow, attack, dodge clear telegraphs, and revive with the same
  mana rule. Downed bots can be revived. Bots receive no rewards.
- A run fails when the player and all bots are downed or out.
- Server-controlled, same ContextId, run by the central AI loop.
- Enemy scaling counts bots as partial players (config value).

**P3c-M1 implementation (v0.8.0):** the Gate has a second ProximityPrompt,
**Bots** (G / right trigger, a tap), that cycles the player's choice
0 → 1 → 2 → 0. The server keeps the choice and copies it to the player's
`BotChoice` attribute for display; a player in a party is refused. Bots
come only into a one-player run of a player with no party
(`DungeonRules.botsForRun`). `BotService` builds them next to the player
once they are inside (`DungeonService.PlayerEnteredRun`) as server-owned
graybox bodies (`EnemyFactory`) in `Workspace.Runtime.Bots`, with the run's
`ContextId`, and removes them when the player leaves the run. One loop
updates every bot 10 times per second (the enemies' rate);
`ServerModules/BotBrain` decides: stand, walk or run to the bot's spot
behind the player (left and right), jump once when stuck, and appear next
to the player when more than 60 studs away or stuck for 2.5 s
(`BotConfig.Follow`). Bot bodies do not collide with player characters
(collision groups), and enemies see and charge through them. In M1 bots
do not fight, cannot be hurt and do not change enemy scaling.

**P3c-M2 implementation (v0.8.1):** every bot is an `EnemyService` ally:
enemies notice, chase and hit it like a player (`AddAlly`). A bot has
100 HP (`BotConfig.Combat`), no armor and no i-frames; at 0 it is down
(stops, fades, ignored by enemies) until the run ends; reviving it comes
in P3c-M3. Before following, a bot fights (`BotBrain.chooseTarget`,
`combatAction`): only enemies within 30 studs of its player that the
player can see, an enemy attacking the player first, otherwise its
current target or the closest; never while the player cannot be followed
(so it cannot hit a boss alone). It steps out of a red area that has
shown for 0.25 s, with a 75% chance per telegraph
(`EnemyService:DangerAt`, `EnemyAttacks.sidestep`). It hits within
4 studs of an enemy's edge once per second for half of its player's sword
damage per second, with their Attack and STR (`BotBrain.hitDamage`: 14 at
the start). The hit goes through `EnemyService:ApplyDamage` with the
player as the attacker, so it counts for the player's EXP, and the enemy
turns on the bot. Bots get no rewards.

**P3c-M3 implementation (v0.8.2):** downed bots and revives use the
players' rules (`DungeonConfig.Revive`, `ReviveRules`). A downed bot shows
its bleed-out time (20 s) and is out of the run when it ends. The player
revives a downed bot like a teammate: the same prompt (F, 3 s, within
6 studs) and 30% of their own max mana (`ServerModules/RevivePrompt`).
Each update a bot steps out of red areas first, then revives
(`BotBrain.chooseRevive`, `reviveAction`): its player first, otherwise a
downed bot within 30 studs of the player; never the one another bot is
reviving. It holds for 3 s within 4 studs, and `ReviveRules` checks the
start and the finish with the bot's own mana (`BotConfig.Revive`: 100,
back at 5 per second; a revive costs 30), paid only on success. A bot that
is holding a revive no longer dodges and takes the hit (a Grunt attacks
about every 2 s, faster than the hold); before that it dodges as usual. A solo player with a bot standing is downed
instead of failing, and the run fails when the player and every bot are
down or out (`BotService:CountStanding`, `TeamChanged`). A cleared run
stands downed bots back up. Each bot makes enemies stronger as half a
player (`DungeonRules.enemyScale`: 1 bot = health x1.3, damage x1.05;
2 bots = x1.6, x1.1). Bots never count for the Power check and get no
rewards.

**P3c-M4 review (v0.8.3):** `docs/PHASE3C_REVIEW.md`. A bot going to
revive someone moves like following, with the downed one as its spot: it
jumps when stuck and appears next to them when stuck longer or more than
60 studs away, so walls never keep it from a revive.

## 26. Combat Feel (starting proposals)
- Combo continues if the next attack is pressed within ~0.6 s after the
  previous hit's recovery (`Shared.Combat.ComboRules`).
- Attack input is buffered ~0.2 s so mobile players do not drop combos.
- Dodge can cancel an attack's recovery, not a hit already resolved.
- Mashing Attack is enough for D Rank; timing and skills pay off later.

## 27. Dungeons and Loot (starting proposals)
- Normal run: handmade rooms in random order, random enemy groups, boss.
- Special dungeon: rarer, with one extra rule or event.
- Phase 3a uses a fixed layout; randomness and special dungeons are Phase 5
  (random D layouts since P5-M4, the Frenzy special dungeon since P5-M5, §9).
- Loot is rolled per player on the server. No sharing or stealing.
- Items have one main stat; Rare and above may add one bonus stat (P6-M9:
  a fixed bonus per Rare type, the other slot's stat, §10).
- Drop rates live in server-only config.

## 28. Scope Definitions
- **Vertical slice:** end of Phase 4 (combat, one D Rank dungeon with
  party, revive and bots, tutorial Gate, F Rank trial, one region,
  persistence).
- **MVP public release:** end of Phase 7, including Phase 5 and 6 content.
- The §16 acceptance criteria apply to the vertical slice.

------------------------------------------------------------------------

## 29. Ranks, First Session and Return Reasons

### Hunter ranks
Zero → F → E → D → C → B → A → S → SS → SSS → **Absolute Zero**
(final rank, hidden until SSS). Promotion requires a server-validated
trial boss. Rank is separate from Level.

### Dungeon ranks
D, C, B, A, S, SS, SSS (lowest Gate is D). Difficulty and length grow with rank. Starting proposal:
D 3–5 min, C–B 5–8 min, A–S 8–12 min, SS–SSS 10–15 min.
Zero, F, E and Absolute Zero are Hunter ranks only.

### Gate entry requirement: minimum Power
Each Gate rank has a minimum **Power**. Hunter rank alone does not block
entry.
- The server calculates Power from level, attributes, equipment, Core and
  skills. The client only displays it.
- The server checks every party member on entry. Bots do not count.
- A new character must already meet the D Rank minimum.
- Starting proposal (tune after balancing): D 100, C 250. Set higher
  ranks when their content is built. v0.11.0: C becomes **350** when the
  C dungeon is built (P6-M7, §17.9); done in v0.11.7.
- The Gate UI shows required and current Power and names who is short.

Ranks are data-driven. The vertical slice builds D; C follows in
Phase 6. Higher ranks are added after release testing; do not build
content for them early.

### First 5 minutes (Phase 4)
Spawn → tutorial Gate → learn attack and dodge → small boss → first
Monster Core (fixed, granted once). Show the next goal: F Rank trial.

**P4-M3 implementation:** the **Tutorial Gate** stands in the Hunter Hub
between the Hunter Association and the Market (`Overworld/Gates`,
`DungeonId = "Tutorial"`, rank "Unranked", Power 0). Its four rooms are
Entry, Sword Practice (one Rift Imp), Dodge Practice (two Rift Imps) and
Whelp's Den (the Rift Whelp boss); each has a `Hint` the run banner shows
while the player is in it (until the boss bar appears). It can be
replayed but gives nothing per run (no farming; EXP from kills only).
The first clear gives the Echo Core: `LootConfig.Runs.Tutorial.FirstClear`
names the Core and the profile flag (`Flags.TutorialDone`), and
`RewardService` adds the Core and sets the flag in one step with nothing
in between that yields, so it happens at most once per player, ever
(flags are never removed; `Grants` keeps only the newest 100). The
rewards card says "Echo Core (your first Monster Core!)". The flag is
copied to the `TutorialDone` player attribute; the HUD (`WorldController`)
shows the next goal under the area label ("Clear the Tutorial Gate in the
Hunter Hub", then — P4-M4 — "Socket your Monster Core" while the socket
is empty, then "Pass the F Rank trial") and "New goal: …" when it
changes.

**P4-M5 implementation:** the **F Rank Trial** Gate stands in front of the
Hunter Association (`Overworld/Gates/GateTrialF`, `DungeonId = "TrialF"`,
Gate rank "F", Power 110: a new character has 100, so the tutorial's
Echo Core or one level is needed). Rooms: Entry, Proving Hall (two
Grunts), Trial Arena (the Trial Sentinel boss, §8). The dungeon has
`PromotesTo = "F"`: when the run is cleared, `RewardService` asks
`RankService:Promote` for every player still in it, and RankService only
promotes to the very next rank, so a Rank Zero hunter becomes F once and
a replay gives the loot only (`LootConfig.Runs.TrialF`: a little, less
than a D Gate). The rewards card starts with "Promoted to F Rank!", the
HUD shows the new rank, and the profile is saved early
(`PlayerDataService:SaveSoon`). Afterwards the goal line says "Clear a D
Rank Gate (the Outskirts, east of the Hub)" until quests (P4-M7). At
startup `DungeonRules.checkPromotions` warns about a `PromotesTo` that is
not a Hunter rank.

**P4-M7 implementation:** the goal line became the main quest tracker
(§11): three main quests — tutorial and socketing the Core, the F Rank
trial, a D Rank Gate — checked by `QuestService` on the server, each with
a fixed reward given once.
The Hunter rank system and the F Rank trial (a trial boss reusing the
boss arena) are built in Phase 4, so this goal is playable.
The tutorial Gate is an easy, unranked Gate.
Because socketing is needed here, a minimal equip-Core feature moves to
Phase 4; crafting and selling stay in Phase 5.

### Core random values (Phase 5)
Each dropped or crafted Core rolls within a narrow server-side range
(e.g. burn 8–15%). Show the value and its range clearly.

### Daily and weekly quests (after the core loop is fun, Phase 5 or later)
Server time and server-validated progress; each reward claimed once.
