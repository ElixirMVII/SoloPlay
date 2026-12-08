# VOIDRA: Rank Zero — Game Design Document (GDD)

**Document version:** 0.4
**Date:** December 2026
**Platform:** Roblox
**Genre:** Multiplayer Action RPG / Dungeon Crawler / Adventure
**Development approach:** Small playable prototype first, then expand
**Working title:** VOIDRA: Rank Zero (formerly SoloPlay)
**Project type:** Personal hobby project, intended for public release on Roblox

> **What changed in v0.4:** new name, signature system (Monster Cores),
> bot companions, parties and revive moved to Phase 3, setting defined.
> See §23. Where older text conflicts with §2.1 or §24–§28, the newer
> sections win.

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
- **Next work item:** Phase 1, milestone **M0 – Project foundation**
  (§17.2). Start only when the developer says to begin.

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

------------------------------------------------------------------------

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
| Bots | Optional bot companions for players without a party; true solo also allowed (§25) |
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
3. Improve equipment and prepare a build.
4. Enter an overworld encounter or a dungeon gate.
5. Fight using Hybrid Combat: movement, sword combo, dodge, soft target
   lock, and mana-based skills.
6. Complete objectives and defeat enemies or a boss. Revive downed party
   members.
7. Receive server-validated EXP, currency, materials, and possible
   equipment.
8. Return to the world, allocate progression, and unlock new challenges.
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

### 5.2 Dungeon Instances

Dungeons are separate sessions for a solo player or a party of up to
four players, isolated from unrelated parties, with a clear start,
objective flow, boss encounter, reward phase, and exit.

Dungeon flow:

1. Player or party leader interacts with a gate (`ProximityPrompt`).
2. Server validates party membership, eligibility, distance to the gate,
   and capacity.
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

- Level range: 1–10
- Configurable EXP curve
- Level-up feedback
- Stat points granted on level-up

Keep balance values in configuration modules. The server owns all
progression changes.

### 6.2 Attributes

| Attribute | Intended effect (initial proposal) |
|---|---|
| STR | Physical (sword) damage |
| AGI | Attack speed or dodge cooldown (pick one during balancing) |
| VIT | Max HP |
| INT | Skill damage |

Max mana and mana regeneration scale with **level** in the MVP, not with
an attribute, to avoid stacking several effects on INT. Exact formulas
are open for combat prototyping.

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

------------------------------------------------------------------------

## 7. Hybrid Combat System

Combat is real-time and action-oriented, with a soft target lock and
skill targeting. The player stays in control of movement and timing;
target lock helps attacks behave consistently.

### 7.1 Core Actions (Phase 1)

| Action | Description | Resource | Initial tuning (CombatConfig) |
|---|---|---|---|
| Basic Attack | One-handed sword, 3-hit combo chain | none | combo window and per-hit damage in config |
| Dodge | Short dash in movement direction (or backwards if standing still) with i-frames | cooldown | ~0.3 s i-frames, ~1 s cooldown, ~12 studs |
| Skill 1 – Spin Slash | Circular area attack around the player | mana + cooldown | ~30 mana, ~6 s cooldown, radius ~10 studs |
| Lock Target | Toggle soft lock on the best target | — | acquire range ~50 studs, auto-release ~60 studs |
| Cycle Target | Switch to the next valid target while locked | — | — |

All numbers are starting values to be tuned during playtesting.

Later (not Phase 1): heavy/charged attack, block/guard, more skills,
ultimate ability.

### 7.2 Mana

- Mana is **server-owned**. The server deducts mana when it accepts a
  skill and regenerates mana over time.
- The client shows a mana bar from replicated values and may predict the
  bar locally, but the server's value is authoritative.
- Basic attacks and dodge do not cost mana.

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
- PC: lock with a key (e.g. middle mouse or `Q`); mobile: on-screen lock
  button; controller: right-stick click. Exact bindings are decided in
  M2.
- A hard-lock camera mode may be added later as an optional setting, but
  it is not in the MVP.

### 7.4 Third-Person Camera

Third-person, over-the-shoulder camera built on Roblox's default camera
(`Humanoid.CameraOffset` plus an optional mouse-lock mode on PC). Keep
the default camera's wall collision. Do not replace the default camera
system in the MVP. Tune distance, shoulder offset, and sensitivity on
both PC and mobile.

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

### 7.6 Combat Feel vs Latency

- Play attack animations and swing VFX on the client immediately; show
  damage numbers and hit reactions when the server confirms.
- Enemy attacks use readable telegraphs of at least ~0.4–0.6 s so players
  on mobile networks can dodge.
- Test with simulated network lag in Studio before tuning.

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

Bosses use a small number of clearly telegraphed attacks. Prioritize
readable behavior, fair hitboxes, and reliable multiplayer
synchronization over complex AI.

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

Difficulty ranks follow §29. Build only **D Rank** first (lowest Gate),
then **C Rank** after the first dungeon is fun and stable.

### 9.1 Death, Downed State, and Revive (dungeon)

| Situation | Result |
|---|---|
| Player's HP reaches 0 in a party | Player becomes **Downed** (cannot act, bleed-out timer ~20 s) |
| Teammate with enough mana holds the revive interaction near a downed player (~3 s, within ~6 studs) | Mana is deducted on success; player is revived with partial HP |
| Teammate does not have enough mana | Revive cannot start |
| Bleed-out timer ends | Player is out for the rest of the run (spectates or waits at the dungeon entrance) |
| Every party member is downed or out | **Run failed** |
| Solo player without bots reaches 0 HP | **Run failed** |
| Player with bot companions reaches 0 HP | Downed; a bot may revive (same rules) |
| Run failed | No dungeon completion rewards; players return to the gate area and can retry |

All timers and values are in `DungeonConfig`. Downed/revive state is
server-owned and implemented in Phase 3 with the first dungeon. Revive
cost starts at 30% of max mana (tunable). The server checks mana when the
revive starts and again when it completes. An interrupted revive costs
nothing.

------------------------------------------------------------------------

## 10. Equipment and Loot

Equipment gives players goals beyond leveling.

Rarity tiers: Common, Uncommon, Rare, Epic, Legendary.

MVP uses a small, controlled item pool. Each item has a clear purpose and
balanced stats.

Equipment slots: Weapon, Armor, Accessory (future).

Rewards are calculated and granted by the server, rolled individually
per player, and protected against duplicate grants (exactly-once per
player per session/enemy).

Avoid pay-to-win monetization.

------------------------------------------------------------------------

## 11. Quest System

Quest categories:

- Main quests: guide the player through core progression.
- Daily quests: repeatable objectives (future).
- Hidden quests: optional discoveries and secret conditions (future).

For the MVP, implement only a few straightforward quests (Phase 4) that
explain the dungeon loop. Do not build a large quest framework before the
core loop works.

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
- Friends in other servers join through Roblox's normal "Join" feature;
  no cross-server invites or matchmaking in the MVP.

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
- Party status (including downed state)
- Dungeon objective and boss health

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
- Class unlock validation and assignment
- Anti-exploit validation and rate limits

**Important Roblox fact:** each client has network ownership of its own
character, so player movement is effectively client-controlled. The
server must sanity-check positions (range checks with tolerance; movement
speed checks before public release) and must never decide session access
or rewards from position or `Touched` events alone.

### 14.2 Explorer Hierarchy (target for the MVP)

Create only what the current milestone needs. Phase tags show when each
item appears.

```text
ReplicatedStorage
├─ Shared/                               ModuleScripts used by both sides (no secrets)
│  ├─ Config/
│  │  ├─ CombatConfig                    [P1] combo, dodge, skill, mana, lock-on values
│  │  ├─ EnemyConfig                     [P1] enemy definitions
│  │  ├─ ProgressionConfig               [P2] EXP curve, stat points
│  │  ├─ ItemConfig                      [P2] item pool, rarities
│  │  ├─ DungeonConfig                   [P3] dungeon layouts, revive timers, rewards
│  │  ├─ WorldConfig                     [P4] regions, gates
│  │  └─ ClassConfig                     [P6]
│  ├─ Net/Remotes                        [P1] single place declaring remote names & directions
│  └─ Util/Validate                      [P1] type / NaN / range helpers
└─ Remotes/  (Folder, created by the server at startup)
   ├─ CombatAction      RemoteEvent C→S  [P1] (actionName, targetId?)
   ├─ CombatFeedback    RemoteEvent S→C  [P1] hit confirm, rejection, telegraph
   ├─ PlayerStateSync   RemoteEvent S→C  [P2] profile/progression/inventory updates
   ├─ InventoryRequest  RemoteEvent C→S  [P2] equip / unequip intent
   ├─ DungeonRequest    RemoteEvent C→S  [P3] enter / leave intent
   └─ PartyRequest      RemoteEvent C→S  [P3] create / invite / accept / leave / kick

ServerScriptService
├─ Bootstrap (Script)                    [P1] requires services in a fixed order; Init() all, then Start() all
├─ Services/
│  ├─ CombatService                      [P1] validation, hit detection, damage, mana, cooldowns, i-frames
│  ├─ EnemyService                       [P1] registry, central AI loop, health, death, respawn
│  ├─ PlayerDataService                  [P2] load/save, schema version, session lock
│  ├─ ProgressionService                 [P2]
│  ├─ InventoryService                   [P2]
│  ├─ DungeonService                     [P3] sessions, objectives, cleanup
│  ├─ RewardService                      [P3] exactly-once grants
│  ├─ WorldService                       [P4]
│  ├─ QuestService                       [P4]
│  ├─ PartyService                       [P3]
│  ├─ ReviveService                      [P3] downed / revive / bleed-out
│  ├─ BotService                         [P3] bot companions
│  ├─ CraftingService                    [P5] cores, selling
│  └─ ClassService                       [P6]
└─ ServerModules/
   ├─ CombatantRegistry                  [P1] CombatantId → record (enemies; players later)
   ├─ RateLimiter                        [P1] token bucket per player per remote
   ├─ TargetValidator                    [P1] exists, alive, same context, in range
   └─ HitQuery                           [P1] wrapper around spatial queries

ServerStorage
├─ EnemyTemplates/                       [P1]
├─ DungeonTemplates/                     [P3]
└─ ItemAssets/                           [P2]

StarterPlayer
├─ StarterPlayerScripts/
│  ├─ ClientBootstrap (LocalScript)      [P1] requires controllers in a fixed order
│  └─ Controllers/
│     ├─ InputController                 [P1] action ↔ device bindings
│     ├─ TouchControlsController         [P1] on-screen buttons → InputController
│     ├─ CameraController                [P1]
│     ├─ TargetLockController            [P1]
│     ├─ CombatController                [P1]
│     └─ HudController                   [P1] HP, mana, cooldowns, target indicator
└─ StarterCharacterScripts/
   └─ Health (empty Script)              [P1] disables Roblox's default HP regeneration

StarterGui
└─ HUD (ScreenGui)                       [P1]

Workspace                                (geometry lives in the place file, not in Rojo)
├─ TestArena/  (+ EnemySpawns/)          [P1]
├─ World/  (Regions, PointsOfInterest, SpawnLocations, Gates)   [P4]
└─ Runtime/
   ├─ Enemies/                           [P1] spawned by the server
   └─ DungeonSessions/                   [P3] cloned dungeon instances
```

Changes from v0.2: one LocalScript bootstrap instead of several
LocalScripts (deterministic start order); `TargetRequest` removed (lock
state is client-only, the target travels with each action); generic
`UIUpdate` replaced by specific remotes; `TargetService` folded into
`CombatService` + `TargetValidator`.

### 14.3 Rojo Project Layout

```text
VOIDRA/                      (Git repository)
├─ default.project.json        Rojo mapping
├─ rokit.toml                  pinned tool versions (Rojo, selene, StyLua)
├─ selene.toml, stylua.toml    lint / format settings
├─ src/
│  ├─ shared/      → ReplicatedStorage.Shared
│  ├─ server/      → ServerScriptService
│  ├─ client/      → StarterPlayer.StarterPlayerScripts
│  └─ character/   → StarterPlayer.StarterCharacterScripts
├─ docs/           GDD, CHANGELOG.md, TASKS.md
└─ tests/          optional unit tests for pure logic (Lune)
```

- Rojo manages only the folders mapped in `default.project.json`.
  Workspace geometry, terrain, and UI layout built in Studio are saved in
  the place file and published to Roblox; they are not in Git.
- Place files (`*.rbxl`, `*.rbxlx`) are git-ignored.

### 14.4 Core Service Boundaries

- `CombatService`: action validation, hit detection, damage, mana,
  cooldowns, i-frames.
- `EnemyService`: enemy lifecycle, AI state, health, death.
- `PlayerDataService`: load, validate, version, session-lock, and save
  player profiles.
- `ProgressionService`: EXP, levels, stat points, attribute changes.
- `InventoryService`: item ownership, equipment, inventory validation.
- `DungeonService`: dungeon lifecycle, session state, objectives,
  cleanup.
- `RewardService`: reward calculation and exactly-once grant safeguards.
- `WorldService`: region state, world interactions, spawn rules.
- `QuestService`: quest progress and completion validation.
- `PartyService`: party ownership, membership, capacity.
- `ReviveService`: downed state, revive interaction, bleed-out.
- `ClassService`: class unlock conditions, selection, class config.

Services expose `Init()` and `Start()`. `Bootstrap` requires them in a
fixed order, calls `Init()` on all, then `Start()` on all. No circular
dependencies. No third-party framework is required for the MVP.

### 14.5 Context and Session Scoping (from Phase 1)

Every combatant has a `ContextId` attribute: `"Overworld"` (or
`"TestArena"` in Phase 1) or a dungeon `SessionId`. The server rejects
any action where attacker and target are in different contexts. This is
cheap in Phase 1 and prevents cross-session bugs and exploits in
Phase 3+.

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

### 14.7 Data Persistence

Persistence is introduced in **Phase 2** (moved from Phase 7 in v0.2),
because inventory and rewards depend on it.

- Profile schema with `Version` and safe defaults.
- **Session locking** to prevent item duplication across servers
  (ProfileStore library, or a custom `UpdateAsync`-based lock; verify
  the current ProfileStore API before use).
- Autosave cadence, save on leave, save on shutdown (`game:BindToClose`).
- Retries and request-budget awareness.
- Migration between schema versions.
- Test DataStore failure cases in a separate development experience.
- Phase 7 hardens and stress-tests persistence before release. Never
  claim persistence is reliable until failure cases are tested.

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
  (choose one behind `InputController`).
- `UnreliableRemoteEvent` payload limits (only if used for cosmetic
  effects).
- ProfileStore API and limits.
- Animation asset permissions (animations generally must be owned by the
  experience owner).
- Streaming behaviour of models and `RequestStreamAroundAsync`.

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

**Experience owner:** assumed to be the developer's personal Roblox
account. If a Roblox Group will own the game, decide before uploading
animations (they must be re-uploaded if ownership changes).

------------------------------------------------------------------------

## 16. MVP / First Vertical Slice Scope and Acceptance Criteria

### Vertical slice content

- Test arena (Phase 1), then a graybox dungeon reachable from a test hub
  (Phase 3)
- One compact overworld region with a safe Hub and one encounter area
  (Phase 4)
- One dungeon gate and one same-server dungeon session
- One regular enemy type initially, expanding to three
- One boss
- One weapon: one-handed sword
- Hybrid combat: 3-hit combo, dash dodge, Spin Slash skill (mana +
  cooldown), soft target lock
- Third-person camera, PC and mobile controls
- Basic EXP and level progression
- Small inventory and one or two equipment drops
- Persistence with session locking
- Party up to four players with downed/revive

### Later MVP additions

- More enemy types and weapon types
- First class unlock path
- More quests and world activities
- C Rank dungeon variant

### Acceptance criteria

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
   teammate.
10. Leave and rejoin without losing saved progression.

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
| 2 | RPG Core + Persistence Foundation | Profile schema + session lock, EXP/levels 1–10, attributes, inventory and equipment basics |
| 3 | Dungeon Loop (graybox), split into 3a-3c | 3a: solo run, boss, exactly-once rewards, material drops. 3b: same-server party, downed/revive, disconnect handling, session isolation. 3c: bot companions |
| 4 | World Vertical Slice | Hub settlement, one encounter area, gate placement, 1–3 quests, enemy roster to three types |
| 5 | Depth and Multiplayer Polish | Monster Core crafting, selling, random rooms and special dungeons, movement sanity checks, load tests |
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
- Graybox test arena in the place file (floor, walls, a corridor,
  obstacles, enemy spawn markers).
- Over-the-shoulder camera with `Humanoid.CameraOffset`; optional
  mouse-lock on PC.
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
- `CombatService` handles the 3-hit sword combo with server-side cadence
  checks and hit detection.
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
  cooldown.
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

### Phase gates
- Do not build the dungeon until the combat sandbox is fun and stable.
- Do not build the Open World until the graybox dungeon loop works.
- Do not build many enemies before one enemy AI is reliable.
- Do not add class progression before base combat and stats are defined.
- Do not introduce separate Places / `TeleportService` until same-server
  dungeon sessions have been evaluated.
- Do not expand content while critical exploit, replication, or data-loss
  issues remain.

------------------------------------------------------------------------

## 18. Future Expansion (Not MVP)

- More weapon types
- Class specialization and evolution
- More dungeon ranks
- Elite and hidden dungeons
- Companion system (original design)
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

### 20.1 Confirmed (v0.3)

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
| Death in dungeon | Downed → teammate revive; all down = fail; solo = fail |
| Death in overworld | Respawn at Hub, no penalty |
| Terminology | Keep Hunter / Gate / letter ranks (§29); shadow summon removed |
| Name (v0.4) | VOIDRA |
| Signature system (v0.4) | Monster Cores |
| Combat feel (v0.4) | Mix of action, timing and skills; simple on mobile |
| Dungeons (v0.4) | Room-to-boss, randomized, normal and special |
| Growth (v0.4) | Level, equipment and skills matter about equally |
| Phase order | Graybox dungeon loop before Open World |
| Party | Same-server only; no join-in-progress |
| Class system | Unlock later through progression |
| PvP | Disabled |
| Persistence | Phase 2, with session locking |

### 20.2 Remaining questions (not blocking Phase 1)

| Decision | Current proposal | Decide by |
|---|---|---|
| Exact PC / controller key bindings | Proposed in M2, tuned in playtest | M2 |
| AGI effect | Attack speed or dodge cooldown | Phase 2 |
| Death penalty in overworld beyond MVP | None | Phase 4 |
| Partial rewards on failed run | None | Phase 3 |
| Story, factions, god and enemy names | To be written | Phase 4 |
| Class roster | 2–3 distinct classes after base combat works | Phase 6 |
| Class switching / respec | Changeable with a cost or safe-area rule | Phase 6 |
| Experience owner (personal vs Group) | Personal account | Before uploading animations (M5–M6) |
| Server size | 12, tune after load testing | Phase 5 |
| World size and streaming strategy | One compact region | Phase 4 |

------------------------------------------------------------------------

## 21. Risk Register

| Risk | Mitigation |
|---|---|
| Latency makes combat feel delayed; dodges feel unfair | Local animation/VFX first; telegraphs ≥ ~0.4–0.6 s; capped ping allowance for i-frames; test with simulated lag |
| Client-owned character movement (teleport/speed exploits) | Range checks with tolerance; movement sanity checks before public release; session access from membership, never from position or `Touched` |
| Enemies controlled by a client | `SetNetworkOwner(nil)` on enemy parts |
| Remote abuse (spam, NaN, fake references, huge payloads) | `Validate` + `RateLimiter` on every remote; action whitelist; ID lookup in server registry |
| `StreamingEnabled` removes instances from clients | Nil-safe client code from Phase 1; atomic enemy models; `RequestStreamAroundAsync` before moving players |
| Camera / lock-on complexity on mobile | Soft lock only; keep the default camera |
| Data loss or item duplication | Session-locked profiles in Phase 2; schema versioning; test failures in a dev experience |
| Dungeon sessions leaking state or memory | `ContextId` everywhere; strict cleanup on session end; test empty-session cleanup |
| Animations failing to load | Upload under the experience owner; decide owner before M5 |
| Beginner workflow friction (Rojo, Git) | Step-by-step setup guide in M0; GitHub Desktop; small milestones |
| Claude cannot run Studio | Detailed test checklists; unit tests for pure logic with Lune where possible |
| Malicious Toolbox models/plugins | Do not use script-containing free models without review; `LoadStringEnabled` off |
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
Phase 3a drops and saves materials; crafting and selling arrive in Phase 5.

## 25. Bot Companions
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

## 26. Combat Feel (starting proposals)
- Combo continues if the next attack is pressed within ~0.6 s.
- Attack input is buffered ~0.2 s so mobile players do not drop combos.
- Dodge can cancel an attack's recovery, not a hit already resolved.
- Mashing Attack is enough for D Rank; timing and skills pay off later.

## 27. Dungeons and Loot (starting proposals)
- Normal run: handmade rooms in random order, random enemy groups, boss.
- Special dungeon: rarer, with one extra rule or event.
- Phase 3a uses a fixed layout; randomness and special dungeons are Phase 5.
- Loot is rolled per player on the server. No sharing or stealing.
- Items have one main stat; Rare and above may add one bonus stat.
- Drop rates live in server-only config.

## 28. Scope Definitions
- **Vertical slice:** end of Phase 4 (combat, one dungeon with party,
  revive and bots, one region, persistence).
- **MVP public release:** end of Phase 7, including Phase 5 and 6 content.
- The §16 acceptance criteria apply to the vertical slice.

------------------------------------------------------------------------

## 29. Ranks, First Session and Return Reasons
Where older text mentions only E–D ranks, this section wins.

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
  ranks when their content is built.
- The Gate UI shows required and current Power and names who is short.

Ranks are data-driven. The vertical slice builds D, then C. Higher ranks
are added after release testing; do not build content for them early.

### First 5 minutes (Phase 4)
Spawn → tutorial Gate → learn attack and dodge → small boss → first
Monster Core (fixed, granted once). Show the next goal: F Rank trial.
The tutorial Gate is an easy, unranked Gate.
Because socketing is needed here, a minimal equip-Core feature moves to
Phase 4; crafting and selling stay in Phase 5.

### Core random values (Phase 5)
Each dropped or crafted Core rolls within a narrow server-side range
(e.g. burn 8–15%). Show the value and its range clearly.

### Daily and weekly quests (after the core loop is fun, Phase 5 or later)
Server time and server-validated progress; each reward claimed once.
