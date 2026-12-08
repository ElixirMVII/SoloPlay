# Phase 1 Review (M8) — DRAFT

Status: **draft prepared by Claude before the developer's Studio tests.**
It becomes final after the test results for M0–M7 are in (GDD §17.2, M8).
Sections marked _(developer)_ are filled in from those results.

> สำหรับผู้พัฒนา: ยังไม่ต้องแก้ไฟล์นี้ ทดสอบ M0–M7 ตามลำดับแล้วส่งผลให้ Claude
> Claude จะเติมส่วน _(developer)_ และจัดลำดับงาน Phase 2 ใหม่ตามผลทดสอบ

## 1. Phase 1 acceptance checklist (GDD §17.2)

| Item | Covered by | Result |
|---|---|---|
| Rojo + Git workflow works for the developer | SETUP.md Tests 1–4 | ⏳ |
| Third-person movement and camera are usable on PC and mobile | M1 | ⏳ |
| Input actions are separated from combat implementation | M2 (code: `InputController` → `BindAction` owners) | ⏳ |
| Soft target lock, cycle, and release work | M4 | ⏳ |
| 3-hit sword combo and dash dodge work | M3, M6 Test 2 | ⏳ |
| Spin Slash consumes server-owned mana and respects cooldown | M6 Tests 4–6 | ⏳ |
| Server validates all actions and calculates damage | M3 Test 6, M6 Test 6, M7 Test 6 | ⏳ |
| One enemy can fight and be defeated | M5 | ⏳ |
| Two or more clients see consistent enemy state | M7 Tests 2–4 | ⏳ |
| Malformed and spammed requests cause no damage and no server errors | M3 Test 6, M6 Test 6, M7 Test 5 | ⏳ |

## 2. What Claude verified without Studio

Checked on every milestone commit:

- `rojo build` succeeds and matches the GDD §14.2 paths.
- `stylua --check src tests` passes.
- selene passes with a Roblox std generated from the current API dump (0 errors, 0 warnings).
- 71 Lune unit tests pass (pure logic: Signal, ActionBindings, Validate, ComboRules,
  RateLimiter, TargetSelection, EnemyBrain, PlayerCombatState).
- Every Roblox API member used exists in the full API dump and is not deprecated.
- No secrets in the repository (search before each commit; GDD §1.2 rule 12).

Not verifiable without Studio: Luau type checking in Studio, runtime behaviour, physics
(dash, enemy movement), UI layout on real screens, combat feel, multi-client replication.

## 3. Observations from testing _(developer)_

- Bugs:
- Performance (frame rate, 3-window test):
- Input feel (PC / mobile / controller):
- Combat feel (combo timing, dodge, Spin Slash, Grunt telegraph):

## 4. Architecture as built in Phase 1

- **Start-up:** one bootstrap per side; `Shared.Util.Loader` runs `Init()` (no yields) for
  every module, then `Start()`. A module only uses modules started before it.
- **Remotes:** two `RemoteEvent`s, declared in `Shared.Net.Remotes` and created by the server:
  `CombatAction` (client → server, `(actionName, targetId?)`) and `CombatFeedback`
  (server → client: `AttackResult`, `Rejected`, `Evaded`).
- **Validation order** in `CombatService`: rate limit → argument count → action whitelist →
  target id type → alive → per-action rules. Rejections deal no damage and are logged at most
  once per second per player and reason.
- **Server-owned state shown to clients through attributes:** enemy `Health`, `MaxHealth`,
  `ContextId`, `AIState`; player `Mana`, `MaxMana`, `DodgeReadyAt`, `Skill1ReadyAt`,
  `ContextId`. Clients may change their own copies; the server never reads them back.
- **Context scoping (GDD §14.5):** every enemy and player has a `ContextId`; attacks,
  enemy perception and enemy hits only work within one context.
- **Enemies:** pure state machine (`EnemyBrain`) driven by one central 10 Hz loop;
  server network ownership; models built in code (`EnemyFactory`).
- **Pure logic is separated from Roblox code** so it can be unit-tested with Lune
  (`ComboRules`, `TargetSelection`, `EnemyBrain`, `RateLimiter`, `Validate`).

## 5. Known limits and hardening candidates (proposed priority)

| Priority | Item | Why / when |
|---|---|---|
| Done | ~~Experience owner~~ | Decided: a Roblox Group (GDD §20.1). Setup steps in SETUP.md §1.5 |
| High | Animations for attack, dodge, Spin Slash | Players cannot see each other's attacks (M7). Code is ready (`AnimationController`); the developer uploads the animations under the Group ([ANIMATIONS.md](ANIMATIONS.md)) |
| High | Movement sanity check | The server trusts the client's character position (M3 known limit). GDD schedules it for Phase 5; a cheap speed check on combat requests could come earlier |
| Medium | Enemy pathfinding | The Grunt walks straight and can get stuck (M5); needed for dungeon layouts in Phase 3a |
| Medium | Threat / aggro switching | A Grunt keeps its first target (M7); matters for parties in Phase 3b |
| Low | Split `CombatService` per action | It grows with each skill; worth it when class skills arrive (Phase 6) |
| Low | Mana balance | With one skill, regeneration equals the cost (M6); revisit with more skills |

## 6. Proposed Phase 2 plan (to confirm after the Phase 1 results)

Phase 2 goal (GDD §17.1): profile schema + session lock, EXP and levels 1–10, attributes,
inventory and equipment basics, server-side Power. Proposed milestones, each with a Thai test
checklist like Phase 1:

| # | Milestone | Notes |
|---|---|---|
| P2-M0 | Decisions and setup | Group already decided; a separate development experience for DataStore tests (GDD §14.7); "Enable Studio Access to API Services" only in the development experience; choose ProfileStore (open source, review the code and pin a version before use) or a custom `UpdateAsync` lock |
| P2-M1 | `PlayerDataService` | Schema v1 with `Version` and defaults; load, session lock, autosave, save on leave and on `BindToClose`; retries; failure tests |
| P2-M2 | EXP and levels 1–10 | `ProgressionService`; EXP for defeating an enemy granted exactly once to each player who contributed; max mana scales with level (GDD §6.2) |
| P2-M3 | Attributes | STR, AGI, VIT, INT (GDD §6.2); stat points per level; server-side effects; AGI choice decided here (GDD §20.2) |
| P2-M4 | Inventory and equipment basics | `InventoryService` and the `InventoryRequest` remote (equip / unequip), validated like `CombatAction` |
| P2-M5 | Server-side Power | `PowerService`; formula and weights decided here (GDD §20.2); HUD display |
| P2-M6 | Phase 2 review | Data-loss and duplication tests, multi-server session-lock test |

Security rules that become important in Phase 2:

- Never commit Roblox cookies, Open Cloud API keys, or webhook URLs; the repository is public.
- DataStore tests run in the development experience only, never against real player data.
- Every new remote goes through `Validate` and `RateLimiter`, with an action whitelist.
