# Tasks

Live status of the work. The plan and acceptance criteria are in
[GDD.md](GDD.md) §17.

Status: ✅ done · 🧪 waiting for developer test · 🔨 in progress · ⏳ pending · ⛔ blocked

## Phase 1 — Foundation + Combat Prototype

| # | Milestone | Status | Notes |
|---|---|---|---|
| M0 | Project foundation | 🧪 | Code delivered. Developer follows [SETUP.md](SETUP.md) Tests 1–4 |
| M1 | Test arena, movement, camera | ⏳ | Starts after M0 passes |
| M2 | Input abstraction + touch controls | ⏳ | |
| M3 | Server combat core + training dummy | ⏳ | |
| M4 | Soft target lock | ⏳ | |
| M5 | Enemy AI (one enemy) | ⏳ | Decide experience owner before uploading animations |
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

## Blocked

None.

## Notes from Claude's checks

- `rojo build` output matches GDD §14.2 for every Phase 1 path.
- `stylua --check src` passes.
- selene passes in Claude's sandbox with a stand-in std, because the
  Roblox API host is blocked there. The full Roblox std check is the
  developer's Test 3.
- Luau type checking and runtime behaviour can only be checked in Studio.
