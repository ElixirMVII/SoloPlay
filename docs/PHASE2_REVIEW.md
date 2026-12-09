# Phase 2 Review (P2-M6) — DRAFT

Status: **draft prepared by Claude before the developer's Studio tests.**
It becomes final after the test results for P2-M1 to P2-M5 and the data tests in
[tests/P2-M6.md](tests/P2-M6.md) (GDD §17.3: "Data-loss and duplication tests pass in the
development experience"). Sections marked _(developer)_ are filled in from those results.

> สำหรับผู้พัฒนา: ทดสอบ Phase 1 ให้ผ่านก่อน (PHASE1_REVIEW.md) แล้วทำ P2-M1 → P2-M5 ตามลำดับ
> ส่วน tests/P2-M6.md ต้องใช้เกม VOIDRA Dev ที่ publish ใต้ Group แล้ว (SETUP §1.5)
> ส่งผลให้ Claude แล้ว Claude จะเติมส่วน _(developer)_ และวางแผน Phase 3a ตามผลทดสอบ

## 1. Phase 2 deliverables (GDD §17.1, §17.3)

| Milestone | Done when | Test | Result |
|---|---|---|---|
| P2-M1 Player data | Data survives rejoining; lock and failure cases pass unit tests; a second server cannot open a profile in use | tests/P2-M1.md | ⏳ |
| P2-M2 EXP and levels | EXP once per player who damaged the enemy; level-up feedback; saved | tests/P2-M2.md | ⏳ |
| P2-M3 Attributes | Points spent through a validated remote; STR, VIT, INT (and AGI) effects on the server | tests/P2-M3.md | ⏳ |
| P2-M4 Equipment | Items owned and equipped only through validated server requests; equipment changes stats; saved | tests/P2-M4.md | ⏳ |
| P2-M5 Power | From level, attributes and equipment; shown in the HUD; new character ≥ D minimum | tests/P2-M5.md | ⏳ |
| P2-M6 Review | Data-loss and duplication tests pass in the development experience | tests/P2-M6.md | ⏳ |

## 2. What Claude verified without Studio

Checked on every milestone commit:

- `rojo build` succeeds; paths match GDD §14.2.
- `stylua --check src tests` passes; selene passes with the Roblox std (0 errors, 0 warnings).
- 151 Lune unit tests pass. Phase 2 added: ProfileSchema, ProfileSession (session lock,
  retries, failures), LevelRules, AttributeRules, InventoryRules, PowerRules.
- Every Roblox API member used exists in the API dump and is not deprecated.
- No secrets in the repository (search before each commit).

Not verifiable without Studio: real DataStore behaviour (budgets, throttling, two servers),
runtime errors, UI layout on real screens, gamepad UI selection.

## 3. Observations from testing _(developer)_

- Bugs:
- Data (lost or duplicated progress, slow loads, kicks):
- Balance (EXP speed, attribute values, item values, Power numbers):
- UI (Stats / Bag buttons on phones, readability):

## 4. Architecture added in Phase 2

- **Data:** `PlayerDataService` owns the profile (`ProfileSchema` v1). Custom `UpdateAsync`
  session lock (`SessionLock`, `ProfileSession`), autosave every 60 s, save on leave and on
  close. Other services change the live profile table; nothing is trusted from the client.
- **Server truth as player attributes:** `Level`, `Exp`, `StatPoints`, `STR`, `VIT`, `AGI`,
  `INT`, `Attack`, `Defense`, `Power`, plus `Mana` / `MaxMana` and cooldowns from Phase 1.
  Services read the server's copies (`PlayerCombatState.getAttributePoints`); a client that
  changes its own copy changes nothing.
- **Requests:** `AttributeRequest` and `InventoryRequest` follow the `CombatAction` pattern:
  rate limit → argument count → whitelist → profile loaded → pure rules → apply → log
  refusals at most once per second per reason.
- **Owner-only data:** `PlayerStateSync` sends the item list to its owner only.
- **Pure rules in `Shared`:** `LevelRules`, `AttributeRules`, `InventoryRules`, `PowerRules`
  (used by the server to decide and by the client only to display).
- **Client screens:** `StatsController` / `InventoryController` draw with `Hud/*Panel`
  modules; `Hud/Windows` keeps one screen open; buttons go through `InputController`.

Server order: PlayerDataService, EnemyService, ProgressionService, InventoryService,
PowerService, CombatService. Client order adds StatsController and InventoryController
after HudController.

## 5. Known limits and hardening candidates (proposed priority)

| # | Item | Why | Proposed when |
|---|---|---|---|
| 1 | Item sources | Items only come from a server command; loot is needed for the dungeon loop | Phase 3a (RewardService) |
| 2 | Exactly-once rewards | EXP is granted from `EnemyDefeated` in memory; dungeon rewards need a stored grant id so a retry or rejoin cannot pay twice | Phase 3a |
| 3 | Lock wait on fast server hops | A player who rejoins another server quickly may wait up to ~30 s for the lock | After P2-M6 results; MessagingService "please save now" if it happens often |
| 4 | EXP while the profile is loading | A kill in the first second after joining gives no EXP | Low; revisit if testers notice |
| 5 | Attribute reset (respec) | Players cannot take points back | Phase 4–6 with class respec (GDD §20.2) |
| 6 | Balance values | EXP curve, attribute percentages, item stats and Power weights are first guesses | Tune after playtests |
| 7 | Gamepad menus | Opening with the D-pad and selecting the first button is untested | After a controller test |

## 6. Proposed Phase 3a plan (to confirm after the Phase 2 results)

> Update (GDD v0.6.0): the developer asked to keep building with the recommended options,
> so Phase 3a has started with this plan. Status is in [TASKS.md](TASKS.md); decisions are in
> GDD §5.2, §17.4 and §20.1.

Phase 3a (GDD §17.1): D Rank Gate with a Power check, fixed-layout solo run, boss,
exactly-once rewards, saved material drops. Proposed milestones, each with a Thai test
checklist:

| # | Milestone | Main pieces |
|---|---|---|
| P3a-M1 | Gate and dungeon session | `RankConfig` (D 100), `DungeonService` creates a session with its own `ContextId`, Power check on entry, teleport in and out within the same server, cleanup when the session ends |
| P3a-M2 | Fixed graybox layout | A few rooms in a fixed order, enemy groups per room, doors that open when a room is cleared |
| P3a-M3 | Boss | One D Rank boss with telegraphed attacks; HP 0 = run failed (solo, GDD §20.1) |
| P3a-M4 | Rewards | `RewardService`: per-player rolls from server-only `LootConfig`, stored grant ids (exactly once), items through `InventoryService:GrantItem`, materials saved |
| P3a-M5 | Review | Session isolation, cleanup, duplicate-reward tests |

Decisions needed before P3a: dungeon length (GDD §29 proposes 3–5 min for D), what the
first boss does, and the first drop table.
