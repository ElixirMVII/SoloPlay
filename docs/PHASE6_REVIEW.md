# Phase 6 Review (P6-M10): Classes, Levels to 20 and C Rank — DRAFT

Status: **draft prepared by Claude before the developer's Studio tests.**
It becomes final after the test results for P6-M1 to P6-M9 and the cross-cutting checks in
[tests/P6-M10.md](tests/P6-M10.md) (GDD §17.9 P6-M10: "Class unlock and switch exactly once and
safe; C balance numbers; review draft"). Sections marked _(developer)_ are filled in from those
results.

Phase 6 was built at the developer's request while the Phase 1–5 tests wait (GDD §17.9), with
the recommended option at every decision. Every name and number is a placeholder to tune in
playtests.

> สำหรับผู้พัฒนา: ลำดับการทดสอบยังเหมือนเดิม Phase 1 → 2 → 3a → 3b → 3c → 4 → 5 → P6-M1 → … → P6-M9
> แล้วค่อยทำ tests/P6-M10.md (เล่นวงจรของ Phase 6 ตั้งแต่ Class Trial จนคราฟต์ Bastion Core) ส่งผลให้ Claude
> แล้ว Claude จะเติมส่วน _(developer)_ และแก้ปัญหาที่เจอตามลำดับนั้น
> **เรื่องสำคัญที่สุด:** การบันทึกข้อมูล (P2-M1) ยังไม่เคยเทสใน Studio แต่ profile ขึ้นเป็นเวอร์ชัน 6 แล้ว

## 1. Phase 6 deliverables (GDD §17.9)

| Milestone | Done when | Test | Result |
|---|---|---|---|
| P6-M1 Class framework and the Trainer | `ClassConfig` (Hunter, Duelist); profile v6; the Trainer in the Hub: switch to an unlocked class, reset attribute points, safe zone only; the class on the HUD | tests/P6-M1.md | ⏳ |
| P6-M2 Levels 11–20 | Level cap 20 with the EXP curve; Power, mana and the character screen handle it | tests/P6-M2.md | ⏳ |
| P6-M3 Duelist: Riposte | A dodge that avoids a hit opens a 1.5 s window; the next sword hit deals +50%; shown on the HUD | tests/P6-M3.md | ⏳ |
| P6-M4 Skill 2 and Lunge | A Skill 2 slot (R, right trigger, phone button); Lunge checked and dealt on the server; the movement check allows the dash | tests/P6-M4.md | ⏳ |
| P6-M5 Class trial and main quest 4 | The Class Trial Gate; the first clear unlocks the Duelist exactly once; quest 4 points to it | tests/P6-M5.md | ⏳ |
| P6-M6 Two C enemies | Shield Brute (guard from the front) and Rift Caster (circles under the target), in the test arena | tests/P6-M6.md | ⏳ |
| P6-M7 C Rank dungeon | `GrayboxC` with 3 of 4 random rooms, its Gate in the Outskirts, minimum Power 350 | tests/P6-M7.md | ⏳ |
| P6-M8 C boss | The Rift Tyrant with a second phase at half health | tests/P6-M8.md | ⏳ |
| P6-M9 C loot and main quest 5 | Rift Crystal, Rare items with a bonus stat, the Bastion Core; quest 5 | tests/P6-M9.md | ⏳ |
| P6-M10 Review | This document; class unlock and switch checks; C balance numbers | tests/P6-M10.md | ⏳ |

## 2. What Claude verified without Studio

Checked on every milestone commit:

- `rojo build` succeeds; paths match GDD §14.2.
- `stylua --check src tests` passes; selene passes with the Roblox std (0 errors, 0 warnings).
- 448 Lune unit tests pass (372 at the end of Phase 5). Phase 6 added: ClassRules (rows,
  changes, unlock, repair, config check), ProfileSchema v5 → v6, the level 11–20 curve,
  RiposteRules, LungeRules (dash and hit lengths with walls), GuardRules (front angle, guard
  break), BossPhases, DungeonRules for `GrayboxC` and the C Power need, QuestRules quests 4
  and 5 (`LevelAtLeast`), CoreRules for the Bastion Core, the skill shield in
  PlayerCombatState, Rare item stats in InventoryRules and C-only loot in RewardRules.
- Every Roblox API member used exists in the API dump.
- No secrets or personal details in the repository (search before each commit).

Not verifiable without Studio: how Riposte, Lunge and the guard feel, whether the C enemies'
telegraphs read well, the boss's second phase, the shield on the HUD, the screens on a phone,
real server load with C runs, DataStore saves.

## 3. Code review: trust, exactly once and safe

Phase 6 adds one remote, `ClassRequest` (`SetClass`, `ResetAttributes`). Skill 2 uses the
existing `CombatAction` remote. Everything else is decided on the server from its own data.

| Transaction or path | Guard | Where |
|---|---|---|
| Change class | Rate limited (burst 4, 1 a second); action name and value count checked; a short text value; profile loaded; `MovementService:CheckNow` (a teleported character is pulled back first); **alive (new in this review)**; within `ClassConfig.TrainerRange` of the Trainer; in the Hub's safe zone; `ClassRules.checkChange` (known, unlocked, not the current class); then the class changes in one step that does not yield | `ClassService.setClass` |
| Reset attribute points | The same request and Trainer checks; at least one spent point; `ProgressionService:ResetAttributes` moves every point back in one step | `ClassService.resetAttributes` |
| Unlock the Duelist (exactly once) | Only the server's Class Trial clear reaches it (no remote). The run's grant id is recorded first, so a run pays once; the trial flag is set only when `UnlockClass` says Unlocked or Already, in the same step that does not yield, then saved soon. A second clear finds the flag and does nothing | `RewardService.GrantRunRewards`, `ClassService:UnlockClass` |
| Class on load | `ClassRules.repair`: an unknown or locked class goes back to the Hunter (logged); the Hunter is always unlocked | `ClassService.onProfileLoaded` |
| Riposte | The window opens only from the server's evaded-hit event and only for a class with the passive; its bonus is applied on the server; the client's `RiposteUntil` attribute is display only | `CombatService` |
| Lunge | Class check, cooldown and mana on the server; a target id is checked like a sword target (context, range); the dash and the hit line are cut short by the first wall (server raycast); the movement check gets only that dash's distance with slack | `CombatService.lunge`, `MovementService:AllowDash` |
| Shield Brute guard | The side a sword hit comes from is judged on the server from the attacker's server position; only a Riposte hit breaks the guard | `EnemyService.ApplyDamage`, `GuardRules` |
| C Gate entry | Minimum Power from the server's `PowerService`; the Gate range uses `CheckNow` like every Gate (P5-M9) | `DungeonService` |
| Boss second phase | Entered once, on the server, from the boss's own health; the `BossPhase` attribute is display only | `EnemyService`, `BossPhases` |
| Bastion Core shield | Given by the server after a skill it accepted; kept in a server table; enemy hits use it in the one place where enemies damage players; the `SkillShield` attribute is display only and never read back | `CombatService.giveSkillShield`, `PlayerCombatState`, `EnemyService.performAttack` |
| Quests 4 and 5 | Checked on the server from profile facts and flags; each reward is given once with its `QuestDone` flag (Phase 4 rules) | `QuestService` |
| Test tools (`DevOpenRun`, `ResetClasses`, `ResetClassTrial`, `GrantItem`, `GrantMaterials`) | Studio only: `DevCommands` exists only in Studio; no remote reaches them | `DevService` |

Remaining risks:
- Class change and respec are free and can be repeated as often as the rate limit allows.
  That is the developer's decision while there is one class; revisit if classes cost
  something later.
- Range checks still trust the character position within the movement allowance (about 36
  studs, P5-M6). The Trainer range is small and the safe zone check uses the server's area,
  so a cheat cannot change class from a dungeon or the Outskirts.
- The skill shield clears on time even without a hit (`clearShieldIfOver` after the shield's
  time), and a newer shield is never cleared by an older one's timer (unit test).

## 4. Code review: persistence

- Profile version 6 (P6-M1) adds `Class` (default `Hunter`) and `UnlockedClasses`
  (`{ Hunter = true }`), migrated from version 5; damaged values are repaired on load (tests in
  `tests/ProfileSchema.spec.luau`). P6-M2 to P6-M9 change no saved format: the Rare items and
  the Bastion Core are new type keys in the existing item and Core lists, and Rift Crystal is a
  new material key.
- Once-ever events (the Duelist unlock, quest 4 and 5 rewards) use profile `Flags` and
  `SaveSoon`, set together with what they give in one step that does not yield.
- **Risk:** the save itself (P2-M1, session lock, DataStore) has still not been tested in
  Studio, while the schema is at version 6. Test 4 of tests/P6-M10.md checks that the class,
  the unlock, Rare items, Rift Crystal and the Bastion Core survive a rejoin; P2-M1 should be
  tested first.

## 5. C balance numbers (first guesses, to tune in playtests)

From `DungeonConfig`, `EnemyConfig`, `LootConfig`, `EconomyConfig` and `ProgressionConfig`
(solo, no bots; averages over the random rooms and groups):

| | D Rank run | C Rank run |
|---|---|---|
| Rooms | 2 of 3 + boss | 3 of 4 + boss |
| EXP from enemies | about 366 (boss 150) | about 850 (boss 320) |
| Magic Stone / Monster Remains / Rift Crystal | 3 / 2 / 0 | 5.5 / 4 / 1.5 |
| Gold if all sold | about 31 | about 97 |
| Item chance | 40% (starter items) | 50% (one in four of them Rare) |
| Target length | 3–5 minutes | 5–8 minutes (§29) |

What this means:
- **Entering C.** Power = 100 + 20 × (level − 1) + 5 × spent points + 5 × (Attack + Defense) +
  Core Power. With every point spent, the starter Common gear (2 + 2) and a 100% Core (20), a
  player reaches **350 at level 7**; without gear, at level 8. GDD §17.9 planned "about level 8
  with a Core", so gear lets players in about one level earlier, just before the Class Trial
  (level 8). Kept for now; if testers go into C before the trial and struggle, raise the C
  minimum to about 380.
- **Levels.** Level 10 → 20 needs 24,500 EXP: about 29 C runs (about 3 hours at 6 minutes a
  run), or about 22 runs from level 14. Quest 5 adds 600.
- **Bastion Core.** 12 Magic Stone, 8 Monster Remains, 4 Rift Crystal, 120 Gold: about **4 C
  runs** (3 for the materials, about 1 more sold for the Gold). Quest 5's reward (6 Magic
  Stone, 3 Rift Crystal) makes the first one about 2–3 runs. The D Cores cost about 5 D runs
  (Phase 5 review), so C is the faster way to Cores as well.
- **Rare items.** 50% × 25% = one Rare in about 8 C runs; a particular one (Rift Edge or Rift
  Mail) about 16. A full Rare set gives Attack 9 and Defense 9 (Power +90, against +80 for
  the Uncommon pair): small, so it is a goal, not a gate.
- **Shield.** 20 points for 4 s on each skill: Spin Slash every 6 s (30 mana) covers about one
  C hit (Shield Brute 20–22, Rift Caster 18, Rift Tyrant 24–32) out of every few seconds.
  Questions for playtests: is it noticed? Does it make Spin Slash spam the best play?
- Questions for playtests: are C runs 5–8 minutes? Is the Rift Tyrant's second phase fair at
  level 8–10? Is one Rare in 8 runs too slow to feel?

## 6. Load test _(developer)_

C runs have more enemies per room (3–4) and a boss with circles under the target. If time
allows, repeat tests/P5-M7.md with some players in `GrayboxC` (`DevOpenRun(p, "GrayboxC", 2)`)
and copy the numbers here.

## 7. Fixed or decided in this review

- **Class change while dead (fixed).** The `ClassService` header said a player must be alive
  to use the Trainer, but the code did not check it: a character that had just died at the
  Trainer (it stays there until it respawns) could still change class or reset points. It was
  harmless (the Hub is a safe zone), but now the Trainer refuses a dead character
  (`NotAlive`, logged, not shown).
- **Decided: the Shield Brute and Rift Caster stay in the test arena for now** (the question
  left open in P6-M7). They are the easiest way to run tests/P6-M6.md (the guard, Riposte
  breaking it, the circles) without a C run. The test arena is a test area; before the public
  release, Phase 7 decides whether the test arena ships at all (added to §10). They still never
  appear in the Outskirts.
- Everything else in §3 changes the profile in one step that does not yield, and every client
  value is checked; nothing else needed a code change.

## 8. Observations from testing _(developer)_

- Bugs:
- Trainer (class change, respec; anything confusing):
- Duelist (Riposte timing, Lunge distance, the R button and the phone button):
- C enemies (the guard and flanking, the circles):
- C dungeon and boss (length of a run, phase 2 fair?):
- C loot (Rift Crystal, Rare items, the Bastion Core and its shield):
- Quests 4 and 5 (clear what to do next?):
- Saves (class, unlocked classes, Rare items, Rift Crystal, Bastion Core after a rejoin):

## 9. Architecture added in Phase 6

- **Classes:** `ClassService` (the Trainer prompt, `ClassRequest`) with pure
  `Progression/ClassRules` and `ClassConfig`; client `ClassController` and `TrainerPanel`;
  profile version 6.
- **Combat:** Riposte (`RiposteRules`), Skill 2 and Lunge (`LungeRules`) in `CombatService`;
  the Skill 2 input, phone button and HUD slot; `MovementService:AllowDash`.
- **Enemies:** the guard (`GuardRules`, `EnemyFactory.addShield`, `HitInfo` from the sword and
  bots), circles placed at the target (`AtTarget`), the boss's second phase (`BossPhases`).
- **Dungeons:** `GrayboxC` and its Gate (`tools/gen_overworld.py`); the C Power need in
  `RankConfig`.
- **Loot:** Rare items with a bonus stat (`ItemConfig`, `InventoryRules.describe`), Rift
  Crystal, the Bastion Core and the skill shield (`CoreRules.skillShield`,
  `PlayerCombatState` shield).
- **Quests:** step kind `LevelAtLeast`; quests 4 and 5.

Server order (18): PlayerDataService, WorldService, MovementService, EnemyService,
ProgressionService, RankService, InventoryService, PowerService, CombatService, PartyService,
DungeonService, BotService, ReviveService, ClassService, RewardService, QuestService,
CraftingService, DevService.
Client order (16): the 15 of Phase 5, then ClassController.

## 10. Known limits and hardening candidates (proposed priority)

| # | Item | Why | Proposed when |
|---|---|---|---|
| 1 | Persistence untested | Profile v6 on paper; P2-M1 not yet run in Studio | Before any more profile changes |
| 2 | Movement checks are horizontal only | Flying and walking through walls are not caught | Phase 7 anti-exploit audit (P7-M2) |
| 3 | The test arena ships with C enemies | Decided in §7 for testing; new players can walk in | Phase 7: keep, close or remove the test arena before release |
| 4 | Bots keep the Hunter kit | They do not flank the Shield Brute or use Lunge | After playtests, if bots feel weak in C |
| 5 | No shield or phase change effects | Only the HUD number, the colour and the message show them | Phase 7 art and animation (P7-M5) |
| 6 | One class | The roster grows one class at a time after playtests (§6.3) | After Phase 7, by the developer's choice |
| 7 | Numbers are first guesses | C Power need, EXP curve, loot, Bastion cost, shield size (see §5) | After playtests |

## 11. Next phase

Phase 7 (GDD §17.10: hardening, polish and the public release) is outlined only; its details
depend on what the Phase 1–6 Studio tests and the first playtest find. It starts after the
Phase 6 tests pass (GDD §17 "Phase gates"), unless the developer asks to keep building. The
order of the Studio tests stays: Phase 1 → 2 → 3a → 3b → 3c → 4 → 5 → 6; bugs found are fixed
in that order.
