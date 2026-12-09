# Phase 3c Review (P3c-M4) — DRAFT

Status: **draft prepared by Claude before the developer's Studio tests.**
It becomes final after the test results for P3c-M1 to P3c-M3 and the cross-cutting checks
in [tests/P3c-M4.md](tests/P3c-M4.md) (GDD §17.1 P3c-M4: "Solo with 0, 1 and 2 bots:
difficulty, cleanup, no rewards for bots"). Sections marked _(developer)_ are filled in
from those results.

Phase 3c was built at the developer's request while Phase 3b waits for its Studio tests
(GDD §17.6), with the recommended option at every decision.

> สำหรับผู้พัฒนา: ลำดับการทดสอบคือ Phase 1 → Phase 2 → Phase 3a → Phase 3b (PHASE3B_REVIEW.md)
> → P3c-M1 → M2 → M3 แล้วค่อยทำ tests/P3c-M4.md ส่งผลให้ Claude แล้ว Claude จะเติมส่วน
> _(developer)_ และแก้ปัญหาที่เจอ ก่อนเริ่ม Phase 4

## 1. Phase 3c deliverables (GDD §17.1, §25)

| Milestone | Done when | Test | Result |
|---|---|---|---|
| P3c-M1 Spawn and follow | Up to 2 bots in a one-player run only (chosen at the Gate); server-owned, same `ContextId`, follow the player in one loop | tests/P3c-M1.md | ⏳ |
| P3c-M2 Combat | Bots attack with ~50% of a player's damage and step out of clear telegraphs; they cannot clear the dungeon for the player | tests/P3c-M2.md | ⏳ |
| P3c-M3 Revive, downed bots | Same mana rule; downed bots can be revived; player and all bots down = failed; a bot counts as 0.5 player; no rewards and no Power check for bots | tests/P3c-M3.md | ⏳ |
| P3c-M4 Review | Solo with 0, 1 and 2 bots: difficulty, cleanup, no rewards for bots | tests/P3c-M4.md | ⏳ |

## 2. What Claude verified without Studio

Checked on every milestone commit:

- `rojo build` succeeds; paths match GDD §14.2.
- `stylua --check src tests` passes; selene passes with the Roblox std (0 errors, 0 warnings).
- 263 Lune unit tests pass. Phase 3c added: BotBrain (following, targets, combat actions,
  hit damage, whom to revive, revive actions), DungeonRules bot choice and `botsForRun`,
  `EnemyAttacks.sidestep`, EnemyBrain retargeting, ReviveRules with bots, and checks on the
  real `BotConfig` values against `DungeonConfig.Revive` and the enemies' timings.
- Every Roblox API member used exists in the API dump (`BasePart:SetNetworkOwner`,
  `PhysicsService` collision groups, `ProximityPrompt` hold events and the rest).
- No secrets or personal details in the repository (search before each commit).

Not verifiable without Studio: how bots move around corners and doors (they walk in
straight lines), how often they really dodge, the feel of the difficulty with 0, 1 and 2
bots, and server time per update with two bots and a full room.

## 3. Code review: isolation and trust

Bots add no remote. The client can only press two ProximityPrompts (the Gate's **Bots**
prompt and the revive prompt on a downed bot); the server checks both.

| Path | Guard | Where |
|---|---|---|
| A client moves, pushes or flings a bot | The server simulates bot physics (`SetNetworkOwner(nil)`); bot bodies do not collide with characters (collision groups) | `BotService.buildBot`, `setUpCollisionGroups` |
| A client asks for bots in a party run, or more than 2 | The choice is kept on the server, 0–2 only; `botsForRun` gives 0 in a party or with more than one player; the `BotChoice` attribute is display only | `DungeonRules.nextBotChoice` / `botsForRun`, `DungeonService.onBotsTriggered` |
| Spamming the Bots prompt | Rate limited (4 presses at once, then 1 a second) and only near the Gate | `DungeonService.onBotsTriggered` |
| Bots of one run fight in another | Every ally carries its run's `ContextId`; enemies only notice, chase and hit allies with their own `ContextId`; `GetFighters` and `DangerAt` take a context | `EnemyService.perceive`, `alliesHit`, `GetFighters`, `DangerAt` |
| Bots clear rooms ahead of the player or beat the boss alone | Only enemies within 30 studs of the player that the player can see; no fighting while the player is down or out of the run | `BotBrain.chooseTarget`, `BotService.fight` |
| Bot damage | Worked out on the server from the player's server-side Attack and STR; goes through `ApplyDamage` | `BotService.hitDamage` |
| A player revives a bot without holding, from another run or without mana | The same prompt and checks as a teammate revive (`RevivePrompt`, `ReviveRules`), rate limited, paid only on success | `BotService.makeRevivePrompt` |
| A bot revives for free | `ReviveRules` checks the bot's own mana at the start and the finish; paid only on success | `BotService.reviveSomeone` |
| Bots get rewards or pass the Power check | Rewards go only to players in the run; the Gate checks players only | `RewardService`, `DungeonRules.checkEntry` |
| Command Bar attributes on bot models (`Mana`, `Down`) | Display only: the server never reads them back | `BotService.showState` |

Remaining risks:
- Bots are server-owned models that walk with `Humanoid:MoveTo`: a lot of physics on the
  server if many players bring two bots each. One loop at 10 updates a second, the same as
  the enemies; profile in Phase 7 with a full server (§21).

## 4. Code review: cleanup

- Bots are built once per run, when the player is inside (`PlayerEnteredRun`), and removed
  when that player leaves the run (`PlayerLeftRun`): the exit portal, a failed run, a
  bleed-out, a reset, leaving the game or the time limit.
- Each update also removes the bots of any run that ended without telling `BotService`.
- `removeBot` takes the ally out of `EnemyService`, destroys the revive prompt and the model,
  and clears every list. The bleed-out timer checks `Removed` and a token, so it does
  nothing after a revive or after the run ended.
- A bot whose body was destroyed under it (fallen out of the world) is removed with a
  warning, and `ReviveService` checks whether everyone is down.
- `botChoice` and both rate limiters forget players who leave the game.
- `TeamChanged` is fired a moment later (`task.defer`), so a bot going down in the middle of
  an enemy's attack never ends the run inside that attack (the P3b-M5 lesson).

**Fixed in this review:**
- Bots walk in straight lines. While following, a stuck bot jumps and then appears next to
  the player, but a bot going to revive someone had no such rule: a wall between them could
  keep it stuck until the downed one bled out. Going to revive now moves like following,
  with the downed one as its spot (jump when stuck, appear next to them when stuck longer
  or more than 60 studs away).
- The ray filter (which ignores characters, bots and enemies) was built again for every
  ray; it is now built once per update.

Fixed while building P3c-M3: a bot holding a revive no longer steps out of red areas. A
Grunt attacks about every 2 s, faster than the 3 s hold, so a dodging bot could never finish.

## 5. Code review: rewards and difficulty

**No rewards for bots.** Rewards come only from `DungeonService.RunCleared`, once per run,
for each player still in the run (PHASE3B_REVIEW.md §5); bots are not players and have no
profile. A bot's hits count for its player's EXP (the player is the attacker), and the player
gets each enemy's EXP once, as when playing alone. Bots are not counted for the Gate's Power
check.

**Difficulty with 0, 1 and 2 bots** (a new player: sword damage 28.6 per second; a bot hits
14 a second; each bot counts as half a player for enemy health and damage):

| Bots | Enemy health / damage | Grunt HP | Grunt hit | Team damage per second | Grunt down in | Boss HP | Boss down in |
|---|---|---|---|---|---|---|---|
| 0 | x1.00 / x1.00 | 120 | 15 | 28.6 | 4.2 s | 700 | 24 s |
| 1 | x1.30 / x1.05 | 156 | 16 | 42.6 | 3.7 s | 910 | 21 s |
| 2 | x1.60 / x1.10 | 192 | 17 | 56.6 | 3.4 s | 1120 | 20 s |

Enemies die a little faster with bots, and the bigger help is safety: enemies split their
attacks between the player and the bots, and a bot revives a downed player. That matches
GDD §25 ("easier than true solo, but bots must not clear the dungeon for the player"). These
are first numbers: tune after playtests (`BotConfig.Combat`, `DungeonConfig.Scaling`).

## 6. Observations from testing _(developer)_

- Bugs:
- Following (corners, doors, stairs, teleports):
- Fighting (too strong / too weak, dodging too good / too bad):
- Reviving (bots revive in time? the player reviving bots):
- Difficulty with 0, 1 and 2 bots:
- Cleanup (bots left behind, prompts left behind):

## 7. Architecture added in Phase 3c

- **Bots:** `BotService` (spawn, follow, fight, revive, downed bots; one loop for all bots)
  with pure `ServerModules/BotBrain` and `Shared/Config/BotConfig`. Bots are graybox bodies
  from `EnemyFactory` in `Workspace.Runtime.Bots`.
- **Choosing bots:** the Gate's second ProximityPrompt (**Bots**), `DungeonRules.nextBotChoice`
  / `botsForRun`, `DungeonService.PlayerEnteredRun` and `GetRun(player).Bots`.
- **Enemies and allies:** `EnemyService:AddAlly` / `RemoveAlly` (enemies notice, chase and
  hit allies), `GetFighters` and `DangerAt` for bot decisions, `ApplyDamage(..., ally)` so the
  enemy turns on the bot; `EnemyAttacks.sidestep`; `EnemyBrain` turns to another fighter
  when its target is lost.
- **Revive:** `ServerModules/RevivePrompt` (the prompt and the server-measured hold, shared by
  `ReviveService` and `BotService`); `ReviveRules.canBeDowned` and `everyoneDown` count
  standing bots; `BotService:CountStanding`, `TeamChanged` and `SetReviveHandler`.
- **Scaling:** `DungeonRules.enemyScale(players, bots, ...)` with `BotWeight` 0.5.
- **Client:** the Bots line on the Gate card (`DungeonHud`), the Bots prompt text and bot
  notices in `DungeonController`; the revive prompt on a bot is labelled by `ReviveController`.

Server order: PlayerDataService, EnemyService, ProgressionService, InventoryService,
PowerService, CombatService, PartyService, DungeonService, BotService, ReviveService,
RewardService. The client order is unchanged.

## 8. Known limits and hardening candidates (proposed priority)

| # | Item | Why | Proposed when |
|---|---|---|---|
| 1 | A passive player can let bots wear enemies down | Bots fight anything near the player that the player can see; the player need not attack | If playtests show it: less bot damage against the boss, or only enemies the player hit recently |
| 2 | Bots walk in straight lines | `Humanoid:MoveTo` without pathfinding; around corners they jump and then appear next to the player | `PathfindingService` if the teleports look bad in real levels |
| 3 | Bots have no animations | Graybox bodies with a flash for each hit, a fade when down | Art / animation pass |
| 4 | Bots are not brought into the boss arena when it seals | Players are; bots outside appear next to the player after being stuck (2.5 s) | Fine for now |
| 5 | A bot holding a revive takes every hit | It no longer dodges while holding; it can go down while reviving | Tune after playtests |
| 6 | Bot numbers are guesses | Damage share 0.5, 100 HP, 75% dodge, a bot = 0.5 player | After playtests |
| 7 | Fixed names and colours | "Rook" and "Wren" | With the companion / summon idea (§18.1), if ever |

## 9. Next phase

Phase 4 (GDD §17.1) starts after the Phase 3 tests pass (GDD §17 "Phase gates"), unless the
developer asks again to keep building. The order of the Studio tests stays: Phase 1 →
Phase 2 → Phase 3a → Phase 3b → Phase 3c; bugs found are fixed in that order.
