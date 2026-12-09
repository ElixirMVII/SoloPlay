# Phase 5 Review (P5-M9): Depth and Multiplayer Polish — DRAFT

Status: **draft prepared by Claude before the developer's Studio tests.**
It becomes final after the test results for P5-M1 to P5-M7 and the cross-cutting checks in
[tests/P5-M9.md](tests/P5-M9.md) (GDD §17.8 P5-M9: "Exactly-once and atomic checks for every
transaction; economy numbers from playtests"). Sections marked _(developer)_ are filled in
from those results.

Phase 5 was built at the developer's request while the Phase 1–4 tests wait (GDD §17.8), with
the recommended option at every decision. Every name and number is a placeholder to tune in
playtests.

> สำหรับผู้พัฒนา: ลำดับการทดสอบยังเหมือนเดิม Phase 1 → 2 → 3a → 3b → 3c → 4 → P5-M1 → … → P5-M7
> แล้วค่อยทำ tests/P5-M9.md (เล่นวงจรเศรษฐกิจตั้งแต่ลงดันเจียนจนคราฟต์ Core) ส่งผลให้ Claude
> แล้ว Claude จะเติมส่วน _(developer)_ และแก้ปัญหาที่เจอตามลำดับนั้น
> **เรื่องสำคัญที่สุด:** การบันทึกข้อมูล (P2-M1) ยังไม่เคยเทสใน Studio แต่ profile ขึ้นเป็นเวอร์ชัน 5 แล้ว

## 1. Phase 5 deliverables (GDD §17.8)

| Milestone | Done when | Test | Result |
|---|---|---|---|
| P5-M1 Gold and selling | Profile v4 with Gold; the Market sells materials atomically, rate-limited | tests/P5-M1.md | ⏳ |
| P5-M2 Core crafting | Recipes in config; crafting takes materials and Gold and grants the Core in one step; a Forge screen | tests/P5-M2.md | ⏳ |
| P5-M3 Random Core values | Profile v5: crafted Cores roll a quality (90–110%); effects and Power scale; re-roll for Gold | tests/P5-M3.md | ⏳ |
| P5-M4 Random rooms | D runs pick 2 of 3 middle rooms and an enemy group per room on the server; the boss last | tests/P5-M4.md | ⏳ |
| P5-M5 Special dungeon | Frenzy (10% per D Gate every 5 minutes): faster enemies, +50% materials, shown at the Gate and in the run | tests/P5-M5.md | ⏳ |
| P5-M6 Movement checks | Impossible moves pulled back and logged; dodge, falls and server teleports never flagged | tests/P5-M6.md | ⏳ |
| P5-M7 Load test tools | DevCommands `stats`, `DungeonService:DevOpenRun`, a 12-player checklist | tests/P5-M7.md | ⏳ |
| P5-M8 Daily quests | **Skipped for now** (GDD §17.8 v0.10.7): no playtest has shown the loop is fun yet | — | ⏭️ |
| P5-M9 Review | This document; exactly-once and atomic checks; economy numbers | tests/P5-M9.md | ⏳ |

## 2. What Claude verified without Studio

Checked on every milestone commit:

- `rojo build` succeeds; paths match GDD §14.2.
- `stylua --check src tests` passes; selene passes with the Roblox std (0 errors, 0 warnings).
- 372 Lune unit tests pass (307 at the end of Phase 4). Phase 5 added: SellRules (prices,
  amounts, Gold limit, config check), CraftRules (recipes, Core limit, costs, re-roll, config
  check), CoreRules quality (rolls, scaling, repairs), ProfileSchema v3 → v4 → v5 migrations,
  DungeonRules (room order and groups, layout check, special rule roll, capped enemy speed,
  rule text, special config check), RewardRules.withBonus, MovementRules (allowance, grace,
  dodge grant, on-demand check, config check) and DevRules (server stats lines, warnings, repeat interval).
- Every Roblox API member used exists in the API dump.
- No secrets or personal details in the repository (search before each commit).

Not verifiable without Studio: how selling and crafting feel, the Market and Forge screens on
a phone, whether Frenzy is noticeable, whether the movement check ever flags normal play on a
laggy phone, real server load, DataStore saves.

## 3. Code review: trust, exactly once and atomic

Phase 5 adds one remote, `CraftingRequest` (`Sell`, `Craft`, `Reroll`); the shop screens open
through the existing `PlayerStateSync`. Everything else is decided on the server from its own
data.

| Transaction or path | Guard | Where |
|---|---|---|
| Sell materials | Rate limited (burst 6, 3 a second); action name, value count and types checked (a whole amount from 1 to 9999); the player must stand within 16 studs of the Market counter; `SellRules.sell` (for sale, enough owned, Gold limit) builds new tables; materials and Gold are assigned together with no yield in between | `CraftingService.sell` |
| Craft a Core | Same request checks, near the Forge; `CraftRules.craft` (known recipe, under 50 Cores, enough materials and Gold); cost and Core in one step with no yield; if `GrantCore` still refuses, the cost is put back before anything else runs | `CraftingService.craft` |
| Re-roll the socketed Core | Near the Forge; a usable socketed Core; enough Gold; Gold and the new quality set together; the quality is rolled on the server (90–110) | `CraftingService.reroll` |
| Run rewards with the Frenzy bonus | The grant id (from the run id) is recorded in the same non-yielding step as the reward, so a run pays once; the rule comes from the server's session (`GetRunRule`), read while the run still exists; the bonus applies to rolled materials only | `RewardService.GrantRunRewards` |
| Gate special rule and room layout | Rolled on the server (Gate timer, per-run layout); clients only see the result in attributes and the run view; leaving and entering again cannot re-roll Frenzy | `DungeonService` |
| Shop range and Gate range use the character's position, which the client moves | `MovementService` pulls back impossible horizontal moves; since this review, a sale, a craft, a re-roll and a Gate entry first run `MovementService:CheckNow`, so a character teleported there between two regular checks is pulled back before the range check; server teleports use `MovementService:Teleport` | `MovementService`, `CraftingService.isNear`, `DungeonService.entryFacts` |
| Test tools (`SetFixedLayouts`, `SetGateRule`, `DevOpenRun`, `stats`) | Studio only: `DevCommands` exists only in Studio and each Dungeon switch checks `RunService:IsStudio()` again; no remote reaches them | `DevService`, `DungeonService` |
| Client-side screens (Market, Forge, Gate card rule line) | Display only: prices, costs and greyed-out buttons come from the same rules, but the server decides | `ShopController`, `ForgePanel`, `DungeonController` |

Remaining risks:
- A sale cannot be undone. Each Market row shows the price and has "Sell 1" and "Sell all";
  "Sell all" has no confirm step. If testers sell materials they meant to craft with, add one.
- The range checks still trust the character position within the movement allowance (about
  36 studs at walk speed 16, GDD §17.8). The shop ranges are 16 studs, so a cheat can sell
  from a little further away, never from across the map.
- Gold has two sinks (crafting, re-rolls) and one source (selling). Nothing else uses Gold
  yet, so prices only matter once more sinks exist.

## 4. Code review: persistence

- Profile version 4 (P5-M1) adds `Gold` (starts at 0); version 5 (P5-M3) adds `Quality` to each
  owned Core (old Cores get the base quality). Older saves are migrated one version at a time
  and damaged values are repaired on load (tests in `tests/ProfileSchema.spec.luau`).
- Selling, crafting and re-rolling are not once-ever, so they use the normal autosave: if a
  server stops before saving, the cost and what it bought go back together. Once-ever events
  still use profile `Flags` and `SaveSoon` (Phase 4).
- **Risk:** the save itself (P2-M1, session lock, DataStore) has not been tested in Studio yet,
  while the schema has moved from version 2 to 5 on paper. Test 2 of tests/P5-M9.md checks
  that Gold, materials and Core qualities survive a rejoin; P2-M1 should be tested first.

## 5. Economy numbers (first guesses, to tune in playtests)

Materials come only from runs (the Tutorial Gate gives nothing per run). Averages from
`LootConfig` and `EconomyConfig`:

| Source or cost | Magic Stone | Monster Remains | Gold if all sold |
|---|---|---|---|
| D Rank run (2–4, 1–3) | 3 | 2 | 31 |
| D Rank run with Frenzy (+50%, rounded half up) | about 4.7 | about 3.3 | about 50 |
| F Rank trial run (1–2, 0–2) | 1.5 | 1 | 15.5 |
| Sell price (each) | 5 Gold | 8 Gold | — |
| Craft any Core | 9 | 6 | + 60 Gold |
| Re-roll the socketed Core | — | — | 40 Gold |

What this means:
- One crafted Core costs about **5 D runs**: 3 runs for the materials and about 2 more runs'
  materials sold for the 60 Gold. A re-roll costs a little more than one D run sold.
- A quality from 90 to 110 changes a Core's effect and its Power (20 at 100%) by up to ±10%.
  Re-rolling for 110 is a long chase, which is fine as an optional Gold sink.
- Questions for playtests: is 5 runs per Core too slow for a first Ember or Quake Core? Do
  players sell everything (so they cannot craft) because Gold shows first? Is Frenzy's bonus
  felt?

## 6. Load test _(developer)_

From tests/P5-M7.md (copy the results table here): the most players Studio allowed, heartbeat
FPS and the worst frame with every player in a run with bots, instances before and after the
runs. The server size stays 12 (GDD §20.2) until these numbers and a real playtest come in.

## 7. Fixed in this review

- **Teleport-then-request window (fixed).** The movement check ran only every 0.25 s, so a
  cheat could teleport next to the Market or Forge (or a Gate), send its request before the
  next check, and only then be pulled back: the sale or craft went through from anywhere on
  the map. Now `CraftingService` (sell, craft, re-roll) and `DungeonService` (Gate entry, for
  the leader and each party member) call the new `MovementService:CheckNow(player)` first; a
  teleported character is pulled back and refused as too far. Pure rule
  `MovementRules.isAccepted`, with 2 new tests.
- Every Phase 5 transaction checked above changes the profile in one step that does not yield,
  and every client value is checked; nothing else needed a code change.
- Docs: the DevCommands guide now says that `status` and `fresh` (not every command) take an
  optional player name.

## 8. Observations from testing _(developer)_

- Bugs:
- Market and Forge (clear prices and costs, mistakes when selling):
- Core quality and re-rolls (understood? worth the Gold?):
- Random rooms and Frenzy (runs feel different? Frenzy noticed?):
- Movement checks (any pull back in normal play, especially on a phone):
- Load test (numbers in §6):
- Saves (Gold, materials, Cores with quality after a rejoin):

## 9. Architecture added in Phase 5

- **Economy:** `CraftingService` (Market and Forge prompts, `CraftingRequest`) with pure
  `Economy/SellRules`, `Economy/CraftRules` and `EconomyConfig`; Core quality in
  `Inventory/CoreRules` and `CoreConfig`; client `ShopController`, `MarketPanel`, `ForgePanel`.
- **Profile:** versions 4 (Gold) and 5 (Core quality) in `ProfileSchema`.
- **Dungeons:** room order, enemy groups and special rules in `DungeonRules` and
  `DungeonConfig`; `EnemyScale.Speed` in `EnemyService`; the material bonus in `RewardRules`.
- **Anti-exploit:** `MovementService` with server-only `ServerConfig/MovementConfig` and pure
  `ServerModules/MovementRules`.
- **Tools:** DevCommands `stats` (`DevRules`), `DungeonService:SetFixedLayouts`, `SetGateRule`,
  `DevOpenRun`.

Server order (17): PlayerDataService, WorldService, MovementService, EnemyService,
ProgressionService, RankService, InventoryService, PowerService, CombatService, PartyService,
DungeonService, BotService, ReviveService, RewardService, QuestService, CraftingService,
DevService.
Client order (15): the 14 of Phase 4, then ShopController.

## 10. Known limits and hardening candidates (proposed priority)

| # | Item | Why | Proposed when |
|---|---|---|---|
| 1 | Persistence untested | Profile v5 on paper; P2-M1 not yet run in Studio | Before any more profile changes |
| 2 | Movement checks are horizontal only | Flying and walking through walls are not caught | Phase 7 anti-exploit audit |
| 3 | No sell confirmation | A sale cannot be undone | If testers sell by mistake |
| 4 | One special rule | Frenzy only; more rules after playtests | Phase 6 or later |
| 5 | Load numbers come from one computer | Studio runs every client locally | A real playtest with friends |
| 6 | Daily quests skipped | Waiting for proof that the loop is fun | After the first playtest |
| 7 | Numbers are first guesses | Prices, recipe costs, re-roll cost, Frenzy chance (see §5) | After playtests |

## 11. Next phase

Phase 6 (GDD §17.1: the first unlockable class, a class skill, the C Rank dungeon) starts after
the Phase 5 tests pass (GDD §17 "Phase gates"), unless the developer asks to keep building.
Its milestones are not planned yet. The order of the Studio tests stays: Phase 1 → 2 → 3a → 3b
→ 3c → 4 → 5; bugs found are fixed in that order.
