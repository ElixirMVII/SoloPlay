# Phase 3a Review (P3a-M5) — DRAFT

Status: **draft prepared by Claude before the developer's Studio tests.**
It becomes final after the test results for P3a-M1 to P3a-M4 and the cross-cutting checks
in [tests/P3a-M5.md](tests/P3a-M5.md) (GDD §17.4: "Session isolation, cleanup and
duplicate-reward checks"). Sections marked _(developer)_ are filled in from those results.

> สำหรับผู้พัฒนา: ลำดับการทดสอบคือ Phase 1 → Phase 2 (PHASE2_REVIEW.md) → P3a-M1 → M2 → M3 → M4
> แล้วค่อยทำ tests/P3a-M5.md ส่งผลให้ Claude แล้ว Claude จะเติมส่วน _(developer)_
> และแก้ปัญหาที่เจอก่อนต่อยอด Phase 3b

## 1. Phase 3a deliverables (GDD §17.1, §17.4)

| Milestone | Done when | Test | Result |
|---|---|---|---|
| P3a-M1 Gate and session | Enough Power → own run in its own context and area; Left / Failed / Disconnected / TimedOut end it exactly once and remove its area and enemies | tests/P3a-M1.md | ⏳ |
| P3a-M2 Fixed layout | Rooms in order, enemies per room, doors open when a room is cleared | tests/P3a-M2.md | ⏳ |
| P3a-M3 Boss | Hollow Warden with three telegraphed attacks; defeat clears the run; solo HP 0 = failed | tests/P3a-M3.md | ⏳ |
| P3a-M4 Rewards | Per-player rolls from server-only LootConfig, exactly once with stored grant ids; materials saved | tests/P3a-M4.md | ⏳ |
| P3a-M5 Review | Isolation, cleanup and duplicate-reward checks pass | tests/P3a-M5.md | ⏳ |

## 2. What Claude verified without Studio

Checked on every milestone commit:

- `rojo build` succeeds; paths match GDD §14.2.
- `stylua --check src tests` passes; selene passes with the Roblox std (0 errors, 0 warnings).
- 207 Lune unit tests pass. Phase 3a added: DungeonRules (entry checks, run states, room
  progress, layout maths, the real DungeonConfig and RankConfig, boss placement),
  EnemyAttacks, RewardRules (and the real LootConfig), ProfileSchema v2, addMaterials.
- Every Roblox API member used exists in the API dump and is not deprecated (data types such
  as `Random` and `RaycastResult` are not in the dump; they were checked by selene's std).
- No secrets in the repository (search before each commit).

Not verifiable without Studio: streaming (`RequestStreamAroundAsync`) timing, ProximityPrompt
feel on phones and gamepads, the boss's movement and dash on real geometry, UI layout on
real screens, real DataStore saves of the version 2 profile.

## 3. Code review: session isolation

Every way something could reach across runs, and what stops it:

| Path | Guard | Where |
|---|---|---|
| A player hits an enemy of another run (or the arena) | Target must share the attacker's `ContextId` | `TargetValidator`, `CombatService` |
| An enemy notices or hits a player of another run | Enemies only see players with their own `ContextId`; area hits filter by context | `EnemyService` (`playersInBox`, `playersInCircle`) |
| Target lock picks an enemy of another run | Client only lists enemies with its own `ContextId` (display only; the server checks again) | `TargetLockController` |
| A player uses another run's exit portal | `sessionOf[player] ~= session` → refused (`NotInThisRun`) | `DungeonService.onExitTriggered` |
| A player enters a second run | `InRun` refusal | `DungeonRules.checkEntry` |
| A boss's wake or defeat changes another run | Events are looked up by the enemy's `ContextId`; state must be `Active` | `onEnemyEngaged`, `onEnemyDefeated` |
| Rewards reach a player who is not in the run | Only players in `session.Players`, still in the game, with the run's `ContextId` | `clearRun` → `RunCleared` |
| Runs overlap in space | One area per slot, 800 studs apart; a slot is reused only after its area is removed | `DungeonRules.freeSlot`, `removeArea` |

Remaining risk: a client that teleports its own character (a movement exploit) can stand
inside another run's area. It still cannot hit, be hit by or use anything there (context
and membership checks), but it can watch. Movement sanity checks are a Phase 7 item (§21).

## 4. Code review: cleanup

- A run ends exactly once: every ending goes through `endRun`, which only acts when
  `DungeonRules.nextState` allows the outcome. It disconnects the run's connections, resets
  each player's context, moves living players to the Gate, despawns the run's enemies
  (`EnemyService:DespawnContext`) and removes the area (after 6 s for a failed run, so the
  respawn camera does not watch it vanish).
- Delayed work checks the state first: the time limit, the cleared close, the failed
  cleanup and the streaming wait in `moveIn` all do nothing for a run that already ended.
- `EnemyService`'s AI loop works on a copy of the list and skips removed enemies, so a run
  ending mid-update is safe.
- Players leaving: `PlayerRemoving` ends their run as `Disconnected`; per-player tables
  (`sessionOf`, rate limiters, log throttles) are cleared.

**Fixed in this review:** a run cleared just before the 15-minute limit was ended as
`TimedOut` ("Time is up") instead of closing normally; the time limit now skips cleared runs.

## 5. Code review: duplicate and free rewards

- No remote can ask for a reward; rewards come only from `DungeonService.RunCleared`, which
  fires once per run (`Active → Cleared` happens once).
- The grant id `Run:<RunId>` (a GUID per run) is stored in the profile in the same table and
  the same step as the reward (nothing in between yields), so a crash before the next save
  loses both together, never one of them. A grant id already present gives nothing
  (`AlreadyGranted`, tested in tests/P3a-M4.md Test 3).
- The session lock (P2-M1) keeps the profile on one server at a time, so two servers cannot
  both pay the same run.
- A run that ends before it is cleared pays nothing.

**Fixed in this review:** if any enemy of the layout could not be spawned (a config mistake),
the run used to be cleared as soon as the player entered — which, since P3a-M4, would have
paid a reward for nothing. Such a run is now cancelled with "The Gate could not open"
(tests/P3a-M5.md Test 3). The Lune tests also check that every configured enemy type exists.

## 6. Observations from testing _(developer)_

- Bugs:
- Isolation / cleanup (anything left behind, anything crossing between runs):
- Rewards (missing, doubled, not saved):
- Balance (run length, boss difficulty, telegraph timing, reward amounts):
- UI (Gate card, run banner, boss bar, Rewards card on phones):

## 7. Architecture added in Phase 3a

- **Runs:** `DungeonService` owns sessions (`Starting → Active → Cleared → Ended`, pure rules
  in `Shared/Dungeon/DungeonRules`). A run's id is its `ContextId`; its `RunId` GUID names its
  reward. Areas are built in code by `ServerModules/DungeonBuilder` (rooms, corridors, doors,
  portals) at `Workspace.Runtime.DungeonSessions`.
- **Gates and exits** are server-checked `ProximityPrompt`s (no new remote for solo runs).
- **Enemies in runs:** `EnemyService:SpawnEnemy` (no respawn), `DespawnContext`,
  `CountAlive`, signals `EnemyDefeated` and `EnemyEngaged`. The boss uses the same brain with
  per-attack shapes and timings (`ServerModules/EnemyAttacks`).
- **Rewards:** `RewardService` + `ServerModules/RewardRules` + server-only
  `ServerConfig/LootConfig`; materials and grant ids in profile version 2.
- **Client:** `DungeonController` + `Hud/DungeonHud` (Gate card, run banner, boss bar,
  Rewards card); materials in the Bag.

Server order: PlayerDataService, EnemyService, ProgressionService, InventoryService,
PowerService, CombatService, DungeonService, RewardService. Client order ends with
InventoryController, DungeonController.

## 8. Known limits and hardening candidates (proposed priority)

| # | Item | Why | Proposed when |
|---|---|---|---|
| 1 | Solo only | One player per run; parties, downed and revive are Phase 3b | Phase 3b |
| 2 | Boss has no animations | Colour changes and ground areas only; the Charge dash is an instant move | With real models (art pass) |
| 3 | Grunts walk straight at targets | No pathfinding; rooms are open boxes so it is fine for now | When layouts get obstacles |
| 4 | Materials have no use | Crafting and selling arrive in Phase 5 | Phase 5 |
| 5 | Areas built in code | Replace with `ServerStorage` templates when real art exists | Art pass |
| 6 | Watching another run | A movement exploit can stand in another run's area (cannot interact) | Phase 7 movement checks |
| 7 | Balance values | Run length, boss numbers and loot amounts are first guesses | After playtests |

## 9. Proposed Phase 3b plan (GDD §12, §9.1, §17.1)

Phase 3b: same-server party, downed/revive with mana cost, enemy scaling, disconnect
handling, session isolation. Proposed milestones, each with a Thai test checklist:

| # | Milestone | Main pieces |
|---|---|---|
| P3b-M1 | Parties | `PartyService` + `PartyRequest` remote: create, invite (same server), accept, leave, kick (leader); 1–4 members; party list in the HUD |
| P3b-M2 | Party runs | The leader's Gate press takes every member who is near the Gate and passes the Power check; `DungeonRequest` only if a confirm step is needed; no joining in progress |
| P3b-M3 | Downed and revive | `ReviveService`: HP 0 in a party → Downed (20 s bleed-out); a teammate holds a revive prompt (3 s, 6 studs, 30% of max mana); all down = failed |
| P3b-M4 | Scaling and disconnects | Enemy health/damage scale with party size (`DungeonConfig`); a member who leaves is removed and the run continues; an empty run is cleaned up |
| P3b-M5 | Review | Two to four player tests: isolation between parties, rewards for each member exactly once |
