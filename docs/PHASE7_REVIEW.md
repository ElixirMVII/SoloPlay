# Phase 7 Review (P7-M10 prep): Hardening and Polish — DRAFT

Status: **draft prepared by Claude before the developer's Studio and phone tests.**
It becomes final after the test results for P7-M1 to P7-M4, the phone test (P7-M3) and the
developer's milestones P7-M5 to P7-M9. Sections marked _(developer)_ are filled in from those
results. The launch steps are in [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md).

The Phase 7 code milestones were built under the developer's standing instruction (keep
building with the recommended option, record it in GDD §17.10, skip the Studio tests for now)
while the Phase 1–6 tests wait.

> สำหรับผู้พัฒนา: ลำดับการทดสอบยังเหมือนเดิม Phase 1 → 2 → 3a → 3b → 3c → 4 → 5 → 6 แล้วค่อย P7-M1, P7-M2,
> P7-M4 และ P7-M3 (มือถือ) ส่งผลให้ Claude แล้ว Claude จะเติมส่วน _(developer)_ และแก้ปัญหาที่เจอตามลำดับนั้น
> **เรื่องสำคัญที่สุดยังเป็นการบันทึกข้อมูล:** P2-M1 และ P7-M1 ยังไม่เคยเทสใน Studio

## 1. Phase 7 deliverables (GDD §17.10)

| Milestone | Done when | Test | Result |
|---|---|---|---|
| P7-M1 Persistence failure tests | DataStore errors, a lost reply, a server closing, a lock held by another server, the biggest profile: no loss beyond the last save and no duplication | tests/P7-M1.md | ⏳ |
| P7-M2 Anti-exploit audit | Flying and walking through walls caught; attacks and revives check the position first; every remote fuzzed | tests/P7-M2.md | ⏳ |
| P7-M3 Mobile performance | Code part: limits on effects and parts, fewer per-frame loops. Then a low-end phone holds a steady frame rate | tests/P7-M3.md | Code ✅, phone ⏳ |
| P7-M4 UI polish | A message queue, a quest log, a settings screen | tests/P7-M4.md | ⏳ |
| P7-M5 Art, animation and sound | Code part: climbing is not flying, sound support (Claude). Then the graybox replaced (developer) | tests/P7-M5.md | Code ✅, art ⏳ |
| P7-M6 Names and story | Placeholders replaced (with the developer) | — | ⏳ |
| P7-M7 Daily quests, if wanted | Developer decides after a playtest | — | ⏳ |
| P7-M8 Friends playtest | Balance and fun notes; whether the test arena ships | — | ⏳ |
| P7-M9 Roblox requirements | Maturity questionnaire and guidelines (developer) | — | ⏳ |
| P7-M10 Release candidate | Launch checklist; the MVP is public (§28) | RELEASE_CHECKLIST.md | Draft |

## 2. What Claude verified without Studio

- `tools/check.sh` passes: Rojo build, StyLua, selene with the Roblox standard library, and
  516 Lune tests (Phase 7 added 18 + 18 + 24 + 8 = 68).
- Every new Roblox name was checked with `tools/api_check.py` (classes, members and enums).
  `RaycastParams` and `RaycastResult` members are data types the dump does not list; the code
  avoids `RespectCanCollide` for that reason and skips non-colliding parts itself.
- Every commit's staged diff passed the secret, account, path and model-name scans.
- The **whole public history** was scanned on 2026-12-10 (78 commits, the only branch on
  GitHub): no secrets, keys, cookies, webhooks, emails other than the commit address, or account
  details. Scan again right before release.
- Not verified: anything that needs Roblox to run (Studio, a phone). Cloud sessions have no
  Luau type checker; types were read by hand.

## 3. Code review: persistence (P7-M1)

Read again for this review: `PlayerDataService` (leave, rejoin, autosave, close) and
`ProfileSession` (save, resume, retry). No change needed.

| Path | Why it is safe |
|---|---|
| Leave save fails | The profile stays in `pendingRelease` (the lock is still this server's) and is tried again after 5, 10, 20, 30, 60 × 4 s |
| Rejoin to the same server while the leave save waits | Every leave creates the kept entry first; the user lock lets one of them go first. If the load goes first it takes the kept profile (`resume` writes it only while the lock is ours); the leave save then finds no entry and does nothing |
| Rejoin to another server | That server sees the lock and kicks with "still being saved"; this server keeps trying |
| Autosave finds the lock lost | The player is kicked and the profile dropped; the leave path then has nothing to save |
| Server closes | Profiles are saved and released; kept profiles get one last try; the close waits for saves and loads up to 25 s; a load still waiting for another server's lock stops |
| A late try after another server took over | Every write checks the lock (`LockLost`), so it can never overwrite newer data |

Known limit (recorded in §17.10): if the DataStore stays down for more than 3 minutes and the
player joins another server, that server may take the lock over as stale and load the last
autosave: up to 60 s of progress lost, never duplicated.

## 4. Code review: movement checks (P7-M2)

Looked for ways a normal player could be pulled back by mistake. No change needed for the
current world.

| Case | Result |
|---|---|
| Every server move of a player | Goes through `MovementService` (`Teleport`, pull back); bots and enemies move only themselves |
| Respawn | A new character is followed for the grace time, so its first position is accepted |
| Standing on another character, a bot or a wedge | Counts as ground (the ground ray ignores only the player's own character) |
| A dungeon door closing on a player | A ray that starts inside a part does not hit it, so the player is not pulled back; the door pushes them out |
| Effects, zones and open doors | Do not block rays (`CanQuery` off, or skipped because they do not collide) |
| Jumping off a high place | Falls far more than 20 studs in 2.5 s |
| Dead characters | Not checked |

**For P7-M5 (art), important:** the checks assume the current world. Before shipping art,
test these if they are added, because they would be pulled back today:

- ladders or `TrussPart` climbing (more than 12 studs above the ground without falling):
  **handled since the P7-M5 code part** (a TrussPart, or a part tagged `Climbable`, within
  3 studs of the root holds the character up; tests/P7-M5.md);
- moving platforms or elevators;
- seats or vehicles;
- jump pads or anything that throws players upward.

Each needs a rule in `MovementRules` (for example: climbing counts only next to a truss the
server can see). The client's `Humanoid` state alone must not be trusted.

## 5. Code review: UI and performance (P7-M4, P7-M3)

- The message queue's rules are covered by 14 Lune tests (order, pauses, repeats, late timers).
  The HUD redraws on a single timer; an older timer never redraws.
- Notices and feedback were sorted at every caller: events are notices (level up, promotion,
  areas, quest goals, party and run events); refusals and cooldowns are feedback.
- The quest log reads the same two attributes as the tracker; `QuestRules.log` is tested for
  every quest state, an unknown quest and steps out of range.
- The new menu buttons do not overlap anything on the right edge (the teammate list is on the
  left); on small phones they stay inside the screen and clear of the touch buttons (checked
  with the layout numbers; to confirm in tests/P7-M4.md Test 1).
- Per-frame work: only the HUD cooldowns (idle frames change nothing), facing a locked target
  (while locked) and the frame rate readout (while on). Effects are anchored, never collide,
  touch, cast shadows or show up in rays, and are removed after a fixed time.
- Studio-only tools stay out of live servers: `DevCommands` is created only in Studio, the
  input debug panel and enemy state text show only in Studio, `DevFailRequests` and
  `DevOpenRun` refuse outside Studio.

## 6. Fixed or decided in Phase 7

Decisions are in GDD §17.10 (P7-M1 to P7-M4 rows). This review changed no code.

## 7. Observations from testing _(developer)_

| Test | Result | Notes |
|---|---|---|
| tests/P7-M1.md | | |
| tests/P7-M2.md (Test 5: normal play, pull backs) | | |
| tests/P7-M4.md | | |
| tests/P7-M3.md (phone: Hub, Outskirts, a run) | | |

## 8. Known limits and hardening candidates (proposed priority)

| # | Item | Why | Proposed when |
|---|---|---|---|
| 1 | Persistence untested in Studio | P2-M1 and P7-M1 not yet run | Before release (blocking) |
| 2 | No kicks or bans | False positives must be measured first | After the friends playtest (P7-M8): count pull backs per player hour |
| 3 | Movement rules know only the graybox world | Moving platforms, seats that move and jump pads would be pulled back (ladders are handled since the P7-M5 code part) | With P7-M5, before the art ships |
| 4 | The test arena ships with C enemies | New players can walk in | P7-M8 decision |
| 5 | Settings are not saved | Saving needs profile version 7 and a remote | If players ask after release |
| 6 | Mouse camera speed unverified | `MouseDeltaSensitivity` may not change Roblox's default camera | tests/P7-M4.md Test 5 |
| 7 | The frame rate readout sits over Roblox's player list on PC | Test-only readout, top right | Move it if it gets in the way |
| 8 | No Luau type check in cloud sessions | Types read by hand | Run luau-lsp locally before release |
| 9 | Numbers are first guesses | Balance, EXP, loot, Power needs | After the playtest (P7-M8) |

## 9. Next

Phase 7's code milestones are written. What is left needs the developer: the Studio tests
(Phase 1–7), the phone test, art and sound (P7-M5), names and story (P7-M6), the daily-quest
decision (P7-M7), the friends playtest (P7-M8), Roblox's forms (P7-M9) and the launch
([RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md)).
