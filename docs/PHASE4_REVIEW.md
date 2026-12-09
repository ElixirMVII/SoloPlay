# Phase 4 Review (P4-M8): Vertical Slice — DRAFT

Status: **draft prepared by Claude before the developer's Studio tests.**
It becomes final after the test results for P4-M1 to P4-M7 and the cross-cutting checks in
[tests/P4-M8.md](tests/P4-M8.md) (GDD §17.7 P4-M8: "Vertical slice acceptance criteria
(§16)"). Sections marked _(developer)_ are filled in from those results.

Phase 4 was built at the developer's request while the Phase 3 tests wait (GDD §17.7), with
the recommended option at every decision. Every name of a place, enemy, boss, Core or quest
is a placeholder until the story is written (GDD §20.2).

> สำหรับผู้พัฒนา: ลำดับการทดสอบคือ Phase 1 → 2 → 3a → 3b → 3c → P4-M1 → … → P4-M7 แล้วค่อยทำ
> tests/P4-M8.md (เล่นเซสชันแรกตั้งแต่ต้นจนจบ) ส่งผลให้ Claude แล้ว Claude จะเติมส่วน _(developer)_
> และแก้ปัญหาที่เจอตามลำดับนั้น

## 1. Phase 4 deliverables (GDD §17.7)

| Milestone | Done when | Test | Result |
|---|---|---|---|
| P4-M1 Overworld graybox | A safe Hub where players spawn and one combat area (the Outskirts) with respawning enemies and the D Rank Gate; the area's name on the HUD | tests/P4-M1.md | ⏳ |
| P4-M2 Hunter rank, profile v3 | Hunter rank (starts at Zero), one-time flags, owned and socketed Cores, migrated from v2; rank on the HUD | tests/P4-M2.md | ⏳ |
| P4-M3 Tutorial Gate, first Core | An easy unranked Gate in the Hub that teaches attack and dodge; the first Core given exactly once | tests/P4-M3.md | ⏳ |
| P4-M4 Core socketing | Three Cores; socket / unsocket through `InventoryRequest`; the Echo Core works; Power counts the Core; a Core screen | tests/P4-M4.md | ⏳ |
| P4-M5 F Rank trial | A trial Gate in the Hub with a trial boss; the first clear promotes Zero to F exactly once | tests/P4-M5.md | ⏳ |
| P4-M6 Three enemy types | A ranged enemy and a fast charger in the Outskirts and the D dungeon | tests/P4-M6.md | ⏳ |
| P4-M7 Main quests 1–3 | Three main quests checked on the server, each reward once, a quest tracker | tests/P4-M7.md | ⏳ |
| P4-M8 Review | Vertical slice acceptance (§16) | tests/P4-M8.md | ⏳ |

## 2. Vertical slice acceptance (GDD §16)

| # | A test group should be able to… | Built in | Checked by |
|---|---|---|---|
| 1 | Join and spawn in the overworld | P4-M1 (`WorldService`, Hub spawn) | P4-M1, P4-M8 Test 1 |
| 2 | Explore the first region without major performance or collision issues, on PC and mobile | P4-M1 graybox | P4-M8 Tests 1 and 7 _(developer)_ |
| 3 | Engage an enemy with third-person Hybrid Combat | Phase 1; P4-M6 enemies | M4–M6, P4-M6 |
| 4 | Soft target lock, switch, release | Phase 1 (`TargetLockController`) | M4 |
| 5 | Dodge with i-frames, Spin Slash (mana and cooldown on the server) | Phase 1 | M6 |
| 6 | Defeat an enemy with server-validated damage | Phase 1 (`CombatService`) | M3, M5 |
| 7 | Enter a dungeon and complete its objective and boss | Phase 3a; P4-M3 / P4-M5 Gates | P3a-M2, P3a-M3, P4-M8 Test 2 |
| 8 | Receive a valid reward once | P3a-M4 grant ids; P4 flags (Core, promotion, quests) | P3a-M4, P4-M8 Test 4 |
| 9 | Play with 2–4 players and revive a teammate (mana cost) | Phase 3b | P3b-M3, P3b-M5 |
| 10 | Leave and rejoin without losing progress | P2-M1 session lock; P4-M5 `SaveSoon` | P2-M1, P4-M8 Test 5 |
| 11 | Solo run with bots; a bot revives under the mana rule; no rewards for bots | Phase 3c | P3c-M3, P3c-M4 |
| 12 | Refused at a Gate when a member's Power is low, naming who | P3b-M2 | P3b-M2 |
| 13 | Finish the tutorial, get the first Core exactly once, socket it | P4-M3, P4-M4 | P4-M3, P4-M4, P4-M8 Test 2 |
| 14 | Clear the F Rank trial and be promoted exactly once | P4-M5 | P4-M5, P4-M8 Test 3 |

Content list of §16: test arena ✓; graybox D dungeon through a Gate with a Power check ✓; one
overworld region with a safe Hub and an encounter area ✓; Tutorial Gate and a first Core that
can be socketed ✓; F Rank trial and promotion ✓; three regular enemy types ✓ (Grunt, Rift
Spitter, Rift Hound); one dungeon boss and one trial boss ✓ (Hollow Warden, Trial Sentinel; the
tutorial's Rift Whelp is extra); one-handed sword, 3-hit combo, dodge, Spin Slash, soft lock ✓;
PC and mobile controls ✓; EXP, levels and Power ✓; small inventory, equipment and material
drops ✓; persistence with session locking ✓; parties up to four with revive ✓; up to two bots
✓; 1–3 quests ✓ (§17.1 Phase 4).

## 3. What Claude verified without Studio

Checked on every milestone commit:

- `rojo build` succeeds; paths match GDD §14.2.
- `stylua --check src tests` passes; selene passes with the Roblox std (0 errors, 0 warnings).
- 307 Lune unit tests pass. Phase 4 added: WorldRules, RankRules, profile v2 → v3
  migration, first-clear Core rules, CoreRules (socket checks, repairs, effect maths, config
  check), PowerRules with a Core, DungeonRules (hints, promotions, three enemy types in the D
  Gate), EnemyBrain (sight to attack, retreat), EnemyAttacks (shot length) and QuestRules
  (progress in order, steps that stay done, each quest once, config check).
- Every Roblox API member used exists in the API dump.
- No secrets or personal details in the repository (search before each commit).

Not verifiable without Studio: how the region feels to walk around, collisions with the
graybox, the feel of the new enemies, the HUD layout on a phone, DataStore saves.

## 4. Code review: trust and exactly once

Phase 4 adds one client request (`InventoryRequest` `SocketCore` / `UnsocketCore`) and no
new remote. Everything else is decided on the server from its own data.

| Path | Guard | Where |
|---|---|---|
| A client claims the tutorial is done, or asks for a Core | No remote gives Cores; the first-clear Core and `Flags.TutorialDone` are set together, once, when the server sees the run cleared | `RewardService.GrantRunRewards`, `RewardRules.firstClearCore` |
| Socketing a Core the player does not own, an unknown type, junk values, spam | Rate limited; argument count and text checked; `CoreRules.checkSocket` (owned, known type, not already socketed); every refusal logged at most once a second per reason | `InventoryService.onInventoryRequest` |
| Core effects | Worked out on the server from the server's `Core` attribute and the server's own hit results: Echo pays once per dodge, burns stop when the player leaves the run, shockwaves stop at walls | `CombatService` |
| A client asks for a promotion | No remote promotes; `RankService:Promote` is called only by `RewardService` for a cleared trial run and only promotes to the very next rank | `RankService`, `RankRules.checkPromotion` |
| A client asks for quest progress or a reward | No remote reaches `QuestService`; steps are checked from the profile; the `QuestDone` flag and the reward change the profile in one step; finished quests are never completed again | `QuestService.evaluate`, `QuestRules.advance` |
| Client-side attribute changes (`HunterRank`, `Core`, `Quest`, `TutorialDone`, `AreaName`) | Display only: a client's change does not reach the server, and the server reads its own values or the profile | all Phase 4 services |
| Enemies hit players in the Hub | Safe zone: never noticed, chased or hit there | `EnemyService`, `WorldService:IsInSafeZone` |
| A ranged enemy shoots through a wall | The shot's red strip is cut at the first wall when the telegraph starts, and it only shoots with sight of its target | `EnemyService.startBossTelegraph`, `perceive` |

Remaining risks:
- A reward function that errors after the quest's flag is set would lose that reward (never
  give it twice). `GrantExp` and `GrantMaterials` do not error in normal play; the error is
  logged (`[VOIDRA][Quest] Quest check for … failed`).
- `ResetQuests`, `ResetRank` and `ResetTutorial` are server-only test tools (Command Bar); no
  remote reaches them.

## 5. Code review: persistence

- Profile version 3 (P4-M2) adds `HunterRank`, `Cores` and `SocketedCore`; version 2 saves
  are migrated (Rank Zero, no Cores). Damaged values are repaired on load: an unknown rank
  becomes the first rank, a socketed Core the player no longer owns is emptied.
- Quest progress uses the existing `Flags` table (`QuestStep:<Id>`, `QuestDone:<Id>`,
  `ClearedGate:<rank>`), so P4-M7 needed no new profile version. These keys come from config,
  so the table stays small (about ten keys).
- `PlayerDataService:SaveSoon` saves within seconds after a once-ever Core, a promotion or a
  finished quest (at most one early save per player every 15 s), not only at the 60 s
  autosave. A crash before that save loses the change and its flag together, never only one.

## 6. First session: flow and numbers

The intended first session (GDD §29) and what a new character has at each point (Power =
100 + 20 per level after the first + 5 per spent stat point + equipment + a socketed Core's
20; the 3 points of each level are spent as they come, no equipment counted):

| Step | EXP gained | Level after | Power after (about) |
|---|---|---|---|
| Spawn in the Hub; quest 1 "A Hunter's First Steps" | — | 1 | 100 |
| Tutorial Gate: 3 Rift Imps (20 each) and the Rift Whelp (80) | 140 | 2 | 135 |
| Socket the Echo Core → quest 1 done (+60) | 60 | 2 | 155 |
| F Rank trial: 2 Grunts (40 each), Trial Sentinel (120) → promoted; quest 2 done (+100) | 300 | 4 | 225 |
| D Rank Gate: Grunts, a Hound, two Spitters (225), Hollow Warden (150); quest 3 done (+150) | 525 | 5 | 260 |

Tuning notes for playtests:
- After the three quests a character is about level 5 with about 260 Power, past the C Gate's
  250 (Phase 6). Either raise the C Gate later or lower quest EXP; nothing to change before
  the C dungeon exists.
- Overworld enemies (Grunt 40, Spitter 35, Hound 35 EXP) respawn every 6–8 s. The first
  session does not need grinding; check that farming the Outskirts is not better than Gates.

## 7. Fixed in this review

- The Studio-only input debug panel started at 72 px from the top, right under the old
  one-line goal. The two-line quest tracker (P4-M7) reaches about 88 px, so in Studio the
  panel covered part of it. The panel now starts at 100 px. Players never see that panel.

## 8. Observations from testing _(developer)_

- Bugs:
- The Hub and the Outskirts (walking, collisions, getting stuck, falling out):
- First session (tutorial → Core → trial → D Gate): clear what to do next?
- New enemies (Spitter, Hound): readable, fair, too strong / too weak?
- Quests and tracker (text fits, messages on time):
- Phone (HUD layout, buttons, reading the tracker):
- Saves (rejoin keeps rank, Cores, quests):

## 9. Architecture added in Phase 4

- **World:** `WorldService` (areas, safe zone, Hub spawn; `AreaName` / `SafeZone` attributes)
  with pure `World/WorldRules` and `WorldConfig`; `src/world/Overworld.model.json` from
  `tools/gen_overworld.py`; client `WorldController` (area label).
- **Rank:** `RankService` (profile `HunterRank`, `RankChanged`, promotion one step at a time)
  with pure `Progression/RankRules` and `RankConfig.Hunter`.
- **Cores:** `CoreConfig`, pure `Inventory/CoreRules`, socketing in `InventoryService`, effects
  in `CombatService` (`EnemyService.PlayerEvaded`), Power in `PowerService`, client `CorePanel`.
- **First session:** the Tutorial Gate and the F Rank trial (`DungeonConfig` rooms, hints,
  `PromotesTo`), the first-clear Core (`LootConfig` `FirstClear`), `SaveSoon`.
- **Enemies:** Rift Imp, Rift Whelp, Trial Sentinel, Rift Spitter, Rift Hound in
  `EnemyConfig`; `EnemyBrain` sight to attack and retreat; `EnemyAttacks` shots.
- **Quests:** `QuestConfig`, pure `Quest/QuestRules`, `QuestService`, client `QuestController`.

Server order (14): PlayerDataService, WorldService, EnemyService, ProgressionService,
RankService, InventoryService, PowerService, CombatService, PartyService, DungeonService,
BotService, ReviveService, RewardService, QuestService.
Client order (14): InputController, TouchControlsController, CameraController,
TargetLockController, AnimationController, CombatController, HudController, WorldController,
StatsController, InventoryController, DungeonController, PartyController, ReviveController,
QuestController.

## 10. Known limits and hardening candidates (proposed priority)

| # | Item | Why | Proposed when |
|---|---|---|---|
| 1 | One HUD message line | Messages that arrive together replace each other (for example "Promoted to F Rank!" and "Run cleared"); the rewards card and the quest tracker still show them | A small message queue if playtests show missed messages |
| 2 | Enemies walk in straight lines | No pathfinding: enemies can get stuck on rocks; a Spitter behind cover walks into the rock | `PathfindingService` with real levels |
| 3 | Graybox everywhere | Blocks, no art, no animations for enemies | Art pass (Phase 7) |
| 4 | Only the Echo Core can be earned | Ember and Quake exist for testing (Command Bar); crafting comes in Phase 5 | Phase 5 |
| 5 | Quest framework is minimal | Main quests only, four step kinds, fixed rewards, no quest log screen | Daily / weekly quests in Phase 5 if the loop is fun |
| 6 | Names and story are placeholders | Every place, enemy, boss, Core and quest | With the story (GDD §20.2) |
| 7 | Numbers are first guesses | Enemy stats, quest EXP, Gate Power (see §6) | After playtests |

## 11. Next phase

Phase 5 (GDD §17.1: Core crafting and selling, random Core values, random rooms and special
dungeons, daily / weekly quests if the core loop is fun, movement sanity checks, load tests)
starts after the Phase 4 tests pass (GDD §17 "Phase gates"), unless the developer asks to
keep building. The milestones are planned in GDD §17.8. The order of the Studio tests stays: Phase 1 → 2 → 3a → 3b → 3c → 4; bugs
found are fixed in that order.
