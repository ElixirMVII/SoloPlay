# Phase 3b Review (P3b-M5) — DRAFT

Status: **draft prepared by Claude before the developer's Studio tests.**
It becomes final after the test results for P3b-M1 to P3b-M4 and the cross-cutting checks
in [tests/P3b-M5.md](tests/P3b-M5.md) (GDD §17.5: "Two- to four-player tests: isolation
between parties, cleanup, rewards for each member exactly once"). Sections marked
_(developer)_ are filled in from those results.

> สำหรับผู้พัฒนา: ลำดับการทดสอบคือ Phase 1 → Phase 2 → Phase 3a (PHASE3A_REVIEW.md)
> → P3b-M1 → M2 → M3 → M4 แล้วค่อยทำ tests/P3b-M5.md ส่งผลให้ Claude แล้ว Claude จะเติมส่วน
> _(developer)_ และแก้ปัญหาที่เจอ ก่อนเริ่ม Phase 3c (บอท) ตามกฎ "Phase gates" ใน GDD §17

## 1. Phase 3b deliverables (GDD §17.5)

| Milestone | Done when | Test | Result |
|---|---|---|---|
| P3b-M1 Parties | Invite, accept, decline, leave, kick (leader); 2–4 members; every request validated on the server; party shown in the HUD | tests/P3b-M1.md | ⏳ |
| P3b-M2 Party runs | The leader's Gate press takes every member near the Gate who passes the checks into one run; no joining in progress; each member's rewards once | tests/P3b-M2.md | ⏳ |
| P3b-M3 Downed and revive | Lethal hit in a party → Downed with bleed-out; held revive costs 30% of max mana (checked at start and end); all down = failed | tests/P3b-M3.md | ⏳ |
| P3b-M4 Scaling and disconnects | Enemy health and damage scale with players; a leaver is removed and the run goes on; an empty run is removed at once | tests/P3b-M4.md | ⏳ |
| P3b-M5 Review | Isolation between parties, cleanup, rewards for each member exactly once | tests/P3b-M5.md | ⏳ |

## 2. What Claude verified without Studio

Checked on every milestone commit:

- `rojo build` succeeds; paths match GDD §14.2.
- `stylua --check src tests` passes; selene passes with the Roblox std (0 errors, 0 warnings).
- 236 Lune unit tests pass. Phase 3b added: PartyRules (invite, accept, kick checks, member
  removal and leader hand-over), DungeonRules party entry (`splitParty`) and enemy scaling,
  ReviveRules (who can be downed, revive start and finish checks, mana cost, everyone down)
  and checks on the real PartyConfig and DungeonConfig values.
- Every Roblox API member used exists in the API dump (`ProximityPrompt` hold events,
  `Humanoid.JumpHeight`, `BillboardGui` properties and the rest).
- No secrets in the repository (search before each commit).

Not verifiable without Studio: several clients at once (Test → Clients and Servers), the
ProximityPrompt hold feel and the order of its events on a real network, streaming when
three or four players enter together, UI on phones.

## 3. Code review: isolation between parties and runs

Phase 3a's run isolation (PHASE3A_REVIEW.md §3) still holds: every run has its own
`ContextId` and area. What Phase 3b added, and what stops it reaching across:

| Path | Guard | Where |
|---|---|---|
| A client changes another party (kick, accept for someone else) | Every action uses the sender as the actor; facts come from the server's own tables (`PartyRules`) | `PartyService` |
| A client fakes its party (sets `PartyId` itself) | Client attribute changes do not replicate; the server reads only its own `partyOf` table | `PartyService`, `PlayerCombatState` |
| A member opens a Gate for the party | Only the leader may (`NotLeader`) | `DungeonRules.checkEntry` |
| The leader pulls in someone outside the party, far away, dead, too weak or in another run | Only `PartyService:GetParty` members, each checked on their own facts (`splitParty`) | `DungeonService.gatherParty` |
| A player joins a run in progress | Players are added only when a run opens; nothing adds later | `DungeonService.startRun` |
| A revive from another run, from far away, or by the downed player | Same run, distance with slack, not self, reviver alive and not downed | `ReviveRules.checkStart` / `checkFinish` |
| A revive without holding (a changed client fires `Triggered`) | The server measures the hold from its own `PromptButtonHoldBegan` time; no hold or a short one is refused | `ReviveService.onTriggered` |
| A downed player fights or leaves | `CombatService` refuses (`Downed`); exit portal refused | `CombatService`, `DungeonService.onExitTriggered` |
| Enemies keep hitting a downed player | Downed players are not targets and are skipped by area hits | `EnemyService.livingRoot`, `playersInBox` |
| Changing the party during a run changes the run | Runs keep their own player list; parties are only read when a run opens | `DungeonService` |

Remaining risks:
- A downed player's movement is the client's: `WalkSpeed` 0 is set on the server, but a
  changed client could still crawl. It cannot act, and every revive check uses the
  server's positions, so the gain is small. Movement checks are a Phase 7 item (§21).
- Party members near the Gate are taken into the run without a confirm step (as GDD §17.5
  asks). A member who did not want to go can leave through the exit portal. A ready check
  can be added if playtests show it is needed.

## 4. Code review: cleanup

- A run still ends exactly once (`endRun`). New in Phase 3b: one player can leave a run that
  goes on (`leaveRun`) — on death, the exit portal, a bleed-out or leaving the game. The last
  player out ends the run with their outcome, so an empty run is removed at once
  (after 6 s for a failed run, as in Phase 3a).
- Each player's character connections are kept per player (`Watches`) and dropped when that
  player leaves; the whole run's connections go when it ends.
- `DungeonService.PlayerLeftRun` fires after the run's own cleanup for every player who
  leaves, also when the run ends; `ReviveService` uses it to take away the downed state,
  restore movement and defeat players who were down when the run failed.
- Delayed work checks its state: the bleed-out timer uses a token and does nothing after a
  revive; the time limit, cleared close and failed cleanup still check the run's state.
- Parties: leaving the game leaves the party and drops the player's invites (sent and
  received); invites expire on a 2-second sweep.

**Fixed in this review:** when a hit downed the last player standing, the run failed at once
and removed the attacking enemy in the middle of its own attack; the rest of that attack
could still damage another player in the area who had just been sent back to the Gate, and
a charging boss would still dash. `EnemyService.performAttack` now stops as soon as its enemy
has been removed.

## 5. Code review: rewards for each member exactly once

- Unchanged from Phase 3a: rewards come only from `DungeonService.RunCleared`, once per run.
- Each player still in the run when it is cleared (in the game, in the run's player list,
  with the run's `ContextId`) gets their own roll; the grant id `Run:<RunId>` is stored in
  **each player's own profile**, so every member is paid once and only once.
- Players who left before the clear (defeated, bled out, left, disconnected) get nothing for
  that run. Downed players who are still in the run when it is cleared are stood up and paid.
- EXP is separate: every player who damaged an enemy gets its full EXP when it is defeated
  (P2-M2), so helping in a party is never worse than playing alone.

## 6. Observations from testing _(developer)_

- Bugs:
- Parties (invites, leader hand-over, party ending):
- Party runs (who came along, who stayed, notices):
- Downed and revive (hold feel, mana cost, bleed-out time, everyone down):
- Scaling (too easy / too hard with 2, 3, 4 players):
- UI (party window, teammate list, downed panel on phones):

## 7. Architecture added in Phase 3b

- **Parties:** `PartyService` + `PartyRequest` remote (Invite, Accept, Decline, Leave, Kick,
  Sync) with pure `Shared/Party/PartyRules` and `PartyConfig`. Each player gets their own
  view (`PlayerStateSync("Party")`) and notices (`"PartyNotice"`); members carry the
  server-set `PartyId` attribute. `PartyService:GetParty` for other services.
- **Party runs:** `DungeonService` takes a group into one run (`DungeonRules.splitParty`,
  `DungeonConfig.Gate.PartyGatherDistance`), lets one player leave a run that goes on, and
  brings teammates into the boss arena when it seals. New API: `PlayerLeftRun`,
  `GetRunPlayers`, `FailRun`.
- **Downed and revive:** `ReviveService` + `Shared/Dungeon/ReviveRules` +
  `DungeonConfig.Revive`. `EnemyService:SetLethalHitHandler` lets it down a player instead
  of letting a hit defeat them; `PlayerCombatState` holds the downed flag (`Downed`
  attribute). The revive is a server-checked `ProximityPrompt` (no new remote).
- **Scaling:** `DungeonConfig.Scaling` + `DungeonRules.enemyScale`, passed to
  `EnemyService:SpawnEnemy` when a run opens.
- **Client:** `PartyController` + `Hud/PartyPanel` + `Hud/PartyList`; `ReviveController`
  (downed panel, revive prompt labels); party and revive messages in `DungeonController`.

Server order: PlayerDataService, EnemyService, ProgressionService, InventoryService,
PowerService, CombatService, PartyService, DungeonService, ReviveService, RewardService.
Client order ends with DungeonController, PartyController, ReviveController.

## 8. Known limits and hardening candidates (proposed priority)

| # | Item | Why | Proposed when |
|---|---|---|---|
| 1 | No bots | Bot companions are Phase 3c; GDD §17 says not before parties and revive work | After the Phase 3b tests pass |
| 2 | No ready check | Members near the Gate are taken in at once | If playtests ask for it |
| 3 | Downed players can crawl with a changed client | Movement is client-owned | Phase 7 movement checks |
| 4 | Downed has no pose or animation | Only `WalkSpeed` 0, a red "DOWNED" label and the panel | Art / animation pass |
| 5 | Scaling numbers are guesses | +60% health and +10% damage per extra player | After 2–4 player playtests |
| 6 | Other ways to reach 0 HP defeat at once | Resetting or falling out are not downed (only enemy hits are) | Fine for now; revisit with traps or fall damage |
| 7 | Same-server parties only | Cross-server invites are not planned for the MVP (§12) | — |

## 9. Proposed Phase 3c plan (GDD §25, §17.1)

Start only after Phase 3b passes its tests (GDD §17 "Phase gates"). Proposed milestones,
each with a Thai test checklist:

| # | Milestone | Main pieces |
|---|---|---|
| P3c-M1 | Bot companions: spawn and follow | `BotService`: up to 2 bots in a one-player run only (chosen at the Gate); server-owned models in the run's `ContextId`; follow the player in the central AI loop; never in a party run |
| P3c-M2 | Bot combat | Bots pick targets, attack with ~50% of a player's damage, step out of clear telegraphs; they never finish the dungeon alone (no boss damage while the player is out) |
| P3c-M3 | Bot revive and downed bots | Bots revive the player with the same mana rule; downed bots can be revived; the run fails when the player and all bots are down; bots count as 0.5 player for scaling; bots get no rewards and do not count for the Power check |
| P3c-M4 | Review | Solo with 0, 1, 2 bots: difficulty, cleanup, no rewards for bots |
