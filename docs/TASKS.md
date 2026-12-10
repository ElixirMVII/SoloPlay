# Tasks

Live status of the work. The plan and acceptance criteria are in
[GDD.md](GDD.md) §17.

Status: ✅ done · 🧪 waiting for developer test · 🔨 in progress · ⏳ pending · ⛔ blocked · ⏭️ skipped for now

## Test tools

| # | What | Status | Notes |
|---|---|---|---|
| DEV | Studio test commands (`ServerStorage.DevCommands`, `DevService`) | 🧪 | Test first with [tests/DEV_COMMANDS.md](tests/DEV_COMMANDS.md): every checklist's Command Bar commands use it |

## Phase 1 — Foundation + Combat Prototype

| # | Milestone | Status | Notes |
|---|---|---|---|
| M0 | Project foundation | 🧪 | Code delivered. [SETUP.md](SETUP.md) Tests 1 and 3 passed in Studio (10 server / 12 client modules, selene and StyLua clean); Test 2 to confirm, Test 4 (publish) waits for the Group |
| M1 | Test arena, movement, camera | 🧪 | Built while the developer was away; test with [tests/M1.md](tests/M1.md) after M0 |
| M2 | Input abstraction + touch controls | 🧪 | Test with [tests/M2.md](tests/M2.md) after M1 |
| M3 | Server combat core + training dummy | 🧪 | Test with [tests/M3.md](tests/M3.md) after M2 |
| M4 | Soft target lock | 🧪 | Test with [tests/M4.md](tests/M4.md) after M3 |
| M5 | Enemy AI (one enemy) | 🧪 | Test with [tests/M5.md](tests/M5.md) after M4. Grunt has no animations (graybox body) |
| M6 | Dodge, Spin Slash, mana, HUD bars | 🧪 | Test with [tests/M6.md](tests/M6.md) after M5 |
| M7 | Multiplayer smoke test | 🧪 | Test with [tests/M7.md](tests/M7.md) after M6 (Studio, 2–3 players) |
| M8 | Phase 1 review and hardening | 🔨 | Draft in [PHASE1_REVIEW.md](PHASE1_REVIEW.md); finished after the M0–M7 test results. Animation support ready: [ANIMATIONS.md](ANIMATIONS.md) |

## Phase 2 — RPG Core + Persistence Foundation

Started at the developer's request while Phase 1 waits for Studio tests (GDD §17.3).
Test Phase 2 only after Phase 1 passes.

| # | Milestone | Status | Notes |
|---|---|---|---|
| P2-M1 | Player data: profile, session lock, saving | 🧪 | Test with [tests/P2-M1.md](tests/P2-M1.md); needs the Group and VOIDRA Dev published (SETUP §1.5) |
| P2-M2 | EXP and levels 1–10 | 🧪 | Test with [tests/P2-M2.md](tests/P2-M2.md) after P2-M1 |
| P2-M3 | Attributes and stat points | 🧪 | Test with [tests/P2-M3.md](tests/P2-M3.md) after P2-M2 |
| P2-M4 | Inventory and equipment basics | 🧪 | Test with [tests/P2-M4.md](tests/P2-M4.md) after P2-M3 |
| P2-M5 | Server-side Power | 🧪 | Test with [tests/P2-M5.md](tests/P2-M5.md) after P2-M4 |
| P2-M6 | Phase 2 review | 🔨 | Draft in [PHASE2_REVIEW.md](PHASE2_REVIEW.md); data tests in [tests/P2-M6.md](tests/P2-M6.md) (published VOIDRA Dev) |

## Phase 3a — Graybox dungeon loop (solo)

Started while Phases 1–2 wait for Studio tests: the developer asked to keep building and to
pick the recommended options (GDD §17.4). Test Phase 3a only after Phase 2 passes.

| # | Milestone | Status | Notes |
|---|---|---|---|
| P3a-M1 | Gate and dungeon session | 🧪 | Test with [tests/P3a-M1.md](tests/P3a-M1.md) after P2-M5 |
| P3a-M2 | Fixed graybox layout (rooms, doors) | 🧪 | Test with [tests/P3a-M2.md](tests/P3a-M2.md) after P3a-M1 |
| P3a-M3 | D Rank boss, run cleared / failed | 🧪 | Test with [tests/P3a-M3.md](tests/P3a-M3.md) after P3a-M2 |
| P3a-M4 | Rewards exactly once, saved materials | 🧪 | Test with [tests/P3a-M4.md](tests/P3a-M4.md) after P3a-M3 |
| P3a-M5 | Phase 3a review | 🔨 | Draft in [PHASE3A_REVIEW.md](PHASE3A_REVIEW.md); cross-cutting tests in [tests/P3a-M5.md](tests/P3a-M5.md) |

## Phase 3b — Party dungeon

Started while Phases 1–3a wait for Studio tests, with the recommended options (GDD §17.5).
Test Phase 3b only after Phase 3a passes. Studio tests need Test → Clients and Servers with
2–3 players.

| # | Milestone | Status | Notes |
|---|---|---|---|
| P3b-M1 | Parties: invite, accept, leave, kick, party UI | 🧪 | Test with [tests/P3b-M1.md](tests/P3b-M1.md) after P3a-M5 |
| P3b-M2 | Party runs: the leader takes the party into one run | 🧪 | Test with [tests/P3b-M2.md](tests/P3b-M2.md) after P3b-M1 |
| P3b-M3 | Downed and revive | 🧪 | Test with [tests/P3b-M3.md](tests/P3b-M3.md) after P3b-M2 |
| P3b-M4 | Enemy scaling by party size, disconnects | 🧪 | Test with [tests/P3b-M4.md](tests/P3b-M4.md) after P3b-M3. Leaving one player out of a run was built early, in P3b-M2 |
| P3b-M5 | Phase 3b review | 🔨 | Draft in [PHASE3B_REVIEW.md](PHASE3B_REVIEW.md); cross-cutting tests in [tests/P3b-M5.md](tests/P3b-M5.md) |

## Phase 3c — Bot companions

Started at the developer's request while Phase 3b waits for Studio tests (GDD §17.6), with the
recommended options. Test Phase 3c only after Phase 3b passes.

| # | Milestone | Status | Notes |
|---|---|---|---|
| P3c-M1 | Bots: chosen at the Gate, spawn and follow | 🧪 | Test with [tests/P3c-M1.md](tests/P3c-M1.md) after P3b-M5 |
| P3c-M2 | Bot combat | 🧪 | Test with [tests/P3c-M2.md](tests/P3c-M2.md) after P3c-M1 |
| P3c-M3 | Bot revive, downed bots, scaling with bots | 🧪 | Test with [tests/P3c-M3.md](tests/P3c-M3.md) after P3c-M2 |
| P3c-M4 | Phase 3c review | 🔨 | Draft in [PHASE3C_REVIEW.md](PHASE3C_REVIEW.md); cross-cutting tests in [tests/P3c-M4.md](tests/P3c-M4.md) |

## Phase 4 — World vertical slice

Started at the developer's request while Phases 1–3 wait for Studio tests (GDD §17.7), with the
recommended options. Names of places, enemies, bosses and Cores are placeholders. Test Phase 4
only after Phase 3c passes.

| # | Milestone | Status | Notes |
|---|---|---|---|
| P4-M1 | Overworld graybox: Hub and Outskirts | 🧪 | Test with [tests/P4-M1.md](tests/P4-M1.md) after P3c-M4 |
| P4-M2 | Hunter rank and profile version 3 | 🧪 | Test with [tests/P4-M2.md](tests/P4-M2.md) after P4-M1 |
| P4-M3 | Tutorial Gate and the first Core | 🧪 | Test with [tests/P4-M3.md](tests/P4-M3.md) after P4-M2 |
| P4-M4 | Core socketing | 🧪 | Test with [tests/P4-M4.md](tests/P4-M4.md) after P4-M3 |
| P4-M5 | F Rank trial and promotion | 🧪 | Test with [tests/P4-M5.md](tests/P4-M5.md) after P4-M4 |
| P4-M6 | Enemy roster to three types | 🧪 | Test with [tests/P4-M6.md](tests/P4-M6.md) |
| P4-M7 | Main quests 1–3 | 🧪 | Test with [tests/P4-M7.md](tests/P4-M7.md) after P4-M6 |
| P4-M8 | Phase 4 review | 🔨 | Draft in [PHASE4_REVIEW.md](PHASE4_REVIEW.md); first-session test in [tests/P4-M8.md](tests/P4-M8.md) |

## Phase 5 — Depth and Multiplayer Polish

Planned in GDD §17.8 with the recommended options while the Phase 1–4 tests wait. Names and
numbers are placeholders. Bugs found in the Phase 1–4 tests come first.

| # | Milestone | Status | Notes |
|---|---|---|---|
| P5-M1 | Gold and selling at the Market | 🧪 | Profile version 4. Test with [tests/P5-M1.md](tests/P5-M1.md) after the Phase 4 tests |
| P5-M2 | Core crafting at the Forge | 🧪 | Test with [tests/P5-M2.md](tests/P5-M2.md) after P5-M1 |
| P5-M3 | Random Core values | 🧪 | Profile version 5. Test with [tests/P5-M3.md](tests/P5-M3.md) after P5-M2 |
| P5-M4 | Random room order and enemy groups | 🧪 | Test with [tests/P5-M4.md](tests/P5-M4.md) after P4-M6 |
| P5-M5 | Special dungeon (Frenzy) | 🧪 | Test with [tests/P5-M5.md](tests/P5-M5.md) after P5-M4 |
| P5-M6 | Movement sanity checks | 🧪 | Test with [tests/P5-M6.md](tests/P5-M6.md) (any time) |
| P5-M7 | Load test tools | 🧪 | Test with [tests/P5-M7.md](tests/P5-M7.md) after P5-M6 |
| P5-M8 | Daily quests | ⏭️ | Skipped for now: no playtests yet (GDD §17.8, v0.10.7). Revisit after the Phase 4–5 tests |
| P5-M9 | Phase 5 review | 🔨 | Draft in [PHASE5_REVIEW.md](PHASE5_REVIEW.md); economy loop test in [tests/P5-M9.md](tests/P5-M9.md) |

## Phase 6 — Class Unlock + Content

Planned in GDD §17.9 with the developer (unlock by quest and trial; class change and respec
free at the Trainer in the Hub) while the Phase 1–5 tests wait. One class first, the Duelist;
the long-term class roster is in GDD §6.3. Names and numbers are placeholders. Bugs found in
the Phase 1–5 tests come first.

| # | Milestone | Status | Notes |
|---|---|---|---|
| P6-M1 | Class framework and the Trainer | 🧪 | Profile version 6. Test with [tests/P6-M1.md](tests/P6-M1.md) (any time) |
| P6-M2 | Levels 11–20 | 🧪 | Test with [tests/P6-M2.md](tests/P6-M2.md) (any time) |
| P6-M3 | Duelist: Riposte | 🧪 | Test with [tests/P6-M3.md](tests/P6-M3.md) after P6-M1 |
| P6-M4 | Skill 2 and Lunge | 🧪 | Test with [tests/P6-M4.md](tests/P6-M4.md) after P6-M1 |
| P6-M5 | Class trial and main quest 4 | 🧪 | Test with [tests/P6-M5.md](tests/P6-M5.md) after P6-M1 |
| P6-M6 | Two C enemies | 🧪 | Test with [tests/P6-M6.md](tests/P6-M6.md) (Test 4 after P6-M3) |
| P6-M7 | C Rank dungeon | 🧪 | Test with [tests/P6-M7.md](tests/P6-M7.md) after P6-M6 |
| P6-M8 | C boss | 🧪 | Test with [tests/P6-M8.md](tests/P6-M8.md) after P6-M7 |
| P6-M9 | C loot and main quest 5 | 🧪 | Test with [tests/P6-M9.md](tests/P6-M9.md) after P6-M8 |
| P6-M10 | Phase 6 review | 🔨 | Draft in [PHASE6_REVIEW.md](PHASE6_REVIEW.md); Phase 6 loop test in [tests/P6-M10.md](tests/P6-M10.md) |

## Phase 7 — Hardening, Polish, Public Release

Detailed in GDD §17.10 (v0.12.0) under the developer's standing instruction while the Phase
1–6 tests wait. Code milestones first, in order of risk: P7-M1 → P7-M2 → P7-M4 → the code part
of P7-M3. The others need the developer. Bugs found in the Phase 1–6 tests come first.

| # | Milestone | Status | Notes |
|---|---|---|---|
| P7-M1 | Persistence failure tests | 🧪 | Test with [tests/P7-M1.md](tests/P7-M1.md) (any time; best after [tests/P2-M1.md](tests/P2-M1.md)) |
| P7-M2 | Anti-exploit audit | 🧪 | Test with [tests/P7-M2.md](tests/P7-M2.md) after [tests/P5-M6.md](tests/P5-M6.md) |
| P7-M3 | Mobile performance | 🧪 | Code part done; the developer tests on a phone with [tests/P7-M3.md](tests/P7-M3.md) |
| P7-M4 | UI polish | 🧪 | Test with [tests/P7-M4.md](tests/P7-M4.md) |
| P7-M5 | Art, animation and sound | 🧪 | Code part done (climbing, sound support): test with [tests/P7-M5.md](tests/P7-M5.md). Then the developer: art, animations ([ANIMATIONS.md](ANIMATIONS.md)) and sounds ([SOUNDS.md](SOUNDS.md)) under the Group |
| P7-M6 | Names and story | ⏳ | With the developer |
| P7-M7 | Daily quests, if wanted | ⏳ | Developer decides after a playtest |
| P7-M8 | Friends playtest | ⏳ | Developer |
| P7-M9 | Roblox requirements | ⏳ | Developer answers the forms |
| P7-M10 | Release candidate | 🔨 | Drafts ready: [PHASE7_REVIEW.md](PHASE7_REVIEW.md) and [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md); finished after the tests and P7-M5 to P7-M9 |

## P7-M5 checklist (code part)

- [x] Climbing is not flying: a TrussPart or a part tagged `Climbable` within
      `MovementConfig.ClimbReach` (3 studs) holds a character up (`MovementRules.airStep`
      "Climbing", `isAirborne`; `MovementService` uses the server's `GetPartBoundsInRadius`)
- [x] Test arena: a 30-stud TrussPart `ClimbTower` (`tools/gen_test_arena.py`)
- [x] Sound support: `SoundController` (client, after AnimationController), `SoundConfig`
      (all ids 0), `Shared.Ui.SoundRules` (pure, Lune tests); called by `CombatController`
      (six actions) and `HudController` (Hit, Riposte, Guarded, Evaded, Hurt, Notice)
- [x] Guide in Thai: [SOUNDS.md](SOUNDS.md); ClientBootstrap and SETUP.md list SoundController
- [x] 10 new tests (526 in total)
- [x] GDD v0.12.5 (§1.3, §17.10, §21, §23), test checklist in Thai ([tests/P7-M5.md](tests/P7-M5.md))
- [ ] Developer: tests/P7-M5.md, then the art, animations and sounds

## P7-M10 checklist (prep)

- [x] Phase 7 review draft ([PHASE7_REVIEW.md](PHASE7_REVIEW.md)): persistence, movement checks,
      UI and performance read again; no new bugs; hardening candidates listed
- [x] Launch checklist draft in Thai ([RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md))
- [x] GDD v0.12.4 (§1.3, §17.10, §23)
- [ ] Developer: fill in the _(developer)_ sections after the tests; work through the checklist

## P7-M3 checklist (code part)

- [x] Audit: every per-frame loop (client and server) and every effect part and billboard;
      results in GDD §17.10
- [x] At most 10 damage numbers at once (`Shared.Util.FifoLimit`, pure, Lune tests;
      `UiConfig.Effects`)
- [x] `StatusBars` changes nothing on frames without a cooldown; `HudController` reads
      `RiposteUntil` on change; `TargetLockController` sets `AutoRotate` once; the enemy alert
      billboard has `MaxDistance` 80
- [x] Settings → "Frame rate" readout (`Shared.Ui.FrameMeter`, pure, Lune tests)
- [x] 8 new tests (516 in total)
- [x] GDD v0.12.3 (§1.3, §17.10, §23), test checklist in Thai ([tests/P7-M3.md](tests/P7-M3.md))
- [ ] Developer: phone test with tests/P7-M3.md (Hub, Outskirts, a full party run)

## P7-M4 checklist

- [x] `Shared.Ui.MessageQueue` (pure, Lune tests): notices wait in line and are never replaced,
      feedback shows at once and pauses the notice; numbers in the new `Shared.Config.UiConfig`
- [x] `HudController`: the message line uses the queue; new `ShowNotice` next to `ShowMessage`;
      level up and promotion are notices; `WorldController`, `QuestController`,
      `ClassController`, `PartyController` and `DungeonController` send events as notices and
      refusals as feedback
- [x] Quest log: `QuestRules.log` (pure, Lune tests) and the window in `QuestController`
      (action `ToggleQuests`, key J, the "Quests" button)
- [x] Settings screen: new `SettingsController` (action `ToggleSettings`, key K, the "Settings"
      button): mouse camera speed (0.25 to 2, not saved) and the controls list
      (`Shared.Ui.ControlsList`, pure, Lune tests)
- [x] `Hud.MenuWindow`: a second column of menu buttons and a simple scrolling window;
      `InputConfig.Labels` (moved from the HUD) and `InputConfig.GamepadScreenOnly`;
      `ActionBindings.unbound` takes an ignore set
- [x] 24 new tests (508 in total); ClientBootstrap and SETUP.md list SettingsController
- [x] GDD v0.12.2 (§1.3, §13, §17.10, §23), test checklist in Thai ([tests/P7-M4.md](tests/P7-M4.md))
- [ ] Developer: Studio test with tests/P7-M4.md (Test 1 on a phone emulator matters most)

## P7-M2 checklist

- [x] `MovementRules.airStep` (flying) and `MovementRules.wallCrossing` (walking through walls),
      pure, with Lune tests; `MovementConfig` AirHeight 12, AirRayStuds 60, AirSeconds 2.5,
      AirDrop 20, WallDepth 0.5
- [x] `MovementService`: a ray down at every check (flying), a ray along the line from the last
      clear position every frame (walls); characters, enemies, bots and parts players walk
      through are ignored; pull back and log only
- [x] `CombatService`: `CheckNow` before every attack and skill (not the dodge), new refusal
      `PulledBack`; `ReviveService`: `CheckNow` before every revive check
- [x] New `tests/RemoteFuzz.spec.luau`: Validate, AttributeRequest, InventoryRequest,
      ClassRequest, CraftingRequest (Sell, Craft, Reroll) with 3,045 values per argument;
      12 new MovementRules tests; 484 tests in total
- [x] GDD v0.12.1 (§1.3, §17.10, §23), test checklist in Thai ([tests/P7-M2.md](tests/P7-M2.md))
- [ ] Developer: Studio test with tests/P7-M2.md (Test 5, normal play, matters most)

## P7-M1 checklist

- [x] `PlayerDataService`: a failed leave save keeps the profile (`pendingRelease`) and tries
      again in the background (5, 10, 20, 30, 60 × 4 s); every leave goes through it, so a
      player back on the same server gets the newest profile even while the leave save waits
- [x] `ProfileSession.resume` (write the kept profile only if the lock is still ours) and
      `ProfileSession.retryRelease` (the retry loop, pure); `Options.shouldStop`
- [x] The close makes one last try for kept profiles and waits for loads (`activeLoads`)
- [x] Studio test command `PlayerDataService:DevFailRequests(n)` and `GetPendingSaveCount()`
- [x] `MemoryStore.loseReplyNext` (written, but the reply is lost) for the tests
- [x] Lune: 14 new ProfileSession tests and a new `tests/ProfileSize.spec.luau` (4 tests: the
      biggest profile is about 107,000 characters, budget 256 KB); 466 tests in total
- [x] Decided: no count limit on `Flags` and `Equipped`
- [x] GDD v0.12.0 (§1.3, §14.7, §17.10, §23), test checklist in Thai
      ([tests/P7-M1.md](tests/P7-M1.md)), DEV_COMMANDS rows
- [ ] Developer: Studio test with tests/P7-M1.md

## P6-M10 checklist

- [x] Code review of every Phase 6 path (class change and respec, the Duelist unlock, Riposte,
      Lunge, the guard, the C Gate, the boss phase, the skill shield, quests 4 and 5): one step
      that does not yield, every client value checked
- [x] Fixed: the Trainer refuses a dead character (`NotAlive`), as the `ClassService` header said
- [x] C balance numbers worked out from the configs (about 850 EXP per C run, a Bastion Core in
      about 4 runs, a Rare item in about 8; 350 Power at level 7 with gear)
- [x] Decided: the Shield Brute and Rift Caster stay in the test arena for the Studio tests;
      Phase 7 decides whether the test arena ships
- [x] Review draft [PHASE6_REVIEW.md](PHASE6_REVIEW.md), Phase 6 loop test in Thai
      ([tests/P6-M10.md](tests/P6-M10.md)), GDD v0.11.10
- [ ] Developer: Studio tests P6-M1 to P6-M9, then tests/P6-M10.md; results go into
      PHASE6_REVIEW.md §6 and §8

## P6-M9 checklist

- [x] `ItemConfig`: Rift Crystal; Rare items Rift Edge and Rift Mail with a fixed bonus stat
      (the other slot's stat); `InventoryRules.describe` shows both stats
- [x] `LootConfig.Runs.GrayboxC`: Rift Crystal 1–2, Rare items one item drop in four
- [x] `EconomyConfig`: Rift Crystal sells for 25; Bastion Core recipe (12 Magic Stone,
      8 Monster Remains, 4 Rift Crystal, 120 Gold)
- [x] `CoreConfig.BastionCore` (SkillShield 20 for 4 s, Power 25); `CoreRules.skillShield`,
      scaled shield, detail line, config check
- [x] `PlayerCombatState` shield (setShield, getShield, absorbHit, clearShieldIfOver,
      `SkillShield` attribute); `CombatService` gives it after Spin Slash and Lunge;
      `EnemyService` takes hits from it first
- [x] HUD: `+N shield` after the HP text; bag and Forge screens wider; the Forge screen fits
      short screens
- [x] Main quest 5 `Into the Rift` (clear a C Rank Gate)
- [x] Tests: Rare stats, totals and describe, the Bastion Core, the shield, quest 5, C-only
      loot (448 in total)
- [x] GDD v0.11.9, test checklist in Thai ([tests/P6-M9.md](tests/P6-M9.md)), notes in older
      checklists (P3a-M4, P5-M1, P5-M2, P6-M5, P6-M7)
- [ ] Developer: Studio test with tests/P6-M9.md

Known limits:
- No shield effect on the character yet (only the HUD number); art comes in Phase 7.
- Bots have no Cores, so they get no shield.

## P6-M8 checklist

- [x] `EnemyConfig.RiftTyrant` (C boss): Crush, Quake, Rampage; `Phase2` at 50% health
      (walk speed ×1.25 under the cap, rests ×0.7, Rift Burst at the target), `Phase2Color`
- [x] Pure `ServerModules/BossPhases` (shouldEnter, attacks, walkSpeed, recoverSeconds,
      checkConfig) with tests
- [x] `EnemyService`: phase per enemy, enters phase 2 once in `ApplyDamage`, phase 2 attacks and
      rests, `BossPhase` attribute, startup warnings for a bad `Phase2`
- [x] `GrayboxC` Boss Arena: the Rift Tyrant and a hint (the Hollow Warden stand-in removed)
- [x] `DungeonController`: "Phase 2" on the boss bar and the "enraged" message, once per boss
- [x] GDD v0.11.8, test checklist in Thai ([tests/P6-M8.md](tests/P6-M8.md))
- [ ] Developer: Studio test with tests/P6-M8.md

Known limits:
- No animation or pause when the phase changes: the colour, the boss bar and the message show it.
- Bots fight the boss with the Hunter kit, as everywhere (GDD §17.9).

## P6-M7 checklist

- [x] `DungeonConfig.Dungeons.GrayboxC` ("Rift Hollow", C Rank): Entry with a hint, 4 middle
      rooms with 2 enemy groups each (every group has a Shield Brute or a Rift Caster),
      `MiddleRooms = 3`, Boss Arena with the Hollow Warden (stand-in until P6-M8), Frenzy allowed
- [x] `RankConfig.Gates.C.MinPower` 250 → 350
- [x] `LootConfig.Runs.GrayboxC` (placeholder until P6-M9)
- [x] The C Gate marker `GateC1` in the Outskirts (`tools/gen_overworld.py`)
- [x] Tests: the C dungeon's layout and roll, the 350 Power need against levels 5 and 8
- [x] GDD v0.11.7, test checklist in Thai ([tests/P6-M7.md](tests/P6-M7.md))
- [ ] Developer: Studio test with tests/P6-M7.md

Known limits:
- The boss is the D boss (Hollow Warden) until P6-M8 (done: the Rift Tyrant).
- Rooms are empty boxes (no cover), so a Rift Caster always sees you inside a room.

## P6-M6 checklist

- [x] `EnemyConfig.ShieldBrute` (Bash box, Rush line with a dash, long recover, `Guard` 60° / 3 s,
      shield look) and `EnemyConfig.RiftCaster` (RiftCircle at the target, Repel, sight to attack,
      retreat within 14 studs)
- [x] Pure `ServerModules/GuardRules` (front check, Hit / Blocked / Break, config check) with tests
- [x] `EnemyAttacks`: `AtTarget` (Circle only) and `badAtTarget`, with a test
- [x] `EnemyFactory.addShield`; `EnemyService`: guard in `ApplyDamage` (`HitInfo`), shield fades
      while broken and comes back after 3 s or on respawn, circles on the ground under the
      target (downward raycast), startup warnings for a bad `AtTarget` or `Guard`
- [x] `CombatService` sword and `BotService` swings pass `HitInfo`; skills and Core effects
      pass none (they always land); `Guard` feedback ("Blocked!", "Guard broken!") on the HUD
- [x] Test arena markers in the two south corners (`tools/gen_test_arena.py`), notes in older
      checklists (13 fighters), GDD v0.11.6, test checklist in Thai
      ([tests/P6-M6.md](tests/P6-M6.md))
- [ ] Developer: Studio test with tests/P6-M6.md

Known limits:
- Bots do not walk round a guard, so their swords are blocked from the front (GDD §8).
- No new animations: the block and the broken guard show by the message and the shield fading.
- The two enemies stand in the test arena until the C Rank dungeon (P6-M7).

## P6-M5 checklist

- [x] `DungeonConfig.Dungeons.TrialClass` ("Class Trial", F Rank Gate): `MinLevel` 8,
      `MinHunterRank` "F", `UnlocksClass` "Duelist"; rooms that teach Riposte (two Grunts, two
      Rift Hounds, the Trial Sentinel); `LootConfig` gives nothing per run
- [x] `DungeonRules`: `checkEntry` / `splitParty` take Gate needs (`LowRank`, `LowLevel`),
      `gateNeeds`, `checkNeeds`, `checkClassUnlocks`, with tests
- [x] `DungeonService` reads level and Hunter rank from the profile, for the leader and every
      party member; refusal notices with Level / Required or Rank
- [x] `RewardService`: the first clear calls `ClassService:UnlockClass` and sets
      `ClassRules.trialFlag` ("ClassTrial:Duelist") in one step that does not yield; Studio tool
      `ResetClassTrial`; `ClassService` moved before `RewardService` in Bootstrap
- [x] Main quest 4 `A Class of Your Own`: `LevelAtLeast` 8 (new step kind in `QuestRules`,
      re-checked on the `Level` attribute, deferred), then the trial flag; tests
- [x] The Gate marker in the Hub (`tools/gen_overworld.py`, behind the Trainer); the Gate card
      shows "Needs level 8 and F Rank", the sign shows the level; LowLevel / LowRank messages;
      "Duelist class unlocked!" on the rewards card
- [x] SETUP Output list (ClassService is 14/18), DEV_COMMANDS row, notes in older checklists
      (5 Gates, quest 4), GDD v0.11.5, test checklist in Thai ([tests/P6-M5.md](tests/P6-M5.md))
- [ ] Developer: Studio test with tests/P6-M5.md

Known limits:
- Bots in the Class Trial keep the Hunter kit, as everywhere (GDD §17.9).
- The trial reuses the Trial Sentinel; a boss of its own can come with the art pass (Phase 7).

## P6-M4 checklist

- [x] Input: `Skill2` on `R`, the right trigger and a phone button left of Attack (hidden unless
      the class has a Skill 2; `TouchControlsController:SetActionButton`)
- [x] `ClassConfig` Duelist `Skill2 = "Lunge"`, `ClassRules.skill2` and a Skill2 config check
- [x] `CombatConfig.Lunge` and pure `Combat/LungeRules` (dash and hit lengths cut by a wall,
      config check), with tests
- [x] `CombatService` `Skill2`: NoSkill, cooldown, mana, optional aim target, then the hit line
      on the server; `Skill2ReadyAt`; ends the combo; `MovementService:AllowDash`
- [x] Client: dash and a short line, towards the locked target if close enough; HUD Skill 2 slot
      left of Dodge, messages; `Lunge` animation slot (0 until uploaded)
- [x] GDD v0.11.4 (§7.7 input table), ANIMATIONS row, test checklist in Thai
      ([tests/P6-M4.md](tests/P6-M4.md))
- [ ] Developer: Studio test with tests/P6-M4.md

Known limits:
- No Lunge animation or sound yet (the developer uploads assets, Phase 7).
- Low obstacles under the waist may not stop the hit line; walls and doors do.

## P6-M3 checklist

- [x] `ClassConfig`: Duelist `Passive = "Riposte"`, `Riposte` (1.5 s window, +50%);
      `ClassRules.passive` and a Passive check in `checkConfig`
- [x] Pure `Combat/RiposteRules` (open, isOpen, remaining, damage, config check), with tests
- [x] `CombatService`: an evaded hit (`EnemyService.PlayerEvaded`) opens the window for a
      Duelist (plus ping, capped); the next sword swing that hits gets the bonus and closes it;
      a miss keeps it; Spin Slash, burn and shockwave get no bonus; `RiposteUntil` attribute;
      `AttackResult.Riposte`
- [x] HUD: "Dodged! Riposte ready", a Riposte timer above the class, "Riposte!" and cyan
      damage numbers
- [x] GDD v0.11.3, test checklist in Thai ([tests/P6-M3.md](tests/P6-M3.md))
- [ ] Developer: Studio test with tests/P6-M3.md (and say whether the timing feels right)

Known limits:
- No new animation or sound for Riposte yet (Phase 7 art and sound).
- Bots never get Riposte (they keep the Hunter kit, GDD §17.9).

## P6-M2 checklist

- [x] `ProgressionConfig.MaxLevel` 20 and EXP steps 1200 … 4000 for levels 10 → 20 (GDD §17.9)
- [x] Level 10 saves keep their level and earn towards 11 (no migration); the stat point repair
      already works from the level
- [x] Tests: the real curve and totals (4,170 to level 10, 28,670 to level 20), a level 10
      save, max mana and Power at level 20; the C minimum test uses level 10 explicitly
- [x] GDD v0.11.2 (§6.1), test checklist in Thai ([tests/P6-M2.md](tests/P6-M2.md))
- [ ] Developer: Studio test with tests/P6-M2.md

Known limits:
- Until the C Rank content (P6-M6 to P6-M9), levels past 10 come slowly: D runs and quests
  give the same EXP as before.

## P6-M1 checklist

- [x] Profile version 6: `Class` (Hunter at the start) and `UnlockedClasses`; migration from
      v5, repairs (a class that is not unlocked becomes Hunter), tests
- [x] `ClassConfig` (Hunter, Duelist) and pure `Progression/ClassRules` (repair, change check,
      unlock, Trainer rows, config check), with tests
- [x] `ClassService` (after `CraftingService`; before `RewardService` since P6-M5): Class attribute, `UnlockClass` from server code
      only (saves soon), `ClassRequest("SetClass", classId)` and `ClassRequest("ResetAttributes")`
      at the Trainer: rate limit, value checks, `MovementService:CheckNow`, range, Hub safe zone,
      one step that does not yield; Studio tools `GetClass`, `ResetClasses`
- [x] The Trainer post in the Hub (`Overworld/Npcs/Trainer`, from `tools/gen_overworld.py`) with a
      "Change class" prompt
- [x] `ClassController` and `TrainerPanel` (class rows, reset row, closes when walking away,
      phone scale); class on the HUD and in the character screen; class in DevCommands `status`
- [x] SETUP (Output list, Explorer tree), DEV_COMMANDS rows, GDD v0.11.1, test checklist in Thai
      ([tests/P6-M1.md](tests/P6-M1.md))
- [ ] Developer: Studio test with tests/P6-M1.md

Known limits:
- The Duelist can only be unlocked with a Studio test command until P6-M5 (Class Trial; done).
- The Duelist plays like the Hunter until P6-M3 (Riposte) and P6-M4 (Lunge).

## P5-M9 checklist

- [x] Code review of every Phase 5 transaction (sell, craft, re-roll, run rewards with the
      Frenzy bonus): one step that does not yield, every client value checked
- [x] Fixed: teleport-then-request window. Shops and Gates call `MovementService:CheckNow`
      before their range checks (`MovementRules.isAccepted`, with tests)
- [x] Economy numbers worked out from the configs (about 5 D runs per crafted Core)
- [x] Review draft [PHASE5_REVIEW.md](PHASE5_REVIEW.md), economy loop test in Thai
      ([tests/P5-M9.md](tests/P5-M9.md)), GDD v0.10.8
- [ ] Developer: Studio tests P5-M1 to P5-M7, then tests/P5-M9.md; results go into
      PHASE5_REVIEW.md §6 and §8

## P5-M7 checklist

- [x] DevCommands `stats`: players, runs, enemies, bots, server heartbeat FPS and worst frame
      (10 s windows), physics FPS, memory, instances, network, movement pull backs; warnings
      below 50 FPS or over 100 ms; repeat every 5–120 s or stop (`DevRules`, with tests)
- [x] Studio-only `DungeonService:DevOpenRun(player, dungeonId, bots)`: opens a run for one
      player with 0–2 bots, so many runs can be opened at once
- [x] 12-player load test checklist in Thai ([tests/P5-M7.md](tests/P5-M7.md)), DEV_COMMANDS rows,
      GDD v0.10.6
- [ ] Developer: Studio load test with tests/P5-M7.md (fill in the results table)

Known limits:
- Studio runs every player window on one computer, so the numbers are worse than on a real
  server; they show trends and leaks, not the final server size.
- Players in the test stand still, so their runs end when they fall; the checklist says how
  to open them again.

## P5-M6 checklist

- [x] Server-only `ServerConfig/MovementConfig` and pure `ServerModules/MovementRules`
      (allowance from the server's WalkSpeed with slack, kept 1.5 s for lag; grace after a
      teleport, new character or pull back; dodge grant; config check), with tests
- [x] `MovementService` (after `WorldService`): checks every character 4 times a second,
      pulls back impossible horizontal moves and logs them (rate-limited); no kick or ban
- [x] `MovementService:Teleport` for every server teleport (`DungeonService`: into a run,
      back to the Gate, into the boss arena); `AllowDodge` from `CombatService`;
      `GetPullBacks` for counts
- [x] Test checklists that moved players with Command Bar `PivotTo` use DevCommands
      `MovementService.Teleport` now; older "Ready: 16" lines have a note
- [x] SETUP (Output list, Explorer tree), GDD v0.10.5 (decision details in §17.8, §21),
      test checklist in Thai ([tests/P5-M6.md](tests/P5-M6.md))
- [ ] Developer: Studio test with tests/P5-M6.md

Known limits:
- Only horizontal distance: flying and walking through walls are not caught yet.
- A short jump within the 1.5 s allowance (about 36 studs at walk speed 16) is not caught.
- Logs only; there is no kick, ban or saved record.

## P5-M5 checklist

- [x] `DungeonConfig.SpecialRules` (Frenzy: enemies walk 20% faster, at most 15; materials
      +50%), `SpecialRollSeconds` (300), `MaxEnemyWalkSpeed` (15), and `Special` on the D Gate
      (10%)
- [x] Pure `DungeonRules.rollRule`, `ruleWalkSpeed`, `describeRule`, `checkSpecial` and
      `RewardRules.withBonus`, with tests
- [x] `DungeonService`: each Gate rolls its rule at startup and every 5 minutes (a timer, so
      leaving and entering again does not re-roll); the `GateRule` panel attribute and the
      `FRENZY` sign (`DungeonBuilder.setRuleSign`); a run keeps its rule (`session.Rule`,
      `GetRunRule`, `RunInfo.Rule`, run view `Rule`)
- [x] `EnemyService`: `EnemyScale.Speed` / `MaxWalkSpeed` (walk speed only; attack timings
      unchanged)
- [x] `RewardService`: the material bonus before the bag-full swap; `Rule` in the rewards
      message
- [x] Client: the rule on the Gate card, in the run banner and on the rewards card
- [x] Studio switch `DungeonService:SetGateRule(dungeonId, ruleId)`; DEV_COMMANDS row
- [x] GDD v0.10.4 (§9, decision details in §17.8), test checklist in Thai
      ([tests/P5-M5.md](tests/P5-M5.md))
- [ ] Developer: Studio test with tests/P5-M5.md (after P5-M4)

Known limits:
- One rule (Frenzy) for now; more rules after playtests (§17.8).
- The Rift Hound already walks at 15, so Frenzy does not make it faster.

## P5-M4 checklist

- [x] `DungeonConfig`: `MiddleRooms` (rooms picked per run) and room `Groups` (one enemy group
      picked per run); the D Gate has 3 middle rooms (Hall, Barracks, new Guard Post), uses 2
      per run, with 2–3 groups each
- [x] Pure `DungeonRules.rollRooms` (entry first, boss room last, different middle rooms in a
      random order, one group per room) and `DungeonRules.checkLayouts`, with tests
- [x] `DungeonService` rolls the layout once when a run opens (server `Random`), keeps it in
      `session.Layout` for the area, the enemies and the HUD, logs the rooms, and checks the
      layouts at startup
- [x] Studio switch `DungeonService:SetFixedLayouts(true)` gives the layout from before P5-M4;
      notes in the older test checklists (P3a–P4-M6) and DEV_COMMANDS
- [x] GDD v0.10.3 (§9, decision details in §17.8), test checklist in Thai
      ([tests/P5-M4.md](tests/P5-M4.md))
- [ ] Developer: Studio test with tests/P5-M4.md (after P4-M6)

Known limits:
- Rooms are still in a straight line; only their choice and order change.
- The Tutorial Gate and the F Rank trial stay fixed on purpose.

## P5-M3 checklist

- [x] Profile version 5: every Core has a `Quality` (migrated at 100, repaired if bad), with
      tests
- [x] `CoreConfig` quality range (90–110%, base 100); `CoreRules` quality check, roll and
      `scaled` (Power, Echo Mana, Ember Damage and Radius, Quake DamageScale and Length), with
      tests
- [x] Crafted Cores roll their quality on the server; the tutorial's Echo Core stays at 100%
- [x] `CoreQuality` player attribute (`InventoryService`), used by `CombatService` (effects)
      and `PowerService` (Power)
- [x] Re-roll the socketed Core at the Forge for 40 Gold (`CraftingRequest("Reroll")`,
      `CraftRules.reroll`), atomic; the Forge screen's re-roll row
- [x] The Core screen shows quality and scaled numbers (best first); `status` shows quality
- [x] Older test checklists (P4-M3, P4-M4, P5-M2) updated for the new text; GDD v0.10.2
      (decision added to §17.8); test checklist in Thai ([tests/P5-M3.md](tests/P5-M3.md))
- [ ] Developer: Studio test with tests/P5-M3.md (after P5-M2)

Known limits:
- Only the socketed Core can be re-rolled; there is no Core picker on the Forge screen.
- A re-roll can come out lower; there is no "keep the old roll" choice (§17.8).

## P5-M2 checklist

- [x] Recipes in `EconomyConfig` (every Core: 9 Magic Stone, 6 Monster Remains, 60 Gold) and
      the pure `Economy/CraftRules` (Core limit, materials, Gold; one result), with tests
- [x] `CraftingService`: the Forge's prompt and `CraftingRequest("Craft", coreType)` with rate
      limit, value checks, distance check, and one non-yielding step that takes the cost and
      grants the Core (the cost is put back if the grant still fails)
- [x] The Forge's anvil in `Overworld/Shops` (generator updated, model regenerated)
- [x] Client: `Hud/ForgePanel`; `ShopController` runs both shop screens (ScreenGui `Shops`)
- [x] SETUP Explorer tree, GDD v0.10.1, test checklist in Thai ([tests/P5-M2.md](tests/P5-M2.md))
- [ ] Developer: Studio test with tests/P5-M2.md (after P5-M1)

Known limits:
- Crafted Cores are the same as the tutorial's until P5-M3 adds quality.
- There is no way to remove or sell a Core yet; the limit is 50.

## P5-M1 checklist

- [x] Profile version 4: `Gold` (0 for new players, migrated from version 3, repaired and
      capped by `normalize`), with tests
- [x] `EconomyConfig` (Gold name and limit, sell prices, Market range) and the pure
      `Economy/SellRules` (one result: materials down, Gold up), with tests
- [x] `CraftingService`: the Market counter's prompt, `CraftingRequest("Sell", material, amount)`
      with rate limit, value checks, distance check, and one non-yielding update; refusals the
      player can fix are sent back (`SellRefused`)
- [x] The Market counter in `Overworld/Shops` (generator updated, model regenerated)
- [x] Client: `ShopController` and `Hud/MarketPanel` (Sell 1 / Sell all, closes when walking
      away, gamepad selection, small screens); Gold in the bag's materials line
- [x] `DevCommands` `status` shows Gold
- [x] SETUP (16 server / 15 client modules, Explorer tree), GDD v0.10.0, test checklist in
      Thai ([tests/P5-M1.md](tests/P5-M1.md))
- [ ] Developer: Studio test with tests/P5-M1.md (after the Phase 4 tests)

Known limits:
- Gold has no use yet: Core crafting at the Forge (P5-M2) spends it.
- The Market buys only the two materials; equipment cannot be sold yet.

## P4-M8 checklist

- [x] Vertical slice acceptance (GDD §16) mapped to milestones and tests
      ([PHASE4_REVIEW.md](PHASE4_REVIEW.md) §2)
- [x] Code review: trust and exactly once, persistence; first-session numbers (EXP, level, Power)
      ([PHASE4_REVIEW.md](PHASE4_REVIEW.md) §4–§6)
- [x] Fix: the Studio-only input debug panel covered part of the two-line quest tracker; it now
      starts below it
- [x] First-session test checklist in Thai ([tests/P4-M8.md](tests/P4-M8.md))
- [ ] Developer: P4-M1 to P4-M7 tests, then tests/P4-M8.md; results go into review §8

## P4-M7 checklist

- [x] `QuestConfig.Main`: A Hunter's First Steps (tutorial, socket the Core), Prove Yourself
      (F Rank trial), Into the Gate (a D Rank Gate); fixed rewards (EXP and materials)
- [x] `Quest/QuestRules` (pure): `advance` (steps in order, met steps stay done, finished quests
      never again), `checkConfig`, `describeReward`
- [x] `QuestService`: checks from the profile on load, run clear (`ClearedGate:<rank>` flag), rank
      change and the `Core` / `TutorialDone` attributes; `QuestDone` flag and reward in one step;
      `SaveSoon`; `Quest` / `QuestStep` attributes; `PlayerStateSync("QuestComplete")`
- [x] `QuestController` tracker under the area name (replaces `WorldController`'s goal line);
      "New goal" and "Quest complete" with the reward
- [x] Test tools: `QuestService:GetState`, `QuestService:ResetQuests`
- [x] 12 new tests (307 in total); GDD v0.9.6; SETUP.md (14 services, 14 controllers); test
      checklist in Thai ([tests/P4-M7.md](tests/P4-M7.md))
- [ ] Developer: Studio test with tests/P4-M7.md

## P4-M6 checklist

- [x] `EnemyConfig.RiftSpitter` (ranged): Bolt is a Shot (the red strip stops at the first wall,
      a bolt flashes along it), Swat up close; shoots only with sight of its target; steps back
      during Recover while the target is within 10 studs
- [x] `EnemyConfig.RiftHound` (fast charger): Charge (line with dash) and Bite; walk speed 15
- [x] `EnemyBrain`: `NeedsSightToAttack` / `TargetVisible`, `RetreatRange` / `shouldRetreat`;
      `EnemyAttacks`: `Shot`, `shotLength`
- [x] `EnemyService`: any non-boss fighter spawns from an `EnemySpawns` marker (warning for
      unknown or boss types); spawn log counts each type
- [x] Outskirts: 2 Spitters and 2 Hounds (`tools/gen_overworld.py`); D Rank Gate: Hall gets a
      Hound, Barracks' back pair are Spitters
- [x] 4 new tests (295 in total); GDD v0.9.5; test checklist in Thai ([tests/P4-M6.md](tests/P4-M6.md))
- [ ] Developer: Studio test with tests/P4-M6.md

## P4-M5 checklist

- [x] F Rank Trial Gate in the Hub (`Overworld/Gates/GateTrialF`, in front of the Hunter
      Association); `RankConfig.Gates.F` (Power 110)
- [x] `DungeonConfig.Dungeons.TrialF`: Entry, Proving Hall (two Grunts), Trial Arena; a hint per
      room; `PromotesTo = "F"`
- [x] `TrialSentinel` boss (three attacks, 500 HP); `LootConfig.Runs.TrialF` (a little loot)
- [x] Clearing promotes each player in the run through `RankService:Promote` (next rank only, so
      once); "Promoted to F Rank!" on the rewards card
- [x] `PlayerDataService:SaveSoon` after a promotion or a once-ever Core (one per 15 s per player)
- [x] `DungeonRules.checkPromotions` (startup warning); goal lines for the trial and a D Gate
- [x] 2 new tests (291 in total); GDD v0.9.4; test checklist in Thai ([tests/P4-M5.md](tests/P4-M5.md))
- [ ] Developer: Studio test with tests/P4-M5.md

## P4-M4 checklist

- [x] `CoreConfig`: three Cores (Echo: dodge restores mana; Ember: Spin Slash burns; Quake: last
      combo hit sends a shockwave), effect numbers, Power 20 each
- [x] `Inventory/CoreRules` (pure): socket checks, socket repair on load, Core Power, Echo once per
      dodge, burn ticks, shockwave damage, config check, display line
- [x] `InventoryRequest` `("SocketCore", coreId)` / `("UnsocketCore")`; `Core` player attribute;
      `MaxCores` in the Inventory sync
- [x] Effects in `CombatService` (`EnemyService.PlayerEvaded` for the Echo Core); burning area and
      shockwave as server parts in `Workspace.Runtime.CoreEffects`; shockwave stops at walls
- [x] Power counts the socketed Core (`PowerRules` `CorePower`, `PowerService` watches `Core`)
- [x] Core screen (`Hud/CorePanel`): `V`, `L3`, or the bag's "Cores" button
- [x] HUD: "Dodged! +15 mana (Echo Core)", burn and shockwave damage numbers; goal "Socket your
      Monster Core" between the tutorial and the F Rank trial
- [x] 9 new tests (289 in total); GDD v0.9.3; test checklist in Thai ([tests/P4-M4.md](tests/P4-M4.md))
- [ ] Developer: Studio test with tests/P4-M4.md

## P4-M3 checklist

- [x] Tutorial Gate in the Hub (`Overworld/Gates/GateTutorial`, rank "Unranked", Power 0)
- [x] `DungeonConfig.Dungeons.Tutorial`: Entry, Sword Practice, Dodge Practice, Whelp's Den, a
      `Hint` per room shown under the run banner (until the boss bar)
- [x] `RiftImp` (long telegraph) and `RiftWhelp` (small boss, three attacks)
- [x] `CoreConfig` (Echo Core); `InventoryService:GrantCore`; Cores in the Inventory sync
- [x] First clear gives the Echo Core once (`LootConfig` `FirstClear`, `Flags.TutorialDone`,
      `RewardRules.firstClearCore`); no per-run loot; rewards card line
- [x] `TutorialDone` player attribute; next goal under the area label and "New goal: …"
- [x] 3 new tests (280 in total); GDD v0.9.2; test checklist in Thai ([tests/P4-M3.md](tests/P4-M3.md))
- [ ] Developer: Studio test with tests/P4-M3.md

## P4-M2 checklist

- [x] Profile version 3: `HunterRank` (Zero), `Cores`, `SocketedCore`; version 2 saves migrated;
      bad values repaired (a socketed Core must be owned); 4 new ProfileSchema tests
- [x] `RankConfig.Hunter` (Zero → … → Absolute Zero) and `RankRules` (pure, 6 tests; 277 in total)
- [x] `RankService`: repairs unknown saved ranks, `HunterRank` player attribute, `Promote` only to
      the next rank, `RankChanged`, `ResetRank` for tests; no remote
- [x] HUD: rank above the status panel, "Promoted to F Rank!"; character screen: rank before
      the level
- [x] Once-ever grants (tutorial Core, P4-M3) will use `Flags`: `Grants` keeps only the newest 100
- [x] SETUP (13 server modules), GDD v0.9.1, test checklist in Thai ([tests/P4-M2.md](tests/P4-M2.md))
- [ ] Developer: Studio test with tests/P4-M2.md

## P4-M1 checklist

- [x] `Workspace.Overworld` graybox (`tools/gen_overworld.py`): path, Hunter Hub, road, Outskirts
      with cliffs, rocks, trees, 6 Grunt markers and a second D Rank Gate; test arena south doorway
- [x] `WorldRules` (pure): which area a position is in, safe areas win where boxes overlap;
      4 unit tests (267 in total)
- [x] `WorldService`: reads `Overworld/Areas`, `HubSpawn` as everyone's `RespawnLocation`,
      `AreaName` / `SafeZone` player attributes 5 times a second, warns about rotated boxes
- [x] No combat in a safe area: `CombatService` refuses BasicAttack / Skill1 (`SafeZone`),
      enemies neither target nor hit players there; the client does not send them
- [x] Enemies spawn from `Overworld/EnemySpawns` too (marker `FacingDegrees`); Gates are built
      from `Overworld/Gates` too
- [x] `WorldController`: area name label (top left), "Entering …" message
- [x] SETUP (12 server / 13 client modules, Explorer tree, spawn note), GDD v0.9.0, test
      checklist in Thai ([tests/P4-M1.md](tests/P4-M1.md))
- [ ] Developer: Studio test with tests/P4-M1.md

## P3c-M4 checklist

- [x] Code review: isolation and trust, cleanup, rewards and difficulty with 0, 1 and 2 bots
      ([PHASE3C_REVIEW.md](PHASE3C_REVIEW.md) §3–§5)
- [x] Fix: a bot going to revive someone could stay stuck on a wall until they bled out; it
      now moves like following (jump, then appear next to them)
- [x] The bots' ray filter is built once per update instead of once per ray
- [x] Cross-cutting test checklist in Thai ([tests/P3c-M4.md](tests/P3c-M4.md))
- [ ] Developer: P3c-M1 to P3c-M3 tests, then tests/P3c-M4.md; results go into review §6

## P3c-M3 checklist

- [x] A solo player with a bot standing is downed instead of failing (`ReviveRules.canBeDowned`)
- [x] Bots revive their player first, then downed bots near the player; never two on one;
      hold 3 s within 4 studs; checked by `ReviveRules` with the bot's own mana (100, +5/s,
      30 a revive), paid only on success; no dodging once holding
- [x] The player revives a downed bot like a teammate (F, 3 s, 30% of their mana)
- [x] Shared `ServerModules/RevivePrompt`: the prompt and the server-measured hold
- [x] Downed bots show their bleed-out time and are out after 20 s ("BotOut")
- [x] Player and every bot down or out = run failed (`CountStanding`, `TeamChanged`)
- [x] A cleared run stands downed bots back up
- [x] Enemy scaling counts each bot as half a player; no Power check or rewards for bots
- [x] Unit tests: 1 ReviveRules, 4 BotBrain (263 in total)
- [x] Thai test checklist [tests/P3c-M3.md](tests/P3c-M3.md)
- [ ] Developer: Studio test after P3c-M2

## P3c-M2 checklist

- [x] `EnemyService` allies: enemies notice, chase and hit bots like players; a bot's hit
      counts for its player's EXP and turns the enemy on the bot
- [x] Bots: 100 HP, down at 0 (stop, fade, ignored); "BotDown" notice; revive in P3c-M3
- [x] Targets near the player and visible to them; an enemy attacking the player first; no
      fighting while the player cannot be followed (no boss damage alone)
- [x] Hits once per second for half of the player's sword damage per second (14 at the start)
- [x] Step out of red areas after 0.25 s with a 75% chance per telegraph
      (`EnemyService:DangerAt`, `EnemyAttacks.sidestep`)
- [x] Enemies whose target is lost turn to another fighter nearby instead of going home
- [x] Unit tests: 6 BotBrain, 2 EnemyAttacks, 2 EnemyBrain (258 in total)
- [x] Thai test checklist [tests/P3c-M2.md](tests/P3c-M2.md)
- [ ] Developer: Studio test after P3c-M1

## P3c-M1 checklist

- [x] `Config/BotConfig`: up to 2 bots, names, colours, follow distances and speeds
- [x] Gate: a second ProximityPrompt **Bots** (G / right trigger, a tap) cycles 0 → 1 → 2 → 0;
      the server keeps the choice (`BotChoice` attribute for display); refused in a party
- [x] `DungeonRules.nextBotChoice` / `botsForRun`: bots only in a one-player run with no party
- [x] `DungeonService.PlayerEnteredRun`, `GetRun(player).Bots`; the run log shows the bots
- [x] `BotService`: server-owned graybox bots next to the player, one loop for all bots,
      removed when the player leaves the run; bots do not collide with players; enemies see
      through them (`EnemyService:SeeThrough`)
- [x] `ServerModules/BotBrain`: stand, walk, run, jump when stuck, move next to the player
      when far or stuck (9 unit tests; 3 new DungeonRules tests; 248 in total)
- [x] Client: Bots prompt and Gate card show the choice; notices for the choice and refusals
- [x] Thai test checklist [tests/P3c-M1.md](tests/P3c-M1.md); SETUP lists 11 server modules
- [ ] Developer: Studio test after Phase 3b

## P3b-M5 checklist

- [x] Code review: isolation between parties and runs, cleanup, rewards for each member
      once ([PHASE3B_REVIEW.md](PHASE3B_REVIEW.md) §3–§5)
- [x] Fix: downing the last player standing failed the run and removed the attacking enemy
      mid-attack; the rest of the attack could still hit a player who had just been sent back
- [x] Cross-cutting test checklist in Thai ([tests/P3b-M5.md](tests/P3b-M5.md))
- [x] Proposed Phase 3c plan (review §9); Phase 3c waits for the Phase 3b tests (GDD §17
      phase gates)
- [ ] Developer: P3b-M1 to P3b-M4 tests, then tests/P3b-M5.md; results go into review §6

## P3b-M4 checklist

- [x] `DungeonConfig.Scaling`: +60% health and +10% damage per extra player; a bot counts
      as 0.5 player (Phase 3c)
- [x] `DungeonRules.enemyScale` (1 new unit test); enemies get it when the run opens
      (`EnemyService:SpawnEnemy(..., strength)`); the log shows the multipliers
- [x] Disconnects (built in P3b-M2): the player leaves the run alone; the last one out ends
      it and its area and enemies are removed at once; nobody rejoins a run
- [x] Test checklist in Thai ([tests/P3b-M4.md](tests/P3b-M4.md))
- [ ] Developer: Studio test with 1, 2 and 3 players

## P3b-M3 checklist

- [x] `DungeonConfig.Revive` (20 s bleed-out, 3 s hold, 6 studs, 30% mana, 30% HP back)
- [x] `ReviveRules` (pure): who can be downed, revive start and finish checks, mana cost,
      everyone down (9 unit tests)
- [x] A lethal enemy hit in an active run with 2+ players downs the player at 1 HP
      (`EnemyService:SetLethalHitHandler`); alone, HP 0 still fails the run
- [x] Downed: cannot move or act (CombatService refuses), enemies ignore them, no exit portal
- [x] Revive prompt on the downed character; the server measures the hold and checks at
      start and end; mana paid only on success
- [x] Bleed-out takes the player out of the run; everyone down fails the run
- [x] A cleared run stands everyone back up
- [x] Client: downed panel with timer, revive prompt shows the mana cost, "Downed" in the
      teammate list
- [x] Test checklist in Thai ([tests/P3b-M3.md](tests/P3b-M3.md))
- [ ] Developer: Studio test with 2–3 players

## P3b-M2 checklist

- [x] Only the party leader opens a Gate (`NotLeader`)
- [x] Members within `DungeonConfig.Gate.PartyGatherDistance` (40 studs) who pass the same
      checks enter the same run (`DungeonRules.splitParty`, 4 new unit tests); the others
      stay behind and are told why; the leader is told how many stayed
- [x] No joining a run in progress
- [x] Death, exit portal or leaving the game takes one player out; the run goes on; the last
      one out ends it with their outcome
- [x] Teammates outside the boss arena are brought in when it seals
- [x] Rewards: every player still in the run when it is cleared, once each (unchanged)
- [x] Test checklist in Thai ([tests/P3b-M2.md](tests/P3b-M2.md))
- [ ] Developer: Studio test with 2–3 players

## P3b-M1 checklist

- [x] `PartyConfig` (4 members, 60 s invites, 3 sent invites at most)
- [x] `PartyRules` (pure): invite, accept and kick checks, member removal with leader
      hand-over (15 unit tests)
- [x] `PartyService`: `PartyRequest` remote (Invite, Accept, Decline, Leave, Kick, Sync),
      validated in order, refusals logged at most once per second per reason
- [x] Party state per player (`Party`) and notices (`PartyNotice`) through `PlayerStateSync`;
      server-set `PartyId` attribute
- [x] Leaving the game leaves the party and drops the player's invites; invites expire
- [x] `PartyService:GetParty(player)` for P3b-M2
- [x] Party window (P / L2 / Party button) with invites, members and other players; red badge
      for invites
- [x] Teammate list with health bars on the left of the screen
- [x] Test checklist in Thai ([tests/P3b-M1.md](tests/P3b-M1.md))
- [ ] Developer: Studio test with 3 players

## P3a-M5 checklist

- [x] Code review: session isolation, cleanup, duplicate and free rewards
      ([PHASE3A_REVIEW.md](PHASE3A_REVIEW.md) §3–§5)
- [x] Fix: a run whose enemies could not all be spawned is cancelled ("OpenFailed") instead
      of being cleared at once (it would have paid a free reward)
- [x] Fix: the 15-minute limit no longer ends a run that is already cleared
- [x] Cross-cutting test checklist in Thai ([tests/P3a-M5.md](tests/P3a-M5.md))
- [x] Proposed Phase 3b plan (review §9)
- [ ] Developer: P3a-M1 to P3a-M4 tests, then tests/P3a-M5.md; results go into review §6

## P3a-M4 checklist

- [x] Decisions (GDD §10, §20.1): rewards only when a run is cleared, rolled per player;
      D Rank 2–4 Magic Stones, 1–3 Monster Remains, 40% chance of a starter item; full bag →
      2 extra Magic Stones; no completion reward for a failed run
- [x] Server-only `ServerScriptService/ServerConfig/LootConfig` (never sent to clients)
- [x] Pure `ServerModules/RewardRules`: rolls, weighted pick, bag-full swap, grant ids
      (`Run:<RunId>`, newest 100 kept), loot config checks, log text
- [x] `ProfileSchema` version 2: `Materials` and `Grants`, migration from version 1, repairs
      and size limits
- [x] `ItemConfig.Materials` (Magic Stone, Monster Remains), `InventoryRules.addMaterials`,
      `InventoryService:GrantMaterials`; materials in the inventory sync
- [x] `DungeonService.RunCleared` signal and `GetRun(player)`; `RewardService` gives each
      player's reward exactly once and sends PlayerStateSync("Rewards")
- [x] Client: Rewards card under the run banner; materials line in the Bag
- [x] Lune tests: RewardRules, the real LootConfig, schema v2, addMaterials (207 tests pass)
- [x] Test checklist in Thai ([tests/P3a-M4.md](tests/P3a-M4.md)); module counts updated
- [ ] Developer: Tests 1–4 and 7 in tests/P3a-M4.md (Test 5 needs the published place,
      Test 6 two players)

Known limits:
- Materials have no use yet: crafting and selling come in Phase 5 (selling: P5-M1).
- No currency yet (GDD §4 step 7); it arrives with selling (Gold, P5-M1).

## P3a-M3 checklist

- [x] `EnemyConfig.HollowWarden` (GDD §8): 700 HP, 150 EXP, 1.8× size, never respawns; three
      attacks with their own shape, range, damage, telegraph and recover times
- [x] Pure `ServerModules/EnemyAttacks`: choose by range and weight without repeating, check
      that the attacks cover 0..AttackRange, circle test, dash length
- [x] `EnemyBrain`: per-attack Telegraph / Recover length (`State.Duration`)
- [x] `EnemyFactory`: scaled graybox body; `EnemyService`: box, circle and line telegraphs,
      Charge dash that stops before walls and doors, `EnemyEngaged` signal on Detect
- [x] `DungeonService`: boss placed in the Boss Arena, arena sealed when it wakes
      (`DungeonBuilder.sealEntrance`), reopened when the run is cleared; boss id and name in
      the run view; notice `BossAwake`
- [x] Client: boss health bar (`DungeonHud.setBoss`) read from the boss model's attributes
- [x] Lune tests: EnemyAttacks, Duration, boss placement wakes it only inside the arena
      (182 tests pass)
- [x] Test checklist in Thai ([tests/P3a-M3.md](tests/P3a-M3.md)); P3a-M1 and P3a-M2 test
      numbers updated (each run now has 7 enemies)
- [ ] Developer: Tests 1–5 in tests/P3a-M3.md (Tests 6–7 need two players)

Known limits:
- The boss has no animations yet (graybox body, colour changes and ground areas only).
- The Charge dash is an instant move along the strip, not a tween.

## P3a-M2 checklist

- [x] Layout `GrayboxD` (GDD §9): Entry, Hall (2 Grunts), Barracks (4 Grunts), Boss Arena
- [x] `DungeonBuilder`: sealed door on the far side of every room with enemies (`openDoor`
      sinks it), exit portal in the last room after clearing (`buildFinalExit`)
- [x] `DungeonRules`: room progress (`newProgress`, `enemyDefeated` clears a room exactly
      once, `currentRoom`, `allCleared`), new outcome `Closed` for cleared runs
- [x] `DungeonService`: enemies mapped to rooms, doors open on the last defeat, run Cleared
      when every room is, then Closed after 60 s; HUD view with room name, number and
      enemies left; notices `DoorOpened`, `RunCleared`
- [x] Client: banner `Hall (2/4) · Enemies left 2 · 14:59`, cleared countdown, messages
- [x] Lune tests: room progress, Closed (172 tests pass)
- [x] Test checklist in Thai ([tests/P3a-M2.md](tests/P3a-M2.md)); P3a-M1 test numbers updated
- [ ] Developer: Tests 1–7 in tests/P3a-M2.md

## P3a-M1 checklist

- [x] Decisions (GDD §5.2, §20.1): same-server runs; graybox areas built in code, one per run;
      Gate and exit are server-checked ProximityPrompts (F / D-pad left), so solo needs no
      `DungeonRequest`; D target 3–5 min with a 15 min limit; full HP and mana on entry
- [x] `RankConfig` (D 100, C 250), `DungeonConfig` (Gate prompts, run limits, first layout),
      pure `Shared.Dungeon.DungeonRules` (entry checks, run states, layout maths, timer)
- [x] `DungeonBuilder`: Gate portal at `TestArena.Gates` markers; run area with rooms,
      corridors and an exit portal
- [x] `DungeonService`: entry checks (rate limit, loaded, not in a run, alive, distance,
      cooldown, Power, free area), run context, streaming before the move, exactly-once end
      (Left, Failed, Disconnected, TimedOut, Cancelled), cleanup of area and enemies
- [x] `EnemyService`: `SpawnEnemy` (no respawn), `DespawnContext`, `CountAlive`; defeated
      dungeon enemies are removed after 2 s
- [x] Client: `DungeonController` + `Hud/DungeonHud` (Gate card with required and own Power,
      run banner with enemies left and time); `HudController:ShowMessage`
- [x] Lune tests: DungeonRules and the real DungeonConfig / RankConfig (166 tests pass)
- [x] Test checklist in Thai ([tests/P3a-M1.md](tests/P3a-M1.md))
- [ ] Developer: Tests 1–8 in tests/P3a-M1.md (Test 9 optional)

Known limits:
- A run is left through an exit portal.
- Solo only: one player per run (parties are Phase 3b).

## P2-M5 checklist

- [x] Decision: Power = 100 + 20 × (level − 1) + 5 × spent points + 5 × Attack + 5 × Defense
      (GDD §6.4); a new character has the D minimum (100)
- [x] `ProgressionConfig.Power` weights; pure `Shared.Progression.PowerRules`
- [x] `PowerService`: recalculates from the server's player attributes when they change,
      sets the `Power` attribute; `GetPower(player)` for Gates later
- [x] HUD shows Power next to the level; the character screen shows it by the title
- [x] Lune tests: PowerRules, including the D minimum for a new character (151 tests pass)
- [x] Test checklist in Thai ([tests/P2-M5.md](tests/P2-M5.md))
- [ ] Developer: Tests 1–6 in tests/P2-M5.md

## P2-M4 checklist

- [x] Decisions (GDD §10): Weapon main stat Attack (added before STR), Armor main stat Defense
      (minimum 1 damage per hit); no item sources until loot in Phase 3a
- [x] `Shared.Config.ItemConfig`: slots, rarities, 60-item bag, four starting items
- [x] `Shared.Inventory.InventoryRules`: add, equip, unequip, repair, totals, damage taken,
      sorting, stat text
- [x] `ProfileSchema`: items need a short Id and Type, unique Ids, at most 200 saved;
      equipment must point to an owned item; removed item types are kept
- [x] `InventoryService`: `GrantItem` and `ClearItems` (server only), `InventoryRequest`
      checks (rate limit, argument count, action, profile, ownership, slot), `PlayerStateSync`
      to the owner, `Attack` / `Defense` player attributes
- [x] Effects: `CombatService` adds Attack to sword hits; `EnemyService` takes Defense off
      enemy hits
- [x] Bag screen: `InventoryController` + `Hud/InventoryPanel`, "Bag" button, `ToggleInventory`
      action (B, D-pad right); `Hud/Windows` keeps one screen open at a time
- [x] Lune tests: InventoryRules, ProfileSchema items (147 tests in total pass)
- [x] Test checklist in Thai ([tests/P2-M4.md](tests/P2-M4.md))
- [ ] Developer: Tests 1–8 in tests/P2-M4.md (gamepad part of Test 6 optional)

Known limits:
- No way to get items in normal play yet (loot is Phase 3a); no selling or dropping items.
- Bonus stats on Rare+ items and the Accessory slot come later (GDD §10, §27).

## P2-M3 checklist

- [x] Decision: AGI shortens the dodge cooldown (GDD §6.2, §20.1)
- [x] `ProgressionConfig.Attributes`: STR +3% sword damage, VIT +5 max HP, AGI −2% dodge
      cooldown (max −25%), INT +3% skill damage per point; `CombatConfig.PlayerHealth`
- [x] `Shared.Progression.AttributeRules`: spend checks, effects, point repair, effect text
- [x] `AttributeRequest` remote; `ProgressionService` checks rate limit, argument count,
      loaded profile, attribute name, amount and points; logs refusals once per second
- [x] Effects on the server: `CombatService` (STR, INT damage; AGI dodge cooldown),
      `ProgressionService` (VIT → `Humanoid.MaxHealth`, also on respawn)
- [x] Saved points are checked against the level when a profile loads
- [x] Character screen: `StatsController` + `Hud/StatsPanel`, "Stats" button with a points
      badge, `ToggleStats` action (C, D-pad down); the mouse is freed while it is open
- [x] HUD: HP bar follows max HP; Dodge cooldown uses AGI
- [x] Lune tests: AttributeRules, `getAttributePoints` (132 tests in total pass)
- [x] Test checklist in Thai ([tests/P2-M3.md](tests/P2-M3.md))
- [ ] Developer: Tests 1–7 in tests/P2-M3.md (gamepad part of Test 6 optional)

Known limits:
- Players cannot take points back yet (GDD §20.2); `ResetAttributes` is a server-only test tool.
- The client is not told why a request was refused (only modified clients or very fast
  clicking get refused); the screen catches up from the server's values within 2 seconds.

## P2-M2 checklist

- [x] `Shared.Config.ProgressionConfig`: max level 10, EXP curve, 3 stat points and +5 max mana per level
- [x] `Shared.Progression.LevelRules`: add EXP (carry-over, several levels at once, cap at 10),
      repair saved values, max mana per level
- [x] `EnemyConfig.ExpReward` (Grunt 40, dummies 0); `EnemyService` remembers who damaged each
      enemy during the current fight and fires `EnemyDefeated` once with those players
- [x] `ProgressionService`: grants EXP exactly once per player per defeat, saves level, EXP and
      stat points in the profile, sets `Level` / `Exp` / `StatPoints` / `MaxMana` attributes,
      refills mana on level-up
- [x] HUD: `Lv` and EXP text, EXP bar, `+EXP` and `Level up!` messages
- [x] Lune tests: LevelRules, `PlayerCombatState.setMaxMana` (116 tests in total pass)
- [x] Test checklist in Thai ([tests/P2-M2.md](tests/P2-M2.md))
- [ ] Developer: Tests 1–7 in tests/P2-M2.md

Known limits:
- A player whose profile is still loading when the enemy dies gets no EXP for that kill
  (a warning is printed). Loading normally takes under a second.
- Stat points are stored but cannot be spent until P2-M3.

## P2-M1 checklist

- [x] Decision: custom `UpdateAsync` session lock instead of ProfileStore (GDD §14.7)
- [x] `ServerModules.ProfileSchema`: profile v1 (level, EXP, stat points, attributes, items,
      equipped, flags, join stats), repairs damaged values, refuses saves from newer versions,
      migration steps for later versions
- [x] `ServerModules.SessionLock`: acquire / commit / release rules inside `UpdateAsync`;
      stale locks (crashed server, 180 s) are taken over
- [x] `ServerModules.ProfileSession`: load with lock retries (about 30 s) and error retries
      with a growing wait; save only while holding the lock
- [x] `ServerModules.MemoryStore`: Studio without DataStore access, and Lune tests
- [x] `PlayerDataService`: join, autosave every 60 s, save on leave, `BindToClose` (25 s),
      per-player save queue, kicks with a clear message when data cannot be used safely;
      UserIds attached to writes; `GetProfile`, `ProfileLoaded`
- [x] Lune tests: ProfileSchema, ProfileSession (106 tests in total pass)
- [x] Test checklist in Thai ([tests/P2-M1.md](tests/P2-M1.md))
- [ ] Developer: Tests 1–4 and 6 in tests/P2-M1.md (Test 5 optional)

Known limits:
- The lock wait (about 30 s) can be shortened later with MessagingService, which can ask
  the old server to save at once. Not needed for the first version.
- Failure cases (DataStore outage, server crash) are covered by unit tests; real outage tests
  belong to Phase 7 (GDD §14.7).

## M0 checklist

- [x] Rojo project (`default.project.json`), verified with `rojo build`
- [x] `rokit.toml` pins Rojo 7.7.1, selene 0.33.0, StyLua 2.6.0
- [x] selene and StyLua config; `.gitignore`; `.gitattributes`
- [x] Phase 1 folder skeleton: `Bootstrap`, `ClientBootstrap`, `Loader`,
      2 service and 6 controller placeholders (more were added in later milestones)
- [x] Beginner setup guide in Thai ([SETUP.md](SETUP.md))
- [x] `CHANGELOG.md` and `TASKS.md`
- [ ] Developer: `rojo serve` syncs into Studio (SETUP Part 2)
- [ ] Developer: Play prints the expected start order (Test 1)
- [ ] Developer: change and revert with Git (Test 2)
- [ ] Developer: `selene src` and `stylua --check src` pass with the Roblox std (Test 3)

## M2 checklist

- [x] `InputConfig`: action list, keyboard/mouse, controller, touch layout
- [x] `InputController`: one `Trigger()` for every input path; `BindAction()` for owners;
      `ActionTriggered` signal; unknown or doubly bound keys stop the game with a clear error
- [x] `TouchControlsController`: 5 round buttons, shown only for touch, scaled on small screens
- [x] `HudController`: "not available yet" message; Studio-only input debug panel
- [x] `Shared.Util.Signal` and `Shared.Util.ActionBindings` with Lune unit tests (13 tests pass)
- [x] Test checklist in Thai ([tests/M2.md](tests/M2.md)); bindings recorded in GDD §7.7
- [ ] Developer: Tests 1–6 in tests/M2.md (Test 4 needs a controller; Tests 7–8 optional)

Assumptions to confirm in the M2 test:
- Roblox's jump button size and position are taken from the PlayerModule
  code (70 px on small screens, 120 px otherwise). If Roblox changed it,
  the touch buttons may overlap it; positions are in `InputConfig.Touch`.
- `UserInputService.PreferredInput` reports `Touch` in Studio's Device
  Emulator, so the touch buttons appear there.

## M3 checklist

- [x] `Shared.Net.Remotes`: one list of remotes; the server creates `ReplicatedStorage.Remotes`
- [x] `Shared.Util.Validate`, `Shared.Combat.ComboRules`, `CombatConfig`, `EnemyConfig`
- [x] `ServerModules`: `RateLimiter`, `CombatantRegistry`, `TargetValidator`, `HitQuery`
- [x] `CombatService`: checks every `CombatAction` (rate limit, argument count, types, NaN,
      action whitelist, alive, combo cadence, target exists / alive / same context / in range),
      finds hits on the server, logs rejections at most once per second per reason
- [x] `EnemyService`: training dummies from spawn markers, server-owned health bar,
      defeat exactly once, reset after 3 s; one dummy in another context for the exploit test
- [x] `CombatController`: owns BasicAttack, input buffer, swing preview, feedback signals
- [x] HUD: damage numbers only for server-confirmed hits; combat line in the debug panel
- [x] Lune unit tests: Validate, ComboRules, RateLimiter (36 tests in total pass)
- [x] Test checklist in Thai with 15 exploit tests ([tests/M3.md](tests/M3.md))
- [ ] Developer: Tests 1–7 in tests/M3.md (Tests 8–9 optional)

Known limits (by design for Phase 1, review in M8):
- The server trusts the character's position and facing, which Roblox
  replicates from the player's device. A cheater who teleports their
  character could still reach targets; movement checks are a later
  hardening task.
- No sword animations yet: code support is ready (M8), the animations
  are uploaded under the Group by the developer (ANIMATIONS.md).

## M4 checklist

- [x] `Shared.Combat.TargetSelection`: best target (cone, range, line of sight), next target
      to the right with wrap-around, release rules (gone, defeated, too far, hidden 1.5 s)
- [x] `TargetLockController`: owns LockTarget and CycleTarget; character faces the target;
      only enemies in the player's context; released on respawn
- [x] `CombatController` sends the locked target's id when within aim range; the server
      re-checks it on every attack (M3)
- [x] HUD: red outline and marker on the target; messages for no target / target lost
- [x] Lune tests: TargetSelection (48 tests in total pass)
- [x] Test checklist in Thai ([tests/M4.md](tests/M4.md))
- [ ] Developer: Tests 1–9 in tests/M4.md (Test 8 needs a controller)

## M5 checklist

- [x] `ServerModules.EnemyBrain`: 7-state machine (Idle, Detect, Chase, Telegraph, Recover,
      Return, Defeated), pure and unit-tested; defeat and attack happen exactly once
- [x] `ServerModules.EnemyFactory`: graybox dummy and Grunt models (Humanoid, welded parts),
      health display, "!" alert
- [x] `EnemyService`: Grunt from the red spawn marker; central AI loop at 10 updates per second;
      server network ownership; line-of-sight detection; telegraph area on the ground; damage to
      players in the area (same context); leash, return home with heal, stuck timeout; respawn
- [x] `EnemyConfig.Grunt` values; AI state shown under the name in Studio only
- [x] Lune tests: EnemyBrain (62 tests in total pass)
- [x] Test checklist in Thai ([tests/M5.md](tests/M5.md))
- [ ] Developer: Tests 1–11 in tests/M5.md

Known limits (Phase 1):
- No pathfinding: the grunt walks straight at its target and can get stuck behind crates
  (it still gives up when the player leaves, and is moved home if stuck while returning).
- No grunt animations: the graybox grunt has no R15 joints. Player animations: see M8.

## M6 checklist

- [x] `CombatConfig`: `Mana` (100, +5 per second), `Dodge` (1 s cooldown, 0.3 s i-frames plus
      up to 0.15 s for ping, 12-stud dash), `Skill1` Spin Slash (30 mana, 6 s cooldown,
      radius 10, damage 25)
- [x] `ServerModules.PlayerCombatState`: dodge i-frames and server-owned mana (player attributes)
- [x] `CombatService`: Dodge (UnexpectedTarget, OnCooldown; opens i-frames; ends the combo) and
      Skill1 (UnexpectedTarget, OnCooldown, NotEnoughMana; hits everything in the radius, same
      context); cooldown end times shared as `DodgeReadyAt` / `Skill1ReadyAt` attributes in
      server time; mana regeneration
- [x] `EnemyService`: an enemy hit during i-frames does no damage and tells the player ("Dodged!")
- [x] `CombatController`: client dash (LinearVelocity, horizontal only), spin ring visual,
      instant "not ready" / "not enough mana" feedback; a refused request clears its cooldown
      guess within 1 s
- [x] `Hud.StatusBars`: HP bar, mana bar, Dodge and Skill cooldown slots (bottom centre, smaller
      on small screens); Roblox's own health bar is hidden
- [x] Lune tests: PlayerCombatState (69 tests in total pass)
- [x] Test checklist in Thai with 5 exploit tests ([tests/M6.md](tests/M6.md))
- [x] Earlier test checklists (M1–M5) updated so they can be run on the latest code
- [ ] Developer: Tests 1–10 in tests/M6.md (Test 8 needs a controller)

Known limits (Phase 1):
- The dash is client movement, like all character movement in Roblox. The server only owns the
  i-frames and the cooldown: a modified client can send Dodge without dashing, but it still gets
  at most 0.3–0.45 s of i-frames per second (the same as a normal player who dodges on cooldown).
- With one skill, regeneration (30 mana per 6 s cooldown) equals the cost, so mana only runs out
  in the test. Balance comes with more skills (GDD §7.2).
- Mana and cooldowns are not saved and do not reset on respawn (no saving until Phase 2).

## M7 checklist

- [x] Players have a server-set `ContextId` attribute (`TestArena` on join), read through
      `PlayerCombatState.getContext`; `CombatService`, `EnemyService` and
      `TargetLockController` use it instead of the fixed `TestArena`
- [x] Target lock is released when the player's context changes
- [x] Code review for more than one player: rate limits, mana, cooldowns and i-frames are per
      player; enemy health, state, telegraph and defeat are server-owned and replicate to all;
      a player who leaves is dropped as a target and their state is cleared
- [x] Lune tests: getContext (71 tests in total pass)
- [x] Test checklist in Thai ([tests/M7.md](tests/M7.md)): same enemy state on every client,
      defeat exactly once, per-player limits, context separation and its exploit tests,
      a player leaving mid-fight
- [ ] Developer: Tests 1–7 in tests/M7.md (Test 8 optional, needs a stronger computer)

Known limits (Phase 1):
- Players cannot see each other's attacks (no animations yet; swing and spin visuals are
  local). Animations played on the player's own character replicate to others by Roblox,
  so this is solved with animations (GDD §21).
- A grunt keeps its first target; there is no threat / aggro switching yet.

## M8 checklist (in progress)

- [x] Review draft ([PHASE1_REVIEW.md](PHASE1_REVIEW.md))
- [x] Decision: the experience is owned by a Roblox Group (GDD §20.1); SETUP §1.5 updated
- [x] Animation support: `Shared.Config.AnimationConfig` (ids, 0 = none yet) and
      `AnimationController` (plays on the player's own character, so other players see it);
      `CombatController` plays Attack1–3, Dodge and SpinSlash; Lune test for the config
      (75 tests in total pass); guide in Thai ([ANIMATIONS.md](ANIMATIONS.md))
- [ ] Developer: create the Group and publish `VOIDRA Dev` under it (SETUP §1.5)
- [ ] Developer: make and upload the 5 animations, paste the ids, test (ANIMATIONS.md)
- [ ] Developer: M0–M7 test results → Claude finishes the review and the Phase 2 plan

## Testing order

The developer asked Claude to keep building while away, so several
milestones may wait for testing at once. Test them **in order** (M0, M1,
M2, …): each milestone's checklist assumes the earlier ones pass. Report
the first failure and stop there.

Test everything on the **latest code** (just Pull): there is no need to
check out old commits. Module numbers in Output (such as `Init 9/11`) grow
as milestones add modules: SETUP Test 1 has the current list. Where later milestones changed what an earlier
checklist sees (for example, buttons that now work, or the HP bar that
moved to the bottom centre in M6), the earlier checklist says so.

## Blocked

None.

## Notes from Claude's checks

- `rojo build` output matches GDD §14.2 for every Phase 1 path.
- `stylua --check src` passes.
- selene passes in Claude's sandbox with a stand-in std, because the
  Roblox API host is blocked there. The full Roblox std check is the
  developer's Test 3.
- From M1 on, selene runs with a real Roblox std generated from the
  current API dump (Roblox 0.750), and every Roblox API member used is
  checked against the full API dump (exists, not deprecated).
- Luau type checking and runtime behaviour can only be checked in Studio.
