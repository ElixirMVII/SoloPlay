# Tasks

Live status of the work. The plan and acceptance criteria are in
[GDD.md](GDD.md) §17.

Status: ✅ done · 🧪 waiting for developer test · 🔨 in progress · ⏳ pending · ⛔ blocked

## Phase 1 — Foundation + Combat Prototype

| # | Milestone | Status | Notes |
|---|---|---|---|
| M0 | Project foundation | 🧪 | Code delivered. Developer follows [SETUP.md](SETUP.md) Tests 1–4 |
| M1 | Test arena, movement, camera | 🧪 | Built while the developer was away; test with [tests/M1.md](tests/M1.md) after M0 |
| M2 | Input abstraction + touch controls | 🧪 | Test with [tests/M2.md](tests/M2.md) after M1 |
| M3 | Server combat core + training dummy | 🧪 | Test with [tests/M3.md](tests/M3.md) after M2 |
| M4 | Soft target lock | 🧪 | Test with [tests/M4.md](tests/M4.md) after M3 |
| M5 | Enemy AI (one enemy) | 🧪 | Test with [tests/M5.md](tests/M5.md) after M4. No animations yet: decide the experience owner first |
| M6 | Dodge, Spin Slash, mana, HUD bars | ⏳ | |
| M7 | Multiplayer smoke test | ⏳ | |
| M8 | Phase 1 review and hardening | ⏳ | |

## M0 checklist

- [x] Rojo project (`default.project.json`), verified with `rojo build`
- [x] `rokit.toml` pins Rojo 7.7.1, selene 0.33.0, StyLua 2.6.0
- [x] selene and StyLua config; `.gitignore`; `.gitattributes`
- [x] Phase 1 folder skeleton: `Bootstrap`, `ClientBootstrap`, `Loader`,
      2 service and 6 controller placeholders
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
- Damage numbers and the swing preview have no animation yet (no
  animation assets until the experience owner is decided, M5 note).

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
- No animations until the experience owner is decided (GDD §21).

## Testing order

The developer asked Claude to keep building while away, so several
milestones may wait for testing at once. Test them **in order** (M0, M1,
M2, …): each milestone's checklist assumes the earlier ones pass. Report
the first failure and stop there.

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
